import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/constants/app_constants.dart';
import '../core/utils/url_validator.dart';
import '../features/chat/domain/models/ollama_model.dart';
import '../features/chat/domain/models/pull_progress.dart';
import 'network_gateway.dart';
import 'network_policy_service.dart';
import 'storage_service.dart';

/// Persists and reads the per-model user-asserted vision override for remote
/// Ollama models.
///
/// Stored inside each model's `model_settings_<name>` map so it automatically
/// participates in encrypted `.pllm` backups, legacy JSON exports, and
/// Supabase cloud backup without touching on-device `ModelManifest` truth.
class OllamaVisionOverride {
  static const String settingField = 'treatAsVisionModel';

  static String _keyFor(String modelName) =>
      '${AppConstants.modelSettingsPrefixKey}$modelName';

  /// Returns true only when the user explicitly marked [modelName] as a vision
  /// model. Defaults to false (fail-closed).
  static bool isEnabled(StorageService storage, String modelName) {
    final raw = storage.getSetting(_keyFor(modelName));
    if (raw is! Map) return false;
    return raw[settingField] == true;
  }

  /// Persists the user-asserted vision override for [modelName] while
  /// preserving any existing per-model settings (system prompt, sampling).
  static Future<void> setEnabled(
    StorageService storage,
    String modelName,
    bool enabled,
  ) async {
    final key = _keyFor(modelName);
    final raw = storage.getSetting(key);
    final updated =
        raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    if (enabled) {
      updated[settingField] = true;
    } else {
      updated.remove(settingField);
    }
    await storage.saveSetting(key, updated);
  }
}

class OllamaGenerationStats {
  final int promptTokens;
  final int completionTokens;
  final Duration totalDuration;

  const OllamaGenerationStats({
    required this.promptTokens,
    required this.completionTokens,
    required this.totalDuration,
  });
}

class OllamaService {
  final String _baseUrl;
  final String? Function()? _savedBaseUrl;
  final NetworkGateway _network;

  /// [savedBaseUrl] is asked on every request, so an address that was just
  /// saved or restored counts at once. [baseUrl] is used while there is none.
  OllamaService({
    String? baseUrl,
    String? Function()? savedBaseUrl,
    http.Client? client,
    NetworkPolicyService? networkPolicy,
  })  : _baseUrl = baseUrl ?? AppConstants.defaultOllamaBaseUrl,
        _savedBaseUrl = savedBaseUrl,
        _network = NetworkGateway(client: client, policy: networkPolicy) {
    // Security: Validate URL scheme to prevent non-HTTP protocols
    if (!UrlValidator.isHttpUrlString(_baseUrl)) {
      throw ArgumentError(
        'Invalid Ollama URL. Must start with http:// or https://',
      );
    }
  }

  /// A saved address that isn't http or https is never used.
  String get baseUrl {
    final saved = _savedBaseUrl?.call();
    return saved != null && UrlValidator.isHttpUrlString(saved)
        ? saved
        : _baseUrl;
  }

