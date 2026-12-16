import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as p;
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/handoff_snapshot.dart';
import 'package:pocketllm_lite/services/context_compactor.dart';
import 'package:pocketllm_lite/services/generation_pipeline.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/llama_cpp_inference_service.dart';

String _validSnapshotJson({
  String goal = 'Ship background compaction',
  List<String> decisions = const ['Keep first token fast'],
}) =>
    jsonEncode({
      'goal': goal,
      'constraints': const ['One local generation at a time'],
      'decisions': decisions,
      'progress': const ['Analyzed pipeline'],
      'openQuestions': const <String>[],
    });

List<ChatRequestMessage> _turns(int count, {int repeatWords = 20}) =>
    List.generate(
      count,
      (i) => ChatRequestMessage(
        role: i.isEven ? 'user' : 'assistant',
        content: 'Turn $i ${'context filler word ' * repeatWords}',
      ),
    );

List<ChatMessage> _toChatMessages(List<ChatRequestMessage> list) => [
      for (var i = 0; i < list.length; i++)
        ChatMessage(
          role: list[i].role,
          content: list[i].content,
          timestamp: DateTime.utc(2026, 12, 16, 0, i),
        ),
    ];

bool _isSummarizerRequest(ChatRequest request) {
  final sys = request.systemPrompt ?? '';
  return request.responseFormat != null || sys.startsWith('Summarize');
}

class _MemorySummaryRepo extends RollingSummaryRepository {
  final Map<String, CompactionCheckpoint> checkpoints = {};
  int saveCount = 0;

  @override
  Future<String?> load(String conversationId) async =>
      checkpoints[conversationId]?.summary;

  @override
  Future<void> save(String conversationId, String summary) async {
    saveCount++;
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
    saveCount++;
    checkpoints[conversationId] = checkpoint;
  }
}

/// Single-slot fake inference service that throws [alreadyGeneratingError] if a
/// second call overlaps an active stream, and lets tests pause or fail
/// summarizer calls deterministically.
class _SingleSlotFakeInference implements InferenceService {
  bool isGenerating = false;
  final List<ChatRequest> requests = [];
  final List<String> callOrder = [];

  String replyText = 'Foreground reply.';
  String? snapshotJson;
  Object? summarizerError;
  bool failReply = false;
  Completer<void>? summarizerStarted;
  Completer<void>? summarizerRelease;
  Completer<void>? replySecondTokenGate;
  Completer<void>? replyFirstTokenEmitted;
  bool summarizerCancelled = false;

