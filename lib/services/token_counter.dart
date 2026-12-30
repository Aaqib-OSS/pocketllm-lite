import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;

/// Returns the exact token count for [text] from a loaded runtime tokenizer,
/// or `null` when exact counting is unavailable for the active backend.
typedef ExactTokenCountCallback = Future<int?> Function(String text);

/// Single source of truth for token counting during context fitting.
///
/// Uses an exact runtime tokenizer (such as `LlamaEngine.getTokenCount` for
/// GGUF llama.cpp) when available and caches counts in a bounded LRU map
/// scoped to the loaded model so chat history is not re-tokenized every turn.
/// Falls back to a conservative `(chars / 3).ceil() + 4` estimator for local
/// llama-service models, or a model-aware character heuristic for cloud/Ollama.
class TokenCounter {
  static const int tokensPerImage = 600;
  static const int perMessageOverhead = 4;
  // ChatML and Gemma templates wrap each turn in 5-7 framing tokens.
  static const int exactPerMessageOverhead = 8;
  static const int baseTemplateOverhead = 64;
  static const int toolSchemaOverhead = 64;
  static const String rollingSummaryPrefix = 'Rolling conversation summary:\n';

  static final RegExp _cjkRegex = RegExp(
    r'[\u3400-\u4DBF\u4E00-\u9FFF\u3040-\u30FF\uAC00-\uD7AF]',
  );

  final ExactTokenCountCallback? _exactCounter;
  final String? defaultModelId;
  final bool conservativeFallback;
  final int maxCacheEntries;
  final int maxCacheChars;

  final LinkedHashMap<String, int> _cache = LinkedHashMap<String, int>();
  int _cachedChars = 0;
  String? _cacheScopeKey;
  bool _exactUnsupportedForScope = false;

  TokenCounter({
    ExactTokenCountCallback? exactCounter,
    this.defaultModelId,
    this.conservativeFallback = false,
    String? cacheScopeKey,
    this.maxCacheEntries = 512,
    this.maxCacheChars = 2 * 1024 * 1024,
  })  : _exactCounter = exactCounter,
        _cacheScopeKey = cacheScopeKey;

  /// Estimate-only counter. Set [conservative] for local llama-service models
  /// without an exact tokenizer (LiteRT-LM or unloaded).
  factory TokenCounter.estimateOnly({
    String? modelId,
    bool conservative = false,
  }) =>
      TokenCounter(
        defaultModelId: modelId,
        conservativeFallback: conservative,
      );

  bool get hasExactCounter =>
      _exactCounter != null && !_exactUnsupportedForScope;

  String? get cacheScopeKey => _cacheScopeKey;

  @visibleForTesting
  int get cacheLength => _cache.length;

  @visibleForTesting
  int get cachedChars => _cachedChars;

  static String formatRollingSummary(String summary) =>
      '$rollingSummaryPrefix${summary.trim()}';

  static bool isRollingSummaryMessage(String role, String content) =>
      role == 'system' && content.startsWith(rollingSummaryPrefix);

  /// Conservative fallback for local llama-service models with no exact count
  /// (LiteRT-LM or exact tokenization failure) so dense code/JSON does not
  /// overflow the fixed on-device window.
  static int estimateConservative(String text) {
    if (text.isEmpty) return 0;
    final base = (text.length / 3).ceil() + 4;
    final cjkCharacters = _cjkRegex.allMatches(text).length;
    if (cjkCharacters / text.length > 0.20) {
      return math.max(base, (text.length / 1.7).ceil() + 4);
    }
    return base;
  }

  /// Model-aware fallback estimator used for Cloud / Ollama models.
  static int estimateText(String text, {String? modelId}) {
    if (text.isEmpty) return 0;
    final normalizedModel = modelId?.toLowerCase() ?? '';
    final cjkCharacters = _cjkRegex.allMatches(text).length;
    final cjkRatio = cjkCharacters / text.length;
    if (cjkRatio > 0.20) {
      return (text.length / 1.7).ceil();
    }
    final charactersPerToken = normalizedModel.contains('qwen')
        ? 3.5
        : normalizedModel.contains('gemma')
            ? 3.6
            : normalizedModel.contains('llama') ||
                    normalizedModel.contains('mistral')
                ? 4.0
                : 3.8;
    return (text.length / charactersPerToken).ceil();
  }

  /// Clears cached exact counts whenever the loaded model or engine instance
  /// changes so counts from one tokenizer are never reused for another.
  void ensureScope(String? scopeKey) {
    if (scopeKey != _cacheScopeKey) {
      invalidateCache(newScopeKey: scopeKey);
    }
  }

  void invalidateCache({String? newScopeKey}) {
    _cache.clear();
    _cachedChars = 0;
    _cacheScopeKey = newScopeKey;
    _exactUnsupportedForScope = false;
  }

