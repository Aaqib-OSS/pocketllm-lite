import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/domain/background_task.dart';
import '../core/providers.dart';
import '../features/chat/domain/models/message_citation.dart';
import '../features/chat/presentation/providers/chat_provider.dart';
import '../features/rag/domain/document.dart';
import '../features/rag/domain/rag_models.dart';
import 'background_task_service.dart';
import 'document_connections_extractor.dart';
import 'local_runtime_router.dart';
import 'document_connections_graph.dart';
import 'document_connections_store.dart';
import 'document_ingestion_service.dart';
import 'embedding_service.dart';
import 'inference_service.dart';
import 'local_memory_service.dart';
import 'prompt_composer.dart';
import 'reciprocal_rank_fusion.dart';
import 'storage_service.dart';
import 'vector_store_service.dart';

typedef RagTextGenerator = Future<String> Function({
  required String systemPrompt,
  required String userPrompt,
  required String modelId,
  int maxTokens,
});

class EmbeddingError implements Exception {
  final String message;
  final Object? cause;
  const EmbeddingError(this.message, [this.cause]);

  @override
  String toString() => cause == null ? message : '$message: $cause';
}

class RetrievedDocumentContext {
  final List<DocumentSearchResult> results;
  final RagRetrievalMode mode;
  final RagSourceFilter sourceFilter;
  final String? rewrittenQuery;
  final String? hydePassage;
  final bool reranked;
  final List<ConnectionFact> connectionFacts;

  /// Non-null when semantic search could not run (missing or broken embedder)
  /// or ran under low memory, so the UI never fails or falls back silently.
  final String? notice;

  const RetrievedDocumentContext(
    this.results, {
    this.mode = RagRetrievalMode.hybrid,
    this.sourceFilter = RagSourceFilter.both,
    this.rewrittenQuery,
    this.hydePassage,
    this.reranked = false,
    this.connectionFacts = const [],
    this.notice,
  });

  bool get isEmpty => results.isEmpty && connectionFacts.isEmpty;

  String get promptContext {
    if (results.isEmpty && connectionFacts.isEmpty) return '';
    final hasMemories = results.any((result) => result.chunk.isMemory);
    final buffer = StringBuffer(
      hasMemories
          ? 'Use only the retrieved excerpts below for document-specific '
              'claims, and treat [Memory N] items as saved notes from earlier '
              'chats. Cite the numbered source label (for example [Source 1] '
              'or [Memory 1]) exactly. If the excerpts do not answer the '
              'question, say that the indexed documents do not contain the '
              'answer.\n'
          : 'Use only the retrieved excerpts below for document-specific '
              'claims. Cite the numbered source label (for example [Source 1]) '
              'exactly. If the excerpts do not answer the question, say that '
              'the indexed documents do not contain the answer.\n',
    );
    if (connectionFacts.isNotEmpty) {
      buffer.writeln('\nConnections between documents:');
      for (final fact in connectionFacts) {
        buffer.writeln('- ${fact.displayText}');
      }
    }
    for (var index = 0; index < results.length; index++) {
      final result = results[index];
      final chunk = result.chunk;
      if (chunk.isMemory) {
        final typeLabel = chunk.metadata['memoryTypeLabel'] as String?;
        final origin = chunk.isChatSummary
            ? '[Earlier chat: ${chunk.metadata['subject']}]'
            : typeLabel != null && typeLabel.isNotEmpty
                ? '[Memory: $typeLabel]'
                : '[Saved memory]';
        buffer.writeln('\n[Memory ${index + 1}] $origin\n${chunk.content}');
        continue;
      }
      final page = chunk.metadata['page'] as int?;
      final filename = chunk.metadata['filename'] as String? ?? 'document';
      final section = chunk.metadata['section'] as int?;
      final headingPath = chunk.headingPath;
      final rowRange = chunk.rowRange;
      final String citation;
      if (headingPath != null) {
        citation = page != null
            ? '[$filename, page $page, $headingPath]'
            : '[$filename, $headingPath]';
      } else if (rowRange != null) {
        citation = '[$filename, rows $rowRange]';
      } else if (page != null) {
        citation = '[$filename, page $page]';
      } else if (section != null) {
        citation = '[$filename, section $section]';
      } else {
        citation = '[$filename]';
      }
      buffer.writeln('\n[Source ${index + 1}] $citation\n${chunk.content}');
    }
    return buffer.toString().trim();
  }

  /// The passages given to the model, in the form stored with the reply.
  List<MessageCitation> get citations => [
        for (final result in results)
          MessageCitation(
            filename: result.chunk.isMemory && !result.chunk.isChatSummary
                ? 'Saved memory'
                : (result.chunk.metadata['filename'] as String? ?? 'document'),
            excerpt: result.chunk.content,
            documentId: result.chunk.documentId,
            chunkId: result.chunk.id,
            page: result.chunk.metadata['page'] as int?,
            section: result.chunk.metadata['section'] as int?,
            headingPath: result.chunk.headingPath,
            rowRange: result.chunk.rowRange,
            sourceType: result.chunk.sourceType,
            memoryType: result.chunk.isChatSummary
                ? MessageCitation.chatSummaryType
                : result.chunk.metadata['memoryTypeLabel'] as String?,
          ),
      ];

  /// Encoded citations plus any retrieval notice record for persistence in
  /// `ChatMessage.citations`.
  List<String> get encodedCitationsWithNotice => [
        for (final c in citations) c.encode(),
        if (notice != null && notice!.trim().isNotEmpty)
          MessageCitation.notice(notice!.trim()).encode(),
      ];

  List<Map<String, dynamic>> get diagnostics => results
      .map(
        (result) => {
          'chunkId': result.chunk.id,
          'documentId': result.chunk.documentId,
          'sourceType': result.chunk.sourceType,
          'page': result.chunk.metadata['page'],
          'section': result.chunk.metadata['section'],
          if (result.chunk.headingPath != null)
            'headingPath': result.chunk.headingPath,
          if (result.chunk.rowRange != null) 'rowRange': result.chunk.rowRange,
          'keywordScore': result.keywordScore,
          'semanticScore': result.semanticScore,
          'fusedScore': result.fusedScore,
          'selectedScore': result.similarity,
          'mode': mode.name,
          'sourceFilter': sourceFilter.name,
          if (rewrittenQuery != null) 'rewrittenQuery': rewrittenQuery,
          'hydeUsed': hydePassage != null,
          'reranked': reranked,
          if (connectionFacts.isNotEmpty)
            'connectionFactsCount': connectionFacts.length,
          if (notice != null) 'notice': notice,
        },
      )
      .toList(growable: false);
}

class RAGService {
  final DocumentIngestionService _ingestionService;
  final EmbeddingService _embeddingService;
  final VectorStoreService _vectorStore;
  final StorageService _storage;
  final BackgroundTaskService _tasks;
  final DocumentConnectionsStore? _connectionsStore;
  final DocumentConnectionsExtractor? _connectionsExtractor;
  final String? Function()? _selectedChatModelId;
  final Future<bool> Function(String modelId)? _isOnDeviceModel;
  final Future<void> Function(String modelId)? _loadChatModel;
  final List<ChatSummary> Function()? _chatSummaries;
  static const defaultLlmStepTimeout = Duration(seconds: 15);

  final RagTextGenerator? _textGenerator;
  final Duration _llmStepTimeout;
  final int _embeddingBatchSize;

  LocalMemoryService? _memoryService;
  MemoryChangeListener? _memoryListener;
  final Map<String, IndexingCancellationToken> _activeTokens = {};
  String? _lastEmbedderError;
  bool _connectionsRunAgain = false;
  bool _connectionsChecked = false;

  /// True while documents still need reading but no chat model is in memory.
  final ValueNotifier<bool> connectionsWaiting = ValueNotifier(false);

  RAGService(
    this._ingestionService,
    this._embeddingService,
    this._vectorStore,
    this._storage,
    this._tasks, {
    DocumentConnectionsStore? connectionsStore,
    DocumentConnectionsExtractor? connectionsExtractor,
    String? Function()? selectedChatModelId,
    Future<bool> Function(String modelId)? isOnDeviceModel,
    Future<void> Function(String modelId)? loadChatModel,
    RagTextGenerator? textGenerator,
    LocalMemoryService? memoryService,
    List<ChatSummary> Function()? chatSummaries,
    Duration llmStepTimeout = defaultLlmStepTimeout,
    int embeddingBatchSize = EmbeddingService.defaultBatchSize,
  })  : _connectionsStore = connectionsStore ?? _vectorStore.connectionsStore,
        _connectionsExtractor = connectionsExtractor,
        _selectedChatModelId = selectedChatModelId,
        _isOnDeviceModel = isOnDeviceModel,
        _loadChatModel = loadChatModel,
        _chatSummaries = chatSummaries,
        _textGenerator = textGenerator,
        _llmStepTimeout = llmStepTimeout,
        _embeddingBatchSize = embeddingBatchSize {
    if (memoryService != null) {
      attachMemorySync(memoryService);
    }
  }

