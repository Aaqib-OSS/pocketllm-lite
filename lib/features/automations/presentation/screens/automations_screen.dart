import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/avatar/pixel_orb_avatar.dart';
import '../../../../core/avatar/pixel_orb_engine.dart';
import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../chat/domain/models/chat_persona.dart';
import '../../../chat/presentation/providers/chat_provider.dart';
import '../../domain/automation.dart';
import '../widgets/automation_sheets.dart';

String _scheduleLabel(AppLocalizations l10n, AutomationSchedulePreset preset) {
  switch (preset) {
    case AutomationSchedulePreset.hourly:
      return l10n.automationScheduleHourly;
    case AutomationSchedulePreset.every6Hours:
      return l10n.automationScheduleSixHours;
    case AutomationSchedulePreset.daily:
      return l10n.automationScheduleDaily;
  }
}

String _sourceLabel(AppLocalizations l10n, AutomationSourceType type) {
  switch (type) {
    case AutomationSourceType.url:
      return l10n.automationSourceUrl;
    case AutomationSourceType.rssFeed:
      return l10n.automationSourceRss;
    case AutomationSourceType.projectFiles:
      return l10n.automationSourceProjectFiles;
    case AutomationSourceType.notes:
      return l10n.automationSourceNotes;
  }
}

String? _statusLabel(AppLocalizations l10n, Automation automation) {
  if (automation.pendingRun != null) {
    return l10n.automationStatusQueued(automation.pendingRun!.changeCount);
  }
  final status = automation.lastResult?.status;
  if (status == null || status == AutomationRunStatus.idle) return null;
  switch (status) {
    case AutomationRunStatus.idle:
      return null;
    case AutomationRunStatus.unchanged:
      return l10n.automationStatusUnchanged;
    case AutomationRunStatus.queued:
      return l10n
          .automationStatusQueued(automation.lastResult?.changeCount ?? 1);
    case AutomationRunStatus.completed:
      return l10n.automationStatusDone;
    case AutomationRunStatus.blocked:
      return l10n.automationStatusBlocked;
    case AutomationRunStatus.error:
      return l10n.automationStatusError;
  }
}

ChatPersona? _findPersona(List<ChatPersona> personas, String personaId) {
  for (final persona in personas) {
    if (persona.id == personaId) return persona;
  }
  return personas.isNotEmpty ? personas.first : null;
}

class AutomationsScreen extends ConsumerStatefulWidget {
  const AutomationsScreen({super.key});

  @override
  ConsumerState<AutomationsScreen> createState() => _AutomationsScreenState();
}

class _AutomationsScreenState extends ConsumerState<AutomationsScreen> {
  bool _checkingAll = false;

  Future<void> _createAutomation() async {
    HapticFeedback.selectionClick();
    final created = await showAutomationEditorSheet(context, ref);
    if (created != null && mounted) {
      context.push('/automations/${created.id}');
    }
  }

