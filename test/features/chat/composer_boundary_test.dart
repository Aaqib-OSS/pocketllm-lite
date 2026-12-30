import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/design_system/design_system.dart';

void main() {
  const intro = Key('intro'), box = Key('box');

  Future<void> pump(
    WidgetTester tester, {
    required double boxHeight,
    double height = 800,
    double introHeight = 160,
    double keyboard = 0,
    VoidCallback? onBackground,
  }) async {
    tester.view.physicalSize = Size(360, height);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          Positioned.fill(child: GestureDetector(onTap: onBackground)),
          ComposerStage(
            body: ComposerStageIntro(
              child: IgnorePointer(
                child: SizedBox(key: intro, height: introHeight, width: 200),
              ),
            ),
            composer: SizedBox(key: box, height: boxHeight),
          ),
        ]),
      ),
    ));
  }

  testWidgets('resting content stays above the box at every height',
      (tester) async {
    for (final keyboard in const [0.0, 300.0]) {
      for (final boxHeight in const [80.0, 160.0, 320.0]) {
        await pump(tester, boxHeight: boxHeight, keyboard: keyboard);
        // Checked on the first frame, so it never overlaps for a moment.
        expect(
          tester.getBottomLeft(find.byKey(intro)).dy,
          tester.getTopLeft(find.byKey(box)).dy - ComposerStage.gap,
          reason: 'box $boxHeight, keyboard $keyboard',
        );
        expect(
          tester.getBottomLeft(find.byKey(box)).dy,
          800 - keyboard,
        );
      }
    }
  });

  testWidgets('content that does not fit scrolls instead of overlapping',
      (tester) async {
    await pump(tester, boxHeight: 200, height: 400, introHeight: 500);
    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomLeft(find.byKey(intro)).dy,
      tester.getTopLeft(find.byKey(box)).dy - ComposerStage.gap,
    );
  });

  testWidgets('touches around the content reach what is behind it',
      (tester) async {
    var taps = 0;
    await pump(tester, boxHeight: 160, onBackground: () => taps++);
    await tester.tapAt(const Offset(300, 100));
    await tester.tapAt(tester.getCenter(find.byKey(intro)));
    expect(taps, 2);
  });
}
