import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../core/domain/background_task.dart';
import '../features/media/domain/speech_models.dart';
import '../features/media/domain/transcript.dart';
import 'audio_decoder.dart';
import 'background_task_service.dart';
import 'inference_service_factory.dart';
import 'keep_alive_service.dart';
import 'model_storage_service.dart';
import 'speech_recognizer.dart';
import 'speech_segmenter.dart';
import 'storage_service.dart';

/// Why a transcript stopped before its end. The name is what is stored.
enum TranscriptProblem {
  missing,
  noSound,
  unsupported,
  tooLong,
  broken,
  noSpeech,
  noModel,
  replyRunning,
  lowMemory,
  engine,
}

/// Finds the speech in a recording and has it recognized piece by piece, so
/// every time in a transcript comes from the sound and not from the model.
class AudioTranscriptionService {
  AudioTranscriptionService({
    required StorageService storage,
    required BackgroundTaskService tasks,
    required ModelStorageService models,
    required Future<SpeechRoom> Function(int modelBytes) makeRoom,
    required Future<Directory> Function() documentsDirectory,
    AudioDecoder decoder = const AudioDecoder(),
    SpeechRecognizerLoader loadRecognizer = loadSpeechRecognizer,
    ProcessKeepAlive? keepAlive,
    this.saveEvery = const Duration(seconds: 10),
  })  : _storage = storage,
        _tasks = tasks,
        _models = models,
        _makeRoom = makeRoom,
        _documents = documentsDirectory,
        _decoder = decoder,
        _loadRecognizer = loadRecognizer,
        _keepAlive = keepAlive ?? ProcessKeepAlive.instance;

  /// Text of a piece the model failed on.
  static const notUnderstood = '[not understood]';
  static const _failuresToStop = 3;

  final StorageService _storage;
  final BackgroundTaskService _tasks;
  final ModelStorageService _models;
  final Future<SpeechRoom> Function(int modelBytes) _makeRoom;
  final Future<Directory> Function() _documents;
  final AudioDecoder _decoder;
  final SpeechRecognizerLoader _loadRecognizer;
  final ProcessKeepAlive _keepAlive;
  final Duration saveEvery;

  /// The transcript being written, newer than the stored one.
  ValueListenable<Transcript?> get live => _live;
  final ValueNotifier<Transcript?> _live = ValueNotifier(null);

  late final Future<void> _ready = _restore();
  Future<void>? _job;
  bool _stop = false;

  Transcript? find(String id) =>
      _live.value?.id == id ? _live.value : _storage.getTranscript(id);

  /// Cleans up after the last run of the app. Safe to call more than once.
  Future<void> restore() => _ready;

  Future<void> _restore() async {
    for (final transcript in _storage.getTranscripts()) {
      if (transcript.state == TranscriptState.running) {
        await _storage.saveTranscript(
          transcript.copyWith(state: TranscriptState.stopped),
        );
      }
    }
    // Transcripts used to live in the list of finished tasks.
    await _tasks.init();
    for (final task in _tasks.snapshot) {
      final text = task.metadata['text'];
      if (task.type != BackgroundTaskType.transcription || text is! String) {
        continue;
      }
      await _storage.saveTranscript(
        Transcript(
          id: '${task.metadata['resultId'] ?? 'tx_${task.id}'}',
          name: '${task.metadata['fileName'] ?? task.title}',
          createdAt: DateTime.tryParse('${task.metadata['createdAt']}') ??
              task.createdAt,
          language: '${task.metadata['language'] ?? 'auto'}',
          modelId: '${task.metadata['modelId'] ?? ''}',
          audioPath: task.source,
          state: TranscriptState.done,
          flatText: text,
        ),
      );
      await _tasks.remove(task.id);
    }
  }

