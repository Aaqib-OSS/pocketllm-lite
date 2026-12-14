import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/widgets/context_window_packer.dart';

void main() {
  testWidgets('measured context shows reported numbers, nothing to pick', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ContextWindowPacker(
            measured: true,
            showSimulatorControls: false,
            initialItems: [
              ContextBlockItem(
                id: 1,
                kind: ContextBlockKind.history,
                tokens: 50000,
                label: 'Used',
              ),
            ],
            windows: [200000],
            selectedWindow: 200000,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('25% used · 150,000 free'), findsOneWidget);
    expect(find.textContaining('50,000 / 200,000', findRichText: true),
        findsOneWidget);
    expect(find.text('Window'), findsNothing);
    expect(find.text('Attention fade'), findsNothing);
    expect(find.text('Add chunk'), findsNothing);
  });
}
