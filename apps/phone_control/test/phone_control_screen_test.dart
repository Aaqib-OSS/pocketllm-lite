import 'package:blorple_phone_control/domain/phone_record.dart';
import 'package:blorple_phone_control/l10n/app_localizations.dart';
import 'package:blorple_phone_control/main.dart';
import 'package:blorple_phone_control/services/blorple_link.dart';
import 'package:blorple_phone_control/services/phone_history.dart';
import 'package:blorple_phone_control/services/updater.dart';
import 'package:blorple_phone_control/settings.dart';
import 'package:blorple_phone_control/blorple_provider.dart';
import 'package:blorple_shared/app_update.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Link extends BlorpleLink {
  LinkResult result = LinkResult.ok;
  List<BlorpleModel> list = const [
    BlorpleModel(id: 'a', name: 'First model'),
    BlorpleModel(id: 'b', name: 'Chat model', selected: true),
  ];
  var asked = 0;
  var _open = false;

  @override
  bool get isConnected => _open;

  @override
  Future<LinkResult> installed() async => switch (result) {
        LinkResult.missing || LinkResult.old => result,
        _ => LinkResult.ok,
      };

  @override
  Future<LinkResult> connect({bool quietly = false}) async {
    asked++;
    _open = result == LinkResult.ok;
    return result;
  }

  @override
  Future<List<BlorpleModel>> models() async => list;
}

class _NoUpdates extends Updater {
  @override
  Future<void> check() async {}
}

class _History extends PhoneHistory {
  _History(this.records);

  final List<PhoneRecord> records;

  @override
  Future<List<PhoneRecord>> build() async => records;

  @override
  Future<void> put(PhoneRecord record) async {}

  @override
  Future<void> remove(PhoneRecord record) async =>
      state = AsyncData([...records]..remove(record));
}

class _Update extends _NoUpdates {
  @override
  UpdateState build() => (
        update: AppUpdate(
          version: '1.2.3',
          url: Uri.https('github.com'),
          sha256: '',
        ),
        step: UpdateStep.needsPermission,
        progress: 0,
      );
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final l10n = lookupAppLocalizations(const Locale('en'));
  late List<String> calls;
  late _Link link;
  var isOn = false;
  var showHistory = false;
  var volumeKeys = false;
  var records = <PhoneRecord>[];
  var aside = <Object?, Object?>{};

