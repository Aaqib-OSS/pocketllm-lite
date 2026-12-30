import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/avatar/pixel_orb_avatar.dart';
import '../../../../core/avatar/pixel_orb_engine.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/connector_presets.dart';
import '../../../../services/tool_permission_store.dart';
import '../../../projects/domain/project.dart';
import '../../../projects/presentation/widgets/project_sheets.dart';
import '../providers/chat_provider.dart';

/// Shows whether tools ask before they run in this chat, and changes it in a
/// menu. Only there while the chat uses tools.
class ComposerApprovalPill extends ConsumerWidget {
  const ComposerApprovalPill({super.key, this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(chatProvider.select((s) => s.useTools))) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(chatProvider.select((s) => s.approvalMode));
    final store = ref.watch(toolPermissionStoreProvider);
    return ListenableBuilder(
      listenable: ref.watch(storageServiceProvider).settingsListenable(const [
        ToolPermissionStore.settingKey,
        AppConstants.toolConfigKey,
        AppConstants.appConnectorCapsKey,
      ]),
      builder: (context, _) {
        // Without own rules in Settings, "saved" is the same as "ask".
        final custom = store.skipsSomeApprovals;
        final current = custom || mode == ToolApprovalMode.never
            ? mode
            : ToolApprovalMode.ask;
        String label(ToolApprovalMode mode) => switch (mode) {
              ToolApprovalMode.ask => l10n.composerRequestApproval,
              ToolApprovalMode.saved => l10n.composerCustomApproval,
              ToolApprovalMode.never => l10n.composerRunWithoutAsking,
            };
        return ComposerPill(
          icon: _icon(current),
          label: label(current),
          tooltip: l10n.composerApprovalTooltip,
          showChevron: true,
          onTap: !enabled
              ? null
              : () async {
                  final picked = await showGlassMenuFor<ToolApprovalMode>(
                    context,
                    items: [
                      for (final mode in [
                        ToolApprovalMode.ask,
                        if (custom) ToolApprovalMode.saved,
                        ToolApprovalMode.never,
                      ])
                        GlassMenuItem(
                          value: mode,
                          label: label(mode),
                          icon: _icon(mode),
                          selected: mode == current,
                        ),
                    ],
                  );
                  if (picked == null || picked == current) return;
                  if (!context.mounted) return;
                  if (picked == ToolApprovalMode.never &&
                      !await showGlassConfirmDialog(
                        context: context,
                        icon: _icon(picked),
                        title: l10n.composerRunWithoutAskingTitle,
                        message: l10n.composerRunWithoutAskingBody,
                        confirmLabel: l10n.composerRunWithoutAskingAllow,
                        cancelLabel: l10n.cancel,
                      )) {
                    return;
                  }
                  if (!context.mounted) return;
                  ref.read(chatProvider.notifier).setApprovalMode(picked);
                },
        );
      },
    );
  }

  static IconData _icon(ToolApprovalMode mode) => switch (mode) {
        ToolApprovalMode.ask => LucideIcons.hand,
        ToolApprovalMode.saved => LucideIcons.slidersHorizontal,
        ToolApprovalMode.never => LucideIcons.zap,
      };
}

/// The project the open chat works in. Its menu lists the projects.
class ComposerProjectButton extends ConsumerWidget {
  const ComposerProjectButton({super.key, this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final storage = ref.watch(storageServiceProvider);
    final projectId = ref.watch(chatProvider.select((s) => s.currentProjectId));
    return ListenableBuilder(
      listenable: storage.projectsBoxListenable,
      builder: (context, _) {
        final project =
            projectId == null ? null : storage.getProject(projectId);
        return ComposerTrayButton(
          leading: project == null
              ? const ComposerFolderIcon()
              : _avatar(project, 20),
          label: project?.name ?? l10n.composerWorkInProject,
          onTap: enabled ? () => _pick(context, ref, project) : null,
        );
      },
    );
  }

  static Widget _avatar(Project project, double size) => RepaintBoundary(
        child: PixelOrbAvatar(
          seed: project.avatarSeed,
          fallbackKey: project.id,
          size: size,
          motion: PixelOrbMotion.staticFrame,
          pulseOnTap: false,
        ),
      );

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    Project? current,
  ) async {
    final l10n = AppLocalizations.of(context);
    const create = 'new', leave = 'none';
    final picked = await showGlassMenuFor<String>(
      context,
      items: [
        for (final project in ref.read(storageServiceProvider).getProjects())
          GlassMenuItem(
            value: 'project:${project.id}',
            label: project.name,
            leading: _avatar(project, 21),
            selected: project.id == current?.id,
          ),
        GlassMenuItem(
          value: create,
          label: l10n.projectNew,
          icon: LucideIcons.plus,
        ),
        if (current != null)
          GlassMenuItem(
            value: leave,
            label: l10n.projectNoneOption,
            icon: LucideIcons.folderMinus,
          ),
      ],
    );
    if (picked == null || !context.mounted) return;
    final String? projectId;
    if (picked == create) {
      final created = await showProjectEditorSheet(context, ref);
      if (created == null || !context.mounted) return;
      projectId = created.id;
    } else {
      projectId = picked == leave ? null : picked.substring('project:'.length);
    }
    await ref.read(chatProvider.notifier).workInProject(projectId);
  }
}

/// The row under the message box: the project this chat works in, and the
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
    final isTemporary = ref.watch(chatProvider.select((s) => s.isTemporary));
    final off = ref.watch(chatProvider.select((s) => s.offConnectors));
    final registry = ref.watch(mcpToolRegistryProvider);

    final narrow = MediaQuery.sizeOf(context).width < 400;

    return ListenableBuilder(
      listenable: ref
          .watch(storageServiceProvider)
          .settingsListenable(const [AppConstants.mcpToolServersKey]),
      builder: (context, _) {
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
            if (!isTemporary)
              Flexible(child: ComposerProjectButton(enabled: enabled))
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
}
