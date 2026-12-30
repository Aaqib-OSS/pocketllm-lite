import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/utils/chat_images.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/cloud_backup/data/cloud_account_store.dart';
import 'package:pocketllm_lite/features/cloud_backup/data/cloud_collections.dart';
import 'package:pocketllm_lite/features/cloud_backup/data/cloud_connection.dart';
import 'package:pocketllm_lite/features/cloud_backup/data/cloud_error.dart';
import 'package:pocketllm_lite/features/cloud_backup/data/cloud_sync_engine.dart';
import 'package:pocketllm_lite/features/cloud_backup/data/cloud_sync_state.dart';
import 'package:pocketllm_lite/features/cloud_backup/data/cloud_vault_store.dart';
import 'package:pocketllm_lite/features/cloud_backup/data/supabase_client.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/services/background_task_service.dart';
import 'package:pocketllm_lite/services/error_log_service.dart';
import 'package:pocketllm_lite/services/network_gateway.dart';
import 'package:pocketllm_lite/services/reply_run_log.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

import 'fake_supabase.dart';

/// Set to run the same tests against a real Postgres, for example
/// `--dart-define=SUPABASE_TEST_URL=http://127.0.0.1:54999`.
const _liveUrl = String.fromEnvironment('SUPABASE_TEST_URL');

/// A phone: its own Hive folder, documents and secure storage. Hive is global,
/// so only one phone is switched on at a time.
class Phone {
  Phone(this.name, this.server);

  final String name;
  final FakeSupabase server;
  late final Directory home =
      Directory.systemTemp.createTempSync('blorple_$name');
  Map<String, String> secrets = {};

  late StorageService storage;
  late VectorStoreService documents;
  late CloudSyncState state;
  late SupabaseClient client;
  final busy = <String>{};

  Future<void> on() async {
    await Hive.close();
    FlutterSecureStorage.setMockInitialValues(secrets);
    storage = StorageService();
    await storage.init(testPath: home.path);
    await ReplyRunLog.open();
    documents = VectorStoreService();
    await documents.init();
    state = await CloudSyncState.open();
    client = SupabaseClient(
      connection: CloudConnection(
        url: _liveUrl.isEmpty ? FakeSupabase.url : Uri.parse(_liveUrl),
        key: FakeSupabase.key,
      ),
      network:
          NetworkGateway(client: _liveUrl.isEmpty ? server.client() : null),
      session: await const CloudAccountStore().readSession(),
      onSession: const CloudAccountStore().writeSession,
    );
  }

  Future<void> off() async {
    secrets = await const FlutterSecureStorage().readAll();
    await Hive.close();
  }

  CloudVaultStore get vaults =>
      CloudVaultStore(client, const CloudAccountStore(), state,
          iterations: 1000);

  Future<void> logIn(String email, String password,
      {bool create = false}) async {
    create
        ? await client.signUp(email, password)
        : await client.signIn(email, password);
    await state.bind('test/${client.session!.userId}');
    await vaults.open(password);
  }

  Future<CloudSyncReport> sync({bool allowMassDelete = false}) async {
    final engine = await engineNow();
    return engine.run(allowMassDelete: allowMassDelete);
  }

  Future<CloudSyncEngine> engineNow() async => CloudSyncEngine(
        client: client,
        state: state,
        collections: buildCloudCollections(
          storage: storage,
          documents: documents,
          errors: ErrorLogService.inMemory(),
          tasks: BackgroundTaskService(),
          secure: const FlutterSecureStorage(),
          documentsDirectory: home,
          client: client,
          vault: await vaults.openSaved(),
          isChatBusy: busy.contains,
          isCodeBusy: () => false,
          deviceId: state.deviceId,
          device: {'platform': name},
          syncJobs: () => state.jobs,
        ),
      );
}

final _day = DateTime.utc(2026, 12, 21, 9);

ChatMessage _say(String role, String text, {List<String>? images}) =>
    ChatMessage(role: role, content: text, timestamp: _day, images: images);

ChatSession _chat(String id, String title, List<ChatMessage> messages) =>
    ChatSession(
      id: id,
      title: title,
      model: 'llama3.2:3b',
      messages: messages,
      createdAt: _day,
    );

var _accounts = 0;

