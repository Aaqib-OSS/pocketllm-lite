import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/domain/models/tool_call_record.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/subagent_sheet.dart';
import 'package:pocketllm_lite/features/code/services/agents/subagent_activity.dart';

void main() {
  group('subagentActivityCommand', () {
    test('keeps a hostile agent name out of the shell and the query', () {
      const name = r"x'; drop table part; -- $(rm -rf ~) `id`";
      final command = subagentActivityCommand(name);
      expect(command, isNot(contains('drop table')));
      expect(command, isNot(contains('rm -rf')));
      expect(command, isNot(contains(r'$')));
      expect(command, isNot(contains('`')));
      final hex = RegExp("x'([0-9a-f]+)'").firstMatch(command)!.group(1)!;
      final bytes = [
        for (var i = 0; i < hex.length; i += 2)
          int.parse(hex.substring(i, i + 2), radix: 16),
      ];
      expect(utf8.decode(bytes), name);
    });
  });

  group('parseSubagentSteps', () {
    test('reads the rows after a header line', () {
      final steps = parseSubagentSteps(
        'json\n[["read","completed","lib/main.dart"],["text","","Done."],'
        '["task","running","Check tests"]]\n',
      )!;
      expect(steps.map((s) => s.kind), ['read', 'text', 'task']);
      expect(steps.last.isSubagent && steps.last.isRunning, isTrue);
    });

    test('returns null for an error message', () {
      expect(parseSubagentSteps('Unknown command: db'), isNull);
    });
  });

  testWidgets('shows the agent activity and walks into its own sub-agent', (
    tester,
  ) async {
    const record = ToolCallRecord(
      id: 'call_1',
      toolName: 'think',
      appName: 'OpenCode',
      humanSummary: 'Used think',
      status: ToolCallStatus.success,
      arguments: {'description': 'Audit settings', 'prompt': 'Read the files'},
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subagentStepsLoaderProvider.overrideWithValue(
            (description) async => description == 'Audit settings'
                ? const [
                    SubagentStep(
                      kind: 'read',
                      status: 'completed',
                      label: 'settings_screen.dart',
                    ),
                    SubagentStep(
                      kind: 'task',
                      status: 'completed',
                      label: 'Check the toggles',
                    ),
                  ]
                : const [
                    SubagentStep(
                      kind: 'bash',
                      status: 'completed',
                      label: 'grep Toggle',
                    ),
                  ],
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SubagentSheet(record: record)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('OpenCode'), findsOneWidget);
    expect(find.text('Read the files'), findsOneWidget);
    expect(find.text('settings_screen.dart'), findsOneWidget);

    await tester.tap(find.text('Check the toggles'));
    await tester.pumpAndSettle();
    expect(find.text('grep Toggle'), findsOneWidget);
    // The parent is still there to go back to.
    expect(find.text('Audit settings'), findsOneWidget);

    await tester.tap(find.text('Audit settings'));
    await tester.pumpAndSettle();
    expect(find.text('settings_screen.dart'), findsOneWidget);
    expect(find.text('grep Toggle'), findsNothing);
  });
}