  /// Most recent embedder runtime error (if any), surfaced on the Knowledge
  /// Base page so broken embedders are never silent.
  String? get lastEmbedderError => _lastEmbedderError;

  /// Subscribes to [memoryService] edits and deletions so memory chunks in the
  /// vector store stay in sync automatically.
  void attachMemorySync(LocalMemoryService memoryService) {
    detachMemorySync();
    _memoryService = memoryService;
    _memoryListener = (event) async {
      if (event.type == MemoryChangeType.delete) {
        await removeMemoryEntry(event.memoryId);
      } else if (event.entry != null &&
          searchOptions.sourceFilter.includesMemories) {
        await syncMemoryEntry(event.entry!);
      }
    };
    memoryService.addChangeListener(_memoryListener!);
  }

  void detachMemorySync() {
    final listener = _memoryListener;
    final service = _memoryService;
    if (listener != null && service != null) {
      service.removeChangeListener(listener);
    }
    _memoryListener = null;
  }

  RagRetrievalMode get retrievalMode => RagRetrievalMode.parse(
        _storage.getSetting(AppConstants.ragRetrievalModeKey) as String?,
      );

  String? get embeddingModelId => activeEmbeddingModelId(
        _storage.getSetting(AppConstants.ragEmbeddingModelKey) as String?,
      );

  RagSearchOptions get searchOptions => RagSearchOptions(
        queryRewriteEnabled: _storage.getSetting(
              AppConstants.ragQueryRewriteEnabledKey,
              defaultValue: false,
            ) ==
            true,
        hydeEnabled: _storage.getSetting(
              AppConstants.ragHydeEnabledKey,
              defaultValue: false,
            ) ==
            true,
        rerankingEnabled: _storage.getSetting(
              AppConstants.ragRerankingEnabledKey,
              defaultValue: false,
            ) ==
            true,
        connectionsEnabled: _storage.getSetting(
              AppConstants.ragConnectionsEnabledKey,
              defaultValue: false,
            ) ==
            true,
        sourceFilter: RagSourceFilter.parse(
          _storage.getSetting(AppConstants.ragSourceFilterKey) as String?,
        ),
      );

  Future<void> configureSearchOptions(RagSearchOptions options) async {
    final wasConnectionsEnabled = searchOptions.connectionsEnabled;
    await _storage.saveSetting(
      AppConstants.ragQueryRewriteEnabledKey,
      options.queryRewriteEnabled,
    );
    await _storage.saveSetting(
      AppConstants.ragHydeEnabledKey,
      options.hydeEnabled,
    );
    await _storage.saveSetting(
      AppConstants.ragRerankingEnabledKey,
      options.rerankingEnabled,
    );
    await _storage.saveSetting(
      AppConstants.ragConnectionsEnabledKey,
      options.connectionsEnabled,
    );
    await _storage.saveSetting(
      AppConstants.ragSourceFilterKey,
      options.sourceFilter.name,
    );
    // Memories are only indexed while they are searched. The next search that
    // includes them indexes them again.
    if (!options.sourceFilter.includesMemories) {
      await _vectorStore.init();
      for (final doc in await _vectorStore.getAllDocuments(
        includeMemories: true,
      )) {
        if (doc.isMemory) await _vectorStore.deleteDocument(doc.id);
      }
    }
    if (options.connectionsEnabled && !wasConnectionsEnabled) {
      scheduleConnectionsExtraction();
    }
  }

  Future<RagSetupStatus> getSetupStatus() async {
    final mode = retrievalMode;
    final rawModelId = embeddingModelId;
    final modelId =
        rawModelId ?? (mode.requiresEmbedding ? defaultEmbeddingModelId : null);
    var installed = false;
    if (modelId != null &&
        supportedEmbeddingModels.any((model) => model.id == modelId)) {
      installed = await _embeddingService.isModelInstalled(modelId);
    }
    return RagSetupStatus(
      mode: mode,
      embeddingModelId: modelId,
      embeddingModelInstalled: installed,
    );
  }

  Future<Set<String>> getInstalledEmbeddingModelIds() async {
    final installed = <String>{};
    for (final model in supportedEmbeddingModels) {
      if (await _embeddingService.isModelInstalled(model.id)) {
        installed.add(model.id);
      }
    }
    return installed;
  }

  Future<void> configure({
    required RagRetrievalMode mode,
    String? embeddingModelId,
  }) async {
    final resolvedModelId = mode.requiresEmbedding
        ? (embeddingModelId ?? this.embeddingModelId ?? defaultEmbeddingModelId)
        : embeddingModelId;
    if (mode.requiresEmbedding &&
        !supportedEmbeddingModels.any((model) => model.id == resolvedModelId)) {
      throw ArgumentError('Choose a compatible embedding model.');
    }
    _lastEmbedderError = null;
    await _storage.saveSetting(AppConstants.ragRetrievalModeKey, mode.name);
    if (resolvedModelId == null) {
      await _storage.deleteSetting(AppConstants.ragEmbeddingModelKey);
    } else {
      await _storage.saveSetting(
        AppConstants.ragEmbeddingModelKey,
        resolvedModelId,
      );
    }
  }

  Future<void> init() async {
    await _vectorStore.init();
    await _connectionsStore?.init();
  }

  /// Cancels an active document indexing, re-indexing, or connections task so
  /// no half-indexed chunks are written to the vector store.
  Future<void> cancelIndexingTask(String taskId) async {
    _activeTokens[taskId]?.cancel();
    await _connectionsExtractor?.cancelTask(taskId);
    if (_tasks.find(taskId) != null) {
      await _tasks.cancel(taskId);
    }
  }

  Future<int> getConnectionsCount() async {
    final store = _connectionsStore;
    if (store == null) return 0;
    await store.init();
    return store.edgeCount;
  }

  /// Reading whole documents with a remote model would send all of them away
  /// and could cost money, so only a model on this device finds connections.
  Future<bool> connectionsNeedOnDeviceModel() async {
    final check = _isOnDeviceModel;
    if (!searchOptions.connectionsEnabled || check == null) return false;
    final modelId = _selectedChatModelId?.call();
    return modelId == null || modelId.isEmpty || !await check(modelId);
  }

  Future<bool> isConnectionsFull() async {
    final store = _connectionsStore;
    if (store == null) return false;
    await store.init();
    return store.isFull;
  }

  void scheduleConnectionsExtraction({
    String? chatModelId,
    void Function()? onGraphChanged,
  }) {
    if (!searchOptions.connectionsEnabled || _connectionsExtractor == null) {
      return;
    }
    if (_connectionsExtractor.isRunning) {
      // The run in progress has its list already; go again for what is new.
      _connectionsRunAgain = true;
      return;
    }
    unawaited(() async {
      try {
        do {
          _connectionsRunAgain = false;
          await extractConnectionsNow(
            chatModelId: chatModelId,
            onGraphChanged: onGraphChanged,
          );
        } while (_connectionsRunAgain && searchOptions.connectionsEnabled);
      } catch (error) {
        debugPrint('Connections were not updated: $error');
      }
    }());
  }

  /// The model is in memory after a reply, so go on with what had to wait.
  void resumeConnectionsAfterReply() {
    if (_connectionsChecked && !connectionsWaiting.value) return;
    scheduleConnectionsExtraction();
  }

  Future<ConnectionsExtractionResult> extractConnectionsNow({
    String? chatModelId,
    IndexingCancellationToken? cancellationToken,
    void Function()? onGraphChanged,
  }) async {
    final extractor = _connectionsExtractor;
    if (extractor == null) {
      return const ConnectionsExtractionResult(
        processedChunks: 0,
        addedEdges: 0,
      );
    }
    final modelId = chatModelId ?? _selectedChatModelId?.call();
    if (modelId == null ||
        (_isOnDeviceModel != null && !await _isOnDeviceModel(modelId))) {
      _connectionsChecked = false;
      connectionsWaiting.value = false;
      return const ConnectionsExtractionResult(
        processedChunks: 0,
        addedEdges: 0,
      );
    }
    final docs = await _vectorStore.getAllDocuments();
    if (docs.isEmpty) {
      return const ConnectionsExtractionResult(
        processedChunks: 0,
        addedEdges: 0,
      );
    }
    final payload =
        <({IngestedDocument document, List<DocumentChunk> chunks})>[];
    final chunksByDocument = await _vectorStore.getChunksByDocument();
    for (final doc in docs) {
      final chunks = chunksByDocument[doc.id] ?? const [];
      if (chunks.isNotEmpty) {
        payload.add((document: doc, chunks: chunks));
      }
    }
    final result = await extractor.extractForDocuments(
      documents: payload,
      chatModelId: modelId,
      cancellationToken: cancellationToken,
      isChunkCurrent: (chunk) async {
        final stored = await _vectorStore.getChunksByIds([chunk.id]);
        return stored.isNotEmpty && stored.single.content == chunk.content;
      },
      onGraphChanged: onGraphChanged,
    );
    _connectionsChecked = true;
    connectionsWaiting.value = result.waitingForModel;
    return result;
  }

