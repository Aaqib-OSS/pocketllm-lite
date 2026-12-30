import 'package:flutter/material.dart';

/// Dissolves scrolling content into the page as it passes under a floating app
/// bar or composer.
///
/// This masks the content's own opacity instead of painting a blurred band on
/// top, so there is no rectangle and therefore no visible edge. The glass pills
/// and composer still blur the faint content that passes behind them.
class EdgeFade extends StatefulWidget {
  const EdgeFade({
    super.key,
    required this.child,
    this.top = 0,
    this.bottom = 0,
  });

  final Widget child;

  /// Height of the fading zone at the top, in logical pixels.
  final double top;

  /// Height of the fading zone at the bottom, in logical pixels.
  final double bottom;

  /// Eased opacity curve from the screen edge (0) to full content (1). Several
  /// stops avoid the banding a two-colour gradient shows.
  static const List<(double, double)> _curve = [
    (0.00, 0.00),
    (0.35, 0.05),
    (0.60, 0.14),
    (0.78, 0.38),
    (0.90, 0.72),
    (1.00, 1.00),
  ];

  @override
  State<EdgeFade> createState() => _EdgeFadeState();
}

class _EdgeFadeState extends State<EdgeFade> {
  // Kept while nothing about it changes, so scrolling does not rebuild it.
  Shader? _shader;
  Rect? _bounds;
  Color? _ink;

  @override
  void didUpdateWidget(EdgeFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.top != widget.top || oldWidget.bottom != widget.bottom) {
      _shader = null;
    }
  }

  Shader _mask(Rect bounds, Color ink) {
    if (_shader case final shader? when bounds == _bounds && ink == _ink) {
      return shader;
    }
    _bounds = bounds;
    _ink = ink;
    final height = bounds.height <= 0 ? 1.0 : bounds.height;
    final topZone = (widget.top / height).clamp(0.0, 0.48);
    final bottomZone = (widget.bottom / height).clamp(0.0, 0.48);
    final stops = <double>[];
    final colors = <Color>[];
    void add(double stop, double alpha) {
      stops.add(stop);
      colors.add(ink.withValues(alpha: alpha));
    }

    if (topZone > 0) {
      for (final (at, alpha) in EdgeFade._curve) {
        add(at * topZone, alpha);
      }
    } else {
      add(0, 1);
    }
    if (bottomZone > 0) {
      for (final (at, alpha) in EdgeFade._curve.reversed) {
        add(1 - at * bottomZone, alpha);
      }
    } else {
      add(1, 1);
    }
    return _shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
      stops: stops,
    ).createShader(bounds);
  }

  @override
  Widget build(BuildContext context) {
    // Only the alpha channel of the mask matters.
    final ink = Theme.of(context).colorScheme.onSurface;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => _mask(bounds, ink),
      child: PlainBackdrop(plain: true, child: widget.child),
    );
  }
}

/// Whether glass here has nothing behind it but its own shadow.
///
/// The fade draws its content as a picture of its own, so glass in a list
/// cannot see the page. Blurring the screen there is wasted work.
class PlainBackdrop extends InheritedWidget {
  const PlainBackdrop({super.key, required this.plain, required super.child});

  final bool plain;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlainBackdrop>()?.plain ??
      false;

  @override
  bool updateShouldNotify(PlainBackdrop oldWidget) => oldWidget.plain != plain;
}

/// An [EdgeFade] for a list below a pinned header. The top edge fades only
/// once the list has scrolled, so the first row looks normal at rest.
class ScrollFade extends StatefulWidget {
  const ScrollFade({super.key, required this.child});

  /// The vertical scroll view itself.
  final Widget child;

  static const double _height = 24;

  @override
  State<ScrollFade> createState() => _ScrollFadeState();
}

class _ScrollFadeState extends State<ScrollFade> {
  double _top = 0;

  bool _onScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (notification.depth == 0 && metrics.axis == Axis.vertical) {
      final top = metrics.extentBefore.clamp(0.0, ScrollFade._height);
      if (top != _top) setState(() => _top = top);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: EdgeFade(top: _top, child: widget.child),
      );
}
