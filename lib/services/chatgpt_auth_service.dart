import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import 'app_secret_service.dart';
import 'network_gateway.dart';
import 'network_policy_service.dart';
import 'storage_service.dart';

class ChatGptAccountState {
  final bool signedIn;
  final String? clientId;
  final String? hostId;
  final String? accountLabel;
  final DateTime? expiresAt;

  const ChatGptAccountState({
    this.signedIn = false,
    this.clientId,
    this.hostId,
    this.accountLabel,
    this.expiresAt,
  });

  bool get isExpired =>
      expiresAt != null &&
      DateTime.now().toUtc().isAfter(
            expiresAt!.subtract(const Duration(seconds: 60)),
          );
}

class ChatGptTokenBundle {
  final String accessToken;
  final String? refreshToken;
  final String? idToken;
  final String clientId;
  final String? accountLabel;
  final DateTime? expiresAt;

  const ChatGptTokenBundle({
    required this.accessToken,
    this.refreshToken,
    this.idToken,
    required this.clientId,
    this.accountLabel,
    this.expiresAt,
  });

  bool get needsRefresh =>
      expiresAt != null &&
      DateTime.now().toUtc().isAfter(
            expiresAt!.subtract(const Duration(seconds: 60)),
          );

  Map<String, dynamic> toJson() => {
        'access_token': accessToken,
        if (refreshToken != null) 'refresh_token': refreshToken,
        if (idToken != null) 'id_token': idToken,
        'client_id': clientId,
        if (accountLabel != null) 'account_label': accountLabel,
        if (expiresAt != null)
          'expires_at': expiresAt!.toUtc().toIso8601String(),
      };

  static ChatGptTokenBundle? tryFromJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      final access = map['access_token'] as String?;
      final clientId = map['client_id'] as String?;
      if (access == null ||
          access.isEmpty ||
          clientId == null ||
          clientId.isEmpty) {
        return null;
      }
      return ChatGptTokenBundle(
        accessToken: access,
        refreshToken: map['refresh_token'] as String?,
        idToken: map['id_token'] as String?,
        clientId: clientId,
        accountLabel: map['account_label'] as String?,
        expiresAt: map['expires_at'] is String
            ? DateTime.tryParse(map['expires_at'] as String)
            : null,
      );
    } catch (_) {
      return null;
    }
  }
}

/// A Sign in with ChatGPT failure with a message meant for the user.
class ChatGptSignInException implements Exception {
  const ChatGptSignInException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// User-facing text for an `error` returned to the OAuth callback.
@visibleForTesting
String authorizationErrorMessage(String error, String? description) {
  if (error == 'access_denied') {
    return 'ChatGPT sign-in was cancelled. If OpenAI said a required '
        'permission is unavailable, this ChatGPT plan or workspace '
        'can\'t be used with Blorple.';
  }
  final detail = (description == null || description.trim().isEmpty)
      ? error
      : description.trim();
  return 'OpenAI did not sign you in ($detail). Try again.';
}

/// User-facing text for a failed authorization-code exchange.
@visibleForTesting
String exchangeFailureMessage(int statusCode, String? detail) {
  if (detail == 'invalid_grant') {
    return 'That sign-in link expired or was already used. '
        'Tap Continue with ChatGPT to try again.';
  }
  if (statusCode >= 500 || statusCode == 429) {
    return 'OpenAI sign-in is temporarily unavailable (HTTP $statusCode). '
        'Try again in a moment.';
  }
  return detail != null
      ? 'OpenAI sign-in failed (HTTP $statusCode: $detail).'
      : 'OpenAI sign-in failed (HTTP $statusCode).';
}

/// Implements OpenAI's "Sign in with ChatGPT" OAuth 2.0 PKCE flow for
/// open-source local apps (`client_id=dynamic_agent_client`, stable opaque
/// `ext_agent_host_id`, loopback callback on `127.0.0.1`).
///
/// Security & Privacy invariants:
/// - Tokens live ONLY in [AppSecretService] (`FlutterSecureStorage`), never in
///   Hive settings or encrypted backup archives.
/// - All token exchanges/refreshes go through [NetworkGateway] to OpenAI hosts
///   ONLY (`auth.openai.com`), so Strict Offline mode blocks them completely.
class ChatGptAuthService {
  static const String dynamicRegistrationClientId = 'dynamic_agent_client';
  static const String appDisplayName = 'Blorple';
  static const String manageUsageUrl = 'https://chatgpt.com/settings/usage';
  static const String apiResource = 'https://api.openai.com/v1';
  static const String authorizeEndpoint =
      'https://auth.openai.com/api/accounts/authorize';
  static const String tokenEndpoint =
      'https://auth.openai.com/api/accounts/oauth/token';
  static const String discoveryEndpoint =
      'https://auth.openai.com/.well-known/openid-configuration';
  static const String scopes =
      'openid profile email offline_access resource.invoke chatgpt.tokens.use.direct';

