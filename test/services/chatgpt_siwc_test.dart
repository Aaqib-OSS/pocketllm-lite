import 'dart:async';
import 'dart:convert';
import 'dart:io';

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

Future<void> _noDns(String host) async {}

ChatGptAuthService _authWith(
  http.Client client, {
  _MemStorage? storage,
  _MemSecrets? secrets,
  Duration revokeTimeout = const Duration(seconds: 8),
}) {
  final store = storage ?? _MemStorage();
  final policy = NetworkPolicyService.test()..init(store);
  return ChatGptAuthService(
    storage: store,
    secrets: secrets ?? _MemSecrets(),
    policy: policy,
    network: NetworkGateway(policy: policy, client: client),
    awaitDns: _noDns,
    revokeTimeout: revokeTimeout,
  );
}

String _bundleJson({required DateTime expiresAt}) => jsonEncode({
      'access_token': 'tok_old',
      'refresh_token': 'ref_old',
      'client_id': 'oaiapp_issued_1',
      'expires_at': expiresAt.toIso8601String(),
    });

void main() {
  group('Sign in with ChatGPT: single-use codes and refresh', () {
    test('only retries errors that happen before the request is sent', () {
      bool retry(String m) =>
          ChatGptAuthService.isRetryBeforeSendError(Exception(m));
      expect(retry("Failed host lookup: 'auth.openai.com' errno = 7"), isTrue);
      expect(retry('Connection refused'), isTrue);
      expect(
          retry('Connection closed before full header was received'), isFalse);
      expect(retry('Connection reset by peer'), isFalse);
      expect(retry('HTTP 502'), isFalse);
    });

    test('does not resend the code when the connection drops mid-request',
        () async {
      var attempts = 0;
      final auth = _authWith(MockClient((request) async {
        attempts++;
        throw http.ClientException(
          'Connection closed before full header was received',
          request.url,
        );
      }));
      await expectLater(
        auth.exchangeAuthorizationCode(
          code: 'code_once',
          codeVerifier: 'v',
          redirectUri: 'http://127.0.0.1:1/callback',
          clientId: 'oaiapp_issued_1',
          hostId: 'urn:uuid:x',
        ),
        throwsA(isA<http.ClientException>()),
      );
      expect(attempts, 1);
    });

    test('explains an expired or reused code in plain words', () async {
      final auth = _authWith(MockClient((request) async => http.Response(
            jsonEncode({'error': 'invalid_grant'}),
            400,
          )));
      await expectLater(
        auth.exchangeAuthorizationCode(
          code: 'used',
          codeVerifier: 'v',
          redirectUri: 'http://127.0.0.1:1/callback',
          clientId: 'oaiapp_issued_1',
          hostId: 'urn:uuid:x',
        ),
        throwsA(isA<ChatGptSignInException>().having(
          (e) => e.message,
          'message',
          contains('expired or was already used'),
        )),
      );
      expect(exchangeFailureMessage(502, null), contains('temporarily'));
    });

    test('a 502 during refresh keeps the sign-in and the valid token',
        () async {
      final secrets = _MemSecrets();
      // Inside the 60 s refresh window but not yet expired.
      await secrets.writeChatGptTokensJson(_bundleJson(
        expiresAt: DateTime.now().toUtc().add(const Duration(seconds: 30)),
      ));
      final auth = _authWith(
        MockClient((request) async => http.Response('Bad Gateway', 502)),
        secrets: secrets,
      );
      expect(await auth.getValidAccessToken(), 'tok_old');
      expect(await secrets.readChatGptTokensJson(), isNotNull);
    });

    test('a 502 with an expired token reports a temporary error, keeps tokens',
        () async {
      final secrets = _MemSecrets();
      await secrets.writeChatGptTokensJson(_bundleJson(
        expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 1)),
      ));
      final auth = _authWith(
        MockClient((request) async => http.Response('Bad Gateway', 502)),
        secrets: secrets,
      );
      await expectLater(
        auth.getValidAccessToken(),
        throwsA(isA<ChatGptSignInException>().having(
          (e) => e.message,
          'message',
          contains('temporarily unavailable'),
        )),
      );
      expect(await secrets.readChatGptTokensJson(), isNotNull);
    });

    test('a rejected refresh token signs out', () async {
      final secrets = _MemSecrets();
      await secrets.writeChatGptTokensJson(_bundleJson(
        expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 1)),
      ));
      final auth = _authWith(
        MockClient((request) async =>
            http.Response(jsonEncode({'error': 'invalid_grant'}), 400)),
        secrets: secrets,
      );
      await expectLater(
        auth.getValidAccessToken(),
        throwsA(isA<ChatGptSignInException>()),
      );
      expect(await secrets.readChatGptTokensJson(), isNull);
    });

    test('parallel callers share one refresh request', () async {
      final secrets = _MemSecrets();
      await secrets.writeChatGptTokensJson(_bundleJson(
        expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 1)),
      ));
      var posts = 0;
      final auth = _authWith(
        MockClient((request) async {
          posts++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return http.Response(
            jsonEncode({
              'access_token': 'tok_new',
              'refresh_token': 'ref_new',
              'expires_in': 3600,
            }),
            200,
          );
        }),
        secrets: secrets,
      );
      final tokens = await Future.wait([
        auth.getValidAccessToken(),
        auth.getValidAccessToken(),
        auth.getValidAccessToken(),
      ]);
      expect(posts, 1);
      expect(tokens, everyElement('tok_new'));
    });
  });

  group('Sign in with ChatGPT: rules from OpenAI SIWC docs', () {
    String jwt(Map<String, dynamic> claims) =>
        '${base64Url.encode(utf8.encode('{"alg":"none"}'))}.'
        '${base64Url.encode(utf8.encode(jsonEncode(claims))).replaceAll('=', '')}.sig';
    final future = DateTime.now()
            .toUtc()
            .add(const Duration(hours: 1))
            .millisecondsSinceEpoch ~/
        1000;

    test('ID token claims are checked: issuer, audience, nonce, expiry', () {
      final good = {
        'iss': 'https://auth.openai.com',
        'aud': 'app_1',
        'nonce': 'n1',
        'exp': future,
      };
      String? check(Map<String, dynamic> c) =>
          ChatGptAuthService.idTokenProblem(jwt(c),
              clientId: 'app_1', nonce: 'n1');
      expect(check(good), isNull);
      expect(
          check({
            ...good,
            'aud': ['x', 'app_1']
          }),
          isNull);
      expect(check({...good, 'iss': 'https://evil.example'}), isNotNull);
      expect(check({...good, 'aud': 'other_app'}), isNotNull);
      expect(check({...good, 'nonce': 'replayed'}), isNotNull);
      expect(check({...good, 'exp': 1000}), isNotNull);
      expect(
        ChatGptAuthService.idTokenProblem('garbage',
            clientId: 'app_1', nonce: 'n1'),
        isNotNull,
      );
      expect(
        ChatGptAuthService.idTokenProblem(null, clientId: 'app_1', nonce: 'n1'),
        isNotNull,
      );
      expect(
        ChatGptAuthService.idTokenProblem('', clientId: 'app_1', nonce: 'n1'),
        isNotNull,
      );
    });

    test('a sign-in response without an ID token is refused', () async {
      final secrets = _MemSecrets();
      final auth = _authWith(
        MockClient((request) async => http.Response(
              jsonEncode({
                'access_token': 'tok',
                'refresh_token': 'ref',
                'scope': 'openid chatgpt.tokens.use.direct',
                'expires_in': 3600,
              }),
              200,
            )),
        secrets: secrets,
      );
      await expectLater(
        auth.exchangeAuthorizationCode(
          code: 'c',
          codeVerifier: 'v',
          redirectUri: 'http://127.0.0.1:1/callback',
          clientId: 'app_1',
          hostId: 'urn:uuid:x',
          expectedNonce: 'n1',
        ),
        throwsA(isA<ChatGptSignInException>()),
      );
      expect(await secrets.readChatGptTokensJson(), isNull);
    });

    test('a token response without plan scope is refused', () async {
      final secrets = _MemSecrets();
      final auth = _authWith(
        MockClient((request) async => http.Response(
              jsonEncode({
                'access_token': 'tok',
                'refresh_token': 'ref',
                'scope': 'openid profile email',
                'expires_in': 3600,
              }),
              200,
            )),
        secrets: secrets,
      );
      await expectLater(
        auth.exchangeAuthorizationCode(
          code: 'c',
          codeVerifier: 'v',
          redirectUri: 'http://127.0.0.1:1/callback',
          clientId: 'app_1',
          hostId: 'urn:uuid:x',
        ),
        throwsA(isA<ChatGptSignInException>()),
      );
      expect(await secrets.readChatGptTokensJson(), isNull);
    });

    test('only documented refresh codes end the session', () {
      for (final code in ChatGptAuthService.terminalRefreshErrorCodes) {
        expect(ChatGptAuthService.isTerminalRefreshError(400, code), isTrue);
      }
      expect(ChatGptAuthService.isTerminalRefreshError(400, 'invalid_client'),
          isFalse);
      expect(ChatGptAuthService.isTerminalRefreshError(502, null), isFalse);
      expect(ChatGptAuthService.isTerminalRefreshError(429, null), isFalse);
      expect(ChatGptAuthService.isTerminalRefreshError(401, null), isTrue);
    });

    test('sign-out revokes the refresh token, then deletes local tokens',
        () async {
      final secrets = _MemSecrets();
      await secrets.writeChatGptTokensJson(_bundleJson(
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ));
      Map<String, String>? revoked;
      final auth = _authWith(
        MockClient((request) async {
          if (request.url.path.endsWith('openid-configuration')) {
            return http.Response(
              jsonEncode({
                'revocation_endpoint': 'https://auth.openai.com/oauth/revoke',
              }),
              200,
            );
          }
          revoked = request.bodyFields;
          return http.Response('', 200);
        }),
        secrets: secrets,
      );
      await auth.signOut();
      expect(revoked?['token'], 'ref_old');
      expect(revoked?['token_type_hint'], 'refresh_token');
      expect(revoked?['client_id'], 'oaiapp_issued_1');
      expect(await secrets.readChatGptTokensJson(), isNull);
    });

    test('sign-out still clears tokens when revocation fails', () async {
      final secrets = _MemSecrets();
      await secrets.writeChatGptTokensJson(_bundleJson(
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ));
      final auth = _authWith(
        MockClient((request) async =>
            throw http.ClientException('offline', request.url)),
        secrets: secrets,
      );
      await auth.signOut();
      expect(await secrets.readChatGptTokensJson(), isNull);
    });

    test('a stalled discovery request does not block sign-out', () async {
      final secrets = _MemSecrets();
      await secrets.writeChatGptTokensJson(_bundleJson(
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ));
      final auth = _authWith(
        MockClient((request) => Completer<http.Response>().future),
        secrets: secrets,
        revokeTimeout: const Duration(milliseconds: 50),
      );
      await auth.signOut().timeout(const Duration(seconds: 5));
      expect(await secrets.readChatGptTokensJson(), isNull);
    });

    Future<void> hitCallback(Uri authorize, {String? clientId}) async {
      final redirect = Uri.parse(authorize.queryParameters['redirect_uri']!);
      final callback = redirect.replace(queryParameters: {
        'code': 'code_1',
        'state': authorize.queryParameters['state']!,
        if (clientId != null) 'client_id': clientId,
      });
      final client = HttpClient();
      final req = await client.getUrl(callback);
      final res = await req.close();
      await res.drain<void>();
      client.close();
    }

    test('a denied consent ends with a readable message', () async {
      final auth = _authWith(
        MockClient((request) async => http.Response('unexpected', 500)),
        storage: _MemStorage(),
      );
      final flow = await auth.beginLoopbackSignIn();
      final redirect =
          Uri.parse(flow.authorizeUri.queryParameters['redirect_uri']!);
      final client = HttpClient();
      final res = await (await client.getUrl(redirect.replace(queryParameters: {
        'error': 'access_denied',
        'error_description':
            'The resource owner or authorization server denied the request.',
        'state': flow.authorizeUri.queryParameters['state']!,
      })))
          .close();
      await res.drain<void>();
      client.close();
      // Give the loopback server a full event-loop turn to complete with an
      // error before attaching expectLater, ensuring no unhandled async error.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await expectLater(
        flow.completion,
        throwsA(isA<ChatGptSignInException>()
            .having((e) => e.message, 'message', contains('cancelled'))
            .having((e) => e.toString(), 'text', isNot(contains('Bad state')))),
      );
      expect(authorizationErrorMessage('server_error', null),
          contains('server_error'));
    });

    test('cancelling without awaiting completion causes no unhandled error',
        () async {
      final auth = _authWith(
        MockClient((request) async => http.Response('unexpected', 500)),
        storage: _MemStorage(),
      );
      final flow = await auth.beginLoopbackSignIn();
      await flow.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    test('saves the issued client ID before the exchange, even if it fails',
        () async {
      final storage = _MemStorage();
      final auth = _authWith(
        MockClient((request) async =>
            http.Response(jsonEncode({'error': 'invalid_grant'}), 400)),
        storage: storage,
      );
      final flow = await auth.beginLoopbackSignIn();
      expect(flow.authorizeUri.queryParameters['client_id'],
          'dynamic_agent_client');
      await hitCallback(flow.authorizeUri, clientId: 'app_issued_7');
      await expectLater(
          flow.completion, throwsA(isA<ChatGptSignInException>()));
      final meta = storage.getSetting(AppConstants.chatGptAccountMetaKey);
      expect((meta as Map)['clientId'], 'app_issued_7');

      // The next attempt reauthorizes with the saved ID instead of
      // registering another app.
      final retry = await auth.beginLoopbackSignIn();
      expect(retry.authorizeUri.queryParameters['client_id'], 'app_issued_7');
      expect(retry.authorizeUri.queryParameters.containsKey('agent_name_hint'),
          isFalse);
      await retry.cancel();
      await expectLater(retry.completion, throwsA(isA<StateError>()));
    });

    test('rejects a callback whose client ID differs from the saved one',
        () async {
      final storage = _MemStorage();
      await storage.saveSetting(
          AppConstants.chatGptAccountMetaKey, {'clientId': 'app_saved'});
      var tokenCalls = 0;
      final auth = _authWith(
        MockClient((request) async {
          tokenCalls++;
          return http.Response('{}', 500);
        }),
        storage: storage,
      );
      final flow = await auth.beginLoopbackSignIn();
      await hitCallback(flow.authorizeUri, clientId: 'app_someone_else');
      await expectLater(
          flow.completion, throwsA(isA<ChatGptSignInException>()));
      expect(tokenCalls, 0);
    });
  });

  group('ChatGPT plan request errors', () {
    test('describes gateway, limit and sign-in errors in plain words', () {
      final d = ChatGptResponsesInferenceService.describeHttpError;
      expect(d(502, '<html>Bad Gateway</html>'), contains('temporarily'));
      expect(d(502, '<html>Bad Gateway</html>'), isNot(contains('<html>')));
      expect(
        d(429,
            '{"error":{"code":"subscription_sharing_usage_limit_exceeded"}}'),
        contains('settings/usage'),
      );
      expect(d(401, '{}'), contains('sign in'));
      expect(
          d(403, '{"error":{"code":"subscription_sharing_user_not_eligible"}}'),
          contains('cannot be used'));
    });

    ChatGptResponsesInferenceService serviceWith(http.Client client) {
      final storage = _MemStorage();
      final secrets = _MemSecrets()
        .._chatGptJson = _bundleJson(
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
      final policy = NetworkPolicyService.test()..init(storage);
      final gateway = NetworkGateway(policy: policy, client: client);
      return ChatGptResponsesInferenceService(
        authService: ChatGptAuthService(
          storage: storage,
          secrets: secrets,
          policy: policy,
          network: gateway,
          awaitDns: _noDns,
        ),
        network: gateway,
      );
    }

    const request = ChatRequest(
      modelId: 'chatgpt_plan::gpt-5.2',
      messages: [ChatRequestMessage(role: 'user', content: 'Hi')],
    );

    http.StreamedResponse sse(String body, [int status = 200]) =>
        http.StreamedResponse(Stream.value(utf8.encode(body)), status);

    test('retries a 502 before streaming starts', () async {
      var calls = 0;
      final service = serviceWith(MockClient.streaming((req, body) async {
        calls++;
        if (calls == 1) return sse('<html>Bad Gateway</html>', 502);
        return sse(
            'data: {"type":"response.output_text.delta","delta":"ok"}\n\n'
            'data: {"type":"response.completed","response":{}}\n\n');
      }));
      final text = (await service.chatStream(request).toList())
          .map((c) => c.text)
          .join();
      expect(text, 'ok');
      expect(calls, 2);
    });

    test('response.failed with a usage-limit code becomes a clear error',
        () async {
      final service = serviceWith(MockClient.streaming((req, body) async => sse(
          'data: {"type":"response.failed","response":{"error":{"code":"subscription_sharing_usage_limit_exceeded","message":"x"}}}\n\n')));
      await expectLater(
        service.chatStream(request).toList(),
        throwsA(isA<InferenceError>()
            .having((e) => e.toString(), 'message', contains('limit'))),
      );
    });

    test('a stream that ends without response.completed fails', () async {
      final service = serviceWith(MockClient.streaming((req, body) async => sse(
          'data: {"type":"response.output_text.delta","delta":"half"}\n\n')));
      await expectLater(
        service.chatStream(request).toList(),
        throwsA(isA<InferenceError>()),
      );
    });
  });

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
        awaitDns: _noDns,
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
        awaitDns: _noDns,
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
      // Once before sending, once after the DNS failure.
      expect(foregroundWaits, 2);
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
        awaitDns: _noDns,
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
        awaitDns: _noDns,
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
        awaitDns: _noDns,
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
