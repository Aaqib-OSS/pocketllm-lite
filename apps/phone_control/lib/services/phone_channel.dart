import 'dart:async';

import 'package:blorple_shared/app_finder.dart';
import 'package:flutter/services.dart';

import '../domain/phone_action.dart';
import '../domain/phone_screen.dart';

/// Something that happened on the phone while a task runs.
sealed class PhoneEvent {
  const PhoneEvent();
}

/// Stop was tapped, the screen was locked or the service was switched off.
class PhoneStopped extends PhoneEvent {
  const PhoneStopped();
}

/// The user took the phone over, or handed it back.
class PhonePaused extends PhoneEvent {
  const PhonePaused({required this.on});
  final bool on;
}

/// The user typed a new instruction in the bar.
class PhoneSaid extends PhoneEvent {
  const PhoneSaid(this.text);
  final String text;
}

/// The Android side refused or could not do something.
class PhoneException implements Exception {
  const PhoneException(this.code, this.message);
  final String code;
  final String message;

  @override
  String toString() => message;
}

/// When a reading comes with a picture of the screen.
enum PhoneImage {
  never,

  /// When the list of controls says too little about the screen.
  whenNeeded,
  always,
}

/// Reads and controls the phone. The real one is [PhoneChannel].
abstract interface class Phone {
  Stream<PhoneEvent> get events;
  Future<Map<String, String>> apps();

  /// The app the user has for a kind of thing, such as `browser`.
  Future<String?> usualApp(String kind);
  Future<void> begin({
    required Set<String> blocked,
    bool slow = false,
  });

  /// Ends the task and leaves [text] on the bar, marked as done or failed.
  Future<void> end(String text, {required bool ok});
  Future<PhoneScreen> read({PhoneImage image = PhoneImage.never});

  /// Does something small that needs no model, such as a timer or the light,
  /// and says how it went. Null when [task] is something else.
  Future<String?> quick(String task);

  /// Waits until something happens on the screen that was read last, for
  /// [most] at the longest. False when nothing did.
  Future<bool> changed(Duration most);

  /// Sends the pointer ahead to a control on [screen] that will be used next.
  void aim(PhoneScreen screen, int element);

  /// Does [action] on [screen]. With [next] it answers with the screen after
  /// it, unless that cannot be read.
  Future<PhoneScreen?> act(
    PhoneAction action,
    PhoneScreen screen, {
    PhoneImage? next,
  });

  /// Opens an app and answers with its screen, unless that cannot be read.
  Future<(AppOpened, PhoneScreen?)> open(
    String package, {
    String search = '',
    PhoneImage next = PhoneImage.never,
  });
  Future<void> say(String text);

  /// Shows a question the user answers in words, which arrive as [PhoneSaid].
  Future<void> askInWords(String text);

  /// Shows [text] with [answers] and returns the index tapped, or -1.
  /// The control it is [about] is outlined and stays visible.
  Future<int> ask(String text, List<String> answers, {int? about});
}

