import 'dart:math';

/// Lexical BM25+ keyword scorer shared by RAG keyword retrieval and on-demand
/// MCP tool discovery.
class Bm25Scorer {
  const Bm25Scorer._();

  static final RegExp _tokenPattern = RegExp(r'[\p{L}\p{N}]+', unicode: true);

  /// Tokenizes [text] into lowercased Unicode letter and number terms.
  static List<String> tokenize(String text) => _tokenPattern
      .allMatches(text.toLowerCase())
      .map((match) => match.group(0)!)
      .toList(growable: false);

  /// Computes normalized BM25+ relevance in `[0, 1)` for [documentTerms]
  /// against [corpus].
  static double normalizedScore({
    required List<String> queryTerms,
    required List<String> documentTerms,
    required List<List<String>> corpus,
    required double averageDocumentLength,
  }) {
    if (queryTerms.isEmpty || documentTerms.isEmpty || corpus.isEmpty) {
      return 0;
    }
    const k1 = 1.2;
    const b = 0.75;
    var score = 0.0;
    for (final term in queryTerms.toSet()) {
      final frequency = documentTerms.where((token) => token == term).length;
      if (frequency == 0) continue;
      final containing =
          corpus.where((document) => document.contains(term)).length;
      final idf = log(
        1 + ((corpus.length - containing + 0.5) / (containing + 0.5)),
      );
      final denominator = frequency +
          k1 *
              (1 -
                  b +
                  b * documentTerms.length / max(1, averageDocumentLength));
      score += idf * (frequency * (k1 + 1)) / denominator;
    }
    return 1 - exp(-score);
  }
}
