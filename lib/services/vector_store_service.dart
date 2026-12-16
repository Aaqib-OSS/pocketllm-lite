import 'dart:math';
import 'package:hive_ce/hive.dart';
import '../features/rag/domain/document.dart';
import 'bm25_scorer.dart';
import 'reciprocal_rank_fusion.dart';

class VectorStoreService {
  static const double defaultMinimumSimilarity = 0.15;
  static const double semanticRelativeCutoffRatio = 0.6;
  static const double keywordRelativeCutoffRatio = 0.35;

  late Box<Map> _embeddingsBox;
  late Box<Map> _documentsBox;
  late Box<Map> _chunksBox;
  bool _isInitialized = false;

  Future<void> init() async {
    if (_isInitialized) return;
    _embeddingsBox = await Hive.openBox<Map>('rag_embeddings');
    _documentsBox = await Hive.openBox<Map>('rag_documents');
    _chunksBox = await Hive.openBox<Map>('rag_chunks');
    _isInitialized = true;
  }

  Future<void> storeDocument(
    IngestedDocument doc,
    List<DocumentChunk> chunks,
    List<List<double>>? embeddings,
  ) async {
    await init();
    if (embeddings != null && chunks.length != embeddings.length) {
      throw ArgumentError(
        'Every semantic document chunk must have one real embedding vector.',
      );
    }
    if (embeddings?.any((vector) => vector.isEmpty) ?? false) {
      throw ArgumentError('Document embeddings cannot be empty.');
    }

    final writtenIds = <String>[];
    try {
      for (int i = 0; i < chunks.length; i++) {
        final chunk = chunks[i];
        await _chunksBox.put(chunk.id, chunk.toJson());
        if (embeddings != null) {
          await _embeddingsBox.put(chunk.id, {
            'vector': embeddings[i],
            'schemaVersion': 2,
          });
        }
        writtenIds.add(chunk.id);
      }
      // The document record is the commit marker and is written last.
      await _documentsBox.put(doc.id, doc.toJson());
    } catch (_) {
      await _chunksBox.deleteAll(writtenIds);
      await _embeddingsBox.deleteAll(writtenIds);
      rethrow;
    }
  }

  Future<List<IngestedDocument>> getAllDocuments() async {
    await init();
    return _documentsBox.values
        .map((map) => IngestedDocument.fromJson(Map<String, dynamic>.from(map)))
        .toList();
  }

