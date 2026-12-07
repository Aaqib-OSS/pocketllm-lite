import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/design_system/pocket_design_system.dart';
import 'package:pocketllm_lite/core/widgets/ascii_art_engine/ascii_art_engine.dart';

void main() {
  testWidgets(
      'InteractivePuppyCanvas mounts, steps, reacts, and disposes cleanly',
      (tester) async {
    final ctrl = InteractivePuppyController();
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light().copyWith(
          extensions: [PocketDesignTokens.light()],
        ),
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 760,
            child: InteractivePuppyCanvas(controller: ctrl),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 80));
    ctrl.handleOpenSpaceTap(const Offset(120, 420), enableHaptics: false);
    await tester.pump(const Duration(milliseconds: 120));
    ctrl.triggerFlee(Offset(ctrl.x, ctrl.y), enableHaptics: false);
    await tester.pump(const Duration(milliseconds: 120));

    expect(ctrl.emote, '!?');
  });

  testWidgets('PocketPrecisionBarSlider supports enabled and disabled states',
      (tester) async {
    var value = 4.0;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light().copyWith(
          extensions: [PocketDesignTokens.light()],
        ),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                PocketPrecisionBarSlider(
                  label: 'Steps',
                  value: value,
                  min: 1,
                  max: 16,
                  step: 1,
                  decimals: 0,
                  onChanged: (v) => setState(() => value = v),
                ),
                const PocketPrecisionBarSlider(
                  label: 'Locked',
                  value: 2.0,
                  min: 1,
                  max: 5,
                  step: 0.5,
                  decimals: 1,
                  onChanged: null,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Steps'), findsOneWidget);
    expect(find.text('Locked'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
  });
}
