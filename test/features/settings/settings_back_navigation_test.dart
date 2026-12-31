import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/features/cloud_backup/cloud_backup_controller.dart';
import 'package:pocketllm_lite/features/cloud_backup/data/cloud_error.dart';
import 'package:pocketllm_lite/features/settings/presentation/screens/docs_screen.dart';
import 'package:pocketllm_lite/features/settings/settings_screen.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _MemSettingsStorage extends StorageService {
  final Map<String, dynamic> _settings = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      _settings.containsKey(key) ? _settings[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    _settings[key] = value;
  }

  @override
  Future<void> deleteSetting(String key) async {
    _settings.remove(key);
  }
}

class _FixedBackup extends CloudBackupController {
  _FixedBackup(this.fixed);

  final CloudBackupState fixed;

  @override
  CloudBackupState build() => fixed;
}

void main() {
  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Blorple',
      packageName: 'app.blorple.android',
      version: '1.0.68',
      buildNumber: '4068',
      buildSignature: '',
    );
  });

  Widget buildApp(GoRouter router, StorageService storage) {
    return ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
  }

  for (final (error, label) in [
    (CloudErrorKind.paused, findsOneWidget),
    (null, findsNothing),
  ]) {
    testWidgets('Settings marks a backup with error $error', (tester) async {
      tester.view.physicalSize = const Size(800, 12000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(_MemSettingsStorage()),
            cloudBackupProvider.overrideWith(
              () => _FixedBackup(
                CloudBackupState(lastSync: DateTime.now(), error: error),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Supabase backup'), findsOneWidget);
      expect(find.text('Stopped'), label);
    });
  }

  testWidgets(
      'system back on pushed SettingsScreen pops to /chat without crash',
      (tester) async {
    final storage = _MemSettingsStorage();
    final router = GoRouter(
      initialLocation: '/chat',
      routes: [
        GoRoute(
          path: '/chat',
          builder: (_, __) => const Scaffold(body: Text('Chat Home')),
        ),
        GoRoute(
          path: '/settings',
          builder: (_, __) => const SettingsScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(buildApp(router, storage));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    router.push('/settings');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.text('Chat Home'), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);
  });

  testWidgets('system back on root SettingsScreen falls back to /chat',
      (tester) async {
    final storage = _MemSettingsStorage();
    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(
          path: '/chat',
          builder: (_, __) => const Scaffold(body: Text('Chat Home')),
        ),
        GoRoute(
          path: '/settings',
          builder: (_, __) => const SettingsScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(buildApp(router, storage));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.text('Chat Home'), findsOneWidget);
  });

  testWidgets('system back on pushed Docs screen pops cleanly', (tester) async {
    final storage = _MemSettingsStorage();
    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(
          path: '/settings',
          builder: (_, __) => const Scaffold(body: Text('Settings Root')),
          routes: [
            GoRoute(
              path: 'docs',
              builder: (_, __) => const Docs(),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(buildApp(router, storage));
    await tester.pumpAndSettle();

    router.push('/settings/docs');
    await tester.pumpAndSettle();
    expect(find.byType(Docs), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Settings Root'), findsOneWidget);
  });
}
