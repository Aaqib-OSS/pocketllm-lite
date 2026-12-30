import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'blorple_provider.dart';
import 'domain/phone_action.dart';
import 'domain/phone_guard.dart';
import 'domain/phone_record.dart';
import 'domain/task_words.dart';
import 'l10n/app_localizations.dart';
import 'services/phone_agent.dart';
import 'services/phone_channel.dart';
import 'services/phone_history.dart';
import 'services/voice.dart';
import 'settings.dart';

final phoneChannelProvider = Provider<PhoneChannel>((ref) => PhoneChannel());

/// Whether the service is switched on in Android. Refreshed when the app comes
/// back to the front.
final phoneIsOnProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(phoneChannelProvider).isOn(),
);

class PhoneControlState {
  const PhoneControlState({
    this.agreed = false,
    this.mode = PhoneMode.ask,
    this.modelId,
    this.sendImages = false,
    this.slow = false,
    this.readAloud = false,
    this.checkUpdates = true,
    this.apps = const {},
    this.running = false,
    this.steps = const [],
    this.result,
  });

  /// The user read what phone control does and turned it on.
  final bool agreed;
  final PhoneMode mode;

  /// Null uses the model of Blorple's chat.
  final String? modelId;
  final bool sendImages;

  /// Shows each step longer.
  final bool slow;
  final bool readAloud;
  final bool checkUpdates;

  /// Apps the user decided about: allowed, never, or null to be asked.
  final Map<String, bool?> apps;

  /// Yes, no, or null to ask.
  bool? accessFor(String package) => apps.containsKey(package)
      ? apps[package]
      : PhoneGuard.isBlockedByDefault(package)
          ? false
          : null;
  final bool running;
  final List<String> steps;
  final PhoneTaskResult? result;

  PhoneControlState copyWith({
    bool? agreed,
    PhoneMode? mode,
    String? modelId,
    bool? sendImages,
    bool? slow,
    bool? readAloud,
    bool? checkUpdates,
    Map<String, bool?>? apps,
    bool? running,
    List<String>? steps,
    PhoneTaskResult? Function()? result,
  }) =>
      PhoneControlState(
        agreed: agreed ?? this.agreed,
        mode: mode ?? this.mode,
        modelId: modelId ?? this.modelId,
        sendImages: sendImages ?? this.sendImages,
        slow: slow ?? this.slow,
        readAloud: readAloud ?? this.readAloud,
        checkUpdates: checkUpdates ?? this.checkUpdates,
        apps: apps ?? this.apps,
        running: running ?? this.running,
        steps: steps ?? this.steps,
        result: result == null ? this.result : result(),
      );
}

class PhoneControlNotifier extends Notifier<PhoneControlState> {
  static const _agreedKey = 'agreed';
  static const _modeKey = 'mode';
  static const _modelKey = 'model';
  static const _imagesKey = 'send_images';
  static const _slowKey = 'slow';
  static const _aloudKey = 'read_aloud';
  static const _updatesKey = 'check_updates';
  static const _appsKey = 'apps';

  PhoneAgent? _agent;
  Completer<void>? _stopped;

  @override
  PhoneControlState build() {
    final settings = ref.read(settingsProvider);
    ref.onDispose(() => _agent?.stop());
    final bars =
        ref.read(phoneChannelProvider).bars.listen((_) => unawaited(_warmUp()));
    ref.onDispose(bars.cancel);
    return PhoneControlState(
      agreed: settings.getBool(_agreedKey) ?? false,
      mode: PhoneMode.values.asNameMap()[settings.getString(_modeKey)] ??
          PhoneMode.ask,
      modelId: settings.getString(_modelKey),
      sendImages: settings.getBool(_imagesKey) ?? false,
      slow: settings.getBool(_slowKey) ?? false,
      readAloud: settings.getBool(_aloudKey) ?? false,
      checkUpdates: settings.getBool(_updatesKey) ?? true,
      apps: {
        for (final app
            in (jsonDecode(settings.getString(_appsKey) ?? '{}') as Map)
                .entries)
          app.key as String: app.value as bool?,
      },
    );
  }

  Future<void> setAgreed(bool value) async {
    if (!value) stop();
    state = state.copyWith(agreed: value);
    await ref.read(settingsProvider).setBool(_agreedKey, value);
  }

  Future<void> setMode(PhoneMode mode) async {
    state = state.copyWith(mode: mode);
    await ref.read(settingsProvider).setString(_modeKey, mode.name);
  }

  Future<void> setModel(String id) async {
    state = state.copyWith(modelId: id);
    await ref.read(settingsProvider).setString(_modelKey, id);
  }

  Future<void> setSendImages(bool value) async {
    state = state.copyWith(sendImages: value);
    await ref.read(settingsProvider).setBool(_imagesKey, value);
  }

  Future<void> setSlow(bool value) async {
    state = state.copyWith(slow: value);
    await ref.read(settingsProvider).setBool(_slowKey, value);
  }

  Future<void> setReadAloud(bool value) async {
    state = state.copyWith(readAloud: value);
    await ref.read(settingsProvider).setBool(_aloudKey, value);
  }

  Future<void> setCheckUpdates(bool value) async {
    state = state.copyWith(checkUpdates: value);
    await ref.read(settingsProvider).setBool(_updatesKey, value);
  }

