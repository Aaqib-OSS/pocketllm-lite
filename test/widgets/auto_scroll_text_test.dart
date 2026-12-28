import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/widgets/auto_scroll_text.dart';

void main() {
  testWidgets('long model names scroll instead of staying truncated',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 120,
            child: AutoScrollText(
              'DeepSeek V4.1 Flash 1214 OpenCode Free Model',
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 10));
    final transform = tester.widget<Transform>(
      find.descendant(
        of: find.byType(AutoScrollText),
        matching: find.byType(Transform),
      ),
    );
    expect(transform.transform.getTranslation().x, lessThan(0));
  });

  testWidgets('short names stay still and use a plain Text', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 220,
            child: AutoScrollText('GPT-4o mini'),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 10));
    expect(
      find.descendant(
        of: find.byType(AutoScrollText),
        matching: find.byType(Transform),
      ),
      findsNothing,
    );
    expect(find.text('GPT-4o mini'), findsOneWidget);
  });
}
