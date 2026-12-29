import 'package:blorple_shared/app_finder.dart';
import 'package:flutter/services.dart';

export 'package:blorple_shared/app_finder.dart';

/// Opens another app's own screen for something the model asked for. Every
/// method only opens that screen with the values filled in; the person still
/// finishes the action there (presses call, saves the alarm).
abstract class IntentActionService {
  /// Opens the clock app's timer screen. Returns false when no app handles it.
  Future<bool> setTimer({required int seconds, String label = ''});

  Future<bool> setAlarm({
    required int hour,
    required int minute,
    String label = '',
  });

  Future<bool> openMap(String query);

  /// Opens the dialer with [number] typed in. It never places the call.
  Future<bool> dial(String number);

  /// Every app with a launcher icon: package to name. Stays on the phone.
  Future<Map<String, String>> apps();

  /// Opens the app, on the results for [search] if it takes searches.
  Future<AppOpened> openApp(String package, {String search = ''});

  /// Opens the list of past tasks in the Phone Control app.
  Future<bool> openPhoneHistory();

  /// Whether the user turned the Phone Control app on in Android's settings.
  Future<bool> phoneControlIsOn();
}

class PlatformIntentActionService implements IntentActionService {
  static const _channel = MethodChannel('pocketllm_lite/intents');

  Future<bool> _call(String method, Map<String, Object?> args) async {
    try {
      return await _channel.invokeMethod<bool>(method, args) ?? false;
    } on MissingPluginException {
      return false; // not Android
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> setTimer({required int seconds, String label = ''}) =>
      _call('setTimer', {'seconds': seconds, 'label': label});

  @override
  Future<bool> setAlarm({
    required int hour,
    required int minute,
    String label = '',
  }) => _call('setAlarm', {'hour': hour, 'minute': minute, 'label': label});

  @override
  Future<bool> openMap(String query) => _call('openMap', {'query': query});

  @override
  Future<bool> dial(String number) => _call('dial', {'number': number});

  @override
  Future<bool> openPhoneHistory() => _call('openPhoneHistory', const {});

  @override
  Future<bool> phoneControlIsOn() => _call('phoneControlIsOn', const {});

  @override
  Future<Map<String, String>> apps() async {
    try {
      final list = await _channel.invokeListMethod<Object?>('apps') ?? const [];
      return {
        for (final app in list.cast<Map<Object?, Object?>>())
          app['package']! as String: app['label']! as String,
      };
    } on MissingPluginException {
      return const {}; // not Android
    }
  }

  @override
  Future<AppOpened> openApp(String package, {String search = ''}) async {
    final outcome = await _channel.invokeMethod<String>('openApp', {
      'package': package,
      'search': search,
    });
    return AppOpened.values.asNameMap()[outcome] ?? AppOpened.none;
  }
}

/// Which model-callable tools open other apps. They are off until the person
/// turns each one on in Settings, and each use still asks for confirmation.
class IntentToolCatalog {
  static const setTimer = 'set_timer';
  static const setAlarm = 'set_alarm';
  static const searchMaps = 'search_maps';
  static const dialNumber = 'dial_number';
  static const openApp = 'open_app';

  static const names = {setTimer, setAlarm, searchMaps, dialNumber, openApp};

  static const descriptions = {
    setTimer: 'Open the clock app with a timer ready to start.',
    setAlarm: 'Open the clock app with an alarm ready to save.',
    searchMaps: 'Open your maps app searching for a place.',
    dialNumber:
        'Open the phone dialer with a number typed in. It never '
        'places the call.',
    openApp: 'Open an app and search for something in it.',
  };

  static const titles = {
    setTimer: 'Set a timer',
    setAlarm: 'Set an alarm',
    searchMaps: 'Search maps',
    dialNumber: 'Dial a number',
    openApp: 'Open an app',
  };
}
