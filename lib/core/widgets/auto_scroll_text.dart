import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Single-line text that stays still when it fits, and gently scrolls
/// back-and-forth when it would otherwise be truncated with an ellipsis.
class AutoScrollText extends StatefulWidget {
  const AutoScrollText(
    this.text, {
    super.key,
    this.style,
    this.velocity = 32,
    this.edgePadding = 18,
    this.pauseFraction = 0.14,
  });

  final String text;
  final TextStyle? style;

  /// Horizontal scrolling speed in logical pixels per second.
  final double velocity;

  /// Extra travel so the last glyph is not glued to the clipping edge.
  final double edgePadding;

  /// Fraction of the cycle spent resting at each end.
  final double pauseFraction;

  @override
  State<AutoScrollText> createState() => _AutoScrollTextState();
}

class _AutoScrollTextState extends State<AutoScrollText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  double _lastTravel = 0;
  String? _animatedText;
  double? _animatedWidth;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle =
        DefaultTextStyle.of(context).style.merge(widget.style);
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: effectiveStyle),
          maxLines: 1,
          textDirection: textDirection,
          textScaler: textScaler,
        )..layout();

        if (!maxWidth.isFinite || painter.width <= maxWidth || reduceMotion) {
          if (_controller.isAnimating) _controller.stop();
          _animatedText = null;
          _animatedWidth = null;
          return Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: widget.style,
          );
        }

        final travel = painter.width - maxWidth + widget.edgePadding;
        final textChanged =
            _animatedText != widget.text || _animatedWidth != maxWidth;
        if (textChanged || (travel - _lastTravel).abs() > 0.5) {
          _lastTravel = travel;
          _animatedText = widget.text;
          _animatedWidth = maxWidth;
          final oneWay = travel / widget.velocity * 1000;
          final edgePause = math.max(900.0, oneWay * 0.18);
          _controller.duration = Duration(
            milliseconds: math.max(2600, (oneWay * 2 + edgePause * 2).round()),
          );
          if (textChanged) {
            _controller.reset();
          }
        }
        if (_controller.status == AnimationStatus.dismissed) {
          _controller.forward(from: 0);
        }

        final pause = widget.pauseFraction.clamp(0.05, 0.2);
        final moving = (1 - pause * 3) / 2;
        final animation = TweenSequence<double>([
          TweenSequenceItem(tween: ConstantTween(0), weight: pause),
          TweenSequenceItem(
            tween: Tween(begin: 0.0, end: 1.0)
                .chain(CurveTween(curve: Curves.easeInOut)),
            weight: moving,
          ),
          TweenSequenceItem(tween: ConstantTween(1), weight: pause),
          TweenSequenceItem(
            tween: Tween(begin: 1.0, end: 0.0)
                .chain(CurveTween(curve: Curves.easeInOut)),
            weight: moving,
          ),
          TweenSequenceItem(tween: ConstantTween(0), weight: pause),
        ]).animate(_controller);

        return SizedBox(
          width: maxWidth,
          height: painter.height,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, child) {
                return OverflowBox(
                  alignment: Alignment.centerLeft,
                  minWidth: 0,
                  maxWidth: double.infinity,
                  child: Transform.translate(
                    offset: Offset(-travel * animation.value, 0),
                    child: child,
                  ),
                );
              },
              child: Text(
                widget.text,
                maxLines: 1,
                softWrap: false,
                style: effectiveStyle,
              ),
            ),
          ),
        );
      },
    );
  }
}
