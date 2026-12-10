import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../inference_service.dart';
import '../inference_service_factory.dart';
import 'quick_decision.dart';

/// Resolves the [InferenceService] responsible for [modelId].
typedef InferenceServiceResolver = Future<InferenceService> Function(
  String modelId,
);

/// Exception surfaced when a quick decision cannot be produced.
class QuickDecisionException implements Exception {
  final String message;
  final Object? cause;

  const QuickDecisionException(this.message, [this.cause]);

  @override
  String toString() => message;
}

/// Runs a single, low-temperature structured decision request against the active
/// inference service, retrying once with a stricter prompt if parsing fails.
class QuickDecisionService {
  static const int defaultMaxTokens = 200;
  static const double defaultTemperature = 0.1;

  final InferenceServiceResolver _resolveService;

  const QuickDecisionService({
    required InferenceServiceResolver resolveService,
  }) : _resolveService = resolveService;

  factory QuickDecisionService.fromFactory(InferenceServiceFactory factory) {
    return QuickDecisionService(resolveService: factory.chooseForModel);
  }

  factory QuickDecisionService.forService(InferenceService service) {
    return QuickDecisionService(resolveService: (_) async => service);
  }

  /// Runs a non-streaming decision query and returns the validated result.
  Future<DecisionResult> decide({
    required String modelId,
    required String question,
    required DecisionKind kind,
    List<String> options = const [],
  }) async {
    final trimmedModel = modelId.trim();
    if (trimmedModel.isEmpty) {
      throw const QuickDecisionException('Choose a model first.');
    }

    final trimmedQuestion = question.trim();
    if (trimmedQuestion.isEmpty) {
      throw const QuickDecisionException('Enter a question first.');
    }

    final normalizedOptions = kind == DecisionKind.pickOne
        ? normalizeDecisionOptions(options)
        : const <String>[];
    if (kind == DecisionKind.pickOne &&
        (normalizedOptions.length < kMinDecisionOptions ||
            normalizedOptions.length > kMaxDecisionOptions)) {
      throw const QuickDecisionException(
        'Enter between $kMinDecisionOptions and $kMaxDecisionOptions distinct options.',
      );
    }

    final InferenceService service;
    try {
      service = await _resolveService(trimmedModel);
    } on InferenceException catch (error) {
      throw QuickDecisionException(error.message, error);
    } catch (error) {
      throw QuickDecisionException(
          'Could not reach the selected model.', error);
    }

    final responseFormat = QuickDecisionSchema.responseFormat(
      kind,
      options: normalizedOptions,
    );
    final userPrompt = QuickDecisionPrompt.userPrompt(
      trimmedQuestion,
      kind,
      options: normalizedOptions,
    );

    for (var attempt = 0; attempt < 2; attempt++) {
      final request = ChatRequest(
        modelId: trimmedModel,
        systemPrompt: QuickDecisionPrompt.systemPrompt(
          kind,
          options: normalizedOptions,
          strictRetry: attempt > 0,
        ),
        messages: [
          ChatRequestMessage(role: 'user', content: userPrompt),
        ],
        maxTokens: defaultMaxTokens,
        temperature: defaultTemperature,
        enableThinking: false,
        tools: const [],
        responseFormat: responseFormat,
      );

      final raw = await _collectResponse(service, request);
      final parsed = QuickDecisionParser.parse(
        raw,
        kind: kind,
        options: normalizedOptions,
      );
      if (parsed != null) return parsed;
    }

    throw const QuickDecisionException(
      'Could not parse a valid decision from the model response.',
    );
  }

  Future<String> _collectResponse(
    InferenceService service,
    ChatRequest request,
  ) async {
    final contentBuffer = StringBuffer();
    final fallbackBuffer = StringBuffer();
    try {
      await for (final token in service.chatStream(request)) {
        fallbackBuffer.write(token.text);
        if (!token.isThinking) {
          contentBuffer.write(token.text);
        }
      }
    } on InferenceException catch (error) {
      throw QuickDecisionException(error.message, error);
    } catch (error) {
      throw QuickDecisionException('Decision request failed.', error);
    }

    final content = contentBuffer.toString().trim();
    return content.isNotEmpty ? content : fallbackBuffer.toString();
  }
}

/// Shared provider for [QuickDecisionService] backed by the active
/// [InferenceServiceFactory].
final quickDecisionServiceProvider = Provider<QuickDecisionService>((ref) {
  return QuickDecisionService.fromFactory(
    ref.watch(inferenceServiceFactoryProvider),
  );
});
