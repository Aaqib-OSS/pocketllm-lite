import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/lorebooks/domain/lorebook.dart';
import 'package:pocketllm_lite/features/media/domain/transcript.dart';
import 'package:pocketllm_lite/features/projects/domain/project.dart';
import 'package:pocketllm_lite/services/backup_migration_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

void main() {
  late Directory directory;
  late StorageService storage;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('pocketllm-restore-');
    storage = StorageService();
    await storage.init(testPath: directory.path);
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('a failure after writes rolls every storage collection back', () async {
    final existing = ChatSession(
      id: 'existing',
      title: 'Keep me',
      model: 'local-model',
      messages: [
        ChatMessage(
          role: 'user',
          content: 'Existing data',
          timestamp: DateTime.utc(2026),
        ),
      ],
      createdAt: DateTime.utc(2026),
    );
    await storage.saveChatSession(existing, log: false);

    final restore = storage.restoreBackupDataAtomically(
      {
        'chats': [
          {
            'id': 'new',
            'title': 'New data',
            'model': 'local-model',
            'messages': <dynamic>[],
            'createdAt': DateTime.utc(2026, 2).toIso8601String(),
          },
        ],
        'settings': {'theme_mode': 'dark'},
      },
      afterStorageWrite: () async => throw StateError('document failure'),
    );

    await expectLater(restore, throwsStateError);
    expect(storage.getChatSession('existing')?.title, 'Keep me');
    expect(storage.getChatSession('new'), isNull);
    expect(storage.getSetting('theme_mode'), isNull);
  });

  test('successful restore commits skills, memories, settings, and chats',
      () async {
    final result = await storage.restoreBackupDataAtomically({
      'chats': [
        {
          'id': 'restored-chat',
          'title': 'Restored',
          'model': 'model-a',
          'messages': <dynamic>[],
          'createdAt': DateTime.utc(2026, 3).toIso8601String(),
        },
      ],
      'skills': [
        {
          'id': 'restored-skill',
          'title': 'Restored skill',
          'description': 'Test',
          'body': 'Do verified work.',
          'isEnabled': true,
        },
      ],
      'memories': [
        {
          'id': 'memory-1',
          'type': 'preference',
          'subject': 'user',
          'fact': 'Prefers concise answers',
          'confidence': 0.9,
          'createdAt': DateTime.utc(2026).toIso8601String(),
        },
      ],
      'settings': {'theme_mode': 'dark'},
    });

    expect(result['chats'], 1);
    expect(result['skills'], 1);
    expect(result['memories'], 1);
    expect(storage.getChatSession('restored-chat'), isNotNull);
    expect(storage.getSkills().any((skill) => skill.id == 'restored-skill'),
        isTrue);
    expect(storage.getSetting('theme_mode'), 'dark');
  });

  test('a backup file carries lorebooks and transcripts', () async {
    await storage.saveLorebook(
      Lorebook(
        id: 'book',
        name: 'Realm',
        entries: [
          LorebookEntry(id: 'e', keys: const ['king'], content: 'Aldric'),
        ],
      ),
      log: false,
    );
    await storage.saveTranscript(
      Transcript(
        id: 'talk',
        name: 'talk.wav',
        createdAt: DateTime.utc(2026),
        language: 'en',
        modelId: 'm',
        state: TranscriptState.done,
      ),
    );
    final data = storage.exportBackupData();
    final service = BackupMigrationService();
    final file = await service.createEncryptedBackup(
      password: 'a made-up password',
      settings: const {},
      chats: const [],
      memories: const [],
      personas: const [],
      lorebooks: data['lorebooks'] as List,
      transcripts: data['transcripts'] as List,
    );
    await storage.deleteLorebook('book', log: false);
    await storage.deleteTranscript('talk');

    final payload = await service.decryptBackup(
      encryptedJson: file,
      password: 'a made-up password',
    );
    await storage.restoreBackupDataAtomically(payload.toJson());

    expect(storage.getLorebook('book')?.name, 'Realm');
    expect(storage.getTranscript('talk')?.name, 'talk.wav');
  });

  test('a restore keeps newer memories and does not double prompts', () async {
    Map<String, dynamic> memory(String id, String fact) => {
          'id': id,
          'fact': fact,
          'createdAt': DateTime.utc(2026).toIso8601String(),
        };
    await storage.saveSetting(AppConstants.localMemoryRecordsKey, [
      memory('old', 'as it is on the phone'),
      memory('new', 'learned after the backup'),
    ]);
    final prompts = storage.getSystemPrompts();

    await storage.restoreBackupDataAtomically({
      'memories': [memory('old', 'as it is in the backup')],
      'prompts': [
        for (final prompt in prompts)
          {
            'id': 'other-phone-${prompt.id}',
            'title': prompt.title,
            'content': prompt.content,
          },
      ],
    });

    final memories =
        storage.getSetting(AppConstants.localMemoryRecordsKey) as List;
    expect(
      {for (final item in memories) (item as Map)['id']: item['fact']},
      {'old': 'as it is in the backup', 'new': 'learned after the backup'},
    );
    expect(storage.getSystemPrompts(), hasLength(prompts.length));
  });

  group('what is newer on the phone stays', () {
    ChatMessage said(String text, int day) => ChatMessage(
          role: 'user',
          content: text,
          timestamp: DateTime(2026, 1, day),
        );
    ChatSession chat(String id, List<ChatMessage> messages) => ChatSession(
          id: id,
          title: id,
          model: 'm',
          createdAt: DateTime(2026),
          messages: messages,
        );
    Map<String, dynamic> note(String id, String text, int day) => {
          'id': id,
          'title': id,
          'content': text,
          'createdAt': DateTime.utc(2026).toIso8601String(),
          'updatedAt': DateTime.utc(2026, 1, day).toIso8601String(),
        };

    Project project(String name, int day) => Project(
          id: 'project',
          name: name,
          avatarSeed: 'av1_0123abcd',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026, 1, day),
        );

    Future<Map<String, dynamic>> backupThenChange() async {
      await storage.saveProject(project('Old name', 1));
      await storage.saveChatSession(chat('went-on', [said('one', 1)]));
      await storage.saveChatSession(
        chat('shortened', [said('one', 1), said('two', 2)]),
      );
      await storage.saveChatSession(chat('deleted', [said('one', 1)]));
      await storage.togglePin('went-on');
      await storage.togglePin('deleted');
      await storage.addTagToChat('went-on', 'old tag');
      await storage.addTagToChat('deleted', 'kept tag');
      await storage.toggleStarMessage('went-on', said('one', 1));
      await storage.saveMessageTemplate(
        {'id': 't1', 'title': 'first', 'content': 'a'},
      );
      await storage.saveSetting(AppConstants.localNotesKey, [
        note('edited', 'before', 1),
        note('gone', 'from the backup', 1),
      ]);
      await storage.saveSetting(
        '${AppConstants.rollingSummaryPrefixKey}went-on',
        'summary of the old part',
      );
      final backup = jsonDecode(jsonEncode(storage.exportBackupData())) as Map;

      await storage.saveProject(project('New name', 3));
      await storage.deleteChatSession('deleted');
      await storage
          .saveChatSession(chat('went-on', [said('one', 1), said('new', 5)]));
      await storage.saveChatSession(chat('shortened', [said('one', 1)]));
      await storage.togglePin('went-on');
      await storage.removeTagFromChat('went-on', 'old tag');
      await storage.addTagToChat('went-on', 'new tag');
      await storage.toggleStarMessage('went-on', said('one', 1));
      await storage.toggleStarMessage('went-on', said('one', 1));
      await storage.saveMessageTemplate(
        {'id': 't2', 'title': 'second', 'content': 'b'},
      );
      await storage.saveSetting(AppConstants.localNotesKey, [
        note('edited', 'after', 3),
        note('added', 'written after the backup', 3),
      ]);
      return Map<String, dynamic>.from(backup);
    }

    void check() {
      List<String> texts(String id) => [
            for (final message in storage.getChatSession(id)!.messages)
              message.content,
          ];
      expect(storage.getProject('project')?.name, 'New name');
      expect(texts('went-on'), ['one', 'new']);
      expect(texts('shortened'), ['one', 'two']);
      expect(texts('deleted'), ['one']);
      expect(storage.getPinnedChatIds(), ['deleted']);
      expect(storage.getTagsForChat('went-on'), ['new tag']);
      expect(storage.getTagsForChat('deleted'), ['kept tag']);
      expect(storage.getStarredMessages(), hasLength(1));
      expect(
        [for (final item in storage.getMessageTemplates()) item['id']],
        ['t1', 't2'],
      );
      expect(
        {
          for (final item in storage.getLocalNotes())
            item['id']: item['content'],
        },
        {
          'edited': 'after',
          'added': 'written after the backup',
          'gone': 'from the backup',
        },
      );
    }

    test('with an encrypted backup', () async {
      final backup = await backupThenChange();
      await storage.restoreBackupDataAtomically(backup);
      check();
    });

    test('with an old plain file', () async {
      final backup = await backupThenChange();
      await storage.importData(backup);
      check();
    });

    for (final (name, restore) in [
      (
        'encrypted',
        (Map<String, dynamic> data) => storage.restoreBackupDataAtomically(data)
      ),
      ('plain', (Map<String, dynamic> data) => storage.importData(data)),
    ]) {
      test('a chat that went on in both places comes back beside ($name)',
          () async {
        await storage.saveChatSession(
          chat('both', [said('one', 1), said('other phone', 9)]),
        );
        await storage.saveSetting(
          '${AppConstants.rollingSummaryPrefixKey}both',
          'summary from the other phone',
        );
        final backup = Map<String, dynamic>.from(
          jsonDecode(jsonEncode(storage.exportBackupData())) as Map,
        );
        await storage.saveChatSession(
          chat('both', [said('one', 1), said('this phone', 5)]),
        );
        await storage.saveSetting(
          '${AppConstants.rollingSummaryPrefixKey}both',
          'summary from this phone',
        );

        await restore(backup);
        await restore(backup);

        final chats = storage.getChatSessions().toList();
        expect(chats, hasLength(2));
        expect(storage.getChatSession('both')!.messages.last.content,
            'this phone');
        expect(
          storage.getSetting('${AppConstants.rollingSummaryPrefixKey}both'),
          'summary from this phone',
        );
        final beside = chats.singleWhere((chat) => chat.id != 'both');
        expect(beside.title, 'both (2)');
        expect(beside.messages.last.content, 'other phone');
      });
    }

    test('everything arrives on a new phone', () async {
      final backup = await backupThenChange();
      await storage.clearAllChats();
      await storage.saveSetting(AppConstants.localNotesKey, const []);
      await storage.saveSetting(AppConstants.messageTemplatesKey, const []);
      await storage.saveSetting(AppConstants.pinnedChatsKey, const []);
      await storage.restoreBackupDataAtomically(backup);
      expect(storage.getChatSessions(), hasLength(3));
      expect(storage.getPinnedChatIds(), ['went-on', 'deleted']);
      expect(storage.getTagsForChat('went-on'), ['old tag']);
      expect(storage.getStarredMessages(), hasLength(1));
      expect(storage.getLocalNotes(), hasLength(2));
      expect(storage.getMessageTemplates(), hasLength(1));
    });
  });
}
