import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:llamadart/llamadart.dart' show ComputeDevice, KvCacheType;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../core/presets/performance_preset.dart';
import '../../../../core/providers.dart';
import '../../../../core/widgets/context_window_packer.dart';
import '../../../../design_system/design_system.dart';
import '../../../../providers/model_manager_provider.dart';
import '../../../../services/device_spec_service.dart';
import '../../../../services/gguf_header_parser.dart';
import '../../../../services/llama_cpp_inference_service.dart';
import '../../../../services/memory_estimator.dart';
import '../providers/chat_provider.dart';
import 'handoff_snapshot_card.dart';
import '../../../../services/inference_service_factory.dart';
import '../providers/reported_context_provider.dart';

/// Opens the floating Liquid Glass Context Window & KV Cache bottom sheet.
///
/// Shows what fills the window and, for on-device and Ollama models, lets the
/// user pick a size the model supports, with a RAM estimate for local ones.
Future<bool?> showIncreaseContextSheet(
  BuildContext context, {
  String? reason,
  List<ContextBlockItem>? liveItems,
  String? modelIdOverride,
  int toolTokensSaved = 0,
  bool? external,
  ReportedContext? reported,
}) {
  final container = ProviderScope.containerOf(context, listen: false);
  final chat = container.read(chatProvider);
  final modelId = modelIdOverride ?? chat.selectedModel;
  // An external model's window is not ours to pick: show what it reports.
  if (external ?? InferenceServiceFactory.isCloudSelection(modelId)) {
    final usage = reported ??
        container.read(reportedContextProvider)[
            ReportedContextNotifier.key(chat.currentSessionId, modelId)];
    return showGlassSheet<bool>(
      context: context,
      isScrollControlled: true,
      density: GlassDensity.thick,
      builder: (sheetCtx) => _ReportedContextSheet(usage: usage),
    );
  }
  return showGlassSheet<bool>(
    context: context,
    isScrollControlled: true,
    density: GlassDensity.thick,
    builder: (sheetCtx) => _IncreaseContextSheet(
      reason: reason,
      liveItems: liveItems,
      modelIdOverride: modelIdOverride,
      toolTokensSaved: toolTokensSaved,
    ),
  );
}

/// Read-only context view for models that run somewhere else.
class _ReportedContextSheet extends StatelessWidget {
  const _ReportedContextSheet({required this.usage});

