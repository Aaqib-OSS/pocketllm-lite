import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/services/context_budget_manager.dart';
import 'package:pocketllm_lite/services/context_compactor.dart';
import 'package:pocketllm_lite/services/generation_pipeline.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/llama_cpp_inference_service.dart';
import 'package:pocketllm_lite/services/local_inference_service.dart';
import 'package:pocketllm_lite/services/local_runtime_router.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/tool_calling_service.dart';
import 'package:pocketllm_lite/services/tool_permission_store.dart';
import 'package:pocketllm_lite/services/local_memory_service.dart';

class _FakeInference implements InferenceService {
  ChatRequest? received;

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    received = request;
    yield const ChatToken(text: 'real ');
    yield const ChatToken(text: 'output');
  }

  @override
  Future<InferenceMetrics> getMetrics() async => const InferenceMetrics(
        completionTokens: 2,
      );

  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<List<LLMModel>> listModels() async => const [];
  @override
  Future<void> loadModel(String modelId,
      {ProgressCallback? onProgress}) async {}
  @override
  Future<void> unloadModel(String modelId) async {}
  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [1, 0];
}

class _Storage extends StorageService {
  final Map<String, dynamic> values = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      values[key] ?? defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    values[key] = value;
  }
}

class _MemoryExtractingInference extends _FakeInference {
  final List<ChatRequest> extractionRequests = [];
  Completer<void>? extractionStarted;
  Completer<void>? extractionRelease;
  Object? extractionError;
  bool failReply = false;
  bool isGenerating = false;
  bool overlapped = false;
  bool extractionCancelled = false;
  final List<String> callOrder = [];

  bool _isExtraction(ChatRequest request) =>
      request.systemPrompt?.contains('Extract only durable') == true;

  bool _isSummarizer(ChatRequest request) =>
      request.responseFormat != null ||
      (request.systemPrompt?.startsWith('Summarize') ?? false);

  @override
  Stream<ChatToken> chatStream(ChatRequest request) {
    final isExtract = _isExtraction(request);
    final isSum = _isSummarizer(request);
    if (isExtract) extractionRequests.add(request);
    callOrder.add(
      isExtract ? 'extract' : (isSum ? 'summarizer' : 'reply'),
    );
    final controller = StreamController<ChatToken>();
    if (isGenerating) {
      overlapped = true;
      controller.addError(LlamaCppInferenceService.alreadyGeneratingError);
      controller.close();
      return controller.stream;
    }
    isGenerating = true;
    var cancelled = false;
    controller.onCancel = () async {
      cancelled = true;
      if (isExtract) extractionCancelled = true;
      isGenerating = false;
    };
    () async {
      try {
        if (isExtract) {
          if (extractionStarted != null && !extractionStarted!.isCompleted) {
            extractionStarted!.complete();
          }
          if (extractionRelease != null) {
            await extractionRelease!.future;
          }
          if (cancelled || controller.isClosed) return;
          if (extractionError != null) {
            controller.addError(extractionError!);
            return;
          }
          controller.add(
            const ChatToken(
              text: '[{"key":"test_editor","type":"preference",'
                  '"subject":"user","fact":"The user prefers Vim.",'
                  '"confidence":0.96}]',
            ),
          );
        } else if (isSum) {
          controller.add(
            ChatToken(
              text: jsonEncode({
                'goal': 'Remember editor preference',
                'constraints': const ['Keep background work serial'],
                'decisions': const ['Use Vim'],
                'progress': const ['Discussed editors'],
                'openQuestions': const <String>[],
              }),
            ),
          );
        } else {
          if (failReply) {
            controller.addError(const InferenceError('reply failed'));
            return;
          }
          controller.add(const ChatToken(text: 'Preference noted.'));
        }
      } finally {
        isGenerating = false;
        if (!controller.isClosed) {
          await controller.close();
        }
      }
    }();
    return controller.stream;
  }
}

class _InMemorySummaryRepo extends RollingSummaryRepository {
  final Map<String, CompactionCheckpoint> checkpoints = {};

  @override
  Future<String?> load(String conversationId) async =>
      checkpoints[conversationId]?.summary;

