import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/connector_presets.dart';
import '../../../../services/folder_connector_service.dart';
import '../providers/chat_provider.dart';
import '../providers/connector_provider.dart';

/// Shows whether tools ask before they run in this chat, and opens the page
/// where that is set. With tools off, a tap turns them on.
class ComposerApprovalPill extends ConsumerWidget {
  const ComposerApprovalPill({super.key, this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final useTools = ref.watch(chatProvider.select((s) => s.useTools));
    final store = ref.watch(toolPermissionStoreProvider);
    return ListenableBuilder(
      listenable: ref.watch(storageServiceProvider).settingsBoxListenable,
      builder: (context, _) => ComposerPill(
        icon: useTools ? LucideIcons.hand : LucideIcons.wrench,
        label: !useTools
            ? l10n.composerToolsOff
            : store.skipsSomeApprovals
                ? l10n.composerCustomApproval
                : l10n.composerRequestApproval,
        tooltip: l10n.composerApprovalTooltip,
        onTap: !enabled
            ? null
            : () {
                HapticFeedback.selectionClick();
                if (useTools) {
                  context.push('/settings/tool-permissions');
                } else {
                  ref.read(chatProvider.notifier).toggleTools();
                }
              },
      ),
    );
  }
}

/// The row under the message box: the folder this chat works in, and the
/// connected apps.
class ComposerTray extends ConsumerWidget {
  const ComposerTray({
    super.key,
    required this.onConnectApps,
    this.enabled = true,
  });

  /// Opens the list of connectors for this chat.
  final VoidCallback onConnectApps;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final useTools = ref.watch(chatProvider.select((s) => s.useTools));
    final off = ref.watch(chatProvider.select((s) => s.offConnectors));
    final folders = ref.watch(connectedFoldersProvider).value ?? const [];
    final registry = ref.watch(mcpToolRegistryProvider);
    final store = ref.watch(toolPermissionStoreProvider);

    final narrow = MediaQuery.sizeOf(context).width < 400;

    return ListenableBuilder(
      listenable: ref.watch(storageServiceProvider).settingsBoxListenable,
      builder: (context, _) {
        final folderOn = folders.isNotEmpty &&
            useTools &&
            !off.contains(FolderConnectorService.chatId) &&
            FolderConnectorService.toolIds.any(store.isToolEnabled);
        final connected = {
          for (final server in registry.listServers())
            if (server.enabled && !off.contains(server.id))
              ConnectorPreset.logoFor(server),
        };
        final logos = connected.isNotEmpty
            ? connected
            : {for (final preset in ConnectorPreset.all) preset.logo};

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (ref.watch(folderConnectorServiceProvider).isSupported)
              Flexible(
                child: ComposerTrayButton(
                  leading: const ComposerFolderIcon(),
                  label: !folderOn
                      ? l10n.composerWorkInFolder
                      : folders.length == 1
                          ? folders.single.name
                          : '${l10n.connectorFolders} (${folders.length})',
                  onTap: !enabled
                      ? null
                      : folderOn
                          ? onConnectApps
                          : () => _useFolder(context, ref),
                ),
              )
            else
              const Spacer(),
            Flexible(
              child: ComposerTrayButton(
                label: l10n.composerConnectApps,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    for (final logo in logos.take(narrow ? 2 : 3))
                      BrandLogo(asset: logo, size: 20),
                  ],
                ),
                onTap: enabled ? onConnectApps : null,
              ),
            ),
          ],
        );
      },
    );
  }

  /// Picks a folder the first time. Later it switches the picked ones back on
  /// for this chat.
  Future<void> _useFolder(BuildContext context, WidgetRef ref) async {
    HapticFeedback.selectionClick();
    final messenger = ScaffoldMessenger.of(context);
    final folders = ref.read(connectedFoldersProvider.notifier);
    final chat = ref.read(chatProvider.notifier);
    try {
      if ((await ref.read(connectedFoldersProvider.future)).isEmpty) {
        if (!await folders.add()) return;
      } else {
        await folders.useTools(true);
      }
    } on StateError catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }
    if (!context.mounted) return;
    await chat.setConnectorOn(FolderConnectorService.chatId, true);
    if (context.mounted && !ref.read(chatProvider).useTools) {
      chat.toggleTools();
    }
  }
}
