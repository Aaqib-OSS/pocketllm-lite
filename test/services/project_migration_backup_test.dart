import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:pocketllm_lite/core/avatar/pixel_orb_seed.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/chat/domain/models/text_file_attachment.dart';
import 'package:pocketllm_lite/features/projects/domain/project.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/services/backup_migration_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

/// Exact pre-v1.0.68 ChatSessionAdapter (10 fields, indices 0..9, no projectId).
class _LegacyChatSessionAdapter extends TypeAdapter<ChatSession> {
  @override
  final int typeId = 1;

  @override
  ChatSession read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ChatSession(
      id: fields[0] as String,
      title: fields[1] as String,
      model: fields[2] as String,
      messages: (fields[3] as List).cast<ChatMessage>(),
      createdAt: fields[4] as DateTime,
      systemPrompt: fields[5] as String?,
      temperature: (fields[6] as num?)?.toDouble(),
      topP: (fields[7] as num?)?.toDouble(),
      topK: (fields[8] as num?)?.toInt(),
      systemPromptId: fields[9] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, ChatSession obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.model)
      ..writeByte(3)
      ..write(obj.messages)
      ..writeByte(4)
      ..write(obj.createdAt)
      ..writeByte(5)
      ..write(obj.systemPrompt)
      ..writeByte(6)
      ..write(obj.temperature)
      ..writeByte(7)
      ..write(obj.topP)
      ..writeByte(8)
      ..write(obj.topK)
      ..writeByte(9)
      ..write(obj.systemPromptId);
  }
}

