import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/connector_presets.dart';
import '../../../../services/folder_connector_service.dart';
import '../../../../services/mcp_client_service.dart';
import '../../../../services/network_policy_service.dart';
import '../providers/chat_provider.dart';
import '../providers/connector_provider.dart';
import 'connect_mcp_sheet.dart';
import 'program_mcp_sheet.dart';

/// Lists connected services and the ones that can be added. With [forChat],
/// each connected service has a switch for the open chat only. Completes with
/// true when something was connected.
Future<bool> showConnectorPickerSheet(
  BuildContext context, {
  bool forChat = false,
}) async {
  var connected = false;
  await showGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    density: GlassDensity.regular,
    builder: (_) => ConnectorPickerSheet(
      forChat: forChat,
      onConnected: () => connected = true,
    ),
  );
  return connected;
}

class ConnectorPickerSheet extends ConsumerStatefulWidget {
  const ConnectorPickerSheet({
    super.key,
    required this.forChat,
    required this.onConnected,
  });

  final bool forChat;
  final VoidCallback onConnected;

  @override
  ConsumerState<ConnectorPickerSheet> createState() =>
      _ConnectorPickerSheetState();
}

class _ConnectorPickerSheetState extends ConsumerState<ConnectorPickerSheet> {
  String? _error;

