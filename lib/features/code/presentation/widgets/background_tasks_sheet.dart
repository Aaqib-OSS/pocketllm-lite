import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/avatar/inkfolk/inkfolk.dart';
import '../../../../core/design_system/pocket_design_tokens.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/code_models.dart';
import '../../providers/code_providers.dart';

/// Opens the Background Tasks Liquid Glass bottom sheet showing both bridge
/// `/v1/exec` jobs and mirrored cloud-agent commands, with live elapsed
/// timers, output inspector, honest Stop / Stop turn controls, and navigation
/// to the owning terminal or agent chat.
Future<void> showBackgroundTasksSheet(
  BuildContext context, {
  BridgeJobInfo? initialJob,
  void Function(BridgeJobInfo job)? onJumpToTerminal,
  void Function(CodeTaskItem task)? onOpenAgentSession,
}) {
  return showGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => BackgroundTasksSheetContent(
      initialJob: initialJob,
      onJumpToTerminal: onJumpToTerminal,
      onOpenAgentSession: onOpenAgentSession,
    ),
  );
}

/// Body of the Background Tasks sheet (exported for widget tests).
class BackgroundTasksSheetContent extends ConsumerStatefulWidget {
  const BackgroundTasksSheetContent({
    super.key,
    this.initialJob,
    this.onJumpToTerminal,
    this.onOpenAgentSession,
  });

  final BridgeJobInfo? initialJob;
  final void Function(BridgeJobInfo job)? onJumpToTerminal;
  final void Function(CodeTaskItem task)? onOpenAgentSession;

  @override
  ConsumerState<BackgroundTasksSheetContent> createState() =>
      _BackgroundTasksSheetContentState();
}

