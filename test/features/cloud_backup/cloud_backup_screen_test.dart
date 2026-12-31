import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/design_system/pocket_controls.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/cloud_backup/cloud_backup_controller.dart';
import 'package:pocketllm_lite/features/cloud_backup/data/cloud_error.dart';
import 'package:pocketllm_lite/features/cloud_backup/presentation/cloud_backup_screen.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/services/background_task_service.dart';
import 'package:pocketllm_lite/services/error_log_service.dart';
import 'package:pocketllm_lite/services/network_gateway.dart';
import 'package:pocketllm_lite/services/network_policy_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

import 'fake_supabase.dart';

Matcher _fails(CloudErrorKind kind) =>
    throwsA(isA<CloudError>().having((e) => e.kind, 'kind', kind));

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory home;
  late FakeSupabase server;
  late StorageService storage;
  late ErrorLogService errors;
  late ProviderContainer container;

  CloudBackupController cloud() => container.read(cloudBackupProvider.notifier);
  CloudBackupState now() => container.read(cloudBackupProvider);

  ProviderContainer newContainer() => ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          errorLogServiceProvider.overrideWithValue(errors),
          backgroundTaskServiceProvider
              .overrideWithValue(BackgroundTaskService()),
          cloudNetworkProvider
              .overrideWithValue(NetworkGateway(client: server.client())),
        ],
      );

  setUp(() async {
    home = Directory.systemTemp.createTempSync('blorple_cloud_ui');
    FlutterSecureStorage.setMockInitialValues({});
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => home.path,
    );
    server = FakeSupabase();
    errors = ErrorLogService.inMemory();
    storage = StorageService();
    await storage.init(testPath: home.path);
    NetworkPolicyService().init(storage);
    container = newContainer();
  });

  tearDown(() async {
    container.dispose();
    await Hive.close();
    home.deleteSync(recursive: true);
  });

  ChatSession chat(String id) => ChatSession(
        id: id,
        title: id,
        model: 'm',
        messages: [
          ChatMessage(role: 'user', content: id, timestamp: DateTime.utc(2026)),
        ],
        createdAt: DateTime.utc(2026),
      );

  Future<void> connect() =>
      cloud().connect('${FakeSupabase.url}', FakeSupabase.key);

  group('account', () {
    test('sign up, sign out, sign in again with only the password', () async {
      await storage.saveChatSession(chat('a'));
      await connect();
      expect(now().stage, CloudStage.signedOut);
      await cloud().logIn('me@test.dev', 'password', create: true);
      expect(now().stage, CloudStage.signedIn);
      expect(await cloud().syncNow(), isTrue);
      expect(now().lastSync, isNotNull);
      expect(server.rows('blorple_chats').length, 1);
      // The run itself is on record, with its own id.
      expect(server.rows('blorple_jobs').single['data'],
          containsPair('state', 'completed'));

      await cloud().signOut();
      expect(now().stage, CloudStage.signedOut);
      expect(storage.getChatSession('a'), isNotNull);

      // The app restarts: the project and the email are still known.
      container.dispose();
      container = newContainer();
      await cloud().load();
      expect(now().stage, CloudStage.signedOut);
      expect(now().connection!.email, 'me@test.dev');
      await expectLater(cloud().logIn('me@test.dev', 'wrong pass'),
          _fails(CloudErrorKind.wrongPassword));
      await cloud().logIn('me@test.dev', 'password');
      expect(await cloud().syncNow(), isTrue);
      expect(server.rows('blorple_chats').length, 1);
    });

    test('a phone from another account asks before mixing data', () async {
      await connect();
      await cloud().logIn('one@test.dev', 'password', create: true);
      await cloud().syncNow();
      await cloud().signOut();
      await expectLater(cloud().logIn('two@test.dev', 'password', create: true),
          _fails(CloudErrorKind.otherAccount));
      expect(now().stage, CloudStage.signedOut);
      await cloud().logIn('two@test.dev', 'password', mergeAccounts: true);
      expect(now().stage, CloudStage.signedIn);
    });

    test('an ended login keeps the project and says to log in', () async {
      await connect();
      await cloud().logIn('me@test.dev', 'password', create: true);
      server
        ..expireAccess()
        ..revokeRefresh();
      expect(await cloud().syncNow(), isFalse);
      expect(now().stage, CloudStage.signedOut);
      expect(now().error, CloudErrorKind.sessionExpired);
      await cloud().logIn('me@test.dev', 'password');
      expect(await cloud().syncNow(), isTrue);
    });

    test('an ended login is still shown after a restart', () async {
      await connect();
      await cloud().logIn('me@test.dev', 'password', create: true);
      expect(await cloud().syncNow(), isTrue);
      expect(now().isStopped(), isFalse);
      server
        ..expireAccess()
        ..revokeRefresh();
      await cloud().syncNow();

      container.dispose();
      container = newContainer();
      await cloud().load();
      expect(now().stage, CloudStage.signedOut);
      expect(now().error, CloudErrorKind.sessionExpired);
      expect(now().isStopped(), isTrue);

      await cloud().logIn('me@test.dev', 'password');
      await cloud().signOut();
      container.dispose();
      container = newContainer();
      await cloud().load();
      expect(now().isStopped(), isFalse, reason: 'signed out on purpose');
    });

    test('a paused project is reported once, until a backup works', () async {
      await connect();
      await cloud().logIn('me@test.dev', 'password', create: true);
      expect(await cloud().syncNow(), isTrue);
      expect(cloud().takeStopNotice(), isFalse);

      server.fault = (_) => http.Response('', 540);
      await cloud().syncNow();
      expect(now().error, CloudErrorKind.paused);
      expect(cloud().takeStopNotice(), isTrue);
      await cloud().syncNow();
      expect(cloud().takeStopNotice(), isFalse);

      server.fault = null;
      expect(await cloud().syncNow(), isTrue);
      expect(now().isStopped(), isFalse);
      server.fault = (_) => http.Response('', 540);
      await cloud().syncNow();
      expect(cloud().takeStopNotice(), isTrue);
    });

    test('no connection counts as stopped only after two days', () {
      final last = DateTime.utc(2026, 12, 1);
      final state = CloudBackupState(
        lastSync: last,
        error: CloudErrorKind.unreachable,
      );
      expect(state.isStopped(last.add(const Duration(days: 1))), isFalse);
      expect(state.isStopped(last.add(const Duration(days: 3))), isTrue);
    });

    test('missing tables are noticed when connecting', () async {
      server.hasSchema = false;
      await expectLater(connect(), _fails(CloudErrorKind.setupMissing));
      expect(now().stage, CloudStage.disconnected);
    });

    test('Strict Offline Mode sends nothing', () async {
      await connect();
      await cloud().logIn('me@test.dev', 'password', create: true);
      await storage.saveSetting(AppConstants.strictOfflineModeKey, true);
      server.requests.clear();
      expect(await cloud().syncNow(), isFalse);
      expect(now().error, CloudErrorKind.blocked);
      expect(server.requests, isEmpty);
      expect((await errors.getEntries()).single.message, contains('blocked'));
    });

    test('a sync does not cause the next one', () async {
      await connect();
      await cloud().logIn('me@test.dev', 'password', create: true);
      final changes = <void>[];
      final watch =
          storage.watchForBackup((key) => key == 'x').listen(changes.add);
      await cloud().syncNow();
      await cloud().syncNow();
      expect(changes, isEmpty);
      await watch.cancel();
    });
  });

  test('the SQL ships with the app and never drops data', () async {
    final sql = await CloudBackupController.loadSql();
    expect(sql, contains('enable row level security'));
    expect(sql.toLowerCase(), isNot(contains('drop table')));
  });

  group('screen', () {
    Future<void> open(WidgetTester tester, {Locale? locale}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      // Files opened under the test clock would never finish opening.
      await tester.runAsync(() => cloud().load());
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, __) => const CloudBackupScreen()),
          GoRoute(
            path: '/onboarding',
            builder: (_, __) => const Scaffold(body: Text('welcome page')),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await settle(tester, finder: find.byType(PocketActionButton));
    }

    testWidgets('asks first, then explains a refused key', (tester) async {
      await open(tester);
      expect(find.text('Do you have a Supabase project?'), findsOneWidget);
      await tester.tap(find.text('Yes, connect it'));
      await settle(tester);
      // The token stays hidden and email confirmation is off by default.
      expect(
          tester.widgetList<TextField>(find.byType(TextField)).last.obscureText,
          isTrue);
      await tester.tap(find.text('By hand'));
      await settle(tester);
      await tester.enterText(
          find.byType(TextField).first, '${FakeSupabase.url}');
      await tester.enterText(find.byType(TextField).last, 'sb_secret_abc123');
      await tapLive(tester, find.text('Connect'));
      await settle(tester);
      expect(find.textContaining('That is a secret key'), findsOneWidget);
      expect(server.requests, isEmpty);
    });

    testWidgets('signs up, backs up, and signs out to the welcome page',
        (tester) async {
      await tester.runAsync(connect);
      await open(tester);
      expect(find.text(FakeSupabase.url.host), findsOneWidget);
      await tester.tap(find.text('Sign up').first);
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, 'me@test.dev');
      await tester.enterText(find.byType(TextField).last, 'password');
      await tapLive(tester, find.text('Sign up').last);
      await settle(tester, finder: find.textContaining('Backed up'));
      expect(find.textContaining('Backed up'), findsOneWidget);
      expect(find.text('View your data in Supabase'), findsOneWidget);
      expect(find.text('Unlock saved API keys'), findsNothing);

      await tapLive(tester, find.text('Sign out'));
      await settle(tester);
      await tapLive(tester, find.text('Sign out').last);
      await settle(tester, finder: find.text('welcome page'));
      expect(find.text('welcome page'), findsOneWidget);
      expect(
        storage.getSetting(AppConstants.cinematicOnboardingCompletedKey),
        isFalse,
      );
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('fits a small phone with large text in $locale',
          (tester) async {
        await tester.runAsync(connect);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await open(tester, locale: locale);
        expect(tester.takeException(), isNull);
      });
    }
  });

  test('every language has every string', () {
    Set<String> keys(String code) => (jsonDecode(
          File('lib/l10n/app_$code.arb').readAsStringSync(),
        ) as Map)
            .keys
            .cast<String>()
            .where((key) => key.startsWith('cloud'))
            .toSet();
    final english = keys('en');
    for (final code in ['es', 'zh', 'ja', 'ko', 'hi']) {
      expect(keys(code), english, reason: code);
    }
  });
}

/// A tap whose work runs in real time, since the test clock never finishes
/// reading or writing a file.
Future<void> tapLive(WidgetTester tester, Finder finder) =>
    tester.runAsync(() => tester.tap(finder));

/// Lets real storage and the key derivation finish between frames, for a
/// moment or until [finder] shows something.
Future<void> settle(WidgetTester tester, {Finder? finder}) async {
  // A loaded machine can take far longer than a few seconds to derive the key.
  for (var i = 0; i < 1500; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 80));
    if (i >= 8 && (finder == null || finder.evaluate().isNotEmpty)) return;
  }
}
