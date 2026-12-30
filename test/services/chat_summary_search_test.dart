import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/rag/domain/rag_models.dart';
import 'package:pocketllm_lite/services/background_task_service.dart';
import 'package:pocketllm_lite/services/context_compactor.dart';
import 'package:pocketllm_lite/services/document_ingestion_service.dart';
import 'package:pocketllm_lite/services/embedding_service.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/rag_service.dart';
import 'package:pocketllm_lite/services/storage_rolling_summary_repository.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

void main() {
  late Directory folder;
  late StorageService storage;
  late VectorStoreService store;
  late RAGService rag;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('chat_summary_search_');
    storage = StorageService();
    await storage.init(testPath: folder.path);
    store = VectorStoreService();
    final tasks = BackgroundTaskService();
    await tasks.init();
    rag = RAGService(
      DocumentIngestionService(),
      EmbeddingService.custom(
        resolveService: (_) async => throw const InferenceError('unused'),
        isModelInstalled: (_) async => false,
      ),
      store,
      storage,
      tasks,
      chatSummaries: storage.getChatSummaries,
    );
    await rag.configure(mode: RagRetrievalMode.keyword);
  });

  tearDown(() async {
    await Hive.close();
    await folder.delete(recursive: true);
  });

  Future<void> summarize(String id, String text, {int minute = 0}) =>
      StorageRollingSummaryRepository(storage).saveCheckpoint(
        id,
        CompactionCheckpoint(
          summary: text,
          compactedMessageCount: 4,
          updatedAt: DateTime.utc(2026, 12, 1, 10, minute),
        ),
      );

  Future<void> chat(String id, String title) => storage.saveChatSession(
        ChatSession(
          id: id,
          title: title,
          model: 'model',
          messages: const [],
          createdAt: DateTime.utc(2026, 12),
        ),
      );

  Future<RetrievedDocumentContext> ask(String question, {String? openChat}) =>
      rag.retrieveContext(
        question,
        sourceFilterOverride: RagSourceFilter.both,
        currentChatId: openChat,
      );

  Future<int> indexed() async =>
      (await store.getAllDocuments(includeMemories: true)).length;

  test('an earlier chat is found through its summary', () async {
    await chat('trip', 'Porto trip');
    await summarize('trip', 'We decided to take the night train to Porto.');

    final found = await ask('Which train did we pick');
    expect(found.results.single.chunk.isMemory, isTrue);
    expect(found.promptContext, contains('[Earlier chat: Porto trip]'));
    expect(found.citations.single.label, 'Earlier chat · Porto trip');
  });

  test('a new summary replaces the old one', () async {
    await chat('trip', 'Porto trip');
    await summarize('trip', 'We decided to take the night train.');
    await ask('train');
    await summarize('trip', 'We decided to take the morning ferry.', minute: 5);

    expect((await ask('train')).results, isEmpty);
    expect((await ask('ferry')).results, hasLength(1));
    expect(await indexed(), 1);
  });

  test('the open chat and Code sessions are left out', () async {
    await chat('trip', 'Porto trip');
    await summarize('trip', 'We decided to take the night train.');
    await summarize('code_1', 'The train module needs a test.');

    expect((await ask('train', openChat: 'trip')).results, isEmpty);
    expect((await ask('train')).results, hasLength(1));
  });

  test('searching documents only finds no summary', () async {
    await chat('trip', 'Porto trip');
    await summarize('trip', 'We decided to take the night train.');
    final found = await rag.retrieveContext(
      'train',
      sourceFilterOverride: RagSourceFilter.documents,
    );
    expect(found.results, isEmpty);
    expect(await indexed(), 0);
  });

  test('deleting a chat deletes its summary at once', () async {
    await chat('trip', 'Porto trip');
    await chat('other', 'Other');
    await summarize('trip', 'We decided to take the night train.');
    await summarize('other', 'The train set is a present.');
    await ask('train');
    expect(await indexed(), 2);

    await storage.deleteChatSession('trip');
    expect(storage.getChatSummaries().single.chatId, 'other');
    expect(await indexed(), 1);

    await storage.clearAllChats();
    expect(storage.getChatSummaries(), isEmpty);
    expect(await indexed(), 0);
  });

  test('a summary an earlier version left behind is removed after the start',
      () async {
    await summarize('gone', 'A chat that was deleted long ago.');
    await summarize('code_1', 'A Code session.');
    await Hive.close();
    storage = StorageService();
    await storage.init(testPath: folder.path);
    await storage.tidyUp();

    final kept = StorageRollingSummaryRepository(storage);
    expect(await kept.load('gone'), isNull);
    expect(await kept.load('code_1'), isNotNull);
  });
}
