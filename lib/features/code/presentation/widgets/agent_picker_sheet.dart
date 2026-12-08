import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/design_system/pocket_design_tokens.dart';
import '../../../../design_system/design_system.dart';
import '../../domain/code_models.dart';
import '../../providers/code_providers.dart';

class AgentPickerResult {
  final CodeEngineKind engine;
  final bool startNewSession;

  const AgentPickerResult({
    required this.engine,
    this.startNewSession = false,
  });
}

/// Opens the Liquid Glass sheet to select an agent engine (`Local`, `Antigravity`,
/// `pi`, `Codex`, `Claude Agent`), inspect live CLI readiness from `blorple-bridge`,
/// copy official vendor install/sign-in commands, or toggle the optional
/// best-effort egress filter.
Future<AgentPickerResult?> showAgentPickerSheet(
  BuildContext context,
  WidgetRef ref, {
  required CodeEngineKind currentEngine,
  required BridgeDevice? device,
  required bool sessionHasMessages,
  required bool egressFilterEnabled,
  required ValueChanged<bool> onToggleEgressFilter,
  List<String> blockedEgressHosts = const [],
}) {
  return showGlassSheet<AgentPickerResult>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => _AgentPickerSheet(
      currentEngine: currentEngine,
      device: device,
      sessionHasMessages: sessionHasMessages,
      egressFilterEnabled: egressFilterEnabled,
      onToggleEgressFilter: onToggleEgressFilter,
      blockedEgressHosts: blockedEgressHosts,
    ),
  );
}

class _AgentPickerSheet extends ConsumerStatefulWidget {
  const _AgentPickerSheet({
    required this.currentEngine,
    required this.device,
    required this.sessionHasMessages,
    required this.egressFilterEnabled,
    required this.onToggleEgressFilter,
    required this.blockedEgressHosts,
  });

  final CodeEngineKind currentEngine;
  final BridgeDevice? device;
  final bool sessionHasMessages;
  final bool egressFilterEnabled;
  final ValueChanged<bool> onToggleEgressFilter;
  final List<String> blockedEgressHosts;

  @override
  ConsumerState<_AgentPickerSheet> createState() => _AgentPickerSheetState();
}

class _AgentPickerSheetState extends ConsumerState<_AgentPickerSheet> {
  late bool _egressEnabled;
  String? _copiedNotice;

  @override
  void initState() {
    super.initState();
    _egressEnabled = widget.egressFilterEnabled;
  }

