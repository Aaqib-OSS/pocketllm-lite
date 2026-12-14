import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    _nameController.addListener(_onTyped);
    _urlController.addListener(_onTyped);
  }

  void _onTyped() => setState(() {});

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

  /// The app's picker sheet, wrapped so "no choice" can be picked too.
  Future<void> _pick(
    String title,
    List<(String?, String)> choices,
    String? selected,
    ValueChanged<String?> onPicked,
  ) async {
    FocusScope.of(context).unfocus();
    final picked = await PocketGlassPickerSheet.show<(String?,)>(
      context: context,
      title: title,
      selectedValue: (selected,),
      items: [
        for (final (value, label) in choices)
          PocketPickerItem(value: (value,), title: label),
      ],
    );
    if (picked != null && mounted) setState(() => onPicked(picked.$1));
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

    final personaName = personas
            .where((p) => p.id == validPersonaId)
            .map((p) => p.name)
            .firstOrNull ??
        '';
    String projectName(String? id, String fallback) =>
        projects.where((p) => p.id == id).map((p) => p.name).firstOrNull ??
        fallback;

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
                    isEdit ? l10n.automationEdit : l10n.automationNew,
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
            PocketMinimalField(
              label: l10n.automationNameLabel,
              controller: _nameController,
              autofocus: !isEdit,
              maxLines: 1,
            ),
            const SizedBox(height: 14),
            if (personas.isNotEmpty) ...[
              PocketGlassSelectRow(
                label: l10n.projectPersonaLabel,
                value: personaName,
                onTap: () => _pick(
                  l10n.projectPersonaLabel,
                  [for (final p in personas) (p.id, p.name)],
                  validPersonaId,
                  (id) => _personaId = id ?? _personaId,
                ),
              ),
              const SizedBox(height: 14),
            ],
            PocketGlassSelectRow(
              label: l10n.automationSourceLabel,
              value: _sourceTypeLabel(l10n, _sourceType),
              onTap: () => _pick(
                l10n.automationSourceLabel,
                [
                  for (final t in AutomationSourceType.values)
                    (t.name, _sourceTypeLabel(l10n, t)),
                ],
                _sourceType.name,
                (name) => _sourceType =
                    AutomationSourceType.values.byName(name ?? 'url'),
              ),
            ),
            const SizedBox(height: 14),
            if (_sourceType.usesNetwork) ...[
              PocketMinimalField(
                label: l10n.automationUrlLabel,
                controller: _urlController,
                keyboardType: TextInputType.url,
                hintText: 'https://',
                maxLines: 1,
              ),
              const SizedBox(height: 14),
            ] else if (_sourceType == AutomationSourceType.projectFiles) ...[
              PocketGlassSelectRow(
                label: l10n.projectsTitle,
                value: projectName(validSourceProjectId, ''),
                onTap: () => _pick(
                  l10n.projectsTitle,
                  [for (final p in projects) (p.id, p.name)],
                  validSourceProjectId,
                  (id) {
                    _sourceProjectId = id;
                    _projectId ??= id;
                  },
                ),
              ),
              const SizedBox(height: 14),
            ] else if (_sourceType == AutomationSourceType.notes) ...[
              PocketGlassSelectRow(
                label: l10n.automationNoteLabel,
                value: notes
                        .where((n) => n['id'] == validNoteId)
                        .map((n) => (n['title'] as String? ?? '').trim())
                        .firstOrNull ??
                    l10n.automationAllNotes,
                onTap: () => _pick(
                  l10n.automationNoteLabel,
                  [
                    (null, l10n.automationAllNotes),
                    for (final n in notes)
                      (
                        n['id'] as String?,
                        (n['title'] as String? ?? '').trim()
                      ),
                  ],
                  validNoteId,
                  (id) => _noteId = id,
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (projects.isNotEmpty &&
                _sourceType != AutomationSourceType.projectFiles) ...[
              PocketGlassSelectRow(
                label: l10n.projectsTitle,
                value: projectName(validProjectId, l10n.projectNoneOption),
                onTap: () => _pick(
                  l10n.projectsTitle,
                  [
                    (null, l10n.projectNoneOption),
                    for (final p in projects) (p.id, p.name),
                  ],
                  validProjectId,
                  (id) => _projectId = id,
                ),
              ),
              const SizedBox(height: 14),
            ],
            PocketMinimalField(
              label: l10n.automationPromptLabel,
              controller: _promptController,
              maxLines: 3,
            ),
            const SizedBox(height: 14),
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
            const SizedBox(height: 8),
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
            const SizedBox(height: 12),
            PocketActionButton(
              label: isEdit ? l10n.projectSave : l10n.projectCreate,
              loading: _saving,
              height: 48,
              onPressed: _canSubmit ? _submit : null,
            ),
          ],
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
