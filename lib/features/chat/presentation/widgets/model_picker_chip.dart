import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import '../../../model_browser/presentation/widgets/company_logo_badge.dart';
import '../providers/models_provider.dart';

/// The model control in the chat top bar.
///
/// One tappable chip that always shows the active model and opens a sheet to
/// change it. It replaces a narrow dropdown that truncated the name and shared
/// the bar with six icon buttons on a 360 dp screen.
class ModelPickerChip extends StatelessWidget {
  final List<UnifiedModel> models;
  final String selectedId;
  final String? activeLoadedId;
  final ValueChanged<String> onSelected;

  /// Opens model setup (store / import). Offered in the empty state and as a
  /// footer action in the sheet.
  final VoidCallback onGetModels;

  /// When set, the control shows this chat title with the model name in a
  /// smaller line beneath it, on no background, instead of a filled chip.
  final String? title;

  /// Optional active reasoning level for models that advertise reasoning levels.
  final String? selectedReasoningLevel;

  /// Called when the user selects a reasoning level directly inside the model sheet.
  final ValueChanged<String>? onReasoningLevelSelected;

  /// Called when the user taps "Manage usage" for a ChatGPT plan model.
  final VoidCallback? onManageChatGptUsage;

  const ModelPickerChip({
    super.key,
    required this.models,
    required this.selectedId,
    required this.activeLoadedId,
    required this.onSelected,
    required this.onGetModels,
    this.title,
    this.selectedReasoningLevel,
    this.onReasoningLevelSelected,
    this.onManageChatGptUsage,
  });

