import 'dart:collection';

import 'package:flutter/foundation.dart' show visibleForTesting;

/// Returns the exact token count for [text] from a loaded runtime tokenizer,
/// or `null` when exact counting is unavailable for the active backend.
typedef ExactTokenCountCallback = Future<int?> Function(String text);

/// Single source of truth for token counting during context fitting.
///
/// Uses an exact runtime tokenizer (such as `LlamaEngine.getTokenCount` for
/// GGUF llama.cpp) when available and caches counts in a bounded LRU map
/// scoped to the loaded model so chat history is not re-tokenized every turn.
/// Falls back to a conservative model-aware character heuristic whenever exact
/// counting is unavailable or fails.
class TokenCounter {
  static const int tokensPerImage = 600;
  static const int perMessageOverhead = 4;
  static const int baseTemplateOverhead = 64;
  static const int toolSchemaOverhead = 64;
  static const String rollingSummaryPrefix = 'Rolling conversation summary:\n';

  static final RegExp _cjkRegex = RegExp(
    r'[\u3400-\u4DBF\u4E00-\u9FFF\u3040-\u30FF\uAC00-\uD7AF]',
  );

  final ExactTokenCountCallback? _exactCounter;
  final String? defaultModelId;
  final int maxCacheEntries;
  final int maxCacheChars;

  final LinkedHashMap<String, int> _cache = LinkedHashMap<String, int>();
  int _cachedChars = 0;
  String? _cacheScopeKey;
  bool _exactUnsupportedForScope = false;

  TokenCounter({
    ExactTokenCountCallback? exactCounter,
    this.defaultModelId,
    String? cacheScopeKey,
    this.maxCacheEntries = 512,
    this.maxCacheChars = 2 * 1024 * 1024,
  })  : _exactCounter = exactCounter,
        _cacheScopeKey = cacheScopeKey;

  /// Estimate-only counter for cloud, Ollama, LiteRT-LM, or unloaded models.
  factory TokenCounter.estimateOnly({String? modelId}) =>
      TokenCounter(defaultModelId: modelId);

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

  /// Conservative model-aware fallback estimator used when no exact runtime
  /// tokenizer is active.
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

  int estimate(String text, {String? modelId}) =>
      estimateText(text, modelId: modelId ?? defaultModelId);

  /// Returns a cached exact count if warmed, otherwise falls back to the
  /// heuristic estimate.
  int countSync(String text, {String? modelId}) {
    if (text.isEmpty) return 0;
    final cached = _getCached(text);
    if (cached != null) return cached;
    return estimate(text, modelId: modelId);
  }

  /// Counts [text] using the exact tokenizer when available, caching the
  /// result, or falls back to [estimate] on any error or unsupported backend.
  Future<int> count(String text, {String? modelId}) async {
    if (text.isEmpty) return 0;
    final cached = _getCached(text);
    if (cached != null) return cached;

    final exactCounter = _exactCounter;
    if (exactCounter != null && !_exactUnsupportedForScope) {
      try {
        final exact = await exactCounter(text);
        if (exact != null && exact >= 0) {
          _putCached(text, exact);
          return exact;
        }
      } on UnsupportedError {
        _exactUnsupportedForScope = true;
      } catch (_) {
        // Any transient runtime or FFI error falls back to the estimate.
      }
    }
    return estimate(text, modelId: modelId);
  }

  int countMessageSync(
    String content, {
    int imageCount = 0,
    String? modelId,
  }) =>
      countSync(content, modelId: modelId) +
      imageCount * tokensPerImage +
      perMessageOverhead;

  Future<int> countMessage(
    String content, {
    int imageCount = 0,
    String? modelId,
  }) async =>
      await count(content, modelId: modelId) +
      imageCount * tokensPerImage +
      perMessageOverhead;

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
    for (final text in texts) {
      if (text.isEmpty || _cache.containsKey(text)) continue;
      if (_exactUnsupportedForScope) return;
      await count(text, modelId: modelId);
    }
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
