import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Turns speech into text with the phone's speech service. The state says
/// whether it is listening.
class Listening extends Notifier<bool> {
  final _speech = SpeechToText();
  var _final = Completer<void>();

  @override
  bool build() => false;

  Future<void> start(void Function(String words) onWords) async {
    if (state) return;
    _final = Completer<void>();
    await ref.read(readAloudProvider).stop();
    final available = await _speech.initialize(
      onError: (_) => state = false,
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') state = false;
      },
    );
    if (!available) return;
    state = true;
    await _speech.listen(
      onResult: (said) {
        onWords(said.recognizedWords);
        if (!said.finalResult) return;
        if (!_final.isCompleted) _final.complete();
        state = false;
      },
    );
  }

  /// Once the last words are there. They can arrive just after listening
  /// ended, or never.
  Future<void> get finished => _final.future
      .timeout(const Duration(milliseconds: 400), onTimeout: () {});

  Future<void> stop() async {
    await _speech.stop();
    state = false;
  }
}

final listeningProvider = NotifierProvider<Listening, bool>(Listening.new);

/// Reads steps aloud, one after the other.
class ReadAloud {
  final _tts = FlutterTts();
  Future<void>? _ready;

  Future<void> say(String text, Locale locale) async {
    await (_ready ??= _tts.setQueueMode(1).then((_) {}));
    await _tts.setLanguage(locale.toLanguageTag());
    await _tts.speak(text);
  }

  Future<void> stop() async => _tts.stop();
}

final readAloudProvider = Provider<ReadAloud>((ref) => ReadAloud());