  UnifiedModel? get _selected {
    for (final model in models) {
      if (model.id == selectedId) return model;
    }
    return models.isEmpty ? null : models.first;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selected = _selected;

    if (selected == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          button: true,
          label: 'Set up a model. Download a model or connect a server.',
          excludeSemantics: true,
          child: GlassPanel(
            radius: 999,
            density: GlassDensity.thin,
            shadow: true,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onGetModels();
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14, right: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _ModelBarStatusDot(ready: false),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Set up a model',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        AppIcon(
                          AppIcons.expandMoreRounded,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final loaded = selected.id == activeLoadedId;
    final chatTitle = title;
    if (chatTitle != null) {
      return _titled(context, chatTitle, selected, loaded);
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        label: 'Model: ${selected.name}. Double tap to change model.',
        excludeSemantics: true,
        child: GlassPanel(
          radius: 999,
          density: GlassDensity.thin,
          shadow: true,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () {
                HapticFeedback.selectionClick();
                _openSheet(context);
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.only(left: 14, right: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _ModelBarStatusDot(ready: true),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          selected.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (loaded) ...[
                        const SizedBox(width: 6),
                        AppIcon(
                          AppIcons.boltRounded,
                          size: 16,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                      AppIcon(
                        AppIcons.expandMoreRounded,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Chat title on top, model name and a chevron below, both cut with "…".
  Widget _titled(
    BuildContext context,
    String chatTitle,
    UnifiedModel selected,
    bool loaded,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final subLine = selected.isChatGptPlan
        ? '${selected.name} · Using ChatGPT plan'
        : selected.name;
    return Semantics(
      button: true,
      label: '$chatTitle. Model: $subLine. Double tap to change model.',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          HapticFeedback.selectionClick();
          _openSheet(context);
        },
        // Keep a 48 dp touch target even though the two text lines are shorter.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chatTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                    height: 1.12,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        subLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          height: 1.12,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (loaded) ...[
                      const SizedBox(width: 3),
                      AppIcon(
                        AppIcons.boltRounded,
                        size: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                    AppIcon(
                      AppIcons.expandMoreRounded,
                      size: 14,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openSheet(BuildContext context) {
    showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _ModelSheet(
        models: models,
        selectedId: _selected?.id,
        activeLoadedId: activeLoadedId,
        selectedReasoningLevel: selectedReasoningLevel,
        onSelected: (id) {
          Navigator.pop(sheetContext);
          onSelected(id);
        },
        onReasoningLevelSelected: (level) {
          onReasoningLevelSelected?.call(level);
        },
        onManageChatGptUsage: onManageChatGptUsage == null
            ? null
            : () {
                Navigator.pop(sheetContext);
                onManageChatGptUsage?.call();
              },
        onGetModels: () {
          Navigator.pop(sheetContext);
          onGetModels();
        },
      ),
    );
  }
}

/// Model list inside the shared glass sheet. Grouped dynamically by provider,
/// marking cloud sections clearly as "Leaves this phone" and showing an inline
/// reasoning-level control beneath the selected model when supported.
class _ModelSheet extends StatefulWidget {
  final List<UnifiedModel> models;
  final String? selectedId;
  final String? activeLoadedId;
  final String? selectedReasoningLevel;
  final ValueChanged<String> onSelected;
  final ValueChanged<String>? onReasoningLevelSelected;
  final VoidCallback? onManageChatGptUsage;
  final VoidCallback onGetModels;

  const _ModelSheet({
    required this.models,
    required this.selectedId,
    required this.activeLoadedId,
    this.selectedReasoningLevel,
    required this.onSelected,
    this.onReasoningLevelSelected,
    this.onManageChatGptUsage,
    required this.onGetModels,
  });

  @override
  State<_ModelSheet> createState() => _ModelSheetState();
}

class _ModelSheetState extends State<_ModelSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  late String? _activeReasoning = widget.selectedReasoningLevel;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) {
      _intro.value = 1;
    } else if (_intro.value == 0 && !_intro.isAnimating) {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Widget _staggered(int index, Widget child) {
    final start = (0.08 + index * 0.05).clamp(0.0, 0.55);
    final animation = CurvedAnimation(
      parent: _intro,
      curve: Interval(start, start + 0.45, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.14),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    // Group dynamically by providerId while keeping On-device models first.
    final grouped = <String, List<UnifiedModel>>{};
    for (final m in widget.models) {
      grouped.putIfAbsent(m.providerId, () => <UnifiedModel>[]).add(m);
    }
    final orderedKeys = grouped.keys.toList()
      ..sort((a, b) {
        if (a == 'local') return -1;
        if (b == 'local') return 1;
        final aLeaves = grouped[a]!.first.leavesDevice;
        final bLeaves = grouped[b]!.first.leavesDevice;
        if (aLeaves != bLeaves) return aLeaves ? 1 : -1;
        return grouped[a]!
            .first
            .providerLabel
            .compareTo(grouped[b]!.first.providerLabel);
      });

    var row = 0;
    final firstCloudKey =
        orderedKeys.where((k) => grouped[k]!.first.leavesDevice).firstOrNull;
    final hasLocal = orderedKeys.any((k) => !grouped[k]!.first.leavesDevice);
    final children = <Widget>[
      for (final key in orderedKeys) ...[
        if (key == firstCloudKey && hasLocal)
          _staggered(row++, const _GroupHeading('From providers')),
        _staggered(
          row++,
          _SectionLabel(
            grouped[key]!.first.providerLabel,
            leavesDevice: grouped[key]!.first.leavesDevice,
            isChatGptPlan: grouped[key]!.first.isChatGptPlan,
            onManageUsage: grouped[key]!.first.isChatGptPlan
                ? widget.onManageChatGptUsage
                : null,
          ),
        ),
        for (final model in grouped[key]!)
          _staggered(row++, _tile(context, model)),
      ],
    ];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 14, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'Models',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                GlassCloseCircleButton(
                  tooltip: 'Close',
                  size: 40,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              children: children,
            ),
          ),
          _staggered(
            row,
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: widget.onGetModels,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('Get more models'),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.onSurface,
                    foregroundColor: colors.surface,
                    minimumSize: const Size(0, 54),
                    shape: const StadiumBorder(),
                    textStyle: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, UnifiedModel model) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isStrictOffline = model.availabilityState == 'strict_offline';
    final isSelected = !isStrictOffline && model.id == widget.selectedId;
    final loaded = model.id == widget.activeLoadedId;
    final statusBadge = switch (model.availabilityState) {
      'sign_in' => 'Sign in',
      'not_installed' => 'Not installed',
      'bridge_offline' => 'Open Termux',
      'strict_offline' => 'Offline mode',
      _ => null,
    };
    final details = <String>[
      if (model.size > 0) _formatSize(model.size),
      if (model.isChatGptPlan)
        'Using ChatGPT plan'
      else if (model.engine == 'agent')
        'Coding agent'
      else
        model.backend,
      if (model.supportsVision) 'Vision',
      if (statusBadge != null && !isStrictOffline) statusBadge,
    ].join(' · ');
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );

    final showReasoning = isSelected &&
        model.reasoningLevels.isNotEmpty &&
        widget.onReasoningLevelSelected != null;
    final currentLevel = _activeReasoning ??
        model.defaultReasoning ??
        (model.reasoningLevels.isNotEmpty ? model.reasoningLevels.first : null);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        selected: isSelected,
        button: true,
        enabled: !isStrictOffline,
        label:
            '${model.name}${loaded ? ', loaded' : ''}${model.leavesDevice ? ', leaves this phone' : ''}${isStrictOffline ? ', offline mode' : ''}',
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark
                    ? colors.onSurface.withValues(alpha: 0.12)
                    : colors.surfaceBright.withValues(alpha: 0.92))
                : colors.surfaceBright.withValues(alpha: isDark ? 0.06 : 0.34),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isSelected
                  ? colors.onSurface.withValues(alpha: isDark ? 0.32 : 0.16)
                  : colors.outlineVariant.withValues(alpha: 0.28),
            ),
            boxShadow: isSelected && !isDark
                ? [
                    BoxShadow(
                      color: colors.shadow.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Material(
                type: MaterialType.transparency,
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (isStrictOffline) {
                      final messenger = ScaffoldMessenger.maybeOf(context);
                      messenger?.hideCurrentSnackBar();
                      messenger?.showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Turn off Strict Offline to use this model.',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      return;
                    }
                    widget.onSelected(model.id);
                  },
                  child: Opacity(
                    opacity: isStrictOffline ? 0.52 : 1.0,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
                      child: Row(
                        children: [
                          CompanyLogoBadge(
                            modelName: model.name,
                            modelId: model.id,
                            source: model.backend,
                            size: 44,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  model.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: colors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    if (loaded) ...[
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: colors.tertiary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        'Loaded',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: colors.onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (details.isNotEmpty)
                                        Text('  ·  ', style: muted),
                                    ],
                                    Expanded(
                                      child: Text(
                                        details,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (isStrictOffline)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerHighest
                                    .withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(
                                  color: colors.outlineVariant
                                      .withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                statusBadge!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          else
                            _SelectionDot(selected: isSelected),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (showReasoning)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reasoning level',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final level in model.reasoningLevels)
                            ChoiceChip(
                              label: Text(level),
                              selected: level == currentLevel,
                              showCheckmark: false,
                              labelStyle: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: level == currentLevel
                                    ? colors.surface
                                    : colors.onSurface,
                              ),
                              selectedColor: colors.onSurface,
                              backgroundColor: colors.surfaceContainerHighest
                                  .withValues(alpha: 0.45),
                              side: BorderSide(
                                color: level == currentLevel
                                    ? colors.onSurface
                                    : colors.outlineVariant
                                        .withValues(alpha: 0.35),
                              ),
                              shape: const StadiumBorder(),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setState(() => _activeReasoning = level);
                                widget.onReasoningLevelSelected?.call(level);
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatSize(int bytes) {
    const gib = 1024 * 1024 * 1024;
    const mib = 1024 * 1024;
    return bytes >= gib
        ? '${(bytes / gib).toStringAsFixed(1)} GB'
        : '${(bytes / mib).toStringAsFixed(0)} MB';
  }
}

/// Radio-style mark that fills with ink and a check when selected.
class _SelectionDot extends StatelessWidget {
  const _SelectionDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: selected ? colors.onSurface : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? colors.onSurface
              : colors.outline.withValues(alpha: 0.4),
          width: 1.5,
        ),
      ),
      child: AnimatedScale(
        scale: selected ? 1 : 0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        child: Icon(Icons.check_rounded, size: 15, color: colors.surface),
      ),
    );
  }
}

/// Heading that separates on-device models from provider models.
class _GroupHeading extends StatelessWidget {
  const _GroupHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 18, 10, 0),
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final bool leavesDevice;
  final bool isChatGptPlan;
  final VoidCallback? onManageUsage;

  const _SectionLabel(
    this.text, {
    this.leavesDevice = false,
    this.isChatGptPlan = false,
    this.onManageUsage,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
      child: Row(
        children: [
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
          if (leavesDevice) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                'Leaves this phone',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
          if (isChatGptPlan && onManageUsage != null) ...[
            const Spacer(),
            TextButton(
              onPressed: onManageUsage,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Manage usage',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Disciplined amber/emerald signal status dot inside the top-bar model pill.
class _ModelBarStatusDot extends StatelessWidget {
  const _ModelBarStatusDot({required this.ready});

  final bool ready;

  @override
  Widget build(BuildContext context) {
    final tokens = PocketDesignTokens.of(context);
    final coreColor = ready ? tokens.success : tokens.warning;
    final haloColor = coreColor.withValues(alpha: 0.16);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: coreColor,
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: haloColor,
            spreadRadius: 3,
          ),
        ],
      ),
    );
  }
}