  Future<bool> checkConnection() async {
    try {
      final response = await _network
          .get(
            Uri.parse('$baseUrl/api/tags'),
            purpose: ConnectionPurpose.remoteInference,
            trigger: NetworkPolicyService.ollamaCheckTrigger,
            infoSent: 'HTTP request metadata',
          )
          .timeout(AppConstants.apiConnectionTimeout);
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<List<OllamaModel>> listModels() async {
    try {
      final response = await _network
          .get(
            Uri.parse('$baseUrl/api/tags'),
            purpose: ConnectionPurpose.remoteInference,
            trigger: 'List Ollama models',
            infoSent: 'HTTP request metadata',
          )
          .timeout(AppConstants.apiConnectionTimeout);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final models = (data['models'] as List)
            .map((e) => OllamaModel.fromJson(e))
            .toList();
        return models;
      } else {
        throw Exception('Failed to load models: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception(
        'Failed to connect to the configured Ollama endpoint. Check the host, port, bind address, firewall, and network policy.',
      );
    }
  }

  Stream<String> generateChatStream(
    String model,
    List<Map<String, dynamic>> messages, {
    Map<String, dynamic>? options,
    String? system,
    Map<String, dynamic>? responseFormat,
    void Function(OllamaGenerationStats stats)? onComplete,
  }) async* {
    final url = Uri.parse('$baseUrl/api/chat');

    final request = http.Request('POST', url);
    request.headers['Content-Type'] = 'application/json';
    final Map<String, dynamic> body = {
      "model": model,
      "messages": messages,
      "stream": true,
    };

    if (options != null) body["options"] = options;

    // Ollama takes the bare schema where OpenAI wraps it.
    final Object? format = switch (responseFormat) {
      {'json_schema': {'schema': final Map<String, dynamic> schema}} => schema,
      {'type': 'json_object'} => 'json',
      _ => null,
    };
    if (format != null) body["format"] = format;

    // Handle system prompt by prepending it to messages if provided
    final List<Map<String, dynamic>> finalMessages = List.from(messages);
    if (system != null && system.isNotEmpty) {
      // Check if a system message already exists at the beginning
      bool hasSystem = false;
      if (finalMessages.isNotEmpty) {
        hasSystem = finalMessages.first['role'] == 'system';
      }

      if (!hasSystem) {
        finalMessages.insert(0, {"role": "system", "content": system});
      }
    }
    body["messages"] = finalMessages;

    request.body = jsonEncode(body);

    try {
      // We can't use _client.send(request) directly if _client is a standard IOClient
      // because we want a streamed response.
      // However, for testing with MockClient, we want to use the injected client.
      // Standard http.Client.send returns a StreamedResponse.
      final streamedResponse = await _network
          .send(
            request,
            purpose: ConnectionPurpose.remoteInference,
            trigger: 'Ollama chat generation',
            infoSent: 'Model ID, conversation messages, and sampling options',
          )
          .timeout(AppConstants.apiConnectionTimeout);

      if (streamedResponse.statusCode == 200) {
        // Use LineSplitter to correctly handle chunks that might be split
        // across JSON object boundaries, ensuring no data is lost and reducing string allocations.
        await for (final line in streamedResponse.stream
            .timeout(AppConstants.apiGenerationTimeout)
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
          if (line.trim().isEmpty) continue;
          try {
            final json = jsonDecode(line);
            final done = json['done'] as bool? ?? false;
            if (done) {
              onComplete?.call(
                OllamaGenerationStats(
                  promptTokens:
                      (json['prompt_eval_count'] as num?)?.toInt() ?? 0,
                  completionTokens: (json['eval_count'] as num?)?.toInt() ?? 0,
                  totalDuration: Duration(
                    microseconds:
                        ((json['total_duration'] as num?)?.toInt() ?? 0) ~/
                            1000,
                  ),
                ),
              );
            } else {
              final content = json['message']?['content'] as String?;
              if (content != null) {
                yield content;
              }
            }
          } catch (e) {
            // In case of parsing error, ignore or log
            // print('Parse error: $e');
          }
        }
      } else {
        if (streamedResponse.statusCode == 404) {
          throw Exception(
            'Model "$model" not found. Please ensure it is pulled in Ollama.',
          );
        }
        throw Exception(
          'Error generating response: ${streamedResponse.statusCode}',
        );
      }
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Network error: $e');
    }
  }

  Future<List<double>> generateEmbedding({
    required String model,
    required String input,
  }) async {
    final batch = await generateEmbeddingsBatch(model: model, inputs: [input]);
    return batch.first;
  }

  /// Calls Ollama `/api/embed` with a list of inputs in one request.
  Future<List<List<double>>> generateEmbeddingsBatch({
    required String model,
    required List<String> inputs,
  }) async {
    if (inputs.isEmpty) return const [];
    final response = await _network
        .post(
          Uri.parse('$baseUrl/api/embed'),
          purpose: ConnectionPurpose.remoteInference,
          trigger: 'Ollama embedding generation',
          infoSent: 'Model ID and embedding input text',
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': model,
            'input': inputs.length == 1 ? inputs.first : inputs,
            'truncate': false,
          }),
        )
        .timeout(AppConstants.apiGenerationTimeout);
    if (response.statusCode != 200) {
      throw Exception(
        'Ollama embedding request failed: ${response.statusCode}',
      );
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final embeddings = body['embeddings'] as List?;
    if (embeddings == null || embeddings.length != inputs.length) {
      throw Exception('Ollama returned an unexpected embedding count.');
    }
    final results = <List<double>>[];
    for (final raw in embeddings) {
      if (raw is! List || raw.isEmpty) {
        throw Exception('Ollama returned an empty embedding vector.');
      }
      results.add(raw.map((value) => (value as num).toDouble()).toList());
    }
    return results;
  }

  Stream<PullProgress> pullModel(String modelName) async* {
    final url = Uri.parse('$baseUrl/api/pull');
    final request = http.Request('POST', url);
    request.body = jsonEncode({"name": modelName});

    try {
      final streamedResponse = await _network
          .send(
            request,
            purpose: ConnectionPurpose.modelDownload,
            trigger: 'Pull Ollama model',
            infoSent: 'Requested model ID',
          )
          .timeout(AppConstants.apiConnectionTimeout);

      if (streamedResponse.statusCode == 200) {
        // Use LineSplitter to properly handle split chunks in NDJSON stream
        await for (final line in streamedResponse.stream
            .timeout(AppConstants.apiGenerationTimeout)
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
          if (line.trim().isEmpty) continue;
          try {
            final json = jsonDecode(line);
            yield PullProgress.fromJson(json);
          } catch (e) {
            // ignore parse errors
          }
        }
      } else {
        throw Exception('Failed to pull model: ${streamedResponse.statusCode}');
      }
    } catch (e) {
      throw Exception('Network error during pull: $e');
    }
  }

  Future<void> deleteModel(String modelName) async {
    final url = Uri.parse('$baseUrl/api/delete');
    await _network
        .delete(
          url,
          purpose: ConnectionPurpose.remoteInference,
          trigger: 'Delete Ollama model',
          infoSent: 'Requested model ID',
          body: jsonEncode({"name": modelName}),
        )
        .timeout(AppConstants.apiConnectionTimeout);
  }

  /// Non-streaming prompt enhancement using /api/chat
  /// Returns the enhanced prompt text or throws on error
  Future<String> enhancePrompt({
    required String model,
    required String userInput,
    required String systemPrompt,
  }) async {
    final url = Uri.parse('$baseUrl/api/chat');

    // Truncate input to 2000 chars max
    final truncatedInput =
        userInput.length > 2000 ? userInput.substring(0, 2000) : userInput;

    final body = {
      "model": model,
      "messages": [
        {"role": "system", "content": systemPrompt},
        {"role": "user", "content": truncatedInput},
      ],
      "stream": false, // Non-streaming for quick response
    };

    try {
      final response = await _network
          .post(
            url,
            purpose: ConnectionPurpose.remoteInference,
            trigger: 'Ollama prompt enhancement',
            infoSent: 'Model ID, system prompt, and user prompt',
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(AppConstants.apiGenerationTimeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['message']?['content'] as String?;
        if (content != null && content.isNotEmpty) {
          // Trim any extra whitespace or accidental preambles
          return content.trim();
        }
        throw Exception('Empty response from model');
      } else {
        throw Exception('API error: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Enhancement failed: $e');
    }
  }
}
