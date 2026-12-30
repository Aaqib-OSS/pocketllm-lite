import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as p;
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/services/context_budget_manager.dart';
import 'package:pocketllm_lite/services/context_compactor.dart';
import 'package:pocketllm_lite/services/generation_pipeline.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/llama_cpp_inference_service.dart';
import 'package:pocketllm_lite/services/token_counter.dart';
import 'package:pocketllm_lite/services/tool_calling_service.dart'
    show ToolCallingService;

class _TokenizingFakeEngine implements LlamaEngine {
  _TokenizingFakeEngine({
    this.replyText = 'ok',
    this.tokensPerChar = 0.5,
    this.throwOnTokenize,
    this.streamGate,
  });

  final String replyText;
  final double tokensPerChar;
  final Object? throwOnTokenize;
  final Completer<void>? streamGate;

  int tokenizeCalls = 0;
  final List<String> tokenizedTexts = [];
  List<LlamaChatMessage>? lastMessages;
  List<ToolDefinition>? lastTools;
  bool disposed = false;

  @override
  Future<int> getTokenCount(String text) async {
    tokenizeCalls++;
    tokenizedTexts.add(text);
    if (throwOnTokenize != null) throw throwOnTokenize!;
    return (text.length * tokensPerChar).ceil();
  }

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
  }) async* {
    lastMessages = messages;
    lastTools = tools;
    if (streamGate != null) {
      yield LlamaCompletionChunk(
        id: 'fake-1a',
        object: 'chat.completion.chunk',
        created: 0,
        model: 'fake',
        choices: [
          LlamaCompletionChunkChoice(
            index: 0,
            delta: LlamaCompletionChunkDelta(content: 'part1-'),
          ),
        ],
      );
      await streamGate!.future;
    }
    yield LlamaCompletionChunk(
      id: 'fake-1',
      object: 'chat.completion.chunk',
      created: 0,
      model: 'fake',
      choices: [
        LlamaCompletionChunkChoice(
          index: 0,
          delta: LlamaCompletionChunkDelta(content: replyText),
          finishReason: 'stop',
        ),
      ],
    );
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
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
      updatedAt: DateTime.utc(2026),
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

void main() {
  test('only text that is far from filling the window surely fits', () {
    final text = 'x' * 3000;
    expect(TokenCounter.surelyFit([text], room: 2000), isTrue);
    expect(TokenCounter.surelyFit([text], room: 1200), isFalse);
    expect(TokenCounter.surelyFit([text, text], room: 2000), isFalse);
    expect(TokenCounter.surelyFit(['語' * 1000], room: 800), isFalse);
    expect(TokenCounter.surelyFit(const [], room: -1), isTrue);
  });

  group('TokenCounter', () {
    test('uses exact counts, caches them, and invalidates on scope change',
        () async {
      var calls = 0;
      var multiplier = 1;
      final counter = TokenCounter(
        exactCounter: (text) async {
          calls++;
          return text.length * multiplier;
        },
        cacheScopeKey: 'model-a#1',
      );

      expect(await counter.count('hello'), 5);
      expect(await counter.count('hello'), 5);
      expect(counter.countSync('hello'), 5);
      expect(calls, 1);
      expect(counter.cacheLength, 1);

      // Switching model scope clears cached counts and re-tokenizes.
      multiplier = 2;
      counter.ensureScope('model-b#2');
      expect(counter.cacheLength, 0);
      expect(await counter.count('hello'), 10);
      expect(calls, 2);
    });

    test('bounds cache by entry count and character budget with LRU eviction',
        () async {
      var calls = 0;
      final counter = TokenCounter(
        exactCounter: (text) async {
          calls++;
          return text.length;
        },
        maxCacheEntries: 3,
        maxCacheChars: 20,
      );

      await counter.count('aaaaa'); // 5
      await counter.count('bbbbb'); // 10
      await counter.count('ccccc'); // 15
      expect(counter.cacheLength, 3);

      // Touch 'aaaaa' so 'bbbbb' becomes least-recently-used.
      await counter.count('aaaaa');
      expect(calls, 3);

      await counter.count('ddddd'); // evicts 'bbbbb'
      expect(counter.cacheLength, 3);
      await counter.count('aaaaa'); // still cached
      expect(calls, 4);
      await counter.count('bbbbb'); // evicted -> re-tokenized
      expect(calls, 5);
    });

    test('falls back to conservative estimate on any tokenizer error',
        () async {
      final throwing = TokenCounter(
        exactCounter: (_) async => throw StateError('native error'),
        defaultModelId: 'qwen3-1.7b',
      );
      expect(
        await throwing.count('hello world'),
        TokenCounter.estimateText('hello world', modelId: 'qwen3-1.7b'),
      );
      expect(throwing.cacheLength, 0);

      var unsupportedCalls = 0;
      final unsupported = TokenCounter(
        exactCounter: (_) async {
          unsupportedCalls++;
          throw UnsupportedError('not supported');
        },
      );
      expect(
        await unsupported.count('first'),
        TokenCounter.estimateText('first'),
      );
      expect(
        await unsupported.count('second'),
        TokenCounter.estimateText('second'),
      );
      // Stops hammering an unsupported backend until scope changes.
      expect(unsupportedCalls, 1);
    });
  });

  group('ContextBudgetManager chunked trimming & invariants', () {
    final manager = ContextBudgetManager();

    test('2048 window with one huge older message stays sane and drops cleanly',
        () {
      final messages = [
        ChatMessage(
          role: 'user',
          content: 'Turn 0 short intro',
          timestamp: DateTime.utc(2026, 1, 1, 0, 0),
        ),
        ChatMessage(
          role: 'assistant',
          content: 'HUGE_BLOB ' * 800,
          timestamp: DateTime.utc(2026, 1, 1, 0, 1),
        ),
        ChatMessage(
          role: 'user',
          content: 'Turn 2 follow-up',
          timestamp: DateTime.utc(2026, 1, 1, 0, 2),
        ),
      ];

      final result = manager.fitContext(
        messages: messages,
        maxContextTokens: 2048,
        responseReservationTokens: 256,
      );

      expect(result.omittedMessageCount, 2);
      expect(result.fittedMessages, [messages[2]]);
      expect(result.totalTokensUsed, lessThanOrEqualTo(2048 - 256));
    });

    test('2048 window with huge newest message still throws ContextWindowError',
        () {
      final messages = [
        ChatMessage(
          role: 'user',
          content: 'oversized payload ' * 1000,
          timestamp: DateTime.utc(2026),
        ),
      ];

      expect(
        () => manager.fitContext(
          messages: messages,
          maxContextTokens: 2048,
          responseReservationTokens: 256,
        ),
        throwsA(isA<ContextWindowError>()),
      );
    });

    test('rolling summary message stays first when trimming', () {
      final messages = List.generate(
        16,
        (i) => ChatMessage(
          role: i.isEven ? 'user' : 'assistant',
          content: 'Turn $i ${'discussion detail ' * 35}',
          timestamp: DateTime.utc(2026, 1, 1, 0, i),
        ),
      );

      final result = manager.fitContext(
        messages: messages,
        maxContextTokens: 2048,
        responseReservationTokens: 256,
        rollingSummary: 'User is debugging KV cache reuse.',
      );

      expect(result.wasSummarized, isTrue);
      expect(result.omittedMessageCount, greaterThan(0));
      expect(result.fittedMessages.first.role, 'system');
      expect(
        result.fittedMessages.first.content,
        TokenCounter.formatRollingSummary('User is debugging KV cache reuse.'),
      );
      expect(
        result.fittedMessages.sublist(1),
        messages.sublist(result.omittedMessageCount),
      );
      expect(result.totalTokensUsed, lessThanOrEqualTo(2048 - 256));
    });

    test('images count towards ContextBudgetManager budget (600 tokens each)',
        () {
      final messages = [
        ChatMessage(
          role: 'user',
          content: 'First photo',
          images: const ['img1', 'img2'],
          timestamp: DateTime.utc(2026, 1, 1, 0, 0),
        ),
        ChatMessage(
          role: 'assistant',
          content: 'Looks good.',
          timestamp: DateTime.utc(2026, 1, 1, 0, 1),
        ),
        ChatMessage(
          role: 'user',
          content: 'Second photo',
          images: const ['img3'],
          timestamp: DateTime.utc(2026, 1, 1, 0, 2),
        ),
      ];

      // 3 images = 1800 tokens + text/overhead > 1536 available -> must trim.
      final result = manager.fitContext(
        messages: messages,
        maxContextTokens: 2048,
        responseReservationTokens: 512,
      );

      expect(result.omittedMessageCount, greaterThan(0));
      expect(result.totalTokensUsed, lessThanOrEqualTo(2048 - 512));
      expect(result.fittedMessages.last, messages.last);
    });

    test('60 appended turns through ContextBudgetManager moves cut <= 1/4', () {
      const maxCtx = 2048;
      const reserve = 256;
      final history = <ChatMessage>[];
      String? prevFirst;
      var changes = 0;

      for (var i = 0; i < 60; i++) {
        history.add(
          ChatMessage(
            role: i.isEven ? 'user' : 'assistant',
            content: 'Turn $i ${'steady message text ' * 12}',
            timestamp: DateTime.utc(2026, 1, 1, 0, i),
          ),
        );
        final res = manager.fitContext(
          messages: history,
          maxContextTokens: maxCtx,
          responseReservationTokens: reserve,
        );
        expect(res.totalTokensUsed, lessThanOrEqualTo(maxCtx - reserve));
        expect(res.fittedMessages, history.sublist(res.omittedMessageCount));

        final first = res.fittedMessages.first.content;
        if (prevFirst != null && first != prevFirst) changes++;
        prevFirst = first;
      }

      // Without chunking, ~33 overflowing turns each move the cut (~33 changes).
      expect(changes, greaterThan(0));
      expect(changes, lessThanOrEqualTo(8));
    });
  });

  group('SummarizationContextCompactor & checkpoint invariants', () {
    test(
        'growing summary folds newly pushed-out turns so none are dropped unsummarized or summarized twice',
        () async {
      final compactor = SummarizationContextCompactor();
      final messages = List.generate(
        10,
        (i) => ChatMessage(
          role: i.isEven ? 'user' : 'assistant',
          content: 'Turn $i ${'detail word ' * 35}',
          timestamp: DateTime.utc(2026, 1, 1, 0, i),
        ),
      );

      final summarizedContents = <String>[];
      var callCount = 0;

      final result = await compactor.compact(
        CompactionRequest(
          messages: messages,
          maxContextTokens: 1024,
          conversationId: 'conv-grow',
          responseReservationTokens: 128,
        ),
        summarizer: (older, prev) async {
          callCount++;
          summarizedContents.addAll(older.map((m) => m.content));
          // First summary is large enough to push additional recent turns out
          // of the 1024-token window on re-fit.
          if (callCount == 1) {
            return 'Large summary payload ${'important fact ' * 60}';
          }
          return 'Merged summary covering all earlier turns concisely.';
        },
      );

      expect(result.status, CompactionStatus.compacted);
      // Every summarized turn was seen exactly once.
      expect(summarizedContents.toSet().length, summarizedContents.length);
      expect(result.compactedMessageCount, summarizedContents.length);
      expect(result.omittedMessageCount, result.compactedMessageCount);

      // Rolling summary is first; remaining fitted messages are the exact
      // uncompacted suffix with zero gap (no dropped-and-unsummarized turns).
      expect(
        TokenCounter.isRollingSummaryMessage(
          result.fittedMessages.first.role,
          result.fittedMessages.first.content,
        ),
        isTrue,
      );
      final keptChat = result.fittedMessages.sublist(1);
      expect(
        keptChat,
        messages.sublist(result.compactedMessageCount),
      );
    });

    test(
        'TruncationContextCompactor fallback preserves existing checkpoint compactedMessageCount',
        () async {
      final compactor = ChainedContextCompactor();
      final messages = List.generate(
        14,
        (i) => ChatMessage(
          role: i.isEven ? 'user' : 'assistant',
          content: 'Turn $i ${'long turn payload ' * 35}',
          timestamp: DateTime.utc(2026, 1, 1, 0, i),
        ),
      );

      final result = await compactor.compact(
        CompactionRequest(
          messages: messages,
          maxContextTokens: 1024,
          conversationId: 'conv-fallback-cp',
          rollingSummary: 'Prior verified summary of turns 0..3.',
          previouslyCompactedCount: 4,
          responseReservationTokens: 128,
        ),
        summarizer: (_, __) async => throw const ContextSummaryError('boom'),
      );

      expect(result.status, CompactionStatus.truncatedFallback);
      expect(result.compactedMessageCount, 4);
      expect(
        TokenCounter.isRollingSummaryMessage(
          result.fittedMessages.first.role,
          result.fittedMessages.first.content,
        ),
        isTrue,
      );
      expect(result.fittedMessages.last.content, messages.last.content);
    });
  });

  group('Pipeline + LlamaCppInferenceService shared counter & parity', () {
    late Directory root;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('shared_counter_test_');
    });

    tearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });

    void writeGguf(String relative) {
      File(p.join(root.path, relative))
        ..createSync(recursive: true)
        ..writeAsBytesSync([...'GGUF'.codeUnits, ...List.filled(16, 1)]);
    }

    void writeLiteRtLm(String relative) {
      File(p.join(root.path, relative))
        ..createSync(recursive: true)
        ..writeAsBytesSync([...'LITERTLM'.codeUnits, ...List.filled(16, 1)]);
    }

    test(
        'pipeline-fitted request with exact tokenizer, tools, runtimeContext and summary loses zero turns in LlamaCppInferenceService',
        () async {
      writeGguf('qwen3.gguf');
      // Deliberately denser than estimate (0.5 tokens/char = 2 chars/token)
      // to prove both pipeline and runtime use the exact counter and agree.
      final engine = _TokenizingFakeEngine(
        replyText: 'Answer.',
        tokensPerChar: 0.5,
      );
      final llama = LlamaCppInferenceService(
        contextSize: 2048,
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            engine,
      );
      final repo = _InMemorySummaryRepo();
      repo.checkpoints['conv-parity'] = CompactionCheckpoint(
        summary: 'User is testing exact token counting.',
        compactedMessageCount: 2,
        updatedAt: DateTime.utc(2026),
      );
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => llama,
        toolService: ToolCallingService(),
        summaryRepository: repo,
      );

      final turns = List.generate(
        18,
        (i) => ChatRequestMessage(
          role: i.isEven ? 'user' : 'assistant',
          content: 'Turn $i ${'dense_code_token(x, y); ' * 10}',
        ),
      );

      await pipeline.complete(
        ChatRequest(
          modelId: 'qwen3',
          systemPrompt: 'You are a concise coding assistant.',
          maxTokens: 256,
          messages: turns,
        ),
        options: const GenerationOptions(
          conversationId: 'conv-parity',
          enableMemory: false,
          enableTools: true,
          allowedTools: {'calculator'},
          runtimeContext:
              '[RUNTIME_CONTEXT]\ndate: 2026-12-16\n[/RUNTIME_CONTEXT]',
        ),
      );

      expect(llama.lastDroppedTurns, 0);
      expect(engine.tokenizeCalls, greaterThan(0));
      expect(engine.lastMessages, isNotNull);
      // System prompt + rolling summary + kept turns.
      expect(engine.lastMessages!.first.role, LlamaChatRole.system);

      // Second turn appends one new message; old history must hit the cache.
      final callsAfterTurn1 = engine.tokenizeCalls;
      final nextTurns = [
        ...turns,
        const ChatRequestMessage(role: 'assistant', content: 'Answer.'),
        const ChatRequestMessage(role: 'user', content: 'One more question.'),
      ];
      await pipeline.complete(
        ChatRequest(
          modelId: 'qwen3',
          systemPrompt: 'You are a concise coding assistant.',
          maxTokens: 256,
          messages: nextTurns,
        ),
        options: const GenerationOptions(
          conversationId: 'conv-parity',
          enableMemory: false,
          enableTools: true,
          allowedTools: {'calculator'},
          runtimeContext:
              '[RUNTIME_CONTEXT]\ndate: 2026-12-16\n[/RUNTIME_CONTEXT]',
        ),
      );

      expect(llama.lastDroppedTurns, 0);
      // Only the new turns / updated combined prompt / any new summary were
      // tokenized, far fewer than re-tokenizing all 20 messages.
      expect(engine.tokenizeCalls - callsAfterTurn1, lessThan(8));
    });

    test('model switch invalidates LlamaCppInferenceService token cache',
        () async {
      writeGguf('model-a.gguf');
      writeGguf('model-b.gguf');
      final engineA = _TokenizingFakeEngine(tokensPerChar: 0.25);
      final engineB = _TokenizingFakeEngine(tokensPerChar: 0.5);
      final llama = LlamaCppInferenceService(
        contextSize: 2048,
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            path.contains('model-a') ? engineA : engineB,
      );

      await llama.loadModel('model-a');
      final counterA = llama.tokenCounterFor('model-a');
      expect(await counterA.count('same message'), 3); // 12 * 0.25
      expect(engineA.tokenizeCalls, 1);

      await llama.loadModel('model-b');
      final counterB = llama.tokenCounterFor('model-b');
      expect(await counterB.count('same message'), 6); // 12 * 0.5
      expect(engineB.tokenizeCalls, 1);
    });

    test('LiteRT-LM backend skips getTokenCount and falls back cleanly',
        () async {
      writeLiteRtLm('gemma.litertlm');
      final engine = _TokenizingFakeEngine(
        replyText: 'hi',
        throwOnTokenize: StateError('should not probe LiteRT-LM tokenizer'),
      );
      final llama = LlamaCppInferenceService(
        contextSize: 2048,
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            engine,
      );

      final out = await llama
          .chatStream(
            const ChatRequest(
              modelId: 'gemma',
              messages: [ChatRequestMessage(role: 'user', content: 'Hello')],
            ),
          )
          .map((t) => t.text)
          .join();

      expect(out, 'hi');
      expect(engine.tokenizeCalls, 0);
      expect(llama.lastDroppedTurns, 0);
    });

    test(
        'direct chatStream safety cap trims in chunks, preserves rolling summary, counts images, and reports lastDroppedTurns',
        () async {
      writeGguf('qwen-vision/model.gguf');
      writeGguf('qwen-vision/mmproj-model.gguf');
      final engine = _TokenizingFakeEngine(
        replyText: 'done',
        tokensPerChar: 0.25,
      );
      final llama = LlamaCppInferenceService(
        contextSize: 2048,
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            engine,
      );

      const summary = ChatRequestMessage(
        role: 'system',
        content: 'Rolling conversation summary:\nKey context preserved.',
      );
      final messages = <ChatRequestMessage>[
        summary,
        const ChatRequestMessage(
          role: 'user',
          content: 'Old photo',
          images: ['AQID', 'AQID'], // 2 * 600 = 1200 image tokens
        ),
        for (var i = 0; i < 12; i++)
          ChatRequestMessage(
            role: i.isEven ? 'assistant' : 'user',
            content: 'Direct turn $i ${'payload text ' * 25}',
          ),
      ];

      await llama
          .chatStream(
            ChatRequest(
              modelId: 'qwen-vision',
              systemPrompt: 'System prompt.',
              maxTokens: 256,
              messages: messages,
            ),
          )
          .toList();

      expect(llama.lastDroppedTurns, greaterThan(0));
      final sent = engine.lastMessages!;
      // One system message holds the prompt and the rolling summary, and the
      // chat after it starts with the person's turn.
      expect(sent[0].role, LlamaChatRole.system);
      expect(sent[0].content, 'System prompt.\n\n${summary.content}');
      expect(sent[1].role, LlamaChatRole.user);
      expect(sent.last.content, messages.last.content);
      // Dropped turns + kept chat turns == total chat turns (excluding summary).
      final keptChatCount = sent.length - 1; // minus the system message
      expect(llama.lastDroppedTurns + keptChatCount, messages.length - 1);
    });

    test(
        'request for model B while model A is generating never disposes A and throws already-generating error',
        () async {
      writeGguf('model-a.gguf');
      writeGguf('model-b.gguf');
      final gate = Completer<void>();
      final firstTokenSeen = Completer<void>();
      final engineA = _TokenizingFakeEngine(
        replyText: 'part2',
        streamGate: gate,
      );
      var loadedB = false;
      final llama = LlamaCppInferenceService(
        contextSize: 2048,
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
            {cacheTypeK = KvCacheType.f16,
            cacheTypeV = KvCacheType.f16,
            computeDevice = ComputeDevice.auto,
            isLiteRtLm = false}) async {
          if (path.contains('model-b')) {
            loadedB = true;
            return _TokenizingFakeEngine(replyText: 'from-b');
          }
          return engineA;
        },
      );
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => llama,
      );

      final collectedA = StringBuffer();
      final subA = pipeline
          .stream(
        const ChatRequest(
          modelId: 'model-a',
          messages: [ChatRequestMessage(role: 'user', content: 'Hello A')],
        ),
        options: const GenerationOptions(enableMemory: false),
      )
          .listen((token) {
        collectedA.write(token.text);
        if (!firstTokenSeen.isCompleted) firstTokenSeen.complete();
      });

      await firstTokenSeen.future;

      await expectLater(
        pipeline.complete(
          const ChatRequest(
            modelId: 'model-b',
            messages: [ChatRequestMessage(role: 'user', content: 'Hello B')],
          ),
          options: const GenerationOptions(enableMemory: false),
        ),
        throwsA(
          isA<InferenceError>().having(
            (e) => e.message,
            'message',
            'The local runtime is already generating. Wait or cancel first.',
          ),
        ),
      );

      expect(engineA.disposed, isFalse);
      expect(loadedB, isFalse);
      expect(llama.loadedModelId, 'model-a');

      gate.complete();
      await subA.asFuture<void>();
      await subA.cancel();
      expect(collectedA.toString(), 'part1-part2');
    });

    test(
        'exact token counts use 8-token per-message template overhead while cloud estimate keeps model-aware heuristic',
        () async {
      final exact = TokenCounter(
        exactCounter: (_) async => 10,
        defaultModelId: 'qwen3-4b',
      );
      expect(await exact.countMessage('hello'), 18);
      expect(exact.countMessageSync('hello'), 18);
      expect(await exact.countMessage('hello', imageCount: 1), 618);

      final cloud = TokenCounter.estimateOnly(modelId: 'llama-3.1-8b');
      final sample = 'a' * 400; // 400 / 4.0 = 100
      expect(cloud.countSync(sample), 100);
      expect(cloud.countMessageSync(sample), 104);
    });

    test(
        'LiteRT-LM and failed exact counting use conservative (chars / 3).ceil() + 4 in both pipeline and runtime',
        () async {
      writeLiteRtLm('gemma.litertlm');
      writeGguf('qwen3.gguf');

      final liteEngine = _TokenizingFakeEngine(replyText: 'ok');
      final failingGgufEngine = _TokenizingFakeEngine(
        replyText: 'ok',
        throwOnTokenize: StateError('ffi failure'),
      );
      final llama = LlamaCppInferenceService(
        contextSize: 1024,
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            isLiteRtLm ? liteEngine : failingGgufEngine,
      );

      final jsonTurn = '{"key":"${'v' * 280}","n":1}'; // 298 chars
      final expectedConservative = (jsonTurn.length / 3).ceil() + 4;

      // LiteRT-LM counter uses conservative fallback.
      await llama.loadModel('gemma');
      final liteCounter = llama.tokenCounterFor('gemma');
      expect(liteCounter.countSync(jsonTurn, modelId: 'gemma'),
          expectedConservative);
      expect(liteCounter.countMessageSync(jsonTurn, modelId: 'gemma'),
          expectedConservative);

      // 8 turns of 298 chars (~104 conservative tokens each = 832 > ~704 chat
      // budget in a 1024 window, whereas 3.6 chars/token would estimate ~696
      // and miss the trim). Pipeline trims conservatively and runtime agrees.
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => llama,
      );
      final turns = List.generate(
        8,
        (i) => ChatRequestMessage(
          role: i.isEven ? 'user' : 'assistant',
          content: '$i$jsonTurn'.substring(0, jsonTurn.length),
        ),
      );
      await pipeline.complete(
        ChatRequest(
          modelId: 'gemma',
          maxTokens: 256,
          messages: turns,
        ),
        options: const GenerationOptions(enableMemory: false),
      );
      expect(liteEngine.lastMessages!.length, lessThan(turns.length));
      expect(llama.lastDroppedTurns, 0);

      // GGUF with failing exact counter also falls back to (chars / 3).ceil() + 4
      // in both pipeline and runtime.
      await llama.loadModel('qwen3');
      final ggufCounter = llama.tokenCounterFor('qwen3');
      expect(
        await ggufCounter.count(jsonTurn, modelId: 'qwen3'),
        expectedConservative,
      );
      expect(
        await ggufCounter.countMessage(jsonTurn, modelId: 'qwen3'),
        expectedConservative,
      );
      await pipeline.complete(
        ChatRequest(
          modelId: 'qwen3',
          maxTokens: 256,
          messages: turns,
        ),
        options: const GenerationOptions(enableMemory: false),
      );
      expect(failingGgufEngine.lastMessages!.length, lessThan(turns.length));
      expect(llama.lastDroppedTurns, 0);
    });
  });
}