  Future<void> syncMemoryEntry(UserMemoryEntry memory) async {
    await _vectorStore.init();
    if (!memory.enabled ||
        memory.supersededAt != null ||
        memory.sensitive ||
        memory.fact.trim().isEmpty) {
      await _vectorStore.deleteMemory(memory.id);
      return;
    }

    final setup = await getSetupStatus();
    final activeModelId = setup.embeddingModelId;
    List<double>? vector;
    String? vectorModelId;

    if (memory.embedding != null &&
        memory.embedding!.isNotEmpty &&
        (activeModelId == null ||
            memory.embeddingModelId == null ||
            memory.embeddingModelId == activeModelId)) {
      vector = memory.embedding;
      vectorModelId = memory.embeddingModelId ?? activeModelId;
    }
    if (vector == null) {
      try {
        if (setup.mode.requiresEmbedding &&
            setup.ready &&
            activeModelId != null) {
          vector = await _embeddingService.generateEmbedding(
            memory.fact,
            activeModelId,
            purpose: EmbeddingPurpose.document,
          );
          vectorModelId = activeModelId;
        }
      } catch (_) {
        // Without a working embedder, store lexical-only so BM25 still finds it.
        vector = null;
        vectorModelId = null;
      }
    }
    await _vectorStore.upsertMemory(
      memory,
      embedding: vector,
      embeddingModelId: vectorModelId,
    );
  }

  Future<void> removeMemoryEntry(String memoryId) async {
    await _vectorStore.deleteMemory(memoryId);
  }

  /// Indexes all enabled local memories into the vector store and removes any
  /// stale memory entries that were deleted or disabled. Works with or without
  /// an installed embedding model (falling back to lexical indexing).
  Future<void> syncAllMemories([LocalMemoryService? memoryService]) async {
    await _vectorStore.init();
    final source = memoryService ?? _memoryService ?? LocalMemoryService();
    final active = source.getMemories(enabledOnly: true);
    final activeDocIds = <String>{
      for (final memory in active) VectorStoreService.memoryDocId(memory.id),
    };

    final indexedAll = await _vectorStore.getAllDocuments(
      includeMemories: true,
    );
    for (final doc in indexedAll) {
      if (doc.isMemory &&
          !doc.isChatSummary &&
          !activeDocIds.contains(doc.id)) {
        await _vectorStore.deleteDocument(doc.id);
      }
    }

    if (active.isEmpty) return;

    RagSetupStatus? setup;
    try {
      setup = await getSetupStatus();
    } catch (_) {
      setup = null;
    }
    final activeModelId = setup?.embeddingModelId;
    final canEmbed = setup != null &&
        setup.mode.requiresEmbedding &&
        setup.ready &&
        activeModelId != null;

    final needsEmbedding = <UserMemoryEntry>[];
    for (final memory in active) {
      final hasMatchingEmbedding = memory.embedding != null &&
          memory.embedding!.isNotEmpty &&
          (activeModelId == null ||
              memory.embeddingModelId == null ||
              memory.embeddingModelId == activeModelId);
      if (!hasMatchingEmbedding) {
        needsEmbedding.add(memory);
      }
    }

    final generatedById = <String, List<double>>{};
    if (canEmbed && needsEmbedding.isNotEmpty) {
      try {
        final vectors = await _embeddingService.generateEmbeddings(
          needsEmbedding.map((m) => m.fact).toList(growable: false),
          activeModelId,
          purpose: EmbeddingPurpose.document,
          batchSize: _embeddingBatchSize,
        );
        for (var i = 0; i < needsEmbedding.length; i++) {
          generatedById[needsEmbedding[i].id] = vectors[i];
        }
      } catch (_) {
        // Fall back to lexical indexing when the embedder is unavailable.
      }
    }

    for (final memory in active) {
      final generated = generatedById[memory.id];
      final hasMatching = memory.embedding != null &&
          memory.embedding!.isNotEmpty &&
          (activeModelId == null ||
              memory.embeddingModelId == null ||
              memory.embeddingModelId == activeModelId);
      final vector = generated ?? (hasMatching ? memory.embedding : null);
      final modelId = generated != null
          ? activeModelId
          : (hasMatching ? (memory.embeddingModelId ?? activeModelId) : null);
      await _vectorStore.upsertMemory(
        memory,
        embedding: vector,
        embeddingModelId: modelId,
      );
    }
  }

  /// Brings the indexed chat summaries in line with the stored ones. The open
  /// chat is left out, because its own summary is in the prompt already.
  Future<void> _syncChatSummaries(
    RagSetupStatus setup, {
    String? currentChatId,
  }) async {
    final summaries = _chatSummaries?.call();
    if (summaries == null) return;
    final indexed = {
      for (final doc in await _vectorStore.getAllDocuments(
        includeMemories: true,
      ))
        if (doc.isChatSummary) doc.id: doc,
    };
    final modelId = setup.mode.requiresEmbedding && setup.ready
        ? setup.embeddingModelId
        : null;
    final changed = <ChatSummary>[];
    for (final summary in summaries) {
      if (summary.title == null ||
          summary.chatId == currentChatId ||
          summary.text.trim().isEmpty) {
        continue;
      }
      final doc = indexed.remove(
        VectorStoreService.chatSummaryDocId(summary.chatId),
      );
      if (doc == null ||
          !doc.ingestedAt.isAtSameMomentAs(summary.updatedAt) ||
          doc.metadata['subject'] != summary.title ||
          (modelId != null && doc.embeddingModelId != modelId)) {
        changed.add(summary);
      }
    }
    for (final id in indexed.keys) {
      await _vectorStore.deleteDocument(id);
    }
    if (changed.isEmpty) return;

    List<List<double>>? vectors;
    if (modelId != null) {
      try {
        vectors = await _embeddingService.generateEmbeddings(
          [for (final summary in changed) summary.text],
          modelId,
          purpose: EmbeddingPurpose.document,
          batchSize: _embeddingBatchSize,
        );
      } catch (_) {
        // Keyword search still finds them.
      }
    }
    for (var i = 0; i < changed.length; i++) {
      await _vectorStore.upsertChatSummary(
        changed[i],
        embedding: vectors?[i],
        embeddingModelId: vectors == null ? null : modelId,
      );
    }
  }

  Future<IngestedDocument> ingestDocument(
    File file, {
    String? projectId,
    IndexingCancellationToken? cancellationToken,
  }) async {
    final setup = await getSetupStatus();
    if (!setup.ready) {
      throw const EmbeddingError(
        'Semantic indexing is not ready. Download the selected embedding '
        'model in Model Store, or switch the Knowledge Base to Keyword mode.',
      );
    }
    final task = await _tasks.create(
      type: BackgroundTaskType.documentIndex,
      title: 'Index ${file.uri.pathSegments.last}',
      phase: 'Validating document',
      source: file.path,
      metadata: {
        'retrievalMode': setup.mode.name,
        if (setup.embeddingModelId != null)
          'embeddingModelId': setup.embeddingModelId,
        if (projectId != null && projectId.isNotEmpty) 'projectId': projectId,
      },
    );
    final token = cancellationToken ?? IndexingCancellationToken();
    _activeTokens[task.id] = token;
    String? parsedDocId;
    try {
      token.throwIfCancelled();
      await _tasks.start(task.id, phase: 'Extracting pages and chunks');
      final result = await _ingestionService.ingestFile(
        file,
        isCancelled: () => token.isCancelled,
        onOcrProgress: (done, total) {
          if (token.isCancelled) return;
          unawaited(
            _tasks.report(
              task.id,
              phase: 'Reading scanned pages ($done/$total)',
              completedUnits: done,
              totalUnits: total,
              progress: total == 0 ? null : done / total,
            ),
          );
        },
      );
      token.throwIfCancelled();
      final parsed = result['document'] as IngestedDocument;
      parsedDocId = parsed.id;
      final rawChunks = result['chunks'] as List<DocumentChunk>;
      final doc = IngestedDocument(
        id: parsed.id,
        title: parsed.title,
        filename: parsed.filename,
        totalChunks: parsed.totalChunks,
        sizeBytes: parsed.sizeBytes,
        ingestedAt: parsed.ingestedAt,
        metadata: {
          ...parsed.metadata,
          'retrievalMode': setup.mode.name,
          if (setup.mode.requiresEmbedding && setup.embeddingModelId != null)
            'embeddingModelId': setup.embeddingModelId,
          if (projectId != null && projectId.isNotEmpty) 'projectId': projectId,
        },
      );
      final chunks = rawChunks
          .map(
            (chunk) => DocumentChunk(
              id: chunk.id,
              documentId: chunk.documentId,
              content: chunk.content,
              index: chunk.index,
              metadata: {
                ...chunk.metadata,
                'sourceType': DocumentChunk.sourceTypeDocument,
                'filename': doc.filename,
                'documentTitle': doc.title,
              },
            ),
          )
          .toList(growable: false);
      await _tasks.report(
        task.id,
        phase: setup.mode.requiresEmbedding
            ? 'Creating embeddings'
            : 'Building keyword index',
        completedUnits: 0,
        totalUnits: chunks.length,
      );
      List<List<double>>? embeddings;
      if (setup.mode.requiresEmbedding) {
        final modelId = setup.embeddingModelId!;
        embeddings = await _embeddingService.generateEmbeddings(
          chunks.map((chunk) => chunk.content).toList(growable: false),
          modelId,
          purpose: EmbeddingPurpose.document,
          batchSize: _embeddingBatchSize,
          cancellationToken: token,
          onProgress: (completed, total) {
            if (token.isCancelled) return;
            unawaited(
              _tasks.report(
                task.id,
                phase: 'Creating embeddings ($completed/$total)',
                completedUnits: completed,
                totalUnits: total,
                progress: total == 0 ? null : completed / total,
              ),
            );
          },
        );
        _lastEmbedderError = null;
      }
      token.throwIfCancelled();
      await _tasks.report(task.id, phase: 'Committing local index');
      await _vectorStore.storeDocument(doc, chunks, embeddings);
      await _tasks.complete(
        task.id,
        phase: 'Indexed ${chunks.length} chunks',
        metadata: {'documentId': doc.id, 'chunkCount': chunks.length},
      );
      if (searchOptions.connectionsEnabled) {
        scheduleConnectionsExtraction();
      }
      return doc;
    } on IndexingCancelledError {
      if (parsedDocId != null) {
        await _vectorStore.deleteDocument(parsedDocId);
      }
      await _tasks.cancel(task.id);
      rethrow;
    } catch (error) {
      if (setup.mode.requiresEmbedding) {
        _lastEmbedderError = _shortError(error);
      }
      await _tasks.fail(
        task.id,
        message: 'The document was not added.',
        action: retrievalMode.requiresEmbedding
            ? 'Check the embedding model, then retry the indexing task.'
            : 'Check that the file contains readable text, then retry.',
        details: error.toString(),
      );
      rethrow;
    } finally {
      _activeTokens.remove(task.id);
    }
  }