  int estimate(String text, {String? modelId}) => conservativeFallback
      ? estimateConservative(text)
      : estimateText(text, modelId: modelId ?? defaultModelId);

  /// Returns a cached exact count if warmed, otherwise falls back to the
  /// configured heuristic estimate.
  int countSync(String text, {String? modelId}) {
    if (text.isEmpty) return 0;
    final cached = _getCached(text);
    if (cached != null) return cached;
    return estimate(text, modelId: modelId);
  }

  /// Counts [text] using the exact tokenizer when available, caching the
  /// result, or falls back to [estimate] on any error or unsupported backend.
  Future<int> count(String text, {String? modelId}) async =>
      (await _countDetailed(text, modelId: modelId)).tokens;

  Future<({int tokens, bool isExact})> _countDetailed(
    String text, {
    String? modelId,
  }) async {
    if (text.isEmpty) return (tokens: 0, isExact: hasExactCounter);
    final cached = _getCached(text);
    if (cached != null) return (tokens: cached, isExact: true);

    final exactCounter = _exactCounter;
    if (exactCounter != null && !_exactUnsupportedForScope) {
      try {
        final exact = await exactCounter(text);
        if (exact != null && exact >= 0) {
          _putCached(text, exact);
          return (tokens: exact, isExact: true);
        }
      } on UnsupportedError {
        _exactUnsupportedForScope = true;
      } catch (_) {
        // Any transient runtime or FFI error falls back to the estimate.
      }
    }
    return (tokens: estimate(text, modelId: modelId), isExact: false);
  }

  int countMessageSync(
    String content, {
    int imageCount = 0,
    String? modelId,
  }) {
    final imageTokens = imageCount * tokensPerImage;
    if (content.isEmpty) {
      return imageTokens +
          (hasExactCounter ? exactPerMessageOverhead : perMessageOverhead);
    }
    final cached = _getCached(content);
    if (cached != null) {
      return cached + imageTokens + exactPerMessageOverhead;
    }
    // estimateConservative already includes the +4 per-message padding.
    return estimate(content, modelId: modelId) +
        imageTokens +
        (conservativeFallback ? 0 : perMessageOverhead);
  }

  Future<int> countMessage(
    String content, {
    int imageCount = 0,
    String? modelId,
  }) async {
    final imageTokens = imageCount * tokensPerImage;
    if (content.isEmpty) {
      return imageTokens +
          (hasExactCounter ? exactPerMessageOverhead : perMessageOverhead);
    }
    final counted = await _countDetailed(content, modelId: modelId);
    if (counted.isExact) {
      return counted.tokens + imageTokens + exactPerMessageOverhead;
    }
    // estimateConservative already includes the +4 per-message padding.
    return counted.tokens +
        imageTokens +
        (conservativeFallback ? 0 : perMessageOverhead);
  }

  /// Cost of a rolling summary as it will be injected as a system message.
  int countRollingSummarySync(String? summary, {String? modelId}) {
    final trimmed = summary?.trim();
    if (trimmed == null || trimmed.isEmpty) return 0;
    return countMessageSync(
      formatRollingSummary(trimmed),
      modelId: modelId,
    );
  }

  /// Pre-tokenizes any uncached strings so synchronous budget fitting reads
  /// exact cached counts without hitting the native tokenizer again.
  Future<void> warmUp(Iterable<String> texts, {String? modelId}) async {
    if (!hasExactCounter) return;
    // Asked together: each count is a trip to the engine and back.
    await Future.wait([
      for (final text in texts.toSet())
        if (text.isNotEmpty && !_cache.containsKey(text))
          count(text, modelId: modelId),
    ]);
  }

  /// Whether [texts] take less than [room] tokens for sure, without asking the
  /// tokenizer. Even text full of symbols stays below this rough count.
  static bool surelyFit(Iterable<String> texts, {required int room}) {
    var most = 0;
    for (final text in texts) {
      most +=
          (estimateConservative(text) * 1.5).ceil() + exactPerMessageOverhead;
      if (most >= room) return false;
    }
    return true;
  }

  int? _getCached(String key) {
    final value = _cache.remove(key);
    if (value == null) return null;
    _cache[key] = value;
    return value;
  }

  void _putCached(String key, int value) {
    if (maxCacheEntries <= 0 || key.length > maxCacheChars) return;
    final existing = _cache.remove(key);
    if (existing != null) {
      _cachedChars -= key.length;
    }
    _cache[key] = value;
    _cachedChars += key.length;
    while (_cache.length > maxCacheEntries || _cachedChars > maxCacheChars) {
      final oldestKey = _cache.keys.first;
      _cache.remove(oldestKey);
      _cachedChars -= oldestKey.length;
    }
  }
}
