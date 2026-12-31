import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../core/providers.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/backup_migration_service.dart';
import '../../../../services/local_memory_service.dart';
import '../../../../services/rag_service.dart';
import '../../../chat/presentation/providers/models_provider.dart';

class ImportDialog extends ConsumerStatefulWidget {
  const ImportDialog({super.key});

  @override
  ConsumerState<ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends ConsumerState<ImportDialog> {
  bool _isLoading = false;
  Map<String, dynamic>? _previewData;
  int _chatsCount = 0;
  int _promptsCount = 0;
  int _settingsCount = 0;
  final _passwordController = TextEditingController();
  BackupArchivePayload? _encryptedPayload;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final l10n = AppLocalizations.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        // Android knows no type for .pllm and would grey those files out.
        type: FileType.any,
      );

      if (result != null && result.files.single.path != null) {
        setState(() => _isLoading = true);

        final file = File(result.files.single.path!);
        final content = await _readBackup(file);
        final envelope = content == null ? null : jsonDecode(content);
        if (content == null || envelope is! Map<String, dynamic>) {
          throw const FormatException();
        }
        final isEncrypted = envelope['format'] == 'pocketllm-backup';
        if (isEncrypted && _passwordController.text.length < 8) {
          throw BackupDecryptError(l10n.settingsImportPasswordFirst);
        }
        final payload = isEncrypted
            ? await BackupMigrationService().decryptBackup(
                encryptedJson: content,
                password: _passwordController.text,
              )
            : null;
        final data = payload?.toJson() ?? envelope;

        // Simple validation
        if (data['chats'] == null &&
            data['prompts'] == null &&
            data['settings'] == null) {
          throw const FormatException();
        }

        setState(() {
          _previewData = data;
          _encryptedPayload = payload;
          _chatsCount = (data['chats'] as List?)?.length ?? 0;
          _promptsCount = (data['prompts'] as List?)?.length ?? 0;
          _settingsCount = (data['settings'] as Map?)?.length ?? 0;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is FormatException
                  ? l10n.settingsImportInvalidFormat
                  : l10n.settingsImportReadError('$e'),
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  /// The text of a backup, or null for any other file. Every file can be
  /// picked, so a video or a model must not be read into memory first.
  Future<String?> _readBackup(File file) async {
    final start = await file.openRead(0, 64).expand((bytes) => bytes).toList();
    final text = utf8.decode(start, allowMalformed: true);
    if (!text.trimLeft().startsWith('{')) return null;
    return file.readAsString();
  }

  Future<void> _handleImport() async {
    if (_previewData == null) return;
    final l10n = AppLocalizations.of(context);

    setState(() => _isLoading = true);

    try {
      final storage = ref.read(storageServiceProvider);
      late final Map<String, int> result;
      final payload = _encryptedPayload;
      if (payload == null) {
        result = await storage.importData(_previewData!);
      } else {
        result = await storage.restoreBackupDataAtomically(
          payload.toJson(),
          afterStorageWrite: () => ref
              .read(vectorStoreServiceProvider)
              .restoreArchiveAtomically(payload.documentIndex),
        );
        await LocalMemoryService().init(storage);
        await ref
            .read(ragServiceProvider)
            .syncAllMemories(LocalMemoryService());
      }

      if (mounted) {
        // The backup may name another Ollama server.
        ref.invalidate(networkModelsProvider);
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.settingsImportSuccessSummary(
                result['chats'] ?? 0,
                result['prompts'] ?? 0,
                result['settings'] ?? 0,
                result['personas'] ?? 0,
                result['skills'] ?? 0,
                result['memories'] ?? 0,
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.settingsImportFailed('$e')),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return GlassDialog.alert(
      title: Text(l10n.settingsImportData),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_previewData == null) ...[
            Text(
              l10n.settingsImportDescription,
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.settingsImportOverwriteNote,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.settingsImportPasswordLabel,
              ),
            ),
          ] else ...[
            Text(
              l10n.settingsImportFileFound,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _buildStatRow(
              Icons.chat_bubble_outline,
              l10n.projectTabChats,
              _chatsCount,
            ),
            const SizedBox(height: 4),
            _buildStatRow(
              Icons.edit_note,
              l10n.settingsImportSystemPrompts,
              _promptsCount,
            ),
            const SizedBox(height: 4),
            _buildStatRow(Icons.settings, l10n.settings, _settingsCount),
            const SizedBox(height: 16),
            Text(
              l10n.settingsImportReadyQuestion,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ],
      ),
      actions: [
        PocketActionButton(
          label: l10n.cancel,
          variant: PocketButtonVariant.secondary,
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
        ),
        if (_previewData == null)
          PocketActionButton(
            label: l10n.settingsImportSelectFile,
            icon: Icons.folder_open,
            loading: _isLoading,
            onPressed: _isLoading ? null : _pickFile,
          )
        else
          PocketActionButton(
            label: l10n.settingsImportButton,
            icon: Icons.check,
            loading: _isLoading,
            onPressed: _isLoading ? null : _handleImport,
          ),
      ],
    );
  }

  Widget _buildStatRow(IconData icon, String label, int count) {
    return Row(
      children: [
        Icon(
          icon,
          size: 16,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Text('$label: '),
        Text('$count', style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }
}
