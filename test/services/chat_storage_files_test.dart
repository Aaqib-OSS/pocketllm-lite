import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/utils/chat_images.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/services/record_box.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

String _picture(int seed) =>
    base64Encode(List.generate(300, (i) => (i * seed) % 256));

ChatSession _chat(String id, String image) => ChatSession(
      id: id,
      title: id,
      model: 'm',
      createdAt: DateTime(2026),
      messages: [
        ChatMessage(
          role: 'user',
          content: 'look',
          timestamp: DateTime(2026),
          images: [image],
        ),
      ],
    );

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('chat_storage_files');
  });

  tearDown(() async {
    ChatImages.directory = null;
    await Hive.close();
    await directory.delete(recursive: true);
  });

  group('ChatImages', () {
    setUp(() => ChatImages.directory = directory);

    test('gives back the picture it stored, and stores it once', () async {
      final ref = ChatImages.store(_picture(3));
      expect(ChatImages.isStored(ref), isTrue);
      expect(ChatImages.store('data:image/png;base64,${_picture(3)}'), ref);
      expect(ChatImages.store(ref), ref);
      expect(directory.listSync(), hasLength(1));
      expect(ChatImages.embed([ref]), [_picture(3)]);
      expect(await ChatImages.read(ref), base64Decode(_picture(3)));
    });

    test('keeps text that is not a picture and never leaves its folder', () {
      expect(ChatImages.store('not base64!'), 'not base64!');
      expect(ChatImages.bytes('${ChatImages.scheme}../secret'), isNull);
      expect(ChatImages.exists('${ChatImages.scheme}../secret'), isFalse);
    });

    test('a sweep keeps used pictures and new ones', () async {
      final used = ChatImages.store(_picture(3));
      final unused = ChatImages.store(_picture(5));
      await ChatImages.sweep({used});
      expect(ChatImages.exists(unused), isTrue);
      await ChatImages.sweep({used}, age: const Duration(seconds: -5));
      expect(ChatImages.exists(used), isTrue);
      expect(ChatImages.exists(unused), isFalse);
    });

    test('a picture used again counts as new', () async {
      final ref = ChatImages.store(_picture(3));
      File('${directory.path}/${ref.substring(ChatImages.scheme.length)}')
          .setLastModifiedSync(DateTime(2020));
      ChatImages.store(_picture(3));
      await ChatImages.sweep({});
      expect(ChatImages.exists(ref), isTrue);
    });
  });

  group('RecordBox', () {
    late Box box;
    const key = AppConstants.codeSessionsKey;

    setUp(() async {
      Hive.init(directory.path);
      box = await Hive.openBox('records');
    });

    test('writes only the items that changed', () async {
      final records = RecordBox(box);
      final a = {'id': 'a', 'n': 1};
      final b = {'id': 'b', 'n': 1};
      await records.write(key, [a, b]);
      final written = <Object?>[];
      final subscription = box.watch().listen((e) => written.add(e.key));
      await records.write(key, [
        a,
        {'id': 'b', 'n': 2},
      ]);
      await pumpEventQueue();
      expect(written, ['$key/b']);
      expect(records.read(key), [
        a,
        {'id': 'b', 'n': 2},
      ]);
      await subscription.cancel();
    });

    test('keeps the order and removes what is gone', () async {
      final records = RecordBox(box);
      final a = {'id': 'a'};
      final b = {'id': 'b'};
      await records.write(key, [a, b]);
      await records.write(key, [b, a]);
      expect(records.read(key), [b, a]);
      await records.write(key, [a]);
      expect(records.read(key), [a]);
      expect(box.containsKey('$key/b'), isFalse);
      await records.delete(key);
      expect(box.isEmpty, isTrue);
    });

    test('takes over what earlier versions kept in the settings', () async {
      final settings = await Hive.openBox('settings');
      await settings.putAll({
        key: [
          {'id': 'a'},
        ],
        AppConstants.pendingReplyKey: {'chatId': 'c'},
        AppConstants.chatDraftsKey: {'c': 'half a question'},
        'other': 1,
      });
      final records = RecordBox(box);
      await records.takeOver(settings);
      expect(records.read(key), [
        {'id': 'a'},
      ]);
      expect(records.read(AppConstants.pendingReplyKey), {'chatId': 'c'});
      expect(records.draft('c'), 'half a question');
      expect(settings.keys, ['other']);
    });

    test('taking over again keeps what is only here', () async {
      final settings = await Hive.openBox('settings');
      final records = RecordBox(box);
      await records.write(key, [
        {'id': 'a', 'n': 1},
        {'id': 'b'},
      ]);
      await settings.put(key, [
        {'id': 'c'},
        {'id': 'a', 'n': 2},
      ]);
      await records.takeOver(settings);
      expect(records.read(key), [
        {'id': 'c'},
        {'id': 'a', 'n': 2},
        {'id': 'b'},
      ]);
    });

    test('removes nothing from the settings when it cannot save', () async {
      final settings = await Hive.openBox('settings');
      await settings.putAll({
        key: [
          {'id': 'a'},
        ],
        AppConstants.chatDraftsKey: {'c': 'half a question'},
      });
      await box.close();
      await expectLater(
        RecordBox(box).takeOver(settings),
        throwsA(isA<HiveError>()),
      );
      expect(settings.keys, {key, AppConstants.chatDraftsKey});
    });
  });

  group('StorageService', () {
    late StorageService storage;

    setUp(() async {
      storage = StorageService();
      await storage.init(testPath: directory.path);
    });

    test('a saved chat holds a reference and an export the picture', () async {
      await storage.saveChatSession(_chat('c', _picture(3)));
      final image = storage.getChatSession('c')!.messages.single.images!.single;
      expect(ChatImages.isStored(image), isTrue);
      expect(ChatImages.embed([image]), [_picture(3)]);
    });

    test('a star on a reply shows, and a second tap takes it away', () async {
      final reply = ChatMessage(
        role: 'assistant',
        content: 'Peach.',
        timestamp: DateTime(2026, 12, 31, 12, 44, 1, 2, 3),
        avatarSeed: 'av1_0123abcd',
        tokensPerSecond: 3.9,
        citations: const [],
      );
      // What the chat reads at the moment it is told about a change.
      final shown = <bool>[];
      void listen() => shown.add(storage.isMessageStarred(reply));
      storage.starredMessagesListenable.addListener(listen);
      await storage.toggleStarMessage('c', reply);
      await storage.toggleStarMessage('c', reply);
      await storage.toggleStarMessage('c', reply);
      storage.starredMessagesListenable.removeListener(listen);
      expect(shown, [true, false, true]);
      expect(storage.getStarredMessages(), hasLength(1));

      // Every tap used to store the same reply once more.
      final settings = Hive.box(AppConstants.settingsBoxName);
      final stored = storage.getStarredMessages().single.toJson();
      await storage.saveSetting(AppConstants.starredMessagesKey, [
        stored,
        {...stored, 'id': 'second'},
        {...stored, 'id': 'third'},
      ]);
      expect(storage.getStarredMessages(), hasLength(1));

      await storage.toggleStarMessage('c', reply);
      expect(storage.isMessageStarred(reply), isFalse);
      expect(settings.get(AppConstants.starredMessagesKey), isEmpty);
    });

    test('moves the pictures of old chats and stars once', () async {
      final chats = Hive.box<ChatSession>(AppConstants.chatBoxName);
      final settings = Hive.box(AppConstants.settingsBoxName);
      await settings.delete(AppConstants.chatsTidiedKey);
      await chats.put('old', _chat('old', _picture(3)));
      await storage.toggleStarMessage(
        'old',
        chats.get('old')!.messages.single,
      );
      await storage.tidyUp();
      final message = storage.getChatSession('old')!.messages.single;
      expect(ChatImages.isStored(message.images!.single), isTrue);
      expect(storage.isMessageStarred(message), isTrue);
      expect(
        ChatImages.isStored(
          storage.getStarredMessages().single.message.images!.single,
        ),
        isTrue,
      );
      expect(settings.get(AppConstants.chatsTidiedKey), isTrue);
    });

    test('pictures stay in the chats until there is room to move them',
        () async {
      final chats = Hive.box<ChatSession>(AppConstants.chatBoxName);
      final settings = Hive.box(AppConstants.settingsBoxName);
      await settings.delete(AppConstants.chatsTidiedKey);
      await chats.put('old', _chat('old', _picture(3)));
      String image() =>
          storage.getChatSession('old')!.messages.single.images!.single;

      await storage.tidyUp(freeBytes: 100);
      expect(image(), _picture(3));
      expect(settings.get(AppConstants.chatsTidiedKey), isNull);

      await storage.tidyUp(freeBytes: 1 << 30);
      expect(ChatImages.isStored(image()), isTrue);
      expect(settings.get(AppConstants.chatsTidiedKey), isTrue);
    });

    test('drafts are kept per chat', () async {
      await storage.saveDraft('a', 'one');
      await storage.saveDraft('b', 'two');
      await storage.saveDraft('a', ' ');
      expect(storage.getDraft('a'), isNull);
      expect(storage.getDraft('b'), 'two');
      await storage.clearAllDrafts();
      expect(storage.getDraft('b'), isNull);
    });

    test('keeps the newest thousand activity entries', () async {
      final log = Hive.box(AppConstants.activityLogBoxName);
      await log.clear();
      await log.addAll([
        for (var i = 0; i < 1100; i++) {'action': '$i'},
      ]);
      await storage.tidyUp();
      final kept = storage.getActivityLogs();
      expect(kept, hasLength(1000));
      expect(kept.first['action'], '1099');
    });
  });
}
