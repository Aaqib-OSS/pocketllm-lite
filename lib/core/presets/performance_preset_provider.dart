import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_constants.dart';
import '../providers.dart';
import 'performance_preset.dart';

export 'performance_preset.dart';

/// Persists and broadcasts the active [PerformancePreset] in the settings box.
///
/// Switching between [PerformancePreset.standard] and [PerformancePreset.lite]
/// never overwrites saved session sampling settings or the saved context
/// window length; turning Lite off restores normal behaviour.
class PerformancePresetNotifier extends Notifier<PerformancePreset> {
  @override
  PerformancePreset build() {
    try {
      final storage = ref.read(storageServiceProvider);
      return PerformancePreset.fromStorage(
        storage.getSetting(AppConstants.performancePresetKey),
      );
    } catch (_) {
      return PerformancePreset.standard;
    }
  }

  Future<void> setPreset(PerformancePreset next) async {
    if (state == next) return;
    state = next;
    try {
      await ref.read(storageServiceProvider).saveSetting(
            AppConstants.performancePresetKey,
            next.storageValue,
          );
    } catch (_) {
      // Lightweight tests without initialized storage still update state.
    }
    try {
      final llama = ref.read(inferenceServiceFactoryProvider).llamaCpp();
      llama.setPerformancePreset(next);
      // Unload an already-loaded local model when its loaded preset differs so
      // Lite frees mmproj / oversized KV cache immediately and Standard can
      // reload full context + vision on the next turn.
      if (llama.hasLoadedModel && llama.loadedPreset != next) {
        unawaited(llama.unloadAll());
      }
    } catch (_) {
      // Tests without an inference factory override need no runtime sync.
    }
  }

  Future<void> toggleLite(bool enabled) =>
      setPreset(enabled ? PerformancePreset.lite : PerformancePreset.standard);
}

final performancePresetProvider =
    NotifierProvider<PerformancePresetNotifier, PerformancePreset>(
  PerformancePresetNotifier.new,
);

/// Tracks whether the one-time onboarding Lite mode suggestion (< 6 GB RAM)
/// has already been dismissed or acted upon.
class LiteSuggestionDismissedNotifier extends Notifier<bool> {
  @override
  bool build() {
    try {
      return ref.read(storageServiceProvider).getSetting(
                AppConstants.liteSuggestionDismissedKey,
                defaultValue: false,
              ) ==
          true;
    } catch (_) {
      return false;
    }
  }

  Future<void> markDismissed() async {
    if (state) return;
    state = true;
    try {
      await ref.read(storageServiceProvider).saveSetting(
            AppConstants.liteSuggestionDismissedKey,
            true,
          );
    } catch (_) {
      // Ignore in tests without initialized storage.
    }
  }
}

final liteSuggestionDismissedProvider =
    NotifierProvider<LiteSuggestionDismissedNotifier, bool>(
  LiteSuggestionDismissedNotifier.new,
);