  @override
  Future<void> save(String conversationId, String summary) async {
    checkpoints[conversationId] = CompactionCheckpoint(
      summary: summary,
      compactedMessageCount: 0,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  @override
  Future<CompactionCheckpoint?> loadCheckpoint(String conversationId) async =>
      checkpoints[conversationId];

  @override
  Future<void> saveCheckpoint(
    String conversationId,
    CompactionCheckpoint checkpoint,
  ) async {
    checkpoints[conversationId] = checkpoint;
  }
}

class _ToolLoopInference extends _FakeInference {
  final bool malformed;
  int calls = 0;

  _ToolLoopInference({this.malformed = false});

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    calls++;
    final hasToolResult = request.messages.any(
      (message) => message.content.contains('tool_call_id'),
    );
    if (hasToolResult) {
      yield const ChatToken(text: 'The calculated answer is 42.');
      return;
    }
    yield ChatToken(
      text: malformed
          ? '{"tool":"calculator","arguments":{"expression":42}}'
          : '{"tool":"calculator","arguments":{"expression":"6 * 7"}}',
    );
  }
}

class _ChunkedToolAndProseInference extends _FakeInference {
  int round = 0;

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    round++;
    if (round == 1) {
      yield const ChatToken(text: '<thi');
      yield const ChatToken(text: 'nk>Let me compute this.');
      yield const ChatToken(text: '</think>\n');
      yield const ChatToken(text: '{"tool":"calculator",');
      yield const ChatToken(text: '"arguments":{"expression":"3*4"}}');
      return;
    }
    yield const ChatToken(text: '<think>Got ');
    yield const ChatToken(text: '12.</think>');
    yield const ChatToken(text: 'The answer ');
    yield const ChatToken(text: 'is 12.');
  }
}

