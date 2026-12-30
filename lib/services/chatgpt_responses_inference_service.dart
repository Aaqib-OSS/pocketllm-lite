import '../core/utils/chat_images.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import 'chatgpt_auth_service.dart';
import 'inference_service.dart';
import 'network_gateway.dart';
import 'network_policy_service.dart';

/// Inference service backed by the user's ChatGPT plan via OpenAI's
/// "Sign in with ChatGPT" Responses API path.
///
/// Protocol rules enforced by this client:
/// - Sends the OAuth access token ONLY to `https://api.openai.com` through
///   [NetworkGateway] (automatically blocked in Strict Offline mode).
/// - Uses `POST https://api.openai.com/v1/responses` with `store: false` and
///   `stream: true`.
/// - **Omits** `temperature`, `top_p`, and `max_output_tokens`, which the
///   ChatGPT plan Responses endpoint rejects.
/// - Discovers available models dynamically from `/v1/models` (zero hardcoded
///   model list).
class ChatGptResponsesInferenceService
    implements InferenceService, ContextWindowHint {
  /// History budget for plan models. OpenAI does not report their window, so
  /// this is deliberately on the low side and never shown to the user.
  @override
  int get contextWindow => 128000;

  static const String modelIdPrefix = 'chatgpt_plan::';
  static final Uri _modelsUri = Uri.parse('https://api.openai.com/v1/models');
  static final Uri _responsesUri =
      Uri.parse('https://api.openai.com/v1/responses');

  ChatGptResponsesInferenceService({
    required ChatGptAuthService authService,
    NetworkGateway? network,
    this.reasoningLevel,
  })  : _auth = authService,
        _network = network ?? NetworkGateway();

  final ChatGptAuthService _auth;
  final NetworkGateway _network;
  InferenceMetrics _lastMetrics = const InferenceMetrics();

  /// The level the user picked, or null to leave it to the model.
  final String? Function()? reasoningLevel;

  /// Offered when the model list does not say what a model supports.
  static const fallbackReasoningLevels = ['low', 'medium', 'high'];

  /// Window sizes from the model list, by selection id. Empty when OpenAI
  /// does not report them.
  final Map<String, int> reportedWindows = {};

  static bool isChatGptPlanModel(String modelId) =>
      modelId.startsWith(modelIdPrefix);

  static String encodeModelId(String rawModelId) => '$modelIdPrefix$rawModelId';

  static String decodeModelId(String selectionId) =>
      isChatGptPlanModel(selectionId)
          ? selectionId.substring(modelIdPrefix.length)
          : selectionId;

  Future<Map<String, String>> _authHeaders() async {
    final token = await _auth.getValidAccessToken();
    if (token == null || token.isEmpty) {
      throw const InferenceError(
        'Not signed in with ChatGPT. Sign in from Settings or the Model sheet.',
      );
    }
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  @override
  Future<bool> isAvailable() async {
    try {
      final acct = await _auth.getAccountState();
      return acct.signedIn;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<LLMModel>> listModels() async {
    if (!ChatGptAuthService.isAllowedOpenAiHost(_modelsUri)) {
      throw const NetworkPolicyError('Refused non-OpenAI endpoint.');
    }
    final headers = await _authHeaders();
    final resp = await _network
        .get(
          _modelsUri,
          purpose: ConnectionPurpose.remoteInference,
          trigger: 'chatgpt_plan_model_list',
          infoSent: 'ChatGPT OAuth bearer token; no prompt content',
          headers: headers,
        )
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) {
      throw InferenceError(describeHttpError(resp.statusCode, resp.body));
    }
    final decoded = jsonDecode(resp.body);
    if (decoded is! Map) return const [];

    // OpenAI SIWC `/v1/models` returns `{models: [{slug, display_name, visibility}]}`,
    // while standard OpenAI endpoints return `{data: [{id, display_name}]}`.
    final rawList = decoded['models'] is List
        ? decoded['models'] as List
        : (decoded['data'] is List ? decoded['data'] as List : const []);

    final out = <LLMModel>[];
    for (final item in rawList) {
      if (item is! Map) continue;
      final visibility = item['visibility'] as String?;
      if (visibility != null && visibility.isNotEmpty && visibility != 'list') {
        continue;
      }
      final rawId =
          ((item['slug'] as String?) ?? (item['id'] as String?) ?? '').trim();
      if (rawId.isEmpty) continue;
      final displayName = (item['display_name'] as String?)?.trim();
      final window = item['context_window'];
      if (window is int && window > 0) {
        reportedWindows[encodeModelId(rawId)] = window;
      }
      final levels = item['supported_reasoning_levels'];
      final defaultLevel = item['default_reasoning_level'];
      out.add(
        LLMModel(
          id: encodeModelId(rawId),
          name: (displayName != null && displayName.isNotEmpty)
              ? displayName
              : rawId,
          backend: InferenceBackend.remote,
          isDownloaded: false,
          supportsVision: true,
          supportsToolCalling: true,
          reasoningLevels: [
            if (levels is List)
              for (final level in levels)
                if (level is String)
                  level
                else if (level is Map && level['effort'] is String)
                  level['effort'] as String,
          ],
          defaultReasoning: defaultLevel is String ? defaultLevel : null,
        ),
      );
    }
    return out;
  }

  @override
  Future<void> loadModel(String modelId, {ProgressCallback? onProgress}) async {
    onProgress?.call(
      const InferenceProgress(progress: 1, status: 'Using ChatGPT plan'),
    );
  }

  @override
  Future<void> unloadModel(String modelId) async {}

  /// Builds the Responses API request payload, deliberately omitting
  /// `temperature`, `top_p`, and `max_output_tokens`.
  static Map<String, dynamic> buildResponsesPayload(
    ChatRequest request, {
    String? reasoningEffort,
  }) {
    final model = decodeModelId(request.modelId);
    final input = <Map<String, dynamic>>[
      for (final m in request.messages) _toResponseInputItem(m),
    ];
    return <String, dynamic>{
      'model': model,
      if (request.systemPrompt != null &&
          request.systemPrompt!.trim().isNotEmpty)
        'instructions': request.systemPrompt!.trim(),
      'input': input,
      'store': false,
      'stream': true,
      if (reasoningEffort != null && reasoningEffort.trim().isNotEmpty)
        'reasoning': {'effort': reasoningEffort.trim(), 'summary': 'auto'},
    };
  }

  static Map<String, dynamic> _toResponseInputItem(ChatRequestMessage m) {
    final role = m.role == 'assistant' ? 'assistant' : 'user';
    if (m.images == null || m.images!.isEmpty) {
      return {
        'role': role,
        'content': [
          {
            'type': role == 'assistant' ? 'output_text' : 'input_text',
            'text': m.content,
          },
        ],
      };
    }
    return {
      'role': role,
      'content': [
        {'type': 'input_text', 'text': m.content},
        for (final img in ChatImages.embed(m.images!))
          {
            'type': 'input_image',
            'image_url': 'data:image/jpeg;base64,$img',
          },
      ],
    };
  }

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    if (!ChatGptAuthService.isAllowedOpenAiHost(_responsesUri)) {
      throw const NetworkPolicyError('Refused non-OpenAI endpoint.');
    }
    final headers = await _authHeaders();
    var body = buildResponsesPayload(
      request,
      // Background steps and connected apps want an answer at once.
      reasoningEffort: request.enableThinking || request.sampler != null
          ? reasoningLevel?.call()
          : 'low',
    );

    final stopwatch = Stopwatch()..start();
    var promptTokens = 0;
    var completionTokens = 0;
    var completionChars = 0;
    var insideThink = false;

    Future<http.StreamedResponse> open() {
      final req = http.Request('POST', _responsesUri)
        ..headers.addAll(headers)
        ..body = jsonEncode(body);
      return _network
          .send(
            req,
            purpose: ConnectionPurpose.remoteInference,
            trigger: 'chatgpt_plan_responses_stream',
            infoSent: 'Model ID and conversation messages (Using ChatGPT plan)',
          )
          .timeout(const Duration(seconds: 30));
    }

    // Nothing has been streamed yet, so a gateway or availability error may
    // be retried; OpenAI's SIWC docs ask for bounded backoff on 503s.
    var response = await open();
    for (final delay in _retryDelays) {
      if (!_isRetryableStatus(response.statusCode)) break;
      final errBody = await response.stream.bytesToString();
      if (_errorCode(errBody) == 'subscription_sharing_usage_limit_exceeded') {
        throw InferenceError(describeHttpError(response.statusCode, errBody));
      }
      await Future<void>.delayed(delay);
      response = await open();
    }

    if (response.statusCode != 200) {
      var errBody = await response.stream.bytesToString();
      // Not every model takes every level. Answer without it rather than fail.
      if (response.statusCode == 400 &&
          body.containsKey('reasoning') &&
          errBody.contains('reasoning')) {
        body = {...body}..remove('reasoning');
        response = await open();
        errBody = response.statusCode == 200
            ? ''
            : await response.stream.bytesToString();
      }
      if (response.statusCode != 200) {
        throw InferenceError(describeHttpError(response.statusCode, errBody));
      }
    }
    var completed = false;

    await for (final line in response.stream
        .timeout(const Duration(minutes: 3))
        .transform(utf8.decoder)
        .transform(const LineSplitter())) {
      if (!line.startsWith('data:')) continue;
      final payload = line.substring(5).trim();
      if (payload.isEmpty || payload == '[DONE]') continue;
      dynamic decoded;
      try {
        decoded = jsonDecode(payload);
      } catch (_) {
        continue;
      }
      if (decoded is! Map) continue;
      final type = decoded['type'] as String? ?? '';

      if (type == 'response.reasoning_summary_text.delta') {
        final delta = decoded['delta'] as String? ?? '';
        if (delta.isNotEmpty) {
          if (!insideThink) {
            insideThink = true;
            yield const ChatToken(text: '<think>');
          }
          yield ChatToken(text: delta);
        }
      } else if (type == 'response.output_text.delta') {
        final delta = decoded['delta'] as String? ?? '';
        if (delta.isNotEmpty) {
          if (insideThink) {
            insideThink = false;
            yield const ChatToken(text: '</think>');
          }
          completionChars += delta.length;
          yield ChatToken(text: delta);
        }
      } else if (type == 'response.failed' || type == 'response.incomplete') {
        final respObj = decoded['response'];
        final err = respObj is Map ? respObj['error'] : null;
        throw InferenceError(
          describeStreamError(
            err is Map ? err['code'] as String? : null,
            err is Map ? err['message'] as String? : null,
          ),
        );
      } else if (type == 'response.completed') {
        completed = true;
        if (insideThink) {
          insideThink = false;
          yield const ChatToken(text: '</think>');
        }
        final respObj = decoded['response'];
        if (respObj is Map && respObj['usage'] is Map) {
          final u = respObj['usage'] as Map;
          promptTokens = (u['input_tokens'] as num?)?.toInt() ?? promptTokens;
          completionTokens =
              (u['output_tokens'] as num?)?.toInt() ?? completionTokens;
        }
      } else if (type == 'error') {
        final err = decoded['error'];
        final msg = err is Map ? (err['message'] as String?) : err?.toString();
        throw InferenceError(
          describeStreamError(
            err is Map ? err['code'] as String? : null,
            msg,
          ),
        );
      }
    }

    // A stream that ends without response.completed is incomplete.
    if (!completed) {
      throw const InferenceError(
        'ChatGPT stopped before finishing the answer. Try again.',
      );
    }

    if (insideThink) {
      yield const ChatToken(text: '</think>');
    }

    stopwatch.stop();
    final estimated = completionTokens == 0;
    if (estimated) completionTokens = (completionChars / 4).ceil();
    final seconds = stopwatch.elapsedMilliseconds / 1000;
    _lastMetrics = InferenceMetrics(
      tokensPerSecond: seconds > 0 ? completionTokens / seconds : 0,
      millisecondsPerToken: completionTokens > 0
          ? stopwatch.elapsedMilliseconds / completionTokens
          : 0,
      totalTime: stopwatch.elapsed,
      promptTokens: promptTokens,
      completionTokens: completionTokens,
      tokenCountsEstimated: estimated,
    );
  }

  static const List<Duration> _retryDelays = [
    Duration(milliseconds: 800),
    Duration(milliseconds: 2000),
  ];

  static bool _isRetryableStatus(int status) =>
      status == 502 || status == 503 || status == 504;

  static String? _errorCode(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map) return null;
      final err = decoded['error'];
      if (err is Map && err['code'] is String) return err['code'] as String;
    } catch (_) {}
    return null;
  }

  /// Plain-language text for a failed ChatGPT plan request, following the
  /// error codes in OpenAI's Sign in with ChatGPT docs. Never shows raw HTML.
  @visibleForTesting
  static String describeHttpError(int status, String body) {
    final code = _errorCode(body);
    final known = _describeCode(code);
    if (known != null) return known;
    if (status == 401) {
      return 'ChatGPT did not accept your sign-in. '
          'Sign out and sign in with ChatGPT again.';
    }
    if (status == 429) {
      return 'ChatGPT plan limit reached. Check chatgpt.com/settings/usage.';
    }
    if (status >= 500) {
      return 'ChatGPT is temporarily unavailable (HTTP $status). '
          'Try again in a moment.';
    }
    String? message;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final err = decoded['error'];
        message = err is Map
            ? err['message'] as String?
            : decoded['detail'] as String?;
      }
    } catch (_) {}
    return message != null && message.trim().isNotEmpty
        ? 'ChatGPT request failed (HTTP $status): ${message.trim()}'
        : 'ChatGPT request failed (HTTP $status).';
  }

  @visibleForTesting
  static String describeStreamError(String? code, String? message) =>
      _describeCode(code) ??
      (message != null && message.trim().isNotEmpty
          ? message.trim()
          : 'ChatGPT stopped before finishing the answer. Try again.');

  static String? _describeCode(String? code) => switch (code) {
        'subscription_sharing_usage_limit_exceeded' =>
          'ChatGPT plan limit reached. Check chatgpt.com/settings/usage.',
        'subscription_sharing_usage_unavailable' ||
        'subscription_sharing_user_unavailable' =>
          'ChatGPT plan usage is temporarily unavailable. Try again later.',
        'subscription_sharing_user_not_eligible' =>
          'This ChatGPT plan cannot be used in other apps.',
        'subscription_sharing_invalid_user' =>
          'ChatGPT did not accept your sign-in. '
              'Sign out and sign in with ChatGPT again.',
        'subscription_sharing_unsupported_capability' =>
          'This ChatGPT model does not support part of the request.',
        _ => null,
      };

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async {
    throw const InferenceError(
      'Embeddings are not supported on the ChatGPT plan Responses endpoint.',
    );
  }

  @override
  Future<InferenceMetrics> getMetrics() async => _lastMetrics;
}