  Future<IngestedDocument?> getDocument(String docId) async {
    await init();
    final raw = _documentsBox.get(docId);
    if (raw == null) return null;
    return IngestedDocument.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<List<IngestedDocument>> getDocumentsForProject(
    String projectId,
  ) async {
    final all = await getAllDocuments();
    return all
        .where((doc) => doc.projectId == projectId)
        .toList(growable: false);
  }

  Future<List<DocumentChunk>> getChunksForDocument(String docId) async {
    await init();
    final chunks = <DocumentChunk>[];
    for (final raw in _chunksBox.values) {
      final map = Map<String, dynamic>.from(raw);
      if (map['documentId'] == docId) {
        chunks.add(DocumentChunk.fromJson(map));
      }
    }
    chunks.sort((a, b) => a.index.compareTo(b.index));
    return chunks;
  }

  Future<void> setDocumentProjectId(String docId, String? projectId) async {
    await init();
    final raw = _documentsBox.get(docId);
    if (raw == null) return;
    final doc = IngestedDocument.fromJson(Map<String, dynamic>.from(raw));
    final nextMeta = Map<String, dynamic>.from(doc.metadata);
    if (projectId == null || projectId.trim().isEmpty) {
      nextMeta.remove('projectId');
    } else {
      nextMeta['projectId'] = projectId;
    }
    await _documentsBox.put(doc.id, doc.copyWith(metadata: nextMeta).toJson());
  }

  Future<Map<String, dynamic>> exportArchive() async {
    await init();
    return {
      'schemaVersion': 2,
      'documents': {
        for (final entry in _documentsBox.toMap().entries)
          entry.key.toString(): Map<String, dynamic>.from(entry.value),
      },
      'chunks': {
        for (final entry in _chunksBox.toMap().entries)
          entry.key.toString(): Map<String, dynamic>.from(entry.value),
      },
      'embeddings': {
        for (final entry in _embeddingsBox.toMap().entries)
          entry.key.toString(): Map<String, dynamic>.from(entry.value),
      },
    };
  }

  Future<void> restoreArchiveAtomically(Map<String, dynamic> archive) async {
    await init();
    if (archive.isEmpty) return;
    if (archive['schemaVersion'] != 2) {
      throw const FormatException('Unsupported document index version.');
    }
    final documents = _stringMapOfMaps(archive['documents']);
    final chunks = _stringMapOfMaps(archive['chunks']);
    final embeddings = _stringMapOfMaps(archive['embeddings']);

    final documentIds = <String>{};
    for (final entry in documents.entries) {
      final document = IngestedDocument.fromJson(entry.value);
      if (document.id != entry.key) {
        throw const FormatException('Document index key mismatch.');
      }
      documentIds.add(document.id);
    }
    for (final entry in chunks.entries) {
      final chunk = DocumentChunk.fromJson(entry.value);
      if (chunk.id != entry.key || !documentIds.contains(chunk.documentId)) {
        throw const FormatException('Document chunk metadata is inconsistent.');
      }
      final document = IngestedDocument.fromJson(documents[chunk.documentId]!);
      final keywordOnly = document.metadata['retrievalMode'] == 'keyword';
      final embedding = embeddings[entry.key];
      if (!keywordOnly) {
        if (embedding == null ||
            embedding['vector'] is! List ||
            (embedding['vector'] as List).isEmpty) {
          throw const FormatException(
            'A semantic document chunk has no embedding.',
          );
        }
        for (final value in embedding['vector'] as List) {
          if (value is! num) {
            throw const FormatException('Embedding values must be numeric.');
          }
        }
      }
    }
    if (embeddings.keys.any((key) => !chunks.containsKey(key))) {
      throw const FormatException('The document index has orphan embeddings.');
    }

    final documentSnapshot = Map<dynamic, Map>.from(_documentsBox.toMap());
    final chunkSnapshot = Map<dynamic, Map>.from(_chunksBox.toMap());
    final embeddingSnapshot = Map<dynamic, Map>.from(_embeddingsBox.toMap());
    try {
      await _documentsBox.putAll(documents);
      await _chunksBox.putAll(chunks);
      await _embeddingsBox.putAll(embeddings);
    } catch (error) {
      await _documentsBox.clear();
      await _documentsBox.putAll(documentSnapshot);
      await _chunksBox.clear();
      await _chunksBox.putAll(chunkSnapshot);
      await _embeddingsBox.clear();
      await _embeddingsBox.putAll(embeddingSnapshot);
      throw StateError(
        'Document restore failed and the previous index was restored: $error',
      );
    }
  }

  Map<String, Map<String, dynamic>> _stringMapOfMaps(dynamic value) {
    final source = Map<dynamic, dynamic>.from(value as Map? ?? const {});
    return source.map(
      (key, item) => MapEntry(
        key.toString(),
        Map<String, dynamic>.from(item as Map),
      ),
    );
  }

  Future<void> deleteDocument(String docId) async {
    await init();
    await _documentsBox.delete(docId);

    final chunkIdsToDelete = _chunksBox.values
        .map((map) => DocumentChunk.fromJson(Map<String, dynamic>.from(map)))
        .where((chunk) => chunk.documentId == docId)
        .map((chunk) => chunk.id)
        .toList();

    await _chunksBox.deleteAll(chunkIdsToDelete);
    await _embeddingsBox.deleteAll(chunkIdsToDelete);
  }

  bool _matchesDocFilter(
    String documentId, {
    String? filterDocId,
    Set<String>? filterDocIds,
  }) {
    if (filterDocId != null && documentId != filterDocId) return false;
    if (filterDocIds != null && !filterDocIds.contains(documentId)) {
      return false;
    }
    return true;
  }

  Future<List<DocumentChunk>> search(
    List<double> queryEmbedding, {
    int topK = 5,
    String? filterDocId,
    Set<String>? filterDocIds,
    double minimumSimilarity = 0.15,
  }) async {
    final results = await searchWithScores(
      queryEmbedding,
      topK: topK,
      filterDocId: filterDocId,
      filterDocIds: filterDocIds,
      minimumSimilarity: minimumSimilarity,
    );
    return results.map((result) => result.chunk).toList(growable: false);
  }

  Future<List<DocumentSearchResult>> searchWithScores(
    List<double> queryEmbedding, {
    int topK = 5,
    String? filterDocId,
    Set<String>? filterDocIds,
    double minimumSimilarity = defaultMinimumSimilarity,
  }) async {
    await init();
    if (queryEmbedding.isEmpty || topK <= 0) return const [];
    if (filterDocIds != null && filterDocIds.isEmpty) return const [];

    final results = <DocumentSearchResult>[];

    for (var key in _embeddingsBox.keys) {
      final chunkMap = _chunksBox.get(key);
      if (chunkMap == null) continue;

      final chunk = DocumentChunk.fromJson(Map<String, dynamic>.from(chunkMap));
      if (!_matchesDocFilter(
        chunk.documentId,
        filterDocId: filterDocId,
        filterDocIds: filterDocIds,
      )) {
        continue;
      }

      final embedMap = _embeddingsBox.get(key);
      if (embedMap == null || !embedMap.containsKey('vector')) continue;

      final vector = List<double>.from(embedMap['vector']);
      final similarity = _cosineSimilarity(queryEmbedding, vector);

      if (similarity >= minimumSimilarity) {
        results.add(
          DocumentSearchResult(
            chunk,
            similarity,
            semanticScore: similarity,
          ),
        );
      }
    }

    if (results.isEmpty) return const [];

    // Sort descending by similarity
    results.sort((a, b) => b.similarity.compareTo(a.similarity));

    final cutoff = max(
      minimumSimilarity,
      semanticRelativeCutoffRatio * results.first.similarity,
    );
    final filtered = <DocumentSearchResult>[
      results.first,
      for (var i = 1; i < results.length; i++)
        if (results[i].similarity >= cutoff) results[i],
    ];

    return filtered.take(topK).toList(growable: false);
  }

  Future<List<DocumentSearchResult>> searchKeyword({
    required String queryText,
    int topK = 5,
    String? filterDocId,
    Set<String>? filterDocIds,
  }) async {
    await init();
    if (topK <= 0) return const [];
    if (filterDocIds != null && filterDocIds.isEmpty) return const [];
    final queryTerms = _terms(queryText);
    if (queryTerms.isEmpty) return const [];
    final chunks = _chunksBox.values
        .map((map) => DocumentChunk.fromJson(Map<String, dynamic>.from(map)))
        .where(
          (chunk) => _matchesDocFilter(
            chunk.documentId,
            filterDocId: filterDocId,
            filterDocIds: filterDocIds,
          ),
        )
        .toList(growable: false);
    if (chunks.isEmpty) return const [];
    final corpus = chunks.map((chunk) => _terms(chunk.content)).toList();
    final averageLength = corpus.fold<int>(
          0,
          (sum, terms) => sum + terms.length,
        ) /
        max(1, corpus.length);
    final results = <DocumentSearchResult>[];
    for (var index = 0; index < chunks.length; index++) {
      final score = _normalizedBm25(
        queryTerms: queryTerms,
        documentTerms: corpus[index],
        corpus: corpus,
        averageDocumentLength: averageLength,
      );
      if (score > 0) {
        results.add(
          DocumentSearchResult(
            chunks[index],
            score,
            keywordScore: score,
          ),
        );
      }
    }
    if (results.isEmpty) return const [];
    results.sort((left, right) => right.similarity.compareTo(left.similarity));
    final cutoff = keywordRelativeCutoffRatio * results.first.similarity;
    final filtered = <DocumentSearchResult>[
      results.first,
      for (var i = 1; i < results.length; i++)
        if (results[i].similarity >= cutoff) results[i],
    ];
    return filtered.take(topK).toList(growable: false);
  }

  Future<List<DocumentSearchResult>> searchHybrid({
    required String queryText,
    required List<double> queryEmbedding,
    int topK = 5,
    String? filterDocId,
    Set<String>? filterDocIds,
    @Deprecated('RRF uses rank positions instead of score weights.')
    double denseWeight = 0.6,
    double lambdaMmr = 0.75,
    double minimumSimilarity = defaultMinimumSimilarity,
  }) async {
    await init();
    if (queryText.trim().isEmpty || queryEmbedding.isEmpty || topK <= 0) {
      return const [];
    }
    if (filterDocIds != null && filterDocIds.isEmpty) return const [];
    if (denseWeight < 0 || denseWeight > 1) {
      throw ArgumentError.value(denseWeight, 'denseWeight', 'must be 0 to 1');
    }
    if (lambdaMmr < 0 || lambdaMmr > 1) {
      throw ArgumentError.value(lambdaMmr, 'lambdaMmr', 'must be 0 to 1');
    }

    // Keep every in-scope chunk in the candidate union so keyword-only,
    // semantic-only, and shared chunks all participate in RRF.
    final candidatesById = <String, _DocumentCandidate>{};
    for (final key in _chunksBox.keys) {
      final chunkMap = _chunksBox.get(key);
      if (chunkMap == null) continue;
      final chunk = DocumentChunk.fromJson(Map<String, dynamic>.from(chunkMap));
      if (!_matchesDocFilter(
        chunk.documentId,
        filterDocId: filterDocId,
        filterDocIds: filterDocIds,
      )) {
        continue;
      }

      List<double>? vector;
      final embeddingMap = _embeddingsBox.get(key);
      final rawVector = embeddingMap?['vector'];
      if (rawVector is List) {
        final parsed = rawVector
            .whereType<num>()
            .map((value) => value.toDouble())
            .toList(growable: false);
        if (parsed.length == queryEmbedding.length && parsed.isNotEmpty) {
          vector = parsed;
        }
      }
      candidatesById[chunk.id] = _DocumentCandidate(
        chunk: chunk,
        embedding: vector,
      );
    }
    if (candidatesById.isEmpty) return const [];

    final candidates = candidatesById.values.toList(growable: false);
    final queryTerms = _terms(queryText);
    final corpus = candidates
        .map((candidate) => _terms(candidate.chunk.content))
        .toList(growable: false);
    final averageLength = corpus.fold<int>(
          0,
          (sum, document) => sum + document.length,
        ) /
        max(1, corpus.length);

    final keywordRanking = <_DocumentCandidate>[];
    for (var index = 0; index < candidates.length; index++) {
      final candidate = candidates[index];
      candidate.terms = corpus[index];
      candidate.lexical = _normalizedBm25(
        queryTerms: queryTerms,
        documentTerms: corpus[index],
        corpus: corpus,
        averageDocumentLength: averageLength,
      );
      if (candidate.lexical > 0) keywordRanking.add(candidate);
    }
    keywordRanking.sort((left, right) {
      final byScore = right.lexical.compareTo(left.lexical);
      return byScore != 0 ? byScore : left.chunk.id.compareTo(right.chunk.id);
    });
    final filteredKeywordRanking = keywordRanking.isEmpty
        ? const <_DocumentCandidate>[]
        : <_DocumentCandidate>[
            keywordRanking.first,
            for (var i = 1; i < keywordRanking.length; i++)
              if (keywordRanking[i].lexical >=
                  keywordRelativeCutoffRatio * keywordRanking.first.lexical)
                keywordRanking[i],
          ];

    final semanticRanking = <_DocumentCandidate>[];
    for (final candidate in candidates) {
      final vector = candidate.embedding;
      if (vector == null) continue;
      candidate.dense = max(0.0, _cosineSimilarity(queryEmbedding, vector));
      if (candidate.dense >= minimumSimilarity) semanticRanking.add(candidate);
    }
    semanticRanking.sort((left, right) {
      final byScore = right.dense.compareTo(left.dense);
      return byScore != 0 ? byScore : left.chunk.id.compareTo(right.chunk.id);
    });
    final filteredSemanticRanking = semanticRanking.isEmpty
        ? const <_DocumentCandidate>[]
        : <_DocumentCandidate>[
            semanticRanking.first,
            for (var i = 1; i < semanticRanking.length; i++)
              if (semanticRanking[i].dense >=
                  max(
                    minimumSimilarity,
                    semanticRelativeCutoffRatio * semanticRanking.first.dense,
                  ))
                semanticRanking[i],
          ];

    // Applying relative cutoffs to each ranking before RRF keeps candidates
    // that pass either signal and prevents weak tail hits from inflating ranks
    // or entering MMR selection.
    final rrfScores = reciprocalRankFusion(
      [
        filteredKeywordRanking.map((candidate) => candidate.chunk.id).toList(),
        filteredSemanticRanking.map((candidate) => candidate.chunk.id).toList(),
      ],
      k: defaultRrfK,
    );

    var maxRelevance = 0.0;
    for (final candidate in candidates) {
      candidate.relevance = rrfScores[candidate.chunk.id] ?? 0.0;
      if (candidate.relevance > maxRelevance) {
        maxRelevance = candidate.relevance;
      }
    }

    final selected = <_DocumentCandidate>[];
    final remaining =
        candidates.where((candidate) => candidate.relevance > 0).toList();
    while (remaining.isNotEmpty && selected.length < topK) {
      remaining.sort((left, right) {
        final leftScore = _documentMmr(
          left,
          selected,
          lambdaMmr,
          maxRelevance,
        );
        final rightScore = _documentMmr(
          right,
          selected,
          lambdaMmr,
          maxRelevance,
        );
        final byScore = rightScore.compareTo(leftScore);
        return byScore != 0 ? byScore : left.chunk.id.compareTo(right.chunk.id);
      });
      selected.add(remaining.removeAt(0));
    }

    return selected
        .map(
          (candidate) => DocumentSearchResult(
            candidate.chunk,
            candidate.relevance,
            keywordScore: candidate.lexical,
            semanticScore: candidate.dense,
            fusedScore: candidate.relevance,
          ),
        )
        .toList(growable: false);
  }

  double _cosineSimilarity(List<double> a, List<double> b) {
    if (a.length != b.length) return 0.0;

    double dotProduct = 0.0;
    double normA = 0.0;
    double normB = 0.0;

    for (int i = 0; i < a.length; i++) {
      dotProduct += a[i] * b[i];
      normA += pow(a[i], 2);
      normB += pow(b[i], 2);
    }

    if (normA == 0.0 || normB == 0.0) return 0.0;
    return dotProduct / (sqrt(normA) * sqrt(normB));
  }

  double _documentMmr(
    _DocumentCandidate candidate,
    List<_DocumentCandidate> selected,
    double lambda,
    double maxRelevance,
  ) {
    // Normalize RRF scores (typically ~0.016-0.033 with k=60) onto [0, 1] so
    // the similarity penalty does not drown out relevance during MMR selection.
    final normalizedRelevance =
        maxRelevance > 0 ? candidate.relevance / maxRelevance : 0.0;
    if (selected.isEmpty) return normalizedRelevance;
    var maximumSimilarity = 0.0;
    for (final existing in selected) {
      final left = candidate.embedding;
      final right = existing.embedding;
      final similarity = left != null && right != null
          ? _cosineSimilarity(left, right).abs()
          : _jaccard(candidate.terms, existing.terms);
      maximumSimilarity = max(maximumSimilarity, similarity);
    }
    return (lambda * normalizedRelevance) - ((1 - lambda) * maximumSimilarity);
  }

  double _jaccard(List<String> left, List<String> right) {
    final a = left.toSet();
    final b = right.toSet();
    if (a.isEmpty && b.isEmpty) return 0;
    return a.intersection(b).length / a.union(b).length;
  }

  double _normalizedBm25({
    required List<String> queryTerms,
    required List<String> documentTerms,
    required List<List<String>> corpus,
    required double averageDocumentLength,
  }) =>
      Bm25Scorer.normalizedScore(
        queryTerms: queryTerms,
        documentTerms: documentTerms,
        corpus: corpus,
        averageDocumentLength: averageDocumentLength,
      );

  List<String> _terms(String text) => Bm25Scorer.tokenize(text);
}

class _DocumentCandidate {
  final DocumentChunk chunk;
  final List<double>? embedding;
  List<String> terms = const [];
  double relevance = 0;
  double dense = 0;
  double lexical = 0;

  _DocumentCandidate({
    required this.chunk,
    required this.embedding,
  });
}

class DocumentSearchResult {
  final DocumentChunk chunk;
  final double similarity;
  final double keywordScore;
  final double semanticScore;
  final double fusedScore;

  const DocumentSearchResult(
    this.chunk,
    this.similarity, {
    this.keywordScore = 0,
    this.semanticScore = 0,
    this.fusedScore = 0,
  });
}