  /// Strict host allow-list: ChatGPT OAuth tokens must never be sent anywhere else.
  static const Set<String> allowedTokenHosts = {
    'api.openai.com',
    'auth.openai.com',
  };

  ChatGptAuthService({
    required AppSecretService secrets,
    required StorageService storage,
    NetworkGateway? network,
    NetworkPolicyService? policy,
    @visibleForTesting Future<void> Function(String host)? awaitDns,
    @visibleForTesting Duration revokeTimeout = const Duration(seconds: 8),
  })  : _secrets = secrets,
        _storage = storage,
        _awaitDnsFor = awaitDns ?? _awaitDns,
        _revokeTimeout = revokeTimeout,
        _policy = policy ?? NetworkPolicyService(),
        _network = network ?? NetworkGateway(policy: policy);

  final AppSecretService _secrets;
  final StorageService _storage;
  final NetworkGateway _network;
  final NetworkPolicyService _policy;
  final Future<void> Function(String host) _awaitDnsFor;

  /// Upper bound on the whole best-effort revocation (discovery + revoke), so
  /// a stalled request never keeps sign-out from deleting local tokens.
  final Duration _revokeTimeout;
  static const _uuid = Uuid();

  static bool isAllowedOpenAiHost(Uri uri) {
    return uri.scheme == 'https' &&
        allowedTokenHosts.contains(uri.host.toLowerCase());
  }

  /// Generates and persists a stable opaque `ext_agent_host_id` (`urn:uuid:...`)
  /// once per host lifecycle before the first sign-in.
  Future<String> ensureHostId() async {
    final existing = _storage.getSetting(AppConstants.chatGptHostIdKey);
    if (existing is String && existing.startsWith('urn:uuid:')) {
      return existing;
    }
    final fresh = 'urn:uuid:${_uuid.v4()}';
    await _storage.saveSetting(AppConstants.chatGptHostIdKey, fresh);
    return fresh;
  }

  Future<ChatGptAccountState> getAccountState() async {
    final hostId =
        _storage.getSetting(AppConstants.chatGptHostIdKey) as String?;
    final bundle = ChatGptTokenBundle.tryFromJson(
      await _secrets.readChatGptTokensJson(),
    );
    if (bundle == null) {
      return ChatGptAccountState(signedIn: false, hostId: hostId);
    }
    return ChatGptAccountState(
      signedIn: true,
      clientId: bundle.clientId,
      hostId: hostId,
      accountLabel: bundle.accountLabel,
      expiresAt: bundle.expiresAt,
    );
  }