  /// Internal atomic re-index of one document. Computes all chunks and
  /// embeddings before committing via [_vectorStore.replaceDocument], so any
  /// cancellation or error leaves the previous document index intact.
  Future<IngestedDocument> _reindexSingleDocument(
    IngestedDocument existing,
    RagSetupStatus setup, {
    required IndexingCancellationToken token,
    void Function(int completed, int total, String phase)? onProgress,
  }) async {
    token.throwIfCancelled();
    late final IngestedDocument rebuiltDoc;
    late final List<DocumentChunk> rawChunks;

    final sourcePath = existing.sourcePath;
    if (sourcePath != null && await File(sourcePath).exists()) {
      final parsed = await _ingestionService.ingestFile(
        File(sourcePath),
        documentIdOverride: existing.id,
        isCancelled: () => token.isCancelled,
        onOcrProgress: (done, total) {
          if (token.isCancelled) return;
          onProgress?.call(done, total, 'Reading scanned pages ($done/$total)');
        },
      );
      final parsedDoc = parsed['document'] as IngestedDocument;
      rawChunks = parsed['chunks'] as List<DocumentChunk>;
      final nextMeta = Map<String, dynamic>.from(parsedDoc.metadata)
        ..['retrievalMode'] = setup.mode.name;
      if (existing.projectId != null) {
        nextMeta['projectId'] = existing.projectId;
      }
      if (setup.mode.requiresEmbedding && setup.embeddingModelId != null) {
        nextMeta['embeddingModelId'] = setup.embeddingModelId;
      } else {
        nextMeta.remove('embeddingModelId');
      }
      rebuiltDoc = parsedDoc.copyWith(metadata: nextMeta);
    } else {
      final storedChunks = await _vectorStore.getChunksForDocument(existing.id);
      if (storedChunks.isEmpty) {
        throw const DocumentParseError(
          'No stored text was found to re-index this document.',
        );
      }
      // The file is gone. Joining the stored chunks would lose PDF pages
      // and repeat the overlaps, so they stay as they are.
      rawChunks = storedChunks;
      final nextMeta = Map<String, dynamic>.from(existing.metadata)
        ..['sourceType'] = DocumentChunk.sourceTypeDocument
        ..['retrievalMode'] = setup.mode.name
        ..['schemaVersion'] = 2
        ..['chunkMetadataVersion'] =
            DocumentIngestionService.currentChunkMetadataVersion;
      if (setup.mode.requiresEmbedding && setup.embeddingModelId != null) {
        nextMeta['embeddingModelId'] = setup.embeddingModelId;
      } else {
        nextMeta.remove('embeddingModelId');
      }
      rebuiltDoc = existing.copyWith(
        totalChunks: rawChunks.length,
        ingestedAt: DateTime.now(),
        metadata: nextMeta,
      );
    }

    token.throwIfCancelled();
    final chunks = rawChunks
        .map(
          (chunk) => DocumentChunk(
            id: chunk.id,
            documentId: existing.id,
            content: chunk.content,
            index: chunk.index,
            metadata: {
              ...chunk.metadata,
              'sourceType': DocumentChunk.sourceTypeDocument,
              'filename': rebuiltDoc.filename,
              'documentTitle': rebuiltDoc.title,
            },
          ),
        )
        .toList(growable: false);

    List<List<double>>? embeddings;
    if (setup.mode.requiresEmbedding) {
      onProgress?.call(0, chunks.length, 'Creating embeddings');
      embeddings = await _embeddingService.generateEmbeddings(
        chunks.map((chunk) => chunk.content).toList(growable: false),
        setup.embeddingModelId!,
        purpose: EmbeddingPurpose.document,
        batchSize: _embeddingBatchSize,
        cancellationToken: token,
        onProgress: (completed, total) {
          if (token.isCancelled) return;
          onProgress?.call(
            completed,
            total,
            'Creating embeddings ($completed/$total)',
          );
        },
      );
      _lastEmbedderError = null;
    }

    token.throwIfCancelled();
    await _vectorStore.replaceDocument(rebuiltDoc, chunks, embeddings);
    return rebuiltDoc;
  }

  /// Idempotently re-indexes an existing document to refresh structure-aware
  /// chunk metadata (Markdown heading paths, CSV row ranges, OCR confidence)
  /// and embeddings without creating duplicate documents or losing project links.
  Future<IngestedDocument> reindexDocument(
    String docId, {
    IndexingCancellationToken? cancellationToken,
  }) async {
    final existing = await _vectorStore.getDocument(docId);
    if (existing == null || existing.isMemory) {
      throw StateError('Document $docId was not found.');
    }
    final setup = await getSetupStatus();
    if (!setup.ready) {
      throw const EmbeddingError(
        'Semantic indexing is not ready. Download the selected embedding '
        'model in Model Store, or switch the Knowledge Base to Keyword mode.',
      );
    }

    final task = await _tasks.create(
      type: BackgroundTaskType.documentIndex,
      title: 'Re-index ${existing.filename}',
      phase: 'Preparing document',
      source: existing.sourcePath ?? existing.id,
      metadata: {
        'documentId': existing.id,
        'reindex': true,
        'retrievalMode': setup.mode.name,
        if (setup.embeddingModelId != null)
          'embeddingModelId': setup.embeddingModelId,
      },
    );
    final token = cancellationToken ?? IndexingCancellationToken();
    _activeTokens[task.id] = token;

    try {
      token.throwIfCancelled();
      await _tasks.start(task.id, phase: 'Rebuilding chunks and metadata');
      final rebuiltDoc = await _reindexSingleDocument(
        existing,
        setup,
        token: token,
        onProgress: (done, total, phase) {
          if (token.isCancelled) return;
          unawaited(
            _tasks.report(
              task.id,
              phase: phase,
              completedUnits: done,
              totalUnits: total,
              progress: total == 0 ? null : done / total,
            ),
          );
        },
      );
      await _tasks.complete(
        task.id,
        phase: 'Re-indexed ${rebuiltDoc.totalChunks} chunks',
        metadata: {
          'documentId': rebuiltDoc.id,
          'chunkCount': rebuiltDoc.totalChunks,
        },
      );
      if (searchOptions.connectionsEnabled) {
        scheduleConnectionsExtraction();
      }
      return rebuiltDoc;
    } on IndexingCancelledError {
      await _tasks.cancel(task.id);
      rethrow;
    } catch (error) {
      if (setup.mode.requiresEmbedding) {
        _lastEmbedderError = _shortError(error);
      }
      await _tasks.fail(
        task.id,
        message: 'Re-indexing stopped.',
        action: 'Existing indexed chunks were kept. Retry when ready.',
        details: error.toString(),
      );
      rethrow;
    } finally {
      _activeTokens.remove(task.id);
    }
  }

