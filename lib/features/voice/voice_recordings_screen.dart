import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/pocket_design_system.dart';
import '../../design_system/design_system.dart';

/// "All Recordings" screen designed as the home for upcoming on-device voice
/// cloning, matching the editorial warm-glow empty state with a "Coming Soon"
/// notice.
class VoiceRecordingsScreen extends StatelessWidget {
  const VoiceRecordingsScreen({super.key});

  void _showComingSoonSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    showGlassSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.onSurface.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'COMING SOON',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurface,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'On-device Voice Cloning',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Record short voice samples locally to create custom speaking '
                'voices that never leave your device. This feature is in '
                'development and will be available in a future update.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: PocketActionButton(
                  label: 'Got it',
                  height: 48,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final warmHeadlineColor = colors.onSurface;
    final warmGlowPrimary = colors.tertiary;
    final warmGlowSecondary = colors.surfaceContainerHighest;
    final arrowColor = colors.onSurfaceVariant;

    return Scaffold(
      backgroundColor: colors.surface,
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'All Recordings',
        titleWidget: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                'All Recordings',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: colors.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Coming Soon',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                  fontSize: 10.5,
                ),
              ),
            ),
          ],
        ),
        onBack: () {
          final router = GoRouter.maybeOf(context);
          if (router != null && router.canPop()) {
            router.pop();
          } else {
            Navigator.of(context).maybePop();
          }
        },
        actions: [
          AppIconButton(
            onPressed: () => context.push('/settings'),
            icon: AppIcons.gear,
            size: 19,
            color: colors.onSurfaceVariant,
            tooltip: 'Settings',
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Soft warm amber-peach ambient radial wash behind the hero.
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, 0.04),
                  radius: 0.65,
                  colors: [
                    warmGlowPrimary.withValues(alpha: isDark ? 0.16 : 0.14),
                    warmGlowSecondary.withValues(alpha: isDark ? 0.12 : 0.24),
                    colors.surface.withValues(alpha: 0),
                  ],
                  stops: const [0.0, 0.48, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 3),

                // Editorial headline + hand-drawn loop arrow + pill CTA.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Capture your voice,\nideas and stories.\nRecord to begin!',
                        textAlign: TextAlign.left,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: warmHeadlineColor,
                          fontWeight: FontWeight.w700,
                          height: 1.24,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: 120,
                        height: 108,
                        child: CustomPaint(
                          painter: _CurvedLoopArrowPainter(color: arrowColor),
                        ),
                      ),
                      const SizedBox(height: 18),
                      PocketActionButton(
                        label: 'Start Recording',
                        height: 52,
                        onPressed: () => _showComingSoonSheet(context),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Voice cloning · Coming soon',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(flex: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CurvedLoopArrowPainter extends CustomPainter {
  const _CurvedLoopArrowPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(w * 0.78, h * 0.16)
      ..cubicTo(
        w * 0.36,
        h * 0.24,
        w * 0.08,
        h * 0.10,
        w * 0.24,
        h * 0.02,
      )
      ..cubicTo(
        w * 0.44,
        -h * 0.04,
        w * 0.50,
        h * 0.48,
        w * 0.50,
        h * 0.90,
      );

    canvas.drawPath(path, paint);

    // Arrowhead pointing straight down at (w * 0.50, h * 0.90).
    final head = Path()
      ..moveTo(w * 0.37, h * 0.72)
      ..lineTo(w * 0.50, h * 0.92)
      ..lineTo(w * 0.63, h * 0.72);
    canvas.drawPath(head, paint);
  }

  @override
  bool shouldRepaint(_CurvedLoopArrowPainter old) => old.color != color;
}
