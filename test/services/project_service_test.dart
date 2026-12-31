import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:pocketllm_lite/core/avatar/pixel_orb_seed.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_persona.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/chat_provider.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/features/rag/domain/rag_models.dart';
import 'package:pocketllm_lite/services/background_task_service.dart';
import 'package:pocketllm_lite/services/document_ingestion_service.dart';
import 'package:pocketllm_lite/services/embedding_service.dart';
import 'package:pocketllm_lite/services/generation_pipeline.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/local_memory_service.dart';
import 'package:pocketllm_lite/services/project_service.dart';
import 'package:pocketllm_lite/services/rag_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

class _FakeInferenceService implements InferenceService {
  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<LLMModel>> listModels() async => const [];

  @override
  Future<void> loadModel(String modelId,
      {ProgressCallback? onProgress}) async {}

  @override
  Future<void> unloadModel(String modelId) async {}

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    yield const ChatToken(text: 'ok');
  }

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [1.0, 0.0];

  @override
  Future<InferenceMetrics> getMetrics() async => const InferenceMetrics();
}

class _FakeEmbeddingService implements EmbeddingService {
  @override
  Ref get ref => throw UnimplementedError();

  @override
  Future<bool> isModelInstalled(String modelId) async => true;

  @override
  String? takeMemoryNotice() => null;

  @override
  Future<List<double>> generateEmbedding(
    String text,
    String modelId, {
    required EmbeddingPurpose purpose,
  }) async {
    final lower = text.toLowerCase();
    if (lower.contains('alpha')) return const [1.0, 0.0];
    if (lower.contains('beta')) return const [0.0, 1.0];
    return const [0.7, 0.7];
  }

  @override
  Future<List<List<double>>> generateEmbeddings(
    List<String> texts,
    String modelId, {
    required EmbeddingPurpose purpose,
    int batchSize = EmbeddingService.defaultBatchSize,
    void Function(int completed, int total)? onProgress,
    IndexingCancellationToken? cancellationToken,
  }) async {
    return [
      for (final text in texts)
        await generateEmbedding(text, modelId, purpose: purpose)
    ];
  }
}

