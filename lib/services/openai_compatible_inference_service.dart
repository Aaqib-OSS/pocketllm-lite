import '../core/utils/chat_images.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'inference_service.dart';
import 'network_gateway.dart';
import 'network_policy_service.dart';
import 'paired_host.dart';
import 'remote_provider_registry.dart';
import 'remote_usage.dart';
import 'search/providers/tier3_serp_grounding/native_grounding.dart';

class RemoteProviderError extends InferenceException {
  /// The HTTP status, when the provider answered with an error.
  final int? statusCode;

  const RemoteProviderError(super.message, [super.cause, this.statusCode]);
}

class OpenAiCompatibleInferenceService
    implements InferenceService, BatchEmbeddingSupport {
  final RemoteProviderConfig config;
  final NetworkGateway _network;
  final RemoteUsageRecorder? _onUsageRecorded;
  final DateTime Function() _clock;
  InferenceMetrics _lastMetrics = const InferenceMetrics();

  OpenAiCompatibleInferenceService(
    this.config, {
    NetworkGateway? network,
    RemoteUsageRecorder? onUsageRecorded,
    DateTime Function()? clock,
  })  : _network = network ??
            (config.paired
                ? NetworkGateway(
                    client: pairedHostClient(config.certificateSha256),
                  )
                : NetworkGateway()),
        _onUsageRecorded = onUsageRecorded,
        _clock = clock ?? DateTime.now {
    final uri = Uri.tryParse(config.baseUrl);
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty) {
      throw const RemoteProviderError(
        'Remote provider Base URL must be an HTTP or HTTPS URL.',
      );
    }
    for (final name in config.customHeaders.keys) {
      final normalized = name.toLowerCase();
      if ({'host', 'content-length', 'authorization'}.contains(normalized)) {
        throw RemoteProviderError('Custom header "$name" is not allowed.');
      }
    }
  }

  ConnectionPurpose get _purpose => config.paired
      ? ConnectionPurpose.pairedHost
      : ConnectionPurpose.remoteInference;

  /// A home computer may need minutes to load a model before its first word.
  /// [PairedHostInferenceService] checks meanwhile that it is still there.
  static const _pairedPatience = Duration(minutes: 15);

  Uri _endpoint(String path) {
    final base = config.baseUrl.endsWith('/')
        ? config.baseUrl.substring(0, config.baseUrl.length - 1)
        : config.baseUrl;
    final versioned = base.endsWith('/v1') ? base : '$base/v1';
    return Uri.parse('$versioned/$path');
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (config.apiKey.isNotEmpty)
          'Authorization': 'Bearer ${config.apiKey}',
        ...config.customHeaders,
      };

  /// What each model refused since the app started, such as [_thinkLess].
  static final _refusals = <String>{};

  String _refusal(String model, String option) =>
      '${config.baseUrl} $model $option';

  /// Asks for a quick answer where the provider has a way to say so. A chat
  /// thinks as its model does; only background steps and connected apps ask.
  Map<String, Object> _thinkLess(ChatRequest request, String model) {
    if (request.enableThinking ||
        request.sampler != null ||
        _refusals.contains(_refusal(model, 'thinking'))) {
      return const {};
    }
    if (config.paired) return const {'reasoning_effort': 'none'};
    return switch (Uri.parse(config.baseUrl).host.toLowerCase()) {
      'api.deepseek.com' => const {
          'thinking': {'type': 'disabled'},
        },
      'openrouter.ai' => const {
          'reasoning': {'effort': 'none'},
        },
      // Not every model there can switch it off.
      'api.openai.com' ||
      'generativelanguage.googleapis.com' ||
      'api.groq.com' =>
        const {'reasoning_effort': 'low'},
      _ => const {},
    };
  }

  /// The form the answer has to have, for models that can keep to one.
  Map<String, Object> _answerForm(ChatRequest request, String model) => {
        if (request.responseFormat case final format?
            when request.tools.isEmpty &&
                !_refusals.contains(_refusal(model, 'format')))
          'response_format': format,
      };

  /// Posts [body], and again without the [options] a model refuses, one more
  /// each time. What it did without is remembered once that worked.
  Future<R> _post<R extends http.BaseResponse>(
    Map<String, dynamic> body,
    Map<String, Map<String, Object>> options,
    Future<R> Function() send,
  ) async {
    var response = await send();
    final without = <String>[];
    for (final MapEntry(key: name, value: option) in options.entries) {
      if (response.statusCode != 400 && response.statusCode != 422) break;
      if (option.isEmpty || !option.keys.every(body.containsKey)) continue;
      if (response case final http.StreamedResponse refused) {
        await refused.stream.drain<void>();
      }
      option.keys.forEach(body.remove);
      without.add(name);
      response = await send();
    }
    if (response.statusCode == 200) {
      _refusals.addAll([
        for (final name in without) _refusal('${body['model']}', name),
      ]);
    }
    return response;
  }

  String _modelFromSelection(String selection) {
    return RemoteProviderConfig.decodeSelection(selection)?.modelId ??
        config.modelId;
  }

  @override
  Future<bool> isAvailable() async {
    try {
      final response = await _network
          .get(
            _endpoint('models'),
            purpose: _purpose,
            trigger: 'remote_provider_connection_check',
            infoSent: 'Authorization metadata; no prompt content',
            headers: _headers,
          )
          .timeout(const Duration(seconds: 20));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Reported windows by selection id. Shared, because the model list and the
  /// chat use different instances.
  static final Map<String, int> _windows = {};

  /// The window of [modelId]: what the user entered, else what the server
  /// reported, else null.
  int? contextWindowFor(String modelId) =>
      config.contextLength ?? _windows[modelId];

  /// Servers name this differently: OpenRouter and Together, Groq, vLLM,
  /// Mistral.
  static int? _windowIn(Map item) {
    for (final key in const [
      'context_length',
      'context_window',
      'max_model_len',
      'max_context_length',
    ]) {
      final value = item[key];
      if (value is num && value >= 512) return value.toInt();
    }
    return null;
  }

  @override
  Future<List<LLMModel>> listModels() async {
    final response = await _network
        .get(
          _endpoint('models'),
          purpose: _purpose,
          trigger: 'remote_provider_model_list',
          infoSent: 'Authorization metadata; no prompt content',
          headers: _headers,
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw RemoteProviderError(
        'Remote provider returned HTTP ${response.statusCode} for /v1/models.',
        null,
        response.statusCode,
      );
    }
    final decoded = jsonDecode(response.body);
    final data = decoded is Map ? decoded['data'] : null;
    if (data is! List) {
      throw const RemoteProviderError('Remote model list is malformed.');
    }
    return data.whereType<Map>().map((item) {
      final id = item['id'];
      if (id is! String || id.isEmpty) {
        throw const RemoteProviderError('Remote model entry has no ID.');
      }
      final window = _windowIn(item);
      if (window != null) {
        _windows[RemoteProviderConfig.encodeSelection(config.id, id)] = window;
      }
      return LLMModel(
        id: RemoteProviderConfig.encodeSelection(config.id, id),
        name: '${config.name} · $id',
        backend: InferenceBackend.remote,
        isDownloaded: false,
        supportsVision: config.supportsVision,
        supportsToolCalling: config.supportsTools,
      );
    }).toList(growable: false);
  }

  @override
  Future<void> loadModel(String modelId, {ProgressCallback? onProgress}) async {
    onProgress?.call(
      const InferenceProgress(progress: 1, status: 'Remote model selected'),
    );
  }

  @override
  Future<void> unloadModel(String modelId) async {}

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    final stopwatch = Stopwatch()..start();
    final modelId = _modelFromSelection(request.modelId);
    RemoteUsage? reportedUsage;
    var completionCharacters = 0;
    // Only an answered request can cost anything.
    var answered = false;
    final sampler = request.sampler;
    final body = <String, dynamic>{
      'model': modelId,
      'messages': [
        if (request.systemPrompt?.isNotEmpty ?? false)
          {'role': 'system', 'content': request.systemPrompt},
        ...request.messages.map((message) => _messageJson(message)),
      ],
      // A chat sends only what the person set, because some models refuse the
      // rest. Background steps carry no sampler and need their own values.
      if (sampler == null) ...{
        'temperature': request.temperature,
        'top_p': request.topP,
      },
      if (sampler?.temperature case final value?) 'temperature': value,
      if (sampler?.topP case final value?) 'top_p': value,
      if (sampler?.presencePenalty case final value?) 'presence_penalty': value,
      if (sampler?.frequencyPenalty case final value?)
        'frequency_penalty': value,
      if (sampler?.seed case final value?) 'seed': value,
      'max_tokens': sampler?.maxTokens ?? request.maxTokens,
      'stream': config.streaming,
      if (config.streaming) 'stream_options': {'include_usage': true},
    };
    if (request.webGrounding) {
      final plan = const NativeGroundingPlanner().planForChatCompletions(
        baseUrl: config.baseUrl,
        modelId: body['model'] as String,
        region: request.groundingRegion,
      );
      if (plan.supported) body.addAll(plan.bodyPatch);
    }
    final options = {
      'format': _answerForm(request, modelId),
      'thinking': _thinkLess(request, modelId),
    };
    options.values.forEach(body.addAll);
    try {
      if (!config.streaming) {
        Future<http.Response> post() => _network
            .post(
              _endpoint('chat/completions'),
              purpose: _purpose,
              trigger: 'remote_chat_completion',
              infoSent:
                  'Model ID, conversation messages, images, and sampling options',
              headers: _headers,
              body: jsonEncode(body),
            )
            .timeout(
                config.paired ? _pairedPatience : const Duration(minutes: 3));
        final response = await _post(body, options, post);
        if (response.statusCode != 200) {
          throw RemoteProviderError(
            'Remote completion returned HTTP ${response.statusCode}.',
            null,
            response.statusCode,
          );
        }
        answered = true;
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        reportedUsage = RemoteUsage.tryParse(decoded['usage']);
        final choices = decoded['choices'] as List?;
        String? content;
        if (choices?.firstOrNull is Map) {
          final message = (choices!.first as Map)['message'];
          if (message is Map) content = message['content'] as String?;
        }
        if (content == null) {
          throw const RemoteProviderError('Remote completion had no text.');
        }
        completionCharacters = content.length;
        yield ChatToken(text: content);
      } else {
        Future<http.StreamedResponse> send() => _network
            .send(
              http.Request('POST', _endpoint('chat/completions'))
                ..headers.addAll(_headers)
                ..body = jsonEncode(body),
              purpose: _purpose,
              trigger: 'remote_chat_completion_stream',
              infoSent:
                  'Model ID, conversation messages, images, and sampling options',
            )
            .timeout(
              config.paired ? _pairedPatience : const Duration(seconds: 30),
            );
        final response = await _post(body, options, send);
        if (response.statusCode != 200) {
          throw RemoteProviderError(
            'Remote completion returned HTTP ${response.statusCode}.',
            null,
            response.statusCode,
          );
        }
        answered = true;
        await for (final line in response.stream
            .timeout(
                config.paired ? _pairedPatience : const Duration(minutes: 3))
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
          if (!line.startsWith('data:')) continue;
          final payload = line.substring(5).trim();
          if (payload.isEmpty || payload == '[DONE]') continue;
          final decoded = jsonDecode(payload);
          if (decoded is! Map) continue;
          final parsedUsage = RemoteUsage.tryParse(decoded['usage']);
          if (parsedUsage != null) {
            reportedUsage = reportedUsage == null
                ? parsedUsage
                : reportedUsage.mergeChunk(parsedUsage);
          }
          final choices = decoded['choices'];
          if (choices is! List || choices.isEmpty || choices.first is! Map) {
            continue;
          }
          final delta = (choices.first as Map)['delta'];
          final content = delta is Map ? delta['content'] as String? : null;
          if (content != null && content.isNotEmpty) {
            completionCharacters += content.length;
            yield ChatToken(text: content);
          }
        }
      }
    } finally {
      stopwatch.stop();
      final reportedPrompt = reportedUsage?.promptTokens ?? 0;
      final reportedCompletion = reportedUsage?.completionTokens;
      final estimated = reportedCompletion == null;
      final metricCompletion =
          reportedCompletion ?? (completionCharacters / 4).ceil();
      final seconds = stopwatch.elapsedMilliseconds / 1000;
      _lastMetrics = InferenceMetrics(
        tokensPerSecond: seconds > 0 ? metricCompletion / seconds : 0,
        millisecondsPerToken: metricCompletion > 0
            ? stopwatch.elapsedMilliseconds / metricCompletion
            : 0,
        totalTime: stopwatch.elapsed,
        promptTokens: reportedPrompt,
        completionTokens: metricCompletion,
        tokenCountsEstimated: estimated,
        remoteUsage: reportedUsage,
      );
      final recorder = _onUsageRecorded;
      if (answered && recorder != null) {
        try {
          await recorder(
            RemoteUsageRecord(
              providerId: config.id,
              modelId: modelId,
              timestamp: _clock(),
              usage: reportedUsage,
            ),
          );
        } catch (_) {
          // Ledger recording must never break or mask a reply.
        }
      }
    }
  }

  Map<String, dynamic> _messageJson(ChatRequestMessage message) {
    if (message.images == null || message.images!.isEmpty) {
      return {'role': message.role, 'content': message.content};
    }
    if (!config.supportsVision) {
      throw const RemoteProviderError(
        'This remote provider is not configured for vision input.',
      );
    }
    return {
      'role': message.role,
      'content': [
        {'type': 'text', 'text': message.content},
        for (final image in ChatImages.embed(message.images!))
          {
            'type': 'image_url',
            'image_url': {'url': 'data:image/jpeg;base64,$image'},
          },
      ],
    };
  }

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async {
    final batch = await generateEmbeddingsBatch([text], modelId);
    return batch.first;
  }

  @override
  Future<List<List<double>>> generateEmbeddingsBatch(
    List<String> texts,
    String modelId,
  ) async {
    if (texts.isEmpty) return const [];
    final response = await _network
        .post(
          _endpoint('embeddings'),
          purpose: _purpose,
          trigger: 'remote_embedding',
          infoSent: 'Model ID and text to embed',
          headers: _headers,
          body: jsonEncode({
            'model': _modelFromSelection(modelId),
            'input': texts.length == 1 ? texts.first : texts,
          }),
        )
        .timeout(const Duration(minutes: 2));
    if (response.statusCode != 200) {
      throw RemoteProviderError(
        'Remote embeddings returned HTTP ${response.statusCode}.',
        null,
        response.statusCode,
      );
    }
    final decoded = jsonDecode(response.body);
    final data = decoded is Map ? decoded['data'] : null;
    if (data is! List || data.length != texts.length) {
      throw const RemoteProviderError(
        'Remote embedding response is malformed.',
      );
    }
    final indexed = <({int index, List<double> vector})>[];
    for (var i = 0; i < data.length; i++) {
      final item = data[i];
      if (item is! Map) {
        throw const RemoteProviderError(
          'Remote embedding response is malformed.',
        );
      }
      final embedding = item['embedding'];
      if (embedding is! List || embedding.isEmpty) {
        throw const RemoteProviderError(
          'Remote embedding response is malformed.',
        );
      }
      final idx = (item['index'] as num?)?.toInt() ?? i;
      indexed.add((
        index: idx,
        vector: embedding.map((value) => (value as num).toDouble()).toList(),
      ));
    }
    indexed.sort((a, b) => a.index.compareTo(b.index));
    return indexed.map((entry) => entry.vector).toList(growable: false);
  }

  @override
  Future<InferenceMetrics> getMetrics() async => _lastMetrics;
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
