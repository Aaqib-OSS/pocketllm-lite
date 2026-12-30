import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'glass.dart';

/// Lifecycle states for the on-device Prompt Enhancer.
enum PromptEnhanceState {
  /// Completely idle — prismatic glow & review bar are strictly hidden (0% CPU).
  idle,

  /// Actively rewriting the prompt locally — full moving rim & in-glass caustic wave.
  enhancing,

  /// Enhanced text is ready — serene lingering shimmer + Accept / Reject bar visible.
  reviewing,
}

/// The message box of Chat and Code, in the app's liquid glass ([GlassPanel]):
/// a card with the text on top and one row of controls below it, resting on a [tray] for the things around the
/// conversation, such as the folder and the connected apps.
class ComposerShell extends StatefulWidget {
  const ComposerShell({
    super.key,
    required this.inputChild,
    required this.trailing,
    this.leading = const [],
    this.topBanner,
    this.tray,
    this.footerNote,
    this.enhanceState = PromptEnhanceState.idle,
    this.onAcceptEnhance,
    this.onRejectEnhance,
    this.focusNode,
    this.composerKey,
  });

  /// The text field.
  final Widget inputChild;

  /// Controls on the left. Put a [ComposerPill] in a [Flexible], so it can
  /// give up its label when the row gets tight.
  final List<Widget> leading;

  /// Controls on the right, ending with a [ComposerSendButton].
  final List<Widget> trailing;

  /// Rendered above [inputChild] (edit mode, attachments).
  final Widget? topBanner;

  /// The row the card rests on. See [ComposerTrayButton].
  final Widget? tray;

  /// Optional compact note below the composer.
  final Widget? footerNote;

  final PromptEnhanceState enhanceState;
  final VoidCallback? onAcceptEnhance;
  final VoidCallback? onRejectEnhance;

  /// The text field's focus node, for a subtle lift on focus.
  final FocusNode? focusNode;

  final Key? composerKey;

  static const double radius = 24;

  @override
  State<ComposerShell> createState() => _ComposerShellState();
}