  /// Idempotently re-indexes stored documents as one cancellable background
  /// task with progress. When [onlyOutdated] is true, documents already at the
  /// current chunk metadata version and active embedding model are skipped.
  ///
  /// Interrupting or cancelling leaves every document either completely old or
  /// completely new.
  Future<RagReindexSummary> reindexAllDocuments({
    bool onlyOutdated = false,
    IndexingCancellationToken? cancellationToken,
  }) async {
    final setup = await getSetupStatus();
    if (!setup.ready) {
      throw const EmbeddingError(
        'Semantic indexing is not ready. Download the selected embedding '
        'model in Model Store, or switch the Knowledge Base to Keyword mode.',
      );
    }
    final documents = await _vectorStore.getAllDocuments();
    final targets = <IngestedDocument>[];
    var skipped = 0;

    for (final doc in documents) {
      final needs = doc.needsReindexFor(
        requiresEmbedding: setup.mode.requiresEmbedding,
        activeEmbeddingModelId: setup.embeddingModelId,
      );
      if (onlyOutdated && !needs) {
        skipped++;
        continue;
      }
      targets.add(doc);
    }

    if (targets.isEmpty) {
      return RagReindexSummary(
        reindexedCount: 0,
        skippedCount: skipped,
      );
    }

    final task = await _tasks.create(
      type: BackgroundTaskType.documentIndex,
      title: 'Index again (${targets.length})',
      phase: 'Preparing ${targets.length} documents',
      metadata: {
        'batchReindex': true,
        'totalDocuments': targets.length,
        'retrievalMode': setup.mode.name,
        if (setup.embeddingModelId != null)
          'embeddingModelId': setup.embeddingModelId,
      },
    );
    final token = cancellationToken ?? IndexingCancellationToken();
    _activeTokens[task.id] = token;

    var reindexed = 0;
    var failed = 0;

    try {
      await _tasks.start(
        task.id,
        phase: 'Indexing 0/${targets.length} documents',
      );
      for (var i = 0; i < targets.length; i++) {
        token.throwIfCancelled();
        final doc = targets[i];
        await _tasks.report(
          task.id,
          phase: 'Indexing ${doc.title} (${i + 1}/${targets.length})',
          completedUnits: i,
          totalUnits: targets.length,
          progress: i / targets.length,
        );
        try {
          await _reindexSingleDocument(
            doc,
            setup,
            token: token,
            onProgress: (done, total, phase) {
              if (token.isCancelled || total <= 0) return;
              final fractional = (i + (done / total)) / targets.length;
              unawaited(
                _tasks.report(
                  task.id,
                  phase: '${doc.title}: $phase',
                  completedUnits: i,
                  totalUnits: targets.length,
                  progress: fractional.clamp(0.0, 1.0),
                ),
              );
            },
          );
          reindexed++;
        } on IndexingCancelledError {
          rethrow;
        } catch (error) {
          if (setup.mode.requiresEmbedding) {
            _lastEmbedderError = _shortError(error);
          }
          failed++;
        }
      }
      await _tasks.complete(
        task.id,
        phase: failed == 0
            ? 'Indexed $reindexed of ${targets.length} documents'
            : 'Indexed $reindexed documents ($failed failed)',
        metadata: {
          'reindexedCount': reindexed,
          'failedCount': failed,
        },
      );
      if (reindexed > 0 && searchOptions.connectionsEnabled) {
        scheduleConnectionsExtraction();
      }
      return RagReindexSummary(
        reindexedCount: reindexed,
        skippedCount: skipped,
        failedCount: failed,
      );
    } on IndexingCancelledError {
      await _tasks.cancel(task.id);
      rethrow;
    } catch (error) {
      await _tasks.fail(
        task.id,
        message: 'Re-indexing stopped.',
        action:
            'Completed documents kept their new index; others kept the old one.',
        details: error.toString(),
      );
      rethrow;
    } finally {
      _activeTokens.remove(task.id);
    }
  }

  Future<List<IngestedDocument>> getDocuments() async {
    return await _vectorStore.getAllDocuments();
  }

  Future<void> deleteDocument(String docId) async {
    await _vectorStore.deleteDocument(docId);
  }

  Future<void> setDocumentProjectId(String docId, String? projectId) async {
    await _vectorStore.setDocumentProjectId(docId, projectId);
  }

