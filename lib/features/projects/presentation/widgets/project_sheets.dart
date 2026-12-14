import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/avatar/avatar_identity_service.dart';
import '../../../../core/avatar/pixel_orb_avatar.dart';
import '../../../../core/avatar/pixel_orb_engine.dart';
import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../chat/domain/models/chat_session.dart';
import '../../../chat/presentation/providers/chat_provider.dart';
import '../../../chat/presentation/providers/models_provider.dart';
import '../../domain/project.dart';

/// Opens a bottom sheet to create a new project or edit an existing one.
Future<Project?> showProjectEditorSheet(
  BuildContext context,
  WidgetRef ref, {
  Project? project,
}) {
  return showGlassSheet<Project>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => _ProjectEditorSheet(project: project),
  );
}

class _ProjectEditorSheet extends ConsumerStatefulWidget {
  final Project? project;

  const _ProjectEditorSheet({this.project});

  @override
  ConsumerState<_ProjectEditorSheet> createState() =>
      _ProjectEditorSheetState();
}

class _ProjectEditorSheetState extends ConsumerState<_ProjectEditorSheet> {
  late final TextEditingController _nameController;
  late String _avatarSeed;
  String? _personaId;
  String? _modelId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.project;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _nameController.addListener(_onTyped);
    _personaId = existing?.personaId;
    _modelId = existing?.modelId;
    final storage = ref.read(storageServiceProvider);
    final existingSeeds = storage
        .getProjects(includeArchived: true)
        .where((p) => p.id != existing?.id)
        .map((p) => p.avatarSeed);
    _avatarSeed = existing?.avatarSeed ??
        const AvatarIdentityService().mintSeed(existingSeeds: existingSeeds);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _onTyped() => setState(() {});

  /// The app's picker sheet, with a "no default" entry on top.
  Future<void> _pick(
    String title,
    List<(String, String)> choices,
    String? selected,
    ValueChanged<String?> onPicked,
  ) async {
    FocusScope.of(context).unfocus();
    final none = AppLocalizations.of(context).projectNoDefault;
    final picked = await PocketGlassPickerSheet.show<(String?,)>(
      context: context,
      title: title,
      selectedValue: (selected,),
      items: [
        PocketPickerItem(value: (null,), title: none),
        for (final (value, label) in choices)
          PocketPickerItem(value: (value,), title: label),
      ],
    );
    if (picked != null && mounted) setState(() => onPicked(picked.$1));
  }

