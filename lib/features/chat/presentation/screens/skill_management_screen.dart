import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/avatar/inkfolk/inkfolk.dart';
import '../../../../core/providers.dart';
import '../../domain/models/skill.dart';
import '../dialogs/skill_pack_dialogs.dart';
import '../../../../services/network_gateway.dart';
import '../../../../services/network_policy_service.dart';
import '../../../../services/skill_markdown_parser.dart';

class SkillManagementScreen extends ConsumerStatefulWidget {
  const SkillManagementScreen({super.key});

  @override
  ConsumerState<SkillManagementScreen> createState() =>
      _SkillManagementScreenState();
}

class _SkillManagementScreenState extends ConsumerState<SkillManagementScreen> {
  bool _isImporting = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final storage = ref.watch(storageServiceProvider);

    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'Agent Skills',
        onBack: () => context.pop(),
        actions: [
          AppIconButton(
            icon: AppIcons.addRounded,
            tooltip: 'Create Skill',
            onPressed: () => _showSkillDialog(context, null),
          ),
          AppIconButton(
            icon: AppIcons.downloadRounded,
            tooltip: 'Install from GitHub',
            onPressed: () => _showGitHubInstallDialog(context),
          ),
          GlassMenuButton<String>(
            tooltip: 'Skill packs',
            icon: const AppIcon(AppIcons.moreVertRounded),
            onSelected: (value) {
              if (value == 'import') importSkillPack(context, ref);
              if (value == 'export') exportSkillPack(context, ref);
            },
            itemBuilder: (context) => const [
              GlassMenuItem(
                value: 'import',
                label: 'Import SKILL.md / ZIP / Pack',
                icon: Icons.download_rounded,
              ),
              GlassMenuItem(
                value: 'export',
                label: 'Export all skills',
                icon: Icons.upload_rounded,
              ),
            ],
          ),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: storage.skillsBoxListenable,
        builder: (context, box, child) {
          final skills = storage.getSkills();

          if (skills.isEmpty) {
            return Padding(
              padding: EdgeInsets.only(top: topInset),
              child: M3EmptyState(
                icon: Icons.extension_rounded,
                title: 'No Skills Installed',
                action: PocketActionButton(
                  label: 'Install from GitHub',
                  icon: AppIcons.downloadRounded.material,
                  variant: PocketButtonVariant.primary,
                  onPressed: () => _showGitHubInstallDialog(context),
                ),
              ),
            );
          }

          return ListView.builder(
            padding: EdgeInsets.fromLTRB(16.0, topInset + 16.0, 16.0, 16.0),
            itemCount: skills.length,
            itemBuilder: (context, index) {
              final skill = skills[index];

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlassPanel(
                  radius: 22,
                  density: GlassDensity.regular,
                  shadow: false,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        children: [
                          InkfolkAvatar(
                            seed: skill.id,
                            size: 48,
                            semanticLabel: '${skill.title} avatar',
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                context.push(
                                  '/settings/skills/details/${skill.id}',
                                );
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          skill.title,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colorScheme.onSurface
                                              .withValues(alpha: 0.08),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '/${skill.id}',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: colorScheme.onSurface,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 10,
                                            fontFamily: 'CascadiaMono',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    skill.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Icon(
                                        skill.githubUrl != null
                                            ? Icons.cloud_download_outlined
                                            : Icons.edit_note_outlined,
                                        size: 14,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        skill.githubUrl != null
                                            ? 'GitHub'
                                            : 'Manual',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            children: [
                              LiquidGlassToggle(
                                value: skill.isEnabled,
                                style: LiquidGlassToggleStyle.compact.copyWith(
                                  activeColor: colorScheme.onSurface,
                                  thumbColor: colorScheme.surface,
                                  glyphOnColor: colorScheme.surface,
                                ),
                                onChanged: (val) {
                                  HapticFeedback.selectionClick();
                                  final updated =
                                      skill.copyWith(isEnabled: val);
                                  storage.saveSkill(updated);
                                },
                              ),
                              Row(
                                children: [
                                  AppIconButton(
                                    icon: AppIcons.editOutlined,
                                    size: 20,
                                    tooltip: 'Edit Skill',
                                    onPressed: () =>
                                        _showSkillDialog(context, skill),
                                  ),
                                  AppIconButton(
                                    icon: AppIcons.deleteOutlineRounded,
                                    color: colorScheme.error,
                                    size: 20,
                                    tooltip: 'Delete Skill',
                                    onPressed: () async {
                                      final confirm =
                                          await showGlassDialog<bool>(
                                        context: context,
                                        builder: (ctx) => GlassDialog.alert(
                                          title: const Text('Delete Skill?'),
                                          content: Text(
                                            'Are you sure you want to delete "${skill.title}"?',
                                          ),
                                          actions: [
                                            PocketActionButton(
                                              label: 'Cancel',
                                              variant:
                                                  PocketButtonVariant.secondary,
                                              onPressed: () =>
                                                  Navigator.pop(ctx, false),
                                            ),
                                            PocketActionButton(
                                              label: 'Delete',
                                              variant:
                                                  PocketButtonVariant.danger,
                                              onPressed: () =>
                                                  Navigator.pop(ctx, true),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirm == true) {
                                        HapticFeedback.mediumImpact();
                                        storage.deleteSkill(skill.id);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showSkillDialog(BuildContext context, Skill? skill) {
    final isEdit = skill != null;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final idController = TextEditingController(text: skill?.id ?? '');
    final titleController = TextEditingController(text: skill?.title ?? '');
    final descController =
        TextEditingController(text: skill?.description ?? '');
    final bodyController = TextEditingController(text: skill?.body ?? '');

    showGlassSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              10,
              20,
              MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEdit ? 'Edit Skill' : 'Create Agent Skill',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Slug ID
                  TextField(
                    controller: idController,
                    enabled: !isEdit,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[a-z0-9\-]')),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Skill ID (Slug)',
                      hintText:
                          'e.g. webdesign (kebab-case, alphanumeric, dashes)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide(
                          color: colorScheme.onSurface.withValues(alpha: 0.3),
                          width: 2.0,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Title
                  TextField(
                    controller: titleController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Title',
                      hintText: 'e.g. Web Design Expert',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide(
                          color: colorScheme.onSurface.withValues(alpha: 0.3),
                          width: 2.0,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Description
                  TextField(
                    controller: descController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Short Description',
                      hintText:
                          'e.g. Design gorgeous Material 3 responsive layouts',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide(
                          color: colorScheme.onSurface.withValues(alpha: 0.3),
                          width: 2.0,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Instructions (Body)
                  TextField(
                    controller: bodyController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLines: 8,
                    minLines: 4,
                    decoration: InputDecoration(
                      labelText: 'Instructions (Body)',
                      hintText:
                          'Detailed prompt instructions the AI should follow...',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide(
                          color: colorScheme.onSurface.withValues(alpha: 0.3),
                          width: 2.0,
                        ),
                      ),
                      contentPadding: const EdgeInsets.all(20),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Save Action
                  SizedBox(
                    width: double.infinity,
                    child: PocketActionButton(
                      label: isEdit ? 'Save Changes' : 'Create Skill',
                      height: 52,
                      variant: PocketButtonVariant.primary,
                      onPressed: () {
                        final id = idController.text.trim();
                        final title = titleController.text.trim();
                        final desc = descController.text.trim();
                        final body = bodyController.text.trim();

                        if (id.isEmpty ||
                            title.isEmpty ||
                            desc.isEmpty ||
                            body.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please fill in all fields.'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          return;
                        }

                        // Validate Unique ID
                        final storage = ref.read(storageServiceProvider);
                        if (!isEdit) {
                          final exists =
                              storage.getSkills().any((s) => s.id == id);
                          if (exists) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'Skill ID already exists. Use a unique slug.'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                            return;
                          }
                        }

                        final newSkill = Skill(
                          id: id,
                          title: title,
                          description: desc,
                          body: body,
                          githubUrl: skill?.githubUrl,
                          isEnabled: skill?.isEnabled ?? true,
                        );

                        HapticFeedback.heavyImpact();
                        storage.saveSkill(newSkill);
                        Navigator.pop(sheetContext);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showGitHubInstallDialog(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final urlController = TextEditingController();

    showGlassDialog(
      context: context,
      barrierDismissible: !_isImporting,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setDialogState) => GlassDialog.alert(
          icon: AppIcon(
            AppIcons.cloudDownloadOutlined,
            color: colorScheme.onSurface,
          ),
          title: const Text('Install from GitHub'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Enter the GitHub repository URL, blob link, or raw SKILL.md URL to import instructions directly.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: urlController,
                enabled: !_isImporting,
                decoration: InputDecoration(
                  labelText: 'GitHub / Raw URL',
                  hintText:
                      'https://github.com/user/repo/blob/main/skills/SKILL.md',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
              if (_isImporting) ...[
                const SizedBox(height: 16),
                const Center(
                  child: CircularProgressIndicator(),
                ),
              ],
            ],
          ),
          actions: [
            PocketActionButton(
              label: 'Cancel',
              variant: PocketButtonVariant.secondary,
              onPressed:
                  _isImporting ? null : () => Navigator.pop(dialogContext),
            ),
            PocketActionButton(
              label: 'Fetch',
              variant: PocketButtonVariant.primary,
              loading: _isImporting,
              onPressed: _isImporting
                  ? null
                  : () async {
                      final url = urlController.text.trim();
                      if (url.isEmpty) return;

                      setDialogState(() => _isImporting = true);
                      final skill = await _fetchAndParseSkill(url);
                      setDialogState(() => _isImporting = false);

                      if (!context.mounted) return;
                      if (skill != null) {
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                        _showInstallPreview(context, skill);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text(
                                'Failed to fetch or parse SKILL.md. Check URL & network.'),
                            backgroundColor: colorScheme.error,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }

  Future<Skill?> _fetchAndParseSkill(String url) async {
    try {
      var fetchUrl = url.trim();

      // Autocomplete / convert standard GitHub blob/tree URLs to Raw URLs
      if (fetchUrl.contains('github.com')) {
        // Example: https://github.com/GoogleDeepMind/science-skills/blob/main/skills/alphafold_database_fetch_and_analyze/SKILL.md
        // raw: https://raw.githubusercontent.com/GoogleDeepMind/science-skills/main/skills/alphafold_database_fetch_and_analyze/SKILL.md
        fetchUrl =
            fetchUrl.replaceFirst('github.com', 'raw.githubusercontent.com');
        fetchUrl = fetchUrl.replaceFirst('/blob/', '/');
      }

      final response = await NetworkGateway().get(
        Uri.parse(fetchUrl),
        purpose: ConnectionPurpose.skillInstall,
        trigger: 'github_skill_install',
        infoSent: 'Skill URL; no chat or credential content',
      );
      if (response.statusCode != 200) return null;

      final existingIds =
          ref.read(storageServiceProvider).getSkills().map((s) => s.id).toSet();
      final parsed = SkillMarkdownParser.parseMarkdown(
        response.body,
        sourceUrl: url,
        existingIds: existingIds,
        startEnabled: false,
      );
      if (!parsed.isOk || parsed.skills.isEmpty) return null;
      return parsed.skills.first;
    } catch (e) {
      debugPrint('Error fetching/parsing skill: $e');
      return null;
    }
  }

  void _showInstallPreview(BuildContext context, Skill skill) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showGlassDialog(
      context: context,
      builder: (dialogContext) => GlassDialog.alert(
        title: const Text('Preview Skill Import'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  InkfolkAvatar(
                    seed: skill.id,
                    size: 44,
                    semanticLabel: '${skill.title} avatar',
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          skill.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '/${skill.id}',
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'CascadiaMono',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Description:',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                skill.description,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Text(
                'Instructions Snippet:',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  skill.body.length > 250
                      ? '${skill.body.substring(0, 250)}...'
                      : skill.body,
                  style: const TextStyle(
                      fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
        actions: [
          PocketActionButton(
            label: 'Cancel',
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(dialogContext),
          ),
          PocketActionButton(
            label: 'Install',
            variant: PocketButtonVariant.primary,
            onPressed: () {
              final storage = ref.read(storageServiceProvider);
              HapticFeedback.heavyImpact();
              storage.saveSkill(skill);
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content:
                      Text('Installed skill "${skill.title}" successfully!'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