class _BackgroundTasksSheetContentState
    extends ConsumerState<BackgroundTasksSheetContent> {
  Timer? _tickTimer;
  bool _runningOpen = true;
  bool _agentCommandsOpen = true;
  bool _finishedOpen = true;
  String? _inspectedTaskId;
  String _inspectedBridgeLogs = '';
  bool _loadingLogs = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialJob != null) {
      _inspectedTaskId = CodeTaskItem.bridgeTaskId(widget.initialJob!);
      unawaited(_loadBridgeLogs(widget.initialJob!));
    }
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      final inspected = _findInspected();
      if (inspected != null &&
          inspected.isBridgeJob &&
          inspected.isRunning &&
          inspected.bridgeJob != null) {
        unawaited(_loadBridgeLogs(inspected.bridgeJob!, silent: true));
      }
    });
    Future.microtask(() {
      if (!mounted) return;
      unawaited(ref.read(codeDevicesProvider.notifier).refreshAll());
      unawaited(
        ref.read(codeSessionsProvider.notifier).refreshAgentBackgroundTasks(),
      );
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  CodeTaskItem? _findInspected() {
    final id = _inspectedTaskId;
    if (id == null) return null;
    for (final task in ref.read(codeTasksProvider)) {
      if (task.id == id) return task;
    }
    if (widget.initialJob != null &&
        CodeTaskItem.bridgeTaskId(widget.initialJob!) == id) {
      return CodeTaskItem.fromBridgeJob(widget.initialJob!);
    }
    return null;
  }

  Future<void> _loadBridgeLogs(BridgeJobInfo job, {bool silent = false}) async {
    if (!silent && mounted) setState(() => _loadingLogs = true);
    try {
      final logs =
          await ref.read(codeDevicesProvider.notifier).fetchJobLogs(job);
      if (mounted) {
        setState(() {
          _inspectedBridgeLogs = logs;
          _loadingLogs = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingLogs = false);
    }
  }

  Future<void> _handleStopTask(BuildContext context, CodeTaskItem task) async {
    HapticFeedback.mediumImpact();
    if (task.isBridgeJob && task.bridgeJob != null) {
      await ref.read(codeDevicesProvider.notifier).stopJob(task.bridgeJob!);
      return;
    }
    if (task.stopMode == CodeTaskStopMode.exact) {
      final stopped =
          await ref.read(codeSessionsProvider.notifier).stopAgentTask(task);
      if (stopped || !context.mounted) return;
      // Experimental exact stop unavailable: fall back to confirmed turn stop.
      await _confirmAndStopTurn(context, task);
      return;
    }
    if (task.stopMode == CodeTaskStopMode.turn) {
      await _confirmAndStopTurn(context, task);
    }
  }

  Future<void> _confirmAndStopTurn(
    BuildContext context,
    CodeTaskItem task,
  ) async {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final colors = Theme.of(context).colorScheme;
    final agentName = task.agentKind?.displayName ?? 'Agent';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n?.backgroundTasksStopTurnTitle ?? 'Stop agent turn?'),
        content: Text(
          l10n?.backgroundTasksStopTurnBody(agentName) ??
              'This stops the current turn for $agentName, not only this command.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(l10n?.cancel ?? 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            child: Text(l10n?.backgroundTasksStopTurn ?? 'Stop turn'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(codeSessionsProvider.notifier).stopAgentTurn(
            task.sessionId,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tasks = ref.watch(codeTasksProvider);
    final bridgeTasks =
        tasks.where((t) => t.isBridgeJob).toList(growable: false);
    final runningBridge =
        bridgeTasks.where((t) => t.isRunning).toList(growable: false);
    final finishedBridge =
        bridgeTasks.where((t) => !t.isRunning).toList(growable: false);
    final agentCommands = tasks.where((t) => t.isAgentCommand).toList()
      ..sort((a, b) {
        if (a.isRunning != b.isRunning) return a.isRunning ? -1 : 1;
        return b.startedAt.compareTo(a.startedAt);
      });
    final inspected = _findInspected();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: inspected != null
          ? _buildDetailView(context, inspected, theme, colors)
          : _buildListView(
              context,
              runningBridge: runningBridge,
              finishedBridge: finishedBridge,
              agentCommands: agentCommands,
              theme: theme,
              colors: colors,
            ),
    );
  }

  Widget _buildListView(
    BuildContext context, {
    required List<CodeTaskItem> runningBridge,
    required List<CodeTaskItem> finishedBridge,
    required List<CodeTaskItem> agentCommands,
    required ThemeData theme,
    required ColorScheme colors,
  }) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final hasAny = runningBridge.isNotEmpty ||
        finishedBridge.isNotEmpty ||
        agentCommands.isNotEmpty;
    final hasBridge = runningBridge.isNotEmpty || finishedBridge.isNotEmpty;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 14, 10),
          child: Row(
            children: [
              GlassCloseCircleButton(
                tooltip: 'Close',
                size: 36,
                onTap: () => Navigator.pop(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Background tasks',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Refresh tasks',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  unawaited(
                    ref.read(codeDevicesProvider.notifier).refreshAll(),
                  );
                  unawaited(
                    ref
                        .read(codeSessionsProvider.notifier)
                        .refreshAgentBackgroundTasks(),
                  );
                },
                icon: const Icon(LucideIcons.refreshCw, size: 18),
              ),
            ],
          ),
        ),
        Expanded(
          child: !hasAny
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.terminal,
                        size: 32,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No background tasks yet',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  children: [
                    if (hasBridge) ...[
                      _SectionToggle(
                        label: 'Running',
                        count: runningBridge.length,
                        open: _runningOpen,
                        onTap: () =>
                            setState(() => _runningOpen = !_runningOpen),
                      ),
                      if (_runningOpen) ...[
                        if (runningBridge.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 4,
                            ),
                            child: Text(
                              'None running',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          )
                        else
                          for (final task in runningBridge) ...[
                            _TaskCard(
                              task: task,
                              onTap: () => _inspectTask(task),
                              onStop: task.stopMode != CodeTaskStopMode.none
                                  ? () => _handleStopTask(context, task)
                                  : null,
                            ),
                            const SizedBox(height: 8),
                          ],
                      ],
                    ],
                    if (agentCommands.isNotEmpty) ...[
                      if (hasBridge) const SizedBox(height: 14),
                      _SectionToggle(
                        label: l10n?.backgroundTasksAgentCommands ??
                            'Agent commands',
                        count: agentCommands.length,
                        open: _agentCommandsOpen,
                        onTap: () => setState(
                          () => _agentCommandsOpen = !_agentCommandsOpen,
                        ),
                      ),
                      if (_agentCommandsOpen)
                        for (final task in agentCommands) ...[
                          _TaskCard(
                            task: task,
                            onTap: () => _inspectTask(task),
                            onStop: task.isRunning &&
                                    task.stopMode != CodeTaskStopMode.none
                                ? () => _handleStopTask(context, task)
                                : null,
                          ),
                          const SizedBox(height: 8),
                        ],
                    ],
                    if (finishedBridge.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _SectionToggle(
                        label: 'Finished',
                        count: finishedBridge.length,
                        open: _finishedOpen,
                        onTap: () =>
                            setState(() => _finishedOpen = !_finishedOpen),
                      ),
                      if (_finishedOpen)
                        for (final task in finishedBridge) ...[
                          _TaskCard(
                            task: task,
                            onTap: () => _inspectTask(task),
                          ),
                          const SizedBox(height: 8),
                        ],
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  void _inspectTask(CodeTaskItem task) {
    setState(() {
      _inspectedTaskId = task.id;
      _inspectedBridgeLogs = '';
    });
    if (task.isBridgeJob && task.bridgeJob != null) {
      unawaited(_loadBridgeLogs(task.bridgeJob!));
    }
  }

  Widget _buildDetailView(
    BuildContext context,
    CodeTaskItem task,
    ThemeData theme,
    ColorScheme colors,
  ) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final tokens = PocketDesignTokens.of(context);
    final statusLabel = _formatDetailStatus(task, l10n);
    final baseTitle = task.isAgentCommand
        ? (task.agentKind?.displayName ?? 'Agent')
        : (task.backend?.shortLabel ?? 'Bridge');
    final subagentName =
        (task.subagentName != null && task.subagentName!.trim().isNotEmpty)
            ? task.subagentName!.trim()
            : null;
    final subagentSeed =
        (task.subagentSeed != null && task.subagentSeed!.trim().isNotEmpty)
            ? task.subagentSeed!.trim()
            : null;
    final modelLabel = (task.model != null && task.model!.trim().isNotEmpty)
        ? task.model!.trim()
        : null;
    final headerTitle = subagentName != null
        ? (task.isAgentCommand ? '$baseTitle · $subagentName' : subagentName)
        : baseTitle;
    final headerMeta = [
      if (modelLabel != null) modelLabel,
      statusLabel,
      task.elapsedLabel,
    ].join(' · ');
    final logs = task.isBridgeJob ? _inspectedBridgeLogs : task.output;
    final stopLabel = task.stopMode == CodeTaskStopMode.turn
        ? (l10n?.backgroundTasksStopTurn ?? 'Stop turn')
        : (l10n?.backgroundTasksStop ?? 'Stop');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Row(
            children: [
              LiquidGlassBackCircle(
                onTap: () => setState(() => _inspectedTaskId = null),
              ),
              const SizedBox(width: 12),
              if (task.agentKind != null) ...[
                _AgentTaskLogo(kind: task.agentKind!, size: 30),
                if (subagentSeed != null) ...[
                  const SizedBox(width: 6),
                  InkfolkAvatar(
                    seed: subagentSeed,
                    size: 24,
                    semanticLabel: '$headerTitle avatar',
                  ),
                ],
                const SizedBox(width: 10),
              ] else if (subagentSeed != null) ...[
                InkfolkAvatar(
                  seed: subagentSeed,
                  size: 30,
                  semanticLabel: '$headerTitle avatar',
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      headerMeta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: task.isRunning
                            ? tokens.accent
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (task.isRunning && task.stopMode != CodeTaskStopMode.none)
                OutlinedButton(
                  onPressed: () => _handleStopTask(context, task),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.error,
                    side:
                        BorderSide(color: colors.error.withValues(alpha: 0.5)),
                    shape: const StadiumBorder(),
                    minimumSize: const Size(0, 36),
                  ),
                  child: Text(stopLabel),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              if (task.isBridgeJob && task.title.trim().isNotEmpty) ...[
                Text(
                  'Description',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color:
                        colors.surfaceContainerHighest.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    task.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Command',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Copy command',
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: task.displayTitle),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Command copied'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: const Icon(LucideIcons.copy, size: 16),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: SelectableText(
                  task.displayTitle,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.2,
                    color: colors.onSurface,
                    height: 1.45,
                  ),
                ),
              ),
              if (task.cwd.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  task.cwd,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontFamily: 'monospace',
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                'Output',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              if (task.outputTruncated) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    l10n?.backgroundTasksOutputTruncated ??
                        'Showing the last 512 KiB of output.',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
              Container(
                constraints: const BoxConstraints(minHeight: 160),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: task.isBridgeJob && _loadingLogs
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : SelectableText(
                        logs.trim().isEmpty ? 'No output yet.' : logs,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.8,
                          color: colors.onSurface,
                          height: 1.45,
                        ),
                      ),
              ),
            ],
          ),
        ),
        if (task.isBridgeJob &&
            task.bridgeJob != null &&
            widget.onJumpToTerminal != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onJumpToTerminal!(task.bridgeJob!);
              },
              icon: const Icon(LucideIcons.terminal, size: 18),
              label: const Text('Open in Terminal'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.onSurface,
                foregroundColor: colors.surface,
                minimumSize: const Size(0, 48),
                shape: const StadiumBorder(),
              ),
            ),
          )
        else if (task.isAgentCommand &&
            widget.onOpenAgentSession != null &&
            task.sessionId != 'chat')
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onOpenAgentSession!(task);
              },
              icon: const Icon(LucideIcons.messageSquare, size: 18),
              label: Text(l10n?.backgroundTasksOpenInChat ?? 'Open in chat'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.onSurface,
                foregroundColor: colors.surface,
                minimumSize: const Size(0, 48),
                shape: const StadiumBorder(),
              ),
            ),
          ),
      ],
    );
  }

  String _formatDetailStatus(CodeTaskItem task, AppLocalizations? l10n) {
    if (task.isRunning && task.isBackgroundManaged) {
      return l10n?.backgroundTasksManagedByClaude ??
          'Background (managed by Claude)';
    }
    return switch (task.status) {
      CodeTaskStatus.running => 'In progress',
      CodeTaskStatus.stopped => 'Stopped',
      CodeTaskStatus.interrupted =>
        l10n?.backgroundTasksInterrupted ?? 'Interrupted',
      CodeTaskStatus.unknown =>
        l10n?.backgroundTasksUnknown ?? 'Status unknown',
      CodeTaskStatus.failed =>
        'Failed${task.exitCode != null ? ' (${task.exitCode})' : ''}',
      CodeTaskStatus.completed =>
        'Completed${task.exitCode != null && task.exitCode != 0 ? ' (${task.exitCode})' : ''}',
    };
  }
}

