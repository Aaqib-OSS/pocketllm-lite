import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/design_system/pocket_design_system.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/presentation/widgets/background_tasks_sheet.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';

class _TestDevicesNotifier extends CodeDevicesNotifier {
  _TestDevicesNotifier(this._initial, {this.logsById = const {}});

  final CodeDevicesState _initial;
  final Map<String, String> logsById;
  final List<String> stoppedJobIds = [];

  @override
  CodeDevicesState build() => _initial;

  @override
  Future<void> refreshAll() async {}

  @override
  Future<void> refreshDevice(String deviceId) async {}

  @override
  Future<void> stopJob(BridgeJobInfo job) async {
    stoppedJobIds.add(job.id);
  }

  @override
  Future<String> fetchJobLogs(BridgeJobInfo job) async =>
      logsById[job.id] ?? '';
}

class _TestSessionsNotifier extends CodeSessionsNotifier {
  final List<String> stoppedTurnSessions = [];
  final List<String> exactStoppedTaskIds = [];

  @override
  CodeSessionsState build() => const CodeSessionsState();

  @override
  Future<void> refreshAgentBackgroundTasks() async {}

  @override
  Future<bool> stopAgentTask(CodeTaskItem task) async {
    exactStoppedTaskIds.add(task.id);
    ref.read(agentCommandTasksProvider.notifier).markTaskStopped(task.id);
    return true;
  }

  @override
  Future<void> stopAgentTurn(String sessionId) async {
    stoppedTurnSessions.add(sessionId);
  }
}

