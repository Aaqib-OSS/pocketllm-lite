import 'dart:math' as math;

import 'token_counter.dart';

/// Keeps a prompt inside the model's context window.
///
/// The on-device model has a fixed window (2048 tokens by default). A long chat
/// plus a document excerpt can be larger than that. Rather than let the runtime
/// fail or silently cut the middle, the oldest turns are dropped in chunks so
/// the first kept turn stays stable across consecutive messages and llama.cpp
/// can reuse the KV cache for the matching prompt prefix.
class ContextFitResult<T> {
  const ContextFitResult(this.kept, this.droppedCount);

  /// Turns to send, oldest first.
  final List<T> kept;

  /// How many of the oldest turns did not fit.
  final int droppedCount;

  bool get trimmed => droppedCount > 0;
}

/// Share of the chat budget dropped per trimming step (~25%) so consecutive
/// turns reuse the same prompt prefix for KV-cache hits.
const double defaultChunkFraction = 0.25;

/// Shared fallback token estimate delegated to [TokenCounter].
int estimateTokens(String text, {String? modelId}) =>
    TokenCounter.estimateText(text, modelId: modelId);

/// Chooses a contiguous newest suffix of [turns] whose total cost fits in
/// [budget], dropping oldest turns in multiples of `chunkFraction * budget`.
///
/// Stateless and deterministic. When everything fits, nothing is dropped. The
/// newest turn is always kept, even when it alone exceeds [budget]. When
/// [isPinnedLeadingSummary] matches `turns.first` and that summary plus the
/// newest turn fit in [budget], the summary stays first and only the turns
/// after it are trimmed.
ContextFitResult<T> fitToContext<T>(
  List<T> turns, {
  required int budget,
  required int Function(T turn) cost,
  double chunkFraction = defaultChunkFraction,
  bool Function(T turn)? isPinnedLeadingSummary,
}) {
  if (turns.isEmpty) return ContextFitResult<T>(const [], 0);

  if (isPinnedLeadingSummary != null &&
      turns.length > 1 &&
      isPinnedLeadingSummary(turns.first)) {
    final summary = turns.first;
    final summaryCost = math.max(0, cost(summary));
    final newestCost = math.max(0, cost(turns.last));
    if (summaryCost + newestCost <= budget) {
      final inner = fitToContext<T>(
        turns.sublist(1),
        budget: budget - summaryCost,
        cost: cost,
        chunkFraction: chunkFraction,
      );
      return ContextFitResult<T>(
        List<T>.unmodifiable([summary, ...inner.kept]),
        inner.droppedCount,
      );
    }
  }

  final costs = [for (final turn in turns) math.max(0, cost(turn))];
  var total = 0;
  for (final c in costs) {
    total += c;
  }
  if (total <= budget) {
    return ContextFitResult<T>(List<T>.unmodifiable(turns), 0);
  }

  final excess = total - budget;
  final chunk =
      chunkFraction <= 0 ? 1 : math.max(1, (budget * chunkFraction).round());
  final targetDrop = ((excess + chunk - 1) ~/ chunk) * chunk;

  // Measure from the oldest turn and cut at a message boundary without ever
  // dropping the newest turn.
  var droppedTokens = 0;
  var dropCount = 0;
  while (dropCount < turns.length - 1 && droppedTokens < targetDrop) {
    droppedTokens += costs[dropCount];
    dropCount++;
  }

  final kept = turns.sublist(dropCount);
  return ContextFitResult<T>(List<T>.unmodifiable(kept), dropCount);
}