  final ReportedContext? usage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final used = usage?.usedTokens ?? 0;
    final window = usage?.contextWindow ?? 0;
    return LiquidGlassSheetBody(
      title: 'Context window',
      footer: LiquidGlassPrimaryButton(
        label: 'Close',
        secondary: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
      children: [
        if (used > 0 && window > 0)
          ContextWindowPacker(
            measured: true,
            items: [
              ContextBlockItem(
                id: 1,
                kind: ContextBlockKind.history,
                tokens: used,
                label: 'Used',
              ),
            ],
            window: window,
          )
        else
          Text(
            used > 0
                ? '$used tokens used. This model does not report its window size.'
                : 'Not reported yet. It appears after a reply, if this model reports usage.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

class _IncreaseContextSheet extends ConsumerStatefulWidget {
  const _IncreaseContextSheet({
    this.reason,
    this.liveItems,
    this.modelIdOverride,
    this.toolTokensSaved = 0,
  });

  final String? reason;
  final List<ContextBlockItem>? liveItems;
  final String? modelIdOverride;
  final int toolTokensSaved;

  @override
  ConsumerState<_IncreaseContextSheet> createState() =>
      _IncreaseContextSheetState();
}

class _IncreaseContextSheetState extends ConsumerState<_IncreaseContextSheet> {
  static const List<int> _contextPresets = [
    2048,
    4096,
    8192,
    16384,
    32768,
    65536,
    131072,
  ];

  late int _selectedContext;
  late final int _initialContext;
  late final KvCacheType _initialKvType;
  late final ComputeDevice _initialDevice;
  late final List<ContextBlockItem> _items;
  bool _lite = false;
  late KvCacheType _selectedKvType;
  late ComputeDevice _selectedDevice;
  DeviceHardwareProfile? _device;
  GgufHeaderMetadata? _header;
  int _modelBytes = 0;
  int _projectorBytes = 0;
  bool _isLocal = false;
  bool _isLiteRtLm = false;
  bool _loadingInfo = true;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    final chat = ref.read(chatProvider);
    _lite = ref.read(performancePresetProvider).isLite;
    final current =
        _lite ? PerformancePreset.liteContextLength : chat.activeContextLength;
    _initialContext = current;
    _selectedContext =
        widget.reason != null && !_lite ? _nextPresetAbove(current) : current;
    _items = widget.liveItems ??
        buildLiveContextBlocks(
          systemPrompt: chat.systemPrompt,
          messages: chat.messages,
          toolSchemaTokens: chat.lastSelectedToolTokens ?? 0,
        );
    _selectedKvType =
        RuntimeMemoryEstimator.parseKvType(chat.activeKvCacheType);
    _selectedDevice =
        LlamaCppInferenceService.parseComputeDevice(chat.activeComputeDevice);
    _initialKvType = _selectedKvType;
    _initialDevice = _selectedDevice;
    _loadHardwareAndModel();
  }

  /// Sizes this model can be loaded with: the standard steps up to what it was
  /// trained on, or up to 32K when that is not known.
  List<int> get _windows {
    if (_lite) return const [PerformancePreset.liteContextLength];
    final trained = _header?.contextLength;
    final max = trained ?? 32768;
    return [
      for (final size in _contextPresets)
        if (size <= max) size,
      if (trained != null &&
          trained < _contextPresets.last &&
          !_contextPresets.contains(trained))
        trained,
    ];
  }

  String get _modelId {
    final override = widget.modelIdOverride?.trim() ?? '';
    return override.isNotEmpty
        ? override
        : ref.read(chatProvider).selectedModel;
  }

  bool get _changed =>
      widget.reason != null ||
      _selectedContext != _initialContext ||
      _selectedKvType != _initialKvType ||
      _selectedDevice != _initialDevice;

  static int _nextPresetAbove(int current) {
    for (final preset in _contextPresets) {
      if (preset > current) return preset;
    }
    return _contextPresets.last;
  }

  Future<void> _loadHardwareAndModel() async {
    final modelId = _modelId;
    final llama = ref.read(inferenceServiceFactoryProvider).llamaCpp();
    final localModel = ref.read(modelManagerProvider).models[modelId];

    DeviceHardwareProfile? device;
    try {
      device = await ref
          .read(deviceSpecServiceProvider)
          .getHardwareProfile(refresh: true)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      device = null;
    }

    dynamic location;
    try {
      location =
          await llama.findLocation(modelId).timeout(const Duration(seconds: 2));
    } catch (_) {
      location = null;
    }

    GgufHeaderMetadata? header;
    var modelBytes = localModel?.fileSizeInBytes ?? 0;
    var projectorBytes = 0;
    var isLocal = localModel != null;
    var isLiteRtLm = false;

    if (location != null) {
      isLocal = true;
      isLiteRtLm = location.isLiteRtLm as bool;
      modelBytes = location.totalBytes as int;
      final proj = location.projector;
      if (proj != null && await proj.exists()) {
        projectorBytes = await proj.length();
        modelBytes = (modelBytes - projectorBytes).clamp(0, modelBytes);
      }
      if (!isLiteRtLm) {
        header = await const GgufHeaderParser().parseFile(location.file);
      }
    }

    if (!mounted) return;
    setState(() {
      _device = device;
      _header = header;
      _modelBytes = modelBytes;
      _projectorBytes = projectorBytes;
      _isLocal = isLocal;
      _isLiteRtLm = isLiteRtLm;
      _loadingInfo = false;
      final sizes = _windows;
      if (sizes.isNotEmpty && _selectedContext > sizes.last) {
        _selectedContext = sizes.last;
      }
    });
  }

  Future<void> _apply() async {
    if (_applying) return;
    HapticFeedback.mediumImpact();
    setState(() => _applying = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final applied =
          await ref.read(chatProvider.notifier).raiseContextAndReload(
                modelId: _modelId,
                newContextLength: _selectedContext,
                kvCacheType: _selectedKvType,
                computeDevice: _selectedDevice,
              );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      messenger?.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            applied < _selectedContext
                ? 'This phone could only load ${ContextWindowPacker.formatK(applied)}.'
                : 'Context window set to ${ContextWindowPacker.formatK(applied)}.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _applying = false);
      messenger?.showSnackBar(
        SnackBar(
          content: Text('Could not reload model: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _formatGb(double gb) =>
      gb < 0.1 ? '${(gb * 1024).round()} MB' : '${gb.toStringAsFixed(2)} GB';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final estimate = _isLocal && _modelBytes > 0
        ? const RuntimeMemoryEstimator().estimate(
            modelBytes: _modelBytes,
            projectorBytes: _projectorBytes,
            contextSize: _selectedContext,
            header: _header,
            device: _device,
            cacheTypeK: _isLiteRtLm ? KvCacheType.f16 : _selectedKvType,
            cacheTypeV: _isLiteRtLm ? KvCacheType.f16 : _selectedKvType,
          )
        : null;

    final verdictColor = switch (estimate?.verdict) {
      MemoryFitVerdict.safe => colors.primary,
      MemoryFitVerdict.tight => colors.tertiary,
      MemoryFitVerdict.risky || MemoryFitVerdict.overflow => colors.error,
      _ => colors.onSurfaceVariant,
    };

    return LiquidGlassSheetBody(
      title: 'Context window',
      subtitle: widget.reason,
      footer: Row(
        children: [
          Expanded(
            child: LiquidGlassPrimaryButton(
              label: 'Cancel',
              secondary: true,
              onPressed: _applying ? null : () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: LiquidGlassPrimaryButton(
              label: _applying
                  ? 'Reloading…'
                  : (_isLocal ? 'Apply & reload' : 'Apply'),
              icon: _applying || !_isLocal ? null : LucideIcons.refreshCw,
              onPressed: _applying || _loadingInfo || !_changed ? null : _apply,
            ),
          ),
        ],
      ),
      children: [
        ContextWindowPacker(
          items: _items,
          window: _selectedContext,
          windows: _windows,
          toolTokensSaved: widget.toolTokensSaved,
          onWindowChanged: (value) {
            setState(() => _selectedContext = value);
          },
        ),
        if (_lite) ...[
          const SizedBox(height: 8),
          Text(
            'Lite mode keeps the window at 2K.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
        if (widget.modelIdOverride == null &&
            ref.watch(chatProvider.select((s) => s.currentSessionId)) != null)
          HandoffSnapshotCard(
            conversationId: ref.read(chatProvider).currentSessionId!,
            windowTokens: _selectedContext,
          ),
        if (_isLocal && !_isLiteRtLm) ...[
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'KV cache',
              style: theme.textTheme.titleSmall,
            ),
          ),
          PocketGlassSegmentedControl<KvCacheType>(
            selected: _selectedKvType,
            height: 44,
            options: const [
              PocketSegmentOption(value: KvCacheType.f16, label: 'F16'),
              PocketSegmentOption(value: KvCacheType.q8_0, label: 'Q8_0'),
              PocketSegmentOption(value: KvCacheType.q4_0, label: 'Q4_0'),
            ],
            onChanged: (value) {
              HapticFeedback.selectionClick();
              setState(() => _selectedKvType = value);
            },
          ),
        ],
        if (_isLocal) ...[
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Run on',
              style: theme.textTheme.titleSmall,
            ),
          ),
          PocketGlassSegmentedControl<ComputeDevice>(
            selected: (!_isLiteRtLm && _selectedDevice == ComputeDevice.npu)
                ? ComputeDevice.auto
                : _selectedDevice,
            height: 44,
            options: [
              const PocketSegmentOption(
                value: ComputeDevice.auto,
                label: 'Auto',
              ),
              const PocketSegmentOption(
                value: ComputeDevice.cpu,
                label: 'CPU',
              ),
              const PocketSegmentOption(
                value: ComputeDevice.gpu,
                label: 'GPU',
              ),
              if (_isLiteRtLm)
                const PocketSegmentOption(
                  value: ComputeDevice.npu,
                  label: 'NPU',
                ),
            ],
            onChanged: (value) {
              HapticFeedback.selectionClick();
              setState(() => _selectedDevice = value);
            },
          ),
        ],
        const SizedBox(height: 16),
        if (_loadingInfo)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (estimate != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    LiquidGlassIconBadge(
                      icon: LucideIcons.memoryStick,
                      tone: estimate.verdict == MemoryFitVerdict.safe
                          ? GlassIconTone.primary
                          : (estimate.verdict == MemoryFitVerdict.tight
                              ? GlassIconTone.tertiary
                              : GlassIconTone.destructive),
                      size: 38,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Estimated ${_formatGb(estimate.totalGb)}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            estimate.safeBudgetGb != null
                                ? '${estimate.deviceTier.label} · safe budget ${_formatGb(estimate.safeBudgetGb!)}'
                                : estimate.deviceTier.label,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: verdictColor.withValues(
                          alpha: isDark ? 0.20 : 0.13,
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        estimate.verdict.label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: verdictColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (estimate.budgetUsageRatio != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 6,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: colors.outlineVariant.withValues(alpha: 0.3),
                          ),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor:
                                estimate.budgetUsageRatio!.clamp(0.04, 1.0),
                            child: ColoredBox(color: verdictColor),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    _MetricCell(
                      label: 'Weights',
                      value: _formatGb(estimate.weightsGb),
                    ),
                    _MetricCell(
                      label: 'KV cache',
                      value: _formatGb(estimate.kvCacheGb),
                    ),
                    _MetricCell(
                      label: 'Compute',
                      value: _formatGb(estimate.computeBufferGb),
                    ),
                  ],
                ),
                if (_header != null && _header!.architecture != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'GGUF header: ${_header!.architecture} · '
                    '${_header!.layerCount ?? "?"} layers · '
                    '${_header!.effectiveKvHeads ?? "?"} KV heads'
                    '${_header!.slidingWindow != null ? ' · SWA ${_header!.slidingWindow}' : ''}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontFamily: 'CascadiaMono',
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              fontFamily: 'CascadiaMono',
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