  Future<RetrievedDocumentContext> retrieveContext(
    String query, {
    int topK = 3,
    String? projectId,
    Set<String>? filterDocIds,
    String? chatModelId,
    RagSearchOptions? optionsOverride,
    RagSourceFilter? sourceFilterOverride,
    String? currentChatId,
  }) async {
    final baseOptions = optionsOverride ?? searchOptions;
    final effectiveFilter = sourceFilterOverride ?? baseOptions.sourceFilter;
    final effectiveOptions = baseOptions.copyWith(
      sourceFilter: effectiveFilter,
    );

    final setup = await getSetupStatus();
    String? retrievalNotice;
    var effectiveMode = setup.mode;

    if (setup.mode.requiresEmbedding && !setup.ready) {
      effectiveMode = RagRetrievalMode.keyword;
      final modelName = embeddingModelById(setup.embeddingModelId)?.name ??
          setup.embeddingModelId ??
          'selected embedding model';
      retrievalNotice =
          'Embedding model ($modelName) is not installed; answered using '
          'keyword search.';
    }

    if (effectiveFilter.includesMemories && _memoryService != null) {
      final hasLocalMemories =
          _memoryService!.getMemories(enabledOnly: true).isNotEmpty;
      if (hasLocalMemories && !(await _vectorStore.hasIndexedMemories())) {
        await syncAllMemories(_memoryService);
      }
    }
    if (effectiveFilter.includesMemories) {
      await _syncChatSummaries(setup, currentChatId: currentChatId);
    }

    Set<String>? effectiveDocIds = filterDocIds;
    var allowMemoriesWithDocFilter = false;
    if (projectId != null && projectId.isNotEmpty) {
      final projectDocs = await _vectorStore.getDocumentsForProject(projectId);
      final scoped = <String>{
        for (final doc in projectDocs) doc.id,
        ...?filterDocIds,
      };
      effectiveDocIds = scoped;
      allowMemoriesWithDocFilter = effectiveFilter.includesMemories;
      if (effectiveDocIds.isEmpty && !allowMemoriesWithDocFilter) {
        return RetrievedDocumentContext(
          const [],
          mode: effectiveMode,
          sourceFilter: effectiveFilter,
          notice: retrievalNotice,
        );
      }
    }

    final sourceTypes = effectiveFilter == RagSourceFilter.both
        ? null
        : effectiveFilter.sourceTypes;

    final canCallModel = _textGenerator != null &&
        chatModelId != null &&
        chatModelId.trim().isNotEmpty;

    final rewriteActive = effectiveOptions.queryRewriteEnabled && canCallModel;
    final hydeActive = effectiveOptions.hydeEnabled &&
        canCallModel &&
        !asksForExactValue(query);
    final rerankActive = effectiveOptions.rerankingEnabled && canCallModel;

    if (rewriteActive || hydeActive || rerankActive) {
      // The steps below only use a model that is in memory already. The reply
      // needs the same one right after, so load it now.
      try {
        await _loadChatModel?.call(chatModelId);
      } catch (_) {
        // The reply reports why the model did not load.
      }
    }

    void recordNotice(String? next) {
      if (next == null || next.trim().isEmpty) return;
      retrievalNotice ??= next.trim();
    }

    // Fast path when optional LLM stages are OFF.
    if (!rewriteActive && !hydeActive && !rerankActive) {
      final searchOutcome = await _searchOnceWithFallback(
        queryText: query,
        mode: effectiveMode,
        embeddingModelId: setup.embeddingModelId,
        topK: topK,
        filterDocIds: effectiveDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      );
      recordNotice(searchOutcome.notice);
      recordNotice(_embeddingService.takeMemoryNotice());
      final resolvedMode = searchOutcome.fellBackToKeyword
          ? RagRetrievalMode.keyword
          : effectiveMode;

      var results = searchOutcome.results;
      var connectionFacts = const <ConnectionFact>[];
      if (effectiveOptions.connectionsEnabled && _connectionsStore != null) {
        final expanded = await _applyConnections(
          question: query,
          baseResults: results,
          topK: topK,
          allowedDocumentIds: effectiveDocIds,
          sourceTypes: sourceTypes,
        );
        results = expanded.results;
        connectionFacts = expanded.facts;
      }

      return RetrievedDocumentContext(
        await _withNamedPage(
          query,
          results,
          topK: topK,
          allowedDocumentIds: effectiveDocIds,
          sourceFilter: effectiveFilter,
        ),
        mode: resolvedMode,
        sourceFilter: effectiveFilter,
        connectionFacts: connectionFacts,
        notice: retrievalNotice,
      );
    }

    String? rewrittenQuery;
    if (rewriteActive) {
      rewrittenQuery = await _rewriteQuery(query, chatModelId);
    }
    String? hydePassage;
    if (hydeActive) {
      hydePassage = await _generateHydePassage(query, chatModelId);
    }

    final candidateTopK =
        rerankActive ? max(topK * 3, topK + 4).clamp(topK, 12) : topK;

    var fellBackToKeyword = false;
    final List<DocumentSearchResult> candidates;
    if (rewrittenQuery == null && hydePassage == null) {
      final outcome = await _searchOnceWithFallback(
        queryText: query,
        mode: effectiveMode,
        embeddingModelId: setup.embeddingModelId,
        topK: candidateTopK,
        filterDocIds: effectiveDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      );
      recordNotice(outcome.notice);
      fellBackToKeyword = outcome.fellBackToKeyword;
      candidates = outcome.results;
    } else {
      final resultLists = <List<DocumentSearchResult>>[];
      if (rewrittenQuery != null) {
        final outcome = await _searchOnceWithFallback(
          queryText: rewrittenQuery,
          mode: effectiveMode,
          embeddingModelId: setup.embeddingModelId,
          topK: candidateTopK,
          filterDocIds: effectiveDocIds,
          sourceTypes: sourceTypes,
          allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
        );
        recordNotice(outcome.notice);
        fellBackToKeyword = outcome.fellBackToKeyword;
        resultLists.add(outcome.results);
      }
      if (hydePassage != null) {
        final outcome = await _searchForHydeWithFallback(
          hydePassage: hydePassage,
          mode: fellBackToKeyword ? RagRetrievalMode.keyword : effectiveMode,
          embeddingModelId: setup.embeddingModelId,
          topK: candidateTopK,
          filterDocIds: effectiveDocIds,
          sourceTypes: sourceTypes,
          allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
        );
        recordNotice(outcome.notice);
        fellBackToKeyword = fellBackToKeyword || outcome.fellBackToKeyword;
        resultLists.add(outcome.results);
      }
      // Keep the original query in fusion so exact rare terms are never lost.
      if (rewrittenQuery != query) {
        final outcome = await _searchOnceWithFallback(
          queryText: query,
          mode: fellBackToKeyword ? RagRetrievalMode.keyword : effectiveMode,
          embeddingModelId: setup.embeddingModelId,
          topK: candidateTopK,
          filterDocIds: effectiveDocIds,
          sourceTypes: sourceTypes,
          allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
        );
        recordNotice(outcome.notice);
        fellBackToKeyword = fellBackToKeyword || outcome.fellBackToKeyword;
        resultLists.add(outcome.results);
      }
      candidates = _fuseCandidateLists(resultLists, topK: candidateTopK);
    }

    recordNotice(_embeddingService.takeMemoryNotice());

    var mergedCandidates = candidates;
    var connectionFacts = const <ConnectionFact>[];
    if (effectiveOptions.connectionsEnabled && _connectionsStore != null) {
      final expanded = await _applyConnections(
        question: query,
        baseResults: candidates,
        topK: candidateTopK,
        allowedDocumentIds: effectiveDocIds,
        sourceTypes: sourceTypes,
      );
      mergedCandidates = expanded.results;
      connectionFacts = expanded.facts;
    }

    var finalResults = mergedCandidates;
    var didRerank = false;
    if (rerankActive && mergedCandidates.length > 1) {
      final reranked = await _rerankListwise(
        query: query,
        candidates: mergedCandidates,
        chatModelId: chatModelId,
      );
      if (reranked != null) {
        // Small models rank unreliably, so their order is weighed against the
        // search order instead of replacing it. They decide a draw.
        final scores = reciprocalRankFusion([
          for (final list in [mergedCandidates, reranked])
            [for (final result in list) result.chunk.id],
        ]);
        final place = {
          for (final (index, result) in reranked.indexed)
            result.chunk.id: index,
        };
        finalResults = [...reranked]..sort((left, right) {
            final byScore = scores[right.chunk.id]!.compareTo(
              scores[left.chunk.id]!,
            );
            return byScore != 0
                ? byScore
                : place[left.chunk.id]!.compareTo(place[right.chunk.id]!);
          });
        didRerank = true;
      }
    }

    return RetrievedDocumentContext(
      await _withNamedPage(
        query,
        finalResults.take(topK).toList(growable: false),
        topK: topK,
        allowedDocumentIds: effectiveDocIds,
        sourceFilter: effectiveFilter,
      ),
      mode: fellBackToKeyword ? RagRetrievalMode.keyword : effectiveMode,
      sourceFilter: effectiveFilter,
      rewrittenQuery: rewrittenQuery,
      hydePassage: hydePassage,
      reranked: didRerank,
      connectionFacts: connectionFacts,
      notice: retrievalNotice,
    );
  }

  static final RegExp _namedPagePattern = RegExp(
    r'(?:\bpage|\bp[áa]gina|पृष्ठ|पेज)\s*(\d{1,4})(?!\d)|(\d{1,4})\s*(?:页|頁|ページ|페이지|쪽)',
    caseSensitive: false,
  );

  /// The page a question names, in the app's languages: "page 2", "página 2",
  /// "पृष्ठ 2", "第2页", "2ページ", "2페이지".
  static int? namedPage(String question) {
    final match = _namedPagePattern.firstMatch(question);
    return int.tryParse(match?.group(1) ?? match?.group(2) ?? '');
  }

  /// Puts the page a question names first. A search compares words, so it
  /// cannot find "page 2" by itself. With several documents, the page comes
  /// from the ones the search found, or else from the newest that has it.
  Future<List<DocumentSearchResult>> _withNamedPage(
    String query,
    List<DocumentSearchResult> results, {
    required int topK,
    required Set<String>? allowedDocumentIds,
    required RagSourceFilter sourceFilter,
  }) async {
    final page = namedPage(query);
    if (page == null || sourceFilter == RagSourceFilter.memories) {
      return results;
    }
    final byDocument = <IngestedDocument, List<DocumentChunk>>{};
    final chunksByDocument = await _vectorStore.getChunksByDocument();
    for (final document in await _vectorStore.getAllDocuments()) {
      if (allowedDocumentIds != null &&
          !allowedDocumentIds.contains(document.id)) {
        continue;
      }
      final chunks = chunksByDocument[document.id] ?? const [];
      final onPage = [
        for (final chunk in chunks)
          if (!chunk.isMemory && chunk.metadata['page'] == page) chunk,
      ];
      if (onPage.isNotEmpty) byDocument[document] = onPage;
    }
    if (byDocument.isEmpty) return results;

    final found = {for (final result in results) result.chunk.documentId};
    var documents =
        byDocument.keys.where((document) => found.contains(document.id));
    if (documents.isEmpty) {
      documents = [
        byDocument.keys.reduce(
          (a, b) => b.ingestedAt.isAfter(a.ingestedAt) ? b : a,
        ),
      ];
    }
    final scored = {for (final result in results) result.chunk.id: result};
    final onPage = [
      for (final document in documents) ...byDocument[document]!,
    ];
    return [
      // On a long page, what the search found there comes first.
      for (final chunk in onPage)
        if (scored[chunk.id] case final result?) result,
      for (final chunk in onPage)
        if (!scored.containsKey(chunk.id)) DocumentSearchResult(chunk, 1),
      for (final result in results)
        if (!onPage.any((chunk) => chunk.id == result.chunk.id)) result,
    ].take(topK).toList(growable: false);
  }

  Future<({List<DocumentSearchResult> results, List<ConnectionFact> facts})>
      _applyConnections({
    required String question,
    required List<DocumentSearchResult> baseResults,
    required int topK,
    required Set<String>? allowedDocumentIds,
    required Set<String>? sourceTypes,
  }) async {
    final store = _connectionsStore;
    if (store == null) {
      return (results: baseResults, facts: const <ConnectionFact>[]);
    }
    if (sourceTypes != null &&
        !sourceTypes.contains(DocumentChunk.sourceTypeDocument)) {
      return (results: baseResults, facts: const <ConnectionFact>[]);
    }

    final graphResult = await store.query(
      question: question,
      topHits: baseResults.map((r) => r.chunk).toList(growable: false),
      allowedDocumentIds: allowedDocumentIds,
    );
    if (graphResult.isEmpty) {
      return (results: baseResults, facts: const <ConnectionFact>[]);
    }

    final chunks = await _vectorStore.getChunksByIds(
      graphResult.supportingChunkIds,
    );
    final graphCandidates = <DocumentSearchResult>[];
    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      if (allowedDocumentIds != null &&
          !allowedDocumentIds.contains(chunk.documentId)) {
        continue;
      }
      if (sourceTypes != null && !sourceTypes.contains(chunk.sourceType)) {
        continue;
      }
      // Ranked descending in priority order (new-document bridge chunks first).
      graphCandidates.add(
        DocumentSearchResult(chunk, 1.0 / (i + 1)),
      );
    }

