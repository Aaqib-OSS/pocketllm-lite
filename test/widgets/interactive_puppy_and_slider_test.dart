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
    // Before stepping: the flee target is random, and a cornered puppy can
    // arrive within a few frames and drop the reaction.
    expect(ctrl.emote, '!?');
    await tester.pump(const Duration(milliseconds: 120));
  });

  testWidgets(
      'InteractivePuppyCanvas stops stepping and resets UI springs when dimmedForSessions is true',
      (tester) async {
    final ctrl = InteractivePuppyController();
    addTearDown(ctrl.dispose);

    Widget buildHost(bool dimmed) => MaterialApp(
          theme: ThemeData.light().copyWith(
            extensions: [PocketDesignTokens.light()],
          ),
          home: Scaffold(
            body: SizedBox(
              width: 390,
              height: 760,
              child: InteractivePuppyCanvas(
                controller: ctrl,
                dimmedForSessions: dimmed,
              ),
            ),
          ),
        );

    await tester.pumpWidget(buildHost(false));
    await tester.pump(const Duration(milliseconds: 80));
    ctrl.fabPeedOn = true;
    ctrl.fabRot.v = 120.0;
    ctrl.pillY.x = -12.0;

    await tester.pumpWidget(buildHost(true));
    expect(ctrl.fabPeedOn, isFalse);
    expect(ctrl.fabRot.v, 0.0);
    expect(ctrl.pillY.x, 0.0);

    final timeWhenPaused = ctrl.timeSec;
    await tester.pump(const Duration(milliseconds: 250));
    expect(ctrl.timeSec, equals(timeWhenPaused));
  });

  testWidgets(
      'InteractivePuppyCanvas inside FractionalTranslation with anchor resolver builds without layout assertion',
      (tester) async {
    final stageKey = GlobalKey();
    final titleKey = GlobalKey();
    final ctrl = InteractivePuppyController();
    addTearDown(ctrl.dispose);

    ctrl.anchorResolver = () {
      final stageObj = stageKey.currentContext?.findRenderObject();
      final targetObj = titleKey.currentContext?.findRenderObject();
      if (stageObj is! RenderBox ||
          !stageObj.attached ||
          !stageObj.hasSize ||
          stageObj.debugNeedsLayout ||
          targetObj is! RenderBox ||
          !targetObj.attached ||
          !targetObj.hasSize ||
          targetObj.debugNeedsLayout) {
        return const CodeScreenAnchors();
      }
      final topLeft = targetObj.localToGlobal(Offset.zero, ancestor: stageObj);
      return CodeScreenAnchors(titleRect: topLeft & targetObj.size);
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light().copyWith(
          extensions: [PocketDesignTokens.light()],
        ),
        home: FractionalTranslation(
          translation: const Offset(0.25, 0),
          child: Scaffold(
            body: Stack(
              key: stageKey,
              children: [
                Positioned(
                  top: 24,
                  left: 24,
                  child: SizedBox(key: titleKey, width: 120, height: 36),
                ),
                Positioned.fill(
                  child: InteractivePuppyCanvas(controller: ctrl),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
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
