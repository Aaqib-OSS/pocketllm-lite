import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/domain/models/tool_call_record.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/draft_card.dart';

ToolCallRecord _email(ToolCallStatus status, {String to = 'a@example.com'}) =>
    ToolCallRecord(
      id: 'e1',
      toolName: 'draft_email',
      appName: 'Gmail',
      humanSummary: 'Draft email',
      status: status,
      arguments: {'recipient': to, 'subject': 'Test', 'body': 'Moved to 3 pm.'},
    );

void main() {
  Future<void> pump(
    WidgetTester tester,
    ToolCallRecord record, [
    void Function(String, bool, {Map<String, dynamic>? editedArgs})? onStep,
  ]) =>
      tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: DraftCard(
              record: record,
              leading: const SizedBox(width: 24, height: 24),
              onConfirmStep: onStep,
            ),
          ),
        ),
      ));

  testWidgets('hands off what the user edited, not what the model wrote',
      (tester) async {
    Map<String, dynamic>? sent;
    await pump(
      tester,
      _email(ToolCallStatus.awaitingConfirmation),
      (id, approved, {editedArgs}) => sent = editedArgs,
    );

    await tester.enterText(find.byType(TextField).first, 'b@example.com');
    await tester.pump();
    await tester.tap(find.text('Open in Gmail'));

    expect(sent?['recipient'], 'b@example.com');
    expect(sent?['subject'], 'Test');
  });

  testWidgets('a bad recipient cannot be handed off', (tester) async {
    var calls = 0;
    await pump(
      tester,
      _email(ToolCallStatus.awaitingConfirmation, to: 'John'),
      (id, approved, {editedArgs}) => calls++,
    );

    await tester.tap(find.text('Open in Gmail'));

    expect(calls, 0);
  });

  testWidgets('after hand-off it says the draft was not sent', (tester) async {
    await pump(tester, _email(ToolCallStatus.success));

    expect(find.text('Opened in Gmail · not sent'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Open in Gmail'), findsNothing);
  });

  testWidgets('an automation needs a real address before it can be created',
      (tester) async {
    Map<String, dynamic>? created;
    await pump(
      tester,
      ToolCallRecord(
        id: 'a1',
        toolName: 'create_automation',
        humanSummary: 'Create automation',
        status: ToolCallStatus.awaitingConfirmation,
        arguments: const {'name': 'Releases', 'schedule': 'daily'},
      ),
      (id, approved, {editedArgs}) => created = editedArgs,
    );

    await tester.tap(find.text('Create'));
    expect(created, isNull);

    await tester.enterText(find.byType(TextField).at(1), 'https://example.com');
    await tester.pump();
    await tester.tap(find.text('Create'));

    expect(created?['url'], 'https://example.com');
    expect(created?['schedule'], 'daily');
  });
}