  /// Prepares PKCE + state + nonce + local loopback callback URI and returns
  /// the authorization URL to launch in the system browser, along with a
  /// future that resolves once the loopback callback exchanges the code.
  Future<
      ({
        Uri authorizeUri,
        Future<ChatGptAccountState> completion,
        Future<void> Function() cancel
      })> beginLoopbackSignIn({
    Duration timeout = const Duration(minutes: 5),
    Future<void> Function()? waitForForeground,
  }) async {
    if (_policy.isStrictOfflineMode) {
      throw const NetworkPolicyError(
        'Sign in with ChatGPT is blocked while Strict Offline mode is on.',
      );
    }
    final hostId = await ensureHostId();
    final existingMeta =
        _storage.getSetting(AppConstants.chatGptAccountMetaKey);
    final rawSavedClientId =
        (existingMeta is Map && existingMeta['clientId'] is String)
            ? (existingMeta['clientId'] as String).trim()
            : null;
    final savedClientId = (rawSavedClientId != null &&
            rawSavedClientId.isNotEmpty &&
            rawSavedClientId != dynamicRegistrationClientId)
        ? rawSavedClientId
        : null;

    final verifier = _randomBase64Url(48);
    final challenge =
        base64UrlEncode(sha256.convert(utf8.encode(verifier)).bytes)
            .replaceAll('=', '');
    final state = _randomBase64Url(24);
    final nonce = _randomBase64Url(24);

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final redirectUri = 'http://127.0.0.1:${server.port}/callback';

    final authUri = buildAuthorizationUri(
      clientId: savedClientId ?? dynamicRegistrationClientId,
      redirectUri: redirectUri,
      codeChallenge: challenge,
      state: state,
      nonce: nonce,
      hostId: hostId,
    );

    final completer = Completer<ChatGptAccountState>();
    // Callers may cancel the flow without awaiting `completion` (e.g. if
    // launching the browser fails) or receive a fast callback before attaching
    // a listener. Mark the future so an early error never surfaces as an
    // unhandled async error while `await flow.completion` still throws it.
    completer.future.ignore();
    Timer? timer;

    Future<void> cleanup() async {
      timer?.cancel();
      try {
        await server.close(force: true);
      } catch (_) {}
    }

    timer = Timer(timeout, () async {
      await cleanup();
      if (!completer.isCompleted) {
        completer.completeError(
          TimeoutException('Sign in with ChatGPT timed out.'),
        );
      }
    });

    unawaited(() async {
      try {
        await for (final request in server) {
          if (request.uri.path != '/callback') {
            request.response
              ..statusCode = HttpStatus.notFound
              ..write('Not found');
            await request.response.close();
            continue;
          }

          final q = request.uri.queryParameters;
          final error = q['error'];
          if (error != null && error.isNotEmpty) {
            request.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.html
              ..write(_callbackHtml(
                title: 'Sign-in cancelled',
                body: 'You can close this tab and return to Blorple.',
              ));
            await request.response.close();
            await cleanup();
            if (!completer.isCompleted) {
              completer.completeError(ChatGptSignInException(
                authorizationErrorMessage(error, q['error_description']),
              ));
            }
            return;
          }

          final returnedState = q['state'];
          final code = q['code'];
          final callbackClientId = q['client_id']?.trim();
          final hasCallbackClientId =
              callbackClientId != null && callbackClientId.isNotEmpty;
          final issuedClientId = hasCallbackClientId
              ? callbackClientId
              : (savedClientId ?? dynamicRegistrationClientId);
          debugPrint(
            '[ChatGptAuth] callback keys=${q.keys.toList()} '
            'hasCallbackClientId=${callbackClientId != null && callbackClientId.isNotEmpty} '
            'clientPrefix=${issuedClientId.length > 10 ? issuedClientId.substring(0, 10) : issuedClientId} '
            'redirectUri=$redirectUri',
          );
          if (returnedState != state || code == null || code.isEmpty) {
            request.response
              ..statusCode = HttpStatus.badRequest
              ..write('Invalid OAuth state or missing authorization code.');
            await request.response.close();
            continue;
          }

          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.html
            ..write(_callbackHtml(
              title: 'Returning to Blorple…',
              body: 'Tap below if Blorple does not open automatically.',
              returnUrl: 'blorple://oauth-return',
            ));
          await request.response.close();
          await cleanup();

          // On Android 12+, Chrome Custom Tabs keeps Blorple in the background
          // while hitting 127.0.0.1/callback, which causes OS DNS blocking
          // (errno = 7) until Blorple resumes to the foreground.
          if (waitForForeground != null) {
            await waitForForeground();
          }

          if (issuedClientId == dynamicRegistrationClientId) {
            throw const ChatGptSignInException(
              'OpenAI did not finish registering Blorple. Try again.',
            );
          }
          // On reauthorization the callback may omit client_id; if it is
          // present it must be the one we saved (OpenAI SIWC spec).
          if (savedClientId != null &&
              hasCallbackClientId &&
              callbackClientId != savedClientId) {
            throw const ChatGptSignInException(
              'OpenAI returned a different app registration. Try again.',
            );
          }
          // Keep the issued client ID before exchanging the code, so a failed
          // exchange never makes the next attempt register another app.
          await _saveClientId(issuedClientId);

          final account = await exchangeAuthorizationCode(
            code: code,
            codeVerifier: verifier,
            redirectUri: redirectUri,
            clientId: issuedClientId,
            hostId: hostId,
            expectedNonce: nonce,
            waitForForeground: waitForForeground,
          );
          if (!completer.isCompleted) {
            completer.complete(account);
          }
          return;
        }
      } catch (e) {
        await cleanup();
        if (!completer.isCompleted) {
          completer.completeError(e);
        }
      }
    }());

    return (
      authorizeUri: authUri,
      completion: completer.future,
      cancel: () async {
        await cleanup();
        if (!completer.isCompleted) {
          completer.completeError(StateError('Sign-in cancelled.'));
        }
      },
    );
  }

