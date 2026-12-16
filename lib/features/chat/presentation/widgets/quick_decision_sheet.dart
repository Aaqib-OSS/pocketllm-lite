import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/design_system/pocket_controls.dart';
import '../../../../design_system/design_system.dart';
import '../../../../models/local_model.dart';
import '../../../../providers/model_manager_provider.dart';
import '../../../../services/decision/quick_decision.dart';
import '../../../../services/decision/quick_decision_service.dart';
import '../providers/chat_provider.dart';
import '../providers/models_provider.dart';

/// Opens the Liquid Glass Quick Decision bottom sheet.
Future<void> showQuickDecisionSheet(BuildContext context) {
  return showGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    density: GlassDensity.thick,
    builder: (_) => const QuickDecisionSheet(),
  );
}

/// Interactive sheet for running a structured on-device/model quick decision.
class QuickDecisionSheet extends ConsumerStatefulWidget {
  const QuickDecisionSheet({super.key});

  @override
  ConsumerState<QuickDecisionSheet> createState() => _QuickDecisionSheetState();
}

class _QuickDecisionSheetState extends ConsumerState<QuickDecisionSheet> {
  final TextEditingController _questionController = TextEditingController();
  final List<TextEditingController> _optionControllers = [
    TextEditingController(),
    TextEditingController(),
  ];

  DecisionKind _kind = DecisionKind.yesNo;
  bool _deciding = false;
  DecisionResult? _result;
  String? _resultModelName;
  String? _error;

  @override
  void initState() {
    super.initState();
    _questionController.addListener(_onInputChanged);
    for (final controller in _optionControllers) {
      controller.addListener(_onInputChanged);
    }
  }

  @override
  void dispose() {
    _questionController
      ..removeListener(_onInputChanged)
      ..dispose();
    for (final controller in _optionControllers) {
      controller
        ..removeListener(_onInputChanged)
        ..dispose();
    }
    super.dispose();
  }

  void _onInputChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _addOption() {
    if (_optionControllers.length >= kMaxDecisionOptions || _deciding) return;
    HapticFeedback.selectionClick();
    final controller = TextEditingController()..addListener(_onInputChanged);
    setState(() {
      _optionControllers.add(controller);
    });
  }

  void _removeOption(int index) {
    if (_optionControllers.length <= kMinDecisionOptions || _deciding) return;
    HapticFeedback.selectionClick();
    final removed = _optionControllers.removeAt(index);
    removed
      ..removeListener(_onInputChanged)
      ..dispose();
    setState(() {});
  }

  ({String id, String name})? _resolveActiveModel({
    required String selectedModelId,
    required String? activeLoadedId,
    required Map<String, LocalModel> localModels,
    required List<UnifiedModel>? unifiedModels,
  }) {
    final trimmedSelected = selectedModelId.trim();

    if (unifiedModels != null) {
      if (trimmedSelected.isNotEmpty) {
        for (final model in unifiedModels) {
          if (model.id == trimmedSelected &&
              model.availabilityState != 'strict_offline') {
            return (id: model.id, name: model.name);
          }
        }
      }
      if (activeLoadedId != null && activeLoadedId.trim().isNotEmpty) {
        for (final model in unifiedModels) {
          if (model.id == activeLoadedId &&
              model.availabilityState != 'strict_offline') {
            return (id: model.id, name: model.name);
          }
        }
      }
    }

    if (trimmedSelected.isNotEmpty) {
      final local = localModels[trimmedSelected];
      if (local != null && local.status == DownloadStatus.downloaded) {
        return (id: local.id, name: local.name);
      }
    }
    if (activeLoadedId != null && activeLoadedId.trim().isNotEmpty) {
      final local = localModels[activeLoadedId];
      return (id: activeLoadedId, name: local?.name ?? activeLoadedId);
    }

    return null;
  }

  bool get _hasValidInput {
    if (_questionController.text.trim().isEmpty) return false;
    if (_kind == DecisionKind.pickOne) {
      final options = normalizeDecisionOptions(
        _optionControllers.map((c) => c.text),
      );
      return options.length >= kMinDecisionOptions &&
          options.length <= kMaxDecisionOptions;
    }
    return true;
  }

