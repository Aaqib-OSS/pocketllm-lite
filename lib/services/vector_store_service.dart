import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:hive_ce/hive.dart';
import '../features/rag/domain/document.dart';
import 'bm25_scorer.dart';
import 'chunk_index.dart';
import 'document_connections_store.dart';
import 'local_memory_service.dart';
import 'reciprocal_rank_fusion.dart';

/// What an earlier chat was about. [title] is null once the chat is gone.
typedef ChatSummary = ({
  String chatId,
  String? title,
  String text,
  DateTime updatedAt,
});

class VectorStoreService {
  static const double defaultMinimumSimilarity = 0.15;
  static const double semanticRelativeCutoffRatio = 0.6;
  static const double keywordRelativeCutoffRatio = 0.35;
  static const String memoryDocumentIdPrefix = '__memory__:';

  static String memoryDocId(String memoryId) =>
      '$memoryDocumentIdPrefix$memoryId';

  static String memoryChunkId(String memoryId) => 'mem_chunk_$memoryId';

  static String _chatSummaryId(String chatId) => 'chat_summary_$chatId';

  static String chatSummaryDocId(String chatId) =>
      memoryDocId(_chatSummaryId(chatId));

  /// Removes the summary of a deleted chat from the index on disk, also when
  /// no search has opened it yet.
  static Future<void> forgetChatSummary(String chatId) async {
    if (!await Hive.boxExists('rag_documents')) return;
    final documents = await Hive.openBox<Map>('rag_documents');
    if (!documents.containsKey(chatSummaryDocId(chatId))) return;
    final chunkId = memoryChunkId(_chatSummaryId(chatId));
    await (await Hive.openBox<Map>('rag_embeddings')).delete(chunkId);
    await (await Hive.openBox<Map>('rag_chunks')).delete(chunkId);
    await documents.delete(chatSummaryDocId(chatId));
  }

  final DocumentConnectionsStore? _connectionsStore;
  late Box<Map> _embeddingsBox;
  late Box<Map> _documentsBox;
  late Box<Map> _chunksBox;
  late final ChunkIndex _index = ChunkIndex(_chunksBox, _embeddingsBox);
  Map<dynamic, ({Map raw, IngestedDocument document})> _documents = const {};
  bool _isInitialized = false;

  VectorStoreService({DocumentConnectionsStore? connectionsStore})
      : _connectionsStore = connectionsStore;

  DocumentConnectionsStore? get connectionsStore => _connectionsStore;

  Future<void> init() async {
    if (_isInitialized) return;
    _embeddingsBox = await Hive.openBox<Map>('rag_embeddings');
    _documentsBox = await Hive.openBox<Map>('rag_documents');
    _chunksBox = await Hive.openBox<Map>('rag_chunks');
    await _packStoredVectors();
    await _connectionsStore?.init();
    _isInitialized = true;
  }

  /// Earlier versions stored every number of a vector in 8 bytes. Runs once:
  /// afterwards no record has the old field.
  Future<void> _packStoredVectors() async {
    final packed = {
      for (final MapEntry(:key, :value) in _embeddingsBox.toMap().entries)
        if (value['vector'] is List) key: packEmbedding(value),
    };
    if (packed.isEmpty) return;
    try {
      await _embeddingsBox.putAll(packed);
    } on FileSystemException catch (error) {
      // The phone is full. The old form can still be read.
      debugPrint('Vectors not packed yet: ${error.message}');
    }
  }

  /// All stored documents. Each one is unpacked once, until it changes.
  Iterable<IngestedDocument> _allDocuments() {
    _documents = {
      for (final MapEntry(:key, value: raw) in _documentsBox.toMap().entries)
        key: identical(_documents[key]?.raw, raw)
            ? _documents[key]!
            : (
                raw: raw,
                document:
                    IngestedDocument.fromJson(Map<String, dynamic>.from(raw)),
              ),
    };
    return _documents.values.map((entry) => entry.document);
  }

