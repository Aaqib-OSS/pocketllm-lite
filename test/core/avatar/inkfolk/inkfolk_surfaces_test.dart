import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/avatar/inkfolk/inkfolk.dart';
import 'package:pocketllm_lite/core/avatar/pixel_orb_avatar.dart';
import 'package:pocketllm_lite/features/chat/domain/models/tool_call_record.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/tool_calls_timeline.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/presentation/widgets/background_tasks_sheet.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';

class _StubDevicesNotifier extends CodeDevicesNotifier {
  _StubDevicesNotifier(this._initial);

  final CodeDevicesState _initial;

  @override
  CodeDevicesState build() => _initial;

  @override
  Future<void> refreshAll() async {}

  @override
  Future<void> refreshDevice(String deviceId) async {}

  @override
  Future<String> fetchJobLogs(BridgeJobInfo job) async => 'done\n';
}

class _StubSessionsNotifier extends CodeSessionsNotifier {
  @override
  CodeSessionsState build() => const CodeSessionsState();

  @override
  Future<void> refreshAgentBackgroundTasks() async {}
}

void main() {
  group('Subagent & task Inkfolk surfaces', () {
    test('ToolCallRecord round-trips subagent metadata and reads legacy JSON',
        () {
      const record = ToolCallRecord(
        id: 'tc_1',
        toolName: 'handoff_persona',
        humanSummary: 'Delegated to code_reviewer',
        status: ToolCallStatus.success,
        targetPersonaId: 'code_reviewer',
        targetAvatarSeed: 'av1_2307e864',
        targetName: 'Code Reviewer',
        targetModel: 'qwen2.5-coder-7b',
        subagentSeed: 'av1_11223344',
      );
      final decoded = ToolCallRecord.tryDecode(record.encode());
      expect(decoded, isNotNull);
      expect(decoded!.targetName, 'Code Reviewer');
      expect(decoded.targetModel, 'qwen2.5-coder-7b');
      expect(decoded.subagentSeed, 'av1_11223344');
      expect(decoded.hasSubagentIdentity, isTrue);

      final legacy = ToolCallRecord.tryDecode(
        '{"id":"tc_0","toolName":"calculator","humanSummary":"Calculated 2+2","status":"success","arguments":{}}',
      );
      expect(legacy, isNotNull);
      expect(legacy!.hasSubagentIdentity, isFalse);
      expect(legacy.targetName, isNull);
      expect(legacy.targetModel, isNull);
    });

    test('BridgeJobInfo.fromJson reads optional model/seed/subagentName', () {
      const device = BridgeDevice(
        id: 'dev_1',
        name: 'Termux',
        backend: ShellBackendType.termux,
      );
      final withSubagent = BridgeJobInfo.fromJson(
        {
          'id': 'j1',
          'title': 'Run tests',
          'command': 'flutter test',
          'sessionId': 's1',
          'ownerType': 'agent',
          'ownerId': 'sub_1',
          'cwd': '/ws',
          'status': 'running',
          'startedAt': '2026-12-14T10:00:00Z',
          'durationMs': 0,
          'model': 'claude-sonnet-4-5',
          'seed': 'av1_abcdef01',
          'subagentName': 'Test Runner',
        },
        device: device,
      );
      expect(withSubagent.model, 'claude-sonnet-4-5');
      expect(withSubagent.seed, 'av1_abcdef01');
      expect(withSubagent.subagentName, 'Test Runner');

      final legacy = BridgeJobInfo.fromJson(
        {
          'id': 'j2',
          'title': 'Build',
          'command': 'make',
          'sessionId': 's1',
          'status': 'completed',
          'startedAt': '2026-12-14T10:00:00Z',
          'durationMs': 1200,
        },
        device: device,
      );
      expect(legacy.model, isNull);
      expect(legacy.seed, isNull);
      expect(legacy.subagentName, isNull);
    });

    testWidgets(
      'ToolCallsTimeline handoff row keeps PixelOrbAvatar and adds InkfolkAvatar + name + model',
      (tester) async {
        const handoff = ToolCallRecord(
          id: 'h1',
          toolName: 'handoff_persona',
          humanSummary: 'Delegated to Code Reviewer',
          status: ToolCallStatus.success,
          targetPersonaId: 'code_reviewer',
          targetAvatarSeed: 'av1_2307e864',
          targetName: 'Code Reviewer',
          targetModel: 'qwen2.5-coder-7b',
          subagentSeed: 'av1_11223344',
        );

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: Padding(
                  padding: EdgeInsets.all(16),
                  child: ToolCallsTimeline(
                    records: [handoff],
                    initiallyExpanded: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Existing PixelOrbAvatar stays intact (header stack + step icon).
        expect(find.byType(PixelOrbAvatar), findsAtLeastNWidgets(1));
        // Inkfolk portrait + subagent name + model added on the handoff row.
        expect(find.byType(InkfolkAvatar), findsOneWidget);
        expect(find.text('Code Reviewer'), findsOneWidget);
        expect(find.text('qwen2.5-coder-7b'), findsOneWidget);
      },
    );

    testWidgets(
      'BackgroundTasksSheet shows InkfolkAvatar + name + model only when subagent data is present',
      (tester) async {
        final now = DateTime.utc(2026, 12, 14, 10, 0, 0);
        final subagentJob = BridgeJobInfo(
          id: 'job_sub',
          deviceId: 'dev_1',
          deviceName: 'Termux',
          backend: ShellBackendType.termux,
          title: 'Run lint sweep',
          command: 'flutter analyze',
          sessionId: 'term_1',
          ownerType: 'agent',
          ownerId: 'sub_lint',
          cwd: '/ws',
          status: 'running',
          startedAt: now,
          durationMs: 0,
          model: 'claude-sonnet-4-5',
          seed: 'av1_12345678',
          subagentName: 'Lint Scout',
        );
        final plainJob = BridgeJobInfo(
          id: 'job_plain',
          deviceId: 'dev_1',
          deviceName: 'Termux',
          backend: ShellBackendType.termux,
          title: 'Plain build',
          command: 'make all',
          sessionId: 'term_2',
          ownerType: 'user',
          ownerId: 'user',
          cwd: '/ws',
          status: 'completed',
          startedAt: now.subtract(const Duration(seconds: 10)),
          durationMs: 2000,
        );

        final container = ProviderContainer(
          overrides: [
            codeDevicesProvider.overrideWith(
              () => _StubDevicesNotifier(
                CodeDevicesState(jobs: [subagentJob, plainJob]),
              ),
            ),
            codeSessionsProvider.overrideWith(_StubSessionsNotifier.new),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(body: BackgroundTasksSheetContent()),
            ),
          ),
        );
        await tester.pump();

        // Only the subagent-backed job gets an InkfolkAvatar (no invented avatar for plainJob).
        expect(find.byType(InkfolkAvatar), findsOneWidget);
        expect(find.textContaining('Lint Scout'), findsOneWidget);
        expect(find.textContaining('claude-sonnet-4-5'), findsOneWidget);

        // Tapping opens detail view with avatar, name and model in the header.
        await tester.tap(find.text('Run lint sweep'));
        await tester.pump();
        expect(find.byType(InkfolkAvatar), findsOneWidget);
        expect(find.text('Lint Scout'), findsOneWidget);
        expect(find.textContaining('claude-sonnet-4-5'), findsOneWidget);
      },
    );
  });
}