  @override
  Stream<ChatToken> chatStream(ChatRequest request) {
    final controller = StreamController<ChatToken>();
    final isSum = _isSummarizerRequest(request);
    requests.add(request);
    callOrder.add(isSum ? 'summarizer' : 'reply');

    if (isGenerating) {
      controller.addError(LlamaCppInferenceService.alreadyGeneratingError);
      controller.close();
      return controller.stream;
    }

    isGenerating = true;
    var cancelled = false;
    controller.onCancel = () async {
      cancelled = true;
      if (isSum) summarizerCancelled = true;
      isGenerating = false;
    };

    () async {
      try {
        if (isSum) {
          if (summarizerStarted != null && !summarizerStarted!.isCompleted) {
            summarizerStarted!.complete();
          }
          if (summarizerRelease != null) {
            await summarizerRelease!.future;
          }
          if (cancelled || controller.isClosed) return;
          if (summarizerError != null) {
            controller.addError(summarizerError!);
            return;
          }
          controller.add(
            ChatToken(text: snapshotJson ?? _validSnapshotJson()),
          );
        } else {
          if (failReply) {
            controller.addError(const InferenceError('reply boom'));
            return;
          }
          controller.add(ChatToken(text: replyText));
          if (replyFirstTokenEmitted != null &&
              !replyFirstTokenEmitted!.isCompleted) {
            replyFirstTokenEmitted!.complete();
          }
          if (replySecondTokenGate != null) {
            await replySecondTokenGate!.future;
            if (cancelled || controller.isClosed) return;
            controller.add(const ChatToken(text: ' more'));
          }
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

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [];

  @override
  Future<InferenceMetrics> getMetrics() async => const InferenceMetrics(
        completionTokens: 4,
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
}

class _CloudHintFakeInference extends _SingleSlotFakeInference
    implements ContextWindowHint {
  @override
  final int contextWindow;

  _CloudHintFakeInference({this.contextWindow = 1024});
}

class _PreemptibleFakeEngine implements LlamaEngine {
  _PreemptibleFakeEngine({
    required this.onCreate,
  });

  final Stream<LlamaCompletionChunk> Function(
    List<LlamaChatMessage> messages,
    Map<String, dynamic>? responseFormat,
  ) onCreate;

  int cancelCalls = 0;
  bool disposed = false;
  void Function()? activeCancelHook;

  @override
  Future<int> getTokenCount(String text) async => (text.length / 4).ceil();

  @override
  Stream<LlamaCompletionChunk> create(
    List<LlamaChatMessage> messages, {
    GenerationParams? params,
    List<ToolDefinition>? tools,
    ToolChoice? toolChoice,
    bool parallelToolCalls = false,
    bool enableThinking = true,
    Map<String, dynamic>? responseFormat,
    String? sourceLangCode,
    String? targetLangCode,
    Map<String, dynamic>? chatTemplateKwargs,
    DateTime? templateNow,
  }) =>
      onCreate(messages, responseFormat);

  @override
  void cancelGeneration() {
    cancelCalls++;
    activeCancelHook?.call();
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

LlamaCompletionChunk _chunk(String text, {String? finishReason}) =>
    LlamaCompletionChunk(
      id: 'fake',
      object: 'chat.completion.chunk',
      created: 0,
      model: 'fake',
      choices: [
        LlamaCompletionChunkChoice(
          index: 0,
          delta: LlamaCompletionChunkDelta(content: text),
          finishReason: finishReason,
        ),
      ],
    );

void main() {
  group('Proactive background compaction', () {
    test(
        'over 75% but fits: summarizer is not called before first token, runs after reply, and saves checkpoint preserving user edits',
        () async {
      final repo = _MemorySummaryRepo();
      final backend = _SingleSlotFakeInference()
        ..summarizerStarted = Completer<void>()
        ..summarizerRelease = Completer<void>();

      // Existing checkpoint with a user-edited goal that must survive.
      final prior = CompactionCheckpoint(
        summary: '### HANDOFF\nGoal: User goal',
        compactedMessageCount: 2,
        updatedAt: DateTime.utc(2026, 12, 16, 0, 0),
        snapshot: HandoffSnapshot(
          goal: 'User goal',
          editedByUser: const {HandoffField.goal},
          updatedAt: DateTime.utc(2026, 12, 16, 0, 0),
        ),
      );
      repo.checkpoints['conv-75'] = prior;

      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        summaryRepository: repo,
      );

      // 8 turns total: turns 0..1 already compacted, turns 2..7 (~6 * 133 ≈ 798)
      // plus prior summary (~19) > 75% of 1024 (768), yet fits with 128 reservation.
      final messages = _turns(8, repeatWords: 24);
      final events = <CompactionEvent>[];

      final tokens = <String>[];
      await for (final token in pipeline.stream(
        ChatRequest(
          modelId: 'local-model',
          maxTokens: 128,
          messages: messages,
        ),
        options: GenerationOptions(
          contextLength: 1024,
          conversationId: 'conv-75',
          enableMemory: false,
          onCompactionEvent: events.add,
        ),
      )) {
        if (tokens.isEmpty) {
          // Before the first token, summarizer must NOT have been called.
          expect(backend.callOrder, ['reply']);
        }
        tokens.add(token.text);
      }

      // Stream completed WITHOUT waiting on summarizerRelease!
      expect(tokens.join(), 'Foreground reply.');
      expect(backend.summarizerRelease!.isCompleted, isFalse);
      // Background compaction must not emit foreground UI compaction events.
      expect(events, isEmpty);

      // Background summarizer starts after the reply completes.
      await backend.summarizerStarted!.future;
      expect(backend.callOrder, ['reply', 'summarizer']);
      expect(backend.requests.last.isBackground, isTrue);

      // Let background summarizer finish and verify checkpoint persistence.
      backend.summarizerRelease!.complete();
      await pipeline.waitForBackgroundCompaction();

      final saved = repo.checkpoints['conv-75']!;
      expect(saved.compactedMessageCount, greaterThan(2));
      expect(saved.snapshot, isNotNull);
      // User-edited field was preserved across background compaction.
      expect(saved.snapshot!.goal, 'User goal');
      expect(saved.snapshot!.isEdited(HandoffField.goal), isTrue);
      expect(saved.snapshot!.decisions, ['Keep first token fast']);
      expect(events, isEmpty);
    });

    test('saves when the chat persists the user turn only after the reply',
        () async {
      final repo = _MemorySummaryRepo();
      final backend = _SingleSlotFakeInference()
        ..summarizerStarted = Completer<void>()
        ..summarizerRelease = Completer<void>();
      repo.checkpoints['conv-late'] = CompactionCheckpoint(
        summary: '### HANDOFF\nGoal: User goal',
        compactedMessageCount: 3,
        updatedAt: DateTime.utc(2026, 12, 16),
      );

      final messages = _turns(9, repeatWords: 24);
      var stored = _toChatMessages(messages.sublist(0, 8));
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        summaryRepository: repo,
        conversationSnapshotLoader: (_) => stored,
      );

      await pipeline
          .stream(
            ChatRequest(
              modelId: 'local-model',
              maxTokens: 128,
              messages: messages,
            ),
            options: const GenerationOptions(
              contextLength: 1024,
              conversationId: 'conv-late',
              enableMemory: false,
            ),
          )
          .drain<void>();

      await backend.summarizerStarted!.future;
      stored = [
        ..._toChatMessages(messages),
        ChatMessage(
          role: 'assistant',
          content: backend.replyText,
          timestamp: DateTime.utc(2026, 12, 16, 1),
        ),
      ];
      backend.summarizerRelease!.complete();
      await pipeline.waitForBackgroundCompaction();

      expect(
        repo.checkpoints['conv-late']!.compactedMessageCount,
        greaterThan(3),
      );
    });

    test('does not fit: summarizer runs synchronously before reply as today',
        () async {
      final repo = _MemorySummaryRepo();
      final backend = _SingleSlotFakeInference();
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        summaryRepository: repo,
      );
      final events = <CompactionEvent>[];

      // 14 long turns clearly overflow a 1024-token window.
      final messages = _turns(14, repeatWords: 35);
      final result = await pipeline.complete(
        ChatRequest(
          modelId: 'local-model',
          maxTokens: 128,
          messages: messages,
        ),
        options: GenerationOptions(
          contextLength: 1024,
          conversationId: 'conv-overflow',
          enableMemory: false,
          onCompactionEvent: events.add,
        ),
      );
      await pipeline.waitForBackgroundCompaction();

      expect(result.text, 'Foreground reply.');
      // Summarizer ran BEFORE the reply, and did not run a second time after.
      expect(backend.callOrder, ['summarizer', 'reply']);
      expect(backend.requests.first.isBackground, isFalse);
      expect(events.first.isRunning, isTrue);
      expect(events.last.isRunning, isFalse);
      expect(events.last.status, CompactionStatus.compacted);
      expect(repo.checkpoints['conv-overflow']?.snapshot, isNotNull);
    });

    test('forceCompaction: summarizes synchronously before reply unchanged',
        () async {
      final repo = _MemorySummaryRepo();
      final backend = _SingleSlotFakeInference();
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        summaryRepository: repo,
      );
      final events = <CompactionEvent>[];

      // Short history well below 75%.
      final result = await pipeline.complete(
        ChatRequest(
          modelId: 'local-model',
          maxTokens: 128,
          messages: _turns(6, repeatWords: 4),
        ),
        options: GenerationOptions(
          contextLength: 4096,
          conversationId: 'conv-force',
          forceCompaction: true,
          enableMemory: false,
          onCompactionEvent: events.add,
        ),
      );
      await pipeline.waitForBackgroundCompaction();

      expect(result.text, 'Foreground reply.');
      expect(backend.callOrder, ['summarizer', 'reply']);
      expect(events.first.isRunning, isTrue);
      expect(events.last.isRunning, isFalse);
      expect(events.last.status, CompactionStatus.compacted);
      expect(repo.checkpoints['conv-force']?.snapshot, isNotNull);
    });

    test(
        'new foreground request while background job is mid-summary cancels job, succeeds, and writes no checkpoint',
        () async {
      final repo = _MemorySummaryRepo();
      final backend = _SingleSlotFakeInference()
        ..summarizerStarted = Completer<void>()
        ..summarizerRelease = Completer<void>();
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        summaryRepository: repo,
      );

      // 7 turns * ~117 ≈ 819 tokens: > 75% of 1024 (768), yet fits in 1024 - 128 (896).
      final messages = _turns(7, repeatWords: 21);
      final first = await pipeline.complete(
        ChatRequest(modelId: 'local-model', maxTokens: 128, messages: messages),
        options: const GenerationOptions(
          contextLength: 1024,
          conversationId: 'conv-preempt',
          enableMemory: false,
        ),
      );
      expect(first.text, 'Foreground reply.');

      // Wait until the background summarizer is actively holding the runtime.
      await backend.summarizerStarted!.future;
      expect(backend.isGenerating, isTrue);

      // New foreground call (e.g. title generation or next chat turn) arrives
      // while summarizerRelease is STILL incomplete.
      backend.replyText = 'Second foreground reply.';
      final second = await pipeline.complete(
        const ChatRequest(
          modelId: 'local-model',
          maxTokens: 64,
          messages: [ChatRequestMessage(role: 'user', content: 'Short title')],
        ),
        options: const GenerationOptions(
          enableMemory: false,
          enableTools: false,
        ),
      );

      expect(second.text, 'Second foreground reply.');
      expect(backend.summarizerCancelled, isTrue);
      expect(repo.checkpoints['conv-preempt'], isNull);
      expect(repo.saveCount, 0);

      // Even if the old release gate resolves later, nothing is persisted.
      backend.summarizerRelease!.complete();
      await pipeline.waitForBackgroundCompaction();
      expect(repo.checkpoints['conv-preempt'], isNull);
      expect(repo.saveCount, 0);
    });

    test(
        'direct LlamaCppInferenceService foreground call and model unload preempt background compaction cleanly',
        () async {
      final root =
          await Directory.systemTemp.createTemp('bg_preempt_llama_test_');
      addTearDown(() async {
        if (await root.exists()) await root.delete(recursive: true);
      });
      File(p.join(root.path, 'model-a.gguf'))
        ..createSync(recursive: true)
        ..writeAsBytesSync([...'GGUF'.codeUnits, ...List.filled(16, 1)]);
      File(p.join(root.path, 'model-b.gguf'))
        ..createSync(recursive: true)
        ..writeAsBytesSync([...'GGUF'.codeUnits, ...List.filled(16, 1)]);

      final bgStarted = Completer<void>();
      late final _PreemptibleFakeEngine engineA;
      engineA = _PreemptibleFakeEngine(
        onCreate: (messages, responseFormat) {
          if (responseFormat != null) {
            final controller = StreamController<LlamaCompletionChunk>();
            engineA.activeCancelHook = () {
              if (!controller.isClosed) controller.close();
            };
            controller.onCancel = () {
              if (!controller.isClosed) controller.close();
            };
            if (!bgStarted.isCompleted) bgStarted.complete();
            return controller.stream;
          }
          return Stream.value(_chunk('Direct ok', finishReason: 'stop'));
        },
      );
      final engineB = _PreemptibleFakeEngine(
        onCreate: (_, __) =>
            Stream.value(_chunk('Model B', finishReason: 'stop')),
      );

      final llama = LlamaCppInferenceService(
        contextSize: 1024,
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            path.contains('model-b') ? engineB : engineA,
      );
      final repo = _MemorySummaryRepo();
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => llama,
        summaryRepository: repo,
      );

      // 7 turns * ~110 ≈ 770 tokens: > 75% of 960 (720), yet fits in 960 - 128 (832).
      final messages = _turns(7, repeatWords: 20);
      final first = await pipeline.complete(
        ChatRequest(modelId: 'model-a', maxTokens: 128, messages: messages),
        options: const GenerationOptions(
          conversationId: 'conv-llama',
          enableMemory: false,
        ),
      );
      expect(first.text, 'Direct ok');

      // Background compaction is now inside LlamaCppInferenceService.chatStream.
      await bgStarted.future;
      expect(llama.isGenerating, isTrue);
      expect(llama.isBackgroundGenerating, isTrue);

      // Direct caller (like BenchmarkScreen, bypassing GenerationPipeline)
      // invokes llama.chatStream directly: must preempt & succeed.
      final directOut = await llama
          .chatStream(
            const ChatRequest(
              modelId: 'model-a',
              maxTokens: 32,
              messages: [ChatRequestMessage(role: 'user', content: 'Bench')],
            ),
          )
          .map((t) => t.text)
          .join();
      expect(directOut, 'Direct ok');
      expect(llama.isGenerating, isFalse);
      expect(llama.isBackgroundGenerating, isFalse);
      expect(engineA.cancelCalls, greaterThanOrEqualTo(1));
      await pipeline.waitForBackgroundCompaction();
      expect(repo.checkpoints['conv-llama'], isNull);

      // Model switch (loadModel to model-b) and unloadModel also preempt cleanly.
      final bgStarted2 = Completer<void>();
      late final _PreemptibleFakeEngine engineA2;
      engineA2 = _PreemptibleFakeEngine(
        onCreate: (messages, responseFormat) {
          if (responseFormat != null) {
            final controller = StreamController<LlamaCompletionChunk>();
            engineA2.activeCancelHook = () {
              if (!controller.isClosed) controller.close();
            };
            controller.onCancel = () {
              if (!controller.isClosed) controller.close();
            };
            if (!bgStarted2.isCompleted) bgStarted2.complete();
            return controller.stream;
          }
          return Stream.value(_chunk('Turn 2 ok', finishReason: 'stop'));
        },
      );
      final llama2 = LlamaCppInferenceService(
        contextSize: 1024,
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            path.contains('model-b') ? engineB : engineA2,
      );
      final pipeline2 = GenerationPipeline(
        resolveInference: (_) async => llama2,
        summaryRepository: repo,
      );
      await pipeline2.complete(
        ChatRequest(modelId: 'model-a', maxTokens: 128, messages: messages),
        options: const GenerationOptions(
          conversationId: 'conv-switch',
          enableMemory: false,
        ),
      );
      await bgStarted2.future;
      expect(llama2.isBackgroundGenerating, isTrue);

      await llama2.loadModel('model-b');
      expect(llama2.loadedModelId, 'model-b');
      expect(llama2.isGenerating, isFalse);
      expect(llama2.isBackgroundGenerating, isFalse);
      expect(engineA2.cancelCalls, greaterThanOrEqualTo(1));
      await pipeline2.waitForBackgroundCompaction();
      expect(repo.checkpoints['conv-switch'], isNull);

      // Foreground call on a different service (e.g. cloud) also preempts local bg job.
      final bgStarted3 = Completer<void>();
      late final _PreemptibleFakeEngine engineA3;
      engineA3 = _PreemptibleFakeEngine(
        onCreate: (messages, responseFormat) {
          if (responseFormat != null) {
            final controller = StreamController<LlamaCompletionChunk>();
            engineA3.activeCancelHook = () {
              if (!controller.isClosed) controller.close();
            };
            controller.onCancel = () {
              if (!controller.isClosed) controller.close();
            };
            if (!bgStarted3.isCompleted) bgStarted3.complete();
            return controller.stream;
          }
          return Stream.value(_chunk('Turn 3 ok', finishReason: 'stop'));
        },
      );
      final llama3 = LlamaCppInferenceService(
        contextSize: 1024,
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            engineA3,
      );
      final cloud = _CloudHintFakeInference(contextWindow: 4096)
        ..replyText = 'Cloud ok';
      final pipeline3 = GenerationPipeline(
        resolveInference: (id) async =>
            id.startsWith('chatgpt:') ? cloud : llama3,
        summaryRepository: repo,
      );
      await pipeline3.complete(
        ChatRequest(modelId: 'model-a', maxTokens: 128, messages: messages),
        options: const GenerationOptions(
          conversationId: 'conv-cross',
          enableMemory: false,
        ),
      );
      await bgStarted3.future;
      expect(llama3.isBackgroundGenerating, isTrue);

      final cloudOut = await pipeline3.complete(
        const ChatRequest(
          modelId: 'chatgpt:gpt-5',
          maxTokens: 64,
          messages: [ChatRequestMessage(role: 'user', content: 'Hi cloud')],
        ),
        options: const GenerationOptions(enableMemory: false),
      );
      expect(cloudOut.text, 'Cloud ok');
      expect(llama3.isGenerating, isFalse);
      expect(llama3.isBackgroundGenerating, isFalse);
      expect(engineA3.cancelCalls, greaterThanOrEqualTo(1));
      await pipeline3.waitForBackgroundCompaction();
      expect(repo.checkpoints['conv-cross'], isNull);

      // unloadModel also preempts cleanly without leaving isGenerating true.
      final bgStarted4 = Completer<void>();
      late final _PreemptibleFakeEngine engineA4;
      engineA4 = _PreemptibleFakeEngine(
        onCreate: (messages, responseFormat) {
          if (responseFormat != null) {
            final controller = StreamController<LlamaCompletionChunk>();
            engineA4.activeCancelHook = () {
              if (!controller.isClosed) controller.close();
            };
            controller.onCancel = () {
              if (!controller.isClosed) controller.close();
            };
            if (!bgStarted4.isCompleted) bgStarted4.complete();
            return controller.stream;
          }
          return Stream.value(_chunk('Turn 4 ok', finishReason: 'stop'));
        },
      );
      final llama4 = LlamaCppInferenceService(
        contextSize: 1024,
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            engineA4,
      );
      final pipeline4 = GenerationPipeline(
        resolveInference: (_) async => llama4,
        summaryRepository: repo,
      );
      await pipeline4.complete(
        ChatRequest(modelId: 'model-a', maxTokens: 128, messages: messages),
        options: const GenerationOptions(
          conversationId: 'conv-unload',
          enableMemory: false,
        ),
      );
      await bgStarted4.future;
      await llama4.unloadModel('model-a');
      expect(llama4.hasLoadedModel, isFalse);
      expect(llama4.isGenerating, isFalse);
      expect(llama4.isBackgroundGenerating, isFalse);
      await pipeline4.waitForBackgroundCompaction();
      expect(repo.checkpoints['conv-unload'], isNull);
    });

    test('summarizer throws in background: no checkpoint, no error surfaced',
        () async {
      final repo = _MemorySummaryRepo();
      final backend = _SingleSlotFakeInference()
        ..summarizerError = const InferenceError('oom during summary');
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        summaryRepository: repo,
      );

      final result = await pipeline.complete(
        ChatRequest(
          modelId: 'local-model',
          maxTokens: 128,
          messages: _turns(7, repeatWords: 21),
        ),
        options: const GenerationOptions(
          contextLength: 1024,
          conversationId: 'conv-err',
          enableMemory: false,
        ),
      );

      expect(result.text, 'Foreground reply.');
      await pipeline.waitForBackgroundCompaction();
      expect(backend.callOrder, ['reply', 'summarizer', 'summarizer']);
      expect(repo.checkpoints['conv-err'], isNull);
      expect(repo.saveCount, 0);
    });

    test(
        'messages edited, conversation deleted, or newer checkpoint during job discards result',
        () async {
      // Case 1: message edited mid-job.
      final repo = _MemorySummaryRepo();
      final backend = _SingleSlotFakeInference()
        ..summarizerStarted = Completer<void>()
        ..summarizerRelease = Completer<void>();

      final initialTurns = _turns(7, repeatWords: 21);
      List<ChatMessage>? storedMessages = _toChatMessages(initialTurns);

      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        summaryRepository: repo,
        conversationSnapshotLoader: (_) => storedMessages,
      );

      await pipeline.complete(
        ChatRequest(
          modelId: 'local-model',
          maxTokens: 128,
          messages: initialTurns,
        ),
        options: const GenerationOptions(
          contextLength: 1024,
          conversationId: 'conv-edit',
          enableMemory: false,
        ),
      );

      await backend.summarizerStarted!.future;
      // Edit an earlier message while background compaction is running.
      storedMessages = [
        storedMessages[0]
            .copyWith(content: 'Edited first turn', isEdited: true),
        ...storedMessages.sublist(1),
      ];
      backend.summarizerRelease!.complete();
      await pipeline.waitForBackgroundCompaction();

      expect(repo.checkpoints['conv-edit'], isNull);
      expect(repo.saveCount, 0);

      // Case 2: conversation deleted mid-job.
      final backend2 = _SingleSlotFakeInference()
        ..summarizerStarted = Completer<void>()
        ..summarizerRelease = Completer<void>();
      storedMessages = _toChatMessages(initialTurns);
      final pipeline2 = GenerationPipeline(
        resolveInference: (_) async => backend2,
        summaryRepository: repo,
        conversationSnapshotLoader: (_) => storedMessages,
      );

      await pipeline2.complete(
        ChatRequest(
          modelId: 'local-model',
          maxTokens: 128,
          messages: initialTurns,
        ),
        options: const GenerationOptions(
          contextLength: 1024,
          conversationId: 'conv-del',
          enableMemory: false,
        ),
      );
      await backend2.summarizerStarted!.future;
      storedMessages = null;
      backend2.summarizerRelease!.complete();
      await pipeline2.waitForBackgroundCompaction();

      expect(repo.checkpoints['conv-del'], isNull);

      // Case 3: newer checkpoint written mid-job (e.g. user edited snapshot).
      final backend3 = _SingleSlotFakeInference()
        ..summarizerStarted = Completer<void>()
        ..summarizerRelease = Completer<void>();
      storedMessages = _toChatMessages(initialTurns);
      final pipeline3 = GenerationPipeline(
        resolveInference: (_) async => backend3,
        summaryRepository: repo,
        conversationSnapshotLoader: (_) => storedMessages,
      );

      await pipeline3.complete(
        ChatRequest(
          modelId: 'local-model',
          maxTokens: 128,
          messages: initialTurns,
        ),
        options: const GenerationOptions(
          contextLength: 1024,
          conversationId: 'conv-newer',
          enableMemory: false,
        ),
      );
      await backend3.summarizerStarted!.future;
      final newer = CompactionCheckpoint(
        summary: 'User-edited newer checkpoint',
        compactedMessageCount: 4,
        updatedAt: DateTime.utc(2026, 12, 16, 12, 0),
      );
      repo.checkpoints['conv-newer'] = newer;
      backend3.summarizerRelease!.complete();
      await pipeline3.waitForBackgroundCompaction();

      expect(repo.checkpoints['conv-newer']!.summary,
          'User-edited newer checkpoint');
    });

    test('cancelled or failed reply starts no background job', () async {
      // Cancelled mid-stream via cancellationToken.
      final repo = _MemorySummaryRepo();
      final backend = _SingleSlotFakeInference()
        ..replyFirstTokenEmitted = Completer<void>()
        ..replySecondTokenGate = Completer<void>();
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        summaryRepository: repo,
      );
      final cancel = GenerationCancellationToken();

      final streamFuture = expectLater(
        () async {
          await for (final _ in pipeline.stream(
            ChatRequest(
              modelId: 'local-model',
              maxTokens: 128,
              messages: _turns(7, repeatWords: 21),
            ),
            options: GenerationOptions(
              contextLength: 1024,
              conversationId: 'conv-cancel',
              enableMemory: false,
              cancellationToken: cancel,
            ),
          )) {
            cancel.cancel();
            backend.replySecondTokenGate!.complete();
          }
        },
        throwsA(isA<GenerationCancelledError>()),
      );
      await streamFuture;
      await pipeline.waitForBackgroundCompaction();

      expect(backend.callOrder, ['reply']);
      expect(repo.checkpoints['conv-cancel'], isNull);

      // Failed reply starts no background job.
      final backendFail = _SingleSlotFakeInference()..failReply = true;
      final pipelineFail = GenerationPipeline(
        resolveInference: (_) async => backendFail,
        summaryRepository: repo,
      );
      await expectLater(
        pipelineFail.complete(
          ChatRequest(
            modelId: 'local-model',
            maxTokens: 128,
            messages: _turns(7, repeatWords: 21),
          ),
          options: const GenerationOptions(
            contextLength: 1024,
            conversationId: 'conv-fail',
            enableMemory: false,
          ),
        ),
        throwsA(isA<InferenceError>()),
      );
      await pipelineFail.waitForBackgroundCompaction();
      expect(backendFail.callOrder, ['reply']);
      expect(repo.checkpoints['conv-fail'], isNull);
    });