  /// Keeps the recording with the app's own ones, so it can be played later.
  Future<Transcript> create({
    required String filePath,
    required String name,
    required String language,
    required SpeechModel model,
  }) async {
    await _ready;
    final id = 'tx_${const Uuid().v4()}';
    final folder = await _audioFolder();
    var audio = filePath;
    if (!p.isWithin(folder.path, filePath) && await File(filePath).exists()) {
      await folder.create(recursive: true);
      audio = p.join(folder.path, '$id${p.extension(filePath)}');
      await File(filePath).copy(audio);
    }
    final transcript = Transcript(
      id: id,
      name: name,
      createdAt: DateTime.now(),
      language: language,
      modelId: model.id,
      audioPath: audio,
      state: TranscriptState.stopped,
    );
    await _storage.saveTranscript(transcript);
    return transcript;
  }

  /// Writes the transcript [id], from where it stopped. One at a time.
  Future<void> run(String id) {
    if (_job != null) throw StateError('A transcript is being written.');
    _stop = false;
    return _job = _run(id).whenComplete(() => _job = null);
  }

  bool get isBusy => _job != null;

  /// Stops after the piece being recognized. What was read stays.
  Future<void> stop() async {
    final id = _live.value?.id;
    if (_job == null) return;
    _stop = true;
    if (id != null) await _decoder.cancel(id);
    await _job;
  }

  /// Every change by the user goes through here, so a running job does not
  /// write over it.
  Future<void> update(
    String id,
    Transcript Function(Transcript transcript) change,
  ) async {
    final current = find(id);
    if (current == null) return;
    final changed = change(current);
    if (_live.value?.id == id) _live.value = changed;
    await _storage.saveTranscript(changed);
  }

  /// The recording goes too, unless another transcript uses it.
  Future<void> delete(String id) async {
    if (_live.value?.id == id) await stop();
    final audio = _storage.getTranscript(id)?.audioPath;
    await _storage.deleteTranscript(id);
    if (audio == null ||
        !p.isWithin((await _audioFolder()).path, audio) ||
        _storage.getTranscripts().any((other) => other.audioPath == audio)) {
      return;
    }
    final file = File(audio);
    if (await file.exists()) await file.delete();
  }

  /// A recording was renamed: its transcripts still have to find it.
  Future<void> audioMoved(String from, String to) async {
    for (final item in _storage.getTranscripts()) {
      if (item.audioPath != from) continue;
      await update(item.id, (transcript) => transcript.copyWith(audioPath: to));
    }
  }

  /// Marks where the voice seems to change, or takes the marks away.
  Future<void> guessSpeakers(String id, bool on) async {
    final before = find(id);
    if (before == null) return;
    var changes = List.filled(before.lines.length, false);
    if (on) {
      final audio = await _decoder.open(before.audioPath ?? '', jobId: id);
      try {
        changes = await guessSpeakerChanges(audio.path, [
          for (final line in before.lines)
            SpeechPiece(line.startMs, line.endMs),
        ]);
      } finally {
        await audio.release();
      }
    }
    await update(
      id,
      (transcript) => transcript.copyWith(
        speakersGuessed: on,
        lines: [
          for (final (index, line) in transcript.lines.indexed)
            line.copyWith(
              speakerChange: index < changes.length && changes[index],
            ),
        ],
      ),
    );
  }

  Future<Directory> _audioFolder() async =>
      Directory(p.join((await _documents()).path, 'audio'));

