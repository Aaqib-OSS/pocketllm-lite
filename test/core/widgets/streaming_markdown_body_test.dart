import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/utils/markdown_handlers.dart';
import 'package:pocketllm_lite/core/widgets/pocket_markdown.dart';
import 'package:pocketllm_lite/core/widgets/streaming_markdown_body.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 360,
          child: SingleChildScrollView(child: child),
        ),
      ),
    );
  }

  testWidgets(
    'keeps completed block widget instance identical while tail updates',
    (tester) async {
      final tapped = <String?>[];

      Widget buildStreaming(
        String data, {
        required MarkdownTapLinkCallback onTapLink,
      }) {
        return wrap(
          Builder(
            builder: (context) => StreamingMarkdownBody(
              data: data,
              builders: pocketMarkdownBuilders(),
              // ignore: deprecated_member_use
              imageBuilder: MarkdownHandlers.imageBuilder,
              styleSheet: pocketMarkdownStyle(
                Theme.of(context),
                fontSize: 15,
                color: Colors.black,
              ),
              onTapLink: onTapLink,
            ),
          ),
        );
      }

      const textA = '[Blorple docs](https://blorple.app)\n\nActive tail';
      await tester.pumpWidget(
        buildStreaming(
          textA,
          onTapLink: (_, href, __) => tapped.add('first:$href'),
        ),
      );

      final completedFinder = find.byKey(const ValueKey<String>('completed_0'));
      final tailFinder = find.byKey(const ValueKey<String>('tail'));
      expect(completedFinder, findsOneWidget);
      expect(tailFinder, findsOneWidget);

      final firstCompletedWidget = tester.widget<MarkdownBody>(completedFinder);
      final firstTailWidget = tester.widget<MarkdownBody>(tailFinder);
      expect(firstCompletedWidget.data, startsWith('[Blorple docs]'));
      expect(firstTailWidget.data, 'Active tail');

      // Pump A + more text with a fresh onTapLink closure: completed block must
      // stay the identical widget instance.
      const textB = '$textA growing with more tokens';
      await tester.pumpWidget(
        buildStreaming(
          textB,
          onTapLink: (_, href, __) => tapped.add('second:$href'),
        ),
      );

      final secondCompletedWidget =
          tester.widget<MarkdownBody>(completedFinder);
      final secondTailWidget = tester.widget<MarkdownBody>(tailFinder);
      expect(
        identical(firstCompletedWidget, secondCompletedWidget),
        isTrue,
        reason: 'Completed block widget must stay the exact same instance',
      );
      expect(secondTailWidget.data, 'Active tail growing with more tokens');

      // Pump a third block: block 0 stays identical, block 1 becomes cached.
      const textC = '$textB\n\nThird block streaming';
      await tester.pumpWidget(
        buildStreaming(
          textC,
          onTapLink: (_, href, __) => tapped.add('third:$href'),
        ),
      );

      final thirdCompleted0 = tester.widget<MarkdownBody>(completedFinder);
      final completed1Finder =
          find.byKey(const ValueKey<String>('completed_1'));
      expect(identical(firstCompletedWidget, thirdCompleted0), isTrue);
      expect(completed1Finder, findsOneWidget);
      expect(
        tester.widget<MarkdownBody>(tailFinder).data,
        'Third block streaming',
      );

      // Links in cached completed blocks still invoke the latest callback.
      await tester.tap(find.text('Blorple docs'));
      await tester.pump();
      expect(tapped, ['third:https://blorple.app']);
    },
  );

  testWidgets(
    'matches single MarkdownBody height and spacing with zero jump on completion',
    (tester) async {
      const sample = '# Heading\n\n'
          'First paragraph with **emphasis** and `code`.\n\n'
          '```python\nprint("hello")\n```\n\n'
          '- alpha\n\n- beta\n\n'
          '> Quoted insight\n\n'
          '| Col A | Col B |\n|---|---|\n| 1 | 2 |\n\n'
          'Final paragraph.';

      const streamingKey = ValueKey<String>('streaming_box');
      const singleKey = ValueKey<String>('single_box');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (context) {
                  final style = pocketMarkdownStyle(
                    Theme.of(context),
                    fontSize: 15,
                    color: Colors.black,
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        key: streamingKey,
                        width: 340,
                        child: StreamingMarkdownBody(
                          data: sample,
                          builders: pocketMarkdownBuilders(),
                          styleSheet: style,
                        ),
                      ),
                      SizedBox(
                        key: singleKey,
                        width: 340,
                        child: MarkdownBody(
                          data: sample,
                          builders: pocketMarkdownBuilders(),
                          styleSheet: style,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );

      final streamingSize = tester.getSize(find.byKey(streamingKey));
      final singleSize = tester.getSize(find.byKey(singleKey));
      expect(streamingSize.height, equals(singleSize.height));
      expect(find.byType(PocketCodeBlock), findsNWidgets(2));
    },
  );

  testWidgets(
    'falls back to single MarkdownBody when reference-style link definitions appear',
    (tester) async {
      String? tappedHref;

      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) => StreamingMarkdownBody(
              data: 'Read [Blorple][site] now.\n\n[site]: https://blorple.app',
              builders: pocketMarkdownBuilders(),
              styleSheet: pocketMarkdownStyle(
                Theme.of(context),
                fontSize: 15,
                color: Colors.black,
              ),
              onTapLink: (_, href, __) => tappedHref = href,
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey<String>('single_fallback')),
        findsOneWidget,
      );
      await tester.tap(find.textContaining('Blorple'));
      await tester.pump();
      expect(tappedHref, 'https://blorple.app');
    },
  );
}
