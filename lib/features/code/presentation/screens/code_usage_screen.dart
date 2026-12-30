import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/code_models.dart';
import '../../domain/usage_models.dart';
import '../../providers/code_providers.dart';
import '../../providers/code_usage_provider.dart';
import '../widgets/agent_picker_sheet.dart' show AgentLogoBadge;
import '../widgets/device_setup_sheet.dart';

enum _UsageView { limits, models }

/// What is left of each coding agent's plan, and what each model used, on the
/// active device (`/code/usage`).
class CodeUsageScreen extends ConsumerStatefulWidget {
  const CodeUsageScreen({super.key});

  @override
  ConsumerState<CodeUsageScreen> createState() => _CodeUsageScreenState();
}

class _CodeUsageScreenState extends ConsumerState<CodeUsageScreen> {
  _UsageView _view = _UsageView.limits;
  int _days = 7;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    // Keeps "resets in" and "checked" honest while the page stays open.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _refresh({bool force = false}) async {
    if (!mounted) return;
    final device = ref.read(codeDevicesProvider).activeDevice;
    if (device == null) return;
    await ref.read(codeUsageProvider(device.id).notifier).refresh(force: force);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    ref.watch(codeDevicesLiveProvider);
    final devices = ref.watch(codeDevicesProvider);
    final device = devices.activeDevice;
    ref.listen(
      codeDevicesProvider.select((s) => s.activeDevice?.id),
      (_, __) => _refresh(),
    );

