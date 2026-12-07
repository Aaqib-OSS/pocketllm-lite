import 'dart:math';

import 'local_memory_service.dart';
import 'reciprocal_rank_fusion.dart';

class MemorySearchResult {
  final UserMemoryEntry memory;
  final double score;
  final double? embeddingSimilarity;
  final double bm25Score;
  final double recencyScore;
  final String debugReason;

  const MemorySearchResult({
    required this.memory,
    required this.score,
    required this.embeddingSimilarity,
    required this.bm25Score,
    required this.recencyScore,
    required this.debugReason,
  });
}

class HybridRetrievalService {
  static final HybridRetrievalService _instance =
      HybridRetrievalService._internal();
  factory HybridRetrievalService() => _instance;
  HybridRetrievalService._internal();

  List<MemorySearchResult> retrieveMemories({
    required String userQuery,
    required List<UserMemoryEntry> candidateMemories,
    List<double>? queryEmbedding,
    int topK = 5,
    double lambdaMmr = 0.7,
  }) {
    if (lambdaMmr < 0 || lambdaMmr > 1) {
      throw ArgumentError.value(lambdaMmr, 'lambdaMmr', 'must be 0 to 1');
    }
    if (topK <= 0) return const [];
    final enabled =
        candidateMemories.where((memory) => memory.enabled).toList();
    if (enabled.isEmpty || userQuery.trim().isEmpty) return const [];
    final queryTerms = _terms(userQuery);
    final documents = enabled.map((memory) => _terms(memory.fact)).toList();
    final averageLength =
        documents.fold<int>(0, (sum, terms) => sum + terms.length) /
            max(1, documents.length);
    final now = DateTime.now();

    final denseById = <String, double?>{};
    final bm25ById = <String, double>{};
    final lexicalRanked = <UserMemoryEntry>[];
    final semanticRanked = <UserMemoryEntry>[];

    for (var i = 0; i < enabled.length; i++) {
      final memory = enabled[i];
      final dense = queryEmbedding != null && memory.embedding != null
          ? cosineSimilarity(queryEmbedding, memory.embedding!)
          : null;
      final bm25 = _bm25(
        queryTerms: queryTerms,
        documentTerms: documents[i],
        corpus: documents,
        averageDocumentLength: averageLength,
      );
      denseById[memory.id] = dense;
      bm25ById[memory.id] = bm25;
      if (bm25 > 0) lexicalRanked.add(memory);
      if (dense != null && dense > 0) semanticRanked.add(memory);
    }

    lexicalRanked.sort((left, right) {
      final byScore = bm25ById[right.id]!.compareTo(bm25ById[left.id]!);
      return byScore != 0 ? byScore : left.id.compareTo(right.id);
    });
    semanticRanked.sort((left, right) {
      final byScore = denseById[right.id]!.compareTo(denseById[left.id]!);
      return byScore != 0 ? byScore : left.id.compareTo(right.id);
    });

    final activeLists = <List<String>>[
      if (lexicalRanked.isNotEmpty) lexicalRanked.map((m) => m.id).toList(),
      if (semanticRanked.isNotEmpty) semanticRanked.map((m) => m.id).toList(),
    ];
    final rrfScores = reciprocalRankFusion(activeLists, k: defaultRrfK);
    final maxPossibleRrf =
        activeLists.isEmpty ? 1.0 : activeLists.length / (defaultRrfK + 1);

    final scored = <MemorySearchResult>[];
    for (final memory in enabled) {
      final dense = denseById[memory.id];
      final bm25 = bm25ById[memory.id]!;
      final daysOld = now.difference(memory.updatedAt).inDays;
      final recency = max(0.0, 1 - (daysOld / 90));
      final rrfRaw = rrfScores[memory.id] ?? 0.0;
      final retrieval = rrfRaw / maxPossibleRrf;
      final score = (0.75 * retrieval) +
          (0.1 * recency) +
          (0.1 * memory.confidence) +
          (memory.pinned ? 0.05 : 0);
      scored.add(
        MemorySearchResult(
          memory: memory,
          score: score,
          embeddingSimilarity: dense,
          bm25Score: bm25,
          recencyScore: recency,
          debugReason: dense == null
              ? 'RRF ${rrfRaw.toStringAsFixed(4)} (lexical-only BM25 ${bm25.toStringAsFixed(3)}; no stored embedding)'
              : 'RRF ${rrfRaw.toStringAsFixed(4)} (Dense ${dense.toStringAsFixed(3)}, BM25 ${bm25.toStringAsFixed(3)})',
        ),
      );
    }

    final selected = <MemorySearchResult>[];
    final remaining = [...scored];
    while (remaining.isNotEmpty && selected.length < topK) {
      remaining.sort((left, right) {
        final leftMmr = _mmr(left, selected, lambdaMmr);
        final rightMmr = _mmr(right, selected, lambdaMmr);
        final byScore = rightMmr.compareTo(leftMmr);
        return byScore != 0
            ? byScore
            : left.memory.id.compareTo(right.memory.id);
      });
      selected.add(remaining.removeAt(0));
    }
    return selected;
  }

