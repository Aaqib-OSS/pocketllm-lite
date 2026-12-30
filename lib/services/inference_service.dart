import 'dart:async';

import '../core/utils/chat_images.dart';
import '../features/chat/domain/models/sampler_settings.dart';
import 'remote_usage.dart';

typedef ProgressCallback = void Function(InferenceProgress progress);

enum InferenceBackend { local, ollama, remote }

class InferenceProgress {
  final double? progress;
  final String status;
  final bool isError;

  const InferenceProgress({
    required this.status,
    this.progress,
    this.isError = false,
  });
}

class LLMModel {
  final String id;
  final String name;
  final InferenceBackend backend;
  final int? sizeBytes;
  final bool isDownloaded;
  final bool supportsVision;
  final bool supportsAudio;
  final bool supportsToolCalling;
  final int? quantizationBits;

  /// Reasoning levels the provider lists for this model.
  final List<String> reasoningLevels;
  final String? defaultReasoning;

  const LLMModel({
    required this.id,
    required this.name,
    required this.backend,
    this.sizeBytes,
    this.isDownloaded = false,
    this.supportsVision = false,
    this.supportsAudio = false,
    this.supportsToolCalling = false,
    this.quantizationBits,
    this.reasoningLevels = const [],
    this.defaultReasoning,
  });
}

class ChatRequestMessage {
  final String role;
  final String content;
  final List<String>? images;
  final List<String>? audioPaths;

  const ChatRequestMessage({
    required this.role,
    required this.content,
    this.images,
    this.audioPaths,
  });

  Map<String, dynamic> toOllamaJson() {
    return {
      'role': role,
      'content': content,
      if (images != null && images!.isNotEmpty)
        'images': ChatImages.embed(images!),
    };
  }
}

/// A tool the model may call, described by a JSON schema. Runtimes that
/// support structured tool calling use it to constrain the model's output.
class ToolSchema {
  final String name;
  final String description;
  final Map<String, dynamic> parameters;

  const ToolSchema({
    required this.name,
    required this.description,
    required this.parameters,
  });
}

class ChatRequest {
  final String modelId;
  final List<ChatRequestMessage> messages;

  /// Tools the model may call. Empty for a plain chat.
  final List<ToolSchema> tools;
  final String? systemPrompt;
  final double temperature;
  final double topP;
  final int topK;
  final int maxTokens;

  /// Optional per-chat / explicit sampling overrides carried through to each
  /// backend. Backends apply only the fields they support; OpenAI-compatible
  /// servers send a field only when non-null here.
  final SamplerSettings? sampler;

  /// Ask the model provider to search the web itself (native grounding),
  /// when the remote runtime supports it. Ignored by local runtimes.
  final bool webGrounding;

  /// Two-letter country hint for [webGrounding].
  final String? groundingRegion;

  /// Whether a reasoning model may "think" before answering. Off for simple
  /// turns so small models answer straight away.
  final bool enableThinking;

  /// Most tokens a reasoning block may use before the runtime closes it and
  /// makes the model answer. Null means no cap beyond [maxTokens].
  final int? thinkingBudgetTokens;

  /// The model must call one of [tools] instead of answering in text. Used
  /// for the first step of a request that clearly needs a tool.
  final bool requireToolCall;

  /// Optional OpenAI-style structured output constraint (for example
  /// `{'type': 'json_schema', 'json_schema': {'name': ..., 'schema': ..., 'strict': true}}`).
  /// Enforced via grammar-constrained decoding on llama.cpp GGUF models when
  /// [tools] is empty; ignored by runtimes that do not support it.
  final Map<String, dynamic>? responseFormat;

  /// True for low-priority background work (such as post-reply compaction)
  /// that local runtimes must cancel and release whenever a foreground call
  /// arrives.
  final bool isBackground;

  const ChatRequest({
    required this.modelId,
    required this.messages,
    this.systemPrompt,
    this.temperature = 0.7,
    this.topP = 0.9,
    this.topK = 40,
    this.maxTokens = 512,
    this.sampler,
    this.tools = const [],
    this.webGrounding = false,
    this.groundingRegion,
    this.enableThinking = true,
    this.thinkingBudgetTokens,
    this.requireToolCall = false,
    this.responseFormat,
    this.isBackground = false,
  });