    return AppPage(
      title: l10n.usageTitle,
      subtitle: devices.devices.length > 1 ? device?.name : null,
      backgroundColor: colors.surface,
      actions: [
        if (device != null)
          AppIconButton(
            icon: AppIcons.refreshRounded,
            tooltip: l10n.usageRefresh,
            size: 20,
            color: colors.onSurface,
            onPressed: ref.watch(codeUsageProvider(device.id)).loading
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    _refresh(force: true);
                  },
          ),
      ],
      body: device == null
          ? M3EmptyState(
              icon: LucideIcons.gauge,
              title: l10n.usageNoDevice,
              action: AppPillButton(
                label: l10n.usageConnectDevice,
                onPressed: () => showConnectDeviceSheet(context, ref),
              ),
            )
          : _body(context, device),
    );
  }

  Widget _body(BuildContext context, BridgeDevice device) {
    final l10n = AppLocalizations.of(context);
    final usage = ref.watch(codeUsageProvider(device.id));
    final snapshot = usage.snapshot;
    final limits = _view == _UsageView.limits;
    final checkedAt =
        limits ? snapshot?.limitsCheckedAt : snapshot?.tokensCheckedAt;

    final List<Widget> content;
    if (checkedAt != null) {
      content = limits
          ? _limitCards(context, snapshot!)
          : _modelCards(context, snapshot!);
    } else if (usage.loading) {
      content = [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 72),
          child: AppLoadingView(),
        ),
      ];
    } else {
      content = const [];
    }

    return EdgeFade(
      bottom: 24,
      child: RefreshIndicator(
        onRefresh: () => _refresh(force: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            PocketGlassSegmentedControl<_UsageView>(
              options: [
                PocketSegmentOption(
                  value: _UsageView.limits,
                  label: l10n.usageLimitsTab,
                ),
                PocketSegmentOption(
                  value: _UsageView.models,
                  label: l10n.usageModelsTab,
                ),
              ],
              selected: _view,
              onChanged: (v) => setState(() => _view = v),
            ),
            const SizedBox(height: 16),
            if (usage.problem case final problem?)
              _ProblemRow(problem: problem, device: device),
            if (limits && usage.offline)
              _Notice(
                icon: LucideIcons.wifiOff,
                text: l10n.usageStrictOffline,
              ),
            ...content,
            if (checkedAt != null && content.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l10n.usageChecked(_ago(l10n, checkedAt)),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _limitCards(BuildContext context, CodeUsageSnapshot snapshot) {
    final l10n = AppLocalizations.of(context);
    if (snapshot.agents.isEmpty) return [_Empty(l10n.usageNoAgents)];
    // Agents with numbers come first.
    final agents = [
      ...snapshot.agents.where((a) => a.state == AgentLimitsState.ok),
      ...snapshot.agents.where((a) => a.state != AgentLimitsState.ok),
    ];
    return [
      for (final agent in agents)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _LimitsCard(agent: agent),
        ),
    ];
  }

  List<Widget> _modelCards(BuildContext context, CodeUsageSnapshot snapshot) {
    final l10n = AppLocalizations.of(context);
    final agents = snapshot.byAgent(_days);
    final total = agents.fold(const TokenCounts(), (sum, a) => sum + a.tokens);
    // An installed agent with no counts is named, so it does not look unused.
    final silent = snapshot.agents
        .where((a) => a.engine == CodeEngineKind.agy)
        .map((a) => l10n.usageNoModelCounts(a.name));
    return [
      PocketGlassSegmentedControl<int>(
        height: 40,
        options: [
          PocketSegmentOption(value: 1, label: l10n.usageToday),
          PocketSegmentOption(value: 7, label: l10n.usageDays(7)),
          PocketSegmentOption(value: 30, label: l10n.usageDays(30)),
        ],
        selected: _days,
        onChanged: (v) => setState(() => _days = v),
      ),
      const SizedBox(height: 16),
      if (total.total == 0)
        _Empty(l10n.usageNoTokens)
      else ...[
        _TotalCard(total: total, byDay: snapshot.totalsByDay(_days)),
        const SizedBox(height: 12),
        for (final agent in agents)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ModelsCard(usage: agent),
          ),
      ],
      for (final error in snapshot.tokenErrors.entries)
        _Notice(
          icon: LucideIcons.triangleAlert,
          text: '${error.key.displayName}: ${error.value}',
        ),
      for (final text in silent) _Notice(icon: LucideIcons.info, text: text),
    ];
  }
}

String _ago(AppLocalizations l10n, DateTime at) {
  final minutes = DateTime.now().difference(at).inMinutes;
  return minutes < 1 ? l10n.usageJustNow : l10n.usageAgo(_span(l10n, minutes));
}

/// Two units at most: "3d 4h", "4h 12m", "12m".
String _span(AppLocalizations l10n, int minutes) {
  final d = minutes ~/ 1440, h = minutes % 1440 ~/ 60, m = minutes % 60;
  if (d > 0) {
    return h > 0 ? l10n.usageSpanDaysHours(d, h) : l10n.usageSpanDays(d);
  }
  if (h > 0) {
    return m > 0 ? l10n.usageSpanHoursMinutes(h, m) : l10n.usageSpanHours(h);
  }
  return l10n.usageSpanMinutes(math.max(1, m));
}

String _windowLabel(AppLocalizations l10n, AgentUsageLimit limit) =>
    switch (limit.windowMinutes) {
      0 => l10n.usageLimit,
      1440 => l10n.usageDaily,
      10080 => l10n.usageWeekly,
      >= 40320 && <= 44640 => l10n.usageMonthly,
      final m when m % 1440 == 0 => l10n.usageDays(m ~/ 1440),
      final m when m % 60 == 0 => l10n.usageHours(m ~/ 60),
      final m => l10n.usageSpanMinutes(m),
    };

String _tokens(BuildContext context, int value) => NumberFormat.compact(
      locale: Localizations.localeOf(context).toLanguageTag(),
    ).format(value);

class _CardHeader extends StatelessWidget {
  const _CardHeader({
    required this.engine,
    required this.name,
    this.trailing = '',
  });

  final CodeEngineKind engine;
  final String name;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        ExcludeSemantics(child: AgentLogoBadge(kind: engine)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (trailing.isNotEmpty)
          Text(
            trailing,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

class _LimitsCard extends StatelessWidget {
  const _LimitsCard({required this.agent});

  final AgentLimits agent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final note = switch (agent.state) {
      AgentLimitsState.ok => null,
      AgentLimitsState.noPlan => l10n.usageNoPlan,
      AgentLimitsState.notReported => l10n.usageNotReported,
      AgentLimitsState.signInRequired => l10n.usageSignIn,
      AgentLimitsState.error => agent.error,
    };
    return GlassPanel(
      radius: 24,
      density: GlassDensity.thin,
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CardHeader(
              engine: agent.engine,
              name: agent.name,
              trailing: toBeginningOfSentenceCase(agent.plan),
            ),
            if (note != null) ...[
              const SizedBox(height: 10),
              Text(note, style: muted),
            ],
            for (final group in agent.groups) ...[
              const SizedBox(height: 16),
              if (group.name.isNotEmpty)
                Text(
                  group.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (group.models.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(group.models.join(' · '), style: muted),
              ],
              if (group.name.isNotEmpty) const SizedBox(height: 10),
              for (final (i, limit) in group.limits.indexed) ...[
                if (i > 0) const SizedBox(height: 14),
                _LimitRow(limit: limit),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _LimitRow extends StatelessWidget {
  const _LimitRow({required this.limit});

  final AgentUsageLimit limit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final now = DateTime.now();
    final reset = limit.hasReset(now);
    final left = limit.leftPercent;
    final color = reset
        ? colors.onSurfaceVariant
        : left < 10
            ? colors.error
            : left < 25
                ? PocketDesignTokens.of(context).warning
                : colors.onSurface;
    final resetText = reset
        ? l10n.usageHasReset
        : limit.resetsAt == null
            ? null
            : l10n.usageResetsIn(
                _span(l10n, limit.resetsAt!.difference(now).inMinutes),
              );
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _windowLabel(l10n, limit),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              if (!reset)
                Text(
                  // Rounds down, so the last bit never reads as more than it is.
                  l10n.usageLeft(left.floor()),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: color,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          _Bar(fraction: reset ? 0 : left / 100, color: color),
          if (resetText != null) ...[
            const SizedBox(height: 5),
            Text(
              resetText,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.fraction, required this.color, this.height = 8});

  final double fraction;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final value = fraction.clamp(0.0, 1.0);
    return Container(
      height: height,
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(height),
      ),
      child: value == 0
          ? null
          : FractionallySizedBox(
              widthFactor: math.max(0.015, value),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(height),
                ),
                child: const SizedBox.expand(),
              ),
            ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.total, required this.byDay});

  final TokenCounts total;
  final Map<String, TokenCounts> byDay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final peak =
        byDay.values.fold<int>(1, (top, day) => math.max(top, day.total));
    final locale = Localizations.localeOf(context).toLanguageTag();
    String dayLabel(String day) =>
        DateFormat.MMMd(locale).format(DateTime.parse(day));
    final axis = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.usageTokens(_tokens(context, total.total)),
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          _Breakdown(total),
          if (byDay.length > 1) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 88,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in byDay.entries)
                    Expanded(
                      child: Tooltip(
                        triggerMode: TooltipTriggerMode.tap,
                        message: '${dayLabel(day.key)}: '
                            '${l10n.usageTokens(_tokens(context, day.value.total))}',
                        child: SizedBox(
                          height: 88,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              margin: EdgeInsets.symmetric(
                                horizontal: byDay.length > 7 ? 1.5 : 5,
                              ),
                              height: math.max(3, 88 * day.value.total / peak),
                              decoration: BoxDecoration(
                                color: colors.onSurface.withValues(
                                  alpha: day.value.total == 0 ? 0.12 : 0.82,
                                ),
                                borderRadius: BorderRadius.circular(
                                  byDay.length > 7 ? 3 : 6,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(dayLabel(byDay.keys.first), style: axis),
                Text(l10n.usageToday, style: axis),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown(this.tokens);

  final TokenCounts tokens;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Text(
      [
        l10n.usageInput(_tokens(context, tokens.input)),
        l10n.usageOutput(_tokens(context, tokens.output)),
        if (tokens.cached > 0)
          l10n.usageCached(_tokens(context, tokens.cached)),
      ].join(' · '),
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _ModelsCard extends StatelessWidget {
  const _ModelsCard({required this.usage});

  final AgentTokenUsage usage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = usage.tokens.total;
    return GlassPanel(
      radius: 24,
      density: GlassDensity.thin,
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CardHeader(
              engine: usage.engine,
              name: usage.engine.displayName,
              trailing: _tokens(context, total),
            ),
            for (final model in usage.models) ...[
              const SizedBox(height: 16),
              MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            model.model,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          _tokens(context, model.tokens.total),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _Bar(
                      fraction: total == 0 ? 0 : model.tokens.total / total,
                      color: theme.colorScheme.onSurface,
                      height: 6,
                    ),
                    const SizedBox(height: 5),
                    _Breakdown(model.tokens),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 16),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
      child: Row(
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
          if (action != null) ...[const SizedBox(width: 10), action!],
        ],
      ),
    );
  }
}

class _ProblemRow extends ConsumerWidget {
  const _ProblemRow({required this.problem, required this.device});

  final CodeUsageProblem problem;
  final BridgeDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return switch (problem) {
      CodeUsageProblem.unreachable => _Notice(
          icon: LucideIcons.unplug,
          text: l10n.usageUnreachable(device.name),
        ),
      CodeUsageProblem.bridgeTooOld => _Notice(
          icon: LucideIcons.arrowUpCircle,
          text: l10n.usageUpdateBridge,
          action: PocketActionButton(
            label: l10n.bridgeUpdateCopyButton,
            height: 34,
            variant: PocketButtonVariant.secondary,
            onPressed: () => copyBridgeUpdateCommand(context, ref, device),
          ),
        ),
    };
  }
}
