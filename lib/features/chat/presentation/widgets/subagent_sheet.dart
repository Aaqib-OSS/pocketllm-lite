import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/avatar/inkfolk/inkfolk.dart';
import '../../../../design_system/design_system.dart';
import '../../../code/services/agents/subagent_activity.dart';
import '../../domain/models/tool_call_record.dart';
import 'agent_activity.dart';

/// Opens what one sub-agent is doing: its task, its tool calls and messages,
/// and the chain of agents that led to it.
Future<void> showSubagentSheet(BuildContext context, ToolCallRecord record) {
  return showGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    density: GlassDensity.thick,
    builder: (_) => SubagentSheet(record: record),
  );
}

String subagentName(ToolCallRecord record) {
  final description = record.arguments['description'];
  return description is String && description.trim().isNotEmpty
      ? description.trim()
      : record.humanSummary;
}

class SubagentSheet extends ConsumerStatefulWidget {
  const SubagentSheet({super.key, required this.record});

  final ToolCallRecord record;

  @override
  ConsumerState<SubagentSheet> createState() => _SubagentSheetState();
}

class _SubagentSheetState extends ConsumerState<SubagentSheet> {
  static const _refreshEvery = Duration(seconds: 3);

  /// Agent names from the one started by the main agent down to the open one.
  late final List<String> _path = [subagentName(widget.record)];
  List<SubagentStep>? _steps;
  bool _loading = true;
  Timer? _timer;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    _timer?.cancel();
    final request = ++_request;
    final steps = await ref.read(subagentStepsLoaderProvider)(_path.last);
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      if (steps != null) _steps = steps;
    });
    final working = steps != null &&
        (steps.any((step) => step.isRunning) ||
            (_path.length == 1 && !widget.record.isDone));
    if (working) _timer = Timer(_refreshEvery, () => unawaited(_load()));
  }

  void _show(List<String> path) {
    HapticFeedback.selectionClick();
    setState(() {
      _path
        ..clear()
        ..addAll(path);
      _steps = null;
      _loading = true;
    });
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final record = widget.record;
    final top = _path.length == 1;
    final prompt = top ? '${record.arguments['prompt'] ?? ''}'.trim() : '';
    final result = top ? (record.error ?? record.rawOutput ?? '').trim() : '';
    final steps = _steps;
    final heading = theme.textTheme.labelMedium?.copyWith(
      color: colors.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );
    final body = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurface,
      height: 1.4,
    );

    return LiquidGlassSheetBody(
      title: _path.last,
      animateItems: false,
      children: [
        _Breadcrumbs(
          root: record.appName ?? 'Main agent',
          path: _path,
          onRoot: () => Navigator.of(context).pop(),
          onCrumb: (index) => _show(_path.sublist(0, index + 1)),
        ),
        if (top && !record.isDone)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: AgentProgress(
              label: 'Working',
              startedAt: record.startedAtMs == null
                  ? null
                  : DateTime.fromMillisecondsSinceEpoch(record.startedAtMs!),
            ),
          ),
        if (prompt.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Task', style: heading),
          const SizedBox(height: 6),
          _Folded(text: prompt, style: body),
        ],
        const SizedBox(height: 16),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(4),
            child: AgentProgress(label: 'Loading'),
          )
        else if (steps != null && steps.isNotEmpty) ...[
          Text('Activity', style: heading),
          const SizedBox(height: 4),
          for (final step in steps)
            _StepRow(
              step: step,
              onOpen: step.isSubagent && step.label.isNotEmpty
                  ? () => _show([..._path, step.label])
                  : null,
            ),
        ] else if (result.isEmpty)
          Text('No activity yet', style: heading),
        if (result.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(record.error != null ? 'Error' : 'Result', style: heading),
          const SizedBox(height: 6),
          SelectableText(result, style: body),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

class _Breadcrumbs extends StatelessWidget {
  const _Breadcrumbs({
    required this.root,
    required this.path,
    required this.onRoot,
    required this.onCrumb,
  });

  final String root;
  final List<String> path;
  final VoidCallback onRoot;
  final ValueChanged<int> onCrumb;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    Widget crumb(String label, {VoidCallback? onTap, String? seed}) {
      final current = onTap == null;
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, maxWidth: 220),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (seed != null) ...[
                  InkfolkAvatar(seed: seed, size: 26),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color:
                          current ? colors.onSurface : colors.onSurfaceVariant,
                      fontWeight: current ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Starts at the left edge; once the chain is wider than the sheet it
    // scrolls, with the open agent in view.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: Row(
          children: [
            crumb(root, onTap: onRoot),
            for (var i = 0; i < path.length; i++) ...[
              Icon(
                LucideIcons.chevronRight,
                size: 14,
                color: colors.onSurfaceVariant,
              ),
              crumb(
                path[i],
                seed: path[i],
                onTap: i == path.length - 1 ? null : () => onCrumb(i),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, this.onOpen});

  final SubagentStep step;
  final VoidCallback? onOpen;

  IconData get _icon => switch (step.kind) {
        'bash' => LucideIcons.terminal,
        'read' => LucideIcons.fileText,
        'edit' || 'write' || 'patch' => LucideIcons.pencil,
        'grep' || 'glob' || 'list' => LucideIcons.search,
        'webfetch' || 'websearch' => LucideIcons.globe,
        _ => LucideIcons.wrench,
      };

  /// Files are named by their last segment: every path in a project starts
  /// with the same long prefix, which made the rows look identical.
  String get _label {
    final label = step.label.isEmpty ? step.kind : step.label;
    return const {'read', 'edit', 'write'}.contains(step.kind)
        ? label.split('/').last
        : label;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (step.isMessage) {
      if (step.label.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Text(
          step.label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurface,
            height: 1.4,
          ),
        ),
      );
    }

    final failed = step.status == 'error';
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onOpen,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: onOpen == null ? 40 : 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              if (step.isSubagent)
                InkfolkAvatar(seed: step.label, size: 28)
              else
                SizedBox.square(
                  dimension: 28,
                  child: Icon(_icon, size: 17, color: colors.onSurfaceVariant),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (step.isRunning)
                const AgentProgress(label: '')
              else
                Icon(
                  failed ? LucideIcons.circleAlert : LucideIcons.check,
                  size: 16,
                  color: failed ? colors.error : colors.onSurfaceVariant,
                  semanticLabel: failed ? 'Failed' : 'Done',
                ),
              if (onOpen != null)
                Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A long block of text that shows its first lines until tapped open.
class _Folded extends StatefulWidget {
  const _Folded({required this.text, this.style});

  final String text;
  final TextStyle? style;

  @override
  State<_Folded> createState() => _FoldedState();
}

class _FoldedState extends State<_Folded> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      expanded: _open,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _open = !_open),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: double.infinity,
            child: Text(
              widget.text,
              maxLines: _open ? null : 4,
              overflow: _open ? null : TextOverflow.ellipsis,
              style: widget.style,
            ),
          ),
        ),
      ),
    );
  }
}
