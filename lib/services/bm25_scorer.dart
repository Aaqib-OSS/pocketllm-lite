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

  /// Normalized BM25+ relevance in `[0, 1)` of every document, in one pass.
  ///
  /// [frequency] is how often a query term (by position) occurs in a document.
  /// How rare a term is gets counted once for all documents, so the work grows
  /// with the number of documents and not with its square.
  static List<double> scoreAll({
    required int termCount,
    required List<int> documentLengths,
    required int Function(int term, int document) frequency,
  }) {
    final count = documentLengths.length;
    final scores = List<double>.filled(count, 0);
    if (termCount == 0 || count == 0) return scores;
    const k1 = 1.2;
    const b = 0.75;
    final averageLength =
        max(1, documentLengths.fold<int>(0, (sum, n) => sum + n) / count);
    final frequencies = List<int>.filled(count, 0);
    for (var term = 0; term < termCount; term++) {
      var containing = 0;
      for (var document = 0; document < count; document++) {
        final occurrences = frequency(term, document);
        frequencies[document] = occurrences;
        if (occurrences > 0) containing++;
      }
      if (containing == 0) continue;
      final idf = log(1 + ((count - containing + 0.5) / (containing + 0.5)));
      for (var document = 0; document < count; document++) {
        final occurrences = frequencies[document];
        if (occurrences == 0) continue;
        final denominator = occurrences +
            k1 * (1 - b + b * documentLengths[document] / averageLength);
        scores[document] += idf * (occurrences * (k1 + 1)) / denominator;
      }
    }
    for (var document = 0; document < count; document++) {
      if (scores[document] > 0) {
        scores[document] = 1 - exp(-scores[document]);
      }
    }
    return scores;
  }
}
