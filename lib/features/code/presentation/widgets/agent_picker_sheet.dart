import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/design_system/pocket_design_tokens.dart';
import '../../../../design_system/design_system.dart';
import '../../../../services/external_navigation_service.dart';
import '../../domain/code_models.dart';
import '../../providers/code_providers.dart';
import 'device_setup_sheet.dart';
import 'multi_terminal_sheet.dart';

class AgentPickerResult {
  final CodeEngineKind engine;
  final bool startNewSession;

  const AgentPickerResult({
    required this.engine,
    this.startNewSession = false,
  });
}

/// Opens the Liquid Glass sheet to pick a coding engine (`Local` or any
/// bridge-backed coding CLI), install to a chosen location, sign in,
/// uninstall cleanly, open setup docs, or toggle the optional egress filter.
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

class _InstallOptions {
  final String? customDir;
  final bool useProotDebian;

  const _InstallOptions({
    this.customDir,
    this.useProotDebian = false,
  });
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
  bool _refreshing = false;
  String? _statusBanner;

  @override
  void initState() {
    super.initState();
    _egressEnabled = widget.egressFilterEnabled;
    Future.microtask(_refreshAgents);
  }

  void _showBanner(String message) {
    if (!mounted) return;
    setState(() => _statusBanner = message);
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted && _statusBanner == message) {
        setState(() => _statusBanner = null);
      }
    });
  }

  void _copyCmd(String command, String label) {
    HapticFeedback.lightImpact();
    Clipboard.setData(ClipboardData(text: command));
    _showBanner('Copied $label command');
  }

  Future<void> _refreshAgents({bool userInitiated = false}) async {
    final devicesState = ref.read(codeDevicesProvider);
    final targetId = widget.device?.id ?? devicesState.activeDevice?.id;
    if (targetId == null) return;
    if (mounted) setState(() => _refreshing = true);
    try {
      await ref.read(codeDevicesProvider.notifier).refreshDevice(targetId);
      if (!mounted) return;
      if (userInitiated) {
        final agents = ref.read(codeDevicesProvider).agentsFor(targetId);
        final readyCount = agents
            .where((a) => a.availability == BridgeAgentAvailability.ready)
            .length;
        final installedCount = agents.where((a) => a.installed).length;
        _showBanner(
          installedCount == 0
              ? 'Refreshed · no cloud CLIs detected'
              : 'Refreshed · $installedCount installed, $readyCount ready',
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _openGuide(CodeEngineKind kind) async {
    HapticFeedback.selectionClick();
    final uri = Uri.tryParse(kind.guideUrl);
    if (uri == null) return;
    await ExternalNavigationService().openHttpUrl(
      uri,
      trigger: 'agent_picker_info_${kind.wireId}',
    );
  }

  Future<void> _runInBridgeTerminal({
    required BridgeDevice device,
    required CodeEngineKind kind,
    required String command,
    required String actionLabel,
  }) async {
    HapticFeedback.mediumImpact();
    await showMultiTerminalSheet(
      context,
      device: device,
      initialTabLabel: '${kind.shortLabel} · $actionLabel',
      initialCommand: command,
    );
    if (!mounted) return;
    await _refreshAgents();
  }

  bool _needsGlibcOnTermux(CodeEngineKind kind) =>
      kind == CodeEngineKind.opencode ||
      kind == CodeEngineKind.codex ||
      kind == CodeEngineKind.claude;

  Future<_InstallOptions?> _promptInstallOptions({
    required CodeEngineKind kind,
    required bool isTermux,
  }) async {
    final needsGlibc = isTermux && _needsGlibcOnTermux(kind);
    final defaultCustomDir = '~/blorple-agents/${kind.wireId}';
    final pathCtrl = TextEditingController(text: defaultCustomDir);
    var useCustomDir = false;
    var useProot = needsGlibc;

    final result = await showGlassDialog<_InstallOptions>(
      context: context,
      builder: (dialogCtx) {
        final theme = Theme.of(dialogCtx);
        final colors = theme.colorScheme;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return GlassDialog.alert(
              title: Text('Install ${kind.displayName}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (needsGlibc) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Debian container (proot)',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            value: useProot,
                            activeTrackColor: colors.onSurface,
                            activeThumbColor: colors.surface,
                            onChanged: (v) =>
                                setDialogState(() => useProot = v),
                          ),
                        ],
                      ),
                      Text(
                        useProot
                            ? 'Recommended on Termux for glibc binaries.'
                            : 'Native Termux (may need glibc compatibility).',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (!useProot) ...[
                      _LocationOptionTile(
                        title: 'Default location',
                        detail: _defaultLocationLabel(kind, isTermux: isTermux),
                        selected: !useCustomDir,
                        onTap: () => setDialogState(() => useCustomDir = false),
                      ),
                      const SizedBox(height: 8),
                      _LocationOptionTile(
                        title: 'Custom folder',
                        detail: pathCtrl.text.trim().isEmpty
                            ? defaultCustomDir
                            : pathCtrl.text.trim(),
                        selected: useCustomDir,
                        onTap: () => setDialogState(() => useCustomDir = true),
                      ),
                      if (useCustomDir) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: pathCtrl,
                          autocorrect: false,
                          enableSuggestions: false,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Install folder',
                            hintText: defaultCustomDir,
                            isDense: true,
                          ),
                          onChanged: (_) => setDialogState(() {}),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final custom = (!useProot && useCustomDir)
                        ? pathCtrl.text.trim()
                        : null;
                    Navigator.pop(
                      dialogCtx,
                      _InstallOptions(
                        customDir:
                            (custom != null && custom.isNotEmpty) ? custom : null,
                        useProotDebian: useProot,
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.onSurface,
                    foregroundColor: colors.surface,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Install'),
                ),
              ],
            );
          },
        );
      },
    );
    pathCtrl.dispose();
    return result;
  }

  Future<void> _installWithLocation({
    required BridgeDevice device,
    required CodeEngineKind kind,
    required bool isTermux,
  }) async {
    final opts = await _promptInstallOptions(kind: kind, isTermux: isTermux);
    if (opts == null || !mounted) return;

    if (opts.customDir != null && opts.customDir!.isNotEmpty) {
      await ref.read(codeDevicesProvider.notifier).setAgentCustomPath(
            device: device,
            engine: kind,
            path: opts.customDir!,
          );
    }

    final cmd = _buildInstallCommand(
      kind,
      isTermux: isTermux,
      customDir: opts.customDir,
      useProotDebian: opts.useProotDebian,
    );
    await _runInBridgeTerminal(
      device: device,
      kind: kind,
      command: cmd,
      actionLabel: 'Install',
    );
  }

  Future<void> _confirmUninstall({
    required BridgeDevice device,
    required CodeEngineKind kind,
    required BridgeAgentDescriptor desc,
  }) async {
    HapticFeedback.selectionClick();
    final location = desc.installPath ?? desc.runtime;
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final colors = Theme.of(dialogCtx).colorScheme;
        return GlassDialog.alert(
          title: Text('Delete ${kind.displayName}?'),
          content: Text(
            'Removes ${kind.displayName} from $location and clears its cached '
            'models in Blorple.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
                shape: const StadiumBorder(),
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    // 1. Ask bridge to stop sessions, remove standalone files/symlinks/custom dir, and clear cache.
    await ref.read(codeDevicesProvider.notifier).uninstallAgent(
          device: device,
          engine: kind,
        );
    if (!mounted) return;

    // 2. If it's an npm global or proot installation and still detected, run clean CLI uninstall.
    final after = ref
        .read(codeDevicesProvider)
        .agentsFor(device.id)
        .where((a) => a.engine == kind)
        .firstOrNull;
    if (after != null && after.installed) {
      final uninstallCmd = _buildUninstallCommand(kind, after);
      if (uninstallCmd != null) {
        await _runInBridgeTerminal(
          device: device,
          kind: kind,
          command: uninstallCmd,
          actionLabel: 'Uninstall',
        );
        await ref.read(cachedAgentModelsProvider.notifier).clearModels(kind);
      }
    }

    if (mounted) {
      _showBanner('Removed ${kind.displayName}');
    }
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
    final liveDevice = (widget.device != null
            ? devicesState.devices
                .where((d) => d.id == widget.device!.id)
                .firstOrNull
            : null) ??
        devicesState.activeDevice;
    final liveAgents = devicesState.agentsFor(liveDevice?.id);
    final is32BitArm = liveDevice?.is32BitArm == true;
    final needsBridgeUpdate = liveDevice != null && liveDevice.needsBridgeUpdate;
    final bridgeConnected = liveDevice != null && liveDevice.isConnected;
    final isTermux = liveDevice?.backend == ShellBackendType.termux;

    BridgeAgentDescriptor? descriptorFor(CodeEngineKind kind) {
      for (final a in liveAgents) {
        if (a.engine == kind) return a;
      }
      return null;
    }

    final cloudEngines = CodeEngineKind.values.where((k) {
      if (!k.isCloud) return false;
      if (is32BitArm && k.requires64Bit) return false;
      return true;
    }).toList(growable: false);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.86,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Title-only header (no unnecessary subtitle)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 0, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Coding engine',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (bridgeConnected)
                    _NeutralIconButton(
                      tooltip: 'Refresh agents',
                      icon: LucideIcons.refreshCw,
                      loading: _refreshing,
                      onTap: _refreshing
                          ? () {}
                          : () {
                              HapticFeedback.selectionClick();
                              _refreshAgents(userInitiated: true);
                            },
                    ),
                  const SizedBox(width: 6),
                  GlassCloseCircleButton(
                    tooltip: 'Close',
                    size: 38,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            if (_statusBanner != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: tokens.success.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: tokens.success.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  _statusBanner!,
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
                  color: tokens.warning.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: tokens.warning.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.arrowUpCircle,
                      size: 18,
                      color: tokens.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Update blorple-bridge to v1.2.0',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (liveDevice.bridgeVersion != null)
                            Text(
                              'Current: v${liveDevice.bridgeVersion}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    _NeutralPillButton(
                      label: 'Update',
                      icon: LucideIcons.terminal,
                      emphasized: true,
                      onTap: () => _runInBridgeTerminal(
                        device: liveDevice,
                        kind: CodeEngineKind.local,
                        command:
                            'curl -fsSL https://www.blorple.app/setup.sh -o ~/blorple-setup.sh && bash ~/blorple-setup.sh',
                        actionLabel: 'Update',
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // 1. Local on-device engine
            _EngineCard(
              kind: CodeEngineKind.local,
              title: 'Local',
              badgeText: 'Private',
              badgeColor: tokens.success,
              selected: widget.currentEngine == CodeEngineKind.local,
              isDark: isDark,
              onTap: () => _selectEngine(CodeEngineKind.local),
              onInfoTap: () => _openGuide(CodeEngineKind.local),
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
                      (!bridgeConnected
                          ? BridgeAgentAvailability.bridgeOffline
                          : (needsBridgeUpdate
                              ? BridgeAgentAvailability.bridgeOutdated
                              : BridgeAgentAvailability.notInstalled));
                  final (badgeText, badgeColor) = switch (status) {
                    BridgeAgentAvailability.ready => (
                        kind == CodeEngineKind.opencode ? 'Ready' : 'Signed in',
                        tokens.success,
                      ),
                    BridgeAgentAvailability.signInRequired => (
                        'Sign in',
                        tokens.warning,
                      ),
                    BridgeAgentAvailability.apiKeyRequired => (
                        'API key',
                        tokens.warning,
                      ),
                    BridgeAgentAvailability.runtimeError => (
                        'Fix runtime',
                        colors.error,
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

                  final copyCmd = _buildCopyCommand(
                    kind,
                    status,
                    desc,
                    isTermux: isTermux,
                  );

                  final metaParts = <String>[
                    if (desc?.version != null && desc!.version!.isNotEmpty)
                      desc.version!,
                    if (desc?.installPath != null &&
                        desc!.installPath!.isNotEmpty)
                      _compactPath(desc.installPath!),
                  ];
                  final metaLine =
                      metaParts.isNotEmpty ? metaParts.join(' · ') : null;

                  Widget? actionRow;
                  if (status == BridgeAgentAvailability.bridgeOffline) {
                    actionRow = Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        children: [
                          _NeutralPillButton(
                            label: 'Connect Termux',
                            icon: LucideIcons.plug,
                            emphasized: true,
                            onTap: () async {
                              HapticFeedback.selectionClick();
                              await showConnectDeviceSheet(context, ref);
                              if (mounted) {
                                await ref
                                    .read(codeDevicesProvider.notifier)
                                    .refreshAll();
                              }
                            },
                          ),
                          if (copyCmd != null) ...[
                            const Spacer(),
                            _NeutralIconButton(
                              tooltip: 'Copy install command',
                              icon: LucideIcons.copy,
                              onTap: () => _copyCmd(copyCmd, kind.displayName),
                            ),
                          ],
                        ],
                      ),
                    );
                  } else if (bridgeConnected) {
                    if (status == BridgeAgentAvailability.notInstalled ||
                        status == BridgeAgentAvailability.bridgeOutdated ||
                        status == BridgeAgentAvailability.runtimeError) {
                      actionRow = Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (status ==
                                    BridgeAgentAvailability.runtimeError &&
                                desc?.diagnostic != null) ...[
                              Text(
                                desc!.diagnostic!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.error,
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            Row(
                              children: [
                                _NeutralPillButton(
                                  label: status ==
                                          BridgeAgentAvailability.runtimeError
                                      ? 'Fix install'
                                      : (isTermux
                                          ? 'Install in Termux'
                                          : 'Install'),
                                  icon: LucideIcons.download,
                                  emphasized: true,
                                  onTap: () => _installWithLocation(
                                    device: liveDevice,
                                    kind: kind,
                                    isTermux: isTermux,
                                  ),
                                ),
                                const Spacer(),
                                if (copyCmd != null)
                                  _NeutralIconButton(
                                    tooltip: 'Copy command',
                                    icon: LucideIcons.copy,
                                    onTap: () =>
                                        _copyCmd(copyCmd, kind.displayName),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    } else if (status ==
                            BridgeAgentAvailability.signInRequired ||
                        status == BridgeAgentAvailability.apiKeyRequired) {
                      final signInCmd = _signInTerminalCommand(kind, desc);
                      actionRow = Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          children: [
                            _NeutralPillButton(
                              label: status ==
                                      BridgeAgentAvailability.apiKeyRequired
                                  ? 'Set API key'
                                  : 'Sign in',
                              icon: status ==
                                      BridgeAgentAvailability.apiKeyRequired
                                  ? LucideIcons.key
                                  : LucideIcons.logIn,
                              emphasized: true,
                              onTap: () => _runInBridgeTerminal(
                                device: liveDevice,
                                kind: kind,
                                command: signInCmd,
                                actionLabel: status ==
                                        BridgeAgentAvailability.apiKeyRequired
                                    ? 'API key'
                                    : 'Sign in',
                              ),
                            ),
                            const Spacer(),
                            if (copyCmd != null)
                              _NeutralIconButton(
                                tooltip: 'Copy command',
                                icon: LucideIcons.copy,
                                onTap: () =>
                                    _copyCmd(copyCmd, kind.displayName),
                              ),
                          ],
                        ),
                      );
                    } else if (status == BridgeAgentAvailability.ready &&
                        kind == CodeEngineKind.opencode) {
                      actionRow = Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          children: [
                            _NeutralPillButton(
                              label: 'Add provider',
                              icon: LucideIcons.key,
                              onTap: () => _runInBridgeTerminal(
                                device: liveDevice,
                                kind: kind,
                                command: _signInTerminalCommand(kind, desc),
                                actionLabel: 'Providers',
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                  }

                  return _EngineCard(
                    kind: kind,
                    title: kind.displayName,
                    metadata: metaLine,
                    badgeText: badgeText,
                    badgeColor: badgeColor,
                    selected: widget.currentEngine == kind,
                    isDark: isDark,
                    onTap: () => _selectEngine(kind),
                    onInfoTap: () => _openGuide(kind),
                    onDeleteTap: (bridgeConnected &&
                            desc != null &&
                            desc.installed)
                        ? () => _confirmUninstall(
                              device: liveDevice,
                              kind: kind,
                              desc: desc,
                            )
                        : null,
                    actionRow: actionRow,
                  );
                },
              ),
              const SizedBox(height: 8),
            ],

            // Compact egress filter toggle (title-only, neutral Liquid Glass)
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: colors.surfaceBright.withValues(
                  alpha: isDark ? 0.06 : 0.42,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.28),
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
                        child: Text(
                          'Egress filter',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Switch.adaptive(
                        value: _egressEnabled,
                        activeTrackColor: colors.onSurface,
                        activeThumbColor: colors.surface,
                        onChanged: (val) {
                          HapticFeedback.selectionClick();
                          setState(() => _egressEnabled = val);
                          widget.onToggleEgressFilter(val);
                        },
                      ),
                    ],
                  ),
                  if (widget.blockedEgressHosts.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Blocked: ${widget.blockedEgressHosts.join(", ")}',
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

  static String _compactPath(String raw) {
    return raw
        .replaceFirst('/data/data/com.termux/files/home', '~')
        .replaceFirst('/data/data/com.termux/files/usr', r'$PREFIX');
  }

  static String _defaultLocationLabel(
    CodeEngineKind kind, {
    required bool isTermux,
  }) =>
      switch (kind) {
        CodeEngineKind.opencode => '~/.opencode/bin',
        CodeEngineKind.agy => '~/.local/bin',
        _ => isTermux ? r'$PREFIX/bin (npm global)' : '/usr/local/bin (npm global)',
      };

  static String _shellQuote(String s) {
    return "'${s.replaceAll("'", "'\"'\"'")}'";
  }

  /// Ensures Termux upgrades `libc++` before installing `nodejs` so `node`
  /// never fails with `CANNOT LINK EXECUTABLE "node": cannot locate symbol`.
  static const String _termuxNodeSetup =
      'pkg update -y && '
      'pkg upgrade -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" && '
      'pkg install -y libc++ nodejs git';

  static String _pathExportSnippet(String dirExpr, String binary) =>
      'export PATH="$dirExpr:\$PATH"; '
      'grep -qF "$dirExpr" ~/.bashrc 2>/dev/null || echo \'export PATH="$dirExpr:\$PATH"\' >> ~/.bashrc; '
      'grep -qF "$dirExpr" ~/.profile 2>/dev/null || echo \'export PATH="$dirExpr:\$PATH"\' >> ~/.profile; '
      'if [ -n "\$PREFIX" ] && [ -x "$dirExpr/$binary" ]; then ln -sf "$dirExpr/$binary" "\$PREFIX/bin/$binary"; fi';

  String _buildInstallCommand(
    CodeEngineKind kind, {
    required bool isTermux,
    String? customDir,
    bool useProotDebian = false,
  }) {
    if (useProotDebian && isTermux) {
      final inner = switch (kind) {
        CodeEngineKind.opencode =>
          'apt-get update -qq && apt-get install -y -qq curl ca-certificates git && '
              'curl -fsSL https://opencode.ai/install | bash && '
              'export PATH="\$HOME/.opencode/bin:\$PATH" && opencode --version',
        CodeEngineKind.codex =>
          'apt-get update -qq && apt-get install -y -qq curl ca-certificates nodejs npm git && '
              'npm install -g @openai/codex && codex login',
        CodeEngineKind.claude =>
          'apt-get update -qq && apt-get install -y -qq curl ca-certificates nodejs npm git && '
              'npm install -g @anthropic-ai/claude-code && claude --version',
        _ => 'echo "Installed"',
      };
      return 'pkg update -y && pkg install -y proot-distro && '
          '(proot-distro list 2>&1 | grep -qi "debian.*installed" || proot-distro install debian) && '
          'proot-distro login debian -- bash -lc ${_shellQuote(inner)}';
    }

    final hasCustom = customDir != null && customDir.trim().isNotEmpty;
    final expandedDir = hasCustom
        ? customDir
            .trim()
            .replaceFirst(RegExp(r'^~/'), r'$HOME/')
            .replaceFirst(RegExp(r'^~$'), r'$HOME')
        : '';

    String npmInstall(String pkg, String bin, {bool ignoreScripts = false}) {
      final flags = ignoreScripts ? '--ignore-scripts ' : '';
      final prefix = isTermux ? '$_termuxNodeSetup && ' : '';
      if (hasCustom) {
        return '${prefix}mkdir -p "$expandedDir/bin" && '
            'npm install --prefix "$expandedDir" $flags$pkg && '
            'ln -sf "$expandedDir/node_modules/.bin/$bin" "$expandedDir/bin/$bin" && '
            '${_pathExportSnippet("$expandedDir/bin", bin)} && $bin --version';
      }
      return '${prefix}npm install -g $flags$pkg && $bin --version';
    }

    return switch (kind) {
      CodeEngineKind.agy => hasCustom
          ? 'mkdir -p "$expandedDir" && '
              'curl -fsSL https://antigravity.google/cli/install.sh | bash && '
              '${_pathExportSnippet("\$HOME/.local/bin", "agy")} && agy acp --login'
          : 'curl -fsSL https://antigravity.google/cli/install.sh | bash && '
              '${_pathExportSnippet("\$HOME/.local/bin", "agy")} && agy acp --login',
      CodeEngineKind.opencode => hasCustom
          ? 'mkdir -p "$expandedDir" && '
              'OPENCODE_INSTALL_DIR="$expandedDir" curl -fsSL https://opencode.ai/install | bash && '
              '${_pathExportSnippet(expandedDir, "opencode")} && '
              '${_pathExportSnippet("$expandedDir/bin", "opencode")} && opencode --version'
          : 'curl -fsSL https://opencode.ai/install | bash && '
              '${_pathExportSnippet("\$HOME/.opencode/bin", "opencode")} && opencode --version',
      CodeEngineKind.gemini =>
        '${npmInstall("@google/gemini-cli", "gemini")} && gemini',
      CodeEngineKind.qwen =>
        '${npmInstall("@qwen-code/qwen-code", "qwen")} && qwen',
      CodeEngineKind.pi =>
        '${npmInstall("@earendil-works/pi-coding-agent", "pi", ignoreScripts: true)} && pi',
      CodeEngineKind.codex =>
        '${npmInstall("@openai/codex", "codex")} && codex login',
      CodeEngineKind.claude =>
        npmInstall("@anthropic-ai/claude-code", "claude"),
      CodeEngineKind.local => '',
    };
  }

  String? _buildUninstallCommand(
    CodeEngineKind kind,
    BridgeAgentDescriptor desc,
  ) {
    final isProot = desc.runtime.startsWith('proot_');
    final distro = isProot ? desc.runtime.replaceFirst('proot_', '') : 'debian';
    final npmPkg = switch (kind) {
      CodeEngineKind.gemini => '@google/gemini-cli',
      CodeEngineKind.qwen => '@qwen-code/qwen-code',
      CodeEngineKind.pi => '@earendil-works/pi-coding-agent',
      CodeEngineKind.codex => '@openai/codex',
      CodeEngineKind.claude => '@anthropic-ai/claude-code',
      _ => null,
    };

    if (isProot) {
      final inner = npmPkg != null
          ? 'npm uninstall -g $npmPkg'
          : 'rm -rf "\$HOME/.opencode" "\$HOME/.local/bin/${kind.wireId}"';
      return 'proot-distro login $distro -- bash -lc ${_shellQuote(inner)}';
    }
    if (npmPkg != null) {
      return 'npm uninstall -g $npmPkg';
    }
    return null;
  }

  String _signInTerminalCommand(
    CodeEngineKind kind,
    BridgeAgentDescriptor? desc,
  ) {
    if (kind == CodeEngineKind.claude) {
      return 'printf "Paste ANTHROPIC_API_KEY (hidden): " && read -s k && echo "" && '
          'grep -v "^export ANTHROPIC_API_KEY=" ~/.bashrc > ~/.bashrc.tmp 2>/dev/null || true; '
          'mv ~/.bashrc.tmp ~/.bashrc 2>/dev/null || true; '
          'printf "export ANTHROPIC_API_KEY=%q\\n" "\$k" >> ~/.bashrc && '
          'export ANTHROPIC_API_KEY="\$k" && '
          'echo "Saved to ~/.bashrc. Restart blorple-bridge to apply."';
    }
    final isProot = desc?.runtime.startsWith('proot_') == true;
    final distro =
        isProot ? desc!.runtime.replaceFirst('proot_', '') : 'debian';
    final raw = (desc != null && desc.signInCommand.isNotEmpty)
        ? desc.signInCommand
        : switch (kind) {
            CodeEngineKind.agy => 'agy acp --login',
            CodeEngineKind.opencode => 'opencode auth login',
            CodeEngineKind.gemini => 'gemini',
            CodeEngineKind.qwen => 'qwen',
            CodeEngineKind.pi => 'pi',
            CodeEngineKind.codex => 'codex login',
            CodeEngineKind.claude => 'export ANTHROPIC_API_KEY="sk-ant-..."',
            CodeEngineKind.local => '',
          };
    if (isProot) {
      return 'proot-distro login $distro -- bash -lc '
          '${_shellQuote('export PATH="\$HOME/.opencode/bin:\$HOME/.local/bin:\$PATH"; $raw')}';
    }
    return raw;
  }

  String? _buildCopyCommand(
    CodeEngineKind kind,
    BridgeAgentAvailability status,
    BridgeAgentDescriptor? desc, {
    required bool isTermux,
  }) {
    if (status == BridgeAgentAvailability.ready ||
        status == BridgeAgentAvailability.unsupportedArch) {
      return null;
    }
    if (status == BridgeAgentAvailability.apiKeyRequired &&
        kind == CodeEngineKind.claude) {
      return 'export ANTHROPIC_API_KEY="sk-ant-..."';
    }
    if (status == BridgeAgentAvailability.signInRequired) {
      return _signInTerminalCommand(kind, desc);
    }
    return _buildInstallCommand(
      kind,
      isTermux: isTermux,
      useProotDebian: isTermux && _needsGlibcOnTermux(kind),
    );
  }
}

class _LocationOptionTile extends StatelessWidget {
  const _LocationOptionTile({
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: selected
          ? colors.onSurface.withValues(alpha: 0.10)
          : colors.surfaceContainerHighest.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected
              ? colors.onSurface.withValues(alpha: 0.38)
              : colors.outlineVariant.withValues(alpha: 0.28),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(
                selected ? LucideIcons.circleCheck : LucideIcons.circle,
                size: 16,
                color: selected ? colors.onSurface : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFamily: 'monospace',
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Official downloaded provider logo tile for any [CodeEngineKind].
class AgentLogoBadge extends StatelessWidget {
  const AgentLogoBadge({
    super.key,
    required this.kind,
    this.size = 34,
  });

  final CodeEngineKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final asset = kind.logoAsset;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: isDark ? 0.10 : 0.06),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.24),
        ),
      ),
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      child: asset == null
          ? Icon(
              LucideIcons.cpu,
              size: size * 0.52,
              color: colors.onSurface,
            )
          : Padding(
              padding: EdgeInsets.all(size * 0.16),
              child: Image.asset(
                asset,
                width: size * 0.68,
                height: size * 0.68,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => Icon(
                  LucideIcons.terminal,
                  size: size * 0.5,
                  color: colors.onSurface,
                ),
              ),
            ),
    );
  }
}

class _EngineCard extends StatelessWidget {
  const _EngineCard({
    required this.kind,
    required this.title,
    this.metadata,
    required this.badgeText,
    required this.badgeColor,
    required this.selected,
    required this.isDark,
    required this.onTap,
    required this.onInfoTap,
    this.onDeleteTap,
    this.actionRow,
  });

  final CodeEngineKind kind;
  final String title;
  final String? metadata;
  final String badgeText;
  final Color badgeColor;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onInfoTap;
  final VoidCallback? onDeleteTap;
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
              ? colors.onSurface.withValues(alpha: isDark ? 0.34 : 0.20)
              : colors.outlineVariant.withValues(alpha: 0.28),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AgentLogoBadge(kind: kind, size: 34),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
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
                        if (metadata != null && metadata!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            metadata!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (selected) ...[
                    Icon(
                      Icons.check_rounded,
                      size: 19,
                      color: colors.onSurface,
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (onDeleteTap != null) ...[
                    _NeutralIconButton(
                      tooltip: 'Delete $title',
                      icon: LucideIcons.trash2,
                      size: 32,
                      iconSize: 14,
                      iconColor: colors.error,
                      onTap: onDeleteTap!,
                    ),
                    const SizedBox(width: 4),
                  ],
                  _NeutralIconButton(
                    tooltip: '$title guide',
                    icon: LucideIcons.info,
                    size: 32,
                    iconSize: 15,
                    onTap: onInfoTap,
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

class _NeutralPillButton extends StatelessWidget {
  const _NeutralPillButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.emphasized = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bg = emphasized
        ? colors.onSurface
        : colors.onSurface.withValues(alpha: 0.08);
    final fg = emphasized ? colors.surface : colors.onSurface;

    return Material(
      color: bg,
      shape: StadiumBorder(
        side: emphasized
            ? BorderSide.none
            : BorderSide(color: colors.outlineVariant.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NeutralIconButton extends StatelessWidget {
  const _NeutralIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.size = 34,
    this.iconSize = 15,
    this.iconColor,
    this.loading = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.onSurface.withValues(alpha: 0.07),
        shape: CircleBorder(
          side: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.25),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: loading ? null : onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: loading
                  ? SizedBox(
                      width: iconSize,
                      height: iconSize,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  : Icon(
                      icon,
                      size: iconSize,
                      color: iconColor ?? colors.onSurfaceVariant,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
