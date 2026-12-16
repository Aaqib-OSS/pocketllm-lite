import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:waveform_flutter/waveform_flutter.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/audio_provider.dart';
import 'dictation_dune.dart';

/// Shared state and speech-to-text insertion logic for composers in both Chat
/// mode and Code mode.
class ComposerDictationController extends ChangeNotifier {
  String _dictated = '';
  final ValueNotifier<double> level = ValueNotifier<double>(0);
  StreamSubscription<Amplitude>? _levelSub;
  Timer? _duneTimer;
  bool _duneVisible = false;
  bool _ownsSession = false;
  bool _disposed = false;

  /// Words recognised so far in the current dictation session.
  String get dictated => _dictated;

  /// Whether the dictation dune should stay visible (while listening and
  /// briefly after stopping so words finish landing).
  bool get duneVisible => _duneVisible;

  /// Whether this composer initiated the active dictation session.
  bool get ownsSession => _ownsSession;

  /// Synchronises dune visibility with [sttProvider]'s listening flag.
  void syncListening(bool isListening) {
    if (_disposed || !_ownsSession) return;
    _duneTimer?.cancel();
    if (isListening) {
      if (!_duneVisible) {
        _duneVisible = true;
        notifyListeners();
      }
    } else {
      _duneTimer = Timer(const Duration(milliseconds: 1300), () {
        if (_disposed) return;
        _duneVisible = false;
        _ownsSession = false;
        notifyListeners();
      });
    }
  }

  /// Toggles speech-to-text dictation, inserting recognised words at the
  /// current cursor position in [textController].
  void toggle(WidgetRef ref, TextEditingController textController) {
    if (_disposed) return;
    final notifier = ref.read(sttProvider.notifier);
    final isListening = ref.read(sttProvider).isListening;
    if (isListening) {
      notifier.stopListening();
      return;
    }

    final originalText = textController.text;
    final selection = textController.selection;
    final hasSelection = selection.isValid &&
        selection.start >= 0 &&
        selection.end <= originalText.length;

    final prefix = hasSelection
        ? originalText.substring(0, selection.start)
        : originalText;
    final suffix = hasSelection ? originalText.substring(selection.end) : '';
    final spacing = (prefix.isNotEmpty && !prefix.endsWith(' ')) ? ' ' : '';

    _duneTimer?.cancel();
    _ownsSession = true;
    _dictated = '';
    level.value = 0;
    notifyListeners();

    notifier.startListening((words) {
      if (_disposed) return;
      _dictated = words;
      notifyListeners();
      if (words.isNotEmpty) {
        final newCursorPosition = prefix.length + spacing.length + words.length;
        textController.value = TextEditingValue(
          text: '$prefix$spacing$words$suffix',
          selection: TextSelection.collapsed(offset: newCursorPosition),
        );
      }
    }).then((_) {
      if (_disposed) return;
      final current = ref.read(sttProvider);
      if (!current.isListening) {
        _ownsSession = false;
        _duneVisible = false;
        notifyListeners();
        return;
      }
      _levelSub?.cancel();
      _levelSub = current.amplitudeStream?.listen((amp) {
        if (!_disposed) {
          level.value = (amp.current / 100).clamp(0.0, 1.0);
        }
      });
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _duneTimer?.cancel();
    _levelSub?.cancel();
    level.dispose();
    super.dispose();
  }
}

/// Switches between [child] (the composer text field) and [DictationDune]
/// while [dictation] is actively dictating.
class ComposerDictationField extends ConsumerWidget {
  const ComposerDictationField({
    super.key,
    required this.dictation,
    required this.child,
  });

  final ComposerDictationController dictation;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<bool>(sttProvider.select((s) => s.isListening), (prev, next) {
      dictation.syncListening(next);
    });
    final isListening = ref.watch(sttProvider.select((s) => s.isListening));

    return ListenableBuilder(
      listenable: dictation,
      builder: (context, _) {
        final showDune =
            dictation.ownsSession && (isListening || dictation.duneVisible);
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topLeft,
            children: [
              ...previous,
              if (current != null) current,
            ],
          ),
          child: showDune
              ? DictationDune(
                  key: const ValueKey('dune'),
                  text: dictation.dictated,
                  level: dictation.level,
                  listening: isListening,
                )
              : KeyedSubtree(
                  key: const ValueKey('field'),
                  child: child,
                ),
        );
      },
    );
  }
}

/// Shared 48dp microphone button for speech-to-text input in Chat and Code
/// composers.
class ComposerVoiceButton extends ConsumerWidget {
  const ComposerVoiceButton({
    super.key,
    required this.textController,
    required this.dictation,
    this.isDisabled = false,
  });

  final TextEditingController textController;
  final ComposerDictationController dictation;
  final bool isDisabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final isListening = ref.watch(sttProvider.select((s) => s.isListening));

    final tooltip = isListening
        ? (l10n?.chatInputListening ?? 'Listening...')
        : (l10n?.chatInputVoiceInput ?? 'Voice input');
    final color = isListening
        ? colors.error
        : colors.onSurfaceVariant.withValues(alpha: isDisabled ? 0.35 : 0.8);

    return AppIconButton(
      icon: isListening ? AppIcons.micOff : AppIcons.mic,
      tooltip: tooltip,
      size: 20,
      color: color,
      onPressed:
          isDisabled ? null : () => dictation.toggle(ref, textController),
    );
  }
}
