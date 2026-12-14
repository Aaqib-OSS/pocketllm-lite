import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/avatar/pixel_orb_avatar.dart';
import '../../../../core/avatar/pixel_orb_engine.dart';
import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/rag_service.dart';
import '../../../chat/domain/models/chat_session.dart';
import '../../../chat/presentation/providers/chat_provider.dart';
import '../../../rag/domain/document.dart';
import '../../../rag/providers/rag_provider.dart';
import '../../domain/project.dart';
import '../widgets/project_sheets.dart';

enum _ProjectTab { chats, files, memory }

class ProjectScreen extends ConsumerStatefulWidget {
  final String projectId;

  const ProjectScreen({super.key, required this.projectId});

  @override
  ConsumerState<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends ConsumerState<ProjectScreen> {
  _ProjectTab _tab = _ProjectTab.chats;
  final TextEditingController _memoryController = TextEditingController();
  String _loadedMemory = '';
  bool _memoryInitialized = false;
  bool _savingMemory = false;
  bool _ingestingFile = false;
  List<IngestedDocument> _projectDocs = const [];
  bool _loadingDocs = false;

  @override
  void initState() {
    super.initState();
    _syncMemoryFromStorage();
    _reloadDocs();
  }

  @override
  void didUpdateWidget(covariant ProjectScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectId != widget.projectId) {
      _memoryInitialized = false;
      _syncMemoryFromStorage();
      _reloadDocs();
    }
  }

  @override
  void dispose() {
    _memoryController.dispose();
    super.dispose();
  }

  void _syncMemoryFromStorage() {
    final project =
        ref.read(storageServiceProvider).getProject(widget.projectId);
    if (project == null) return;
    if (!_memoryInitialized) {
      _loadedMemory = project.memory;
      _memoryController.text = project.memory;
      _memoryInitialized = true;
    }
  }

