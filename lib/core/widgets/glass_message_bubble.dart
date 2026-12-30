import 'package:blorple_shared/glass.dart';
import 'package:flutter/material.dart';

/// The sent-message bubble as liquid glass: the page blurs through a
/// translucent [tint], with a bright specular rim along the top and a hairline
/// edge matching the composer glass.
///
/// [tint] is the bubble colour from Appearance settings (neutral surface glass
/// by default); [opacity] is the message opacity setting (`1.0` = default glass
/// strength).
class GlassMessageBubble extends StatelessWidget {
  const GlassMessageBubble({
    super.key,
    required this.child,
    required this.tint,
    required this.borderRadius,
    required this.padding,
    this.opacity = 1.0,
    this.elevated = false,
  });

  final Widget child;
  final Color tint;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final double opacity;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final strength = opacity.clamp(0.0, 1.0) * tint.a;
    final (double topAlpha, double bottomAlpha) =
        isDark ? (0.72, 0.58) : (0.84, 0.68);
    final topColor = Color.lerp(
      tint,
      isDark ? colors.onSurface : colors.surfaceBright,
      isDark ? 0.06 : 0.36,
    )!;

    final shadow = BoxShadow(
      color: colors.shadow.withValues(
        alpha: isDark ? (elevated ? 0.42 : 0.28) : (elevated ? 0.14 : 0.06),
      ),
      blurRadius: elevated ? 24 : 12,
      offset: Offset(0, elevated ? 8 : 3),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          shadow,
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: GlassBlur(
          sigma: 20,
          borderRadius: borderRadius,
          shadow: shadow,
          child: CustomPaint(
            foregroundPainter: _BubbleRimPainter(
              highlight: isDark ? colors.onSurface : colors.surfaceBright,
              edge: colors.outlineVariant,
              isDark: isDark,
              borderRadius: borderRadius,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    topColor.withValues(alpha: topAlpha * strength),
                    tint.withValues(alpha: bottomAlpha * strength),
                  ],
                ),
              ),
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class _BubbleRimPainter extends CustomPainter {
  _BubbleRimPainter({
    required this.highlight,
    required this.edge,
    required this.isDark,
    required this.borderRadius,
  });

  final Color highlight;
  final Color edge;
  final bool isDark;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect.deflate(0.5));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = edge.withValues(alpha: isDark ? 0.36 : 0.46),
    );
    final fade = (borderRadius.topLeft.y * 1.6 / size.height).clamp(0.08, 0.55);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            highlight.withValues(alpha: isDark ? 0.26 : 0.95),
            highlight.withValues(alpha: 0),
          ],
          stops: [0, fade],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_BubbleRimPainter oldDelegate) =>
      oldDelegate.highlight != highlight ||
      oldDelegate.edge != edge ||
      oldDelegate.isDark != isDark ||
      oldDelegate.borderRadius != borderRadius;
}
