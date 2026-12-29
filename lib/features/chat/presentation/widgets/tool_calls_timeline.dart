import 'package:pocketllm_lite/design_system/design_system.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/avatar/inkfolk/inkfolk.dart';
import '../../../../core/avatar/pixel_orb_avatar.dart';
import '../../../../core/avatar/pixel_orb_engine.dart';
import '../../../../core/avatar/pixel_orb_seed.dart';
import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../core/providers.dart';
import '../../../../services/connector_presets.dart';
import '../../../../services/local_app_connector_service.dart';
import '../../domain/models/tool_call_record.dart';
import 'activity_trace.dart';
import 'agent_activity.dart';
import 'draft_card.dart';
import 'thinking_trace.dart';

typedef ToolStepConfirmCallback = void Function(
  String callId,
  bool approved, {
  Map<String, dynamic>? editedArgs,
});

/// Reference-matching collapsible tool-calls & reasoning timeline embedded
/// directly inside assistant messages and live streaming turns.
class ToolCallsTimeline extends ConsumerStatefulWidget {
  const ToolCallsTimeline({
    super.key,
    required this.records,
    this.thinking = '',
    this.live = false,
    this.initiallyExpanded,
    this.onConfirmStep,
    this.onOpenUrl,
  });

  final List<ToolCallRecord> records;
  final String thinking;
  final bool live;
  final bool? initiallyExpanded;
  final ToolStepConfirmCallback? onConfirmStep;
  final ValueChanged<Uri>? onOpenUrl;

  @override
  ConsumerState<ToolCallsTimeline> createState() => _ToolCallsTimelineState();
}

class _ToolCallsTimelineState extends ConsumerState<ToolCallsTimeline> {
  bool? _manualExpanded;
  final Set<String> _expandedSteps = <String>{};

  @override
  Widget build(BuildContext context) {
    // Sub-agents get their own list, which stays in view when the trace of
    // ordinary steps is collapsed.
    final subagents = <ToolCallRecord>[];
    final records = <ToolCallRecord>[];
    for (final record in widget.records) {
      (record.isSubagentRun ? subagents : records).add(record);
    }
    final hasThinking = widget.thinking.trim().isNotEmpty;
    if (records.isEmpty && !hasThinking) {
      return subagents.isEmpty
          ? const SizedBox.shrink()
          : SubagentList(records: subagents);
    }

    final hasPendingConfirm = records.any(
      (r) => r.status == ToolCallStatus.awaitingConfirmation,
    );
    final isAnyRunning =
        widget.live || records.any((r) => r.status == ToolCallStatus.running);
    final expanded = _manualExpanded ??
        widget.initiallyExpanded ??
        (isAnyRunning || hasPendingConfirm);

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final connectors = ref.watch(localAppConnectorServiceProvider);

    final distinctIcons = _distinctVisualRecords(records);
    final headerText = _buildHeaderLabel(
      records: records,
      hasThinking: hasThinking,
      isAnyRunning: isAnyRunning,
    );

    Widget titleWidget = Text(
      headerText,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: colors.onSurfaceVariant,
        fontWeight: isAnyRunning ? FontWeight.w600 : FontWeight.w500,
        height: 1.3,
      ),
    );
    if (isAnyRunning) {
      titleWidget = ShimmerText(child: titleWidget);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: expanded,
          label: headerText,
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _manualExpanded = !expanded);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (distinctIcons.isNotEmpty) ...[
                      _OverlappingIconStack(
                        records: distinctIcons,
                        connectors: connectors,
                      ),
                      const SizedBox(width: 10),
                    ] else if (hasThinking) ...[
                      Icon(
                        LucideIcons.brain,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(child: titleWidget),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: expanded
              ? Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (hasThinking)
                        _TimelineThinkingStep(
                          thinking: widget.thinking,
                          live: widget.live && records.isEmpty,
                          hasNext: records.isNotEmpty,
                        ),
                      for (var i = 0; i < records.length; i++)
                        _TimelineStepRow(
                          record: records[i],
                          connectors: connectors,
                          isLast: i == records.length - 1,
                          expanded: _expandedSteps.contains(records[i].id),
                          onToggleExpand: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              if (!_expandedSteps.remove(records[i].id)) {
                                _expandedSteps.add(records[i].id);
                              }
                            });
                          },
                          onConfirmStep: widget.onConfirmStep,
                          onOpenUrl: widget.onOpenUrl,
                        ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
        if (subagents.isNotEmpty) SubagentList(records: subagents),
        for (final record in records)
          if (record.isGeneratingImage)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ImageGenerationPlaceholder(
                  key: ValueKey('image_${record.id}'),
                  prompt: (record.arguments['prompt'] ??
                          record.arguments['Prompt'] ??
                          '')
                      .toString(),
                ),
              ),
            ),
        // Drafts stay in view after the trace collapses.
        for (final record in records)
          if (DraftCard.handles(record))
            DraftCard(
              key: ValueKey('draft_${record.id}'),
              record: record,
              onConfirmStep: widget.onConfirmStep,
              leading: _ToolStepIcon(
                record: record,
                connectors: connectors,
                size: 24,
                borderRadius: 7,
              ),
            ),
      ],
    );
  }

  List<ToolCallRecord> _distinctVisualRecords(List<ToolCallRecord> records) {
    final seen = <String>{};
    final out = <ToolCallRecord>[];
    for (final r in records) {
      final key = r.packageName ?? r.connectorId ?? r.toolName;
      if (seen.add(key)) {
        out.add(r);
        if (out.length == 5) break;
      }
    }
    return out;
  }

  String _buildHeaderLabel({
    required List<ToolCallRecord> records,
    required bool hasThinking,
    required bool isAnyRunning,
  }) {
    if (records.isEmpty) {
      return isAnyRunning ? 'Thinking...' : 'Thought process';
    }
    final running = records.where((r) => r.status == ToolCallStatus.running);
    if (isAnyRunning && running.isNotEmpty) {
      if (running.length == 1) {
        return running.first.humanSummary;
      }
      return 'Running ${running.length} tools...';
    }
    final pending = records.where(
      (r) => r.status == ToolCallStatus.awaitingConfirmation,
    );
    if (pending.isNotEmpty) {
      return 'Waiting for confirmation';
    }
    final count = records.length;
    return count == 1 ? 'Used 1 tool' : 'Used $count tools';
  }
}

