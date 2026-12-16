import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/utils/streaming_markdown_splitter.dart';

void main() {
  void expectRoundTrip(String input, StreamingMarkdownSplit split) {
    expect(
      '${split.completedBlocks.join()}${split.tail}',
      equals(input),
      reason: 'Joining completedBlocks + tail must match input verbatim',
    );
  }

  group('splitStreamingMarkdown', () {
    test('handles empty and single-paragraph inputs', () {
      final empty = splitStreamingMarkdown('');
      expect(empty.completedBlocks, isEmpty);
      expect(empty.tail, '');

      const single = 'Hello streaming world';
      final split = splitStreamingMarkdown(single);
      expect(split.completedBlocks, isEmpty);
      expect(split.tail, single);
      expectRoundTrip(single, split);
    });

    test(
        'splits completed paragraphs on blank lines and preserves leading/extra blanks',
        () {
      const text = '\n\nFirst paragraph.\n\n\nSecond paragraph.\n\nTail';
      final split = splitStreamingMarkdown(text);
      expect(split.completedBlocks, [
        '\n\nFirst paragraph.\n\n',
        '\nSecond paragraph.\n\n',
      ]);
      expect(split.tail, 'Tail');
      expectRoundTrip(text, split);
    });

    test('never splits inside fenced code blocks (backticks, tildes, indented)',
        () {
      const backtickFence =
          'Intro.\n\n```dart\nvoid main() {\n\n  print(1);\n}\n```\n\nAfter';
      final s1 = splitStreamingMarkdown(backtickFence);
      expect(s1.completedBlocks, [
        'Intro.\n\n',
        '```dart\nvoid main() {\n\n  print(1);\n}\n```\n',
      ]);
      expect(s1.tail, '\nAfter');
      expectRoundTrip(backtickFence, s1);

      const tildeFence = '~~~python\ndef f():\n\n    return 1\n~~~\nNext';
      final s2 = splitStreamingMarkdown(tildeFence);
      expect(s2.completedBlocks, [
        '~~~python\ndef f():\n\n    return 1\n~~~\n',
      ]);
      expect(s2.tail, 'Next');
      expectRoundTrip(tildeFence, s2);

      const indentedFence =
          '  ```js\n  const a = 1;\n\n  const b = 2;\n  ```\n\nDone';
      final s3 = splitStreamingMarkdown(indentedFence);
      expect(s3.completedBlocks, [
        '  ```js\n  const a = 1;\n\n  const b = 2;\n  ```\n',
      ]);
      expect(s3.tail, '\nDone');
      expectRoundTrip(indentedFence, s3);
    });

    test('never splits inside an unclosed fence', () {
      const unclosed =
          'Before.\n\n```dart\nint x = 1;\n\nint y = 2;\n\nstill open';
      final split = splitStreamingMarkdown(unclosed);
      expect(split.completedBlocks, ['Before.\n\n']);
      expect(split.tail, '```dart\nint x = 1;\n\nint y = 2;\n\nstill open');
      expectRoundTrip(unclosed, split);

      // Closing fence without trailing newline stays in tail until line ends.
      const closingWithoutNewline = '```dart\nx = 1\n\ny = 2\n```';
      final s2 = splitStreamingMarkdown(closingWithoutNewline);
      expect(s2.completedBlocks, isEmpty);
      expect(s2.tail, closingWithoutNewline);
      expectRoundTrip(closingWithoutNewline, s2);
    });

    test('handles nested fence lengths and mismatched fence characters', () {
      const nested = '````markdown\n'
          'Example:\n'
          '```dart\n'
          'print("hi");\n'
          '```\n\n'
          '~~~\n'
          'still inside 4-backtick fence\n'
          '````\n\n'
          'Outside.';
      final split = splitStreamingMarkdown(nested);
      expect(split.completedBlocks, [
        '````markdown\n'
            'Example:\n'
            '```dart\n'
            'print("hi");\n'
            '```\n\n'
            '~~~\n'
            'still inside 4-backtick fence\n'
            '````\n',
      ]);
      expect(split.tail, '\nOutside.');
      expectRoundTrip(nested, split);

      // Inline triple-backtick code span is not an opening fence.
      const inlineTicks = '```inline``` text\n\nNext paragraph';
      final s2 = splitStreamingMarkdown(inlineTicks);
      expect(s2.completedBlocks, ['```inline``` text\n\n']);
      expect(s2.tail, 'Next paragraph');
      expectRoundTrip(inlineTicks, s2);
    });

    test('never splits inside loose lists or indented continuations', () {
      const looseInProgress =
          '- first item\n\n  continuation para\n\n- second item\n\n';
      final s1 = splitStreamingMarkdown(looseInProgress);
      expect(s1.completedBlocks, isEmpty);
      expect(s1.tail, looseInProgress);
      expectRoundTrip(looseInProgress, s1);

      const looseFinished =
          '1. first\n\n   ```dart\n   a();\n\n   b();\n   ```\n\n2. second\n\nAfter list.';
      final s2 = splitStreamingMarkdown(looseFinished);
      expect(s2.completedBlocks, [
        '1. first\n\n   ```dart\n   a();\n\n   b();\n   ```\n\n2. second\n\n',
      ]);
      expect(s2.tail, 'After list.');
      expectRoundTrip(looseFinished, s2);

      // Paragraph interrupted by a list without a blank line.
      const interrupted = 'Steps:\n- one\n\n- two\n\nDone';
      final s3 = splitStreamingMarkdown(interrupted);
      expect(s3.completedBlocks, ['Steps:\n- one\n\n- two\n\n']);
      expect(s3.tail, 'Done');
      expectRoundTrip(interrupted, s3);
    });

    test(
        'never splits inside tables, blockquotes, indented code, or math blocks',
        () {
      const table = '| A | B |\n|---|---|\n| 1 | 2 |\n| 3 | 4 |';
      final t1 = splitStreamingMarkdown(table);
      expect(t1.completedBlocks, isEmpty);
      expect(t1.tail, table);

      const tableDone = '$table\n\nFollowing.';
      final t2 = splitStreamingMarkdown(tableDone);
      expect(t2.completedBlocks, ['$table\n\n']);
      expect(t2.tail, 'Following.');
      expectRoundTrip(tableDone, t2);

      const quote = '> line 1\n>\n> line 2\n\n> line 3\n\nAfter quote';
      final q = splitStreamingMarkdown(quote);
      expect(q.completedBlocks, ['> line 1\n>\n> line 2\n\n> line 3\n\n']);
      expect(q.tail, 'After quote');
      expectRoundTrip(quote, q);

      const indented = '    code 1\n\n    code 2\n\nAfter indented';
      final ind = splitStreamingMarkdown(indented);
      expect(ind.completedBlocks, ['    code 1\n\n    code 2\n\n']);
      expect(ind.tail, 'After indented');
      expectRoundTrip(indented, ind);

      const math =
          r'$$' '\n' r'x = 1' '\n\n' r'y = 2' '\n' r'$$' '\n\nAfter math';
      final m = splitStreamingMarkdown(math);
      expect(m.completedBlocks,
          [r'$$' '\n' r'x = 1' '\n\n' r'y = 2' '\n' r'$$' '\n\n']);
      expect(m.tail, 'After math');
      expectRoundTrip(math, m);
    });

    test('supports CRLF and never splits between CR and LF', () {
      const crlf = 'Para 1\r\n\r\n```dart\r\na\r\n\r\nb\r\n```\r\n\r\nPara 2';
      final split = splitStreamingMarkdown(crlf);
      expect(split.completedBlocks, [
        'Para 1\r\n\r\n',
        '```dart\r\na\r\n\r\nb\r\n```\r\n',
      ]);
      expect(split.tail, '\r\nPara 2');
      expectRoundTrip(crlf, split);

      // Cutoff right after trailing CR before LF arrives.
      const halfCrlf = 'Para 1\r\n\r';
      final half = splitStreamingMarkdown(halfCrlf);
      expect(half.completedBlocks, isEmpty);
      expect(half.tail, halfCrlf);
      expectRoundTrip(halfCrlf, half);
    });

    test(
        'property: every prefix of mixed markdown round-trips, is monotonic, and never splits inside fences',
        () {
      const sample = '''
# Overview

Here is a quick intro paragraph with **bold** and `inline`.

```dart
void greet() {
  // blank line inside backtick fence:

  print('hello');
}
```

````markdown
Nested fence example:
```python
def add(a, b):

    return a + b
```

Still inside outer 4-backtick fence!
````

  ~~~bash
  echo "indented tilde fence"

  echo "done"
  ~~~

- First loose list item

  Continuation paragraph for item 1.

  ```json
  {
    "a": 1,

    "b": 2
  }
  ```

- Second loose list item

> A blockquote line
>
> Second quoted paragraph

| Col 1 | Col 2 |
| --- | --- |
| Foo | Bar |
| Baz | Qux |

    indented code line 1

    indented code line 2

\$\$
E = mc^2

a^2 + b^2 = c^2
\$\$

Paragraph interrupted by fence:
```txt
line A

line B
```

Final trailing paragraph without newline''';

      // Collect character ranges strictly inside top-level fenced code blocks.
      final fenceInteriorRanges = <(int, int)>[];
      {
        var offset = 0;
        final lines = sample.split('\n');
        int? openStart;
        String? fenceChar;
        var fenceLen = 0;
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          final lineEnd = offset + line.length + (i < lines.length - 1 ? 1 : 0);
          final trimmed = line.trimLeft();
          final indent = line.length - trimmed.length;
          if (openStart == null) {
            if (indent <= 3 &&
                (trimmed.startsWith('```') || trimmed.startsWith('~~~'))) {
              final ch = trimmed[0];
              var len = 0;
              while (len < trimmed.length && trimmed[len] == ch) {
                len++;
              }
              if (ch != '`' || !trimmed.substring(len).contains('`')) {
                openStart = offset;
                fenceChar = ch;
                fenceLen = len;
              }
            }
          } else {
            if (indent <= 3 && trimmed.startsWith(fenceChar! * fenceLen)) {
              final rest = trimmed.replaceFirst(
                  RegExp('^${RegExp.escape(fenceChar)}+'), '');
              if (rest.trim().isEmpty) {
                fenceInteriorRanges.add((openStart, lineEnd));
                openStart = null;
                fenceChar = null;
                fenceLen = 0;
              }
            }
          }
          offset = lineEnd;
        }
      }
      expect(fenceInteriorRanges.length, equals(5));

      // Test both LF and CRLF variants across EVERY single character prefix.
      for (final variant in [sample, sample.replaceAll('\n', '\r\n')]) {
        var prevCompleted = const <String>[];
        for (var i = 0; i <= variant.length; i++) {
          final prefix = variant.substring(0, i);
          final split = splitStreamingMarkdown(prefix);

          // 1. Exact round-trip.
          expect(
            '${split.completedBlocks.join()}${split.tail}',
            equals(prefix),
            reason: 'Round-trip failed at prefix length $i',
          );

          // 2. Prefix monotonicity: once a block completes, it never changes.
          expect(
            split.completedBlocks.length,
            greaterThanOrEqualTo(prevCompleted.length),
            reason: 'Completed count shrank at prefix length $i',
          );
          for (var b = 0; b < prevCompleted.length; b++) {
            expect(
              split.completedBlocks[b],
              equals(prevCompleted[b]),
              reason: 'Completed block $b mutated at prefix length $i',
            );
          }
          prevCompleted = split.completedBlocks;

          // 3. No split boundary lands strictly inside a fenced code block (LF variant).
          if (identical(variant, sample)) {
            var pos = 0;
            for (final block in split.completedBlocks) {
              pos += block.length;
              for (final (start, end) in fenceInteriorRanges) {
                expect(
                  pos > start && pos < end,
                  isFalse,
                  reason:
                      'Split at $pos landed inside fence [$start, $end) for prefix $i',
                );
              }
            }
          }
        }
      }
    });
  });

  group('containsMarkdownLinkDefinitions', () {
    test('detects reference link and footnote definitions outside code blocks',
        () {
      expect(
        containsMarkdownLinkDefinitions(
            'See [docs][1].\n\n[1]: https://blorple.app'),
        isTrue,
      );
      expect(
        containsMarkdownLinkDefinitions('Note[^1].\n\n[^1]: Footnote text'),
        isTrue,
      );
      expect(
        containsMarkdownLinkDefinitions(
            'Inline [Source 1](citation://0) link.'),
        isFalse,
      );
      expect(
        containsMarkdownLinkDefinitions(
            '```md\n[1]: https://example.com\n```\n\nBody'),
        isFalse,
      );
      expect(
        containsMarkdownLinkDefinitions('    [1]: https://example.com\n\nBody'),
        isFalse,
      );
    });
  });
}