  static Uri buildAuthorizationUri({
    required String clientId,
    required String redirectUri,
    required String codeChallenge,
    required String state,
    required String nonce,
    required String hostId,
  }) {
    final isDynamic = clientId == dynamicRegistrationClientId;
    return Uri.parse(authorizeEndpoint).replace(
      queryParameters: {
        'response_type': 'code',
        'client_id': clientId,
        'redirect_uri': redirectUri,
        'scope': scopes,
        'resource': apiResource,
        'code_challenge': codeChallenge,
        'code_challenge_method': 'S256',
        'state': state,
        'nonce': nonce,
        'ext_agent_host_id': hostId,
        if (isDynamic) 'agent_name_hint': appDisplayName,
      },
    );
  }

  /// True only for failures that happen before the request reaches OpenAI
  /// (DNS blocked while Android restores network access, connection refused,
  /// TLS handshake). Those are safe to retry.
  ///
  /// A dropped connection ("connection reset", "connection closed") is NOT
  /// retried: OpenAI may already have received the request, and an
  /// authorization code or rotated refresh token works only once, so a resend
  /// fails with `invalid_grant` even though the first attempt succeeded.
  @visibleForTesting
  static bool isRetryBeforeSendError(Object error) {
    if (error is NetworkPolicyError) return false;
    if (error is HandshakeException) return true;
    final msg = error.toString().toLowerCase();
    if (msg.contains('connection reset') || msg.contains('connection closed')) {
      return false;
    }
    return msg.contains('failed host lookup') ||
        msg.contains('errno = 7') ||
        msg.contains('temporary failure in name resolution') ||
        msg.contains('no address associated with hostname') ||
        msg.contains('connection refused') ||
        msg.contains('network is unreachable');
  }

  /// Waits (briefly) until [host] resolves, so a single-use OAuth request is
  /// not sent while Android still blocks DNS for an app that has just come
  /// back from the browser.
  static Future<void> _awaitDns(String host) async {
    const delaysMs = [0, 250, 500, 750, 1000, 1500, 2000];
    for (final delay in delaysMs) {
      if (delay > 0) await Future<void>.delayed(Duration(milliseconds: delay));
      try {
        final found = await InternetAddress.lookup(host)
            .timeout(const Duration(seconds: 2));
        if (found.isNotEmpty) return;
      } catch (_) {}
    }
  }