  /// Remembers a decision about an app; null asks again next time.
  Future<void> setApp(String package, bool? allowed) async {
    final apps = {...state.apps}..remove(package);
    if (allowed != null || PhoneGuard.isBlockedByDefault(package)) {
      apps[package] = allowed;
    }
    state = state.copyWith(apps: apps);
    await ref.read(settingsProvider).setString(_appsKey, jsonEncode(apps));
  }

  void stop() {
    if (_stopped case final stopped? when !stopped.isCompleted) {
      stopped.complete();
    }
    _agent?.stop();
  }

  /// Tells the user when they gave the task by voice and this app is hidden.
  Future<void> _notStarted(Locale locale) async {
    try {
      await ref
          .read(phoneChannelProvider)
          .end(lookupAppLocalizations(locale).phoneNotReady, ok: false);
    } on PhoneException {
      // Phone control is off, so nothing waits for a word.
    }
  }

  /// How [task] went when it last worked.
  Future<PhoneKnown> _known(String task) async {
    final last = (await ref.read(phoneHistoryProvider.future))
        .where(
          (r) => r.result?.end == PhoneTaskEnd.done && isSameTask(r.task, task),
        )
        .firstOrNull;
    return PhoneKnown(
      steps: last?.steps ?? const [],
      ending: last?.ending,
      answer: last?.result?.text ?? '',
    );
  }

  /// Gets the model ready while the user still speaks or types.
  Future<void> _warmUp() async {
    if (!state.agreed || state.running || _warming) return;
    _warming = true;
    try {
      final link = ref.read(blorpleLinkProvider);
      if (!link.isConnected) {
        await ref.read(blorpleProvider.notifier).connect(quietly: true);
      }
      final model = modelFor(state.modelId, ref.read(blorpleProvider).models);
      if (!link.isConnected || model == null || state.running) return;
      await link.warmUp(model, system: PhoneAgent.systemPrompt(state.mode));
    } finally {
      _warming = false;
    }
  }

  var _warming = false;

  /// Does [task] without a model when it is one small thing.
  Future<String?> _quick(String task) async {
    try {
      return await ref.read(phoneChannelProvider).quick(task);
    } on PhoneException {
      return null; // The task itself says what is wrong.
    }
  }

  /// Someone who said the task from [afar] hears questions and the result.
  Future<void> start(String task, Locale locale, {bool afar = false}) async {
    if (state.running || task.trim().isEmpty) return;
    if (!state.agreed) return _notStarted(locale);
    state = state.copyWith(running: true, steps: const [], result: () => null);
    final stopped = _stopped = Completer<void>();
    final events = ref.read(phoneChannelProvider).events.listen((event) {
      if (event is PhoneStopped) stop();
    });
    // Here, so that the task itself is not found.
    final known = _known(task);
    var record = PhoneRecord(at: DateTime.now(), task: task.trim());
    // After every line, so that a closed app does not lose what was done.
    void keep(PhoneRecord now) =>
        unawaited(ref.read(phoneHistoryProvider.notifier).put(record = now));
    if (await _quick(task) case final done?) {
      unawaited(events.cancel());
      final result = PhoneTaskResult(PhoneTaskEnd.done, done);
      keep(record.copyWith(result: result));
      state = state.copyWith(running: false, result: () => result);
      if (afar || state.readAloud) {
        unawaited(ref.read(readAloudProvider).say(done, locale));
      }
      return;
    }
    // The models known so far will do; what changed meanwhile comes later.
    // Otherwise it can take a while, and the user can stop it.
    final blorple = ref.read(blorpleProvider.notifier);
    if (ref.read(blorpleLinkProvider).isConnected &&
        ref.read(blorpleProvider).models.isNotEmpty) {
      unawaited(blorple.refresh());
    } else {
      await Future.any([blorple.connect(), stopped.future]);
    }
    unawaited(events.cancel());
    if (stopped.isCompleted) {
      state = state.copyWith(running: false);
      return;
    }
    final model = modelFor(state.modelId, ref.read(blorpleProvider).models);
    if (model == null) {
      state = state.copyWith(running: false);
      return _notStarted(locale);
    }
    keep(record);
    final agent = _agent = PhoneAgent(
      phone: ref.read(phoneChannelProvider),
      known: known,
      model: (system, messages, {required think}) =>
          ref.read(blorpleLinkProvider).ask(
                model,
                think: think,
                system: system,
                messages: model.isAgent ? messages : [messages.last],
                format: PhonePlan.jsonSchema,
              ),
      l10n: lookupAppLocalizations(locale),
      accessFor: (package) => state.accessFor(package),
      rememberAccess: setApp,
      sendImages: state.sendImages && model.vision,
      brief: !model.leavesDevice && !model.isAgent,
      remembers: model.isAgent,
      slow: state.slow,
      mode: state.mode,
      readSteps: state.readAloud,
      readAloud: state.readAloud || afar
          ? (text) => unawaited(ref.read(readAloudProvider).say(text, locale))
          : null,
      onEntry: (entry) =>
          keep(record.copyWith(entries: [...record.entries, entry])),
      onLine: (line) => state = state.copyWith(steps: [...state.steps, line]),
    );
    final result = await agent.run(task.trim());
    _agent = null;
    keep(
      record.copyWith(
        steps: agent.learned,
        ending: agent.ending,
        result: result,
      ),
    );
    state = state.copyWith(running: false, result: () => result);
  }
}

final phoneControlProvider =
    NotifierProvider<PhoneControlNotifier, PhoneControlState>(
  PhoneControlNotifier.new,
);