class _SectionToggle extends StatelessWidget {
  const _SectionToggle({
    required this.label,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              count > 0 ? '$label $count' : label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              open ? Icons.expand_more_rounded : Icons.chevron_right_rounded,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.onTap,
    this.onStop,
  });

  final CodeTaskItem task;
  final VoidCallback onTap;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final isDark = theme.brightness == Brightness.dark;

    final sourceLabel = task.isAgentCommand
        ? (task.agentKind?.shortLabel ?? 'Agent')
        : (task.backend?.shortLabel ?? 'Bridge');
    final subagentName =
        (task.subagentName != null && task.subagentName!.trim().isNotEmpty)
            ? task.subagentName!.trim()
            : null;
    final subagentSeed =
        (task.subagentSeed != null && task.subagentSeed!.trim().isNotEmpty)
            ? task.subagentSeed!.trim()
            : null;
    final modelLabel = (task.model != null && task.model!.trim().isNotEmpty)
        ? task.model!.trim()
        : null;
    final identityText = [
      sourceLabel,
      if (subagentName != null) subagentName,
      if (modelLabel != null) modelLabel,
    ].join(' · ');

    final String statusWord;
    if (task.isRunning && task.isBackgroundManaged) {
      statusWord = l10n?.backgroundTasksManagedByClaude ??
          'Background (managed by Claude)';
    } else {
      statusWord = switch (task.status) {
        CodeTaskStatus.running => task.elapsedLabel,
        CodeTaskStatus.stopped => 'Stopped',
        CodeTaskStatus.interrupted =>
          l10n?.backgroundTasksInterrupted ?? 'Interrupted',
        CodeTaskStatus.unknown =>
          l10n?.backgroundTasksUnknown ?? 'Status unknown',
        CodeTaskStatus.failed =>
          task.exitCode != null ? 'Failed (${task.exitCode})' : 'Failed',
        CodeTaskStatus.completed => 'Completed',
      };
    }