  Future<http.Response> _postWithTransientRetry(
    Uri uri, {
    required String trigger,
    required String infoSent,
    required Map<String, String> headers,
    required Object body,
    Future<void> Function()? waitForForeground,
  }) async {
    const backoffMs = [350, 700, 1100, 1600, 2200, 3000];
    Object? lastError;
    for (var attempt = 0; attempt <= backoffMs.length; attempt++) {
      if (_policy.isStrictOfflineMode) {
        throw const NetworkPolicyError(
          'Sign in with ChatGPT is blocked while Strict Offline mode is on.',
        );
      }
      try {
        return await _network.post(
          uri,
          purpose: ConnectionPurpose.remoteInference,
          trigger: trigger,
          infoSent: infoSent,
          headers: headers,
          body: body,
        );
      } catch (e) {
        lastError = e;
        if (!isRetryBeforeSendError(e) || attempt >= backoffMs.length) {
          rethrow;
        }
        if (waitForForeground != null) {
          await waitForForeground();
        }
        await Future<void>.delayed(Duration(milliseconds: backoffMs[attempt]));
        // Probe DNS before retrying so the single-use OAuth code isn't spent
        // while Android is still restoring UID network access.
        try {
          await InternetAddress.lookup(uri.host)
              .timeout(const Duration(seconds: 2));
        } catch (_) {}
      }
    }
    throw lastError ?? StateError('OpenAI request failed.');
  }

  Future<ChatGptAccountState> exchangeAuthorizationCode({
    required String code,
    required String codeVerifier,
    required String redirectUri,
    required String clientId,
    required String hostId,
    String? expectedNonce,
    Future<void> Function()? waitForForeground,
  }) async {
    final uri = Uri.parse(tokenEndpoint);
    if (!isAllowedOpenAiHost(uri)) {
      throw const NetworkPolicyError('Refused non-OpenAI token endpoint.');
    }
    if (waitForForeground != null) await waitForForeground();
    await _awaitDnsFor(uri.host);
    // Per OpenAI SIWC open-source spec: POST form-encoded authorization_code
    // grant with issued client_id, code, code_verifier, redirect_uri, resource
    // (no client_secret and no ext_agent_host_id on the token endpoint).
    final resp = await _postWithTransientRetry(
      uri,
      trigger: 'chatgpt_siwc_token_exchange',
      infoSent: 'OAuth authorization code, PKCE verifier, and client ID',
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: {
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': redirectUri,
        'client_id': clientId,
        'code_verifier': codeVerifier,
        'resource': apiResource,
      },
      waitForForeground: waitForForeground,
    );
    if (resp.statusCode != 200) {
      debugPrint(
        '[ChatGptAuth] token exchange HTTP ${resp.statusCode}: ${resp.body}',
      );
      final code = _extractOAuthErrorCode(resp.body);
      if (code == 'invalid_client') {
        await _storage.deleteSetting(AppConstants.chatGptAccountMetaKey);
      }
      throw ChatGptSignInException(
        exchangeFailureMessage(
          resp.statusCode,
          code ?? _extractSafeOAuthError(resp.body),
        ),
      );
    }
    return _persistTokenResponse(
      resp.body,
      clientId: clientId,
      hostId: hostId,
      expectedNonce: expectedNonce,
    );
  }

  /// Returns a valid OAuth access token, refreshing automatically when near
  /// expiry, or null if not signed in. Blocked in Strict Offline mode.
  Future<String?> getValidAccessToken() async {
    if (_policy.isStrictOfflineMode) {
      throw const NetworkPolicyError(
        'ChatGPT plan requests are blocked while Strict Offline mode is on.',
      );
    }
    final bundle = ChatGptTokenBundle.tryFromJson(
      await _secrets.readChatGptTokensJson(),
    );
    if (bundle == null) return null;
    if (!bundle.needsRefresh) return bundle.accessToken;
    if (bundle.refreshToken == null || bundle.refreshToken!.isEmpty) {
      return bundle.accessToken;
    }

    // One refresh at a time: OpenAI rotates refresh tokens, so two parallel
    // refreshes with the same token make the second fail with invalid_grant
    // (for example the model list and a chat request starting together).
    final inFlight = _refreshInFlight;
    if (inFlight != null) return inFlight;
    final refresh = _refresh(bundle);
    _refreshInFlight = refresh;
    try {
      return await refresh;
    } finally {
      if (identical(_refreshInFlight, refresh)) _refreshInFlight = null;
    }
  }