  void _rerollAvatar() {
    HapticFeedback.selectionClick();
    final storage = ref.read(storageServiceProvider);
    final existingSeeds =
        storage.getProjects(includeArchived: true).map((p) => p.avatarSeed);
    setState(() {
      _avatarSeed = const AvatarIdentityService().reroll(
        current: _avatarSeed,
        existingSeeds: existingSeeds,
      );
    });
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _saving) return;
    HapticFeedback.lightImpact();
    setState(() => _saving = true);
    try {
      final service = ref.read(projectServiceProvider);
      final existing = widget.project;
      final saved = existing == null
          ? await service.createProject(
              name: name,
              personaId: _personaId,
              modelId: _modelId,
              avatarSeed: _avatarSeed,
            )
          : await service.updateProject(
              existing.copyWith(
                name: name,
                personaId: _personaId,
                modelId: _modelId,
                avatarSeed: _avatarSeed,
              ),
            );
      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final storage = ref.watch(storageServiceProvider);
    final personas = storage.getPersonas();
    final modelsAsync = ref.watch(unifiedModelsProvider);
    final isEdit = widget.project != null;

    final validPersonaId =
        personas.any((p) => p.id == _personaId) ? _personaId : null;

    final models = modelsAsync.asData?.value ?? const [];
    final personaName = personas
            .where((p) => p.id == validPersonaId)
            .map((p) => p.name)
            .firstOrNull ??
        l10n.projectNoDefault;
    final modelName =
        models.where((m) => m.id == _modelId).map((m) => m.name).firstOrNull ??
            l10n.projectNoDefault;

    // The sheet frame already lifts this above the keyboard.
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isEdit ? l10n.projectEdit : l10n.projectNew,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                AppIconButton(
                  icon: AppIcons.closeRounded,
                  tooltip: l10n.cancel,
                  size: 20,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                RepaintBoundary(
                  child: PixelOrbAvatar(
                    seed: _avatarSeed,
                    fallbackKey: widget.project?.id ?? 'new-project',
                    size: 52,
                    motion: PixelOrbMotion.calm,
                    ringColor: PixelOrbEngine.accentColor(_avatarSeed),
                    ringWidth: 2,
                  ),
                ),
                const SizedBox(width: 8),
                AppIconButton(
                  icon: AppIcons.refreshRounded,
                  tooltip: l10n.projectRerollAvatar,
                  size: 20,
                  onPressed: _rerollAvatar,
                ),
              ],
            ),
            const SizedBox(height: 14),
            PocketMinimalField(
              label: l10n.projectNameLabel,
              controller: _nameController,
              autofocus: !isEdit,
              maxLines: 1,
            ),
            const SizedBox(height: 14),
            PocketGlassSelectRow(
              label: l10n.projectPersonaLabel,
              value: personaName,
              onTap: () => _pick(
                l10n.projectPersonaLabel,
                [for (final p in personas) (p.id, p.name)],
                validPersonaId,
                (id) => _personaId = id,
              ),
            ),
            const SizedBox(height: 14),
            PocketGlassSelectRow(
              label: l10n.projectModelLabel,
              value: modelName,
              onTap: () => _pick(
                l10n.projectModelLabel,
                [for (final m in models) (m.id, m.name)],
                _modelId,
                (id) => _modelId = id,
              ),
            ),
            const SizedBox(height: 18),
            PocketActionButton(
              label: isEdit ? l10n.projectSave : l10n.projectCreate,
              loading: _saving,
              height: 48,
              onPressed: _nameController.text.trim().isEmpty ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows a sheet to move a saved [session] (or an unsaved current chat when
/// [session] is null) into any project or unassign it.
Future<void> showMoveToProjectSheet(
  BuildContext context,
  WidgetRef ref, {
  ChatSession? session,
}) async {
  await showGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => _MoveToProjectSheet(session: session),
  );
}

class _MoveToProjectSheet extends ConsumerWidget {
  final ChatSession? session;

  const _MoveToProjectSheet({required this.session});

  Future<void> _select(
    BuildContext context,
    WidgetRef ref,
    String? projectId,
  ) async {
    HapticFeedback.selectionClick();
    final targetSession = session;
    if (targetSession != null) {
      await ref
          .read(chatProvider.notifier)
          .moveSessionToProject(targetSession, projectId);
    } else {
      ref.read(chatProvider.notifier).setCurrentChatProject(projectId);
    }
    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final storage = ref.watch(storageServiceProvider);
    final currentProjectId =
        session?.projectId ?? ref.watch(chatProvider).currentProjectId;

    return SafeArea(
      child: ListenableBuilder(
        listenable: storage.projectsBoxListenable,
        builder: (context, _) {
          final projects = storage.getProjects();
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.projectMoveChat,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.projectNew,
                        onPressed: () async {
                          final created = await showProjectEditorSheet(
                            context,
                            ref,
                          );
                          if (created != null && context.mounted) {
                            await _select(context, ref, created.id);
                          }
                        },
                        icon: const Icon(LucideIcons.plus, size: 20),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      GlassPanel(
                        radius: 22,
                        density: GlassDensity.thin,
                        child: ListTile(
                          leading: LiquidGlassIconBadge(
                            icon: LucideIcons.folderMinus,
                            size: 36,
                          ),
                          title: Text(
                            l10n.projectNoneOption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: currentProjectId == null
                              ? Icon(
                                  LucideIcons.check,
                                  size: 18,
                                  color: colors.onSurface,
                                )
                              : null,
                          onTap: () => _select(context, ref, null),
                        ),
                      ),
                      for (final project in projects) ...[
                        const SizedBox(height: 8),
                        GlassPanel(
                          radius: 22,
                          density: GlassDensity.thin,
                          child: ListTile(
                            leading: RepaintBoundary(
                              child: PixelOrbAvatar(
                                seed: project.avatarSeed,
                                fallbackKey: project.id,
                                size: 36,
                                motion: PixelOrbMotion.staticFrame,
                                pulseOnTap: false,
                              ),
                            ),
                            title: Text(
                              project.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: currentProjectId == project.id
                                ? Icon(
                                    LucideIcons.check,
                                    size: 18,
                                    color: colors.onSurface,
                                  )
                                : null,
                            onTap: () => _select(context, ref, project.id),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Asks whether to keep or delete chats and files when deleting a project.
/// Defaults to keeping both (unassigned).
Future<({bool deleteChats, bool deleteFiles})?> showDeleteProjectDialog(
  BuildContext context,
  Project project,
) {
  return showGlassDialog<({bool deleteChats, bool deleteFiles})>(
    context: context,
    builder: (dialogCtx) => _DeleteProjectDialog(project: project),
  );
}

class _DeleteProjectDialog extends StatefulWidget {
  final Project project;

  const _DeleteProjectDialog({required this.project});

  @override
  State<_DeleteProjectDialog> createState() => _DeleteProjectDialogState();
}

class _DeleteProjectDialogState extends State<_DeleteProjectDialog> {
  bool _deleteChats = false;
  bool _deleteFiles = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final toggleStyle = LiquidGlassToggleStyle.compact.copyWith(
      activeColor: colors.onSurface,
      thumbColor: colors.surface,
      glyphOnColor: colors.surface,
    );

    return GlassDialog.alert(
      title: Text(l10n.projectDeleteTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LiquidGlassToggleListTile(
            title: Text(l10n.projectDeleteChats),
            value: _deleteChats,
            style: toggleStyle,
            onChanged: (value) => setState(() => _deleteChats = value),
          ),
          const SizedBox(height: 6),
          LiquidGlassToggleListTile(
            title: Text(l10n.projectDeleteFiles),
            value: _deleteFiles,
            style: toggleStyle,
            onChanged: (value) => setState(() => _deleteFiles = value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
            shape: const StadiumBorder(),
          ),
          onPressed: () => Navigator.of(context).pop(
            (deleteChats: _deleteChats, deleteFiles: _deleteFiles),
          ),
          child: Text(l10n.projectDelete),
        ),
      ],
    );
  }
}
