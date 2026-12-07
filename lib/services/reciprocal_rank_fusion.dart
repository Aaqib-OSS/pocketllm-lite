/// Default smoothing constant `k` for Reciprocal Rank Fusion (Cormack et al.).
const int defaultRrfK = 60;

/// Fuses two or more ranked ID lists using Reciprocal Rank Fusion (RRF):
///
/// `RRF_score(id) = Σ 1 / (k + rank_i(id))`
///
/// where `rank_i(id)` is the 1-based position of `id` in list `i`.
///
/// Duplicate IDs within a single ranked list are ignored after their first
/// (highest-ranked) occurrence. Empty lists are skipped.
///
/// This pure-Dart helper is designed so keyword, semantic, and future reranker
/// lists can be combined without calibrating incomparable raw scores.
Map<String, double> reciprocalRankFusion(
  Iterable<List<String>> rankedLists, {
  int k = defaultRrfK,
}) {
  if (k <= 0) {
    throw ArgumentError.value(k, 'k', 'must be greater than 0');
  }

  final scores = <String, double>{};
  for (final rankedList in rankedLists) {
    if (rankedList.isEmpty) continue;
    final seenInList = <String>{};
    for (var index = 0; index < rankedList.length; index++) {
      final id = rankedList[index];
      if (!seenInList.add(id)) continue;
      scores[id] = (scores[id] ?? 0.0) + (1.0 / (k + index + 1));
    }
  }
  return scores;
}