  Future<String?>? _refreshInFlight;

  Future<String?> _refresh(ChatGptTokenBundle bundle) async {
    final hostId = await ensureHostId();
    final uri = Uri.parse(tokenEndpoint);
    if (!isAllowedOpenAiHost(uri)) {
      throw const NetworkPolicyError('Refused non-OpenAI token endpoint.');
    }
    final resp = await _postWithTransientRetry(
      uri,
      trigger: 'chatgpt_siwc_token_refresh',
      infoSent: 'OAuth refresh token and client ID',
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: {
        'grant_type': 'refresh_token',
        'refresh_token': bundle.refreshToken!,
        'client_id': bundle.clientId,
        'resource': apiResource,
      },
    );
    if (resp.statusCode != 200) {
      final detail = _extractSafeOAuthError(resp.body);
      // Only a refresh token OpenAI reports as unusable ends the session.
      // A network or server failure (502 Bad Gateway, 503, 429) is temporary
      // and must never erase the sign-in (OpenAI SIWC errors-and-recovery).
      if (isTerminalRefreshError(
        resp.statusCode,
        _extractOAuthErrorCode(resp.body),
      )) {
        await signOut(revoke: false);
        throw ChatGptSignInException(
          'Your ChatGPT sign-in expired. Sign in again.',
        );
      }
      final expiresAt = bundle.expiresAt;
      if (expiresAt != null && DateTime.now().toUtc().isBefore(expiresAt)) {
        return bundle.accessToken;
      }
      final temporary = resp.statusCode >= 500 || resp.statusCode == 429;
      throw ChatGptSignInException(
        temporary
            ? 'ChatGPT is temporarily unavailable (HTTP ${resp.statusCode}). '
                'Try again in a moment.'
            : 'Could not refresh your ChatGPT sign-in (HTTP ${resp.statusCode}'
                '${detail != null ? ': $detail' : ''}). Try again.',
      );
    }
    await _persistTokenResponse(
      resp.body,
      clientId: bundle.clientId,
      hostId: hostId,
      fallbackRefreshToken: bundle.refreshToken,
    );
    final refreshed = ChatGptTokenBundle.tryFromJson(
      await _secrets.readChatGptTokensJson(),
    );
    return refreshed?.accessToken;
  }

  Future<ChatGptAccountState> _persistTokenResponse(
    String responseBody, {
    required String clientId,
    required String hostId,
    String? fallbackRefreshToken,
    String? expectedNonce,
  }) async {
    final decoded = jsonDecode(responseBody);
    if (decoded is! Map) {
      throw StateError('Malformed OpenAI token response.');
    }
    final accessToken = decoded['access_token'] as String? ?? '';
    if (accessToken.isEmpty) {
      throw StateError('OpenAI token response contained no access_token.');
    }
    final grantedScope = decoded['scope'];
    if (grantedScope is String &&
        !grantedScope.split(' ').contains('chatgpt.tokens.use.direct')) {
      throw const ChatGptSignInException(
        'ChatGPT did not allow plan usage for Blorple. '
        'Sign in again and allow access.',
      );
    }
    if (expectedNonce != null) {
      final problem = idTokenProblem(
        decoded['id_token'] as String?,
        clientId: (decoded['client_id'] as String?) ?? clientId,
        nonce: expectedNonce,
      );
      if (problem != null) {
        throw ChatGptSignInException('Sign-in check failed: $problem');
      }
    }
    final refreshToken =
        (decoded['refresh_token'] as String?) ?? fallbackRefreshToken;
    final idToken = decoded['id_token'] as String?;
    final resolvedClientId = (decoded['client_id'] as String?) ?? clientId;
    final expiresIn = (decoded['expires_in'] as num?)?.toInt();
    final expiresAt = expiresIn != null
        ? DateTime.now().toUtc().add(Duration(seconds: expiresIn))
        : null;
    final accountLabel = _extractLabelFromJwt(idToken);

    final bundle = ChatGptTokenBundle(
      accessToken: accessToken,
      refreshToken: refreshToken,
      idToken: idToken,
      clientId: resolvedClientId,
      accountLabel: accountLabel,
      expiresAt: expiresAt,
    );

    // Tokens ONLY in FlutterSecureStorage (never Hive/backups).
    await _secrets.writeChatGptTokensJson(jsonEncode(bundle.toJson()));
    // Non-secret metadata for display & reusing issued client_id.
    await _storage.saveSetting(AppConstants.chatGptAccountMetaKey, {
      if (resolvedClientId.isNotEmpty &&
          resolvedClientId != dynamicRegistrationClientId)
        'clientId': resolvedClientId,
      if (accountLabel != null) 'accountLabel': accountLabel,
    });
    await _storage.saveSetting(AppConstants.chatGptEnabledKey, true);

    return ChatGptAccountState(
      signedIn: true,
      clientId: resolvedClientId,
      hostId: hostId,
      accountLabel: accountLabel,
      expiresAt: expiresAt,
    );
  }

