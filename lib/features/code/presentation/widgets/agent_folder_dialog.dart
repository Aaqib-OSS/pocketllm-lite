import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/pocket_controls.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/code_models.dart';
import '../../providers/code_providers.dart';

/// Asks for the folder the [kind] agent works in and saves it as its default.
/// Empty means the device's own workspace. True when it was changed.
Future<bool> editAgentFolder(
  BuildContext context,
  WidgetRef ref,
  CodeEngineKind kind,
  String currentFolder,
) async {
  final l10n = AppLocalizations.of(context);
  final ctrl = TextEditingController(text: currentFolder);
  try {
    final result = await showGlassDialog<String>(
      context: context,
      builder: (dialogCtx) => GlassDialog.alert(
        title: Text(l10n.settingsProvidersAgentFolderTitle(kind.displayName)),
        content: TextField(
          controller: ctrl,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(fontFamily: 'CascadiaMono', fontSize: 13),
          decoration: InputDecoration(
            labelText: l10n.settingsProvidersWorkingFolderLabel,
            hintText: '~/workspace',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
        ),
        actions: [
          PocketActionButton(
            label: l10n.cancel,
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(dialogCtx),
          ),
          PocketActionButton(
            label: l10n.projectSave,
            onPressed: () => Navigator.pop(dialogCtx, ctrl.text.trim()),
          ),
        ],
      ),
    );
    if (result == null || result == currentFolder || !context.mounted) {
      return false;
    }
    await ref.read(agentDefaultsProvider.notifier).updateDefaults(
          kind,
          (cur) => result.isEmpty
              ? cur.copyWith(clearWorkingFolder: true)
              : cur.copyWith(workingFolder: result),
        );
    return true;
  } finally {
    ctrl.dispose();
  }
}