  late final ConnectorController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(connectorControllerProvider.notifier);
    // A folder can be gone since the last look, or its SD card out.
    Future.microtask(() {
      if (mounted) ref.invalidate(connectedFoldersProvider);
    });
  }

  Future<void> _addFolder() async {
    HapticFeedback.selectionClick();
    setState(() => _error = null);
    try {
      if (await ref.read(connectedFoldersProvider.notifier).add()) {
        widget.onConnected();
      }
    } on StateError catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _removeFolder(ConnectedFolder folder) async {
    HapticFeedback.selectionClick();
    await ref.read(connectedFoldersProvider.notifier).remove(folder);
  }

  @override
  void dispose() {
    // Leaving the sheet ends a sign-in nobody is waiting for.
    _controller.cancel();
    super.dispose();
  }

  Future<void> _connect(McpToolServerConfig config) async {
    HapticFeedback.selectionClick();
    setState(() => _error = null);
    try {
      await _controller.connect(config);
      widget.onConnected();
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) setState(() => _error = connectorErrorText(error));
    }
  }

  Future<void> _add(ConnectorPreset preset) async {
    if (preset.auth != ConnectorAuth.token) return _connect(preset.toConfig());
    await _openForm(preset: preset);
  }

  Future<void> _openForm({ConnectorPreset? preset}) async {
    if (await showConnectMcpServerSheet(context, preset: preset)) {
      widget.onConnected();
    }
    if (mounted) setState(() => _error = null);
  }

  Future<void> _openProgramForm() async {
    if (await showProgramMcpSheet(context)) widget.onConnected();
    if (mounted) setState(() => _error = null);
  }

  void _setOn(String id, bool on) {
    HapticFeedback.selectionClick();
    ref.read(chatProvider.notifier).setConnectorOn(id, on);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final busyId = ref.watch(connectorControllerProvider);
    final offline = NetworkPolicyService().isStrictOfflineMode;
    final registry = ref.watch(mcpToolRegistryProvider);
    final folderService = ref.watch(folderConnectorServiceProvider);
    final folders = ref.watch(connectedFoldersProvider).value ?? const [];
    final servers = [
      for (final server in registry.listServers())
        if (server.enabled || !widget.forChat) server,
    ];
    final offHere = widget.forChat
        ? ref.watch(chatProvider.select((s) => s.offConnectors))
        : const <String>{};
    final taken = {for (final s in registry.listServers()) s.url.trim()};
    final presets = [
      for (final preset in ConnectorPreset.all)
        if (!taken.contains(preset.url)) preset,
    ];

    Widget waiting() => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.onSurface,
              ),
            ),
            AppIconButton(
              icon: AppIcons.closeRounded,
              tooltip: l10n.cancel,
              size: 18,
              color: colors.onSurfaceVariant,
              onPressed: _controller.cancel,
            ),
          ],
        );

    return LiquidGlassSheetBody(
      title: l10n.connectorsSheetTitle,
      children: [
        if (offline) ...[
          AppBanner(message: l10n.connectorsOffline),
          const SizedBox(height: 12),
        ],
        if (_error != null) ...[
          AppBanner(
            kind: AppBannerKind.error,
            message: _error!,
            liveRegion: true,
          ),
          const SizedBox(height: 12),
        ],
        ValueListenableBuilder(
          valueListenable: registry.signInNeeded,
          builder: (context, signInNeeded, _) => Column(
            children: [
              for (final server in servers)
                LiquidGlassSheetTile(
                  key: ValueKey('connector-${server.id}'),
                  title: server.name,
                  leading: BrandLogo(asset: ConnectorPreset.logoFor(server)),
                  iconTone: GlassIconTone.neutral,
                  badge: signInNeeded.contains(server.id)
                      ? null
                      : l10n.connectorToolCount(server.cachedTools.length),
                  badgeTone: GlassIconTone.neutral,
                  onTap: widget.forChat && !signInNeeded.contains(server.id)
                      ? () => _setOn(server.id, offHere.contains(server.id))
                      : null,
                  showChevron: false,
                  trailing: busyId == server.id
                      ? waiting()
                      : signInNeeded.contains(server.id)
                          ? PocketActionButton(
                              label: l10n.connectorSignIn,
                              height: 36,
                              onPressed:
                                  offline ? null : () => _connect(server),
                            )
                          : widget.forChat
                              ? LiquidGlassToggle(
                                  value: !offHere.contains(server.id),
                                  style:
                                      LiquidGlassToggleStyle.compact.copyWith(
                                    activeColor: colors.onSurface,
                                    thumbColor: colors.surface,
                                    glyphOnColor: colors.surface,
                                  ),
                                  semanticLabel: server.name,
                                  onChanged: (on) => _setOn(server.id, on),
                                )
                              : null,
                ),
            ],
          ),
        ),
        if (widget.forChat && folders.isNotEmpty)
          LiquidGlassSheetTile(
            key: const ValueKey('connector-folders'),
            title: l10n.connectorFolders,
            icon: LucideIcons.folder,
            iconTone: GlassIconTone.neutral,
            badge: '${folders.length}',
            onTap: () => _setOn(
              FolderConnectorService.chatId,
              offHere.contains(FolderConnectorService.chatId),
            ),
            badgeTone: GlassIconTone.neutral,
            showChevron: false,
            trailing: LiquidGlassToggle(
              value: !offHere.contains(FolderConnectorService.chatId),
              style: LiquidGlassToggleStyle.compact.copyWith(
                activeColor: colors.onSurface,
                thumbColor: colors.surface,
                glyphOnColor: colors.surface,
              ),
              semanticLabel: l10n.connectorFolders,
              onChanged: (on) => _setOn(FolderConnectorService.chatId, on),
            ),
          ),
        if (!widget.forChat)
          for (final folder in folders)
            LiquidGlassSheetTile(
              key: ValueKey('connector-folder-${folder.uri}'),
              title: folder.name,
              icon: LucideIcons.folder,
              iconTone: GlassIconTone.neutral,
              badge: folder.available ? null : l10n.connectorFolderMissing,
              badgeTone: GlassIconTone.neutral,
              showChevron: false,
              trailing: AppIconButton(
                icon: AppIcons.deleteOutlineRounded,
                tooltip: l10n.connectorFolderRemove,
                size: 20,
                color: colors.onSurfaceVariant,
                onPressed: () => _removeFolder(folder),
              ),
            ),
        if ((servers.isNotEmpty || folders.isNotEmpty) && presets.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
            child: Text(
              l10n.connectorsAdd,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        // Obsidian keeps its notes in a plain folder, so both open the same
        // picker.
        if (folderService.isSupported) ...[
          LiquidGlassSheetTile(
            key: const ValueKey('connector-add-obsidian'),
            title: 'Obsidian',
            leading: const BrandLogo(
              asset: 'assets/connector_logos/obsidian.svg',
            ),
            iconTone: GlassIconTone.neutral,
            onTap: _addFolder,
          ),
          LiquidGlassSheetTile(
            key: const ValueKey('connector-add-folder'),
            title: l10n.connectorFolderAdd,
            icon: LucideIcons.folderPlus,
            iconTone: GlassIconTone.neutral,
            onTap: _addFolder,
          ),
        ],
        for (final preset in presets)
          LiquidGlassSheetTile(
            key: ValueKey('connector-add-${preset.id}'),
            title: preset.name,
            leading: BrandLogo(asset: preset.logo),
            iconTone: GlassIconTone.neutral,
            showChevron: busyId != preset.id,
            trailing: busyId == preset.id ? waiting() : null,
            onTap: offline || busyId != null ? null : () => _add(preset),
          ),
        LiquidGlassSheetTile(
          key: const ValueKey('connector-add-other'),
          title: l10n.connectorOther,
          leading: const BrandLogo(asset: 'assets/search_logos/mcp.png'),
          iconTone: GlassIconTone.neutral,
          onTap: busyId != null ? null : _openForm,
        ),
        LiquidGlassSheetTile(
          key: const ValueKey('connector-add-program'),
          title: l10n.mcpProgramTitle,
          icon: LucideIcons.squareTerminal,
          iconTone: GlassIconTone.neutral,
          onTap: offline || busyId != null ? null : _openProgramForm,
        ),
      ],
    );
  }
}