  /// This request with [requireToolCall] set to [value].
  ChatRequest withToolRequirement(bool value) => ChatRequest(
        modelId: modelId,
        messages: messages,
        systemPrompt: systemPrompt,
        temperature: temperature,
        topP: topP,
        topK: topK,
        maxTokens: maxTokens,
        sampler: sampler,
        tools: tools,
        webGrounding: webGrounding,
        groundingRegion: groundingRegion,
        enableThinking: enableThinking,
        thinkingBudgetTokens: thinkingBudgetTokens,
        requireToolCall: value,
        responseFormat: responseFormat,
        isBackground: isBackground,
      );
}

class ChatToken {
  final String text;
  final bool isThinking;

  const ChatToken({required this.text, this.isThinking = false});
}

class InferenceMetrics {
  final double tokensPerSecond;
  final double millisecondsPerToken;
  final Duration totalTime;
  final int promptTokens;
  final int completionTokens;
  final bool tokenCountsEstimated;

  /// Exact usage reported by a remote provider (never estimated).
  final RemoteUsage? remoteUsage;

  const InferenceMetrics({
    this.tokensPerSecond = 0,
    this.millisecondsPerToken = 0,
    this.totalTime = Duration.zero,
    this.promptTokens = 0,
    this.completionTokens = 0,
    this.tokenCountsEstimated = false,
    this.remoteUsage,
  });
}

/// A backend that knows its own context window (for example a coding agent
/// behind the bridge), so the pipeline does not assume a small default.
abstract interface class ContextWindowHint {
  int get contextWindow;
}

/// Local runtime contract for cancelling in-flight background work so
/// foreground calls never fail or wait on background compaction.
abstract interface class BackgroundPreemptible {
  Future<void> cancelBackgroundGeneration();
  void addBackgroundPreemptListener(void Function() listener);
  void removeBackgroundPreemptListener(void Function() listener);
}

/// Shared preemption bookkeeping for single-slot local runtimes.
mixin LocalBackgroundPreemption implements BackgroundPreemptible {
  bool _isBackgroundGenerating = false;
  bool _backgroundPreempted = false;
  int _foregroundPendingCount = 0;
  Completer<void>? _activeGenerationDone;
  void Function()? _onCancelBackground;
  final Set<void Function()> _backgroundPreemptListeners = {};

  bool get isBackgroundGenerating => _isBackgroundGenerating;
  bool get isBackgroundPreempted => _backgroundPreempted;
  bool get hasPendingForeground => _foregroundPendingCount > 0;

  @override
  void addBackgroundPreemptListener(void Function() listener) {
    _backgroundPreemptListeners.add(listener);
  }

  @override
  void removeBackgroundPreemptListener(void Function() listener) {
    _backgroundPreemptListeners.remove(listener);
  }

  /// Cancels any in-flight background generation and waits until the runtime
  /// is released. Leaves foreground generations untouched.
  @override
  Future<void> cancelBackgroundGeneration() async {
    for (final listener in List<void Function()>.of(
      _backgroundPreemptListeners,
    )) {
      listener();
    }
    while (_isBackgroundGenerating) {
      _backgroundPreempted = true;
      _onCancelBackground?.call();
      final done = _activeGenerationDone;
      if (done == null) break;
      await done.future;
    }
  }

  Future<T> runForegroundOp<T>(Future<T> Function() action) async {
    _foregroundPendingCount++;
    try {
      await cancelBackgroundGeneration();
      return await action();
    } finally {
      _foregroundPendingCount--;
    }
  }

  Completer<void> beginGeneration({required bool isBackground}) {
    _isBackgroundGenerating = isBackground;
    _backgroundPreempted = false;
    final done = Completer<void>();
    _activeGenerationDone = done;
    return done;
  }

  void endGeneration(Completer<void> done) {
    _onCancelBackground = null;
    _isBackgroundGenerating = false;
    _backgroundPreempted = false;
    if (identical(_activeGenerationDone, done)) {
      _activeGenerationDone = null;
    }
    if (!done.isCompleted) {
      done.complete();
    }
  }

  Stream<T> guardBackgroundStream<T>(
    Stream<T> source, {
    required bool isBackground,
    void Function()? onPreempt,
  }) =>
      isBackground
          ? _preemptibleBackgroundStream(source, onPreempt: onPreempt)
          : source;

  Stream<T> _preemptibleBackgroundStream<T>(
    Stream<T> source, {
    void Function()? onPreempt,
  }) async* {
    final iterator = StreamIterator<T>(source);
    var completed = false;
    var cancelledEngine = false;
    void cancelOnce() {
      if (cancelledEngine) return;
      cancelledEngine = true;
      try {
        onPreempt?.call();
      } catch (_) {}
    }

    _onCancelBackground = () {
      cancelOnce();
      unawaited(iterator.cancel().catchError((_) {}));
    };
    if (_backgroundPreempted) {
      _onCancelBackground?.call();
    }
    try {
      while (await iterator.moveNext()) {
        if (_backgroundPreempted) throw const InferenceCancelledError();
        yield iterator.current;
      }
      if (_backgroundPreempted) throw const InferenceCancelledError();
      completed = true;
    } finally {
      _onCancelBackground = null;
      if (!completed) cancelOnce();
      await iterator.cancel();
    }
  }
}