class _OverlappingIconStack extends StatelessWidget {
  const _OverlappingIconStack({
    required this.records,
    required this.connectors,
  });

  final List<ToolCallRecord> records;
  final LocalAppConnectorService connectors;

  static const double _size = 24;
  static const double _step = 18;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final width = _size + (records.length - 1) * _step;
    return SizedBox(
      width: width,
      height: _size,
      child: Stack(
        children: [
          for (var i = 0; i < records.length; i++)
            Positioned(
              left: i * _step,
              top: 0,
              child: Container(
                width: _size,
                height: _size,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: colors.surface,
                    width: 1.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: _ToolStepIcon(
                  record: records[i],
                  connectors: connectors,
                  size: _size - 3,
                  borderRadius: 5.5,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TimelineThinkingStep extends StatefulWidget {
  const _TimelineThinkingStep({
    required this.thinking,
    required this.live,
    required this.hasNext,
  });

  final String thinking;
  final bool live;
  final bool hasNext;

  @override
  State<_TimelineThinkingStep> createState() => _TimelineThinkingStepState();
}

class _TimelineThinkingStepState extends State<_TimelineThinkingStep> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final steps = parseThinkingSteps(widget.thinking);
    final title = widget.live
        ? (steps.isNotEmpty ? steps.last.title : 'Thinking...')
        : 'Thought process (${steps.length} ${steps.length == 1 ? 'step' : 'steps'})';

    return Stack(
      children: [
        if (widget.hasNext)
          Positioned(
            left: 14,
            top: 32,
            bottom: 4,
            child: Container(
              width: 1,
              color: colors.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 30,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: colors.onSurface.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(
                  LucideIcons.brain,
                  size: 15,
                  color: colors.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _open = !_open);
                      },
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w500,
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            _open
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'Reasoning',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topLeft,
                      child: _open
                          ? Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 600),
                                child: GlassPanel(
                                  radius: 22,
                                  density: GlassDensity.regular,
                                  shadow: false,
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      12,
                                      16,
                                      14,
                                    ),
                                    child: SelectableText(
                                      widget.thinking.trim(),
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TimelineStepRow extends StatelessWidget {
  const _TimelineStepRow({
    required this.record,
    required this.connectors,
    required this.isLast,
    required this.expanded,
    required this.onToggleExpand,
    this.onConfirmStep,
    this.onOpenUrl,
  });

  final ToolCallRecord record;
  final LocalAppConnectorService connectors;
  final bool isLast;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final ToolStepConfirmCallback? onConfirmStep;
  final ValueChanged<Uri>? onOpenUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasDetails = record.arguments.isNotEmpty ||
        record.rawOutput != null ||
        record.error != null ||
        record.hasDiff;

    Widget primary = Text(
      record.humanSummary,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w500,
        color: record.isError ? colors.error : colors.onSurface,
        height: 1.3,
      ),
    );
    if (record.status == ToolCallStatus.running) {
      primary = ShimmerText(child: primary);
    }

    final sources = const {'web_search', 'wikipedia_search', 'arxiv_search'}
            .contains(record.toolName)
        ? sourcesIn(record.rawOutput)
        : const <Uri>[];

    return Stack(
      children: [
        if (!isLast)
          Positioned(
            left: 14,
            top: 32,
            bottom: 4,
            child: Container(
              width: 1,
              color: colors.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 30,
              child: _ToolStepIcon(
                record: record,
                connectors: connectors,
                size: 28,
                borderRadius: 8,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLast ? 2 : 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: hasDetails ? onToggleExpand : null,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(child: primary),
                          if (hasDetails) ...[
                            const SizedBox(width: 4),
                            Icon(
                              expanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: colors.onSurfaceVariant,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 1),
                    if (record.hasSubagentIdentity) ...[
                      _SubagentIdentityRow(record: record),
                      const SizedBox(height: 3),
                    ],
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            record.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (record.durationMs != null) ...[
                          const SizedBox(width: 6),
                          Text(
                            '· ${record.durationMs} ms',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant.withValues(
                                alpha: 0.72,
                              ),
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (record.status == ToolCallStatus.awaitingConfirmation &&
                        onConfirmStep != null &&
                        !DraftCard.handles(record))
                      _InlineConfirmationCard(
                        key: ValueKey('confirm_${record.id}'),
                        record: record,
                        leading: _ToolStepIcon(
                          record: record,
                          connectors: connectors,
                          size: 24,
                          borderRadius: 7,
                        ),
                        onConfirmStep: onConfirmStep!,
                      ),
                    if (record.isError && record.error != null)
                      _ErrorQuickFixRow(record: record),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topLeft,
                      child: expanded && hasDetails
                          ? _StepPayloadDrawer(
                              record: record,
                              leading: _ToolStepIcon(
                                record: record,
                                connectors: connectors,
                                size: 24,
                                borderRadius: 7,
                              ),
                              sources: sources,
                              onOpenUrl: onOpenUrl,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SubagentIdentityRow extends StatelessWidget {
  const _SubagentIdentityRow({required this.record});

  final ToolCallRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final seed =
        (record.subagentSeed != null && record.subagentSeed!.trim().isNotEmpty)
            ? record.subagentSeed!.trim()
            : (record.targetPersonaId != null &&
                    record.targetPersonaId!.trim().isNotEmpty
                ? record.targetPersonaId!.trim()
                : null);
    final name =
        (record.targetName != null && record.targetName!.trim().isNotEmpty)
            ? record.targetName!.trim()
            : (record.targetPersonaId != null &&
                    record.targetPersonaId!.trim().isNotEmpty
                ? record.targetPersonaId!.trim()
                : null);
    final model =
        (record.targetModel != null && record.targetModel!.trim().isNotEmpty)
            ? record.targetModel!.trim()
            : null;
    if (seed == null && name == null && model == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (seed != null) ...[
            InkfolkAvatar(
              seed: seed,
              size: 18,
              semanticLabel: name != null ? '$name avatar' : 'Subagent avatar',
            ),
            const SizedBox(width: 6),
          ],
          if (name != null)
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (model != null) ...[
            if (name != null) const SizedBox(width: 6),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  model,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ToolStepIcon extends StatefulWidget {
  const _ToolStepIcon({
    required this.record,
    required this.connectors,
    required this.size,
    required this.borderRadius,
  });

  final ToolCallRecord record;
  final LocalAppConnectorService connectors;
  final double size;
  final double borderRadius;

  @override
  State<_ToolStepIcon> createState() => _ToolStepIconState();
}

class _ToolStepIconState extends State<_ToolStepIcon> {
  Uint8List? _loadedIcon;

  @override
  void initState() {
    super.initState();
    _resolveAsyncIfNeeded();
  }

  @override
  void didUpdateWidget(_ToolStepIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.record.packageName != widget.record.packageName) {
      _loadedIcon = null;
      _resolveAsyncIfNeeded();
    }
  }

  Future<void> _resolveAsyncIfNeeded() async {
    final pkg = widget.record.packageName;
    if (pkg == null || pkg.isEmpty) return;
    final cached = widget.connectors.getCachedIconForPackage(pkg);
    if (cached != null) {
      _loadedIcon = cached;
      return;
    }
    final bytes = await widget.connectors.loadIconForPackage(pkg);
    if (mounted && bytes != null) {
      setState(() => _loadedIcon = bytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final colors = Theme.of(context).colorScheme;

    // 1. Subagent / Persona handoff -> PixelOrbAvatar
    if (record.toolName == 'handoff_persona') {
      final seed = record.targetAvatarSeed != null &&
              PixelOrbSeedGenerator.isValidSeed(record.targetAvatarSeed)
          ? record.targetAvatarSeed
          : null;
      return RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: PixelOrbAvatar(
            seed: seed,
            fallbackKey: record.targetPersonaId ?? 'handoff',
            size: widget.size,
            ringWidth: 0,
            pulseOnTap: false,
            motion: PixelOrbMotion.staticFrame,
          ),
        ),
      );
    }

    // 2. Real phone app PNG cached by packageName or connectorId
    final cachedByPkg = widget.connectors.getCachedIconForPackage(
      record.packageName,
    );
    final cachedByConnector = record.connectorId != null
        ? widget.connectors.getCachedApp(record.connectorId!)?.iconPng
        : null;
    final iconBytes = _loadedIcon ?? cachedByPkg ?? cachedByConnector;

    if (iconBytes != null && iconBytes.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: Image.memory(
          iconBytes,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }

    if (record.toolName.startsWith('mcp__') && !record.isError) {
      return BrandLogo(
        asset: ConnectorPreset.logoForTool(record.toolName),
        size: widget.size,
      );
    }

    // 3. Internal tool flat vector badge (or fallback when uninstalled)
    final iconData = _vectorIconFor(record);
    final tint = record.isError ? colors.error : colors.onSurface;
    final bg = tint.withValues(alpha: record.isError ? 0.10 : 0.07);
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
      alignment: Alignment.center,
      child: Icon(
        iconData,
        size: widget.size * 0.56,
        color: tint,
      ),
    );
  }

  IconData _vectorIconFor(ToolCallRecord record) {
    if (record.isError) return LucideIcons.triangleAlert;
    switch (record.toolName) {
      case 'device_telemetry':
      case 'system_info':
        return LucideIcons.cpu;
      case 'calculator':
        return LucideIcons.calculator;
      case 'notes':
        return LucideIcons.notebookPen;
      case 'reminders':
        return LucideIcons.bellRing;
      case 'clipboard':
      case 'read_clipboard':
        return LucideIcons.clipboard;
      case 'local_rag_search':
        return LucideIcons.bookOpen;
      case 'list_calendar_events':
      case 'create_calendar_event':
        return LucideIcons.calendar;
      case 'draft_sms':
      case 'read_sms':
      case 'send_sms':
        return LucideIcons.messageSquare;
      case 'set_alarm':
      case 'set_timer':
        return LucideIcons.alarmClock;
      case 'project_chat_search':
      case 'project_chat_read':
        return LucideIcons.messagesSquare;
      case 'folder_search':
        return LucideIcons.folderSearch;
      case 'folder_read':
        return LucideIcons.fileText;
      case 'folder_write':
        return LucideIcons.filePen;
      case 'search_contacts':
        return LucideIcons.users;
      case 'draft_email':
        return LucideIcons.mail;
      case 'search_maps':
        return LucideIcons.mapPin;
      case 'dial_number':
        return LucideIcons.phone;
      case 'open_app':
        return LucideIcons.appWindow;
      case 'web_search':
      case 'wikipedia_search':
      case 'arxiv_search':
      case 'fetch_url':
      case 'open_url':
        return LucideIcons.globe;
      case 'shell_exec':
        return LucideIcons.terminal;
      case 'workspace_write':
        return LucideIcons.filePenLine;
      case 'workspace_read':
        return LucideIcons.fileCode;
      case 'surface_artifact':
        return LucideIcons.paperclip;
      default:
        return LucideIcons.wrench;
    }
  }
}

/// Unified liquid-glass tool card shell matching [DraftCard]: one [GlassPanel]
/// (radius 22, maxWidth 600, regular density, no shadow), a header row with a
/// small app/tool icon and a titleSmall w700 title, content, and
/// [PocketActionButton] actions.
class _ToolCardShell extends StatelessWidget {
  const _ToolCardShell({
    required this.leading,
    required this.title,
    this.titleColor,
    this.trailing,
    this.children = const <Widget>[],
    this.actions,
  });

  final Widget leading;
  final String title;
  final Color? titleColor;
  final Widget? trailing;
  final List<Widget> children;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: GlassPanel(
          radius: 22,
          density: GlassDensity.regular,
          shadow: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    leading,
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: titleColor ?? colors.onSurface,
                        ),
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 8),
                      trailing!,
                    ],
                  ],
                ),
                if (children.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ...children,
                ],
                if (actions != null && actions!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: actions!,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineConfirmationCard extends StatefulWidget {
  const _InlineConfirmationCard({
    super.key,
    required this.record,
    required this.leading,
    required this.onConfirmStep,
  });

  final ToolCallRecord record;
  final Widget leading;
  final ToolStepConfirmCallback onConfirmStep;

  @override
  State<_InlineConfirmationCard> createState() =>
      _InlineConfirmationCardState();
}

class _InlineConfirmationCardState extends State<_InlineConfirmationCard> {
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  double? _timerMinutes;
  DateTime? _selectedDate;
  bool _editingShell = false;
  TextEditingController? _shellCmdController;

  @override
  void dispose() {
    _shellCmdController?.dispose();
    super.dispose();
  }

  static String _formatTimerDuration(double mins) {
    final m = mins.round();
    if (m <= 0) return '0m';
    final h = m ~/ 60;
    final rem = m % 60;
    if (h == 0) return '${rem}m';
    if (rem == 0) return '${h}h';
    return '${h}h ${rem}m';
  }

  Widget _flatBadge(IconData icon, Color tint) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(7),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 13.5, color: tint),
    );
  }

  Widget _warningBox(BuildContext context, String warning) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.errorContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        warning,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.error,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _monoBlock(BuildContext context, String text) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.surfaceContainerHighest.withValues(alpha: 0.5),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: SelectableText(
        text,
        style: TextStyle(
          fontFamily: 'CascadiaMono',
          fontSize: 12,
          color: colors.onSurface,
          height: 1.4,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    // Cloud agent permission request card (uses the agent's exact option list)
    final permOpts = record.permissionOptions;
    if (permOpts != null && permOpts.isNotEmpty) {
      final rawWarning = record.error;
      final warning =
          rawWarning != null && rawWarning.isNotEmpty ? rawWarning : null;
      final commandText = record.arguments['command']?.toString() ??
          record.arguments['cmd']?.toString();
      final detailText = record.outputSummary ??
          (commandText != null && commandText.isNotEmpty
              ? '\$ $commandText'
              : (record.arguments.isNotEmpty
                  ? const JsonEncoder.withIndent('  ').convert(record.arguments)
                  : null));

      bool isRejectOption(Map<String, dynamic> opt) {
        final optId = opt['optionId']?.toString() ?? '';
        final optKind = (opt['kind']?.toString() ?? '').toLowerCase();
        return optKind.contains('reject') ||
            optKind.contains('deny') ||
            optKind.contains('cancel') ||
            optId == 'decline' ||
            optId == 'deny';
      }

      bool isPrimaryAllowOption(Map<String, dynamic> opt) {
        final optId = opt['optionId']?.toString() ?? '';
        final optKind = opt['kind']?.toString() ?? '';
        return optKind == 'allow_once' || optId == 'allow';
      }

      final orderedOpts = [
        ...permOpts.where(isPrimaryAllowOption),
        ...permOpts.where(
          (o) => !isPrimaryAllowOption(o) && !isRejectOption(o),
        ),
        ...permOpts.where(isRejectOption),
      ];

      return _ToolCardShell(
        leading: warning != null
            ? _flatBadge(LucideIcons.shieldAlert, colors.error)
            : widget.leading,
        title: record.humanSummary,
        titleColor: warning != null ? colors.error : colors.onSurface,
        actions: [
          for (final opt in orderedOpts)
            Builder(
              builder: (context) {
                final optId = opt['optionId']?.toString() ?? '';
                final optName = opt['name']?.toString() ?? optId;
                final optKind = opt['kind']?.toString() ?? '';
                final isReject = isRejectOption(opt);
                final isPrimaryAllow = isPrimaryAllowOption(opt);
                return PocketActionButton(
                  label: optName,
                  variant: isPrimaryAllow
                      ? (warning != null
                          ? PocketButtonVariant.danger
                          : PocketButtonVariant.primary)
                      : PocketButtonVariant.secondary,
                  onPressed: () {
                    if (isPrimaryAllow) {
                      HapticFeedback.mediumImpact();
                    } else if (isReject) {
                      HapticFeedback.lightImpact();
                    } else {
                      HapticFeedback.selectionClick();
                    }
                    widget.onConfirmStep(
                      record.id,
                      !isReject,
                      editedArgs: {
                        'selectedOptionId': optId,
                        'optionKind': optKind,
                      },
                    );
                  },
                );
              },
            ),
        ],
        children: [
          if (warning != null) ...[
            _warningBox(context, warning),
            if ((detailText != null && detailText.isNotEmpty) || record.hasDiff)
              const SizedBox(height: 10),
          ],
          if (detailText != null && detailText.isNotEmpty) ...[
            _monoBlock(context, detailText),
            if (record.hasDiff) const SizedBox(height: 10),
          ],
          if (record.hasDiff)
            _DiffPreviewBox(
              path: record.diffPath,
              oldText: record.diffOldText,
              newText: record.diffNewText,
            ),
        ],
      );
    }

    // Interactive Shell Approval Card (Approve / Edit / Deny)
    if (record.toolName == 'shell_exec') {
      final rawCmd = record.arguments['command']?.toString() ?? '';
      _shellCmdController ??= TextEditingController(text: rawCmd);
      final warning = record.error;

      return _ToolCardShell(
        leading: warning != null
            ? _flatBadge(LucideIcons.terminal, colors.error)
            : widget.leading,
        title: warning != null ? 'Security check' : 'Approve command',
        titleColor: warning != null ? colors.error : colors.onSurface,
        trailing: Text(
          record.arguments['background'] == true ? 'Background' : 'Shell',
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        actions: [
          PocketActionButton(
            label: 'Allow',
            variant: warning != null
                ? PocketButtonVariant.danger
                : PocketButtonVariant.primary,
            onPressed: () {
              HapticFeedback.mediumImpact();
              final edited = Map<String, dynamic>.from(record.arguments);
              edited['command'] = _shellCmdController!.text.trim();
              widget.onConfirmStep(
                record.id,
                true,
                editedArgs: edited,
              );
            },
          ),
          PocketActionButton(
            label: _editingShell ? 'Done' : 'Edit',
            variant: PocketButtonVariant.secondary,
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _editingShell = !_editingShell);
            },
          ),
          PocketActionButton(
            label: 'Deny',
            variant: PocketButtonVariant.secondary,
            onPressed: () {
              HapticFeedback.lightImpact();
              widget.onConfirmStep(record.id, false);
            },
          ),
        ],
        children: [
          if (warning != null) ...[
            _warningBox(context, warning),
            const SizedBox(height: 10),
          ],
          if (_editingShell)
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                controller: _shellCmdController,
                maxLines: 3,
                minLines: 1,
                style: TextStyle(
                  fontFamily: 'CascadiaMono',
                  fontSize: 12.5,
                  color: colors.onSurface,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.all(11),
                ),
              ),
            )
          else
            _monoBlock(context, '\$ ${_shellCmdController!.text}'),
        ],
      );
    }

    // Interactive Clock / Timer odometer scrubber card
    if (record.toolName == 'set_timer') {
      final rawSeconds = (record.arguments['seconds'] as num?)?.toDouble() ??
          ((record.arguments['minutes'] as num?)?.toDouble() ?? 10.0) * 60.0;
      final minutes = _timerMinutes ?? (rawSeconds / 60.0).clamp(1.0, 120.0);

      return _ToolCardShell(
        leading: widget.leading,
        title: record.arguments['label']?.toString() ?? 'Set Timer',
        actions: [
          PocketActionButton(
            label: 'Set Timer',
            variant: PocketButtonVariant.primary,
            onPressed: () {
              HapticFeedback.mediumImpact();
              final updated = Map<String, dynamic>.from(record.arguments);
              if (updated.containsKey('seconds')) {
                updated['seconds'] = (minutes * 60).round();
              } else {
                updated['minutes'] = minutes.round();
              }
              widget.onConfirmStep(record.id, true, editedArgs: updated);
            },
          ),
          PocketActionButton(
            label: 'Cancel',
            variant: PocketButtonVariant.secondary,
            onPressed: () {
              HapticFeedback.lightImpact();
              widget.onConfirmStep(record.id, false);
            },
          ),
        ],
        children: [
          PocketOdometerScrubber(
            value: minutes,
            min: 0,
            max: 120,
            startLabel: 'Now',
            endLabel: '+2h',
            needleColor: colors.onSurface,
            formatBadge: _formatTimerDuration,
            onChanged: (v) => setState(() => _timerMinutes = v),
          ),
        ],
      );
    }

    // Interactive Calendar picker card
    if (record.toolName == 'create_calendar_event') {
      final parsedStart = DateTime.tryParse(
        record.arguments['start']?.toString() ??
            record.arguments['start_iso']?.toString() ??
            record.arguments['date']?.toString() ??
            '',
      );
      final currentDate = _selectedDate ?? parsedStart ?? DateTime.now();
      final year = currentDate.year;
      final month = currentDate.month;
      final daysInMonth = DateUtils.getDaysInMonth(year, month);
      final firstWeekdayOffset = (DateTime(year, month, 1).weekday - 1) % 7;
      final hour = parsedStart?.hour ?? 9;
      final minute = (parsedStart?.minute ?? 0).toString().padLeft(2, '0');

      return _ToolCardShell(
        leading: widget.leading,
        title: record.arguments['title']?.toString() ?? 'Calendar Event',
        trailing: Text(
          '${_months[month - 1]} ${currentDate.day} · $hour:$minute',
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        actions: [
          PocketActionButton(
            label: 'Confirm',
            variant: PocketButtonVariant.primary,
            onPressed: () {
              HapticFeedback.mediumImpact();
              final updated = Map<String, dynamic>.from(record.arguments);
              if (_selectedDate != null) {
                final merged = DateTime(
                  _selectedDate!.year,
                  _selectedDate!.month,
                  _selectedDate!.day,
                  hour,
                  parsedStart?.minute ?? 0,
                );
                updated['start'] = merged.toIso8601String();
                updated.remove('start_iso');
              }
              widget.onConfirmStep(record.id, true, editedArgs: updated);
            },
          ),
          PocketActionButton(
            label: 'Cancel',
            variant: PocketButtonVariant.secondary,
            onPressed: () {
              HapticFeedback.lightImpact();
              widget.onConfirmStep(record.id, false);
            },
          ),
        ],
        children: [
          Row(
            children: [
              Text(
                '${_months[month - 1]} $year',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                ),
              ),
              const Spacer(),
              AppIconButton(
                icon: AppIcons.arrowBackRounded,
                tooltip: 'Previous day',
                size: 18,
                color: colors.onSurfaceVariant,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(
                    () => _selectedDate =
                        currentDate.subtract(const Duration(days: 1)),
                  );
                },
              ),
              AppIconButton(
                icon: AppIcons.arrowForwardRounded,
                tooltip: 'Next day',
                size: 18,
                color: colors.onSurfaceVariant,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(
                    () => _selectedDate =
                        currentDate.add(const Duration(days: 1)),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final d in const ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'])
                Expanded(
                  child: Center(
                    child: Text(
                      d,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 3,
              crossAxisSpacing: 3,
              childAspectRatio: 1.05,
            ),
            itemCount: firstWeekdayOffset + daysInMonth,
            itemBuilder: (context, idx) {
              if (idx < firstWeekdayOffset) return const SizedBox.shrink();
              final day = idx - firstWeekdayOffset + 1;
              final isSel = day == currentDate.day;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedDate = DateTime(year, month, day));
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSel ? colors.onSurface : Colors.transparent,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$day',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                      color: isSel ? colors.surface : colors.onSurface,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      );
    }

    final prettyArgs = const JsonEncoder.withIndent('  ').convert(
      record.arguments,
    );

    return _ToolCardShell(
      leading: widget.leading,
      title:
          'Confirm · ${record.appName ?? ToolCallRecord.readableToolName(record.toolName)}',
      actions: [
        PocketActionButton(
          label: 'Confirm',
          variant: PocketButtonVariant.primary,
          onPressed: () {
            HapticFeedback.mediumImpact();
            widget.onConfirmStep(record.id, true);
          },
        ),
        PocketActionButton(
          label: 'Edit',
          variant: PocketButtonVariant.secondary,
          onPressed: () async {
            final edited = await _showEditArgsDialog(
              context,
              record.arguments,
            );
            if (edited != null) {
              widget.onConfirmStep(
                record.id,
                true,
                editedArgs: edited,
              );
            }
          },
        ),
        PocketActionButton(
          label: 'Cancel',
          variant: PocketButtonVariant.secondary,
          onPressed: () {
            HapticFeedback.lightImpact();
            widget.onConfirmStep(record.id, false);
          },
        ),
      ],
      children: [
        if (record.arguments.isNotEmpty) _monoBlock(context, prettyArgs),
      ],
    );
  }

  Future<Map<String, dynamic>?> _showEditArgsDialog(
    BuildContext context,
    Map<String, dynamic> args,
  ) async {
    final controllers = {
      for (final entry in args.entries)
        entry.key: TextEditingController(text: entry.value?.toString() ?? ''),
    };
    final result = await showGlassDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => GlassDialog.alert(
        title: const Text('Edit parameters'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in controllers.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PocketMinimalField(
                  label: entry.key,
                  controller: entry.value,
                  maxLines: 3,
                ),
              ),
          ],
        ),
        actions: [
          PocketActionButton(
            label: 'Confirm & Run',
            variant: PocketButtonVariant.primary,
            onPressed: () {
              final updated = <String, dynamic>{};
              for (final entry in args.entries) {
                final text = controllers[entry.key]!.text;
                if (entry.value is int) {
                  updated[entry.key] = int.tryParse(text) ?? entry.value;
                } else if (entry.value is double) {
                  updated[entry.key] = double.tryParse(text) ?? entry.value;
                } else if (entry.value is bool) {
                  updated[entry.key] = text.toLowerCase() == 'true';
                } else {
                  updated[entry.key] = text;
                }
              }
              Navigator.pop(dialogContext, updated);
            },
          ),
          PocketActionButton(
            label: 'Cancel',
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(dialogContext),
          ),
        ],
      ),
    );
    for (final c in controllers.values) {
      c.dispose();
    }
    return result;
  }
}

class _ErrorQuickFixRow extends StatelessWidget {
  const _ErrorQuickFixRow({required this.record});

  final ToolCallRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final err = record.error ?? '';
    final isOfflineBlock = err.toLowerCase().contains('strict offline');
    final isPermission = err.toLowerCase().contains('permission');

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            err,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
          ),
          if (isOfflineBlock || isPermission)
            PocketActionButton(
              label: isOfflineBlock ? 'Network settings' : 'Fix permission',
              icon: isOfflineBlock
                  ? LucideIcons.shieldOff
                  : LucideIcons.settings2,
              variant: PocketButtonVariant.secondary,
              height: 34,
              onPressed: () => context.push(
                isOfflineBlock
                    ? '/settings/privacy-network'
                    : '/settings/tool-permissions',
              ),
            ),
        ],
      ),
    );
  }
}

class _StepPayloadDrawer extends StatelessWidget {
  const _StepPayloadDrawer({
    required this.record,
    required this.leading,
    required this.sources,
    this.onOpenUrl,
  });

  final ToolCallRecord record;
  final Widget leading;
  final List<Uri> sources;
  final ValueChanged<Uri>? onOpenUrl;

  String _prettyJson(Object? data) {
    if (data is String) {
      try {
        return const JsonEncoder.withIndent('  ').convert(jsonDecode(data));
      } catch (_) {
        return data;
      }
    }
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasDiff = record.hasDiff;
    final hasArgs = record.arguments.isNotEmpty;
    final hasOutput = record.rawOutput != null || record.error != null;

    var shownLeading = false;
    Widget? takeLeading() {
      if (shownLeading) return null;
      shownLeading = true;
      return leading;
    }

    final diffLeading = hasDiff ? takeLeading() : null;
    final argsLeading = hasArgs ? takeLeading() : null;
    final outputLeading = hasOutput ? takeLeading() : null;
    final topHasIconButton = !hasDiff && (hasArgs || hasOutput);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: GlassPanel(
          radius: 22,
          density: GlassDensity.regular,
          shadow: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              topHasIconButton ? 8 : 14,
              16,
              14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasDiff) ...[
                  Row(
                    children: [
                      if (diffLeading != null) ...[
                        diffLeading,
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          record.diffPath != null && record.diffPath!.isNotEmpty
                              ? record.diffPath!
                              : 'File diff',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _DiffPreviewBox(
                    path: record.diffPath,
                    oldText: record.diffOldText,
                    newText: record.diffNewText,
                    showHeader: false,
                  ),
                  if (hasArgs || hasOutput) const SizedBox(height: 12),
                ],
                if (hasArgs) ...[
                  _PayloadCodeBox(
                    title: 'Parameters',
                    text: _prettyJson(record.arguments),
                    titleColor: colors.onSurface,
                    leading: argsLeading,
                  ),
                  if (hasOutput) const SizedBox(height: 12),
                ],
                if (hasOutput)
                  _PayloadCodeBox(
                    title: record.isError ? 'Error' : 'Result',
                    text: _prettyJson(record.error ?? record.rawOutput),
                    titleColor:
                        record.isError ? colors.error : colors.onSurface,
                    leading: outputLeading,
                  ),
                if (sources.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final uri in sources)
                        PocketActionButton(
                          label: uri.host.replaceFirst('www.', ''),
                          icon: LucideIcons.globe,
                          variant: PocketButtonVariant.secondary,
                          height: 34,
                          onPressed:
                              onOpenUrl == null ? null : () => onOpenUrl!(uri),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DiffPreviewBox extends StatelessWidget {
  const _DiffPreviewBox({
    this.path,
    this.oldText,
    this.newText,
    this.showHeader = true,
  });

  final String? path;
  final String? oldText;
  final String? newText;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);

    final oldLines = (oldText == null || oldText!.isEmpty)
        ? const <String>[]
        : oldText!.split('\n');
    final newLines = (newText == null || newText!.isEmpty)
        ? const <String>[]
        : newText!.split('\n');

    final previewLines = <({String prefix, String text, Color color})>[];
    const maxPerSide = 12;
    for (final line in oldLines.take(maxPerSide)) {
      previewLines.add((prefix: '-', text: line, color: colors.error));
    }
    if (oldLines.length > maxPerSide) {
      previewLines.add((
        prefix: '…',
        text: '${oldLines.length - maxPerSide} more removed lines',
        color: colors.onSurfaceVariant,
      ));
    }
    for (final line in newLines.take(maxPerSide)) {
      previewLines.add((prefix: '+', text: line, color: tokens.success));
    }
    if (newLines.length > maxPerSide) {
      previewLines.add((
        prefix: '…',
        text: '${newLines.length - maxPerSide} more added lines',
        color: colors.onSurfaceVariant,
      ));
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.surfaceContainerHighest.withValues(alpha: 0.45),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showHeader)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 5),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.fileDiff,
                    size: 13,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      path != null && path!.isNotEmpty ? path! : 'File diff',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFamily: 'CascadiaMono',
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (previewLines.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.fromLTRB(11, showHeader ? 0 : 10, 11, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final item in previewLines)
                    Text(
                      '${item.prefix} ${item.text}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'CascadiaMono',
                        fontSize: 11.5,
                        height: 1.4,
                        color: item.color,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PayloadCodeBox extends StatefulWidget {
  const _PayloadCodeBox({
    required this.title,
    required this.text,
    required this.titleColor,
    this.leading,
  });

  final String title;
  final String text;
  final Color titleColor;
  final Widget? leading;

  @override
  State<_PayloadCodeBox> createState() => _PayloadCodeBoxState();
}

class _PayloadCodeBoxState extends State<_PayloadCodeBox> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final lines = widget.text.trimRight().split('\n');
    const maxLines = 18;
    final shown = lines.length > maxLines
        ? '${lines.take(maxLines).join('\n')}\n…'
        : widget.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (widget.leading != null) ...[
              widget.leading!,
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                widget.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: widget.titleColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            AppIconButton(
              icon: _copied ? AppIcons.checkRounded : AppIcons.copyRounded,
              tooltip: _copied ? 'Copied' : 'Copy',
              size: 18,
              color: colors.onSurfaceVariant,
              onPressed: () {
                HapticFeedback.lightImpact();
                Clipboard.setData(ClipboardData(text: widget.text));
                if (mounted) setState(() => _copied = true);
              },
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              colors.surfaceContainerHighest.withValues(alpha: 0.45),
              colors.surface,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(11),
            child: SelectableText(
              shown,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'CascadiaMono',
                fontSize: 12,
                height: 1.45,
                color: colors.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
