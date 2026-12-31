import '../../../../design_system/design_system.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../core/providers.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/backup_migration_service.dart';
import '../../../../services/rag_service.dart';

enum ExportFormat { json, csv, markdown, pdf }

class ExportDialog extends ConsumerStatefulWidget {
  final Set<String>? selectedChatIds;

  const ExportDialog({super.key, this.selectedChatIds});

  @override
  ConsumerState<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends ConsumerState<ExportDialog> {
  bool _includeChats = true;
  bool _includePrompts = true;
  bool _includeSettings = true;
  ExportFormat _selectedFormat = ExportFormat.json;
  bool _isLoading = false;
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.selectedChatIds != null) {
      _includeChats = true;
      _includePrompts = false;
      _includeSettings = false;
    }
  }

  Future<void> _handleExport() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _isLoading = true);

    try {
      final storage = ref.read(storageServiceProvider);
      final directory = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;

      File file;
      String subject;

      if (_selectedFormat == ExportFormat.json) {
        final password = _passwordController.text;
        if (password.length < 8 ||
            password != _confirmPasswordController.text) {
          throw BackupDecryptError(l10n.settingsExportPasswordError);
        }
        final data = storage.exportBackupData(
          chatIds: widget.selectedChatIds?.toList(),
        );
        if (!_includeChats) data['chats'] = <dynamic>[];
        if (!_includePrompts) data['prompts'] = <dynamic>[];
        if (!_includeSettings) data['settings'] = <String, dynamic>{};
        final documentIndex =
            await ref.read(vectorStoreServiceProvider).exportArchive();
        final encrypted = await BackupMigrationService().createEncryptedBackup(
          password: password,
          settings:
              Map<String, dynamic>.from(data['settings'] as Map? ?? const {}),
          chats: List<dynamic>.from(data['chats'] as List? ?? const []),
          memories: List<dynamic>.from(
            data['memories'] as List? ?? const [],
          ),
          personas: List<dynamic>.from(
            data['personas'] as List? ?? const [],
          ),
          prompts: List<dynamic>.from(data['prompts'] as List? ?? const []),
          skills: List<dynamic>.from(data['skills'] as List? ?? const []),
          projects: List<dynamic>.from(data['projects'] as List? ?? const []),
          automations: List<dynamic>.from(
            data['automations'] as List? ?? const [],
          ),
          lorebooks: List<dynamic>.from(
            data['lorebooks'] as List? ?? const [],
          ),
          transcripts: List<dynamic>.from(
            data['transcripts'] as List? ?? const [],
          ),
          documentIndex: documentIndex,
        );
        file = File('${directory.path}/blorple_backup_$timestamp.pllm');
        await file.writeAsString(encrypted, flush: true);
        subject = 'blorple_backup_$timestamp.pllm';
      } else if (_selectedFormat == ExportFormat.csv) {
        // CSV Export (Summary)
        final csvString = storage.exportToCsv(
          chatIds: widget.selectedChatIds?.toList(),
        );
        file = File('${directory.path}/blorple_chats_$timestamp.csv');
        await file.writeAsString(csvString);
        subject = 'blorple_chats_$timestamp.csv';
      } else if (_selectedFormat == ExportFormat.markdown) {
        // Markdown Export (Readable)
        final mdString = storage.exportToMarkdown(
          chatIds: widget.selectedChatIds?.toList(),
        );
        file = File('${directory.path}/blorple_chats_$timestamp.md');
        await file.writeAsString(mdString);
        subject = 'blorple_chats_$timestamp.md';
      } else {
        // PDF Export
        final pdfBytes = await storage.exportToPdf(
          chatIds: widget.selectedChatIds?.toList(),
        );
        file = File('${directory.path}/blorple_chats_$timestamp.pdf');
        await file.writeAsBytes(pdfBytes);
        subject = 'blorple_chats_$timestamp.pdf';
      }

      // Share file
      if (mounted) {
        final box = context.findRenderObject() as RenderBox?;

        // ignore: deprecated_member_use
        await Share.shareXFiles(
          [XFile(file.path)],
          text: l10n.settingsExportShareText,
          subject: subject,
          sharePositionOrigin: box!.localToGlobal(Offset.zero) & box.size,
        );

        if (mounted) {
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.settingsExportFailed('$e')),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isJson = _selectedFormat == ExportFormat.json;

    return GlassDialog.alert(
      title: Text(
        widget.selectedChatIds != null
            ? l10n.settingsExportSelectedTitle
            : l10n.settingsExportData,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.selectedChatIds != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  l10n.settingsExportingChatsCount(
                    widget.selectedChatIds!.length,
                  ),
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            PocketGlassSelectRow(
              label: l10n.settingsExportFormatLabel,
              value: _formatLabel(_selectedFormat, l10n),
              onTap: () async {
                final picked = await PocketGlassPickerSheet.show<ExportFormat>(
                  context: context,
                  title: l10n.settingsExportFormatLabel,
                  selectedValue: _selectedFormat,
                  items: [
                    for (final format in ExportFormat.values)
                      PocketPickerItem(
                        value: format,
                        title: _formatLabel(format, l10n),
                      ),
                  ],
                );
                if (picked != null && mounted) {
                  setState(() => _selectedFormat = picked);
                }
              },
            ),
            const SizedBox(height: 16),
            if (isJson) ...[
              Text(
                l10n.settingsExportContentHeader,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              CheckboxListTile(
                title: Text(l10n.settingsExportChats),
                value: _includeChats,
                onChanged: widget.selectedChatIds != null
                    ? null
                    : (val) {
                        if (val != null) setState(() => _includeChats = val);
                      },
                contentPadding: EdgeInsets.zero,
              ),
              if (widget.selectedChatIds == null) ...[
                CheckboxListTile(
                  title: Text(l10n.settingsExportPrompts),
                  value: _includePrompts,
                  onChanged: (val) {
                    if (val != null) setState(() => _includePrompts = val);
                  },
                  contentPadding: EdgeInsets.zero,
                ),
                CheckboxListTile(
                  title: Text(l10n.settingsExportSettings),
                  value: _includeSettings,
                  onChanged: (val) {
                    if (val != null) setState(() => _includeSettings = val);
                  },
                  contentPadding: EdgeInsets.zero,
                ),
              ],
              if (!_includeChats && !_includePrompts && !_includeSettings)
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    l10n.settingsExportSelectOneError,
                    style: TextStyle(
                      color: theme.colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.settingsExportBackupPassword,
                  helperText: l10n.settingsExportPasswordHelper,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.settingsExportConfirmPassword,
                ),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(
                    alpha: 0.3,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    AppIcon(
                      AppIcons.infoOutline,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _selectedFormat == ExportFormat.csv
                            ? l10n.settingsExportCsvInfo
                            : l10n.settingsExportReadableInfo,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: (_isLoading ||
                  (isJson &&
                      !_includeChats &&
                      !_includePrompts &&
                      !_includeSettings))
              ? null
              : _handleExport,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.settingsExportButton),
        ),
      ],
    );
  }

  static String _formatLabel(ExportFormat format, AppLocalizations l10n) {
    switch (format) {
      case ExportFormat.json:
        return l10n.settingsFormatEncryptedBackup;
      case ExportFormat.csv:
        return l10n.settingsFormatCsv;
      case ExportFormat.markdown:
        return l10n.settingsFormatMarkdown;
      case ExportFormat.pdf:
        return l10n.settingsFormatPdf;
    }
  }
}