void main() {
  test('complete resolves a backend, streams it, and reports measured output',
      () async {
    final backend = _FakeInference();
    final pipeline = GenerationPipeline(
      resolveInference: (_) async => backend,
    );
    const request = ChatRequest(
      modelId: 'verified-model',
      messages: [ChatRequestMessage(role: 'user', content: 'hello')],
    );

    final result = await pipeline.complete(request);

    expect(result.text, 'real output');
    expect(result.metrics.completionTokens, 2);
    expect(backend.received?.modelId, 'verified-model');
  });

  test('central pipeline validates, executes, injects, and completes tool loop',
      () async {
    final backend = _ToolLoopInference();
    final events = <GenerationToolEvent>[];
    final pipeline = GenerationPipeline(
      resolveInference: (_) async => backend,
      toolService: ToolCallingService(),
    );
    const request = ChatRequest(
      modelId: 'verified-model',
      messages: [ChatRequestMessage(role: 'user', content: 'What is 6 * 7?')],
    );

    final result = await pipeline.complete(
      request,
      options: GenerationOptions(
        enableTools: true,
        allowedTools: {'calculator'},
        onToolEvent: (event) async => events.add(event),
      ),
    );

    expect(result.text, 'The calculated answer is 42.');
    expect(result.toolResults.single.success, isTrue);
    expect(result.toolResults.single.output, contains('42'));
    expect(events.map((event) => event.type), [
      GenerationToolEventType.call,
      GenerationToolEventType.result,
    ]);
    expect(backend.calls, 2);
  });

  test('malformed tool arguments are rejected without executing the handler',
      () async {
    final backend = _ToolLoopInference(malformed: true);
    final pipeline = GenerationPipeline(
      resolveInference: (_) async => backend,
      toolService: ToolCallingService(),
    );
    const request = ChatRequest(
      modelId: 'verified-model',
      messages: [ChatRequestMessage(role: 'user', content: 'Calculate')],
    );

    final result = await pipeline.complete(
      request,
      options: const GenerationOptions(
        enableTools: true,
        allowedTools: {'calculator'},
      ),
    );

    expect(result.toolResults.single.success, isFalse);
    expect(result.toolResults.single.error, contains('must be a string'));
    expect(result.text, 'The calculated answer is 42.');
  });

  test('opt-in extraction stores validated memory with a real embedding',
      () async {
    final storage = _Storage();
    final memory = LocalMemoryService();
    await memory.init(storage);
    final backend = _MemoryExtractingInference();
    final pipeline = GenerationPipeline(
      resolveInference: (_) async => backend,
      memoryService: memory,
    );

    await pipeline.complete(
      const ChatRequest(
        modelId: 'verified-model',
        messages: [
          ChatRequestMessage(role: 'user', content: 'I prefer Vim.'),
        ],
      ),
      options: const GenerationOptions(enableMemoryExtraction: true),
    );
    await pipeline.waitForBackgroundCompaction();

    final stored = memory
        .getMemories()
        .where((entry) => entry.memoryKey == 'test_editor')
        .single;
    expect(stored.embedding, [1, 0]);
    expect(stored.fact, 'The user prefers Vim.');
    expect(backend.extractionRequests.single.isBackground, isTrue);
  });

  test(
      'stream completes before memory extraction finishes and saves memory in background',
      () async {
    final storage = _Storage();
    final memory = LocalMemoryService();
    await memory.init(storage);
    final backend = _MemoryExtractingInference()
      ..extractionStarted = Completer<void>()
      ..extractionRelease = Completer<void>();
    final pipeline = GenerationPipeline(
      resolveInference: (_) async => backend,
      memoryService: memory,
    );

    final tokens = await pipeline
        .stream(
          const ChatRequest(
            modelId: 'verified-model',
            messages: [
              ChatRequestMessage(role: 'user', content: 'I prefer Vim.'),
            ],
          ),
          options: const GenerationOptions(enableMemoryExtraction: true),
        )
        .map((t) => t.text)
        .toList();

    // Stream closed while the extractor is still blocked.
    expect(tokens.join(), 'Preference noted.');
    expect(backend.extractionRelease!.isCompleted, isFalse);

    await backend.extractionStarted!.future;
    expect(backend.extractionRequests.single.isBackground, isTrue);
    expect(memory.getMemories(), isEmpty);

    backend.extractionRelease!.complete();
    await pipeline.waitForBackgroundCompaction();

    final stored = memory
        .getMemories()
        .where((entry) => entry.memoryKey == 'test_editor')
        .single;
    expect(stored.fact, 'The user prefers Vim.');
    expect(stored.embedding, [1, 0]);
  });

  test(
      'new foreground request preempts running memory extraction and saves nothing',
      () async {
    final storage = _Storage();
    final memory = LocalMemoryService();
    await memory.init(storage);
    final backend = _MemoryExtractingInference()
      ..extractionStarted = Completer<void>()
      ..extractionRelease = Completer<void>();
    final pipeline = GenerationPipeline(
      resolveInference: (_) async => backend,
      memoryService: memory,
    );

    final first = await pipeline
        .stream(
          const ChatRequest(
            modelId: 'verified-model',
            messages: [
              ChatRequestMessage(role: 'user', content: 'I prefer Vim.'),
            ],
          ),
          options: const GenerationOptions(enableMemoryExtraction: true),
        )
        .map((t) => t.text)
        .join();
    expect(first, 'Preference noted.');

    await backend.extractionStarted!.future;
    expect(backend.isGenerating, isTrue);

    final second = await pipeline.complete(
      const ChatRequest(
        modelId: 'verified-model',
        messages: [ChatRequestMessage(role: 'user', content: 'Next question')],
      ),
      options: const GenerationOptions(enableMemoryExtraction: false),
    );
    expect(second.text, 'Preference noted.');
    expect(backend.overlapped, isFalse);
    expect(backend.extractionCancelled, isTrue);

    backend.extractionRelease!.complete();
    await pipeline.waitForBackgroundCompaction();
    expect(memory.getMemories(), isEmpty);
  });

  test(
      'background compaction and memory extraction run sequentially on one local model',
      () async {
    final storage = _Storage();
    final memory = LocalMemoryService();
    await memory.init(storage);
    final repo = _InMemorySummaryRepo();
    final backend = _MemoryExtractingInference();
    final pipeline = GenerationPipeline(
      resolveInference: (_) async => backend,
      memoryService: memory,
      summaryRepository: repo,
    );

    // 7 turns > 75% of 1024 context window while still fitting with 128 reserve.
    final turns = List.generate(
      7,
      (i) => ChatRequestMessage(
        role: i.isEven ? 'user' : 'assistant',
        content: i == 6
            ? 'I prefer Vim. ${'filler words ' * 25}'
            : 'Turn $i ${'context filler word ' * 21}',
      ),
    );
    final reply = await pipeline
        .stream(
          ChatRequest(modelId: 'local-model', maxTokens: 128, messages: turns),
          options: const GenerationOptions(
            contextLength: 1024,
            conversationId: 'conv-both',
            enableMemory: true,
            enableMemoryExtraction: true,
          ),
        )
        .map((t) => t.text)
        .join();
    expect(reply, 'Preference noted.');

    await pipeline.waitForBackgroundCompaction();
    expect(backend.overlapped, isFalse);
    expect(backend.callOrder, ['reply', 'summarizer', 'extract']);
    expect(repo.checkpoints['conv-both'], isNotNull);
    expect(
      memory.getMemories().where((entry) => entry.memoryKey == 'test_editor'),
      hasLength(1),
    );
  });

  test(
      'cancelled/failed reply and disabled flags schedule no extraction; failed extraction is swallowed',
      () async {
    final storage = _Storage();
    final memory = LocalMemoryService();
    await memory.init(storage);

    // Disabled when enableMemory is false.
    final backendDisabled = _MemoryExtractingInference();
    final pipelineDisabled = GenerationPipeline(
      resolveInference: (_) async => backendDisabled,
      memoryService: memory,
    );
    await pipelineDisabled.complete(
      const ChatRequest(
        modelId: 'verified-model',
        messages: [ChatRequestMessage(role: 'user', content: 'I prefer Vim.')],
      ),
      options: const GenerationOptions(
        enableMemory: false,
        enableMemoryExtraction: true,
      ),
    );
    await pipelineDisabled.waitForBackgroundCompaction();
    expect(backendDisabled.extractionRequests, isEmpty);

    // Failed reply schedules no extraction.
    final backendFailReply = _MemoryExtractingInference()..failReply = true;
    final pipelineFailReply = GenerationPipeline(
      resolveInference: (_) async => backendFailReply,
      memoryService: memory,
    );
    await expectLater(
      pipelineFailReply.complete(
        const ChatRequest(
          modelId: 'verified-model',
          messages: [
            ChatRequestMessage(role: 'user', content: 'I prefer Vim.'),
          ],
        ),
        options: const GenerationOptions(enableMemoryExtraction: true),
      ),
      throwsA(isA<InferenceError>()),
    );
    await pipelineFailReply.waitForBackgroundCompaction();
    expect(backendFailReply.extractionRequests, isEmpty);

    // Cancelled reply schedules no extraction.
    final backendCancel = _MemoryExtractingInference();
    final pipelineCancel = GenerationPipeline(
      resolveInference: (_) async => backendCancel,
      memoryService: memory,
    );
    final token = GenerationCancellationToken()..cancel();
    await expectLater(
      pipelineCancel
          .stream(
            const ChatRequest(
              modelId: 'verified-model',
              messages: [
                ChatRequestMessage(role: 'user', content: 'I prefer Vim.'),
              ],
            ),
            options: GenerationOptions(
              enableMemoryExtraction: true,
              cancellationToken: token,
            ),
          )
          .drain<void>(),
      throwsA(isA<GenerationCancelledError>()),
    );
    await pipelineCancel.waitForBackgroundCompaction();
    expect(backendCancel.extractionRequests, isEmpty);

    // Failed extraction is swallowed and saves nothing.
    final backendFailExtract = _MemoryExtractingInference()
      ..extractionError = const InferenceError('extract boom');
    final pipelineFailExtract = GenerationPipeline(
      resolveInference: (_) async => backendFailExtract,
      memoryService: memory,
    );
    final result = await pipelineFailExtract.complete(
      const ChatRequest(
        modelId: 'verified-model',
        messages: [ChatRequestMessage(role: 'user', content: 'I prefer Vim.')],
      ),
      options: const GenerationOptions(enableMemoryExtraction: true),
    );
    expect(result.text, 'Preference noted.');
    await pipelineFailExtract.waitForBackgroundCompaction();
    expect(memory.getMemories(), isEmpty);
  });

  test('attaches runtimeContext ephemerally to latest user turn only',
      () async {
    final backend = _FakeInference();
    final pipeline = GenerationPipeline(
      resolveInference: (_) async => backend,
    );
    const request = ChatRequest(
      modelId: 'verified-model',
      systemPrompt: 'You are concise.',
      messages: [
        ChatRequestMessage(role: 'user', content: 'First'),
        ChatRequestMessage(role: 'assistant', content: 'Hi'),
        ChatRequestMessage(role: 'user', content: 'What day is it?'),
      ],
    );

    await pipeline.complete(
      request,
      options: const GenerationOptions(
        runtimeContext:
            '[RUNTIME_CONTEXT]\ndate: 2026-11-28 (Saturday)\n[/RUNTIME_CONTEXT]',
      ),
    );

    expect(
        backend.received!.systemPrompt, isNot(contains('[RUNTIME_CONTEXT]')));
    expect(backend.received!.messages[0].content, 'First');
    expect(
      backend.received!.messages.last.content,
      startsWith(
          '[RUNTIME_CONTEXT]\ndate: 2026-11-28 (Saturday)\n[/RUNTIME_CONTEXT]\n\nWhat day is it?'),
    );
  });

  test(
      'Qwen3-1.7B with local llama.cpp 4096 ctx, maxTokens 1536, all default tools, and runtimeContext succeeds without ContextWindowError',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('pipeline_qwen3_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });
    File('${tempDir.path}/Qwen3-1.7B-Q4_K_M/model.gguf')
      ..createSync(recursive: true)
      ..writeAsBytesSync([...'GGUF'.codeUnits, 1, 2, 3, 4]);

    final router = LocalRuntimeRouter(
      llama: LlamaCppInferenceService(modelsDirectory: () async => tempDir),
      cactus: LocalInferenceService(),
    );
    final storage = _Storage();
    final allowed = ToolPermissionStore(storage).allowedToolsForTurn(
      personaId: 'general_assistant',
      toolsEnabled: true,
      webSearchEnabled: true,
      strictOffline: false,
    );

    final pipeline = GenerationPipeline(
      resolveInference: (_) async => router,
      toolService: ToolCallingService(),
    );

    final prepared = await pipeline.prepare(
      const ChatRequest(
        modelId: 'Qwen3-1.7B-Q4_K_M',
        systemPrompt:
            'You are a helpful, respectful, and honest local AI assistant. Always assist the user as best as you can.',
        maxTokens: 1536,
        messages: [
          ChatRequestMessage(
            role: 'user',
            content: 'Draft an email for the team sync tomorrow',
          ),
        ],
      ),
      options: GenerationOptions(
        enableTools: true,
        allowedTools: allowed,
        runtimeContext:
            '[RUNTIME_CONTEXT]\ndate: 2026-11-28 (Saturday)\ntime: 03:36 CET (UTC+01:00)\n[/RUNTIME_CONTEXT]',
      ),
    );

    expect(prepared.request.tools, isNotEmpty);
    expect(prepared.request.systemPrompt, isNot(contains('### TOOLS')));
    expect(prepared.request.maxTokens, lessThanOrEqualTo(1536));
    expect(prepared.request.maxTokens, greaterThanOrEqualTo(512));
  });

  test(
      'tight 2048 context adapts maxTokens instead of throwing ContextWindowError',
      () async {
    final storage = _Storage();
    final allowed = ToolPermissionStore(storage).allowedToolsForTurn(
      personaId: 'general_assistant',
      toolsEnabled: true,
      webSearchEnabled: false,
      strictOffline: true,
    );
    final pipeline = GenerationPipeline(
      resolveInference: (_) async => _FakeInference(),
      toolService: ToolCallingService(),
    );

    final prepared = await pipeline.prepare(
      ChatRequest(
        modelId: 'Qwen3-1.7B',
        systemPrompt: 'Helpful assistant. ' * 25,
        maxTokens: 1536,
        messages: const [
          ChatRequestMessage(role: 'user', content: 'Draft an email for work'),
        ],
      ),
      options: GenerationOptions(
        contextLength: 2048,
        enableTools: true,
        allowedTools: allowed,
        runtimeContext:
            '[RUNTIME_CONTEXT]\ndate: 2026-11-28 (Saturday)\n[/RUNTIME_CONTEXT]',
      ),
    );

    expect(prepared.request.maxTokens, lessThan(1536));
    expect(prepared.request.maxTokens, greaterThanOrEqualTo(128));
    expect(
      ContextBudgetManager().estimateTokens(
        prepared.request.systemPrompt ?? '',
        modelId: 'Qwen3-1.7B',
      ),
      lessThan(2048),
    );
  });

  group('skill index', () {
    const skillIndex = ['- webdesign: Build a small web page'];
    const activeSkill = 'Web design (/webdesign)\nUse semantic HTML.';

    Future<String> systemPromptFor(GenerationOptions options) async {
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => _FakeInference(),
        toolService: ToolCallingService(),
      );
      final prepared = await pipeline.prepare(
        const ChatRequest(
          modelId: 'verified-model',
          messages: [ChatRequestMessage(role: 'user', content: 'Hello')],
        ),
        options: options,
      );
      return prepared.request.systemPrompt ?? '';
    }

    test('is left out when tools are off', () async {
      final prompt = await systemPromptFor(
        GenerationOptions(
          enableTools: false,
          skillIndexEntries: skillIndex,
          skillInstructions: const [activeSkill],
        ),
      );
      expect(prompt, isNot(contains('load_skill')));
      expect(prompt, isNot(contains('webdesign: Build a small web page')));
      expect(prompt, contains('Use semantic HTML.'));
    });

    test('is left out when load_skill is not among the allowed tools',
        () async {
      final prompt = await systemPromptFor(
        GenerationOptions(
          enableTools: true,
          allowedTools: const {'calculator'},
          skillIndexEntries: skillIndex,
          skillInstructions: const [activeSkill],
        ),
      );
      expect(prompt, isNot(contains('load_skill')));
      expect(prompt, isNot(contains('webdesign: Build a small web page')));
      expect(prompt, contains('Use semantic HTML.'));
    });

    test('is included when load_skill is offered', () async {
      final prompt = await systemPromptFor(
        GenerationOptions(
          enableTools: true,
          allowedTools: const {'calculator', 'load_skill'},
          skillIndexEntries: skillIndex,
        ),
      );
      expect(
        prompt,
        contains(
            'Call load_skill(skill_id) when a task matches a skill below:\n'
            '- webdesign: Build a small web page'),
      );
    });
  });

  test(
      'stream yields thinking and prose tokens incrementally with tools enabled',
      () async {
    final backend = _ChunkedToolAndProseInference();
    final events = <GenerationToolEvent>[];
    final pipeline = GenerationPipeline(
      resolveInference: (_) async => backend,
      toolService: ToolCallingService(),
    );

    final chunks = await pipeline
        .stream(
          const ChatRequest(
            modelId: 'verified-model',
            messages: [
              ChatRequestMessage(role: 'user', content: 'What is 3*4?'),
            ],
          ),
          options: GenerationOptions(
            enableTools: true,
            allowedTools: {'calculator'},
            onToolEvent: (event) async => events.add(event),
          ),
        )
        .map((t) => t.text)
        .toList();

    final joined = chunks.join();
    expect(chunks.length, greaterThan(2));
    expect(joined, contains('<think>Let me compute this.</think>'));
    expect(joined, contains('<think>Got 12.</think>'));
    expect(joined, endsWith('The answer is 12.'));
    expect(joined, isNot(contains('"tool":"calculator"')));
    expect(events.map((e) => e.type), [
      GenerationToolEventType.call,
      GenerationToolEventType.result,
    ]);
  });
}
