import 'dart:io';

import 'package:blorple_shared/app_update.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/connected_apps/connected_apps_provider.dart';
import 'package:pocketllm_lite/features/connected_apps/phone_control_app.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/services/intent_action_service.dart';
import 'package:pocketllm_lite/services/update_service.dart';

class _Phone extends PlatformIntentActionService {
  _Phone({required this.installed, required this.isOn});

  bool installed;
  bool isOn;
  final opened = <String>[];

  @override
  Future<Map<String, String>> apps() async =>
      {if (installed) 'app.blorple.control': 'Phone Control'};

  @override
  Future<bool> phoneControlIsOn() async => isOn;

  @override
  Future<AppOpened> openApp(String package, {String search = ''}) async {
    opened.add(package);
    return AppOpened.opened;
  }

  @override
  Future<bool> openPhoneHistory() async {
    opened.add('history');
    return true;
  }
}

class _Updates extends UpdateService {
  _Updates(this.phone) : super.forTesting();

  final _Phone phone;
  var allowed = true;
  var broken = false;
  var askedToAllow = 0;

  @override
  Future<AppUpdate> phoneControlApp() async {
    if (broken) throw const HttpException('HTTP 500');
    return AppUpdate(
      version: '1.0.2',
      url: Uri.https('github.com', '/x/blorple-phone-control-1.0.2.apk'),
      sha256: 'a' * 64,
    );
  }

  @override
  Future<bool> canRequestPackageInstalls() async => allowed;

  @override
  Future<void> openInstallUnknownAppsSettings() async => askedToAllow++;

  @override
  Stream<UpdateInstallEvent> downloadAndInstallUpdate(
    String downloadUrl, {
    required String? sha256,
    String? filename,
    UpdateCancelToken? cancelToken,
  }) async* {
    expectSync(filename, 'blorple-phone-control-1.0.2.apk');
    yield const UpdateInstallEvent(
      status: UpdateInstallStatus.downloading,
      progress: .43,
    );
    await Future<void>.delayed(const Duration(seconds: 1));
    if (allowed) phone.installed = true;
    yield UpdateInstallEvent(
      status: allowed
          ? UpdateInstallStatus.installed
          : UpdateInstallStatus.permissionRequired,
    );
  }
}

class _Apps extends ConnectedAppsNotifier {
  _Apps(this.apps);

  final List<ConnectedApp> apps;

  @override
  Future<List<ConnectedApp>> build() async => apps;

  @override
  Future<void> remove(String package) async => state = const AsyncData([]);
}

UnifiedModel _model(String name, {String state = 'ready'}) => UnifiedModel(
      id: name,
      name: name,
      isLocal: true,
      size: 1,
      backend: 'local',
      availabilityState: state,
    );

void main() {
  late _Updates updates;

  Future<_Phone> open(
    WidgetTester tester, {
    required bool installed,
    required bool connected,
    bool isOn = true,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final phone = _Phone(installed: installed, isOn: isOn);
    updates = _Updates(phone);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          phoneControlIntentsProvider.overrideWithValue(phone),
          phoneControlUpdatesProvider.overrideWithValue(updates),
          connectedAppsProvider.overrideWith(
            () => _Apps([
              if (connected)
                (package: 'app.blorple.control', label: 'Phone Control'),
            ]),
          ),
          unifiedModelsProvider.overrideWith(
            (ref) async => [
              _model('Qwen'),
              _model('Signed out', state: 'sign_in'),
            ],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const PhoneControlPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return phone;
  }

  Future<void> comeBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('without the app it shows the steps and installs it',
      (tester) async {
    await open(tester, installed: false, connected: false);
    expect(find.text('Set up Phone control'), findsOneWidget);
    expect(find.text('Turn on the switch in Android'), findsOneWidget);
    expect(find.text('History'), findsNothing);
    expect(find.text('Qwen'), findsNothing);

    await tester.tap(find.text('Install'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Install · 43%'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Connect'), findsOneWidget);
  });

  testWidgets('goes on by itself once installs are allowed', (tester) async {
    await open(tester, installed: false, connected: false);
    updates.allowed = false;
    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(updates.askedToAllow, 1);
    expect(find.textContaining('Allow installs from Blorple'), findsOneWidget);

    await comeBack(tester);
    expect(find.text('Install'), findsOneWidget);
    updates.allowed = true;
    await comeBack(tester);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Connect'), findsOneWidget);
  });

  testWidgets('a failed download offers GitHub', (tester) async {
    await open(tester, installed: false, connected: false);
    updates.broken = true;
    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    expect(find.text('Open GitHub'), findsOneWidget);
    expect(find.text('Install'), findsOneWidget);
  });

  testWidgets('sees that the switch is off, and on again', (tester) async {
    final phone =
        await open(tester, installed: true, connected: true, isOn: false);
    expect(find.text('Connected'), findsNothing);
    expect(find.text('Qwen'), findsOneWidget);
    await tester.tap(find.text('Turn on'));
    expect(phone.opened, ['app.blorple.control']);
    phone.isOn = true;
    await comeBack(tester);
    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('an app that is not connected gets no models', (tester) async {
    final phone = await open(tester, installed: true, connected: false);
    expect(find.text('Qwen'), findsNothing);
    await tester.tap(find.text('Connect'));
    expect(phone.opened, ['app.blorple.control']);
  });

  testWidgets('connected: its models and history, and no task', (tester) async {
    final phone = await open(tester, installed: true, connected: true);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Qwen'), findsOneWidget);
    expect(find.text('Signed out'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('History'));
    expect(phone.opened, ['history']);
  });

  testWidgets('it can be removed after a second yes', (tester) async {
    await open(tester, installed: true, connected: true);
    await tester.tap(find.text('Remove Phone Control'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Qwen'), findsNothing);
  });

  for (final isOn in [true, false]) {
    testWidgets('fits double text and meets the guidelines, on: $isOn',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await open(
        tester,
        installed: true,
        connected: true,
        isOn: isOn,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }
}