  /// Signs out. With [revoke], first asks OpenAI to revoke the refresh token
  /// (best effort, as the SIWC docs recommend); local tokens are always
  /// deleted, even when revocation fails or the phone is offline.
  Future<void> signOut({bool revoke = true}) async {
    if (revoke) {
      try {
        await _revokeRefreshToken().timeout(_revokeTimeout);
      } catch (e) {
        debugPrint('[ChatGptAuth] revocation skipped: $e');
      }
    }
    await _secrets.deleteChatGptTokens();
    await _storage.deleteSetting(AppConstants.chatGptAccountMetaKey);
    await _storage.saveSetting(AppConstants.chatGptEnabledKey, false);
  }

  Future<void> _saveClientId(String clientId) async {
    final meta = _storage.getSetting(AppConstants.chatGptAccountMetaKey);
    await _storage.saveSetting(AppConstants.chatGptAccountMetaKey, {
      if (meta is Map) ...Map<String, dynamic>.from(meta),
      'clientId': clientId,
    });
  }

  Future<void> _revokeRefreshToken() async {
    if (_policy.isStrictOfflineMode) return;
    final bundle = ChatGptTokenBundle.tryFromJson(
      await _secrets.readChatGptTokensJson(),
    );
    final refreshToken = bundle?.refreshToken;
    if (bundle == null || refreshToken == null || refreshToken.isEmpty) return;
    final discovery = await _network.get(
      Uri.parse(discoveryEndpoint),
      purpose: ConnectionPurpose.remoteInference,
      trigger: 'chatgpt_siwc_discovery',
      infoSent: 'None (public OpenID configuration)',
    );
    if (discovery.statusCode != 200) return;
    final config = jsonDecode(discovery.body);
    final endpoint = config is Map ? config['revocation_endpoint'] : null;
    if (endpoint is! String) return;
    final uri = Uri.parse(endpoint);
    if (!isAllowedOpenAiHost(uri)) return;
    await _network.post(
      uri,
      purpose: ConnectionPurpose.remoteInference,
      trigger: 'chatgpt_siwc_revoke',
      infoSent: 'OAuth refresh token and client ID (to revoke it)',
      headers: const {
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: {
        'token': refreshToken,
        'token_type_hint': 'refresh_token',
        'client_id': bundle.clientId,
      },
    );
  }

  /// Refresh-token error codes that mean the session is over and the user
  /// must sign in again (OpenAI SIWC errors-and-recovery). Anything else is
  /// treated as temporary and keeps the saved tokens.
  static const Set<String> terminalRefreshErrorCodes = {
    'invalid_grant',
    'invalid_refresh_token',
    'token_expired',
    'refresh_token_expired',
    'refresh_token_invalidated',
    'refresh_token_reused',
  };

  @visibleForTesting
  static bool isTerminalRefreshError(int statusCode, String? errorCode) {
    if (errorCode != null) return terminalRefreshErrorCodes.contains(errorCode);
    // No code: a plain 401 means the token was not accepted.
    return statusCode == 401;
  }

  /// Checks the ID token's claims before its identity is trusted: issuer,
  /// audience, nonce and expiry. Returns a short problem, or null when it
  /// passes. A missing ID token is a problem: sign-in requests `openid`, so
  /// a code-flow response must carry one. (The token arrives over TLS
  /// straight from auth.openai.com.)
  @visibleForTesting
  static String? idTokenProblem(
    String? idToken, {
    required String clientId,
    required String nonce,
  }) {
    if (idToken == null || idToken.isEmpty) return 'no ID token.';
    final claims = _jwtClaims(idToken);
    if (claims == null) return 'unreadable ID token.';
    if (claims['iss'] != 'https://auth.openai.com') return 'wrong issuer.';
    final aud = claims['aud'];
    final audOk =
        aud is String ? aud == clientId : aud is List && aud.contains(clientId);
    if (!audOk) return 'ID token is for another app.';
    if (claims['nonce'] != nonce) return 'nonce mismatch.';
    final exp = claims['exp'];
    if (exp is num &&
        DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000, isUtc: true)
            .isBefore(
                DateTime.now().toUtc().subtract(const Duration(minutes: 5)))) {
      return 'ID token expired.';
    }
    return null;
  }