void main() {
  late Directory dir;
  late StorageService storage;
  late VectorStoreService vectorStore;
  late BackgroundTaskService tasks;
  late RAGService ragService;
  late ProjectService projectService;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pllm_proj_svc_');
    storage = StorageService();
    await storage.init(testPath: dir.path);
    vectorStore = VectorStoreService();
    await vectorStore.init();
    tasks = BackgroundTaskService();
    await tasks.init();
    ragService = RAGService(
      DocumentIngestionService(),
      _FakeEmbeddingService(),
      vectorStore,
      storage,
      tasks,
    );
    projectService = ProjectService(
      storage: storage,
      vectorStore: vectorStore,
      ragService: ragService,
    );
  });

  tearDown(() async {
    await tasks.dispose();
    await Hive.close();
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  });

  Future<void> seedDoc({
    required String id,
    required String filename,
    required String content,
    String? projectId,
    List<double>? embedding,
  }) async {
    final doc = IngestedDocument(
      id: id,
      title: filename,
      filename: filename,
      totalChunks: 1,
      sizeBytes: content.length,
      ingestedAt: DateTime.utc(2026, 12, 1),
      metadata: {
        'retrievalMode': embedding == null ? 'keyword' : 'hybrid',
        if (projectId != null) 'projectId': projectId,
      },
    );
    final chunk = DocumentChunk(
      id: '$id-c0',
      documentId: id,
      content: content,
      index: 0,
      metadata: {'filename': filename},
    );
    await vectorStore.storeDocument(
      doc,
      [chunk],
      embedding == null ? null : [embedding],
    );
  }

  group('ProjectService CRUD & assignments', () {
    test('creates, updates, rerolls avatar, archives, and keeps stable seed',
        () async {
      final created = await projectService.createProject(
        name: 'Mobile Release',
        personaId: 'python_coder',
        modelId: 'qwen3-1.7b',
        memory: 'Target Android 14+.',
      );

      expect(created.name, 'Mobile Release');
      expect(PixelOrbSeedGenerator.isValidSeed(created.avatarSeed), isTrue);
      expect(created.personaId, 'python_coder');
      expect(created.modelId, 'qwen3-1.7b');
      expect(created.memory, 'Target Android 14+.');

      final renamed = await projectService.updateProject(
        created.copyWith(name: 'Android Release'),
      );
      expect(renamed.name, 'Android Release');
      expect(renamed.avatarSeed, created.avatarSeed);

      final rerolled = await projectService.rerollAvatar(created.id);
      expect(rerolled, isNotNull);
      expect(rerolled!.avatarSeed, isNot(created.avatarSeed));
      expect(PixelOrbSeedGenerator.isValidSeed(rerolled.avatarSeed), isTrue);

      await projectService.setArchived(created.id, true);
      expect(projectService.listProjects(), isEmpty);
      expect(projectService.listProjects(includeArchived: true), hasLength(1));
    });

    test('assigns chats and documents to a project and moves them cleanly',
        () async {
      final p1 = await projectService.createProject(name: 'Project One');
      final p2 = await projectService.createProject(name: 'Project Two');

      await storage.saveChatSession(
        ChatSession(
          id: 'chat-1',
          title: 'Design notes',
          model: 'qwen3',
          messages: const [],
          createdAt: DateTime.utc(2026, 12, 1),
        ),
        log: false,
      );
      await seedDoc(
        id: 'doc-a',
        filename: 'spec.md',
        content: 'Project specification details',
      );

      await projectService.assignChatToProject('chat-1', p1.id);
      expect(storage.getChatSession('chat-1')?.projectId, p1.id);
      expect(projectService.getChatsForProject(p1.id), hasLength(1));

      await projectService.assignChatToProject('chat-1', p2.id);
      expect(projectService.getChatsForProject(p1.id), isEmpty);
      expect(projectService.getChatsForProject(p2.id), hasLength(1));

      await projectService.assignDocumentToProject('doc-a', p1.id);
      expect((await vectorStore.getDocument('doc-a'))?.projectId, p1.id);
      expect(projectService.getProject(p1.id)?.documentIds, ['doc-a']);

      await projectService.assignDocumentToProject('doc-a', p2.id);
      expect((await vectorStore.getDocument('doc-a'))?.projectId, p2.id);
      expect(projectService.getProject(p1.id)?.documentIds, isEmpty);
      expect(projectService.getProject(p2.id)?.documentIds, ['doc-a']);
    });

    test('deleteProject keeps chats and files unassigned by default', () async {
      final project = await projectService.createProject(name: 'Keep Assets');
      await storage.saveChatSession(
        ChatSession(
          id: 'chat-keep',
          title: 'Important chat',
          model: 'qwen3',
          messages: const [],
          createdAt: DateTime.utc(2026, 12, 1),
          projectId: project.id,
        ),
        log: false,
      );
      await seedDoc(
        id: 'doc-keep',
        filename: 'manual.txt',
        content: 'Keep this document when project is deleted.',
      );
      await projectService.assignDocumentToProject('doc-keep', project.id);

      // Default call: deleteChats=false, deleteFiles=false
      await projectService.deleteProject(project.id);

      expect(projectService.getProject(project.id), isNull);
      final chat = storage.getChatSession('chat-keep');
      expect(chat, isNotNull);
      expect(chat!.projectId, isNull);

      final doc = await vectorStore.getDocument('doc-keep');
      expect(doc, isNotNull);
      expect(doc!.projectId, isNull);
    });

    test('deleteProject can optionally delete chats and files', () async {
      final project = await projectService.createProject(name: 'Delete All');
      await storage.saveChatSession(
        ChatSession(
          id: 'chat-del',
          title: 'Disposable',
          model: 'qwen3',
          messages: const [],
          createdAt: DateTime.utc(2026, 12, 1),
          projectId: project.id,
        ),
        log: false,
      );
      await seedDoc(
        id: 'doc-del',
        filename: 'temp.txt',
        content: 'Temporary notes.',
      );
      await projectService.assignDocumentToProject('doc-del', project.id);

      await projectService.deleteProject(
        project.id,
        deleteChats: true,
        deleteFiles: true,
      );

      expect(projectService.getProject(project.id), isNull);
      expect(storage.getChatSession('chat-del'), isNull);
      expect(await vectorStore.getDocument('doc-del'), isNull);
    });
  });

  group('Project-scoped RAG retrieval', () {
    test('keyword and hybrid retrieval search only the active project docs',
        () async {
      final pAlpha = await projectService.createProject(name: 'Alpha');
      final pBeta = await projectService.createProject(name: 'Beta');
      final pEmpty = await projectService.createProject(name: 'Empty');

      await seedDoc(
        id: 'doc-alpha',
        filename: 'alpha.md',
        content: 'Alpha rocket propulsion blueprint uses methane fuel.',
        embedding: const [1.0, 0.0],
      );
      await seedDoc(
        id: 'doc-beta',
        filename: 'beta.md',
        content: 'Beta rocket propulsion blueprint uses hydrogen fuel.',
        embedding: const [0.0, 1.0],
      );
      await seedDoc(
        id: 'doc-global',
        filename: 'global.md',
        content: 'Global rocket propulsion overview.',
        embedding: const [0.7, 0.7],
      );
      await projectService.assignDocumentToProject('doc-alpha', pAlpha.id);
      await projectService.assignDocumentToProject('doc-beta', pBeta.id);

      // Keyword mode
      await ragService.configure(mode: RagRetrievalMode.keyword);
      final alphaKeyword = await ragService.retrieveContext(
        'rocket propulsion blueprint',
        projectId: pAlpha.id,
      );
      expect(
        alphaKeyword.results.map((r) => r.chunk.documentId),
        ['doc-alpha'],
      );

      final emptyKeyword = await ragService.retrieveContext(
        'rocket propulsion blueprint',
        projectId: pEmpty.id,
      );
      expect(emptyKeyword.isEmpty, isTrue);

      final globalKeyword = await ragService.retrieveContext(
        'rocket propulsion',
      );
      expect(globalKeyword.results.length, 3);

      // Hybrid mode
      await ragService.configure(
        mode: RagRetrievalMode.hybrid,
        embeddingModelId: supportedEmbeddingModels.first.id,
      );
      final betaHybrid = await ragService.retrieveContext(
        'beta rocket propulsion',
        projectId: pBeta.id,
      );
      expect(
        betaHybrid.results.map((r) => r.chunk.documentId),
        ['doc-beta'],
      );
    });
  });

  group('Project memory injection & new chat defaults', () {
    test('GenerationPipeline injects project memory next to user memories',
        () async {
      await LocalMemoryService().init(storage);
      await LocalMemoryService().saveMemory(
        UserMemoryEntry(
          id: 'mem-1',
          type: MemoryType.preference,
          subject: 'user',
          fact: 'User prefers Dart code examples.',
          confidence: 0.95,
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      );

      final pipeline = GenerationPipeline(
        resolveInference: (_) async => _FakeInferenceService(),
        memoryService: LocalMemoryService(),
      );

      final prepared = await pipeline.prepare(
        ChatRequest(
          modelId: 'fake-model',
          messages: const [
            ChatRequestMessage(
              role: 'user',
              content: 'Show me a Dart example for the API.',
            ),
          ],
        ),
        options: const GenerationOptions(
          enableMemory: true,
          projectMemory: 'API base path is /v2 and responses are JSON.',
        ),
      );

      final userTurn = prepared.request.messages.last.content;
      expect(userTurn, contains('## Relevant memory'));
      expect(userTurn, contains('## Project memory'));
      expect(
        userTurn,
        contains('API base path is /v2 and responses are JSON.'),
      );
      expect(
        userTurn.indexOf('## Relevant memory'),
        lessThan(userTurn.indexOf('## Project memory')),
      );
    });

    test('newChat(projectId) applies project persona and model defaults',
        () async {
      await storage.savePersona(
        ChatPersona(
          id: 'custom_architect',
          name: 'Architect',
          systemPrompt: 'Design clean Dart modules.',
          temperature: 0.25,
          modelId: 'persona-model',
        ),
      );
      final project = await projectService.createProject(
        name: 'Architecture',
        personaId: 'custom_architect',
        modelId: 'project-model',
      );
      await storage.saveSetting(AppConstants.defaultModelKey, 'default-model');

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          vectorStoreServiceProvider.overrideWithValue(vectorStore),
          backgroundTaskServiceProvider.overrideWithValue(tasks),
        ],
      );
      addTearDown(container.dispose);

      container.read(chatProvider.notifier).newChat(projectId: project.id);
      final chatState = container.read(chatProvider);

      expect(chatState.currentProjectId, project.id);
      expect(chatState.activePersonaId, 'custom_architect');
      expect(chatState.systemPrompt, 'Design clean Dart modules.');
      expect(chatState.temperature, 0.25);
      expect(chatState.selectedModel, 'project-model');

      // When project has no explicit modelId, fall back to persona's modelId.
      final personaOnlyProject = await projectService.createProject(
        name: 'Persona Only',
        personaId: 'custom_architect',
      );
      container
          .read(chatProvider.notifier)
          .newChat(projectId: personaOnlyProject.id);
      expect(container.read(chatProvider).selectedModel, 'persona-model');
    });

    test('a chat uses the files it can find, without looking for a switch',
        () async {
      final empty = await projectService.createProject(name: 'Empty');
      final trip = await projectService.createProject(name: 'Trip');
      await seedDoc(id: 'plan', filename: 'plan.txt', content: 'Train at 9.');
      await projectService.assignDocumentToProject('plan', trip.id);

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          vectorStoreServiceProvider.overrideWithValue(vectorStore),
          backgroundTaskServiceProvider.overrideWithValue(tasks),
        ],
      );
      addTearDown(container.dispose);
      final chat = container.read(chatProvider.notifier);
      bool on() => container.read(chatProvider).useRag;

      chat.newChat(projectId: trip.id);
      expect(on(), isTrue);
      chat.newChat(projectId: empty.id);
      expect(on(), isFalse);
      chat.newChat();
      expect(on(), isFalse);

      // Moving an open chat into a project with files.
      await chat.workInProject(empty.id);
      expect(on(), isFalse);
      await chat.workInProject(trip.id);
      expect(on(), isTrue);

      // A file added elsewhere is out of reach here, so nothing changes.
      chat.newChat(projectId: empty.id);
      expect(chat.useAddedFile(), isFalse);
      expect(chat.useAddedFile(projectId: trip.id), isFalse);
      expect(on(), isFalse);
      expect(chat.useAddedFile(projectId: empty.id), isTrue);
      expect(on(), isTrue);

      // A second file must not switch it off again.
      expect(chat.useAddedFile(projectId: empty.id), isTrue);
      expect(on(), isTrue);

      chat.newChat();
      expect(chat.useAddedFile(), isTrue);
      expect(on(), isTrue);
    });
  });
}
