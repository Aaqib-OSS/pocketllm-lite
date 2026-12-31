import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:pocketllm_lite/core/domain/background_task.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/features/rag/domain/rag_models.dart';
import 'package:pocketllm_lite/features/rag/presentation/document_manager_screen.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/services/background_task_service.dart';
import 'package:pocketllm_lite/services/document_ingestion_service.dart';
import 'package:pocketllm_lite/services/embedding_service.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/rag_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

class _TestStorage extends StorageService {
  final Map<String, dynamic> values = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      values.containsKey(key) ? values[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    values[key] = value;
  }

  @override
  Future<void> deleteSetting(String key) async {
    values.remove(key);
  }
}

class _StubInference implements InferenceService {
  @override
  Stream<ChatToken> chatStream(ChatRequest request) => const Stream.empty();
  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [1.0, 0.0];
  @override
  Future<InferenceMetrics> getMetrics() async => const InferenceMetrics();
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<List<LLMModel>> listModels() async => const [];
  @override
  Future<void> loadModel(String modelId,
      {ProgressCallback? onProgress}) async {}
  @override
  Future<void> unloadModel(String modelId) async {}
}

class _SpyRagService extends RAGService {
  String? cancelledTaskId;
  RagSearchOptions? lastSavedOptions;

  _SpyRagService(
    super.ingestionService,
    super.embeddingService,
    super.vectorStore,
    super.storage,
    super.tasks,
  );

  @override
  Future<void> configureSearchOptions(RagSearchOptions options) async {
    lastSavedOptions = options;
    await super.configureSearchOptions(options);
  }

  @override
  Future<void> cancelIndexingTask(String taskId) async {
    cancelledTaskId = taskId;
    await super.cancelIndexingTask(taskId);
  }
}

/// Hive writes to real files, so real delays and frames take turns.
Future<void> _settleIo(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  late Directory tempDir;
  late VectorStoreService vectorStore;
  late BackgroundTaskService tasks;
  late _TestStorage storage;
  late _SpyRagService ragService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pocketllm_doc_mgr_ui_');
    Hive.init(tempDir.path);
    vectorStore = VectorStoreService();
    await vectorStore.init();
    tasks = BackgroundTaskService();
    await tasks.init();
    storage = _TestStorage();
    ragService = _SpyRagService(
      DocumentIngestionService(),
      EmbeddingService.custom(
        resolveService: (_) async => _StubInference(),
        isModelInstalled: (_) async => false,
      ),
      vectorStore,
      storage,
      tasks,
    );
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  testWidgets(
      'DocumentManagerScreen shows search options, cancel on active task, and needs-review OCR flag',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Seed a scanned document with a low-confidence OCR page.
    final scannedDoc = IngestedDocument(
      id: 'doc-scan-1',
      title: 'Receipt Scan',
      filename: 'receipt_scan.pdf',
      totalChunks: 2,
      sizeBytes: 2048,
      ingestedAt: DateTime.utc(2026, 6, 1),
      metadata: const {
        'retrievalMode': 'keyword',
        'pageCount': 2,
        'ocr': true,
        'ocrPageConfidences': {'1': 0.92, '2': 0.54},
        'ocrNeedsReviewPages': [2],
        'pagesWithoutText': [3],
        'schemaVersion': 2,
        'chunkMetadataVersion': 2,
      },
    );
    await tester.runAsync(() => vectorStore.storeDocument(
          scannedDoc,
          const [
            DocumentChunk(
              id: 'c1',
              documentId: 'doc-scan-1',
              content: 'Page 1 receipt total',
              index: 0,
              metadata: {'page': 1, 'ocr': true, 'ocrConfidence': 0.92},
            ),
            DocumentChunk(
              id: 'c2',
              documentId: 'doc-scan-1',
              content: 'Page 2 blurry line',
              index: 1,
              metadata: {
                'page': 2,
                'ocr': true,
                'ocrConfidence': 0.54,
                'needsReview': true,
              },
            ),
          ],
          null,
        ));

    // Seed an active indexing task with chunk progress.
    final activeTask = (await tester.runAsync(() => tasks.create(
          type: BackgroundTaskType.documentIndex,
          title: 'Index handbook.pdf',
          phase: 'Creating embeddings (3/10)',
        )))!;
    await tester.runAsync(() => tasks.report(
          activeTask.id,
          phase: 'Creating embeddings (3/10)',
          completedUnits: 3,
          totalUnits: 10,
          progress: 0.3,
        ));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          backgroundTaskServiceProvider.overrideWithValue(tasks),
          vectorStoreServiceProvider.overrideWithValue(vectorStore),
          ragServiceProvider.overrideWithValue(ragService),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const DocumentManagerScreen(),
        ),
      ),
    );
    await _settleIo(tester);

    expect(find.textContaining('1 without text'), findsOneWidget);

    // Search options card is present with all controls.
    expect(find.text('Search options'), findsOneWidget);
    expect(find.text('Query rewriting'), findsOneWidget);
    expect(find.text('Sample answer (HyDE)'), findsOneWidget);
    expect(find.text('Reranking'), findsOneWidget);

    // Toggle Query rewriting ON and confirm persistence.
    await tester.ensureVisible(find.text('Query rewriting'));
    await tester.tap(find.text('Query rewriting'));
    await _settleIo(tester);
    expect(ragService.lastSavedOptions?.queryRewriteEnabled, isTrue);

    // Active task displays progress and working Cancel button.
    await tester.scrollUntilVisible(
      find.text('Index handbook.pdf'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Index handbook.pdf'), findsOneWidget);
    expect(find.text('3/10'), findsOneWidget);
    final cancelButton = find.text('Cancel');
    expect(cancelButton, findsOneWidget);
    await tester.ensureVisible(cancelButton);
    await tester.tap(cancelButton);
    await _settleIo(tester);
    expect(ragService.cancelledTaskId, equals(activeTask.id));

    // Scanned document shows Needs review flag in list and per-page confidence in details.
    await tester.scrollUntilVisible(
      find.text('Receipt Scan'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Receipt Scan'), findsOneWidget);
    expect(find.text('Needs review'), findsOneWidget);

    await tester.tap(find.text('Receipt Scan'));
    await _settleIo(tester);
    expect(find.text('OCR page confidence'), findsOneWidget);
    expect(find.text('Page 1: 92%'), findsOneWidget);
    expect(find.text('Page 2: 54%'), findsOneWidget);

    // The boxes were last used inside this test's fake clock, so they have to
    // be closed while it still runs.
    // A busy computer needs longer, so this waits for the result, not a time.
    var done = false;
    final closed = Hive.close().whenComplete(() => done = true);
    for (var i = 0; i < 100 && !done; i++) {
      await _settleIo(tester);
    }
    await closed;
  });
}