  Future<void> _reloadDocs() async {
    setState(() => _loadingDocs = true);
    try {
      final docs = await ref
          .read(projectServiceProvider)
          .getDocumentsForProject(widget.projectId);
      if (mounted) {
        setState(() {
          _projectDocs = docs;
          _loadingDocs = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadingDocs = false);
      }
    }
  }

  void _startNewChat(Project project) {
    HapticFeedback.selectionClick();
    ref.read(chatProvider.notifier).newChat(projectId: project.id);
    context.go('/chat');
  }

  void _openChat(ChatSession session) {
    HapticFeedback.selectionClick();
    ref.read(chatProvider.notifier).loadSession(session);
    context.go('/chat');
  }

  Future<void> _editProject(Project project) async {
    await showProjectEditorSheet(context, ref, project: project);
  }

  Future<void> _deleteProject(Project project) async {
    final choice = await showDeleteProjectDialog(context, project);
    if (choice == null || !mounted) return;
    await ref.read(projectServiceProvider).deleteProject(
          project.id,
          deleteChats: choice.deleteChats,
          deleteFiles: choice.deleteFiles,
        );
    ref.read(chatProvider.notifier).handleProjectDeleted(
          project.id,
          deletedChats: choice.deleteChats,
        );
    ref.invalidate(ragDocumentsProvider);
    if (mounted) {
      context.canPop() ? context.pop() : context.go('/chat');
    }
  }

  Future<void> _addFile(Project project) async {
    if (_ingestingFile) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'txt', 'md', 'csv'],
    );
    final path = result?.files.single.path;
    if (path == null || !mounted) return;
    setState(() => _ingestingFile = true);
    try {
      await ref
          .read(projectServiceProvider)
          .ingestDocumentIntoProject(File(path), project.id);
      await _reloadDocs();
      ref.invalidate(ragDocumentsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$error'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _ingestingFile = false);
      }
    }
  }

  Future<void> _linkExistingFile(Project project) async {
    final allDocs =
        await ref.read(vectorStoreServiceProvider).getAllDocuments();
    final assignedIds = _projectDocs.map((d) => d.id).toSet();
    final candidates = allDocs
        .where((doc) => !assignedIds.contains(doc.id))
        .toList(growable: false);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.projectNoFiles),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final picked = await showGlassSheet<IngestedDocument>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final colors = theme.colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.projectAssignExistingFile,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: candidates.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final doc = candidates[index];
                      return GlassPanel(
                        radius: 20,
                        density: GlassDensity.thin,
                        child: ListTile(
                          leading: const LiquidGlassIconBadge(
                            icon: LucideIcons.fileText,
                            size: 36,
                          ),
                          title: Text(
                            doc.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Text(
                            _formatSize(doc.sizeBytes),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          onTap: () => Navigator.of(sheetCtx).pop(doc),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (picked == null || !mounted) return;
    await ref
        .read(projectServiceProvider)
        .assignDocumentToProject(picked.id, project.id);
    await _reloadDocs();
    ref.invalidate(ragDocumentsProvider);
  }

  Future<void> _saveMemory(Project project) async {
    if (_savingMemory) return;
    HapticFeedback.lightImpact();
    setState(() => _savingMemory = true);
    try {
      final text = _memoryController.text.trim();
      await ref.read(projectServiceProvider).updateMemory(project.id, text);
      if (mounted) {
        setState(() {
          _loadedMemory = text;
          _memoryController.text = text;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _savingMemory = false);
      }
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final storage = ref.watch(storageServiceProvider);
    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);

    return AnimatedBuilder(
      animation: Listenable.merge([
        storage.projectsBoxListenable,
        storage.chatBoxListenable,
      ]),
      builder: (context, _) {
        final project = storage.getProject(widget.projectId);
        if (project == null) {
          return Scaffold(
            extendBodyBehindAppBar: true,
            appBar: LiquidGlassDetachedAppBar(
              title: l10n.projectsTitle,
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/chat'),
            ),
            body: Padding(
              padding: EdgeInsets.only(top: topInset),
              child: M3EmptyState(
                icon: LucideIcons.folderX,
                title: l10n.projectsTitle,
              ),
            ),
          );
        }

        if (!_memoryInitialized) {
          _loadedMemory = project.memory;
          _memoryController.text = project.memory;
          _memoryInitialized = true;
        }

        final personaName = project.personaId == null
            ? null
            : storage
                .getPersonas()
                .where((p) => p.id == project.personaId)
                .map((p) => p.name)
                .firstOrNull;
        final projectChats =
            ref.read(projectServiceProvider).getChatsForProject(project.id);

        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: LiquidGlassDetachedAppBar(
            title: project.name,
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/chat'),
            groupActions: false,
            actions: [
              IconButton(
                tooltip: l10n.projectNewChat,
                icon: const Icon(LucideIcons.squarePen, size: 19),
                onPressed: () => _startNewChat(project),
              ),
              IconButton(
                tooltip: l10n.projectEdit,
                icon: const Icon(LucideIcons.slidersHorizontal, size: 19),
                onPressed: () => _editProject(project),
              ),
              IconButton(
                tooltip: l10n.projectDelete,
                icon: Icon(LucideIcons.trash2, size: 19, color: colors.error),
                onPressed: () => _deleteProject(project),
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
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            RepaintBoundary(
                              child: PixelOrbAvatar(
                                seed: project.avatarSeed,
                                fallbackKey: project.id,
                                size: 48,
                                motion: PixelOrbMotion.calm,
                                ringColor: PixelOrbEngine.accentColor(
                                  project.avatarSeed,
                                ),
                                ringWidth: 2,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    project.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: colors.onSurface,
                                    ),
                                  ),
                                  if (personaName != null ||
                                      project.modelId != null) ...[
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        if (personaName != null)
                                          _MetaPill(label: personaName),
                                        if (project.modelId != null)
                                          _MetaPill(label: project.modelId!),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => _startNewChat(project),
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.onSurface,
                            foregroundColor: colors.surface,
                            minimumSize: const Size.fromHeight(44),
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(LucideIcons.squarePen, size: 17),
                          label: Text(l10n.projectNewChat),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                PocketGlassSegmentedControl<_ProjectTab>(
                  selected: _tab,
                  height: 44,
                  options: [
                    PocketSegmentOption(
                      value: _ProjectTab.chats,
                      label: l10n.projectTabChats,
                    ),
                    PocketSegmentOption(
                      value: _ProjectTab.files,
                      label: l10n.projectTabFiles,
                    ),
                    PocketSegmentOption(
                      value: _ProjectTab.memory,
                      label: l10n.projectTabMemory,
                    ),
                  ],
                  onChanged: (next) {
                    setState(() => _tab = next);
                    if (next == _ProjectTab.files) {
                      _reloadDocs();
                    }
                  },
                ),
                const SizedBox(height: 16),
                if (_tab == _ProjectTab.chats)
                  _buildChatsTab(context, l10n, project, projectChats)
                else if (_tab == _ProjectTab.files)
                  _buildFilesTab(context, l10n, project)
                else
                  _buildMemoryTab(context, l10n, project),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChatsTab(
    BuildContext context,
    AppLocalizations l10n,
    Project project,
    List<ChatSession> chats,
  ) {
    final colors = Theme.of(context).colorScheme;
    if (chats.isEmpty) {
      return M3EmptyState(
        icon: LucideIcons.messageSquare,
        title: l10n.projectNoChats,
      );
    }

    return Column(
      children: [
        for (final session in chats) ...[
          GlassPanel(
            radius: 22,
            density: GlassDensity.thin,
            child: ListTile(
              leading: const LiquidGlassIconBadge(
                icon: LucideIcons.messageSquare,
                size: 36,
              ),
              title: Text(
                session.title.trim().isNotEmpty
                    ? session.title.trim()
                    : 'Untitled chat',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                tooltip: l10n.projectMoveChat,
                icon: Icon(
                  LucideIcons.folderInput,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
                onPressed: () =>
                    showMoveToProjectSheet(context, ref, session: session),
              ),
              onTap: () => _openChat(session),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildFilesTab(
    BuildContext context,
    AppLocalizations l10n,
    Project project,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final secondaryBg = isDark
        ? colors.onSurface.withValues(alpha: 0.14)
        : colors.surfaceBright;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _ingestingFile ? null : () => _addFile(project),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.onSurface,
                  foregroundColor: colors.surface,
                  minimumSize: const Size.fromHeight(44),
                  shape: const StadiumBorder(),
                ),
                icon: _ingestingFile
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.surface,
                        ),
                      )
                    : const Icon(LucideIcons.filePlus, size: 17),
                label: Text(l10n.projectAddFile),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed:
                    _ingestingFile ? null : () => _linkExistingFile(project),
                style: OutlinedButton.styleFrom(
                  backgroundColor: secondaryBg,
                  foregroundColor: colors.onSurface,
                  side: BorderSide(color: colors.outlineVariant),
                  minimumSize: const Size.fromHeight(44),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(LucideIcons.link2, size: 17),
                label: Text(l10n.projectAssignExistingFile),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_loadingDocs && _projectDocs.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_projectDocs.isEmpty)
          M3EmptyState(
            icon: LucideIcons.fileText,
            title: l10n.projectNoFiles,
          )
        else
          for (final doc in _projectDocs) ...[
            GlassPanel(
              radius: 22,
              density: GlassDensity.thin,
              child: ListTile(
                leading: const LiquidGlassIconBadge(
                  icon: LucideIcons.fileText,
                  size: 36,
                ),
                title: Text(
                  doc.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${_formatSize(doc.sizeBytes)} · ${doc.totalChunks}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                trailing: IconButton(
                  tooltip: l10n.projectRemoveFromProject,
                  icon: Icon(
                    LucideIcons.unlink,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  onPressed: () async {
                    await ref
                        .read(projectServiceProvider)
                        .deleteDocumentFromProject(
                          doc.id,
                          project.id,
                          deleteFile: false,
                        );
                    await _reloadDocs();
                    ref.invalidate(ragDocumentsProvider);
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  Widget _buildMemoryTab(
    BuildContext context,
    AppLocalizations l10n,
    Project project,
  ) {
    final colors = Theme.of(context).colorScheme;
    final hasChanges = _memoryController.text.trim() != _loadedMemory.trim();

    return GlassPanel(
      radius: 24,
      density: GlassDensity.regular,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _memoryController,
              minLines: 6,
              maxLines: 12,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: l10n.projectMemoryHint,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(color: colors.outlineVariant),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(
                    color: colors.primary.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: (!hasChanges || _savingMemory)
                  ? null
                  : () => _saveMemory(project),
              style: FilledButton.styleFrom(
                backgroundColor: colors.onSurface,
                foregroundColor: colors.surface,
                minimumSize: const Size.fromHeight(46),
                shape: const StadiumBorder(),
              ),
              child: Text(l10n.projectSave),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final String label;

  const _MetaPill({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall?.copyWith(
          color: colors.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