    test(
        'one-shot, missing conversationId, and cloud model below 75% pre-reply do not start background compaction',
        () async {
      final repo = _MemorySummaryRepo();
      final backend = _SingleSlotFakeInference();
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        summaryRepository: repo,
      );

      // No conversationId.
      await pipeline.complete(
        ChatRequest(
          modelId: 'local-model',
          maxTokens: 128,
          messages: _turns(7, repeatWords: 21),
        ),
        options: const GenerationOptions(
          contextLength: 1024,
          enableMemory: false,
        ),
      );
      await pipeline.waitForBackgroundCompaction();
      expect(backend.callOrder, ['reply']);

      // Explicit one-shot opt-out (enableBackgroundCompaction: false).
      await pipeline.complete(
        ChatRequest(
          modelId: 'local-model',
          maxTokens: 128,
          messages: _turns(7, repeatWords: 21),
        ),
        options: const GenerationOptions(
          contextLength: 1024,
          conversationId: 'conv-oneshot',
          enableBackgroundCompaction: false,
          enableMemory: false,
        ),
      );
      await pipeline.waitForBackgroundCompaction();
      expect(backend.callOrder, ['reply', 'reply']);
      expect(repo.checkpoints['conv-oneshot'], isNull);

      // Cloud model below 75% pre-reply whose reply pushes total > 75% must
      // not trigger a surprise extra paid request.
      final cloud = _CloudHintFakeInference(contextWindow: 1024)
        ..replyText = 'long cloud reply ' * 120;
      final cloudPipeline = GenerationPipeline(
        resolveInference: (_) async => cloud,
        summaryRepository: repo,
      );
      await cloudPipeline.complete(
        ChatRequest(
          modelId: 'chatgpt:gpt-5',
          maxTokens: 512,
          messages: _turns(4, repeatWords: 12),
        ),
        options: const GenerationOptions(
          conversationId: 'conv-cloud-under',
          enableMemory: false,
        ),
      );
      await cloudPipeline.waitForBackgroundCompaction();
      expect(cloud.callOrder, ['reply']);
      expect(repo.checkpoints['conv-cloud-under'], isNull);
    });
  });
}
