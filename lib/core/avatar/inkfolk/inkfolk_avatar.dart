import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'inkfolk_renderer.dart';
import 'inkfolk_traits.dart';

/// A deterministic, offline Inkfolk portrait avatar for Agent Skills and
/// spawned subagents/tasks.
///
/// Always static (no CSS animation), memoized in [InkfolkRenderer], and wrapped
/// in a [RepaintBoundary] so scrolling lists stay smooth.
class InkfolkAvatar extends StatelessWidget {
  const InkfolkAvatar({
    super.key,
    required this.seed,
    this.fallbackKey = 'agent',
    this.size = 40,
    this.style = InkfolkStyle.folk,
    this.shape = InkfolkShape.circle,
    this.background,
    this.ringColor,
    this.ringWidth = 0,
    this.semanticLabel,
  });

  /// Stable identifier (e.g. `skill.id` or subagent id/seed). Never pass a
  /// mutable display name as the primary seed.
  final String? seed;

  /// Fallback identifier when [seed] is null or blank.
  final String fallbackKey;

  /// Width and height in logical pixels.
  final double size;

  /// Portrait style (`folk` colour or `ink` monochrome on paper).
  final InkfolkStyle style;

  /// Outer SVG clip shape.
  final InkfolkShape shape;

  /// Optional `#RRGGBB` or `'transparent'` background override.
  final String? background;

  /// Optional theme ring colour around the portrait.
  final Color? ringColor;
  final double ringWidth;

  /// Optional screen-reader label. When omitted the portrait is decorative.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final svgSize = size.round().clamp(16, 2048);
    final svg = InkfolkRenderer.render(
      seed: seed,
      fallbackKey: fallbackKey,
      style: style,
      shape: shape,
      size: svgSize,
      background: background,
    );

    final hasRing = ringColor != null && ringWidth > 0;
    final inset = hasRing ? ringWidth + 1.0 : 0.0;
    final innerSize = (size - inset * 2).clamp(1.0, size);

    Widget portrait = SvgPicture.string(
      svg,
      width: innerSize,
      height: innerSize,
      fit: BoxFit.contain,
    );

    if (hasRing) {
      portrait = Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: shape == InkfolkShape.circle
              ? BoxShape.circle
              : BoxShape.rectangle,
          borderRadius: shape == InkfolkShape.circle
              ? null
              : BorderRadius.circular(
                  shape == InkfolkShape.rounded ? size * 0.2 : 0,
                ),
          border: Border.all(color: ringColor!, width: ringWidth),
        ),
        child: portrait,
      );
    } else {
      portrait = SizedBox.square(dimension: size, child: portrait);
    }

    final bounded = RepaintBoundary(child: portrait);
    final label = semanticLabel;
    if (label == null) return ExcludeSemantics(child: bounded);
    return Semantics(
      label: label,
      image: true,
      child: ExcludeSemantics(child: bounded),
    );
  }
}

/// Overlapping row of Inkfolk portraits for a roster of spawned subagents,
/// mirroring `PixelOrbSwarmCluster` using theme tokens for borders and the
/// overflow `+N` chip.
class InkfolkRosterCluster extends StatelessWidget {
  const InkfolkRosterCluster({
    super.key,
    required this.seeds,
    this.avatarSize = 24,
    this.maxVisible = 4,
    this.overlap = 0.34,
    this.style = InkfolkStyle.folk,
    this.semanticLabel,
  });

  final List<String?> seeds;
  final double avatarSize;
  final int maxVisible;
  final double overlap;
  final InkfolkStyle style;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    if (seeds.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final visible = seeds.length > maxVisible ? maxVisible : seeds.length;
    final extra = seeds.length - visible;
    final step = avatarSize * (1 - overlap);
    final border = avatarSize >= 24 ? 2.0 : 1.5;
    final slot = avatarSize + border * 2;
    final count = visible + (extra > 0 ? 1 : 0);
    final width = step * (count - 1) + slot;

    final children = <Widget>[];
    for (var i = 0; i < visible; i++) {
      children.add(
        Positioned(
          left: step * i,
          top: 0,
          child: Container(
            width: slot,
            height: slot,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.surface,
            ),
            child: InkfolkAvatar(
              seed: seeds[i],
              fallbackKey: 'subagent-$i',
              size: avatarSize,
              style: style,
            ),
          ),
        ),
      );
    }

    if (extra > 0) {
      children.add(
        Positioned(
          left: step * visible,
          top: 0,
          child: Container(
            width: slot,
            height: slot,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.surface,
            ),
            child: Container(
              width: avatarSize,
              height: avatarSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surfaceContainerHighest,
              ),
              child: Text(
                '+$extra',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: avatarSize <= 20 ? 9 : null,
                    ),
              ),
            ),
          ),
        ),
      );
    }

    final cluster = SizedBox(
      width: width,
      height: slot,
      child: Stack(clipBehavior: Clip.none, children: children),
    );

    return Semantics(
      label: semanticLabel ?? '${seeds.length} subagents',
      child: ExcludeSemantics(child: cluster),
    );
  }
}
