import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/composer_plus_sheet.dart';

Future<PlusSheetResult?> _open(
  WidgetTester tester, {
  bool generating = false,
  String tile = 'MCP server',
}) async {
  PlusSheetResult? result;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showComposerPlusSheet(
                context: context,
                supportsImageInput: true,
                isGenerating: generating,
                hasEnhancer: false,
                isEnhancing: false,
                useWebSearch: false,
                personas: const [],
                activePersonaId: null,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(tile));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  testWidgets('the plus sheet offers MCP server and returns its action',
      (tester) async {
    final result = await _open(tester);
    expect(result, isA<PlusSheetAction>());
    expect((result as PlusSheetAction).action, PlusAction.connectMcp);
  });

  testWidgets('MCP server is disabled while a reply is generating',
      (tester) async {
    final result = await _open(tester, generating: true);
    expect(result, isNull);
  });

  testWidgets('the plus sheet offers Decide and returns its action',
      (tester) async {
    final result = await _open(tester, tile: 'Decide');
    expect((result as PlusSheetAction).action, PlusAction.quickDecision);
  });
}
