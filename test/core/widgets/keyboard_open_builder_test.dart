import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/widgets/keyboard_open_builder.dart';

void main() {
  testWidgets('builds once when the keyboard opens, not on every frame',
      (tester) async {
    addTearDown(tester.view.reset);
    final seen = <bool>[];
    await tester.pumpWidget(
      KeyboardOpenBuilder(
        builder: (_, open) {
          seen.add(open);
          return const SizedBox();
        },
      ),
    );
    for (final height in [100.0, 400.0, 800.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump();
    }
    expect(seen, [false, true]);

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    expect(seen, [false, true, false]);
  });
}