    if (graphCandidates.isEmpty) {
      return (results: baseResults, facts: graphResult.facts);
    }
    if (baseResults.isEmpty) {
      return (
        results: graphCandidates.take(topK).toList(growable: false),
        facts: graphResult.facts,
      );
    }

    final fused = _fuseCandidateLists(
      [baseResults, graphCandidates],
      topK: topK,
    );
    return (results: fused, facts: graphResult.facts);
  }

  Future<
      ({
        List<DocumentSearchResult> results,
        bool fellBackToKeyword,
        String? notice,
      })> _searchOnceWithFallback({
    required String queryText,
    required RagRetrievalMode mode,
    required String? embeddingModelId,
    required int topK,
    required Set<String>? filterDocIds,
    required Set<String>? sourceTypes,
    required bool allowMemoriesWithDocFilter,
  }) async {
    if (mode == RagRetrievalMode.keyword || embeddingModelId == null) {
      final keyword = await _vectorStore.searchKeyword(
        queryText: queryText,
        topK: topK,
        filterDocIds: filterDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      );
      return (results: keyword, fellBackToKeyword: false, notice: null);
    }
    try {
      final results = await _searchOnce(
        queryText: queryText,
        mode: mode,
        embeddingModelId: embeddingModelId,
        topK: topK,
        filterDocIds: filterDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      );
      _lastEmbedderError = null;
      return (results: results, fellBackToKeyword: false, notice: null);
    } catch (error) {
      final short = _shortError(error);
      _lastEmbedderError = short;
      final keyword = await _vectorStore.searchKeyword(
        queryText: queryText,
        topK: topK,
        filterDocIds: filterDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      );
      return (
        results: keyword,
        fellBackToKeyword: true,
        notice:
            'Embedding model failed ($short); answered using keyword search.',
      );
    }
  }

  Future<
      ({
        List<DocumentSearchResult> results,
        bool fellBackToKeyword,
        String? notice,
      })> _searchForHydeWithFallback({
    required String hydePassage,
    required RagRetrievalMode mode,
    required String? embeddingModelId,
    required int topK,
    required Set<String>? filterDocIds,
    required Set<String>? sourceTypes,
    required bool allowMemoriesWithDocFilter,
  }) async {
    if (mode == RagRetrievalMode.keyword || embeddingModelId == null) {
      final keyword = await _vectorStore.searchKeyword(
        queryText: hydePassage,
        topK: topK,
        filterDocIds: filterDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      );
      return (results: keyword, fellBackToKeyword: false, notice: null);
    }
    try {
      final results = await _searchForHyde(
        hydePassage: hydePassage,
        mode: mode,
        embeddingModelId: embeddingModelId,
        topK: topK,
        filterDocIds: filterDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      );
      _lastEmbedderError = null;
      return (results: results, fellBackToKeyword: false, notice: null);
    } catch (error) {
      final short = _shortError(error);
      _lastEmbedderError = short;
      final keyword = await _vectorStore.searchKeyword(
        queryText: hydePassage,
        topK: topK,
        filterDocIds: filterDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      );
      return (
        results: keyword,
        fellBackToKeyword: true,
        notice:
            'Embedding model failed ($short); answered using keyword search.',
      );
    }
  }

  Future<List<DocumentSearchResult>> _searchOnce({
    required String queryText,
    required RagRetrievalMode mode,
    required String? embeddingModelId,
    required int topK,
    required Set<String>? filterDocIds,
    required Set<String>? sourceTypes,
    required bool allowMemoriesWithDocFilter,
  }) async {
    if (mode == RagRetrievalMode.keyword) {
      return _vectorStore.searchKeyword(
        queryText: queryText,
        topK: topK,
        filterDocIds: filterDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      );
    }
    final embedding = await _embeddingService.generateEmbedding(
      queryText,
      embeddingModelId!,
      purpose: EmbeddingPurpose.query,
    );
    if (mode == RagRetrievalMode.semantic) {
      final semantic = await _vectorStore.searchWithScores(
        embedding,
        topK: topK,
        filterDocIds: filterDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
        expectedEmbeddingModelId: embeddingModelId,
      );

      final supplementalLists = <List<DocumentSearchResult>>[
        if (semantic.isNotEmpty) semantic,
      ];

      // Documents indexed with another embedding model are never compared by
      // vector; until re-indexed, they are still found by keywords.
      final allDocs = await _vectorStore.getAllDocuments();
      final mismatchedDocIds = <String>{
        for (final doc in allDocs)
          if (doc.needsModelReindex(embeddingModelId) &&
              (filterDocIds == null || filterDocIds.contains(doc.id)))
            doc.id,
      };
      if (mismatchedDocIds.isNotEmpty &&
          (sourceTypes == null ||
              sourceTypes.contains(DocumentChunk.sourceTypeDocument))) {
        final lexicalMismatched = await _vectorStore.searchKeyword(
          queryText: queryText,
          topK: topK,
          filterDocIds: mismatchedDocIds,
          sourceTypes: const {DocumentChunk.sourceTypeDocument},
          allowMemoriesWithDocFilter: false,
        );
        if (lexicalMismatched.isNotEmpty) {
          supplementalLists.add(lexicalMismatched);
        }
      }

      // Lexical fallback for memory entries that were stored without an embedder
      // or under a different embedding model.
      if (sourceTypes == null ||
          sourceTypes.contains(DocumentChunk.sourceTypeMemory)) {
        final lexicalMemories = await _vectorStore.searchKeyword(
          queryText: queryText,
          topK: topK,
          filterDocIds: filterDocIds,
          sourceTypes: const {DocumentChunk.sourceTypeMemory},
          allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
        );
        if (lexicalMemories.isNotEmpty) {
          final seen = semantic.map((r) => r.chunk.id).toSet();
          final missing = lexicalMemories
              .where((r) => !seen.contains(r.chunk.id))
              .toList(growable: false);
          if (missing.isNotEmpty) {
            supplementalLists.add(missing);
          }
        }
      }

      if (supplementalLists.isEmpty) return const [];
      if (supplementalLists.length == 1) return supplementalLists.first;
      return _fuseCandidateLists(supplementalLists, topK: topK);
    }
    return _vectorStore.searchHybrid(
      queryText: queryText,
      queryEmbedding: embedding,
      topK: topK,
      filterDocIds: filterDocIds,
      sourceTypes: sourceTypes,
      allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      expectedEmbeddingModelId: embeddingModelId,
    );
  }

  Future<List<DocumentSearchResult>> _searchForHyde({
    required String hydePassage,
    required RagRetrievalMode mode,
    required String? embeddingModelId,
    required int topK,
    required Set<String>? filterDocIds,
    required Set<String>? sourceTypes,
    required bool allowMemoriesWithDocFilter,
  }) async {
    if (mode == RagRetrievalMode.keyword) {
      return _vectorStore.searchKeyword(
        queryText: hydePassage,
        topK: topK,
        filterDocIds: filterDocIds,
        sourceTypes: sourceTypes,
        allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      );
    }
    final embedding = await _embeddingService.generateEmbedding(
      hydePassage,
      embeddingModelId!,
      purpose: EmbeddingPurpose.document,
    );
    return _vectorStore.searchWithScores(
      embedding,
      topK: topK,
      filterDocIds: filterDocIds,
      sourceTypes: sourceTypes,
      allowMemoriesWithDocFilter: allowMemoriesWithDocFilter,
      expectedEmbeddingModelId: embeddingModelId,
    );
  }

  List<DocumentSearchResult> _fuseCandidateLists(
    List<List<DocumentSearchResult>> lists, {
    required int topK,
  }) {
    final nonEmpty = lists.where((list) => list.isNotEmpty).toList();
    if (nonEmpty.isEmpty) return const [];
    if (nonEmpty.length == 1) {
      return nonEmpty.first.take(topK).toList(growable: false);
    }

    final bestById = <String, DocumentSearchResult>{};
    for (final list in nonEmpty) {
      for (final result in list) {
        final existing = bestById[result.chunk.id];
        if (existing == null || result.similarity > existing.similarity) {
          bestById[result.chunk.id] = result;
        }
      }
    }

    final scores = reciprocalRankFusion(
      nonEmpty
          .map((list) => list.map((r) => r.chunk.id).toList(growable: false)),
      k: defaultRrfK,
    );
    final ids = scores.keys.toList(growable: false)
      ..sort((left, right) {
        final byScore = scores[right]!.compareTo(scores[left]!);
        return byScore != 0 ? byScore : left.compareTo(right);
      });

    return ids.take(topK).map((id) {
      final source = bestById[id]!;
      final fused = scores[id]!;
      return DocumentSearchResult(
        source.chunk,
        fused,
        keywordScore: source.keywordScore,
        semanticScore: source.semanticScore,
        fusedScore: fused,
      );
    }).toList(growable: false);
  }

  /// A made-up passage pulls the search away from exact values, so HyDE is
  /// skipped when the question holds a number, a quote or an identifier.
  static bool asksForExactValue(String query) => RegExp(
        r'\d|["“”«»`]|\b\w+[_/\\]\w+|\b[A-Z]{2,}-?\w*\b',
      ).hasMatch(query);

  Future<String?> _rewriteQuery(String query, String chatModelId) async {
    try {
      final raw = await _textGenerator!(
        systemPrompt: PromptComposer.queryRewriteSystemPrompt,
        userPrompt: PromptComposer.buildQueryRewritePrompt(query),
        modelId: chatModelId,
        maxTokens: 96,
      ).timeout(_llmStepTimeout);
      final cleaned = _stripThinking(raw)
          .split('\n')
          .map((line) => line.trim())
          .firstWhere((line) => line.isNotEmpty, orElse: () => '');
      final stripped = cleaned
          .replaceFirst(
              RegExp(r'^(query|search|rewritten)\s*:\s*', caseSensitive: false),
              '')
          .replaceAll(RegExp(r'^["\x27`]+|["\x27`]+$'), '')
          .trim();
      return stripped.isEmpty ? null : stripped;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _generateHydePassage(String query, String chatModelId) async {
    try {
      final raw = await _textGenerator!(
        systemPrompt: PromptComposer.hydeSystemPrompt,
        userPrompt: PromptComposer.buildHydePrompt(query),
        modelId: chatModelId,
        maxTokens: 160,
      ).timeout(_llmStepTimeout);
      final cleaned = _stripThinking(raw).trim();
      return cleaned.isEmpty ? null : cleaned;
    } catch (_) {
      return null;
    }
  }

  Future<List<DocumentSearchResult>?> _rerankListwise({
    required String query,
    required List<DocumentSearchResult> candidates,
    required String chatModelId,
  }) async {
    try {
      final raw = await _textGenerator!(
        systemPrompt: PromptComposer.listwiseRerankSystemPrompt,
        userPrompt: PromptComposer.buildListwiseRerankPrompt(
          query: query,
          passages: candidates
              .map((result) => result.chunk.content)
              .toList(growable: false),
        ),
        modelId: chatModelId,
        maxTokens: 96,
      ).timeout(_llmStepTimeout);
      final order = parseListwiseRanking(raw, candidates.length);
      if (order == null) return null;
      return [
        for (final oneBasedIndex in order) candidates[oneBasedIndex - 1],
      ];
    } catch (_) {
      return null;
    }
  }

  /// Parses a JSON array of 1-based passage indices returned by a listwise
  /// reranker. Returns `null` on any parse error or out-of-range entry so the
  /// caller keeps the original candidate order.
  static List<int>? parseListwiseRanking(String rawOutput, int candidateCount) {
    if (candidateCount <= 0) return null;
    final cleaned = _stripThinking(rawOutput);
    final start = cleaned.indexOf('[');
    if (start < 0) return null;
    final end = cleaned.indexOf(']', start);
    if (end <= start) return null;

    final Object? decoded;
    try {
      decoded = jsonDecode(cleaned.substring(start, end + 1));
    } catch (_) {
      return null;
    }
    if (decoded is! List || decoded.isEmpty) return null;

    final ordered = <int>[];
    final seen = <int>{};
    for (final item in decoded) {
      if (item is! num || item != item.toInt()) return null;
      final index = item.toInt();
      if (index < 1 || index > candidateCount) return null;
      if (seen.add(index)) ordered.add(index);
    }
    if (ordered.isEmpty) return null;
    for (var i = 1; i <= candidateCount; i++) {
      if (seen.add(i)) ordered.add(i);
    }
    return ordered;
  }

  static String _stripThinking(String raw) => raw
      .replaceAll(
        RegExp(
          r'<(think|thought|thinking)>[\s\S]*?(?:</\1>|$)',
          caseSensitive: false,
        ),
        '',
      )
      .trim();

  static String _shortError(Object error) {
    final text = error
        .toString()
        .replaceFirst(RegExp(r'^(Exception|StateError|InferenceError):\s*'), '')
        .trim();
    if (text.length <= 120) return text;
    return '${text.substring(0, 117)}…';
  }

  @Deprecated(
      'Use retrieveContext and pass promptContext to GenerationPipeline.')
  Future<String> augmentPrompt(String originalPrompt, {int topK = 3}) async {
    final context = await retrieveContext(originalPrompt, topK: topK);
    if (context.isEmpty) return originalPrompt;
    return '${context.promptContext}\n\nUser query:\n$originalPrompt';
  }
}

final documentIngestionServiceProvider = Provider<DocumentIngestionService>((
  ref,
) {
  return DocumentIngestionService();
});

final documentConnectionsStoreProvider = Provider<DocumentConnectionsStore>((
  ref,
) {
  return DocumentConnectionsStore();
});

final vectorStoreServiceProvider = Provider<VectorStoreService>((ref) {
  return VectorStoreService(
    connectionsStore: ref.watch(documentConnectionsStoreProvider),
  );
});

typedef BackgroundModelCall = Future<String> Function({
  required String systemPrompt,
  required String userPrompt,
  required String modelId,
  int maxTokens,
  Duration limit,
});

/// One short question to a model, outside of any chat.
final backgroundModelCallProvider = Provider<BackgroundModelCall>((ref) {
  final factory = ref.watch(inferenceServiceFactoryProvider);
  return ({
    required systemPrompt,
    required userPrompt,
    required modelId,
    int maxTokens = 160,
    Duration limit = const Duration(seconds: 30),
  }) async {
    final inference = await factory.chooseForModel(modelId);
    final request = ChatRequest(
      modelId: modelId,
      systemPrompt: systemPrompt,
      messages: [ChatRequestMessage(role: 'user', content: userPrompt)],
      temperature: 0.0,
      topP: 0.9,
      topK: 20,
      maxTokens: maxTokens,
      enableThinking: false,
      // The reply itself must never wait for a search or extraction step.
      isBackground: true,
    );
    final buffer = StringBuffer();
    final elapsed = Stopwatch()..start();
    await for (final token in inference.chatStream(request)) {
      // The caller stopped waiting; leaving the loop stops the model.
      if (elapsed.elapsed > limit) break;
      if (!token.isThinking) buffer.write(token.text);
    }
    return buffer.toString();
  };
});

/// Whether a model answers on this phone, so nothing leaves it.
final isOnDeviceModelProvider =
    Provider<Future<bool> Function(String modelId)>((ref) {
  final factory = ref.watch(inferenceServiceFactoryProvider);
  return (modelId) async {
    final local = factory.local();
    return local is LocalRuntimeRouter &&
        await local.runtimeFor(modelId) != null;
  };
});

final ragServiceProvider = Provider<RAGService>((ref) {
  final connectionsStore = ref.watch(documentConnectionsStoreProvider);
  final tasks = ref.watch(backgroundTaskServiceProvider);

  final runBackgroundModelCall = ref.watch(backgroundModelCallProvider);
  final inferenceFactory = ref.watch(inferenceServiceFactoryProvider);

  final connectionsExtractor = DocumentConnectionsExtractor(
    store: connectionsStore,
    tasks: tasks,
    textGenerator: ({
      required systemPrompt,
      required userPrompt,
      required modelId,
      int maxTokens = 256,
    }) =>
        runBackgroundModelCall(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      modelId: modelId,
      maxTokens: maxTokens,
      limit: const Duration(minutes: 2),
    ),
    isReplyInProgress: () => ref.read(chatProvider).isGenerating,
    isModelReady: (modelId) {
      final local = inferenceFactory.local();
      return local is! LocalRuntimeRouter ||
          local.llama.isLoadedAndCurrent(modelId);
    },
    readThermalState: () async => (await ref
            .read(deviceSpecServiceProvider)
            .getHardwareProfile(refresh: true))
        .thermalState,
  );

  final service = RAGService(
    ref.watch(documentIngestionServiceProvider),
    ref.watch(embeddingServiceProvider),
    ref.watch(vectorStoreServiceProvider),
    ref.watch(storageServiceProvider),
    tasks,
    connectionsStore: connectionsStore,
    connectionsExtractor: connectionsExtractor,
    selectedChatModelId: () => ref.read(chatProvider).selectedModel,
    isOnDeviceModel: ref.watch(isOnDeviceModelProvider),
    loadChatModel: (modelId) async {
      final local = inferenceFactory.local();
      if (local is LocalRuntimeRouter &&
          await local.runtimeFor(modelId) != null) {
        await local.loadModel(modelId);
      }
    },
    memoryService: LocalMemoryService(),
    chatSummaries: ref.watch(storageServiceProvider).getChatSummaries,
    textGenerator: runBackgroundModelCall,
  );
  ref.onDispose(service.detachMemorySync);
  return service;
});
