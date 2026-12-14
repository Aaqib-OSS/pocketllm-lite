import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/automation.dart';

/// Opens a bottom sheet to create or edit a scheduled automation.
Future<Automation?> showAutomationEditorSheet(
  BuildContext context,
  WidgetRef ref, {
  Automation? automation,
}) {
  return showGlassSheet<Automation>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => _AutomationEditorSheet(automation: automation),
  );
}

Future<bool> showDeleteAutomationDialog(
  BuildContext context,
  Automation automation,
) async {
  final l10n = AppLocalizations.of(context);
  final colors = Theme.of(context).colorScheme;
  final confirmed = await showGlassDialog<bool>(
    context: context,
    builder: (dialogCtx) => GlassDialog.alert(
      title: Text(l10n.automationDeleteTitle),
      content: Text(automation.name),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogCtx).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          onPressed: () => Navigator.of(dialogCtx).pop(true),
          child: Text(l10n.historyDelete),
        ),
      ],
    ),
  );
  return confirmed == true;
}

class _AutomationEditorSheet extends ConsumerStatefulWidget {
  final Automation? automation;

  const _AutomationEditorSheet({this.automation});

  @override
  ConsumerState<_AutomationEditorSheet> createState() =>
      _AutomationEditorSheetState();
}

class _AutomationEditorSheetState
    extends ConsumerState<_AutomationEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _urlController;
  late final TextEditingController _promptController;

  late String _personaId;
  String? _projectId;
  String? _sourceProjectId;
  String? _noteId;
  late AutomationSourceType _sourceType;
  late AutomationSchedulePreset _schedulePreset;
  late bool _wifiOnly;
  late bool _autoRunWhenOpen;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.automation;
    final storage = ref.read(storageServiceProvider);
    final personas = storage.getPersonas();
    final defaultPersonaId =
        personas.isNotEmpty ? personas.first.id : 'general_assistant';

    _nameController = TextEditingController(text: existing?.name ?? '');
    _urlController = TextEditingController(text: existing?.source.url ?? '');
    _promptController = TextEditingController(
      text: existing?.source.prompt ?? '',
    );
    _personaId = existing?.personaId ?? defaultPersonaId;
    _projectId = existing?.projectId;
    _sourceProjectId = existing?.source.projectId ?? existing?.projectId;
    _noteId = existing?.source.noteId;
    _sourceType = existing?.source.type ?? AutomationSourceType.url;
    _schedulePreset =
        existing?.schedule.preset ?? AutomationSchedulePreset.every6Hours;
    _wifiOnly = existing?.schedule.wifiOnly ?? false;
    _autoRunWhenOpen = existing?.schedule.autoRunWhenOpen ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _promptController.dispose();
    super.dispose();
  }

  bool get _canSubmit {
    if (_saving || _nameController.text.trim().isEmpty) return false;
    switch (_sourceType) {
      case AutomationSourceType.url:
      case AutomationSourceType.rssFeed:
        final uri = Uri.tryParse(_urlController.text.trim());
        return uri != null &&
            uri.hasScheme &&
            uri.host.isNotEmpty &&
            (uri.scheme == 'https' || uri.scheme == 'http');
      case AutomationSourceType.projectFiles:
        return (_sourceProjectId ?? _projectId)?.isNotEmpty == true;
      case AutomationSourceType.notes:
        return true;
    }
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    HapticFeedback.lightImpact();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final service = ref.read(automationServiceProvider);
      final prompt = _promptController.text.trim();
      final source = AutomationSource(
        type: _sourceType,
        url: _sourceType.usesNetwork ? _urlController.text.trim() : null,
        projectId: _sourceType == AutomationSourceType.projectFiles
            ? (_sourceProjectId ?? _projectId)
            : null,
        noteId: _sourceType == AutomationSourceType.notes ? _noteId : null,
        prompt: prompt.isNotEmpty ? prompt : null,
      );
      final schedule = AutomationSchedule(
        preset: _schedulePreset,
        wifiOnly: _sourceType.usesNetwork ? _wifiOnly : false,
        autoRunWhenOpen: _autoRunWhenOpen,
      );
      final targetProjectId = _sourceType == AutomationSourceType.projectFiles
          ? (_projectId ?? _sourceProjectId)
          : _projectId;

      final existing = widget.automation;
      final saved = existing == null
          ? await service.createAutomation(
              name: _nameController.text.trim(),
              personaId: _personaId,
              projectId: targetProjectId,
              source: source,
              schedule: schedule,
            )
          : await service.updateAutomation(
              existing.copyWith(
                name: _nameController.text.trim(),
                personaId: _personaId,
                projectId: targetProjectId,
                source: source,
                schedule: schedule,
              ),
            );
      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error
              .toString()
              .replaceFirst(RegExp(r'^Invalid argument.*?:\s*'), '');
        });
      }
    }
  }

  InputDecoration _pillDecoration(ColorScheme colors, String label) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(
          color: colors.primary.withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final storage = ref.watch(storageServiceProvider);
    final personas = storage.getPersonas();
    final projects = storage.getProjects();
    final notes = storage.getLocalNotes();
    final isEdit = widget.automation != null;

    final validPersonaId = personas.any((p) => p.id == _personaId)
        ? _personaId
        : (personas.isNotEmpty ? personas.first.id : null);
    final validProjectId =
        projects.any((p) => p.id == _projectId) ? _projectId : null;
    final validSourceProjectId =
        projects.any((p) => p.id == _sourceProjectId) ? _sourceProjectId : null;
    final validNoteId = notes.any((n) => n['id'] == _noteId) ? _noteId : null;

    final toggleStyle = LiquidGlassToggleStyle.compact.copyWith(
      activeColor: colors.onSurface,
      thumbColor: colors.surface,
      glyphOnColor: colors.surface,
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEdit ? l10n.automationEdit : l10n.automationNew,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.cancel,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                autofocus: !isEdit,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                decoration: _pillDecoration(colors, l10n.automationNameLabel),
              ),
              const SizedBox(height: 14),
              if (personas.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: validPersonaId,
                  isExpanded: true,
                  decoration: _pillDecoration(colors, l10n.projectPersonaLabel),
                  items: [
                    for (final persona in personas)
                      DropdownMenuItem<String>(
                        value: persona.id,
                        child: Text(
                          persona.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _personaId = value);
                  },
                ),
                const SizedBox(height: 14),
              ],
              Text(
                l10n.automationSourceLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in AutomationSourceType.values)
                    ChoiceChip(
                      label: Text(_sourceTypeLabel(l10n, type)),
                      selected: _sourceType == type,
                      showCheckmark: false,
                      selectedColor: colors.onSurface,
                      labelStyle: theme.textTheme.labelLarge?.copyWith(
                        color: _sourceType == type
                            ? colors.surface
                            : colors.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide(color: colors.outlineVariant),
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        setState(() => _sourceType = type);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (_sourceType.usesNetwork) ...[
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  onChanged: (_) => setState(() {}),
                  decoration: _pillDecoration(colors, l10n.automationUrlLabel),
                ),
                const SizedBox(height: 14),
              ] else if (_sourceType == AutomationSourceType.projectFiles) ...[
                DropdownButtonFormField<String?>(
                  initialValue: validSourceProjectId,
                  isExpanded: true,
                  decoration: _pillDecoration(colors, l10n.projectsTitle),
                  items: [
                    for (final project in projects)
                      DropdownMenuItem<String?>(
                        value: project.id,
                        child: Text(
                          project.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _sourceProjectId = value;
                      _projectId ??= value;
                    });
                  },
                ),
                const SizedBox(height: 14),
              ] else if (_sourceType == AutomationSourceType.notes) ...[
                DropdownButtonFormField<String?>(
                  initialValue: validNoteId,
                  isExpanded: true,
                  decoration: _pillDecoration(colors, l10n.automationNoteLabel),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(l10n.automationAllNotes),
                    ),
                    for (final note in notes)
                      DropdownMenuItem<String?>(
                        value: note['id'] as String?,
                        child: Text(
                          (note['title'] as String? ?? '').trim(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _noteId = value),
                ),
                const SizedBox(height: 14),
              ],
              if (projects.isNotEmpty &&
                  _sourceType != AutomationSourceType.projectFiles) ...[
                DropdownButtonFormField<String?>(
                  initialValue: validProjectId,
                  isExpanded: true,
                  decoration: _pillDecoration(colors, l10n.projectsTitle),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(l10n.projectNoneOption),
                    ),
                    for (final project in projects)
                      DropdownMenuItem<String?>(
                        value: project.id,
                        child: Text(
                          project.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _projectId = value),
                ),
                const SizedBox(height: 14),
              ],
              TextField(
                controller: _promptController,
                minLines: 1,
                maxLines: 3,
                decoration: _pillDecoration(colors, l10n.automationPromptLabel),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.automationScheduleLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              PocketGlassSegmentedControl<AutomationSchedulePreset>(
                selected: _schedulePreset,
                onChanged: (value) => setState(() => _schedulePreset = value),
                options: [
                  PocketSegmentOption(
                    value: AutomationSchedulePreset.hourly,
                    label: l10n.automationScheduleHourly,
                  ),
                  PocketSegmentOption(
                    value: AutomationSchedulePreset.every6Hours,
                    label: l10n.automationScheduleSixHours,
                  ),
                  PocketSegmentOption(
                    value: AutomationSchedulePreset.daily,
                    label: l10n.automationScheduleDaily,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_sourceType.usesNetwork)
                LiquidGlassToggleListTile(
                  value: _wifiOnly,
                  onChanged: (value) => setState(() => _wifiOnly = value),
                  title: Text(l10n.automationWifiOnly),
                  style: toggleStyle,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                ),
              LiquidGlassToggleListTile(
                value: _autoRunWhenOpen,
                onChanged: (value) => setState(() => _autoRunWhenOpen = value),
                title: Text(l10n.automationAutoRun),
                style: toggleStyle,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.error,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _canSubmit ? _submit : null,
                style: FilledButton.styleFrom(
                  backgroundColor: colors.onSurface,
                  foregroundColor: colors.surface,
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder(),
                ),
                child: _saving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.surface,
                        ),
                      )
                    : Text(isEdit ? l10n.projectSave : l10n.projectCreate),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _sourceTypeLabel(
    AppLocalizations l10n,
    AutomationSourceType type,
  ) {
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
}