class _ComposerShellState extends State<ComposerShell>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  late final _ComposerMotionState _motion;

  Duration _lastElapsed = Duration.zero;
  bool _isFocused = false;
  bool _appResumed = true;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _motion = _ComposerMotionState();
    _ticker = createTicker(_onTick);
    _bindFocusNode(widget.focusNode);
    _applyEnhanceTargets(widget.enhanceState, initial: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant ComposerShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode?.removeListener(_handleFocusChange);
      _bindFocusNode(widget.focusNode);
    }
    if (oldWidget.enhanceState != widget.enhanceState) {
      _applyEnhanceTargets(widget.enhanceState);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  void _bindFocusNode(FocusNode? node) {
    _isFocused = node?.hasFocus ?? false;
    node?.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    final nowFocused = widget.focusNode?.hasFocus ?? false;
    if (nowFocused == _isFocused) return;
    _isFocused = nowFocused;
    _updateLiftTargets();
    if (nowFocused && !_reducedMotion) {
      _motion.scaleVel += 0.12;
    }
    _syncTicker();
    if (mounted) setState(() {});
  }

  void _updateLiftTargets() {
    switch (widget.enhanceState) {
      case PromptEnhanceState.enhancing:
        _motion.targetScale = 1.018;
        _motion.targetLiftY = -2.4;
        break;
      case PromptEnhanceState.reviewing:
        _motion.targetScale = 1.008;
        _motion.targetLiftY = -1.2;
        break;
      case PromptEnhanceState.idle:
        _motion.targetScale = _isFocused ? 1.008 : 1.0;
        _motion.targetLiftY = _isFocused ? -1.4 : 0.0;
        break;
    }
  }

  void _applyEnhanceTargets(PromptEnhanceState state, {bool initial = false}) {
    _updateLiftTargets();
    switch (state) {
      case PromptEnhanceState.enhancing:
        _motion.targetGlow = 1.0;
        _motion.targetSpeed = 3.9;
        if (!initial) _motion.scaleVel += 0.22;
        break;
      case PromptEnhanceState.reviewing:
        _motion.targetGlow = 0.56;
        _motion.targetSpeed = 1.15;
        break;
      case PromptEnhanceState.idle:
        _motion.targetGlow = 0.0;
        _motion.targetSpeed = 1.4;
        if (!initial) _motion.scaleVel += 0.14;
        break;
    }
    if (_reducedMotion) {
      _motion.snapToTargets();
    }
    _syncTicker();
  }

  void _syncTicker() {
    if (!_appResumed || _reducedMotion) {
      if (_ticker.isActive) _ticker.stop();
      return;
    }
    if (!_motion.isAtRest && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    } else if (_motion.isAtRest && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1000000.0)
            .clamp(0.001, 0.04);
    _lastElapsed = elapsed;

    _motion.step(dt,
        activeGlow: widget.enhanceState != PromptEnhanceState.idle);
    if (_motion.isAtRest && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_handleFocusChange);
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(ComposerShell.radius);
    final showReview = widget.enhanceState == PromptEnhanceState.reviewing;

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.topBanner != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: widget.topBanner!,
            ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topRight,
            child: showReview
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _GlassDecisionButton(
                          label: 'Reject',
                          icon: Icons.close_rounded,
                          isAccept: false,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.onRejectEnhance?.call();
                          },
                        ),
                        const SizedBox(width: 8),
                        _GlassDecisionButton(
                          label: 'Accept',
                          icon: Icons.check_rounded,
                          isAccept: true,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            widget.onAcceptEnhance?.call();
                          },
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: widget.inputChild,
          ),
          Row(
            children: [
              Expanded(
                child: Row(children: widget.leading),
              ),
              ...widget.trailing,
            ],
          ),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _motion,
            builder: (context, child) {
              final glow = _motion.glowIntensity;
              return Transform.translate(
                offset: Offset(0, _motion.liftY),
                child: Transform.scale(
                  scale: _motion.scale,
                  child: Stack(
                    key: widget.composerKey,
                    clipBehavior: Clip.none,
                    children: [
                      // Colour shows only while a prompt is being improved.
                      if (glow > 0.005)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _ComposerOuterAuraPainter(
                                angleRad: _motion.glowAngle,
                                intensity: glow * (isDark ? 0.84 : 0.50),
                                borderRadius: ComposerShell.radius,
                              ),
                            ),
                          ),
                        ),
                      child!,
                      if (glow > 0.005)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ClipRRect(
                              borderRadius: radius,
                              child: CustomPaint(
                                painter: _ComposerInGlassCausticPainter(
                                  sweepPhase: _motion.sweepPhase,
                                  intensity: glow,
                                  isDark: isDark,
                                ),
                                foregroundPainter: _ComposerPrismRimPainter(
                                  angleRad: _motion.glowAngle,
                                  intensity: glow,
                                  borderRadius: ComposerShell.radius,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
            child: GlassPanel(
              radius: ComposerShell.radius,
              child: Material(
                type: MaterialType.transparency,
                child: widget.tray == null
                    ? content
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ComposerCard(child: content),
                          widget.tray!,
                        ],
                      ),
              ),
            ),
          ),
        ),
        if (widget.footerNote != null) widget.footerNote!,
      ],
    );
  }
}

/// The raised part of the glass, above the tray. A lighter layer of the same
/// panel, not a second blur.
class _ComposerCard extends StatelessWidget {
  const _ComposerCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: _ComposerCardPainter(
        fill: isDark
            ? colors.onSurface.withValues(alpha: 0.07)
            : colors.surfaceBright.withValues(alpha: 0.80),
        edge: isDark
            ? colors.onSurface.withValues(alpha: 0.12)
            : colors.onSurface.withValues(alpha: 0.09),
      ),
      child: child,
    );
  }
}

class _ComposerCardPainter extends CustomPainter {
  const _ComposerCardPainter({required this.fill, required this.edge});

