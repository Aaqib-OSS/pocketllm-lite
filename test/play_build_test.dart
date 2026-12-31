import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pocketllm_lite/core/build_config.dart';
import 'package:pocketllm_lite/core/constants/legal_constants.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/router.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/design_system/pages/app_pages.dart';
import 'package:pocketllm_lite/features/error_log/presentation/report_bug_sheet.dart';
import 'package:pocketllm_lite/features/media/presentation/screens/image_studio_screen.dart';
import 'package:pocketllm_lite/features/media/presentation/screens/image_studio_soon_screen.dart';
import 'package:pocketllm_lite/features/model_browser/domain/hf_model.dart';
import 'package:pocketllm_lite/features/model_browser/providers/model_browser_provider.dart';
import 'package:pocketllm_lite/features/settings/presentation/screens/settings_category_screens.dart';
import 'package:pocketllm_lite/features/settings/settings_screen.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/services/huggingface_service.dart';
import 'package:pocketllm_lite/services/network_policy_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/update_service.dart';

class _Storage extends StorageService {
  @override
  dynamic getSetting(String key, {dynamic defaultValue}) => defaultValue;
}

class _NoHub extends HuggingFaceService {
  @override
  Future<List<HFModel>> searchModels({
    String query = '',
    int limit = 40,
    String sort = 'downloads',
    String? library = 'gguf',
    String? filter,
    String? author,
  }) async =>
      const [];
}

class _FakeContext extends Fake implements BuildContext {}

class _FakeState extends Fake implements GoRouterState {}

/// Runs in both kinds of build. CI runs it a second time with
/// `--dart-define=STORE=play`.
void main() {
  const updater = BuildConfig.updaterAvailable;
  final shown = updater ? findsOneWidget : findsNothing;

  testWidgets('update rows appear only outside Google Play', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'Blorple',
      packageName: 'app.blorple.android',
      version: '1.0.68',
      buildNumber: '68',
      buildSignature: '',
    );
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(_Storage())],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.lightTheme,
          home: const SystemToolsSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Auto-check for Updates'), shown);
    expect(find.text('Check for Updates Now'), shown);
    expect(find.text('View Releases on GitHub'), shown);
    expect(find.text('System & Updates'), shown);
    expect(find.text('v1.0.68 (68)'), findsOneWidget);
  });

  test('the privacy policy describes the updater only where there is one', () {
    expect(
      LegalConstants.privacyPolicy.contains('api.github.com'),
      updater,
    );
    expect(
      LegalConstants.privacyPolicy.toLowerCase().contains('update check'),
      updater,
    );
  });

  test('the legal texts link to GitHub only outside Google Play', () {
    for (final text in [
      LegalConstants.privacyPolicy,
      LegalConstants.aboutApp,
      LegalConstants.termsOfService,
    ]) {
      if (!updater) expect(text.toLowerCase(), isNot(contains('github')));
      expect(text, isNot(contains(r'$_')));
    }
    expect(
      LegalConstants.aboutApp.contains('github.com/blorpleapp/blorple'),
      updater,
    );
    expect(LegalConstants.aboutApp, contains('Prashant Choudhary'));
  });

  testWidgets('a bug report goes to GitHub only outside Google Play',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showReportBugSheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Open GitHub issue'), shown);
    expect(find.text('Share with error log'), findsOneWidget);
  });

  test('skills install from GitHub only outside Google Play', () {
    expect(NetworkPolicyService.test().isGithubSkillsEnabled, updater);
  });

  test('a Google Play build never asks GitHub for a release', () async {
    final result = await UpdateService().checkForUpdates(force: true);
    expect(result.updateAvailable, isFalse);
    expect(result.error, isNull);
  }, skip: updater);

  testWidgets('the Phone Control app is offered only outside Google Play',
      (tester) async {
    tester.view.physicalSize = const Size(400, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(_Storage())],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.lightTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Phone control'), shown);
  });

  test('the Google Play build has the Image Studio page without the tool', () {
    expect(BuildConfig.imageStudioAvailable, !BuildConfig.isPlayBuild);
    expect(appPages.any((page) => page.route == '/image-studio'), isTrue);

    final container = ProviderContainer(
      overrides: [storageServiceProvider.overrideWithValue(_Storage())],
    );
    addTearDown(container.dispose);
    final route = container
        .read(routerProvider)
        .configuration
        .routes
        .whereType<GoRoute>()
        .singleWhere((route) => route.path == '/image-studio');
    expect(
      route.builder!(_FakeContext(), _FakeState()),
      BuildConfig.imageStudioAvailable
          ? isA<ImageStudioScreen>()
          : isA<ImageStudioSoonScreen>(),
    );
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('the Image Studio page fits with large text in $locale',
        (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const ImageStudioSoonScreen(),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(locale);
      expect(tester.takeException(), isNull);
      expect(find.text(l10n.imageStudioSoonTitle), findsOneWidget);
      expect(find.text(l10n.imageStudioSoonBody), findsOneWidget);
    });
  }

  test('image models are offered only with Image Studio', () async {
    final container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(_Storage()),
        huggingFaceServiceProvider.overrideWithValue(_NoHub()),
      ],
    );
    addTearDown(container.dispose);
    final browser = container.read(modelBrowserProvider.notifier);
    // Its own first search starts in a microtask and would replace this one.
    await Future<void>.delayed(Duration.zero);
    await browser.searchModels('');
    expect(
      container.read(modelBrowserProvider).models.any((m) => m.isImageGen),
      BuildConfig.imageStudioAvailable,
    );
  });

  test('no build of Blorple holds an accessibility service', () {
    final files = [
      for (final folder in [
        'android/app/src',
        'packages/blorple_shared/kotlin'
      ])
        ...Directory(folder).listSync(recursive: true).whereType<File>().where(
              (file) => file.path.endsWith('.kt') || file.path.endsWith('.xml'),
            ),
    ];
    for (final file in files) {
      expect(
        file.readAsStringSync(),
        isNot(anyOf(
          contains('BIND_ACCESSIBILITY_SERVICE'),
          // The class: asking Android which services are on is not one.
          matches(RegExp(r'\bAccessibilityService\b')),
        )),
        reason: file.path,
      );
    }
  });
}