void main() {
  group('BackgroundTasksSheet widget tests', () {
    testWidgets(
      'shows Agent commands group, untinted logos, both Stop and Stop turn labels, confirmation on Stop turn, and preserves bridge job logs/stop',
      (tester) async {
        final now = DateTime.utc(2026, 12, 14, 10, 0, 0);
        final bridgeJob = BridgeJobInfo(
          id: 'job_42',
          deviceId: 'dev_1',
          deviceName: 'Termux',
          backend: ShellBackendType.termux,
          title: 'Run local build',
          command: 'make all',
          sessionId: 'term_1',
          ownerType: 'agent',
          ownerId: 's_local',
          cwd: '/ws',
          status: 'running',
          startedAt: now,
          durationMs: 0,
        );

        final devicesNotifier = _TestDevicesNotifier(
          CodeDevicesState(jobs: [bridgeJob]),
          logsById: const {'job_42': 'Compiling target...\n'},
        );
        final sessionsNotifier = _TestSessionsNotifier();

        final container = ProviderContainer(
          overrides: [
            codeDevicesProvider.overrideWith(() => devicesNotifier),
            codeSessionsProvider.overrideWith(() => sessionsNotifier),
          ],
        );
        addTearDown(container.dispose);

        final agentTasks = container.read(agentCommandTasksProvider.notifier);
        // 1. Codex background terminal (exact Stop)
        agentTasks.recordAgentToolCall(
          deviceId: 'dev_1',
          sessionId: 'sess_codex',
          engine: CodeEngineKind.codex,
          event: const AgentToolCallEvent(
            id: 'cmd_bg',
            toolName: 'shell_exec',
            title: 'python3 -m http.server',
            kind: 'execute',
            status: 'in_progress',
            command: 'python3 -m http.server',
            processId: 'proc_1',
            isBackground: true,
            canCancelIndividually: true,
          ),
          now: now.add(const Duration(seconds: 10)),
        );
        // 2. OpenCode foreground command (Stop turn with confirmation)
        agentTasks.recordAgentToolCall(
          deviceId: 'dev_1',
          sessionId: 'sess_opencode',
          engine: CodeEngineKind.opencode,
          event: const AgentToolCallEvent(
            id: 'cmd_fg',
            toolName: 'bash',
            title: 'flutter test',
            kind: 'execute',
            status: 'in_progress',
            command: 'flutter test',
          ),
          now: now.add(const Duration(seconds: 20)),
        );
        // 3. Claude run_in_background managed after turn end
        agentTasks.recordAgentToolCall(
          deviceId: 'dev_1',
          sessionId: 'sess_claude',
          engine: CodeEngineKind.claude,
          event: const AgentToolCallEvent(
            id: 'cmd_claude_bg',
            toolName: 'Bash',
            title: 'npm run dev',
            kind: 'execute',
            status: 'in_progress',
            command: 'npm run dev',
            isBackground: true,
          ),
          now: now.add(const Duration(seconds: 5)),
        );
        agentTasks.settleSessionTurn('dev_1', 'sess_claude');

        CodeTaskItem? openedAgentTask;
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: BackgroundTasksSheetContent(
                  onOpenAgentSession: (task) => openedAgentTask = task,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Group header & items are visible.
        expect(find.textContaining('Agent commands'), findsOneWidget);
        expect(find.text('Run local build'), findsOneWidget);
        expect(find.text('python3 -m http.server'), findsOneWidget);
        expect(find.text('flutter test'), findsOneWidget);
        expect(find.text('npm run dev'), findsOneWidget);
        expect(find.text('Background (managed by Claude)'), findsOneWidget);

        // Both honest stop labels appear: "Stop" (bridge job + Codex bg) and "Stop turn" (OpenCode fg).
        expect(find.text('Stop'), findsNWidgets(2));
        expect(find.text('Stop turn'), findsOneWidget);

        // Verify agent logo Image widgets are never tinted.
        final images = tester.widgetList<Image>(find.byType(Image)).toList();
        expect(images, isNotEmpty);
        for (final img in images) {
          expect(img.color, isNull);
        }

        // Tap "Stop turn" -> shows confirmation dialog before cancelling.
        await tester.tap(find.text('Stop turn'));
        await tester.pumpAndSettle();
        expect(find.text('Stop agent turn?'), findsOneWidget);
        expect(sessionsNotifier.stoppedTurnSessions, isEmpty);

        // Confirm in dialog -> calls stopAgentTurn.
        await tester
            .tap(find.widgetWithText(PocketActionButton, 'Stop turn').last);
        await tester.pumpAndSettle();
        expect(sessionsNotifier.stoppedTurnSessions, ['sess_opencode']);

        // Tap "Stop" on bridge job (first Stop button in Running section) -> calls stopJob directly.
        await tester.tap(find.text('Stop').first);
        await tester.pump();
        expect(devicesNotifier.stoppedJobIds, ['job_42']);

        // Tap "Stop" on Codex background terminal -> calls stopAgentTask directly without dialog.
        await tester.tap(find.text('Stop').last);
        await tester.pump();
        expect(
          sessionsNotifier.exactStoppedTaskIds,
          contains(
            CodeTaskItem.agentTaskId(
              deviceId: 'dev_1',
              sessionId: 'sess_codex',
              toolCallId: 'cmd_bg',
            ),
          ),
        );

        // Inspect bridge job logs still works identically.
        await tester.tap(find.text('Run local build'));
        await tester.pumpAndSettle();
        expect(find.text('Compiling target...\n'), findsOneWidget);

        // Navigate back to list and inspect an agent command -> Open in chat works.
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('flutter test'));
        await tester.pumpAndSettle();
        expect(find.text('Open in chat'), findsOneWidget);
        await tester.tap(find.text('Open in chat'));
        await tester.pumpAndSettle();
        expect(openedAgentTask?.sessionId, 'sess_opencode');
      },
    );

    testWidgets(
      'header orders title on left, then refresh, then close last at the far right',
      (tester) async {
        final devicesNotifier = _TestDevicesNotifier(const CodeDevicesState());
        final sessionsNotifier = _TestSessionsNotifier();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              codeDevicesProvider.overrideWith(() => devicesNotifier),
              codeSessionsProvider.overrideWith(() => sessionsNotifier),
            ],
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: BackgroundTasksSheetContent(),
              ),
            ),
          ),
        );
        await tester.pump();

        final titleRect = tester.getRect(find.text('Background tasks'));
        final refreshRect = tester.getRect(find.byTooltip('Refresh tasks'));
        final closeRect = tester.getRect(find.byTooltip('Close'));

        expect(titleRect.left, lessThan(refreshRect.left));
        expect(refreshRect.right, lessThanOrEqualTo(closeRect.left));
        expect(closeRect.left - refreshRect.right, lessThanOrEqualTo(12.0));
      },
    );
  });
}
