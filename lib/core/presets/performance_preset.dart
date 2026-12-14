import 'dart:math' as math;

import '../../services/device_spec_service.dart';
import '../../services/gguf_starter_catalog.dart';
import '../../services/thermal_guard.dart';

/// Performance preset that trades maximum capabilities for lower RAM, heat,
/// and latency on 4–6 GB phones without overwriting saved session settings.
enum PerformancePreset {
  standard,
  lite;

  /// Lite context window limit (`n_ctx`).
  static const int liteContextLength = 2048;

  /// Lite maximum output tokens per turn.
  static const int liteMaxOutputTokens = 512;

  /// Lite RAG top-k passage count.
  static const int liteRagTopK = 3;

  /// Standard RAG top-k passage count.
  static const int standardRagTopK = 4;

  /// Standard maximum number of on-demand MCP tools selected per turn.
  static const int standardMaxOnDemandMcpTools = 6;

  /// Lite maximum number of on-demand MCP tools selected per turn.
  static const int liteMaxOnDemandMcpTools = 3;

  /// Devices reporting strictly less than this total RAM receive a one-time
  /// dismissible suggestion to turn on Lite mode during onboarding.
  static const double liteSuggestionRamThresholdGb = 6.0;

  bool get isLite => this == PerformancePreset.lite;

  String get storageValue => name;

  /// Context cap enforced while this preset is active, or `null` when standard.
  int? get contextLength => isLite ? liteContextLength : null;

  /// Output token cap enforced while this preset is active, or `null` when
  /// standard.
  int? get maxOutputTokens => isLite ? liteMaxOutputTokens : null;

  /// Whether tool calling is allowed under this preset.
  bool get allowTools => !isLite;

  /// Whether local vision projectors (`mmproj`) and local multimodal vision
  /// paths are loaded under this preset.
  bool get loadVisionProjector => !isLite;

  /// Number of RAG passages retrieved per turn under this preset.
  int get ragTopK => isLite ? liteRagTopK : standardRagTopK;

  /// Maximum on-demand MCP tools initially selected per turn under this preset.
  int get maxOnDemandMcpTools =>
      isLite ? liteMaxOnDemandMcpTools : standardMaxOnDemandMcpTools;

  /// Whether starting a reply or loading a model is blocked up front when the
  /// device is already in [ThermalLevel.hot].
  bool get blocksHotStart => isLite;

  /// Effective context length without altering the caller's stored preference.
  int effectiveContextLength(int requested) {
    final cap = contextLength;
    if (cap == null) return requested;
    return math.min(requested, cap);
  }

  /// Effective maximum output tokens without altering the caller's stored
  /// preference.
  int effectiveMaxOutputTokens(int requested) {
    final cap = maxOutputTokens;
    if (cap == null) return requested;
    return math.min(requested, cap);
  }

  static PerformancePreset fromStorage(Object? raw) {
    if (raw is String && raw.toLowerCase() == PerformancePreset.lite.name) {
      return PerformancePreset.lite;
    }
    return PerformancePreset.standard;
  }
}

/// Result of running the preset's thermal pre-flight check before loading a
/// local model or starting an on-device reply.
class ThermalPreFlightResult {
  final bool blocked;
  final ThermalLevel level;
  final String? message;

  const ThermalPreFlightResult({
    required this.blocked,
    required this.level,
    this.message,
  });
}

/// Evaluates whether a local model load or reply should be blocked before
/// starting because the phone is already hot.
///
/// Standard mode never blocks up front (mid-generation thermal protection via
/// [ThermalWatcher] remains unchanged for both presets). Lite mode allows
/// `cool` and `warm` (`moderate`) starts uninterrupted, and blocks `hot`
/// (`severe` or worse) with [thermalStopMessage].
Future<ThermalPreFlightResult> evaluateThermalPreFlight({
  required PerformancePreset preset,
  required Future<String?> Function() readThermalState,
}) async {
  if (!preset.blocksHotStart) {
    return const ThermalPreFlightResult(
      blocked: false,
      level: ThermalLevel.cool,
    );
  }
  try {
    final level = thermalLevelFor(await readThermalState());
    if (level == ThermalLevel.hot) {
      return const ThermalPreFlightResult(
        blocked: true,
        level: ThermalLevel.hot,
        message: thermalStopMessage,
      );
    }
    return ThermalPreFlightResult(blocked: false, level: level);
  } catch (_) {
    // A failed sensor read must never block the user.
    return const ThermalPreFlightResult(
      blocked: false,
      level: ThermalLevel.cool,
    );
  }
}

/// Returns true when onboarding should suggest Lite mode once for this device.
bool shouldSuggestLitePreset({
  required DeviceHardwareProfile profile,
  required bool dismissed,
  PerformancePreset currentPreset = PerformancePreset.standard,
}) {
  if (dismissed || currentPreset.isLite) return false;
  final totalRamGb = profile.totalRamGB;
  if (totalRamGb == null || totalRamGb <= 0) return false;
  return totalRamGb < PerformancePreset.liteSuggestionRamThresholdGb;
}

/// Returns the starter catalog entries shown for [preset].
List<GgufStarterModel> starterCatalogForPreset(PerformancePreset preset) =>
    preset.isLite ? ggufLiteStarterCatalog() : ggufStarterCatalog;

/// When Lite mode is active and the user has no local models installed,
/// offers the smallest Lite-eligible model.
GgufStarterModel? suggestedLiteModelWhenNoneInstalled({
  required PerformancePreset preset,
  required Iterable<String> installedModelIds,
}) {
  if (!preset.isLite || installedModelIds.isNotEmpty) return null;
  return smallestLiteStarterModel();
}