  setUp(() {
    calls = [];
    link = _Link();
    isOn = false;
    showHistory = false;
    volumeKeys = false;
    records = [];
    aside = {'on': false};
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('blorple_control/phone'),
      (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'isOn' => isOn,
          'takeHistory' => showHistory,
          'apps' => const [
              {'package': 'com.paypal.android.p2pmobile', 'label': 'PayPal'},
              {'package': 'com.google.android.deskclock', 'label': 'Clock'},
            ],
          'stepAside' => () {
              final change = call.arguments as Map<Object?, Object?>;
              if (change['on'] != null) aside = change;
              return aside['on'];
            }(),
          'canOfferTile' => true,
          'volumeKeys' => volumeKeys = call.arguments as bool? ?? volumeKeys,
          _ => null,
        };
      },
    );
  });

  Future<void> open(
    WidgetTester tester, {
    Map<String, Object> saved = const {},
    double textScale = 1,
    Updater Function() updater = _NoUpdates.new,
  }) async {
    SharedPreferences.setMockInitialValues(saved);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider
              .overrideWithValue(await SharedPreferences.getInstance()),
          blorpleLinkProvider.overrideWithValue(link),
          updaterProvider.overrideWith(updater),
          phoneHistoryProvider.overrideWith(() => _History(records)),
        ],
        child: const PhoneControlApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.text(text),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // In the middle, so that the app bar does not cover it.
    await Scrollable.ensureVisible(tester.element(find.text(text)),
        alignment: .5);
    await tester.pump();
    await tester.tap(find.text(text));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// From another app.
  Future<void> comeBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  const ready = {'agreed': true, 'blorple_connected': true};

  testWidgets('switches off for the banking apps on this phone',
      (tester) async {
    isOn = true;
    await open(tester, saved: ready);
    await tapText(tester, l10n.stepAside);
    expect(aside, {
      'on': true,
      'apps': ['com.paypal.android.p2pmobile'],
    });
    expect(calls, contains('allowNotes'));
    await tapText(tester, l10n.stepAside);
    expect(aside, {'on': false, 'apps': <String>[]});
  });

  testWidgets('offers the tile and the assistant', (tester) async {
    isOn = true;
    await open(tester, saved: ready);
    await tapText(tester, l10n.quickTile);
    await tapText(tester, l10n.quickAssistant);
    expect(calls, containsAll(['offerTile', 'chooseAssistant']));
  });

  testWidgets('one tap lets both volume buttons open it', (tester) async {
    isOn = true;
    await open(tester, saved: ready);
    await tapText(tester, l10n.volumeKeys);
    expect(volumeKeys, isTrue);
    expect(find.byIcon(LucideIcons.volume2), findsNothing);
    // The switch in the options turns it off again.
    await tapText(tester, l10n.volumeKeys);
    expect(volumeKeys, isFalse);
  });

  testWidgets('explains itself, connects, then helps with the switch',
      (tester) async {
    await open(tester);
    expect(find.text(l10n.phoneIntroTitle), findsOneWidget);
    expect(find.text(l10n.phoneIntroModel), findsOneWidget);
    expect(link.asked, 0);

    await tapText(tester, l10n.setupStart);
    expect(find.text(l10n.setupTitle), findsOneWidget);
    expect(find.text(l10n.linkConnect), findsOneWidget);
    await tapText(tester, l10n.linkConnectButton);
    expect(link.asked, 1);

    expect(find.text(l10n.setupSwitchHelp(l10n.phoneTitle)), findsOneWidget);
    expect(calls, isNot(contains('openSettings')));
    await tapText(tester, l10n.phoneOpenSettings);
    expect(calls, contains('openSettings'));

    // Back with the switch still off: say why Android may hold it back.
    expect(find.text(l10n.setupAppInfo), findsNothing);
    await comeBack(tester);
    await tapText(tester, l10n.setupAppInfo);
    expect(calls, contains('openAppInfo'));

    // Back with it on: ready for a task.
    isOn = true;
    await comeBack(tester);
    expect(find.text(l10n.phoneHero), findsOneWidget);
  });

  testWidgets('connects by itself once Blorple allowed it', (tester) async {
    isOn = true;
    await open(tester, saved: ready);
    expect(link.asked, 1);
    expect(find.text(l10n.phoneHero), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Chat model'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
  });

  testWidgets('sees by itself what is missing in Blorple', (tester) async {
    isOn = true;
    link.result = LinkResult.missing;
    await open(tester, saved: ready);
    expect(find.text(l10n.linkGetButton), findsOneWidget);

    link.result = LinkResult.old;
    await comeBack(tester);
    expect(find.text(l10n.linkOld), findsOneWidget);

    link
      ..result = LinkResult.ok
      ..list = const [];
    await comeBack(tester);
    await tapText(tester, l10n.linkConnectButton);
    expect(find.text(l10n.phoneNoModel), findsOneWidget);
    expect(find.text(l10n.linkOpen), findsOneWidget);
  });

  testWidgets('offers an update and says what Android needs', (tester) async {
    await open(tester, updater: _Update.new);
    expect(find.text(l10n.updateTo('1.2.3')), findsOneWidget);
    expect(find.text(l10n.updateAllow), findsOneWidget);
  });

  testWidgets('asks before it turns the Android switch off', (tester) async {
    isOn = true;
    await open(tester, saved: ready);
    await tapText(tester, l10n.phoneTurnOff);
    expect(find.text(l10n.phoneTurnOffConfirm), findsOneWidget);
    await tester.tap(find.text(l10n.cancel));
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls, isNot(contains('turnOff')));
  });

  testWidgets('Bypass is only on after a second yes, and stays on',
      (tester) async {
    isOn = true;
    await open(tester, saved: ready);
    final settings = await SharedPreferences.getInstance();
    await tester.scrollUntilVisible(
      find.text(l10n.phoneModel),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    Future<void> choose(String text) async {
      await Scrollable.ensureVisible(
        tester.element(find.text(text).last),
        alignment: .5,
      );
      await tester.pump();
      await tester.tap(find.text(text).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await choose(l10n.phoneModeAuto);
    expect(settings.getString('mode'), 'auto');
    expect(find.text(l10n.phoneModeAutoHelp), findsOneWidget);

    await choose(l10n.phoneModeBypass);
    expect(find.text(l10n.phoneBypassConfirm), findsOneWidget);
    await choose(l10n.cancel);
    expect(settings.getString('mode'), 'auto');

    await choose(l10n.phoneModeBypass);
    await choose(l10n.phoneModeBypass);
    expect(settings.getString('mode'), 'bypass');
  });

  group('history', () {
    final task = PhoneRecord(
      at: DateTime.now(),
      task: 'Set a timer',
      entries: [
        PhoneEntry(PhoneEntryKind.said, 'Opening the clock'),
        PhoneEntry(PhoneEntryKind.opened, 'Clock'),
        PhoneEntry(PhoneEntryKind.tapped, 'Start'),
      ],
      result: const PhoneTaskResult(PhoneTaskEnd.done, 'It runs'),
    );

    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('shows a task as a chat and deletes it', (tester) async {
      isOn = true;
      records = [task];
      await open(tester, saved: ready);
      await tester.tap(find.byTooltip(l10n.historyTitle));
      await settle(tester);
      expect(find.text(l10n.historyToday), findsOneWidget);

      await tester.tap(find.text('Set a timer'));
      await settle(tester);
      expect(find.text('Opening the clock'), findsOneWidget);
      expect(find.text(l10n.didOpen('Clock')), findsOneWidget);
      expect(find.text(l10n.didTap('Start')), findsOneWidget);
      expect(find.text('It runs'), findsOneWidget);

      await tester.tap(find.byTooltip(l10n.historyDelete));
      await settle(tester);
      await tester.tap(find.text(l10n.historyDelete).last);
      await settle(tester);
      await settle(tester);
      expect(find.text(l10n.historyEmpty), findsOneWidget);
    });

    testWidgets('opens for Blorple, and a task can be done again',
        (tester) async {
      isOn = true;
      showHistory = true;
      records = [task];
      await open(tester, saved: ready);
      await settle(tester);
      await tester.tap(find.text('Set a timer'));
      await settle(tester);
      await tester.tap(find.text(l10n.historyAgain));
      await settle(tester);
      await settle(tester);
      expect(calls, contains('begin'));
    });

    testWidgets('fits double text and meets the guidelines', (tester) async {
      final semantics = tester.ensureSemantics();
      isOn = true;
      showHistory = true;
      records = [task];
      await open(tester, saved: ready, textScale: 2);
      await settle(tester);
      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      await check();
      await tester.tap(find.text('Set a timer'));
      await settle(tester);
      await check();
      semantics.dispose();
    });
  });

  for (final (name, saved, on) in [
    ('first page', const <String, Object>{}, false),
    ('connect page', const <String, Object>{'agreed': true}, false),
    ('switch page', ready, false),
    ('task page', ready, true),
  ]) {
    testWidgets('$name fits double text and meets the guidelines',
        (tester) async {
      final semantics = tester.ensureSemantics();
      isOn = on;
      await open(tester, saved: saved, textScale: 2);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }
}