  void _copyCmd(String command, String label) {
    HapticFeedback.lightImpact();
    Clipboard.setData(ClipboardData(text: command));
    setState(() => _copiedNotice = 'Copied $label command');
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedNotice = null);
    });
  }

  Future<void> _selectEngine(CodeEngineKind target) async {
    if (target == widget.currentEngine) {
      Navigator.pop(context);
      return;
    }
    if (widget.sessionHasMessages) {
      final startFresh = await showGlassDialog<bool>(
        context: context,
        builder: (dialogCtx) => GlassDialog.alert(
          title: Text('Start a new ${target.displayName} session?'),
          content: Text(
            'Sessions cannot switch engines mid-conversation. Start a fresh '
            'session using ${target.displayName}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('New session'),
            ),
          ],
        ),
      );
      if (startFresh == true && mounted) {
        Navigator.pop(
          context,
          AgentPickerResult(engine: target, startNewSession: true),
        );
      }
      return;
    }
    Navigator.pop(context, AgentPickerResult(engine: target));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final devicesState = ref.watch(codeDevicesProvider);
    final device = widget.device;
    final liveAgents = devicesState.agentsFor(device?.id);
    final is32BitArm = device?.is32BitArm == true;
    final needsBridgeUpdate = device != null && device.needsBridgeUpdate;

    BridgeAgentDescriptor? descriptorFor(CodeEngineKind kind) {
      for (final a in liveAgents) {
        if (a.engine == kind) return a;
      }
      return null;
    }

    final cloudEngines = CodeEngineKind.values.where((k) {
      if (!k.isCloud) return false;
      // Hide 64-bit-only agents on 32-bit ARM builds per platform matrix.
      if (is32BitArm && k != CodeEngineKind.pi) return false;
      return true;
    }).toList(growable: false);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.84,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 0, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Coding engine',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          'Local on-device or unmodified cloud agent CLIs via bridge',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GlassCloseCircleButton(
                    tooltip: 'Close',
                    size: 38,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            if (_copiedNotice != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: tokens.success.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: tokens.success.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  _copiedNotice!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (needsBridgeUpdate) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tokens.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: tokens.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          LucideIcons.arrowUpCircle,
                          size: 16,
                          color: tokens.warning,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Update the bridge to v1.1.0+',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: tokens.warning,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${device.name} is running blorple-bridge '
                      '${device.bridgeVersion ?? "v1.0.x"}. Re-run setup in '
                      'Termux or Linux Terminal to enable cloud coding agents.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _copyCmd(
                        'curl -fsSL https://blorple.app/setup.sh | sh',
                        'bridge update',
                      ),
                      icon: const Icon(LucideIcons.copy, size: 14),
                      label: const Text('Copy bridge update command'),
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // 1. Local on-device engine
            _EngineCard(
              title: 'Local (On-device)',
              subtitle:
                  'Runs your GGUF / local Ollama model — stays on this phone',
              badgeText: 'Private',
              badgeColor: tokens.success,
              icon: LucideIcons.cpu,
              selected: widget.currentEngine == CodeEngineKind.local,
              isDark: isDark,
              onTap: () => _selectEngine(CodeEngineKind.local),
            ),

            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 8),
              child: Row(
                children: [
                  Text(
                    'CLOUD CODING AGENTS',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: tokens.warning.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      'Leaves this phone',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: tokens.warning,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            for (final kind in cloudEngines) ...[
              Builder(
                builder: (context) {
                  final desc = descriptorFor(kind);
                  final status = desc?.availability ??
                      (device == null || !device.isConnected
                          ? BridgeAgentAvailability.bridgeOffline
                          : (device.needsBridgeUpdate
                              ? BridgeAgentAvailability.bridgeOutdated
                              : BridgeAgentAvailability.notInstalled));
                  final (badgeText, badgeColor) = switch (status) {
                    BridgeAgentAvailability.ready => ('Ready', tokens.success),
                    BridgeAgentAvailability.signInRequired => (
                        'Sign in in terminal',
                        tokens.warning,
                      ),
                    BridgeAgentAvailability.apiKeyRequired => (
                        'API key needed',
                        tokens.warning,
                      ),
                    BridgeAgentAvailability.unsupportedArch => (
                        '64-bit only',
                        colors.outline,
                      ),
                    BridgeAgentAvailability.bridgeOffline => (
                        'Connect bridge',
                        colors.onSurfaceVariant,
                      ),
                    BridgeAgentAvailability.bridgeOutdated => (
                        'Update bridge',
                        tokens.warning,
                      ),
                    BridgeAgentAvailability.notInstalled => (
                        'Not installed',
                        colors.onSurfaceVariant,
                      ),
                  };

                  final setupCmd = _setupCommandFor(kind, status, desc);
                  final subtitle = switch (kind) {
                    CodeEngineKind.agy =>
                      'Google Antigravity over ACP · your Google sign-in in terminal',
                    CodeEngineKind.pi =>
                      'Multi-provider coding agent over RPC + mandatory permission gate',
                    CodeEngineKind.codex =>
                      'OpenAI Codex over app-server · ChatGPT plan or API key in terminal',
                    CodeEngineKind.claude =>
                      'Anthropic Claude Agent · your ANTHROPIC_API_KEY only (no plan login)',
                    CodeEngineKind.local => '',
                  };

                  return _EngineCard(
                    title: kind.displayName,
                    subtitle: subtitle,
                    badgeText: badgeText,
                    badgeColor: badgeColor,
                    icon: _iconFor(kind),
                    selected: widget.currentEngine == kind,
                    isDark: isDark,
                    onTap: () => _selectEngine(kind),
                    actionRow: setupCmd == null
                        ? null
                        : Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerHighest
                                          .withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      setupCmd.command,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                IconButton.filledTonal(
                                  tooltip: 'Copy ${setupCmd.label}',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _copyCmd(
                                      setupCmd.command, setupCmd.label),
                                  icon: const Icon(LucideIcons.copy, size: 14),
                                ),
                              ],
                            ),
                          ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],

            if (is32BitArm) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  'This device reports 32-bit ARM. 64-bit-only CLIs (Antigravity, '
                  'Codex, Claude Agent) are hidden; pi runs on Node.js.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],

            // Optional best-effort egress filter
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        LucideIcons.shield,
                        size: 17,
                        color: colors.onSurface,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Best-effort egress filter',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Routes proxy-aware CLI traffic through a local '
                              'host allow-list on next agent start. Does not '
                              'block direct raw sockets or vendor telemetry.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _egressEnabled,
                        onChanged: (val) {
                          HapticFeedback.selectionClick();
                          setState(() => _egressEnabled = val);
                          widget.onToggleEgressFilter(val);
                        },
                      ),
                    ],
                  ),
                  if (widget.blockedEgressHosts.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Blocked hosts: ${widget.blockedEgressHosts.join(", ")}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.warning,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(CodeEngineKind kind) => switch (kind) {
        CodeEngineKind.agy => LucideIcons.sparkles,
        CodeEngineKind.pi => LucideIcons.terminal,
        CodeEngineKind.codex => LucideIcons.code2,
        CodeEngineKind.claude => LucideIcons.bot,
        CodeEngineKind.local => LucideIcons.cpu,
      };

  ({String label, String command})? _setupCommandFor(
    CodeEngineKind kind,
    BridgeAgentAvailability status,
    BridgeAgentDescriptor? desc,
  ) {
    if (status == BridgeAgentAvailability.ready) return null;
    if (status == BridgeAgentAvailability.signInRequired ||
        status == BridgeAgentAvailability.apiKeyRequired) {
      if (desc != null && desc.signInCommand.isNotEmpty) {
        return (label: 'sign-in', command: desc.signInCommand);
      }
      return switch (kind) {
        CodeEngineKind.agy => (label: 'sign-in', command: 'agy acp --login'),
        CodeEngineKind.pi => (label: 'configure', command: 'pi'),
        CodeEngineKind.codex => (label: 'sign-in', command: 'codex login'),
        CodeEngineKind.claude => (
            label: 'API key',
            command: 'export ANTHROPIC_API_KEY="sk-ant-..."',
          ),
        CodeEngineKind.local => null,
      };
    }
    if (desc != null && desc.installCommand.isNotEmpty) {
      return (label: 'install', command: desc.installCommand);
    }
    return switch (kind) {
      CodeEngineKind.agy => (
          label: 'install',
          command: 'npm install -g @antigravity/cli && agy acp --login',
        ),
      CodeEngineKind.pi => (
          label: 'install',
          command:
              'pkg install -y nodejs git && npm install -g --ignore-scripts @earendil-works/pi-coding-agent',
        ),
      CodeEngineKind.codex => (
          label: 'install',
          command: 'npm install -g @openai/codex && codex login',
        ),
      CodeEngineKind.claude => (
          label: 'install',
          command: 'npm install -g @anthropic-ai/claude-code',
        ),
      CodeEngineKind.local => null,
    };
  }
}

class _EngineCard extends StatelessWidget {
  const _EngineCard({
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeColor,
    required this.icon,
    required this.selected,
    required this.isDark,
    required this.onTap,
    this.actionRow,
  });

  final String title;
  final String subtitle;
  final String badgeText;
  final Color badgeColor;
  final IconData icon;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;
  final Widget? actionRow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bg = selected
        ? (isDark
            ? colors.onSurface.withValues(alpha: 0.13)
            : colors.surfaceBright.withValues(alpha: 0.92))
        : colors.surfaceBright.withValues(alpha: isDark ? 0.06 : 0.42);

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: selected
              ? colors.onSurface.withValues(alpha: isDark ? 0.34 : 0.2)
              : colors.outlineVariant.withValues(alpha: 0.28),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 19, color: colors.onSurface),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                badgeText,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    Icon(
                      Icons.check_rounded,
                      size: 20,
                      color: colors.onSurface,
                    ),
                ],
              ),
              if (actionRow != null) actionRow!,
            ],
          ),
        ),
      ),
    );
  }
}
