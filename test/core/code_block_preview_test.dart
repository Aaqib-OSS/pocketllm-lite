import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/widgets/pocket_markdown.dart';

// Its own file: widget tests fake all HTTP, which the preview server test needs.
void main() {
  const page = '<!DOCTYPE html><html><body></body></html>';

  testWidgets('only HTML blocks offer a preview', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            PocketCodeBlock(code: page, language: 'html'),
            PocketCodeBlock(code: 'print(1)', language: 'python'),
          ],
        ),
      ),
    ));

    expect(find.byTooltip('Preview'), findsOneWidget);
  });
}