  double cosineSimilarity(List<double> left, List<double> right) {
    if (left.isEmpty || left.length != right.length) {
      throw ArgumentError(
          'Embedding vectors must have the same non-zero length.');
    }
    var dot = 0.0;
    var leftNorm = 0.0;
    var rightNorm = 0.0;
    for (var i = 0; i < left.length; i++) {
      dot += left[i] * right[i];
      leftNorm += left[i] * left[i];
      rightNorm += right[i] * right[i];
    }
    if (leftNorm == 0 || rightNorm == 0) return 0;
    return (dot / (sqrt(leftNorm) * sqrt(rightNorm))).clamp(-1, 1);
  }

  double _mmr(
    MemorySearchResult candidate,
    List<MemorySearchResult> selected,
    double lambda,
  ) {
    if (selected.isEmpty) return candidate.score;
    var maximumSimilarity = 0.0;
    for (final existing in selected) {
      final left = candidate.memory.embedding;
      final right = existing.memory.embedding;
      final similarity = left != null && right != null
          ? cosineSimilarity(left, right).abs()
          : _jaccard(
              _terms(candidate.memory.fact), _terms(existing.memory.fact));
      maximumSimilarity = max(maximumSimilarity, similarity);
    }
    return (lambda * candidate.score) - ((1 - lambda) * maximumSimilarity);
  }

  double _bm25({
    required List<String> queryTerms,
    required List<String> documentTerms,
    required List<List<String>> corpus,
    required double averageDocumentLength,
  }) {
    if (queryTerms.isEmpty || documentTerms.isEmpty) return 0;
    const k1 = 1.2;
    const b = 0.75;
    var score = 0.0;
    for (final term in queryTerms.toSet()) {
      final frequency = documentTerms.where((token) => token == term).length;
      if (frequency == 0) continue;
      final containing = corpus.where((doc) => doc.contains(term)).length;
      final idf =
          log(1 + ((corpus.length - containing + 0.5) / (containing + 0.5)));
      final denominator = frequency +
          k1 *
              (1 -
                  b +
                  b * documentTerms.length / max(1, averageDocumentLength));
      score += idf * (frequency * (k1 + 1)) / denominator;
    }
    return 1 - exp(-score);
  }

  List<String> _terms(String text) => RegExp(r'[\p{L}\p{N}]+', unicode: true)
      .allMatches(text.toLowerCase())
      .map((match) => match.group(0)!)
      .toList(growable: false);

  double _jaccard(List<String> left, List<String> right) {
    final a = left.toSet();
    final b = right.toSet();
    if (a.isEmpty && b.isEmpty) return 0;
    return a.intersection(b).length / a.union(b).length;
  }
}