class PhoneChannel implements Phone {
  PhoneChannel() {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'stopped':
          _events.add(const PhoneStopped());
        case 'paused':
          _events.add(const PhonePaused(on: true));
        case 'resumed':
          _events.add(const PhonePaused(on: false));
        case 'said':
          _events.add(PhoneSaid(call.arguments as String));
        case 'task' || 'history':
          _calls.add(null);
        case 'bar':
          _bars.add(null);
      }
    });
  }

  static const _channel = MethodChannel('blorple_control/phone');
  final _events = StreamController<PhoneEvent>.broadcast();
  final _calls = StreamController<void>.broadcast();

  final _bars = StreamController<void>.broadcast();

  /// The bar opened, so a task can come at any moment.
  Stream<void> get bars => _bars.stream;

  /// Speaks up when [takeTask] or [takeHistory] has something.
  Stream<void> get calls => _calls.stream;

  /// The task the user gave outside this app, once. Someone who said it from
  /// `afar` hears the answers.
  Future<({String text, bool afar})?> takeTask() async {
    final task = await _call<Map<Object?, Object?>>('takeTask');
    return task == null
        ? null
        : (text: task['text']! as String, afar: task['afar']! as bool);
  }

  /// Whether another app asked for the list of past tasks, once.
  Future<bool> takeHistory() async => await _call<bool>('takeHistory') ?? false;

  /// Whether it listens now, with the light and the words over this app. What
  /// the user says arrives through [calls].
  Future<bool> listen() async {
    try {
      return await _channel.invokeMethod<bool>('listen') ?? false;
    } on MissingPluginException {
      return false; // not Android
    }
  }

  /// Whether the button at the edge of the screen shows, after setting it to
  /// [on] if that is given.
  Future<bool> sideButton([bool? on]) async {
    try {
      return await _channel.invokeMethod<bool>('sideButton', on) ?? false;
    } on MissingPluginException {
      return false; // not Android
    }
  }

  /// Whether pressing both volume buttons opens the bar, after setting it to
  /// [on] if that is given.
  Future<bool> volumeKeys([bool? on]) async {
    try {
      return await _channel.invokeMethod<bool>('volumeKeys', on) ?? false;
    } on MissingPluginException {
      return false; // not Android
    }
  }

  /// Whether phone control switches itself off when one of the banking apps
  /// opens, after setting it to [on] with those [apps] if that is given.
  Future<bool> stepAside({bool? on, List<String> apps = const []}) async =>
      await _call<bool>('stepAside', {'on': on, 'apps': apps}) ?? false;

  /// Asks to show the notification that leads back after stepping aside.
  Future<void> allowNotes() => _call('allowNotes');

  /// Whether Android lets an app offer its tile for Quick Settings.
  Future<bool> canOfferTile() async =>
      await _call<bool>('canOfferTile') ?? false;

  Future<void> offerTile() => _call('offerTile');

  /// Opens the settings where the user picks the phone's assistant.
  Future<void> chooseAssistant() => _call('chooseAssistant');

  @override
  Stream<PhoneEvent> get events => _events.stream;

  Future<T?> _call<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw PhoneException(e.code, e.message ?? 'That did not work.');
    }
  }

  /// Whether the switch in Android's Accessibility settings is on.
  Future<bool> isOn() async => await _call<bool>('isOn') ?? false;

  Future<void> openSettings() => _call('openSettings');

  /// Switches the service off in Android as well.
  Future<void> turnOff() => _call('turnOff');

  Future<void> openAppInfo() => _call('openAppInfo');

  @override
  Future<Map<String, String>> apps() async {
    final list = await _call<List<Object?>>('apps') ?? const [];
    return {
      for (final app in list.cast<Map<Object?, Object?>>())
        app['package']! as String: app['label']! as String,
    };
  }

  @override
  Future<String?> usualApp(String kind) => _call('usualApp', {'kind': kind});

  @override
  Future<void> begin({
    required Set<String> blocked,
    bool slow = false,
  }) =>
      _call('begin', {
        'blocked': blocked.toList(),
        'slow': slow,
      });

  @override
  Future<void> end(String text, {required bool ok}) =>
      _call('end', {'text': text, 'ok': ok});

  @override
  Future<PhoneScreen> read({PhoneImage image = PhoneImage.never}) async =>
      PhoneScreen.fromMap((await _call('read', {'image': image.name}))!);

  @override
  Future<String?> quick(String task) => _call('quick', {'text': task});

  @override
  Future<bool> changed(Duration most) async =>
      await _call<bool>('changed', {'most': most.inMilliseconds}) ?? false;

  @override
  void aim(PhoneScreen screen, int element) => unawaited(
        _call<void>('aim', {'screen': screen.id, 'element': element})
            // Only for the eye: the step itself says when something is wrong.
            .catchError((Object _) {}, test: (e) => e is PhoneException),
      );

  static PhoneScreen? _screenIn(Map<Object?, Object?>? answer) =>
      answer?['screen'] is Map
          ? PhoneScreen.fromMap(answer!['screen']! as Map<Object?, Object?>)
          : null;

  @override
  Future<PhoneScreen?> act(
    PhoneAction action,
    PhoneScreen screen, {
    PhoneImage? next,
  }) async =>
      _screenIn(
        await _call('act', {
          'type': action.type.name,
          'screen': screen.id,
          'element': action.element,
          'text': action.text,
          'submit': action.enter,
          'direction': action.direction,
          'next': next?.name,
        }),
      );

  @override
  Future<(AppOpened, PhoneScreen?)> open(
    String package, {
    String search = '',
    PhoneImage next = PhoneImage.never,
  }) async {
    final answer = await _call<Map<Object?, Object?>>('act', {
      'type': 'open',
      'package': package,
      'search': search,
      'next': next.name,
    });
    return (
      AppOpened.values.asNameMap()[answer?['opened']] ?? AppOpened.opened,
      _screenIn(answer),
    );
  }

  @override
  Future<void> say(String text) => _call('say', {'text': text});

  @override
  Future<void> askInWords(String text) => _call('askInWords', {'text': text});

  @override
  Future<int> ask(String text, List<String> answers, {int? about}) async =>
      await _call<int>(
        'ask',
        {'text': text, 'answers': answers, 'about': about},
      ) ??
      -1;
}
