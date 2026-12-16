import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketllm_lite/core/design_system/pocket_design_system.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/design_system/design_system.dart';
import 'package:pocketllm_lite/features/automations/domain/automation.dart';
import 'package:pocketllm_lite/features/automations/presentation/screens/automations_screen.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/services/automation_checker.dart';
import 'package:pocketllm_lite/services/automation_runner.dart';
import 'package:pocketllm_lite/services/automation_scheduler.dart';
import 'package:pocketllm_lite/services/network_gateway.dart';
import 'package:pocketllm_lite/services/network_policy_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:workmanager/workmanager.dart';

/// Avoids Hive disk writes inside FakeAsync widget button callbacks while
/// keeping real Hive boxes available for personas/settings fixtures.
class _WidgetTestStorage extends StorageService {
  final Map<String, Automation> _memoryAutomations = {};
  final ValueNotifier<int> _memoryListenable = ValueNotifier<int>(0);

  @override
  Listenable get automationsBoxListenable => _memoryListenable;

  @override
  List<Automation> getAutomations() {
    final items = _memoryAutomations.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  }

  @override
  Automation? getAutomation(String id) => _memoryAutomations[id];

  @override
  Future<void> saveAutomation(Automation automation, {bool log = true}) async {
    _memoryAutomations[automation.id] = automation;
    _memoryListenable.value++;
  }

  @override
  Future<void> deleteAutomationRecord(String id, {bool log = true}) async {
    _memoryAutomations.remove(id);
    _memoryListenable.value++;
  }
}

class _NoopWorkmanagerBackend implements AutomationWorkmanagerBackend {
  final List<String> scheduled = [];

  @override
  Future<void> initialize(Function callbackDispatcher) async {}

  @override
  Future<void> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    Map<String, dynamic>? inputData,
    Constraints? constraints,
    ExistingPeriodicWorkPolicy? existingWorkPolicy,
    String? tag,
  }) async {
    if (!scheduled.contains(uniqueName)) {
      scheduled.add(uniqueName);
    }
  }

  @override
  Future<void> cancelByUniqueName(String uniqueName) async {
    scheduled.remove(uniqueName);
  }

  @override
  Future<void> cancelByTag(String tag) async {
    scheduled.clear();
  }
}

class _NoopNotifier implements AutomationNotifier {
  @override
  Future<void> notifyChangesDetected({
    required Automation automation,
    required int changeCount,
  }) async {}

  @override
  Future<void> requestPermissionIfNeeded() async {}
}

void main() {
  late Directory tempDir;
  late _WidgetTestStorage storage;
  late _NoopWorkmanagerBackend wmBackend;
  late AutomationService automationService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pllm_auto_widget_');
    storage = _WidgetTestStorage();
    await storage.init(testPath: tempDir.path);
    final policy = NetworkPolicyService.test()..init(storage);
    wmBackend = _NoopWorkmanagerBackend();
    automationService = AutomationService(
      storage: storage,
      checker: AutomationChecker(
        gateway: NetworkGateway(
          client: MockClient((_) async => http.Response('ok', 200)),
          policy: policy,
        ),
        storage: storage,
      ),
      scheduler: AutomationScheduler(
        backend: wmBackend,
        isSupportedPlatform: true,
      ),
      notifier: _NoopNotifier(),
    );
  });

  tearDown(() async {
    automationService.dispose();
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Widget buildApp(GoRouter router) {
    return ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        automationServiceProvider.overrideWithValue(automationService),
      ],
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
  }

  testWidgets('creates an automation from empty state and opens its history',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/automations',
      routes: [
        GoRoute(
          path: '/automations',
          builder: (context, state) => const AutomationsScreen(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (context, state) => AutomationDetailScreen(
                automationId: state.pathParameters['id'] ?? '',
              ),
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(buildApp(router));
    await tester.pumpAndSettle();

    expect(find.text('No automations yet'), findsOneWidget);

    // Open create sheet.
    await tester.tap(find.text('New automation'));
    await tester.pumpAndSettle();

    // Fill name, switch to Notes source (no URL needed), select 1h preset.
    await tester.enterText(find.byType(TextField).first, 'Daily Notes');
    await tester.tap(find.text('URL').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1h'));
    await tester.pumpAndSettle();

    // Scroll to Create button and submit.
    await tester.ensureVisible(find.text('Create'));
    await tester.pump();
    await tester.tap(find.text('Create'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Navigated to detail screen showing history header and action buttons.
    expect(find.text('Daily Notes'), findsWidgets);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Check now'), findsOneWidget);
    expect(find.text('Run now'), findsOneWidget);
    expect(wmBackend.scheduled, hasLength(1));
  });

  testWidgets('lists saved automations with queued badge and history entries',
      (tester) async {
    final now = DateTime.utc(2026, 12, 14, 12, 0);
    await storage.saveAutomation(
      Automation(
        id: 'auto-list-1',
        name: 'Tech Digest',
        personaId: 'general_assistant',
        source: const AutomationSource(
          type: AutomationSourceType.rssFeed,
          url: 'https://example.com/rss',
        ),
        schedule: const AutomationSchedule(
          preset: AutomationSchedulePreset.daily,
        ),
        pendingRun: AutomationPendingRun(
          detectedAt: now,
          changeCount: 3,
          changeSummary: '3 new feed items',
          payloadText: 'Items',
          sourceHash: 'abc',
        ),
        history: [
          AutomationHistoryEntry(
            id: 'h1',
            timestamp: now,
            kind: AutomationHistoryKind.changeDetected,
            changeCount: 3,
          ),
        ],
        createdAt: now,
      ),
    );

    final router = GoRouter(
      initialLocation: '/automations',
      routes: [
        GoRoute(
          path: '/automations',
          builder: (context, state) => const AutomationsScreen(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (context, state) => AutomationDetailScreen(
                automationId: state.pathParameters['id'] ?? '',
              ),
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(buildApp(router));
    await tester.pumpAndSettle();

    expect(find.text('Tech Digest'), findsOneWidget);
    expect(find.text('Daily · 3 queued'), findsOneWidget);

    await tester.tap(find.text('Tech Digest'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('History'), findsOneWidget);
    expect(find.text('3 queued'), findsOneWidget);
  });

  testWidgets(
      'automation editor sheet uses flat theme controls without glossy gradients',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/automations',
      routes: [
        GoRoute(
          path: '/automations',
          builder: (context, state) => const AutomationsScreen(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          automationServiceProvider.overrideWithValue(automationService),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('New automation'));
    await tester.pumpAndSettle();

    expect(find.byType(LiquidGlassSheetBody), findsOneWidget);
    expect(find.byType(GlassCloseCircleButton), findsOneWidget);
    expect(find.byType(PocketGlassSelectRow), findsAtLeastNWidgets(2));

    // Select rows must stay flat: no gradient sheen or drop shadow inside them.
    for (final selectRow
        in tester.widgetList(find.byType(PocketGlassSelectRow))) {
      final containers = tester.widgetList<Container>(
        find.descendant(
          of: find.byWidget(selectRow),
          matching: find.byType(Container),
        ),
      );
      for (final c in containers) {
        final dec = c.decoration;
        if (dec is BoxDecoration) {
          expect(dec.gradient, isNull);
          expect(dec.boxShadow, isNull);
        }
      }
    }

    // Minimal text fields must disable inherited InputDecorationTheme borders/fill.
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      final dec = field.decoration!;
      expect(dec.filled, isFalse);
      expect(dec.border, InputBorder.none);
      expect(dec.enabledBorder, InputBorder.none);
      expect(dec.focusedBorder, InputBorder.none);
    }
  });
}
