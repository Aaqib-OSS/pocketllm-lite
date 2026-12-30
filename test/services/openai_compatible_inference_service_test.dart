import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketllm_lite/features/chat/domain/models/sampler_settings.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/network_gateway.dart';
import 'package:pocketllm_lite/services/openai_compatible_inference_service.dart';
import 'package:pocketllm_lite/services/remote_provider_registry.dart';

void main() {
  const config = RemoteProviderConfig(
    id: 'local-studio',
    name: 'Local Studio',
    baseUrl: 'http://127.0.0.1:1234',
    apiKey: 'test-key',
    modelId: 'verified-model',
  );

  group('a quick answer', () {
    Future<List<Map<String, dynamic>>> bodies(
      String baseUrl, {
      required String model,
      bool think = false,
      bool chat = false,
      bool refuses = false,
    }) async {
      final sent = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        sent.add(body);
        final asked = body.keys.any(
          {'thinking', 'reasoning', 'reasoning_effort'}.contains,
        );
        if (refuses && asked) return http.Response('no such option', 400);
        return http.Response(
          'data: {"choices":[{"delta":{"content":"ok"}}]}\n\n',
          200,
        );
      });
      final service = OpenAiCompatibleInferenceService(
        RemoteProviderConfig(
          id: 'p',
          name: 'P',
          baseUrl: baseUrl,
          apiKey: 'test-key',
          modelId: model,
        ),
        network: NetworkGateway(client: client),
      );
      for (var i = 0; i < 2; i++) {
        final text = await service
            .chatStream(
              ChatRequest(
                modelId: model,
                messages: const [
                  ChatRequestMessage(role: 'user', content: 'hi'),
                ],
                enableThinking: think,
                sampler: chat ? const SamplerSettings() : null,
              ),
            )
            .map((token) => token.text)
            .join();
        expect(text, 'ok');
      }
      return sent;
    }

    test('is asked for in the words of the provider', () async {
      final deepSeek =
          await bodies('https://api.deepseek.com/v1', model: 'quick-1');
      expect(deepSeek.first['thinking'], {'type': 'disabled'});
      final openRouter =
          await bodies('https://openrouter.ai/api/v1', model: 'quick-2');
      expect(openRouter.first['reasoning'], {'effort': 'none'});
      final other = await bodies('https://example.com/v1', model: 'quick-3');
      expect(other.first.keys, isNot(contains('reasoning_effort')));
    });

    test('is not asked for in a chat, or when thinking is wanted', () async {
      const url = 'https://api.deepseek.com/v1';
      final chat = await bodies(url, model: 'quick-4', chat: true);
      final think = await bodies(url, model: 'quick-5', think: true);
      expect([...chat, ...think].any((b) => b.containsKey('thinking')), false);
    });

    test('goes without when the model refuses, and remembers it', () async {
      final sent = await bodies(
        'https://openrouter.ai/api/v1',
        model: 'always-thinks',
        refuses: true,
      );
      expect(sent.map((b) => b.containsKey('reasoning')), [true, false, false]);
    });
  });

  test('sends the wanted form, and only goes without what is refused',
      () async {
    const format = {
      'type': 'json_schema',
      'json_schema': {'name': 'plan', 'schema': <String, dynamic>{}},
    };
    Future<List<Set<String>>> sent(String model, Set<String> refused) async {
      final bodies = <Set<String>>[];
      final service = OpenAiCompatibleInferenceService(
        RemoteProviderConfig(
          id: 'p',
          name: 'P',
          baseUrl: 'https://openrouter.ai/api/v1',
          apiKey: 'test-key',
          modelId: model,
        ),
        network: NetworkGateway(
          client: MockClient((request) async {
            final keys = (jsonDecode(request.body) as Map).keys.toSet();
            bodies.add(
              keys
                  .cast<String>()
                  .intersection({'response_format', 'reasoning'}),
            );
            return keys.any(refused.contains)
                ? http.Response('no such option', 400)
                : http.Response(
                    'data: {"choices":[{"delta":{"content":"ok"}}]}\n\n',
                    200,
                  );
          }),
        ),
      );
      for (var i = 0; i < 2; i++) {
        await service
            .chatStream(
              ChatRequest(
                modelId: model,
                messages: const [
                  ChatRequestMessage(role: 'user', content: 'hi'),
                ],
                enableThinking: false,
                responseFormat: format,
              ),
            )
            .drain<void>();
      }
      return bodies;
    }

    const both = {'response_format', 'reasoning'};
    expect(await sent('form-1', {}), [both, both]);
    expect(await sent('form-2', {'response_format'}), [
      both,
      {'reasoning'},
      {'reasoning'},
    ]);
    expect(await sent('form-3', both), [
      both,
      {'reasoning'},
      <String>{},
      <String>{},
    ]);
  });

  test('lists models, streams chat, and creates embeddings through gateway',
      () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/v1/models') {
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 'verified-model'}
            ],
          }),
          200,
        );
      }
      if (request.url.path == '/v1/chat/completions') {
        return http.Response(
          'data: ${jsonEncode({
                'choices': [
                  {
                    'delta': {'content': 'real '}
                  }
                ]
              })}\n\n'
          'data: ${jsonEncode({
                'choices': [
                  {
                    'delta': {'content': 'stream'}
                  }
                ],
                'usage': {'prompt_tokens': 3, 'completion_tokens': 2}
              })}\n\n'
          'data: [DONE]\n\n',
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      }
      if (request.url.path == '/v1/embeddings') {
        return http.Response(
          jsonEncode({
            'data': [
              {
                'embedding': [0.25, 0.75]
              }
            ],
          }),
          200,
        );
      }
      return http.Response('not found', 404);
    });
    final service = OpenAiCompatibleInferenceService(
      config,
      network: NetworkGateway(client: client),
    );

    final models = await service.listModels();
    final output = await service
        .chatStream(
          const ChatRequest(
            modelId: 'remote::local-studio::verified-model',
            messages: [
              ChatRequestMessage(role: 'user', content: 'hello'),
            ],
          ),
        )
        .map((token) => token.text)
        .join();
    final embedding = await service.generateEmbeddings(
      'hello',
      'remote::local-studio::verified-model',
    );

    expect(models.single.backend, InferenceBackend.remote);
    expect(output, 'real stream');
    expect(embedding, [0.25, 0.75]);
    expect(
        requests.every(
            (request) => request.headers['authorization'] == 'Bearer test-key'),
        isTrue);
    expect((await service.getMetrics()).tokenCountsEstimated, isFalse);
  });

  test('uses the window the server reports unless the user entered one',
      () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'data': [
            {'id': 'verified-model', 'context_length': 131072},
            {'id': 'groq-style', 'context_window': 32768},
            {'id': 'silent'},
          ],
        }),
        200,
      ),
    );
    String id(String model) =>
        RemoteProviderConfig.encodeSelection('local-studio', model);
    final service = OpenAiCompatibleInferenceService(
      config,
      network: NetworkGateway(client: client),
    );
    expect(service.contextWindowFor(id('silent')), isNull);
    await service.listModels();
    expect(service.contextWindowFor(id('verified-model')), 131072);
    expect(service.contextWindowFor(id('groq-style')), 32768);
    expect(service.contextWindowFor(id('silent')), isNull);
    final typed = OpenAiCompatibleInferenceService(
      RemoteProviderConfig.fromJson({
        ...config.toJson(),
        'contextLength': 4096,
        'contextLengthKnown': true,
      }),
    );
    expect(typed.contextWindowFor(id('verified-model')), 4096);
  });

  test('rejects custom authorization and host header overrides', () {
    expect(
      () => OpenAiCompatibleInferenceService(
        const RemoteProviderConfig(
          id: 'bad',
          name: 'Bad',
          baseUrl: 'https://example.com',
          modelId: 'model',
          customHeaders: {'Authorization': 'untrusted'},
        ),
      ),
      throwsA(isA<RemoteProviderError>()),
    );
  });
}