  Future<void> _run(String id) async {
    await _ready;
    final stored = _storage.getTranscript(id);
    if (stored == null) return;
    var saved = DateTime.now();
    Future<void> put(Transcript next, {bool now = true}) async {
      _live.value = next;
      if (!now && DateTime.now().difference(saved) < saveEvery) return;
      saved = DateTime.now();
      await _storage.saveTranscript(next);
    }

    await put(
      stored.copyWith(state: TranscriptState.running, problem: () => null),
    );
    final task = await _tasks.create(
      type: BackgroundTaskType.transcription,
      title: 'Transcribe ${stored.name}',
      phase: 'Reading the recording',
      source: stored.audioPath,
      metadata: {'transcriptId': id, 'modelId': stored.modelId},
    );
    final lease = await _keepAlive.acquire(
      'Transcribing ${stored.name}',
      'Reading the recording',
    );
    DecodedAudio? audio;
    SpeechRecognizer? recognizer;
    try {
      await _tasks.start(task.id, phase: 'Reading the recording');
      final model = speechModelById(stored.modelId);
      if (model == null ||
          !(await _models.installedSpeechModelIds()).contains(model.id)) {
        throw const _Stopped(TranscriptProblem.noModel);
      }
      audio = await _decoder.open(stored.audioPath ?? '', jobId: id);
      final pieces = await findSpeech(audio.path);
      final wav = SpeechWav.tryOpen(audio.path)!;
      if (pieces.isEmpty) throw const _Stopped(TranscriptProblem.noSpeech);
      await put(_live.value!.copyWith(durationMs: wav.durationMs));

      if (!_stop) {
        switch (await _makeRoom(model.sizeBytes)) {
          case SpeechRoom.busy:
            throw const _Stopped(TranscriptProblem.replyRunning);
          case SpeechRoom.tooSmall:
            throw const _Stopped(TranscriptProblem.lowMemory);
          case SpeechRoom.ready:
        }
        recognizer = await _loadRecognizer(
          model,
          await _models.speechModelFolder(model),
          stored.language,
        );
      }

      var failures = 0;
      for (final piece in pieces) {
        if (_stop) break;
        if (piece.startMs < _live.value!.doneMs) continue;
        String text;
        try {
          text = withoutLoops(
            await recognizer!.recognize(wav.samples(piece)),
          );
          failures = 0;
        } catch (error) {
          debugPrint('Speech piece at ${piece.startMs} ms failed: $error');
          text = notUnderstood;
          if (++failures == _failuresToStop) {
            // Going on later tries these pieces again.
            final lines = _live.value!.lines;
            final kept = lines.length - (_failuresToStop - 1);
            await put(
              _live.value!.copyWith(
                lines: lines.sublist(0, kept),
                doneMs: lines[kept].startMs,
              ),
            );
            throw const _Stopped(TranscriptProblem.engine);
          }
        }
        final current = _live.value!;
        await put(
          current.copyWith(
            doneMs: piece.endMs,
            lines: text.isEmpty
                ? null
                : [
                    ...current.lines,
                    TranscriptLine(
                      startMs: piece.startMs,
                      endMs: piece.endMs,
                      text: text,
                    ),
                  ],
          ),
          now: false,
        );
        final done = piece.endMs / wav.durationMs;
        final phase = '${transcriptTime(piece.endMs)} of '
            '${transcriptTime(wav.durationMs)}';
        lease.update(phase, progress: (done * 100).round());
        await _tasks.report(task.id, phase: phase, progress: done);
      }
      if (_stop) {
        await put(_live.value!.copyWith(state: TranscriptState.stopped));
        await _tasks.cancel(task.id);
        return;
      }
      // Speech was found, but none of it had words.
      if (_live.value!.isEmpty) {
        throw const _Stopped(TranscriptProblem.noSpeech);
      }
      await put(
        _live.value!.copyWith(
          state: TranscriptState.done,
          doneMs: wav.durationMs,
        ),
      );
      await _tasks.complete(task.id, phase: 'Transcript saved');
    } on AudioDecodeException catch (error) {
      if (error.problem == AudioProblem.cancelled) {
        await put(_live.value!.copyWith(state: TranscriptState.stopped));
        await _tasks.cancel(task.id);
      } else {
        await _fail(
          put,
          task.id,
          TranscriptProblem.values.byName(error.problem.name),
          error,
        );
      }
    } on _Stopped catch (error) {
      await _fail(put, task.id, error.problem, error.problem.name);
    } catch (error) {
      await _fail(put, task.id, TranscriptProblem.engine, error);
    } finally {
      await recognizer?.dispose();
      await audio?.release();
      await lease.release();
      _live.value = null;
    }
  }

  Future<void> _fail(
    Future<void> Function(Transcript next) put,
    String taskId,
    TranscriptProblem problem,
    Object details,
  ) async {
    await put(
      _live.value!.copyWith(
        state: TranscriptState.failed,
        problem: () => problem.name,
      ),
    );
    await _tasks.fail(
      taskId,
      message: 'The recording was not transcribed to its end.',
      action: 'Open the transcript to see why and to go on.',
      details: '$details',
    );
  }
}

class _Stopped implements Exception {
  const _Stopped(this.problem);
  final TranscriptProblem problem;
}