void main() {
  group('ChatSession Hive migration', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('pllm_proj_migration_');
    });

    tearDown(() async {
      await Hive.close();
      if (dir.existsSync()) {
        await dir.delete(recursive: true);
      }
    });

    test('legacy 10-field ChatSession binary record loads with null projectId',
        () async {
      // Simulate pre-project storage using the legacy 10-field adapter.
      Hive.init(dir.path);
      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapter(ChatMessageAdapter());
      }
      if (!Hive.isAdapterRegistered(2)) {
        Hive.registerAdapter(TextFileAttachmentAdapter());
      }
      Hive.registerAdapter(_LegacyChatSessionAdapter(), override: true);

      final legacyBox =
          await Hive.openBox<ChatSession>(AppConstants.chatBoxName);
      final legacyCreated = DateTime.utc(2026, 11, 1, 10, 30);
      await legacyBox.put(
        'legacy-chat-1',
        ChatSession(
          id: 'legacy-chat-1',
          title: 'Pre-project chat',
          model: 'qwen3-0.6b',
          messages: [
            ChatMessage(
              role: 'user',
              content: 'Hello from before projects',
              timestamp: legacyCreated,
            ),
          ],
          createdAt: legacyCreated,
          systemPrompt: 'Be concise',
          temperature: 0.4,
          topP: 0.85,
          topK: 20,
          systemPromptId: 'prompt-1',
        ),
      );
      await Hive.close();

      // Re-register the new 11-field ChatSessionAdapter and open via StorageService.
      Hive.registerAdapter(ChatSessionAdapter(), override: true);
      final storage = StorageService();
      await storage.init(testPath: dir.path);

      final loaded = storage.getChatSession('legacy-chat-1');
      expect(loaded, isNotNull);
      expect(loaded!.title, 'Pre-project chat');
      expect(loaded.model, 'qwen3-0.6b');
      expect(loaded.messages.single.content, 'Hello from before projects');
      expect(loaded.systemPrompt, 'Be concise');
      expect(loaded.temperature, 0.4);
      expect(loaded.topP, 0.85);
      expect(loaded.topK, 20);
      expect(loaded.systemPromptId, 'prompt-1');
      expect(loaded.projectId, isNull);
    });
  });

  group('Project backup round-trip and old backup compatibility', () {
    late Directory sourceDir;
    late Directory targetDir;
    late StorageService sourceStorage;
    late VectorStoreService sourceVectors;

    setUp(() async {
      sourceDir = await Directory.systemTemp.createTemp('pllm_proj_src_');
      targetDir = await Directory.systemTemp.createTemp('pllm_proj_dst_');
      sourceStorage = StorageService();
      await sourceStorage.init(testPath: sourceDir.path);
      sourceVectors = VectorStoreService();
      await sourceVectors.init();
    });

    tearDown(() async {
      await Hive.close();
      if (sourceDir.existsSync()) await sourceDir.delete(recursive: true);
      if (targetDir.existsSync()) await targetDir.delete(recursive: true);
    });

    test(
        'encrypted v3 backup round-trips projects, chat projectId, and doc projectId',
        () async {
      final project = Project(
        id: 'proj-alpha',
        name: 'Alpha Research',
        avatarSeed: 'av1_1234abcd',
        personaId: 'python_coder',
        modelId: 'qwen3-1.7b',
        documentIds: const ['doc-1'],
        memory: 'Always cite page numbers from Alpha notes.',
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 2),
      );
      await sourceStorage.saveProject(project);

      await sourceStorage.saveChatSession(
        ChatSession(
          id: 'chat-in-proj',
          title: 'Alpha kickoff',
          model: 'qwen3-1.7b',
          messages: [
            ChatMessage(
              role: 'user',
              content: 'Summarize Alpha notes',
              timestamp: DateTime.utc(2026, 12, 2),
            ),
          ],
          createdAt: DateTime.utc(2026, 12, 2),
          projectId: 'proj-alpha',
        ),
        log: false,
      );

      final doc = IngestedDocument(
        id: 'doc-1',
        title: 'Alpha Spec',
        filename: 'alpha.md',
        totalChunks: 1,
        sizeBytes: 64,
        ingestedAt: DateTime.utc(2026, 12, 1),
        metadata: const {
          'retrievalMode': 'keyword',
          'projectId': 'proj-alpha',
        },
      );
      final chunk = DocumentChunk(
        id: 'doc-1-c0',
        documentId: 'doc-1',
        content: 'Alpha uses local vector search.',
        index: 0,
        metadata: const {'filename': 'alpha.md'},
      );
      await sourceVectors.storeDocument(doc, [chunk], null);

      final exported = sourceStorage.exportBackupData();
      final docArchive = await sourceVectors.exportArchive();

      final backupService = BackupMigrationService();
      final encrypted = await backupService.createEncryptedBackup(
        password: 'correct horse battery staple',
        settings: Map<String, dynamic>.from(exported['settings'] as Map),
        chats: List<dynamic>.from(exported['chats'] as List),
        memories: List<dynamic>.from(exported['memories'] as List),
        personas: List<dynamic>.from(exported['personas'] as List),
        prompts: List<dynamic>.from(exported['prompts'] as List),
        skills: List<dynamic>.from(exported['skills'] as List),
        projects: List<dynamic>.from(exported['projects'] as List),
        documentIndex: docArchive,
      );

      final decrypted = await backupService.decryptBackup(
        encryptedJson: encrypted,
        password: 'correct horse battery staple',
      );
      expect(decrypted.schemaVersion, 3);
      expect(decrypted.projects, hasLength(1));

      // Switch to a brand new Hive directory to simulate a fresh device restore.
      await Hive.close();
      final targetStorage = StorageService();
      await targetStorage.init(testPath: targetDir.path);
      final targetVectors = VectorStoreService();
      await targetVectors.init();

      final counts = await targetStorage.restoreBackupDataAtomically(
        {
          'chats': decrypted.chats,
          'prompts': decrypted.prompts,
          'settings': decrypted.settings,
          'personas': decrypted.personas,
          'memories': decrypted.memories,
          'skills': decrypted.skills,
          'projects': decrypted.projects,
        },
        afterStorageWrite: () =>
            targetVectors.restoreArchiveAtomically(decrypted.documentIndex),
      );

      expect(counts['projects'], 1);
      final restoredProject = targetStorage.getProject('proj-alpha');
      expect(restoredProject, isNotNull);
      expect(restoredProject!.name, 'Alpha Research');
      expect(restoredProject.avatarSeed, 'av1_1234abcd');
      expect(restoredProject.personaId, 'python_coder');
      expect(restoredProject.modelId, 'qwen3-1.7b');
      expect(restoredProject.documentIds, ['doc-1']);
      expect(
        restoredProject.memory,
        'Always cite page numbers from Alpha notes.',
      );

      final restoredChat = targetStorage.getChatSession('chat-in-proj');
      expect(restoredChat?.projectId, 'proj-alpha');

      final restoredDoc = await targetVectors.getDocument('doc-1');
      expect(restoredDoc?.projectId, 'proj-alpha');
    });

    test('old schema v2 and v3 backups without projects import cleanly',
        () async {
      for (final version in [2, 3]) {
        final legacyPayload = BackupArchivePayload.fromJson({
          'schemaVersion': version,
          'appVersion': '1.0.67',
          'exportedAt': DateTime.utc(2026, 12, 10).toIso8601String(),
          'settings': {'theme_mode': 'dark'},
          'chats': [
            {
              'id': 'old-chat-$version',
              'title': 'Old chat $version',
              'model': 'llama3',
              'messages': <dynamic>[],
              'createdAt': DateTime.utc(2026, 12, 10).toIso8601String(),
            },
          ],
          'memories': <dynamic>[],
          'personas': <dynamic>[],
          'prompts': <dynamic>[],
          'skills': <dynamic>[],
          'documentIndex': <String, dynamic>{},
        });

        expect(legacyPayload.projects, isEmpty);

        final counts = await sourceStorage.restoreBackupDataAtomically({
          'chats': legacyPayload.chats,
          'prompts': legacyPayload.prompts,
          'settings': legacyPayload.settings,
          'personas': legacyPayload.personas,
          'memories': legacyPayload.memories,
          'skills': legacyPayload.skills,
          'projects': legacyPayload.projects,
        });

        expect(counts['projects'], 0);
        final importedChat = sourceStorage.getChatSession('old-chat-$version');
        expect(importedChat, isNotNull);
        expect(importedChat!.projectId, isNull);
      }
      expect(sourceStorage.getProjects(includeArchived: true), isEmpty);
    });

    test('atomic restore failure rolls back projects box cleanly', () async {
      final original = Project(
        id: 'proj-keep',
        name: 'Keep Me',
        avatarSeed: 'av1_cafe0001',
        createdAt: DateTime.utc(2026, 12, 1),
      );
      await sourceStorage.saveProject(original, log: false);

      final restore = sourceStorage.restoreBackupDataAtomically(
        {
          'projects': [
            {
              'id': 'proj-bad',
              'name': 'Should Roll Back',
              'avatarSeed': 'av1_deadbeef',
              'createdAt': DateTime.utc(2026, 12, 2).toIso8601String(),
            },
          ],
        },
        afterStorageWrite: () async => throw StateError('simulated failure'),
      );

      await expectLater(restore, throwsStateError);
      expect(sourceStorage.getProject('proj-keep')?.name, 'Keep Me');
      expect(sourceStorage.getProject('proj-bad'), isNull);
    });

    test('damaged project avatarSeed in backup is repaired deterministically',
        () {
      final json = jsonDecode(
        jsonEncode({
          'id': 'proj-repaired',
          'name': 'Repaired',
          'avatarSeed': 'not-a-seed',
          'createdAt': DateTime.utc(2026, 12, 1).toIso8601String(),
        }),
      ) as Map<String, dynamic>;
      final parsed = Project.fromJson(json);
      expect(PixelOrbSeedGenerator.isValidSeed(parsed.avatarSeed), isTrue);
      expect(
        parsed.avatarSeed,
        PixelOrbSeedGenerator.fromLegacyKey('proj-repaired'),
      );
    });
  });
}
