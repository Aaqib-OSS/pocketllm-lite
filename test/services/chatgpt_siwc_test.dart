import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/services/app_secret_service.dart';
import 'package:pocketllm_lite/services/chatgpt_auth_service.dart';
import 'package:pocketllm_lite/services/chatgpt_responses_inference_service.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/network_gateway.dart';
import 'package:pocketllm_lite/services/network_policy_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _MemStorage extends StorageService {
  final Map<String, dynamic> _settings = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      _settings.containsKey(key) ? _settings[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    _settings[key] = value;
  }

  @override
  Future<void> deleteSetting(String key) async {
    _settings.remove(key);
  }

  Map<String, dynamic> dumpAllSettings() =>
      Map<String, dynamic>.from(_settings);
}

class _MemSecrets extends AppSecretService {
  String? _chatGptJson;

  @override
  Future<String?> readChatGptTokensJson() async => _chatGptJson;

  @override
  Future<void> writeChatGptTokensJson(String jsonPayload) async {
    _chatGptJson = jsonPayload;
  }

  @override
  Future<void> deleteChatGptTokens() async {
    _chatGptJson = null;
  }
}

void main() {
  group('ChatGptAuthService (Sign in with ChatGPT)', () {
    test(
        'persists stable urn:uuid ext_agent_host_id across calls and never puts tokens in Hive',
        () async {
      final storage = _MemStorage();
      final secrets = _MemSecrets();
      final policy = NetworkPolicyService.test()..init(storage);
      final auth = ChatGptAuthService(
        storage: storage,
        secrets: secrets,
        policy: policy,
      );

      final hostId1 = await auth.ensureHostId();
      final hostId2 = await auth.ensureHostId();
      expect(hostId1, startsWith('urn:uuid:'));
      expect(hostId1, equals(hostId2));

      final uri = ChatGptAuthService.buildAuthorizationUri(
        clientId: ChatGptAuthService.dynamicRegistrationClientId,
        redirectUri: 'http://127.0.0.1:43210/callback',
        codeChallenge: 'challenge123',
        state: 'state123',
        nonce: 'nonce123',
        hostId: hostId1,
      );
      expect(uri.scheme, 'https');
      expect(uri.host, 'auth.openai.com');
      expect(uri.path, '/api/accounts/authorize');
      expect(uri.queryParameters['client_id'], 'dynamic_agent_client');
      expect(uri.queryParameters['resource'], 'https://api.openai.com/v1');
      expect(uri.queryParameters['agent_name_hint'], 'Blorple');
      expect(uri.queryParameters.containsKey('client_name'), isFalse);
      expect(uri.queryParameters['ext_agent_host_id'], hostId1);
      expect(uri.queryParameters['code_challenge_method'], 'S256');

      // Tokens written to secure storage must NEVER appear in Hive settings dump
      await secrets.writeChatGptTokensJson(
        jsonEncode({
          'access_token': 'super_secret_access_token',
          'refresh_token': 'super_secret_refresh_token',
          'client_id': 'issued_client_42',
        }),
      );
      final hiveDump = jsonEncode(storage.dumpAllSettings());
      expect(hiveDump, isNot(contains('super_secret_access_token')));
      expect(hiveDump, isNot(contains('super_secret_refresh_token')));
    });

    test(
        'exchanges authorization code against /api/accounts/oauth/token with resource and clears client metadata on signOut',
        () async {
      final storage = _MemStorage();
      final secrets = _MemSecrets();
      Uri? capturedUri;
      Map<String, String>? capturedFields;

      final mockHttp = MockClient((request) async {
        capturedUri = request.url;
        capturedFields = request.bodyFields;
        return http.Response(
          jsonEncode({
            'access_token': 'tok_exchanged_1',
            'refresh_token': 'ref_exchanged_1',
            'client_id': 'oaiapp_issued_123',
            'expires_in': 3600,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final policy = NetworkPolicyService.test()..init(storage);
      final gateway = NetworkGateway(policy: policy, client: mockHttp);
      final auth = ChatGptAuthService(
        storage: storage,
        secrets: secrets,
        policy: policy,
        network: gateway,
      );

      final hostId = await auth.ensureHostId();
      final account = await auth.exchangeAuthorizationCode(
        code: 'code_abc',
        codeVerifier: 'verifier_xyz',
        redirectUri: 'http://127.0.0.1:43210/callback',
        clientId: 'oaiapp_issued_123',
        hostId: hostId,
      );

      expect(capturedUri?.host, 'auth.openai.com');
      expect(capturedUri?.path, '/api/accounts/oauth/token');
      expect(capturedFields?['resource'], 'https://api.openai.com/v1');
      expect(capturedFields?['client_id'], 'oaiapp_issued_123');
      expect(capturedFields?.containsKey('ext_agent_host_id'), isFalse);
      expect(account.signedIn, isTrue);
      expect(account.clientId, 'oaiapp_issued_123');

      await auth.signOut();
      expect(storage.getSetting(AppConstants.chatGptAccountMetaKey), isNull);
      // Host ID must remain stable across sign-out / sign-in.
      expect(storage.getSetting(AppConstants.chatGptHostIdKey), hostId);
    });

    test(
        'retries transient DNS SocketException (errno = 7) during token exchange and waits for foreground',
        () async {
      final storage = _MemStorage();
      final secrets = _MemSecrets();
      var attempts = 0;
      var foregroundWaits = 0;

      final mockHttp = MockClient((request) async {
        attempts++;
        if (attempts == 1) {
          throw http.ClientException(
            'SocketException: Failed host lookup: \'auth.openai.com\' '
            '(OS Error: No address associated with hostname, errno = 7)',
            request.url,
          );
        }
        return http.Response(
          jsonEncode({
            'access_token': 'tok_after_retry',
            'refresh_token': 'ref_after_retry',
            'client_id': 'oaiapp_retry_1',
            'expires_in': 3600,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final policy = NetworkPolicyService.test()..init(storage);
      final gateway = NetworkGateway(policy: policy, client: mockHttp);
      final auth = ChatGptAuthService(
        storage: storage,
        secrets: secrets,
        policy: policy,
        network: gateway,
      );

      final hostId = await auth.ensureHostId();
      final account = await auth.exchangeAuthorizationCode(
        code: 'code_retry',
        codeVerifier: 'verifier_retry',
        redirectUri: 'http://127.0.0.1:43210/callback',
        clientId: 'dynamic_agent_client',
        hostId: hostId,
        waitForForeground: () async {
          foregroundWaits++;
        },
      );

      expect(attempts, 2);
      expect(foregroundWaits, 1);
      expect(account.signedIn, isTrue);
      expect(account.clientId, 'oaiapp_retry_1');
    });

    test('blocks Sign in with ChatGPT when Strict Offline Mode is enabled',
        () async {
      final storage = _MemStorage();
      await storage.saveSetting(AppConstants.strictOfflineModeKey, true);
      final secrets = _MemSecrets();
      final policy = NetworkPolicyService.test()..init(storage);
      final auth = ChatGptAuthService(
        storage: storage,
        secrets: secrets,
        policy: policy,
      );

      expect(
        () => auth.beginLoopbackSignIn(),
        throwsA(isA<NetworkPolicyError>()),
      );
    });
  });

  group('ChatGptResponsesInferenceService', () {
    test(
        'listModels parses OpenAI SIWC models[].slug and filters visibility=list',
        () async {
      final storage = _MemStorage();
      final secrets = _MemSecrets();
      await secrets.writeChatGptTokensJson(
        jsonEncode({
          'access_token': 'tok_models_1',
          'client_id': 'oaiapp_1',
          'expires_at': DateTime.now()
              .toUtc()
              .add(const Duration(hours: 1))
              .toIso8601String(),
        }),
      );
      final mockHttp = MockClient((request) async {
        expect(request.url.toString(), 'https://api.openai.com/v1/models');
        return http.Response(
          jsonEncode({
            'models': [
              {
                'slug': 'gpt-5.3-codex',
                'display_name': 'GPT-5.3 Codex',
                'visibility': 'list',
              },
              {
                'slug': 'internal-hidden',
                'display_name': 'Hidden',
                'visibility': 'hide',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final policy = NetworkPolicyService.test()..init(storage);
      final gateway = NetworkGateway(policy: policy, client: mockHttp);
      final auth = ChatGptAuthService(
        storage: storage,
        secrets: secrets,
        policy: policy,
        network: gateway,
      );
      final service = ChatGptResponsesInferenceService(
        authService: auth,
        network: gateway,
      );
      final models = await service.listModels();
      expect(models.length, 1);
      expect(models.first.id, 'chatgpt_plan::gpt-5.3-codex');
      expect(models.first.name, 'GPT-5.3 Codex');
    });
    test(
        'calls api.openai.com/v1/responses with store:false, stream:true, and omits temperature/top_p/max_output_tokens',
        () async {
      final storage = _MemStorage();
      final secrets = _MemSecrets();
      await secrets.writeChatGptTokensJson(
        jsonEncode({
          'access_token': 'tok_valid_123',
          'client_id': 'client_99',
          'expires_at': DateTime.now()
              .toUtc()
              .add(const Duration(hours: 1))
              .toIso8601String(),
        }),
      );

      Map<String, dynamic>? capturedBody;
      Uri? capturedUri;
      String? capturedAuthHeader;

      final mockHttp = MockClient.streaming((request, bodyStream) async {
        capturedUri = request.url;
        capturedAuthHeader = request.headers['Authorization'];
        final bodyBytes = await bodyStream.toBytes();
        capturedBody =
            jsonDecode(utf8.decode(bodyBytes)) as Map<String, dynamic>;

        const sse = ''
            'data: {"type":"response.reasoning_summary_text.delta","delta":"Thinking briefly."}\n\n'
            'data: {"type":"response.output_text.delta","delta":"Hello "}\n\n'
            'data: {"type":"response.output_text.delta","delta":"world!"}\n\n'
            'data: {"type":"response.completed","response":{"usage":{"input_tokens":12,"output_tokens":4}}}\n\n'
            'data: [DONE]\n\n';
        return http.StreamedResponse(
          Stream.value(utf8.encode(sse)),
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      });

      final policy = NetworkPolicyService.test()..init(storage);
      final gateway = NetworkGateway(policy: policy, client: mockHttp);
      final auth = ChatGptAuthService(
        storage: storage,
        secrets: secrets,
        policy: policy,
        network: gateway,
      );
      final service = ChatGptResponsesInferenceService(
        authService: auth,
        network: gateway,
      );

      final chunks = await service
          .chatStream(
            ChatRequest(
              modelId: 'chatgpt_plan::gpt-5.2',
              messages: const [ChatRequestMessage(role: 'user', content: 'Hi')],
              temperature: 0.9,
              topP: 0.8,
              maxTokens: 1024,
            ),
          )
          .toList();

      expect(capturedUri?.scheme, 'https');
      expect(capturedUri?.host, 'api.openai.com');
      expect(capturedUri?.path, '/v1/responses');
      expect(capturedAuthHeader, 'Bearer tok_valid_123');
      expect(capturedBody?['model'], 'gpt-5.2');
      expect(capturedBody?['store'], isFalse);
      expect(capturedBody?['stream'], isTrue);
      // Must OMIT sampling / max_output_tokens fields
      expect(capturedBody?.containsKey('temperature'), isFalse);
      expect(capturedBody?.containsKey('top_p'), isFalse);
      expect(capturedBody?.containsKey('max_output_tokens'), isFalse);

      final combined = chunks.map((c) => c.text).join();
      expect(combined, contains('Hello world!'));
      expect(combined, contains('Thinking briefly.'));
    });

    test('blocks /v1/responses when Strict Offline Mode is enabled', () async {
      final storage = _MemStorage();
      await storage.saveSetting(AppConstants.strictOfflineModeKey, true);
      final secrets = _MemSecrets();
      await secrets.writeChatGptTokensJson(
        jsonEncode({
          'access_token': 'tok_valid_123',
          'client_id': 'client_99',
          'expires_at': DateTime.now()
              .toUtc()
              .add(const Duration(hours: 1))
              .toIso8601String(),
        }),
      );
      final policy = NetworkPolicyService.test()..init(storage);
      final gateway = NetworkGateway(policy: policy);
      final auth = ChatGptAuthService(
        storage: storage,
        secrets: secrets,
        policy: policy,
        network: gateway,
      );
      final service = ChatGptResponsesInferenceService(
        authService: auth,
        network: gateway,
      );

      expect(
        () => service
            .chatStream(
              ChatRequest(
                modelId: 'chatgpt_plan::gpt-5.2',
                messages: const [
                  ChatRequestMessage(role: 'user', content: 'Hi')
                ],
              ),
            )
            .toList(),
        throwsA(isA<NetworkPolicyError>()),
      );
    });
  });
}
