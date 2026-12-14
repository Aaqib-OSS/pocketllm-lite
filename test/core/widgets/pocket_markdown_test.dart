import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/widgets/pocket_markdown.dart';

void main() {
  testWidgets('code blocks are labelled and copyable, tables do not squash', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => SingleChildScrollView(
              child: MarkdownBody(
                data: '| Surface | Location | Change |\n|---|---|---|\n'
                    '| Skills | skill_management_screen.dart | avatar |\n\n'
                    '```python\nprint("hi")\n```\n\n```\nplain\n```',
                styleSheet: pocketMarkdownStyle(
                  Theme.of(context),
                  fontSize: 15,
                  color: Colors.black,
                ),
                builders: pocketMarkdownBuilders(),
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Python'), findsOneWidget);
    expect(find.text('Text'), findsOneWidget);
    expect(find.byTooltip('Copy'), findsNWidgets(2));
    // One line high: the word was not broken to fit a narrow column.
    expect(tester.getSize(find.text('Surface')).height, lessThan(30));
  });
}