void main() {
  late FakeSupabase server;
  late Phone one;
  late Phone two;
  late String email;
  const password = 'correct horse';

  setUp(() async {
    server = FakeSupabase();
    one = Phone('one', server);
    two = Phone('two', server);
    email = 'me${DateTime.now().microsecondsSinceEpoch}${_accounts++}@test.dev';
    await one.on();
    await one.logIn(email, password, create: true);
  });

  tearDown(() async {
    await Hive.close();
    for (final phone in [one, two]) {
      phone.home.deleteSync(recursive: true);
    }
  });

  Future<void> switchTo(Phone phone) async {
    await (phone == one ? two : one).off();
    await phone.on();
    if (phone.client.session == null) await phone.logIn(email, password);
  }

  Future<List<Map<String, dynamic>>> backup(String table) =>
      one.client.select(table, {'select': 'id,data,deleted', 'limit': '1000'});

  test('a new phone gets everything back', () async {
    final picture = base64Encode(
      Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
        ...List.generate(200, (i) => i),
      ]),
    );
    await one.storage.saveChatSession(
      _chat('chat-1', 'Trip 🏔️ "plan"', [
        _say('user', 'Look\u0000 at this \ud83d', images: [picture]),
        ChatMessage(
          role: 'assistant',
          content: 'Nice.',
          timestamp: _day,
          thinkingContent: 'hmm',
          tokensPerSecond: 12.5,
          isEdited: true,
        ),
      ]),
    );
    await one.storage.saveSetting(AppConstants.profileNameKey, 'Asha');
    await one.storage.saveSetting(AppConstants.themeModeKey, 'dark');
    await one.storage.saveSetting(AppConstants.fontSizeKey, 18.0);
    await one.storage.saveSetting('model_settings_llama3.2:3b', {'topK': 7});
    await one.storage.saveSetting(AppConstants.strictOfflineModeKey, false);
    await one.storage.saveSetting(AppConstants.chatDraftsKey, {'x': 'secret'});
    await one.storage.saveSetting(AppConstants.localMemoryRecordsKey, [
      {'id': 'm1', 'fact': 'Likes tea'},
    ]);
    await one.storage.saveSetting(AppConstants.codeSessionsKey, [
      {
        'id': 'code-1',
        'title': 'Fix login',
        'engine': 'pi',
        'messages': [
          {'id': 'a', 'role': 'user', 'content': 'go'},
          {'id': 'b', 'role': 'assistant', 'content': 'done'},
        ],
      },
    ]);
    await one.documents.storeDocument(
      IngestedDocument(
        id: 'doc-1',
        title: 'Manual',
        filename: 'manual.txt',
        totalChunks: 2,
        sizeBytes: 9,
        ingestedAt: _day,
      ),
      const [
        DocumentChunk(
            id: 'c0', documentId: 'doc-1', content: 'alpha', index: 0),
        DocumentChunk(id: 'c1', documentId: 'doc-1', content: 'beta', index: 1),
      ],
      [
        [0.5, 0.25],
        [1, -1],
      ],
    );
    final recording = File('${one.home.path}/audio/note.m4a')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.generate(5000, (i) => i % 251));
    const secure = FlutterSecureStorage();
    await secure.write(key: 'hf_access_token', value: 'hf_topsecretvalue');
    await secure.write(key: 'chatgpt_siwc_tokens_v1', value: 'never-upload');
    await one.sync();

    final stored = await backup('blorple_secrets');
    expect(stored.map((row) => row['id']), ['hf_access_token']);
    expect(jsonEncode(stored), isNot(contains('topsecret')));
    expect(
      server.requests.map((r) => r.body).join(),
      isNot(anyOf(contains('topsecret'), contains('never-upload'))),
    );

    await switchTo(two);
    final report = await two.sync();
    expect(report.unreadable, 0);
    final chat = two.storage.getChatSession('chat-1')!;
    expect(chat.title, 'Trip 🏔️ "plan"');
    expect(chat.messages.first.content, 'Look\uFFFD at this \uFFFD');
    expect(ChatImages.embed(chat.messages.first.images!), [picture]);
    expect(chat.messages.last.thinkingContent, 'hmm');
    expect(chat.messages.last.tokensPerSecond, 12.5);
    expect(chat.messages.last.isEdited, isTrue);
    expect(two.storage.getSetting(AppConstants.profileNameKey), 'Asha');
    expect(two.storage.getSetting(AppConstants.themeModeKey), 'dark');
    expect(two.storage.getSetting(AppConstants.fontSizeKey), 18.0);
    expect(two.storage.getSetting('model_settings_llama3.2:3b'), {'topK': 7});
    expect(two.storage.getSetting(AppConstants.strictOfflineModeKey), isNull);
    expect(two.storage.getSetting(AppConstants.chatDraftsKey), isNull);
    expect(
      (two.storage.getSetting(AppConstants.localMemoryRecordsKey) as List)
          .single['fact'],
      'Likes tea',
    );
    final session =
        (two.storage.getSetting(AppConstants.codeSessionsKey) as List).single
            as Map;
    expect(
        (session['messages'] as List).map((m) => m['content']), ['go', 'done']);
    final chunks = await two.documents.exportChunks('doc-1');
    expect(chunks.map((c) => c.chunk['content']), ['alpha', 'beta']);
    expect(chunks.first.vector, [0.5, 0.25]);
    expect(
      File('${two.home.path}/audio/note.m4a').readAsBytesSync(),
      recording.readAsBytesSync(),
    );
    expect(await const FlutterSecureStorage().read(key: 'hf_access_token'),
        'hf_topsecretvalue');

    // Restoring is not a change: the next run has nothing to send.
    final again = await two.sync();
    expect((again.uploaded, again.restored, again.deleted, again.copies),
        (0, 0, 0, 0));
    await switchTo(one);
    final back = await one.sync();
    expect((back.deleted, back.copies), (0, 0));
    // Built-in prompts exist once, although each phone made its own.
    final prompts = one.storage.getSystemPrompts().map((p) => p.title);
    expect(prompts.toSet().length, prompts.length);
    expect((await one.sync()).uploaded, 0);
  });

  test('a longer chat sends only its new messages', () async {
    final first = [for (var i = 0; i < 120; i++) _say('user', 'message $i')];
    await one.storage.saveChatSession(_chat('c', 'Long', first));
    await one.sync();
    server.requests.clear();
    await one.storage.saveChatSession(
      _chat('c', 'Long', [...first, _say('assistant', 'the new one')]),
    );
    expect((await one.sync()).uploaded, 1);
    final sent = server.requests.map((r) => r.body).join();
    if (_liveUrl.isEmpty) {
      expect(sent, contains('the new one'));
      expect(sent, isNot(contains('message 5')));
    }
    await switchTo(two);
    await two.sync();
    expect(two.storage.getChatSession('c')!.messages.length, 121);
    // Cutting it short removes the rest from the backup too.
    await two.storage.saveChatSession(_chat('c', 'Long', first.sublist(0, 3)));
    await two.sync();
    await switchTo(one);
    await one.sync();
    expect(one.storage.getChatSession('c')!.messages.length, 3);
  });

  group('when both phones changed', () {
    setUp(() async {
      await one.storage
          .saveChatSession(_chat('c', 'Plan', [_say('user', 'a')]));
      await one.storage.saveSetting(AppConstants.themeModeKey, 'light');
      await one.sync();
      await switchTo(two);
      await two.sync();
      await two.storage.saveChatSession(
          _chat('c', 'Plan', [_say('user', 'a'), _say('assistant', 'two')]));
      await two.storage.saveSetting(AppConstants.themeModeKey, 'dark');
      await two.sync();
      await switchTo(one);
      await one.storage.saveChatSession(
          _chat('c', 'Plan', [_say('user', 'a'), _say('assistant', 'one')]));
      await one.storage.saveSetting(AppConstants.themeModeKey, 'system');
    });

    test('both versions of a chat are kept', () async {
      expect((await one.sync()).copies, 1);
      final chats = one.storage.getChatSessions();
      expect(one.storage.getChatSession('c')!.messages.last.content, 'two');
      final copy = chats.singleWhere((chat) => chat.id != 'c');
      expect(copy.title, 'Plan (2)');
      expect(copy.messages.last.content, 'one');
      await switchTo(two);
      await two.sync();
      expect(two.storage.getChatSessions().length, 2);
      expect((await two.sync()).copies, 0);
    });

    test('the newest change to a setting wins everywhere', () async {
      await one.sync();
      expect(one.storage.getSetting(AppConstants.themeModeKey), 'system');
      await switchTo(two);
      await two.sync();
      expect(two.storage.getSetting(AppConstants.themeModeKey), 'system');
    });

    test('a chat that is being answered waits', () async {
      one.busy.add('c');
      final report = await one.sync();
      expect(report.waiting, {'c'});
      expect(one.storage.getChatSession('c')!.messages.last.content, 'one');
      one.busy.clear();
      expect((await one.sync()).copies, 1);
    });
  });

  test('deleting follows, but a changed chat survives', () async {
    for (final id in ['gone', 'kept']) {
      await one.storage.saveChatSession(_chat(id, id, [_say('user', id)]));
    }
    await one.sync();
    await switchTo(two);
    await two.sync();
    await two.storage.deleteChatSession('gone');
    await two.storage.deleteChatSession('kept');
    await two.sync();
    await switchTo(one);
    await one.storage.saveChatSession(
        _chat('kept', 'kept', [_say('user', 'kept'), _say('user', 'more')]));
    await one.sync();
    expect(one.storage.getChatSession('gone'), isNull);
    expect(one.storage.getChatSession('kept')!.messages.length, 2);
    await switchTo(two);
    await two.sync();
    expect(two.storage.getChatSession('kept')!.messages.length, 2);
  });

  test('losing most chats asks before deleting the backup', () async {
    for (var i = 0; i < 12; i++) {
      await one.storage
          .saveChatSession(_chat('c$i', 'c$i', [_say('user', 'x')]));
    }
    await one.sync();
    await one.storage.clearAllChats();
    await expectLater(
      one.sync(),
      throwsA(isA<CloudError>()
          .having((e) => e.kind, 'kind', CloudErrorKind.massDelete)
          .having((e) => e.detail, 'count', '12')),
    );
    expect((await backup('blorple_chats')).where((r) => r['deleted'] == true),
        isEmpty);

    await (await one.engineNow()).keepMissing();
    await one.sync();
    expect(one.storage.getChatSessions().length, 12);

    await one.storage.clearAllChats();
    expect((await one.sync(allowMassDelete: true)).deleted, 12);
    expect((await backup('blorple_chats')).every((r) => r['deleted'] == true),
        isTrue);
  });

  test('a picture leaves the backup with its last chat', () async {
    final picture = base64Encode(List.generate(300, (i) => i % 256));
    for (final id in ['a', 'b']) {
      await one.storage.saveChatSession(_chat(id, id, [
        _say('user', 'pic', images: [picture])
      ]));
    }
    await one.sync();
    Future<int> live() async => (await backup('blorple_files'))
        .where((row) => row['deleted'] != true)
        .length;
    expect(await live(), 1);
    await one.storage.deleteChatSession('a');
    await one.sync();
    expect(await live(), 1);
    await one.storage.deleteChatSession('b');
    await one.sync();
    expect(await live(), 0);
    if (_liveUrl.isEmpty) expect(server.files, isEmpty);
  });

  test('a file name from the backup cannot leave its folder', () async {
    for (final id in ['audio/../../evil.txt', r'audio/..\evil', 'other/x']) {
      await one.client.upsert('blorple_files', [
        {
          'id': id,
          'data': {'sha256': 'a' * 64},
          'hash': '',
          'base_rev': 0,
          'deleted': false,
          'device_id': 'x',
        },
      ]);
    }
    expect((await one.sync()).unreadable, 3);
    expect(
      one.home.listSync(recursive: true).where((f) => f.path.contains('evil')),
      isEmpty,
    );
    // And they are neither repaired nor deleted by this phone.
    await one.sync();
    expect((await backup('blorple_files')).length, 3);
  });

  test('a changed password can still open saved keys', () async {
    await const FlutterSecureStorage()
        .write(key: 'hf_access_token', value: 'hf_1');
    await one.sync();
    // The phone that still holds the key locks it with the new password.
    await one.vaults.open('new password');
    await one.off();
    await two.on();
    await expectLater(
      two.logIn(email, password),
      throwsA(isA<CloudError>()
          .having((e) => e.kind, 'kind', CloudErrorKind.vaultLocked)),
    );
    // Until it is opened, this phone leaves the keys alone.
    await two.sync();
    expect(await backup('blorple_secrets'), hasLength(1));
    await two.vaults.unlock('new password');
    await two.sync();
    expect(await const FlutterSecureStorage().read(key: 'hf_access_token'),
        'hf_1');
    // Starting over drops keys nobody can read and keeps this phone's.
    await two.vaults.replace('third password');
    await two.sync();
    await switchTo(one);
    expect(await one.vaults.openSaved(), isNull);
    await one.vaults.unlock('third password');
    expect((await one.sync()).unreadable, 0);
  });

  group('trouble on the way', () {
    test('an expired login renews itself once', () async {
      await one.storage.saveChatSession(_chat('c', 'c', [_say('user', 'x')]));
      server.expireAccess();
      expect((await one.sync()).uploaded, greaterThan(0));
      final renewed =
          server.requests.where((r) => r.path.endsWith('/token')).length;
      expect(renewed, 1);
    });

    test('an ended login asks to sign in again', () async {
      server
        ..expireAccess()
        ..revokeRefresh();
      await expectLater(
        one.sync(),
        throwsA(isA<CloudError>()
            .having((e) => e.kind, 'kind', CloudErrorKind.sessionExpired)),
      );
    });

    test('a stopped upload carries on where it was', () async {
      for (var i = 0; i < 6; i++) {
        await one.storage
            .saveChatSession(_chat('c$i', 'c$i', [_say('user', 'x')]));
      }
      var pushes = 0;
      server.fault = (request) =>
          request.url.path.endsWith('blorple_push_chat') && ++pushes > 3
              ? http.Response('<html>502</html>', 502)
              : null;
      await expectLater(
        one.sync(),
        throwsA(isA<CloudError>().having((e) => e.isTemporary, 'again', true)),
      );
      server.fault = null;
      expect(server.rows('blorple_chats').length, 3);
      server.requests.clear();
      await one.sync();
      expect(server.rows('blorple_chats').length, 6);
      expect(
        server.requests
            .where((r) => r.path.endsWith('blorple_push_chat'))
            .length,
        3,
      );
    });

    test('a write that raced another phone is settled in the same run',
        () async {
      await one.storage.saveChatSession(_chat('c', 'c', [_say('user', 'x')]));
      await one.sync();
      await one.storage.saveChatSession(
          _chat('c', 'c', [_say('user', 'x'), _say('user', 'mine')]));
      var raced = false;
      server.fault = (request) {
        if (!raced && request.url.path.endsWith('blorple_push_chat')) {
          raced = true;
          final row = server.rows('blorple_chats').single;
          row['rev'] = (row['rev'] as int) + 1000;
          row['data'] = {...row['data'] as Map, 'title': 'theirs'};
          row['hash'] = 'theirs';
        }
        return null;
      };
      expect((await one.sync()).copies, 1);
      expect(one.storage.getChatSession('c')!.title, 'theirs');
      expect(one.storage.getChatSessions().length, 2);
    });

    test('a file that is too large does not hold up the rest', () async {
      File('${one.home.path}/audio/big.wav')
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.filled(900, 1));
      await one.storage.saveChatSession(_chat('c', 'c', [_say('user', 'x')]));
      server.fault = (request) =>
          request.url.path.startsWith('/storage') && request.method == 'POST'
              ? http.Response(
                  '{"statusCode":"413","message":"Payload too large"}', 400)
              : null;
      expect((await one.sync()).tooLarge, 1);
      expect(server.rows('blorple_chats').length, 1);
      server.requests.clear();
      expect((await one.sync()).tooLarge, 0);
      expect(server.requests.where((r) => r.path.contains('audio')), isEmpty);
    });

    test('a full project says so', () async {
      await one.storage.saveChatSession(_chat('c', 'c', [_say('user', 'x')]));
      server.fault = (request) =>
          request.method == 'POST' && request.url.path.contains('push_chat')
              ? http.Response('{"code":"25006","message":"read-only"}', 400)
              : null;
      await expectLater(
        one.sync(),
        throwsA(isA<CloudError>()
            .having((e) => e.kind, 'kind', CloudErrorKind.storageFull)),
      );
    });
  }, skip: _liveUrl.isEmpty ? false : 'Needs the in-memory server');
}