  Future<void> _checkAll() async {
    if (_checkingAll) return;
    HapticFeedback.selectionClick();
    setState(() => _checkingAll = true);
    try {
      await ref.read(automationServiceProvider).checkAllEnabled();
    } finally {
      if (mounted) {
        setState(() => _checkingAll = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final storage = ref.watch(storageServiceProvider);
    final service = ref.watch(automationServiceProvider);
    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);
    final toggleStyle = LiquidGlassToggleStyle.compact.copyWith(
      activeColor: colors.onSurface,
      thumbColor: colors.surface,
      glyphOnColor: colors.surface,
    );

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: l10n.automationsTitle,
        onBack: () => context.canPop() ? context.pop() : context.go('/chat'),
        groupActions: false,
        actions: [
          IconButton(
            tooltip: l10n.automationCheckNow,
            onPressed: _checkingAll ? null : _checkAll,
            icon: _checkingAll
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.onSurface,
                    ),
                  )
                : Icon(
                    LucideIcons.refreshCw,
                    size: 19,
                    color: colors.onSurface,
                  ),
          ),
          IconButton(
            tooltip: l10n.automationNew,
            onPressed: _createAutomation,
            icon: Icon(
              LucideIcons.plus,
              size: 20,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: Listenable.merge([
          storage.automationsBoxListenable,
          storage.personaBoxListenable,
          service.runningIdsListenable,
        ]),
        builder: (context, _) {
          final automations = storage.getAutomations();
          final personas = storage.getPersonas();

          if (automations.isEmpty) {
            return Padding(
              padding: EdgeInsets.only(top: topInset),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    M3EmptyState(
                      icon: LucideIcons.clock,
                      title: l10n.automationEmpty,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _createAutomation,
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.onSurface,
                        foregroundColor: colors.surface,
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(LucideIcons.plus, size: 18),
                      label: Text(l10n.automationNew),
                    ),
                  ],
                ),
              ),
            );
          }

          return EdgeFade(
            top: topInset,
            child: ListView.separated(
              padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 32),
              itemCount: automations.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final automation = automations[index];
                final persona = _findPersona(personas, automation.personaId);
                final status = _statusLabel(l10n, automation);
                final cadence =
                    _scheduleLabel(l10n, automation.schedule.preset);
                final isBusy = service.isRunning(automation.id);
                final meta = status == null ? cadence : '$cadence · $status';

                return GlassPanel(
                  radius: 24,
                  density: GlassDensity.regular,
                  shadow: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        context.push('/automations/${automation.id}');
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            RepaintBoundary(
                              child: PixelOrbAvatar(
                                seed:
                                    persona?.avatarSeed ?? automation.personaId,
                                fallbackKey: automation.personaId,
                                size: 36,
                                motion: PixelOrbMotion.staticFrame,
                                pulseOnTap: false,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    automation.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: colors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      if (isBusy) ...[
                                        SizedBox(
                                          width: 12,
                                          height: 12,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.8,
                                            color: colors.onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Flexible(
                                        child: Text(
                                          meta,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            color:
                                                automation.lastResult?.status ==
                                                            AutomationRunStatus
                                                                .error ||
                                                        automation.lastResult
                                                                ?.status ==
                                                            AutomationRunStatus
                                                                .blocked
                                                    ? colors.error
                                                    : colors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            LiquidGlassToggle(
                              value: automation.enabled,
                              style: toggleStyle,
                              onChanged: (enabled) =>
                                  service.setEnabled(automation.id, enabled),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class AutomationDetailScreen extends ConsumerStatefulWidget {
  final String automationId;

  const AutomationDetailScreen({super.key, required this.automationId});

  @override
  ConsumerState<AutomationDetailScreen> createState() =>
      _AutomationDetailScreenState();
}

class _AutomationDetailScreenState
    extends ConsumerState<AutomationDetailScreen> {
  bool _checking = false;

  Future<void> _checkNow() async {
    if (_checking) return;
    HapticFeedback.selectionClick();
    setState(() => _checking = true);
    try {
      final outcome = await ref
          .read(automationServiceProvider)
          .checkNow(widget.automationId);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final text = outcome.errorMessage ??
          (outcome.changeSummary.isNotEmpty
              ? outcome.changeSummary
              : l10n.automationStatusUnchanged);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _runNow() async {
    HapticFeedback.lightImpact();
    final outcome = await ref
        .read(automationServiceProvider)
        .runInForeground(widget.automationId);
    if (!mounted) return;
    if (outcome.chatSessionId != null) {
      _openChat(outcome.chatSessionId!);
      return;
    }
    if (outcome.message != null && outcome.message!.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.message!),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openChat(String chatSessionId) {
    final session =
        ref.read(storageServiceProvider).getChatSession(chatSessionId);
    if (session == null) return;
    HapticFeedback.selectionClick();
    ref.read(chatProvider.notifier).loadSession(session);
    context.go('/chat');
  }

  Future<void> _edit(Automation automation) async {
    await showAutomationEditorSheet(context, ref, automation: automation);
  }

  Future<void> _delete(Automation automation) async {
    final confirmed = await showDeleteAutomationDialog(context, automation);
    if (!confirmed || !mounted) return;
    await ref.read(automationServiceProvider).deleteAutomation(automation.id);
    if (mounted) {
      context.canPop() ? context.pop() : context.go('/automations');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final storage = ref.watch(storageServiceProvider);
    final service = ref.watch(automationServiceProvider);
    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);
    final isDark = theme.brightness == Brightness.dark;
    final toggleStyle = LiquidGlassToggleStyle.compact.copyWith(
      activeColor: colors.onSurface,
      thumbColor: colors.surface,
      glyphOnColor: colors.surface,
    );

    return AnimatedBuilder(
      animation: Listenable.merge([
        storage.automationsBoxListenable,
        storage.personaBoxListenable,
        service.runningIdsListenable,
      ]),
      builder: (context, _) {
        final automation = storage.getAutomation(widget.automationId);
        if (automation == null) {
          return Scaffold(
            extendBodyBehindAppBar: true,
            appBar: LiquidGlassDetachedAppBar(
              title: l10n.automationsTitle,
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/automations'),
            ),
            body: Padding(
              padding: EdgeInsets.only(top: topInset),
              child: M3EmptyState(
                icon: LucideIcons.clock,
                title: l10n.automationEmpty,
              ),
            ),
          );
        }

        final persona =
            _findPersona(storage.getPersonas(), automation.personaId);
        final running = service.isRunning(automation.id);
        final status = _statusLabel(l10n, automation);
        final latestChatId = automation.lastResult?.chatSessionId;
        final secondaryBg = isDark
            ? colors.onSurface.withValues(alpha: 0.14)
            : colors.surfaceBright;

        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: LiquidGlassDetachedAppBar(
            title: automation.name,
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/automations'),
            groupActions: false,
            actions: [
              IconButton(
                tooltip: l10n.automationEdit,
                onPressed: () => _edit(automation),
                icon: Icon(
                  LucideIcons.pencil,
                  size: 18,
                  color: colors.onSurface,
                ),
              ),
              IconButton(
                tooltip: l10n.automationDelete,
                onPressed: () => _delete(automation),
                icon: Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: colors.error,
                ),
              ),
            ],
          ),
          body: EdgeFade(
            top: topInset,
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 32),
              children: [
                GlassPanel(
                  radius: 26,
                  density: GlassDensity.regular,
                  shadow: true,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            RepaintBoundary(
                              child: PixelOrbAvatar(
                                seed:
                                    persona?.avatarSeed ?? automation.personaId,
                                fallbackKey: automation.personaId,
                                size: 42,
                                motion: PixelOrbMotion.calm,
                                pulseOnTap: false,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    persona?.name ?? automation.personaId,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: colors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      _sourceLabel(
                                          l10n, automation.source.type),
                                      _scheduleLabel(
                                        l10n,
                                        automation.schedule.preset,
                                      ),
                                      if (status != null) status,
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        theme.textTheme.labelMedium?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            LiquidGlassToggle(
                              value: automation.enabled,
                              style: toggleStyle,
                              onChanged: (value) =>
                                  service.setEnabled(automation.id, value),
                            ),
                          ],
                        ),
                        if (automation.lastResult?.errorMessage != null &&
                            (automation.lastResult?.status ==
                                    AutomationRunStatus.blocked ||
                                automation.lastResult?.status ==
                                    AutomationRunStatus.error)) ...[
                          const SizedBox(height: 12),
                          Text(
                            automation.lastResult!.errorMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed:
                                    _checking || running ? null : _checkNow,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: secondaryBg,
                                  foregroundColor: colors.onSurface,
                                  side:
                                      BorderSide(color: colors.outlineVariant),
                                  minimumSize: const Size.fromHeight(48),
                                  shape: const StadiumBorder(),
                                ),
                                icon: _checking
                                    ? SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: colors.onSurface,
                                        ),
                                      )
                                    : const Icon(LucideIcons.refreshCw,
                                        size: 17),
                                label: Text(l10n.automationCheckNow),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed:
                                    running || _checking ? null : _runNow,
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.onSurface,
                                  foregroundColor: colors.surface,
                                  minimumSize: const Size.fromHeight(48),
                                  shape: const StadiumBorder(),
                                ),
                                icon: running
                                    ? SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: colors.surface,
                                        ),
                                      )
                                    : const Icon(LucideIcons.play, size: 17),
                                label: Text(l10n.automationRunNow),
                              ),
                            ),
                          ],
                        ),
                        if (latestChatId != null &&
                            storage.getChatSession(latestChatId) != null) ...[
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () => _openChat(latestChatId),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: secondaryBg,
                              foregroundColor: colors.onSurface,
                              side: BorderSide(color: colors.outlineVariant),
                              minimumSize: const Size.fromHeight(44),
                              shape: const StadiumBorder(),
                            ),
                            icon:
                                const Icon(LucideIcons.messageSquare, size: 17),
                            label: Text(l10n.automationOpenChat),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                M3SectionHeader(title: l10n.automationHistory),
                const SizedBox(height: 8),
                if (automation.history.isEmpty)
                  GlassPanel(
                    radius: 24,
                    density: GlassDensity.regular,
                    shadow: true,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        l10n.automationNoHistory,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  GlassPanel(
                    radius: 24,
                    density: GlassDensity.regular,
                    shadow: true,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        children: [
                          for (final entry in automation.history)
                            ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              leading: LiquidGlassIconBadge(
                                icon: _historyIcon(entry.kind),
                                size: 36,
                                iconSize: 18,
                                tone:
                                    entry.kind == AutomationHistoryKind.error ||
                                            entry.kind ==
                                                AutomationHistoryKind.blocked
                                        ? GlassIconTone.destructive
                                        : GlassIconTone.primary,
                              ),
                              title: Text(
                                _historyTitle(l10n, entry),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: colors.onSurface,
                                ),
                              ),
                              trailing: Text(
                                DateFormat.MMMd().add_Hm().format(
                                      entry.timestamp.toLocal(),
                                    ),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              onTap: entry.chatSessionId != null &&
                                      storage.getChatSession(
                                            entry.chatSessionId!,
                                          ) !=
                                          null
                                  ? () => _openChat(entry.chatSessionId!)
                                  : null,
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static IconData _historyIcon(AutomationHistoryKind kind) {
    switch (kind) {
      case AutomationHistoryKind.checkedUnchanged:
        return LucideIcons.check;
      case AutomationHistoryKind.changeDetected:
        return LucideIcons.bell;
      case AutomationHistoryKind.ran:
        return LucideIcons.sparkles;
      case AutomationHistoryKind.blocked:
        return LucideIcons.wifiOff;
      case AutomationHistoryKind.error:
        return LucideIcons.circleAlert;
    }
  }

  static String _historyTitle(
    AppLocalizations l10n,
    AutomationHistoryEntry entry,
  ) {
    switch (entry.kind) {
      case AutomationHistoryKind.checkedUnchanged:
        return l10n.automationStatusUnchanged;
      case AutomationHistoryKind.changeDetected:
        return l10n.automationStatusQueued(entry.changeCount);
      case AutomationHistoryKind.ran:
        return l10n.automationStatusDone;
      case AutomationHistoryKind.blocked:
        return entry.message ?? l10n.automationStatusBlocked;
      case AutomationHistoryKind.error:
        return entry.message ?? l10n.automationStatusError;
    }
  }
}