  final Color fill;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = Radius.circular(ComposerShell.radius);
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, radius);
    canvas.drawRRect(rrect, Paint()..color = fill);
    // The panel's own rim runs along the top and sides, so only the lower
    // edge needs a line.
    canvas.clipRect(
      Rect.fromLTRB(0, size.height - radius.y, size.width, size.height),
    );
    canvas.drawRRect(
      rrect.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = edge,
    );
  }

  @override
  bool shouldRepaint(_ComposerCardPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.edge != edge;
}

/// A quiet text control in the composer's row, such as the approval mode or
/// the reasoning level. With an [icon] it shows only that when the label does
/// not fit.
class ComposerPill extends StatelessWidget {
  const ComposerPill({
    super.key,
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.icon,
    this.color,
    this.showChevron = false,
    this.iconOnlyWhenTight = false,
  });

  final String label;
  final String tooltip;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;
  final bool showChevron;

  /// Shows [icon] in place of the label, not next to it.
  final bool iconOnlyWhenTight;

  static const double _iconSize = 18;
  static const double _gap = 7;
  static const double _side = 8;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fg = (color ?? colors.onSurfaceVariant)
        .withValues(alpha: onTap == null ? 0.38 : 1);
    final style = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w500,
      letterSpacing: 0,
      color: fg,
    );

    return Semantics(
      button: true,
      enabled: onTap != null,
      label: '$tooltip: $label',
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final showLabel =
                  icon == null || _labelFits(context, style, constraints);
              final showIcon =
                  icon != null && !(iconOnlyWhenTight && showLabel);
              return ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _side),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (showIcon) Icon(icon, size: _iconSize, color: fg),
                      if (showIcon && showLabel) const SizedBox(width: _gap),
                      if (showLabel)
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: style,
                          ),
                        ),
                      if (showChevron && showLabel) ...[
                        const SizedBox(width: 3),
                        Icon(
                          LucideIcons.chevronDown,
                          size: 15,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  bool _labelFits(
    BuildContext context,
    TextStyle? style,
    BoxConstraints constraints,
  ) {
    if (!constraints.hasBoundedWidth) return true;
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final needed = painter.width.ceilToDouble() +
        (iconOnlyWhenTight ? 0 : _iconSize + _gap) +
        _side * 2 +
        (showChevron ? 18 : 0);
    painter.dispose();
    return needed <= constraints.maxWidth;
  }
}

/// What the button at the end of the composer does right now.
enum ComposerSendMode { send, stop, voice }

/// The rounded square at the end of the composer. Solid when it sends or
/// stops, quiet while there is nothing to send.
class ComposerSendButton extends StatelessWidget {
  const ComposerSendButton({
    super.key,
    required this.mode,
    required this.tooltip,
    required this.onTap,
    this.ready = true,
  });

  final ComposerSendMode mode;
  final String tooltip;
  final VoidCallback? onTap;

  /// Whether there is something to send.
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final solid = mode == ComposerSendMode.stop ||
        (mode == ComposerSendMode.send && ready);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: tooltip,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: solid
                      ? colors.onSurface
                      : colors.onSurface.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: Icon(
                    switch (mode) {
                      ComposerSendMode.send => LucideIcons.arrowUp,
                      ComposerSendMode.stop => Icons.stop_rounded,
                      ComposerSendMode.voice => LucideIcons.audioLines,
                    },
                    key: ValueKey(mode),
                    size: 20,
                    color: solid ? colors.surface : colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One control on the tray under the composer card.
class ComposerTrayButton extends StatelessWidget {
  const ComposerTrayButton({
    super.key,
    required this.label,
    required this.onTap,
    this.leading,
    this.trailing,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ComposerShell.radius),
        child: Opacity(
          opacity: onTap == null ? 0.45 : 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading != null) ...[
                    ExcludeSemantics(child: leading),
                    const SizedBox(width: 9),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 9),
                    ExcludeSemantics(child: trailing),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The blue folder on the composer tray.
class ComposerFolderIcon extends StatelessWidget {
  const ComposerFolderIcon({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(19, 16), painter: _FolderPainter());
}

class _FolderPainter extends CustomPainter {
  const _FolderPainter();

  // An illustration, not chrome: the same two blues in every theme.
  static const _back = Color(0xFF1597E5);
  static const _front = Color(0xFF45BDFB);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const r = Radius.circular(2.6);
    canvas.drawRRect(
      RRect.fromLTRBR(w * 0.06, 0, w * 0.52, h * 0.5, r),
      Paint()..color = _back,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(w * 0.06, h * 0.16, w * 0.94, h * 0.8, r),
      Paint()..color = _back,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(0, h * 0.38, w, h, const Radius.circular(3)),
      Paint()..color = _front,
    );
  }

  @override
  bool shouldRepaint(_FolderPainter oldDelegate) => false;
}

class _GlassDecisionButton extends StatelessWidget {
  const _GlassDecisionButton({
    required this.label,
    required this.icon,
    required this.isAccept,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isAccept;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color fg;
    final Color border;
    final List<Color> bg;

    if (isAccept) {
      fg = isDark ? const Color(0xFFA7F3D0) : const Color(0xFF047857);
      border = isDark ? const Color(0x616EE7B7) : const Color(0x57059669);
      bg = isDark
          ? const [Color(0x4210B981), Color(0x2934D399)]
          : const [Color(0x2E10B981), Color(0x1F059669)];
    } else {
      fg = isDark ? const Color(0xFFFECDD3) : const Color(0xFFBE123C);
      border = isDark ? const Color(0x52FDA4AF) : const Color(0x4DE11D48);
      bg = isDark
          ? const [Color(0x33F43F5E), Color(0x1FFB7185)]
          : const [Color(0x24F43F5E), Color(0x17E11D48)];
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 30,
          padding: const EdgeInsets.only(left: 10, right: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(colors: bg),
            border: Border.all(color: border, width: 1.0),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComposerMotionState extends ChangeNotifier {
  double scale = 1.0;
  double scaleVel = 0.0;
  double targetScale = 1.0;

  double liftY = 0.0;
  double liftVel = 0.0;
  double targetLiftY = 0.0;

  double glowIntensity = 0.0;
  double targetGlow = 0.0;
  double glowAngle = 0.35;
  double glowSpeed = 1.6;
  double targetSpeed = 1.6;
  double sweepPhase = 0.0;

  bool get isAtRest {
    if (targetGlow > 0.005 || glowIntensity > 0.004) return false;
    return (targetScale - scale).abs() < 0.0004 &&
        scaleVel.abs() < 0.001 &&
        (targetLiftY - liftY).abs() < 0.02 &&
        liftVel.abs() < 0.02;
  }

  void snapToTargets() {
    scale = targetScale;
    scaleVel = 0.0;
    liftY = targetLiftY;
    liftVel = 0.0;
    glowIntensity = targetGlow;
    glowSpeed = targetSpeed;
    notifyListeners();
  }

  void step(double dt, {required bool activeGlow}) {
    const subSteps = 3;
    final sdt = dt / subSteps;
    for (int i = 0; i < subSteps; i++) {
      final fScale = (targetScale - scale) * 320.0 - scaleVel * 20.0;
      scaleVel += fScale * sdt;
      scale = (scale + scaleVel * sdt).clamp(0.96, 1.04);

      final fLift = (targetLiftY - liftY) * 280.0 - liftVel * 19.0;
      liftVel += fLift * sdt;
      liftY = (liftY + liftVel * sdt).clamp(-6.0, 3.0);
    }

    glowIntensity += (targetGlow - glowIntensity) * (1.0 - math.exp(-7.0 * dt));
    glowSpeed += (targetSpeed - glowSpeed) * (1.0 - math.exp(-4.5 * dt));

    if (glowIntensity > 0.004) {
      glowAngle = (glowAngle + glowSpeed * dt) % (math.pi * 2.0);
      sweepPhase += dt * (activeGlow ? 2.4 : 1.0);
    } else if (targetGlow <= 0.001) {
      glowIntensity = 0.0;
    }

    notifyListeners();
  }
}

class _ComposerOuterAuraPainter extends CustomPainter {
  const _ComposerOuterAuraPainter({
    required this.angleRad,
    required this.intensity,
    required this.borderRadius,
  });

  final double angleRad;
  final double intensity;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).inflate(4.0);
    final rrect =
        RRect.fromRectAndRadius(rect, Radius.circular(borderRadius + 4));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14.0)
      ..shader = SweepGradient(
        transform: GradientRotation(angleRad),
        colors: [
          const Color(0xFF38BDF8).withValues(alpha: 0.72 * intensity),
          const Color(0xFF6366F1).withValues(alpha: 0.80 * intensity),
          const Color(0xFFD946EF).withValues(alpha: 0.78 * intensity),
          const Color(0xFFFB923C).withValues(alpha: 0.48 * intensity),
          const Color(0xFF10B981).withValues(alpha: 0.68 * intensity),
          const Color(0xFF38BDF8).withValues(alpha: 0.72 * intensity),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _ComposerOuterAuraPainter old) =>
      old.angleRad != angleRad || old.intensity != intensity;
}

class _ComposerInGlassCausticPainter extends CustomPainter {
  const _ComposerInGlassCausticPainter({
    required this.sweepPhase,
    required this.intensity,
    required this.isDark,
  });

  final double sweepPhase;
  final double intensity;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final alphaMult = intensity * (isDark ? 0.50 : 0.24);
    final sx = 0.5 + math.cos(sweepPhase) * 0.42;
    final sy = 0.5 + math.sin(sweepPhase * 0.78) * 0.36;

    void drawWave(Offset center, double rx, double ry, Color color) {
      final rect =
          Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
      final paint = Paint()
        ..blendMode = isDark ? BlendMode.screen : BlendMode.srcOver
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22.0)
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alphaMult),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(rect);
      canvas.drawOval(rect, paint);
    }

    drawWave(
      Offset(size.width * sx, size.height * sy),
      size.width * 0.36,
      size.height * 0.75,
      const Color(0xFF38BDF8),
    );
    drawWave(
      Offset(size.width * (1.0 - sx), size.height * (1.0 - sy)),
      size.width * 0.40,
      size.height * 0.80,
      const Color(0xFFD946EF),
    );
    drawWave(
      Offset(size.width * 0.5, size.height * 0.96),
      size.width * 0.34,
      size.height * 0.55,
      const Color(0xFF10B981),
    );
  }

  @override
  bool shouldRepaint(covariant _ComposerInGlassCausticPainter old) =>
      old.sweepPhase != sweepPhase ||
      old.intensity != intensity ||
      old.isDark != isDark;
}

class _ComposerPrismRimPainter extends CustomPainter {
  const _ComposerPrismRimPainter({
    required this.angleRad,
    required this.intensity,
    required this.borderRadius,
  });

  final double angleRad;
  final double intensity;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.9);
    final rrect =
        RRect.fromRectAndRadius(rect, Radius.circular(borderRadius - 0.9));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..shader = SweepGradient(
        transform: GradientRotation(angleRad),
        colors: [
          const Color(0xFF38BDF8).withValues(alpha: 0.12 * intensity),
          const Color(0xFF38BDF8).withValues(alpha: 0.96 * intensity),
          const Color(0xFFA78BFA).withValues(alpha: 1.00 * intensity),
          const Color(0xFFEC4899).withValues(alpha: 0.92 * intensity),
          Colors.white.withValues(alpha: 0.14 * intensity),
          const Color(0xFF34D399).withValues(alpha: 0.85 * intensity),
          const Color(0xFF38BDF8).withValues(alpha: 0.12 * intensity),
        ],
        stops: const [0.0, 0.13, 0.27, 0.42, 0.60, 0.82, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _ComposerPrismRimPainter old) =>
      old.angleRad != angleRad || old.intensity != intensity;
}
