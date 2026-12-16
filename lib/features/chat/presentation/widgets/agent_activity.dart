import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/avatar/inkfolk/inkfolk.dart';
import '../../../../design_system/design_system.dart';
import '../../domain/models/tool_call_record.dart';
import 'subagent_sheet.dart';
import 'thinking_trace.dart';

/// A 3x3 grid of cells that pulse in turn, with the current activity and how
/// long it has been running. Port of beui.dev's `AgentProgress`.
class AgentProgress extends StatefulWidget {
  const AgentProgress({super.key, required this.label, this.startedAt});

  final String label;

  /// When the work began. Without it, time counts from when this is shown.
  final DateTime? startedAt;

  @override
  State<AgentProgress> createState() => _AgentProgressState();
}

class _AgentProgressState extends State<AgentProgress>
    with SingleTickerProviderStateMixin {
  static const _period = Duration(milliseconds: 1550);
  static const _ease = Cubic(0.77, 0, 0.175, 1);

  late final AnimationController _controller =
      AnimationController(vsync: this, duration: _period)..repeat();
  late final DateTime _shownAt = DateTime.now();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static String formatElapsed(Duration elapsed) {
    final total = math.max(0, elapsed.inMilliseconds) / 1000;
    final minutes = total ~/ 60;
    final seconds = (total % 60).toStringAsFixed(1);
    return minutes > 0 ? '${minutes}m ${seconds}s' : '${seconds}s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final style = theme.textTheme.labelMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );

    return Semantics(
      label: '${widget.label}, in progress',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final elapsed =
              DateTime.now().difference(widget.startedAt ?? _shownAt);
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 16,
                child: Wrap(
                  spacing: 2,
                  runSpacing: 2,
                  children: [
                    for (var i = 0; i < 9; i++) _cell(i, colors, reduce),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                widget.label,
                style: style?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 8),
              Text(
                formatElapsed(elapsed),
                style: style?.copyWith(
                  color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cell(int index, ColorScheme colors, bool reduce) {
    // Each cell starts 140 ms after the previous one.
    final phase = (_controller.value - index * 0.14 / 1.55) % 1.0;
    final wave = _ease.transform(phase < 0.5 ? phase * 2 : 2 - phase * 2);
    final opacity = reduce ? 0.35 + 0.45 * wave : 0.28 + 0.72 * wave;
    return Transform.scale(
      scale: reduce ? 1 : 0.72 + 0.28 * wave,
      child: Container(
        width: 4,
        height: 4,
        decoration: BoxDecoration(
          color: colors.onSurface.withValues(alpha: opacity),
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }
}

/// The sub-agents a coding agent started during a reply, one row each. A row
/// opens that agent's activity.
class SubagentList extends StatelessWidget {
  const SubagentList({super.key, required this.records});

  final List<ToolCallRecord> records;

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final running = records.where((r) => !r.isDone).length;
    final count = records.length;
    final title = [
      count == 1 ? '1 agent' : '$count agents',
      if (running > 0 && count > 1) '$running working',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: GlassPanel(
        radius: 24,
        shadow: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 2),
                child: Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final record in records)
                _SubagentRow(
                  key: ValueKey('subagent_${record.id}'),
                  record: record,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubagentRow extends StatelessWidget {
  const _SubagentRow({super.key, required this.record});

  final ToolCallRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = subagentName(record);
    final typeValue = record.arguments['subagent_type'];
    final type = typeValue is String ? typeValue.trim() : '';
    final startedAt = record.startedAtMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(record.startedAtMs!);

    final Widget status = switch (record.status) {
      ToolCallStatus.success => _StatusLabel(
          icon: LucideIcons.check,
          label: 'Done',
          color: colors.onSurfaceVariant,
        ),
      ToolCallStatus.failed || ToolCallStatus.blocked => _StatusLabel(
          icon: LucideIcons.circleAlert,
          label: 'Failed',
          color: colors.error,
        ),
      ToolCallStatus.cancelled => _StatusLabel(
          icon: LucideIcons.square,
          label: 'Stopped',
          color: colors.onSurfaceVariant,
        ),
      _ => AgentProgress(label: 'Working', startedAt: startedAt),
    };

    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          HapticFeedback.selectionClick();
          unawaited(showSubagentSheet(context, record));
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              InkfolkAvatar(seed: record.id, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        status,
                        if (type.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              type,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant.withValues(
                                  alpha: 0.7,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: color,
              ),
        ),
      ],
    );
  }
}

/// Shown where a picture will appear while a model is drawing it: a field of
/// dots lit by two soft blobs that drift from corner to corner.
class ImageGenerationPlaceholder extends StatefulWidget {
  const ImageGenerationPlaceholder({super.key, this.prompt = '', this.size});

  final String prompt;

  /// Resolution label such as `1024 × 1024`, when it is known.
  final String? size;

  @override
  State<ImageGenerationPlaceholder> createState() =>
      _ImageGenerationPlaceholderState();
}

class _ImageGenerationPlaceholderState extends State<ImageGenerationPlaceholder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final still = MediaQuery.disableAnimationsOf(context);
    final prompt = widget.prompt.trim();

    Widget label = Text(
      'Generating image',
      style: theme.textTheme.labelLarge?.copyWith(
        color: colors.onSurface,
        fontWeight: FontWeight.w600,
      ),
    );
    if (!still) label = ShimmerText(child: label);

    return Semantics(
      label: 'Generating image',
      liveRegion: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: ColoredBox(
                  color: colors.surfaceContainerHigh,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _DotFieldPainter(
                              progress: _controller,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                      ),
                      if (widget.size != null)
                        Positioned(
                          right: 14,
                          bottom: 12,
                          child: Text(
                            widget.size!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            label,
            if (prompt.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '“$prompt”',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DotFieldPainter extends CustomPainter {
  _DotFieldPainter({required this.progress, required this.color})
      : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  /// Size and position of each blob at 0, 25, 50 and 75% of the loop, as
  /// (width, height, x, y) fractions; CSS `mask-size` and `mask-position`.
  static const _blobs = [
    [
      [0.52, 0.46, 0.16, 0.20],
      [0.46, 0.58, 0.84, 0.16],
      [0.60, 0.44, 0.82, 0.84],
      [0.48, 0.54, 0.14, 0.82],
    ],
    [
      [0.40, 0.40, 0.30, 0.32],
      [0.44, 0.38, 0.66, 0.30],
      [0.38, 0.46, 0.62, 0.68],
      [0.46, 0.40, 0.34, 0.66],
    ],
  ];

  Rect _blobAt(List<List<double>> frames, double t, Size size) {
    final scaled = t * frames.length;
    final index = scaled.floor() % frames.length;
    final from = frames[index];
    final to = frames[(index + 1) % frames.length];
    final k = Curves.easeInOut.transform(scaled - scaled.floor());
    double at(int i) => from[i] + (to[i] - from[i]) * k;
    final w = size.width * at(0);
    final h = size.height * at(1);
    return Rect.fromLTWH(
      (size.width - w) * at(2),
      (size.height - h) * at(3),
      w,
      h,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    final rects = [for (final frames in _blobs) _blobAt(frames, t, size)];
    final breathe = 0.775 - 0.225 * math.cos(t * 3 * 2 * math.pi);

    for (final rect in rects) {
      final glow = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: 0.10 * breathe),
            color.withValues(alpha: 0),
          ],
        ).createShader(rect);
      canvas.drawOval(rect, glow);
    }

    const spacing = 11.0;
    final dot = Paint();
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        var light = 0.0;
        for (final rect in rects) {
          final dx = (x - rect.center.dx) / (rect.width / 2);
          final dy = (y - rect.center.dy) / (rect.height / 2);
          light = math.max(light, 1 - math.sqrt(dx * dx + dy * dy));
        }
        final alpha = 0.10 + 0.75 * breathe * light.clamp(0.0, 1.0);
        dot.color = color.withValues(alpha: alpha);
        canvas.drawCircle(Offset(x, y), 1.3 + 0.7 * light.clamp(0.0, 1.0), dot);
      }
    }
  }

  @override
  bool shouldRepaint(_DotFieldPainter oldDelegate) =>
      oldDelegate.color != color;
}