  /// The ids of the stored chunks of a document.
  List<String> _chunkIdsOf(String docId) {
    // A memory is always one chunk with a known id.
    if (docId.startsWith(memoryDocumentIdPrefix)) {
      final id = memoryChunkId(docId.substring(memoryDocumentIdPrefix.length));
      return [if (_chunksBox.containsKey(id)) id];
    }
    return [
      for (final entry in _index.all)
        if (entry.chunk.documentId == docId) entry.chunk.id,
    ];
  }

  Map<String, Map> _embeddingRecords(
    IngestedDocument doc,
    List<DocumentChunk> chunks,
    List<List<double>> embeddings,
  ) =>
      {
        for (var i = 0; i < chunks.length; i++)
          chunks[i].id: packEmbedding({
            'vector': embeddings[i],
            if (doc.embeddingModelId != null)
              'embeddingModelId': doc.embeddingModelId,
            'schemaVersion': 2,
          }),
      };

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

    try {
      await _chunksBox.putAll({
        for (final chunk in chunks) chunk.id: chunk.toJson(),
      });
      if (embeddings != null) {
        await _embeddingsBox.putAll(_embeddingRecords(doc, chunks, embeddings));
      }
      // The document record is the commit marker and is written last.
      await _documentsBox.put(doc.id, doc.toJson());
    } catch (_) {
      final ids = [for (final chunk in chunks) chunk.id];
      await _chunksBox.deleteAll(ids);
      await _embeddingsBox.deleteAll(ids);
      rethrow;
    }
  }

  /// Atomically replaces a document's chunks and embeddings while preserving
  /// its document ID. Old chunks are deleted only after the new chunks and
  /// updated document record are persisted; on error, newly written chunks are
  /// rolled back and the previous index remains intact.
  Future<void> replaceDocument(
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

    final newIds = chunks.map((chunk) => chunk.id).toSet();
    final allOldChunkIds = _chunkIdsOf(doc.id);
    final oldChunkIds = allOldChunkIds
        .where((id) => !newIds.contains(id))
        .toList(growable: false);
    // A document can keep its chunk ids, so what is overwritten is put back
    // when something fails.
    final previousChunks = {
      for (final id in newIds)
        if (_chunksBox.get(id) case final Map raw) id: raw,
    };
    final previousEmbeddings = {
      for (final id in newIds)
        if (_embeddingsBox.get(id) case final Map raw) id: raw,
    };

    try {
      await _chunksBox.putAll({
        for (final chunk in chunks) chunk.id: chunk.toJson(),
      });
      if (embeddings != null) {
        await _embeddingsBox.putAll(_embeddingRecords(doc, chunks, embeddings));
      } else {
        await _embeddingsBox.deleteAll(newIds);
      }
      await _documentsBox.put(doc.id, doc.toJson());
    } catch (_) {
      await _chunksBox.deleteAll(newIds);
      await _embeddingsBox.deleteAll(newIds);
      await _chunksBox.putAll(previousChunks);
      await _embeddingsBox.putAll(previousEmbeddings);
      rethrow;
    }

    if (oldChunkIds.isNotEmpty) {
      await _chunksBox.deleteAll(oldChunkIds);
      await _embeddingsBox.deleteAll(oldChunkIds);
    }
    if (!doc.isMemory) {
      await _connectionsStore?.removeDocument(doc.id);
      if (allOldChunkIds.isNotEmpty) {
        await _connectionsStore?.removeChunks(allOldChunkIds);
      }
    }
  }

  /// Indexes or updates a local memory entry in the vector store under
  /// `sourceType: 'memory'`. Disabled, superseded, or sensitive memories are
  /// removed from the index.
  Future<void> upsertMemory(
    UserMemoryEntry memory, {
    List<double>? embedding,
    String? embeddingModelId,
  }) async {
    await init();
    if (!memory.enabled ||
        memory.supersededAt != null ||
        memory.sensitive ||
        memory.fact.trim().isEmpty) {
      await deleteMemory(memory.id);
      return;
    }

    final vector = (embedding != null && embedding.isNotEmpty)
        ? embedding
        : (memory.embedding != null && memory.embedding!.isNotEmpty
            ? memory.embedding
            : null);
    final resolvedModelId = embedding != null
        ? embeddingModelId
        : (embeddingModelId ?? memory.embeddingModelId);

    await _putMemoryRecord(
      memoryId: memory.id,
      text: memory.fact,
      type: memory.type.name,
      typeLabel: memory.type.displayName,
      subject: memory.subject,
      filename: 'Memory (${memory.type.displayName})',
      updatedAt: memory.updatedAt,
      vector: vector,
      embeddingModelId: resolvedModelId,
    );
  }

  /// Indexes the summary of a chat next to the memories.
  Future<void> upsertChatSummary(
    ChatSummary summary, {
    List<double>? embedding,
    String? embeddingModelId,
  }) async {
    await init();
    await _putMemoryRecord(
      memoryId: _chatSummaryId(summary.chatId),
      text: summary.text,
      type: DocumentChunk.chatSummaryType,
      typeLabel: 'Chat summary',
      subject: summary.title ?? '',
      filename: summary.title ?? '',
      updatedAt: summary.updatedAt,
      vector: embedding,
      embeddingModelId: embeddingModelId,
    );
  }

  Future<void> _putMemoryRecord({
    required String memoryId,
    required String text,
    required String type,
    required String typeLabel,
    required String subject,
    required String filename,
    required DateTime updatedAt,
    required List<double>? vector,
    required String? embeddingModelId,
  }) async {
    final docId = memoryDocId(memoryId);
    final doc = IngestedDocument(
      id: docId,
      title: typeLabel,
      filename: 'Memory',
      totalChunks: 1,
      sizeBytes: utf8.encode(text).length,
      ingestedAt: updatedAt,
      metadata: {
        'sourceType': DocumentChunk.sourceTypeMemory,
        'memoryId': memoryId,
        'memoryType': type,
        'memoryTypeLabel': typeLabel,
        'subject': subject,
        'retrievalMode': vector == null ? 'keyword' : 'hybrid',
        if (embeddingModelId != null) 'embeddingModelId': embeddingModelId,
        'schemaVersion': 2,
      },
    );
    final chunk = DocumentChunk(
      id: memoryChunkId(memoryId),
      documentId: docId,
      content: text,
      index: 0,
      metadata: {
        'sourceType': DocumentChunk.sourceTypeMemory,
        'memoryId': memoryId,
        'memoryType': type,
        'memoryTypeLabel': typeLabel,
        'subject': subject,
        'filename': filename,
        'updatedAt': updatedAt.toIso8601String(),
      },
    );
    await replaceDocument(
      doc,
      [chunk],
      vector == null ? null : [vector],
    );
  }

  Future<void> deleteMemory(String memoryId) async {
    await deleteDocument(memoryDocId(memoryId));
  }

  Future<bool> hasIndexedMemories() async {
    await init();
    return _allDocuments().any((doc) => doc.isMemory && !doc.isChatSummary);
  }

  Future<List<IngestedDocument>> getAllDocuments({
    bool includeMemories = false,
  }) async {
    await init();
    return _allDocuments()
        .where((doc) => includeMemories || !doc.isMemory)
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
    return [
      for (final entry in _index.all)
        if (entry.chunk.documentId == docId) entry.chunk,
    ]..sort((a, b) => a.index.compareTo(b.index));
  }

  /// The chunks of every document in order, by document id.
  Future<Map<String, List<DocumentChunk>>> getChunksByDocument() async {
    await init();
    final byDocument = <String, List<DocumentChunk>>{};
    for (final entry in _index.all) {
      (byDocument[entry.chunk.documentId] ??= []).add(entry.chunk);
    }
    for (final chunks in byDocument.values) {
      chunks.sort((a, b) => a.index.compareTo(b.index));
    }
    return byDocument;
  }

  Future<List<DocumentChunk>> getChunksByIds(Iterable<String> chunkIds) async {
    await init();
    final found = <DocumentChunk>[];
    for (final id in chunkIds) {
      final raw = _chunksBox.get(id);
      if (raw == null) continue;
      found.add(DocumentChunk.fromJson(Map<String, dynamic>.from(raw)));
    }
    return found;
  }

  /// A document's stored chunks in order, each with its embedding if it has one.
  Future<List<({Map<String, dynamic> chunk, List<double>? vector})>>
      exportChunks(String docId) async {
    await init();
    return [
      for (final chunk in await getChunksForDocument(docId))
        (
          chunk: chunk.toJson(),
          vector: unpackVector(_embeddingsBox.get(chunk.id)),
        ),
    ];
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
    final connections = _connectionsStore == null
        ? null
        : await _connectionsStore.exportArchive();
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
        // Archives keep plain numbers, so older versions can restore them.
        for (final entry in _embeddingsBox.toMap().entries)
          entry.key.toString(): {
            ...Map<String, dynamic>.from(entry.value)..remove(packedVectorKey),
            'vector': unpackVector(entry.value)?.toList() ?? const <double>[],
          },
      },
      if (connections != null) 'connections': connections,
    };
  }

  Future<void> restoreArchiveAtomically(
    Map<String, dynamic> archive, {
    bool resetConnectionsIfMissing = true,
  }) async {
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
    // The app was closed while it indexed a file: its text was saved, the file
    // itself was not. Without them the rest of the backup is fine.
    chunks
        .removeWhere((_, chunk) => !documentIds.contains(chunk['documentId']));
    embeddings.removeWhere((id, _) => !chunks.containsKey(id));
    for (final entry in chunks.entries) {
      final chunk = DocumentChunk.fromJson(entry.value);
      if (chunk.id != entry.key) {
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

    final rawConnections = archive['connections'];
    final connectionsMap = rawConnections is Map
        ? Map<String, dynamic>.from(rawConnections)
        : null;
    final previousConnections = _connectionsStore == null
        ? null
        : await _connectionsStore.exportArchive();

    final documentSnapshot = Map<dynamic, Map>.from(_documentsBox.toMap());
    final chunkSnapshot = Map<dynamic, Map>.from(_chunksBox.toMap());
    final embeddingSnapshot = Map<dynamic, Map>.from(_embeddingsBox.toMap());
    try {
      await _documentsBox.putAll(documents);
      await _chunksBox.putAll(chunks);
      await _embeddingsBox.putAll({
        for (final MapEntry(:key, :value) in embeddings.entries)
          key: packEmbedding(value),
      });
      if (_connectionsStore != null &&
          (connectionsMap != null || resetConnectionsIfMissing)) {
        await _connectionsStore.restoreArchive(connectionsMap);
      }
    } catch (error) {
      await _documentsBox.clear();
      await _documentsBox.putAll(documentSnapshot);
      await _chunksBox.clear();
      await _chunksBox.putAll(chunkSnapshot);
      await _embeddingsBox.clear();
      await _embeddingsBox.putAll(embeddingSnapshot);
      if (_connectionsStore != null && previousConnections != null) {
        await _connectionsStore.restoreArchive(previousConnections);
      }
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

    final chunkIdsToDelete = _chunkIdsOf(docId);

    await _chunksBox.deleteAll(chunkIdsToDelete);
    await _embeddingsBox.deleteAll(chunkIdsToDelete);
    await _connectionsStore?.removeDocument(docId);
    if (chunkIdsToDelete.isNotEmpty) {
      await _connectionsStore?.removeChunks(chunkIdsToDelete);
    }
  }

  /// Vectors indexed by another model (or without a recorded model when a
  /// specific model is active) are never compared.
  bool _isEmbeddingModelCompatible(String? expected, IndexedChunk entry) {
    if (expected == null || expected.isEmpty) return true;
    var stored = entry.embeddingModelId;
    if (stored == null) {
      final meta = _documentsBox.get(entry.chunk.documentId)?['metadata'];
      final onDocument = meta is Map ? meta['embeddingModelId'] : null;
      if (onDocument is String && onDocument.isNotEmpty) stored = onDocument;
    }
    return stored == expected;
  }

  bool _matchesFilter(
    DocumentChunk chunk, {
    String? filterDocId,
    Set<String>? filterDocIds,
    Set<String>? sourceTypes,
    bool allowMemoriesWithDocFilter = false,
  }) {
    if (sourceTypes != null && !sourceTypes.contains(chunk.sourceType)) {
      return false;
    }
    if (filterDocId != null && chunk.documentId != filterDocId) return false;
    if (filterDocIds != null) {
      if (chunk.isMemory && allowMemoriesWithDocFilter) {
        return true;
      }
      if (!filterDocIds.contains(chunk.documentId)) {
        return false;
      }
    }
    return true;
  }

  /// How well each of [entries] matches [queryText] by its words, 0 to 1.
  Future<List<double>> _keywordScores(
    String queryText,
    List<IndexedChunk> entries,
  ) async {
    await _index.readWords(entries);
    final terms = {
      for (final word in Bm25Scorer.tokenize(queryText)) _index.wordId(word),
    }.nonNulls.toList(growable: false);
    return Bm25Scorer.scoreAll(
      termCount: terms.length,
      documentLengths: [for (final entry in entries) entry.wordCount],
      frequency: (term, at) => entries[at].occurrencesOf(terms[term]),
    );
  }

  Future<List<DocumentChunk>> search(
    List<double> queryEmbedding, {
    int topK = 5,
    String? filterDocId,
    Set<String>? filterDocIds,
    Set<String>? sourceTypes,
    bool allowMemoriesWithDocFilter = false,
    double minimumSimilarity = 0.15,
    String? expectedEmbeddingModelId,
  }) async {
    final results = await searchWithScores(
      queryEmbedding,
      topK: topK,
      filterDocId: filterDocId,
      filterDocIds: filterDocIds,
      sourceTypes: sourceTypes,
      allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      minimumSimilarity: minimumSimilarity,
      expectedEmbeddingModelId: expectedEmbeddingModelId,
    );
    return results.map((result) => result.chunk).toList(growable: false);
  }

  Future<List<DocumentSearchResult>> searchWithScores(
    List<double> queryEmbedding, {
    int topK = 5,
    String? filterDocId,
    Set<String>? filterDocIds,
    Set<String>? sourceTypes,
    bool allowMemoriesWithDocFilter = false,
    double minimumSimilarity = defaultMinimumSimilarity,
    String? expectedEmbeddingModelId,
  }) async {
    await init();
    if (queryEmbedding.isEmpty || topK <= 0) return const [];
    if (filterDocIds != null &&
        filterDocIds.isEmpty &&
        !allowMemoriesWithDocFilter) {
      return const [];
    }

    final results = <DocumentSearchResult>[];
    final query = Float32List.fromList(queryEmbedding);
    final queryNorm = normOf(query);
    for (final entry in _index.all) {
      final vector = entry.vector;
      if (vector == null ||
          vector.length != query.length ||
          !_matchesFilter(
            entry.chunk,
            filterDocId: filterDocId,
            filterDocIds: filterDocIds,
            sourceTypes: sourceTypes,
            allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
          ) ||
          !_isEmbeddingModelCompatible(expectedEmbeddingModelId, entry)) {
        continue;
      }
      final similarity = cosineOf(query, queryNorm, vector, entry.norm);
      if (similarity >= minimumSimilarity) {
        results.add(
          DocumentSearchResult(
            entry.chunk,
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
    Set<String>? sourceTypes,
    bool allowMemoriesWithDocFilter = false,
  }) async {
    await init();
    if (topK <= 0) return const [];
    if (filterDocIds != null &&
        filterDocIds.isEmpty &&
        !allowMemoriesWithDocFilter) {
      return const [];
    }
    if (Bm25Scorer.tokenize(queryText).isEmpty) return const [];
    final entries = [
      for (final entry in _index.all)
        if (_matchesFilter(
          entry.chunk,
          filterDocId: filterDocId,
          filterDocIds: filterDocIds,
          sourceTypes: sourceTypes,
          allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
        ))
          entry,
    ];
    if (entries.isEmpty) return const [];
    final scores = await _keywordScores(queryText, entries);
    final results = <DocumentSearchResult>[
      for (var i = 0; i < entries.length; i++)
        if (scores[i] > 0)
          DocumentSearchResult(
            entries[i].chunk,
            scores[i],
            keywordScore: scores[i],
          ),
    ];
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
    Set<String>? sourceTypes,
    bool allowMemoriesWithDocFilter = false,
    @Deprecated('RRF uses rank positions instead of score weights.')
    double denseWeight = 0.6,
    double lambdaMmr = 0.75,
    double minimumSimilarity = defaultMinimumSimilarity,
    String? expectedEmbeddingModelId,
  }) async {
    await init();
    if (queryText.trim().isEmpty || queryEmbedding.isEmpty || topK <= 0) {
      return const [];
    }
    if (filterDocIds != null &&
        filterDocIds.isEmpty &&
        !allowMemoriesWithDocFilter) {
      return const [];
    }
    if (denseWeight < 0 || denseWeight > 1) {
      throw ArgumentError.value(denseWeight, 'denseWeight', 'must be 0 to 1');
    }
    if (lambdaMmr < 0 || lambdaMmr > 1) {
      throw ArgumentError.value(lambdaMmr, 'lambdaMmr', 'must be 0 to 1');
    }

    // Keep every in-scope chunk in the candidate union so keyword-only,
    // semantic-only, and shared chunks all participate in RRF.
    final query = Float32List.fromList(queryEmbedding);
    final queryNorm = normOf(query);
    final candidates = <_DocumentCandidate>[
      for (final entry in _index.all)
        if (_matchesFilter(
          entry.chunk,
          filterDocId: filterDocId,
          filterDocIds: filterDocIds,
          sourceTypes: sourceTypes,
          allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
        ))
          _DocumentCandidate(
            entry,
            comparable: entry.vector?.length == query.length &&
                _isEmbeddingModelCompatible(expectedEmbeddingModelId, entry),
          ),
    ];
    if (candidates.isEmpty) return const [];

    final lexical = await _keywordScores(
      queryText,
      [for (final candidate in candidates) candidate.entry],
    );
    final keywordRanking = <_DocumentCandidate>[];
    for (var index = 0; index < candidates.length; index++) {
      final candidate = candidates[index]..lexical = lexical[index];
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
      if (!candidate.comparable) continue;
      final entry = candidate.entry;
      candidate.dense =
          max(0.0, cosineOf(query, queryNorm, entry.vector!, entry.norm));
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
      var best = 0;
      var bestScore = double.negativeInfinity;
      for (var i = 0; i < remaining.length; i++) {
        final candidate = remaining[i];
        // Only the last pick is new; the others were compared before.
        if (selected.isNotEmpty) {
          candidate.closestPick =
              max(candidate.closestPick, candidate.likeness(selected.last));
        }
        // Normalize RRF scores (typically ~0.016-0.033 with k=60) onto [0, 1]
        // so the similarity penalty does not drown out relevance.
        final relevance = candidate.relevance / maxRelevance;
        final score = selected.isEmpty
            ? relevance
            : lambdaMmr * relevance - (1 - lambdaMmr) * candidate.closestPick;
        if (score > bestScore ||
            (score == bestScore &&
                candidate.chunk.id.compareTo(remaining[best].chunk.id) < 0)) {
          best = i;
          bestScore = score;
        }
      }
      selected.add(remaining.removeAt(best));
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
}

class _DocumentCandidate {
  _DocumentCandidate(this.entry, {required this.comparable});

  final IndexedChunk entry;

  /// Whether its vector may be compared with the one of the question.
  final bool comparable;
  double relevance = 0;
  double dense = 0;
  double lexical = 0;

  /// How much it looks like the most similar passage picked so far.
  double closestPick = 0;

  DocumentChunk get chunk => entry.chunk;

  double likeness(_DocumentCandidate other) => comparable && other.comparable
      ? cosineOf(
              entry.vector!, entry.norm, other.entry.vector!, other.entry.norm)
          .abs()
      : entry.wordOverlap(other.entry);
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
