import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/pocket_controls.dart';
import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/context_budget_manager.dart';
import '../../../../services/context_compactor.dart';
import '../../../../services/storage_rolling_summary_repository.dart';
import '../../domain/models/handoff_snapshot.dart';

/// Readable, editable hand-off snapshot of the current chat, shown inside the
/// context window sheet.
///
/// Renders nothing until the conversation has been compacted at least once.
/// Each row opens an editor; a saved edit is flagged so later compactions never
/// overwrite it.
class HandoffSnapshotCard extends ConsumerStatefulWidget {
  const HandoffSnapshotCard({
    super.key,
    required this.conversationId,
    required this.windowTokens,
  });

  final String conversationId;

  /// Active context window, used to size the injected block.
  final int windowTokens;

  @override
  ConsumerState<HandoffSnapshotCard> createState() =>
      _HandoffSnapshotCardState();
}

class _HandoffSnapshotCardState extends ConsumerState<HandoffSnapshotCard> {
  CompactionCheckpoint? _checkpoint;

  StorageRollingSummaryRepository get _repository =>
      StorageRollingSummaryRepository(ref.read(storageServiceProvider));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    CompactionCheckpoint? checkpoint;
    try {
      checkpoint = await _repository.loadCheckpoint(widget.conversationId);
    } catch (_) {
      checkpoint = null;
    }
    if (!mounted) return;
    setState(() => _checkpoint = checkpoint);
  }

  Future<void> _edit(HandoffField field, String title) async {
    final checkpoint = _checkpoint;
    if (checkpoint == null) return;
    HapticFeedback.selectionClick();
    final items = await showHandoffFieldEditor(
      context,
      title: title,
      field: field,
      initial: checkpoint.effectiveSnapshot.itemsOf(field),
    );
    if (items == null || !mounted) return;

    // Re-read so an edit never clobbers a compaction that finished meanwhile.
    final fresh = await _repository.loadCheckpoint(widget.conversationId);
    final base = fresh ?? checkpoint;
    final manager = ContextBudgetManager();
    final updated = base.applyUserEdit(
      field,
      items,
      maxTokens: HandoffSnapshot.tokenBudgetForWindow(widget.windowTokens),
      estimateTokens: (text) => manager.estimateTokens(text),
    );
    await _repository.saveCheckpoint(widget.conversationId, updated);
    if (!mounted) return;
    setState(() => _checkpoint = updated);
  }

  @override
  Widget build(BuildContext context) {
    final checkpoint = _checkpoint;
    if (checkpoint == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final snapshot = checkpoint.effectiveSnapshot;
    final rows = <(HandoffField, String)>[
      (HandoffField.goal, l10n.handoffGoal),
      (HandoffField.constraints, l10n.handoffConstraints),
      (HandoffField.decisions, l10n.handoffDecisions),
      (HandoffField.progress, l10n.handoffProgress),
      (HandoffField.openQuestions, l10n.handoffOpenQuestions),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: GlassPanel(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  l10n.handoffSnapshotTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final (field, title) in rows)
                LiquidGlassSheetTile(
                  key: ValueKey('handoff-row-${field.key}'),
                  title: title,
                  badge: _countLabel(snapshot, field),
                  onTap: () => _edit(field, title),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String? _countLabel(HandoffSnapshot snapshot, HandoffField field) {
    final count = snapshot.itemsOf(field).length;
    return count == 0 ? null : '$count';
  }
}

/// Opens the editor for one snapshot section. Lists take one entry per line;
/// the goal is a single line. Returns the new entries, or null if cancelled.
Future<List<String>?> showHandoffFieldEditor(
  BuildContext context, {
  required String title,
  required HandoffField field,
  required List<String> initial,
}) {
  return showGlassSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    density: GlassDensity.thick,
    builder: (_) => _HandoffFieldEditor(
      title: title,
      field: field,
      initial: initial,
    ),
  );
}

class _HandoffFieldEditor extends StatefulWidget {
  const _HandoffFieldEditor({
    required this.title,
    required this.field,
    required this.initial,
  });

  final String title;
  final HandoffField field;
  final List<String> initial;

  @override
  State<_HandoffFieldEditor> createState() => _HandoffFieldEditorState();
}

class _HandoffFieldEditorState extends State<_HandoffFieldEditor> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial.join('\n'));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final lines = _controller.text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
    Navigator.of(context).pop(lines);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isGoal = widget.field == HandoffField.goal;
    return LiquidGlassSheetBody(
      title: widget.title,
      footer: Row(
        children: [
          Expanded(
            child: LiquidGlassPrimaryButton(
              label: l10n.cancel,
              secondary: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: LiquidGlassPrimaryButton(
              label: l10n.handoffSave,
              onPressed: _save,
            ),
          ),
        ],
      ),
      children: [
        PocketMinimalField(
          label: widget.title,
          controller: _controller,
          minLines: isGoal ? 1 : 4,
          maxLines: isGoal ? 3 : 10,
        ),
      ],
    );
  }
}