abstract class InferenceService {
  Future<bool> isAvailable();
  Future<List<LLMModel>> listModels();
  Future<void> loadModel(String modelId, {ProgressCallback? onProgress});
  Future<void> unloadModel(String modelId);
  Stream<ChatToken> chatStream(ChatRequest request);
  Future<List<double>> generateEmbeddings(String text, String modelId);
  Future<InferenceMetrics> getMetrics();
}

/// Optional capability for inference backends that accept a list of texts in
/// one embedding request (e.g. Ollama `/api/embed` and OpenAI `/v1/embeddings`).
/// Backends that do not implement this interface automatically fall back to
/// sequential single-text calls in `EmbeddingService`.
abstract interface class BatchEmbeddingSupport {
  Future<List<List<double>>> generateEmbeddingsBatch(
    List<String> texts,
    String modelId,
  );
}

class InferenceException implements Exception {
  final String message;
  final Object? cause;

  const InferenceException(this.message, [this.cause]);

  @override
  String toString() => cause == null ? message : '$message: $cause';
}

class InsufficientMemoryError extends InferenceException {
  const InsufficientMemoryError(super.message, [super.cause]);
}

/// The model on disk is a format this runtime cannot load (for example a
/// bundle of the old engine). Carries user-facing guidance.
class ModelFormatUnsupportedError extends InferenceException {
  const ModelFormatUnsupportedError(super.message, [super.cause]);
}

class ModelCorruptedError extends InferenceException {
  const ModelCorruptedError(super.message, [super.cause]);
}

class InferenceError extends InferenceException {
  const InferenceError(super.message, [super.cause]);
}

/// The model loaded, then failed while writing a reply.
class LocalGenerationError extends InferenceError {
  const LocalGenerationError(super.message, [super.cause]);
}

/// Thrown when a preemptible background inference call is cancelled so a
/// foreground operation can use the runtime.
class InferenceCancelledError extends InferenceException {
  const InferenceCancelledError([
    super.message = 'Background inference was cancelled.',
  ]);
}

/// Thrown when inference hits the active context window limit (including
/// truncated tool-call JSON arguments). Preserves any [partialOutput] already
/// generated so the UI can keep the partial reply and offer a one-tap
/// "Raise context & reload" flow.
class ContextExhaustedError extends InferenceException {
  final String partialOutput;
  final int? currentContextSize;
  final bool truncatedToolCall;
  final String? truncatedToolName;

  const ContextExhaustedError(
    String message, {
    this.partialOutput = '',
    this.currentContextSize,
    this.truncatedToolCall = false,
    this.truncatedToolName,
    Object? cause,
  }) : super(message, cause);
}