  static Map<String, dynamic>? _jwtClaims(String jwt) {
    final parts = jwt.split('.');
    if (parts.length < 2) return null;
    try {
      final map = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return map is Map ? Map<String, dynamic>.from(map) : null;
    } catch (_) {
      return null;
    }
  }

  static String? _extractOAuthErrorCode(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is! Map) return null;
      final err = decoded['error'];
      if (err is String && err.trim().isNotEmpty) return err.trim();
      if (err is Map) {
        final code = err['code'];
        if (code is String && code.trim().isNotEmpty) return code.trim();
      }
    } catch (_) {}
    return null;
  }

  static String _callbackHtml({
    required String title,
    required String body,
    String? returnUrl,
  }) {
    final redirectHead = returnUrl != null
        ? '<meta http-equiv="refresh" content="0;url=$returnUrl">'
        : '';
    final redirectBody = returnUrl != null
        ? '<p style="margin-top:20px"><a href="$returnUrl" '
            'style="display:inline-block;padding:12px 20px;border-radius:999px;'
            'background:#111;color:#fff;text-decoration:none;font-weight:600">'
            'Return to Blorple</a></p>'
            '<script>setTimeout(function(){window.location.href="$returnUrl";},50);</script>'
        : '';
    return '<!doctype html><html><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        '$redirectHead'
        '<title>$title</title>'
        '<style>body{font-family:system-ui,-apple-system,sans-serif;padding:32px 24px;'
        'max-width:460px;margin:0 auto;line-height:1.5;color:#111;background:#fafafa}'
        '@media(prefers-color-scheme:dark){body{color:#f2f2f4;background:#111113}'
        'a{background:#f2f2f4!important;color:#111!important}}'
        'h2{margin:0 0 8px;font-size:22px}p{margin:0;opacity:.8}</style>'
        '</head><body><h2>$title</h2><p>$body</p>$redirectBody</body></html>';
  }

  static String? _extractSafeOAuthError(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is! Map) return null;
      final desc = decoded['error_description'];
      if (desc is String && desc.trim().isNotEmpty) return desc.trim();
      final err = decoded['error'];
      if (err is String && err.trim().isNotEmpty) return err.trim();
      if (err is Map) {
        final msg = err['message'];
        if (msg is String && msg.trim().isNotEmpty) return msg.trim();
        final code = err['code'];
        if (code is String && code.trim().isNotEmpty) return code.trim();
      }
    } catch (_) {}
    return null;
  }

  static String? _extractLabelFromJwt(String? jwt) {
    if (jwt == null || jwt.isEmpty) return null;
    final parts = jwt.split('.');
    if (parts.length < 2) return null;
    try {
      final padded = base64Url.normalize(parts[1]);
      final map = jsonDecode(utf8.decode(base64Url.decode(padded)));
      if (map is Map) {
        return (map['email'] as String?) ?? (map['name'] as String?);
      }
    } catch (_) {}
    return null;
  }

  static String _randomBase64Url(int byteLen) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteLen, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }
}