  Future<void> _decide(({String id, String name}) activeModel) async {
    if (_deciding || !_hasValidInput) return;
    HapticFeedback.mediumImpact();
    FocusScope.of(context).unfocus();

    setState(() {
      _deciding = true;
      _error = null;
      _result = null;
    });

    try {
      final options = _kind == DecisionKind.pickOne
          ? [for (final c in _optionControllers) c.text]
          : const <String>[];
      final result = await ref.read(quickDecisionServiceProvider).decide(
            modelId: activeModel.id,
            question: _questionController.text,
            kind: _kind,
            options: options,
          );
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() {
        _deciding = false;
        _result = result;
        _resultModelName = activeModel.name;
      });
    } on QuickDecisionException catch (error) {
      if (!mounted) return;
      setState(() {
        _deciding = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _deciding = false;
        _error = 'Decision request failed.';
      });
    }
  }

  InputDecoration _pillInputDecoration(
    BuildContext context, {
    required String hintText,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final borderRadius = BorderRadius.circular(28);

    return InputDecoration(
      hintText: hintText,
      hintStyle: theme.textTheme.bodyMedium?.copyWith(
        color: colors.onSurfaceVariant,
      ),
      filled: true,
      fillColor: isDark
          ? colors.onSurface.withValues(alpha: 0.07)
          : colors.surfaceBright.withValues(alpha: 0.72),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      constraints: const BoxConstraints(minHeight: 52),
      border: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(
          color: colors.outlineVariant.withValues(alpha: isDark ? 0.28 : 0.36),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(
          color: colors.outlineVariant.withValues(alpha: isDark ? 0.28 : 0.36),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(
          color: colors.onSurface.withValues(alpha: isDark ? 0.38 : 0.28),
          width: 1.2,
        ),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(
          color: colors.outlineVariant.withValues(alpha: 0.18),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final selectedModelId = ref.watch(
      chatProvider.select((state) => state.selectedModel),
    );
    final localState = ref.watch(modelManagerProvider);
    final unifiedModels = ref.watch(unifiedModelsProvider).asData?.value;

    final activeModel = _resolveActiveModel(
      selectedModelId: selectedModelId,
      activeLoadedId: localState.activeLoadedId,
      localModels: localState.models,
      unifiedModels: unifiedModels,
    );

    if (activeModel == null) {
      return LiquidGlassSheetBody(
        title: 'Quick decision',
        children: [
          GlassPanel(
            radius: 24,
            density: GlassDensity.thin,
            shadow: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.cpu,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Choose a model first.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final canDecide = !_deciding && _hasValidInput;

    return LiquidGlassSheetBody(
      title: 'Quick decision',
      footer: LiquidGlassPrimaryButton(
        label: _deciding ? 'Deciding…' : 'Decide',
        icon: _deciding ? null : LucideIcons.scale,
        onPressed: canDecide ? () => _decide(activeModel) : null,
      ),
      children: [
        PocketGlassSegmentedControl<DecisionKind>(
          selected: _kind,
          height: 48,
          options: const [
            PocketSegmentOption(
              value: DecisionKind.yesNo,
              label: 'Yes / No',
            ),
            PocketSegmentOption(
              value: DecisionKind.pickOne,
              label: 'Pick one',
            ),
            PocketSegmentOption(
              value: DecisionKind.score,
              label: 'Score',
            ),
          ],
          onChanged: (next) {
            if (_deciding) return;
            setState(() {
              _kind = next;
              _result = null;
              _error = null;
            });
          },
        ),
        const SizedBox(height: 14),
        TextField(
          key: const Key('quick_decision_question_field'),
          controller: _questionController,
          enabled: !_deciding,
          minLines: 1,
          maxLines: 3,
          textInputAction: TextInputAction.done,
          style: theme.textTheme.bodyLarge?.copyWith(color: colors.onSurface),
          decoration: _pillInputDecoration(
            context,
            hintText: 'Ask a question',
          ),
          onSubmitted: (_) {
            if (canDecide) _decide(activeModel);
          },
        ),
        if (_kind == DecisionKind.pickOne) ...[
          const SizedBox(height: 12),
          for (var i = 0; i < _optionControllers.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: Key('quick_decision_option_$i'),
                    controller: _optionControllers[i],
                    enabled: !_deciding,
                    textInputAction: i == _optionControllers.length - 1
                        ? TextInputAction.done
                        : TextInputAction.next,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurface,
                    ),
                    decoration: _pillInputDecoration(
                      context,
                      hintText: 'Option ${i + 1}',
                    ),
                  ),
                ),
                if (_optionControllers.length > kMinDecisionOptions) ...[
                  const SizedBox(width: 6),
                  IconButton(
                    key: Key('quick_decision_remove_option_$i'),
                    tooltip: 'Remove option',
                    onPressed: _deciding ? null : () => _removeOption(i),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: Icon(
                      LucideIcons.x,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ],
          if (_optionControllers.length < kMaxDecisionOptions) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('quick_decision_add_option'),
                onPressed: _deciding ? null : _addOption,
                style: TextButton.styleFrom(
                  foregroundColor: colors.onSurface,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(LucideIcons.plus, size: 18),
                label: const Text('Add option'),
              ),
            ),
          ],
        ],
        if (_deciding) ...[
          const SizedBox(height: 16),
          GlassPanel(
            radius: 24,
            density: GlassDensity.thin,
            shadow: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Deciding…',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_error != null && !_deciding) ...[
          const SizedBox(height: 14),
          GlassPanel(
            radius: 24,
            density: GlassDensity.thin,
            shadow: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.circleAlert,
                    size: 18,
                    color: colors.error,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_result != null && !_deciding) ...[
          const SizedBox(height: 16),
          _DecisionVerdictCard(
            result: _result!,
            modelName: _resultModelName ?? activeModel.name,
          ),
        ],
      ],
    );
  }
}

class _DecisionVerdictCard extends StatelessWidget {
  const _DecisionVerdictCard({
    required this.result,
    required this.modelName,
  });

  final DecisionResult result;
  final String modelName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return GlassPanel(
      key: const Key('quick_decision_verdict_card'),
      radius: 24,
      density: GlassDensity.thin,
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    result.verdictLabel,
                    key: const Key('quick_decision_verdict_text'),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? colors.onSurface.withValues(alpha: 0.10)
                        : colors.surfaceBright.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(
                        alpha: isDark ? 0.32 : 0.42,
                      ),
                    ),
                  ),
                  child: Text(
                    '${result.confidencePercent}%',
                    key: const Key('quick_decision_confidence_text'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontFamily: 'CascadiaMono',
                      fontWeight: FontWeight.w700,
                      color: result.isConfident
                          ? colors.onSurface
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              result.reason,
              key: const Key('quick_decision_reason_text'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface,
                height: 1.38,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    modelName,
                    key: const Key('quick_decision_model_text'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                if (!result.isConfident) ...[
                  const SizedBox(width: 8),
                  Text(
                    'Low confidence',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
