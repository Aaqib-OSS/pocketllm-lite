import 'package:flutter/material.dart';

/// A page with a message box at the bottom. [body] fills the whole area and
/// runs under the box, so glass has something to blur. Inside [body],
/// `MediaQuery.paddingOf(context).bottom` is the real height of [composer] at
/// every moment, so content can always stop above it.
class ComposerStage extends StatelessWidget {
  const ComposerStage({super.key, required this.body, required this.composer});

  final Widget body;
  final Widget composer;

  /// Space between resting content and the top of the message box.
  static const double gap = 20;

  /// How much room content needs at the bottom to stay clear of the box.
  static double clearance(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + gap;

  @override
  Widget build(BuildContext context) {
    return CustomMultiChildLayout(
      delegate: _StageLayout(),
      children: [
        LayoutId(
          id: _StageSlot.body,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  padding: media.padding.copyWith(
                    bottom: (constraints as _StageConstraints).composerHeight,
                  ),
                ),
                child: body,
              );
            },
          ),
        ),
        LayoutId(id: _StageSlot.composer, child: composer),
      ],
    );
  }
}

enum _StageSlot { body, composer }

/// Lays the message box out first, so the page knows its height in the same
/// frame. A [Scaffold] does the same for its bottom bar, but it would take the
/// touches meant for what is behind the page.
class _StageLayout extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final box = layoutChild(
      _StageSlot.composer,
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        maxHeight: size.height,
      ),
    );
    positionChild(_StageSlot.composer, Offset(0, size.height - box.height));
    layoutChild(_StageSlot.body, _StageConstraints(size, box.height));
    positionChild(_StageSlot.body, Offset.zero);
  }

  @override
  bool shouldRelayout(_StageLayout oldDelegate) => false;
}

/// Carries the height of the message box to the page's [LayoutBuilder].
class _StageConstraints extends BoxConstraints {
  _StageConstraints(super.size, this.composerHeight) : super.tight();

  final double composerHeight;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is _StageConstraints &&
      other.composerHeight == composerHeight;

  @override
  int get hashCode => Object.hash(super.hashCode, composerHeight);
}

/// Resting content for an empty page inside a [ComposerStage]. It sits above
/// the message box and scrolls when the space left is too small for it.
class ComposerStageIntro extends StatelessWidget {
  const ComposerStageIntro({
    super.key,
    required this.child,
    this.alignment = Alignment.bottomLeft,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final Alignment alignment;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: ComposerStage.clearance(context)),
      child: Align(
        alignment: alignment,
        child: SingleChildScrollView(
          reverse: true,
          // Touches next to the text reach what is behind it.
          hitTestBehavior: HitTestBehavior.deferToChild,
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}
