import 'dart:convert';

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
class ChatGptResponsesInferenceService implements InferenceService {
  static const String modelIdPrefix = 'chatgpt_plan::';
  static final Uri _modelsUri = Uri.parse('https://api.openai.com/v1/models');
  static final Uri _responsesUri =
      Uri.parse('https://api.openai.com/v1/responses');

  ChatGptResponsesInferenceService({
    required ChatGptAuthService authService,
    NetworkGateway? network,
  })  : _auth = authService,
        _network = network ?? NetworkGateway();

  final ChatGptAuthService _auth;
  final NetworkGateway _network;
  InferenceMetrics _lastMetrics = const InferenceMetrics();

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
      throw InferenceError(
        'ChatGPT plan models request returned HTTP ${resp.statusCode}.',
      );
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
        for (final img in m.images!)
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
    final body = buildResponsesPayload(request);

    final stopwatch = Stopwatch()..start();
    var promptTokens = 0;
    var completionTokens = 0;
    var completionChars = 0;
    var insideThink = false;

    final req = http.Request('POST', _responsesUri)
      ..headers.addAll(headers)
      ..body = jsonEncode(body);

    final response = await _network
        .send(
          req,
          purpose: ConnectionPurpose.remoteInference,
          trigger: 'chatgpt_plan_responses_stream',
          infoSent: 'Model ID and conversation messages (Using ChatGPT plan)',
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      final errBody = await response.stream.bytesToString();
      throw InferenceError(
        'ChatGPT Responses API returned HTTP ${response.statusCode}: ${errBody.trim()}',
      );
    }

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
      } else if (type == 'response.completed') {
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
        throw InferenceError(msg ?? 'ChatGPT Responses stream failed.');
      }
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

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async {
    throw const InferenceError(
      'Embeddings are not supported on the ChatGPT plan Responses endpoint.',
    );
  }

  @override
  Future<InferenceMetrics> getMetrics() async => _lastMetrics;
}