    final stopLabel = task.stopMode == CodeTaskStopMode.turn
        ? (l10n?.backgroundTasksStopTurn ?? 'Stop turn')
        : (l10n?.backgroundTasksStop ?? 'Stop');

    return Material(
      color: colors.surfaceBright.withValues(alpha: isDark ? 0.08 : 0.62),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            children: [
              if (task.agentKind != null)
                _AgentTaskLogo(kind: task.agentKind!, size: 30)
              else if (subagentSeed != null)
                InkfolkAvatar(
                  seed: subagentSeed,
                  size: 30,
                  semanticLabel: '${subagentName ?? task.title} avatar',
                )
              else
                Icon(
                  LucideIcons.terminal,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.isBridgeJob ? task.title : task.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (task.agentKind != null && subagentSeed != null) ...[
                          InkfolkAvatar(
                            seed: subagentSeed,
                            size: 16,
                            semanticLabel:
                                '${subagentName ?? sourceLabel} avatar',
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            identityText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            statusWord,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontFamily:
                                  task.isRunning && !task.isBackgroundManaged
                                      ? 'monospace'
                                      : null,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onStop != null) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onStop,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.error,
                    side: BorderSide(
                      color: colors.error.withValues(alpha: 0.45),
                    ),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 0,
                    ),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    stopLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ] else
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Renders an agent PNG logo untinted inside a flat clipped rounded frame
/// (never passes `color:` / `BlendMode.srcIn`).
class _AgentTaskLogo extends StatelessWidget {
  const _AgentTaskLogo({required this.kind, this.size = 30});

  final CodeEngineKind kind;
  final double size;

  bool get _isTransparentMark =>
      kind == CodeEngineKind.agy ||
      kind == CodeEngineKind.gemini ||
      kind == CodeEngineKind.qwen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final asset = kind.logoAsset;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: isDark ? 0.09 : 0.06),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.28),
        ),
      ),
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      child: asset == null
          ? Icon(
              LucideIcons.terminal,
              size: size * 0.52,
              color: colors.onSurface,
            )
          : (_isTransparentMark
              ? Padding(
                  padding: EdgeInsets.all(size * 0.14),
                  child: Image.asset(
                    asset,
                    width: size * 0.72,
                    height: size * 0.72,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, __, ___) => Icon(
                      LucideIcons.terminal,
                      size: size * 0.52,
                      color: colors.onSurface,
                    ),
                  ),
                )
              : Image.asset(
                  asset,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, __, ___) => Icon(
                    LucideIcons.terminal,
                    size: size * 0.52,
                    color: colors.onSurface,
                  ),
                )),
    );
  }
}
