import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as p;
import 'package:pocketllm_lite/services/decision/quick_decision.dart';
import 'package:pocketllm_lite/services/decision/quick_decision_service.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/llama_cpp_inference_service.dart';

class _RecordingInferenceService implements InferenceService {
  _RecordingInferenceService(this.responses);

  final List<List<ChatToken>> responses;
  final List<ChatRequest> requests = [];
  int _index = 0;

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    requests.add(request);
    final tokens =
        _index < responses.length ? responses[_index++] : const <ChatToken>[];
    for (final token in tokens) {
      yield token;
    }
  }

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [];

  @override
  Future<InferenceMetrics> getMetrics() async => const InferenceMetrics();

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

class _FakeLlamaEngine implements LlamaEngine {
  _FakeLlamaEngine({required this.replyText});

  final String replyText;
  Map<String, dynamic>? lastResponseFormat;
  List<ToolDefinition>? lastTools;
  bool? lastEnableThinking;
  bool disposed = false;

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
    lastResponseFormat = responseFormat;
    lastTools = tools;
    lastEnableThinking = enableThinking;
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

void main() {
  group('ChatRequest.responseFormat', () {
    test('defaults to null and is preserved by withToolRequirement', () {
      const base = ChatRequest(
        modelId: 'm1',
        messages: [ChatRequestMessage(role: 'user', content: 'hi')],
      );
      expect(base.responseFormat, isNull);

      final format = QuickDecisionSchema.responseFormat(DecisionKind.yesNo);
      final withFmt = ChatRequest(
        modelId: 'm1',
        messages: const [ChatRequestMessage(role: 'user', content: 'hi')],
        responseFormat: format,
      );
      expect(withFmt.responseFormat, format);
      expect(withFmt.withToolRequirement(true).responseFormat, format);
    });
  });

  group('QuickDecisionSchema', () {
    test('builds valid yesNo schema accepted by llamadart GBNF validator', () {
      final schema = QuickDecisionSchema.build(DecisionKind.yesNo);
      final props = schema['properties'] as Map<String, dynamic>;
      expect(props['answer'], {'type': 'boolean'});
      expect((props['confidence'] as Map)['type'], 'number');
      expect((props['reason'] as Map)['type'], 'string');
      expect((props['reason'] as Map)['maxLength'], kMaxDecisionReasonLength);
      expect(schema['required'], ['answer', 'confidence', 'reason']);
      expect(schema['additionalProperties'], isFalse);

      // Verifies llamadart converts schema to GBNF without throwing.
      final structured = LlamaStructuredOutput<Map<String, dynamic>>.jsonSchema(
        schema: schema,
        decoder: (json) => json,
      );
      expect(structured.responseFormat['type'], 'json_schema');
    });

    test('builds valid pickOne schema with enum and rejects invalid counts',
        () {
      final schema = QuickDecisionSchema.build(
        DecisionKind.pickOne,
        options: ['  Tea ', 'Coffee', 'tea', ''],
      );
      final props = schema['properties'] as Map<String, dynamic>;
      expect(props['choice'], {
        'type': 'string',
        'enum': ['Tea', 'Coffee'],
      });
      expect(schema['required'], ['choice', 'confidence', 'reason']);

      // Verifies llamadart converts enum schema to GBNF cleanly.
      final structured = LlamaStructuredOutput<Map<String, dynamic>>.jsonSchema(
        schema: schema,
        decoder: (json) => json,
      );
      expect(structured.responseFormat['type'], 'json_schema');

      expect(
        () =>
            QuickDecisionSchema.build(DecisionKind.pickOne, options: ['Only']),
        throwsArgumentError,
      );
      expect(
        () => QuickDecisionSchema.build(
          DecisionKind.pickOne,
          options: ['A', 'B', 'C', 'D', 'E', 'F', 'G'],
        ),
        throwsArgumentError,
      );
    });

    test('builds valid score schema (0-10 integer) accepted by llamadart', () {
      final schema = QuickDecisionSchema.build(DecisionKind.score);
      final props = schema['properties'] as Map<String, dynamic>;
      expect(props['score'], {'type': 'integer', 'minimum': 0, 'maximum': 10});
      expect(schema['required'], ['score', 'confidence', 'reason']);

      final structured = LlamaStructuredOutput<Map<String, dynamic>>.jsonSchema(
        schema: schema,
        decoder: (json) => json,
      );
      expect(structured.responseFormat['type'], 'json_schema');
    });

    test('wraps schema in OpenAI-style json_schema responseFormat', () {
      final rf = QuickDecisionSchema.responseFormat(DecisionKind.score);
      expect(rf['type'], 'json_schema');
      final inner = rf['json_schema'] as Map<String, dynamic>;
      expect(inner['name'], 'quick_decision_score');
      expect(inner['strict'], isTrue);
      expect(inner['schema'], isA<Map<String, dynamic>>());
    });
  });

  group('QuickDecisionParser', () {
    test('parses valid yesNo JSON and exposes isConfident threshold at 0.5',
        () {
      final yes = QuickDecisionParser.parse(
        '{"answer": true, "confidence": 0.85, "reason": "It saves time."}',
        kind: DecisionKind.yesNo,
      );
      expect(yes, isNotNull);
      expect(yes!.yesNo, isTrue);
      expect(yes.verdictLabel, 'Yes');
      expect(yes.confidence, 0.85);
      expect(yes.confidencePercent, 85);
      expect(yes.isConfident, isTrue);
      expect(yes.reason, 'It saves time.');

      final uncertainNo = QuickDecisionParser.parse(
        '{"answer": false, "confidence": 0.49, "reason": "Unclear trade-off."}',
        kind: DecisionKind.yesNo,
      );
      expect(uncertainNo, isNotNull);
      expect(uncertainNo!.yesNo, isFalse);
      expect(uncertainNo.verdictLabel, 'No');
      expect(uncertainNo.isConfident, isFalse);

      final boundary = QuickDecisionParser.parse(
        '{"answer": true, "confidence": 0.5, "reason": "Borderline."}',
        kind: DecisionKind.yesNo,
      );
      expect(boundary!.isConfident, isTrue);
    });

    test('parses JSON wrapped in markdown fences and prose', () {
      const fenced = '''
Sure! Here is my verdict:
```json
{"choice": "train", "confidence": 0.72, "reason": "Faster and cheaper."}
```
Hope that helps!
''';
      final result = QuickDecisionParser.parse(
        fenced,
        kind: DecisionKind.pickOne,
        options: const ['Train', 'Flight'],
      );
      expect(result, isNotNull);
      expect(result!.chosenOption, 'Train');
      expect(result.verdictLabel, 'Train');
      expect(result.confidence, 0.72);
      expect(result.reason, 'Faster and cheaper.');
    });

    test('ignores think tags before JSON', () {
      const raw =
          '<think>Considering options...</think>{"score": 8, "confidence": 0.9, "reason": "Strong match."}';
      final result = QuickDecisionParser.parse(raw, kind: DecisionKind.score);
      expect(result, isNotNull);
      expect(result!.score, 8);
      expect(result.verdictLabel, '8 / 10');
    });

    test('returns null for invalid pickOne option', () {
      final result = QuickDecisionParser.parse(
        '{"choice": "Bike", "confidence": 0.8, "reason": "Healthy."}',
        kind: DecisionKind.pickOne,
        options: const ['Train', 'Bus'],
      );
      expect(result, isNull);
    });

    test('returns null for out-of-range or non-integer score', () {
      expect(
        QuickDecisionParser.parse(
          '{"score": 11, "confidence": 0.8, "reason": "Too high."}',
          kind: DecisionKind.score,
        ),
        isNull,
      );
      expect(
        QuickDecisionParser.parse(
          '{"score": -1, "confidence": 0.8, "reason": "Negative."}',
          kind: DecisionKind.score,
        ),
        isNull,
      );
      expect(
        QuickDecisionParser.parse(
          '{"score": 7.5, "confidence": 0.8, "reason": "Fractional."}',
          kind: DecisionKind.score,
        ),
        isNull,
      );
    });

    test('returns null for out-of-range confidence, empty reason, or garbage',
        () {
      expect(
        QuickDecisionParser.parse(
          '{"answer": true, "confidence": 1.2, "reason": "Overconfident."}',
          kind: DecisionKind.yesNo,
        ),
        isNull,
      );
      expect(
        QuickDecisionParser.parse(
          '{"answer": true, "confidence": 0.6, "reason": "   "}',
          kind: DecisionKind.yesNo,
        ),
        isNull,
      );
      expect(
        QuickDecisionParser.parse(
          'not json at all {broken',
          kind: DecisionKind.yesNo,
        ),
        isNull,
      );
    });
  });

  group('QuickDecisionService', () {
    test('sends low-temp non-thinking request with responseFormat and parses',
        () async {
      final fake = _RecordingInferenceService([
        const [
          ChatToken(text: 'thinking...', isThinking: true),
          ChatToken(text: '{"answer": true, '),
          ChatToken(text: '"confidence": 0.9, "reason": "Clear yes."}'),
        ],
      ]);
      final service = QuickDecisionService.forService(fake);

      final result = await service.decide(
        modelId: 'qwen-test',
        question: 'Should I ship today?',
        kind: DecisionKind.yesNo,
      );

      expect(result.yesNo, isTrue);
      expect(result.confidence, 0.9);
      expect(fake.requests, hasLength(1));
      final req = fake.requests.single;
      expect(req.maxTokens, QuickDecisionService.defaultMaxTokens);
      expect(req.temperature, QuickDecisionService.defaultTemperature);
      expect(req.enableThinking, isFalse);
      expect(req.tools, isEmpty);
      expect(req.responseFormat, isNotNull);
    });

    test('retries once with stricter prompt when first response fails to parse',
        () async {
      final fake = _RecordingInferenceService([
        const [ChatToken(text: 'Probably yes, go for it!')],
        const [
          ChatToken(
            text:
                '{"answer": true, "confidence": 0.75, "reason": "Good timing."}',
          ),
        ],
      ]);
      final service = QuickDecisionService.forService(fake);

      final result = await service.decide(
        modelId: 'm1',
        question: 'Go for a walk?',
        kind: DecisionKind.yesNo,
      );

      expect(result.yesNo, isTrue);
      expect(fake.requests, hasLength(2));
      expect(
        fake.requests[1].systemPrompt,
        contains('previous response was invalid'),
      );
    });

    test('throws QuickDecisionException after two unparseable responses',
        () async {
      final fake = _RecordingInferenceService([
        const [ChatToken(text: 'garbage 1')],
        const [ChatToken(text: 'garbage 2')],
      ]);
      final service = QuickDecisionService.forService(fake);

      await expectLater(
        service.decide(
          modelId: 'm1',
          question: 'Rate this?',
          kind: DecisionKind.score,
        ),
        throwsA(isA<QuickDecisionException>()),
      );
      expect(fake.requests, hasLength(2));
    });

    test('throws Choose a model first when modelId is empty', () async {
      final fake = _RecordingInferenceService(const []);
      final service = QuickDecisionService.forService(fake);

      await expectLater(
        service.decide(
          modelId: '  ',
          question: 'Yes or no?',
          kind: DecisionKind.yesNo,
        ),
        throwsA(
          isA<QuickDecisionException>()
              .having((e) => e.message, 'message', 'Choose a model first.'),
        ),
      );
    });
  });

  group('LlamaCppInferenceService responseFormat forwarding', () {
    late Directory root;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('llama_rf_test_');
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

    test('forwards responseFormat on GGUF when no tools are present', () async {
      writeGguf('qwen.gguf');
      final fakeEngine = _FakeLlamaEngine(
        replyText: '{"answer": true, "confidence": 0.8, "reason": "Yes."}',
      );
      final service = LlamaCppInferenceService(
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            fakeEngine,
      );

      final rf = QuickDecisionSchema.responseFormat(DecisionKind.yesNo);
      final tokens = await service
          .chatStream(
            ChatRequest(
              modelId: 'qwen',
              messages: const [
                ChatRequestMessage(role: 'user', content: 'Go?')
              ],
              enableThinking: false,
              responseFormat: rf,
            ),
          )
          .toList();

      expect(tokens.map((t) => t.text).join(), contains('"answer": true'));
      expect(fakeEngine.lastResponseFormat, rf);
      expect(fakeEngine.lastEnableThinking, isFalse);
    });

    test('omits responseFormat on GGUF when tools are present', () async {
      writeGguf('qwen.gguf');
      final fakeEngine = _FakeLlamaEngine(replyText: 'ok');
      final service = LlamaCppInferenceService(
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            fakeEngine,
      );

      await service
          .chatStream(
            ChatRequest(
              modelId: 'qwen',
              messages: const [ChatRequestMessage(role: 'user', content: 'Hi')],
              enableThinking: false,
              tools: const [
                ToolSchema(
                  name: 'calc',
                  description: 'math',
                  parameters: {
                    'type': 'object',
                    'properties': {
                      'x': {'type': 'string'},
                    },
                  },
                ),
              ],
              responseFormat: QuickDecisionSchema.responseFormat(
                DecisionKind.yesNo,
              ),
            ),
          )
          .toList();

      expect(fakeEngine.lastTools, isNotEmpty);
      expect(fakeEngine.lastResponseFormat, isNull);
    });

    test('omits responseFormat on LiteRT-LM models', () async {
      writeLiteRtLm('gemma.litertlm');
      final fakeEngine = _FakeLlamaEngine(
        replyText: '{"answer": false, "confidence": 0.6, "reason": "Wait."}',
      );
      final service = LlamaCppInferenceService(
        modelsDirectory: () async => root,
        configuredLoader: (path, ctx, proj,
                {cacheTypeK = KvCacheType.f16,
                cacheTypeV = KvCacheType.f16,
                computeDevice = ComputeDevice.auto,
                isLiteRtLm = false}) async =>
            fakeEngine,
      );

      await service
          .chatStream(
            ChatRequest(
              modelId: 'gemma',
              messages: const [
                ChatRequestMessage(role: 'user', content: 'Go?')
              ],
              enableThinking: false,
              responseFormat: QuickDecisionSchema.responseFormat(
                DecisionKind.yesNo,
              ),
            ),
          )
          .toList();

      expect(service.loadedIsLiteRtLm, isTrue);
      expect(fakeEngine.lastResponseFormat, isNull);
    });
  });
}
