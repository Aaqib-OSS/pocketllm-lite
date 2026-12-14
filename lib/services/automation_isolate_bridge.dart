import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

/// Keeps the WorkManager background isolate and the app isolate from using the
/// Hive boxes at the same time (Hive is not safe across isolates, and both can
/// live in one process).
///
/// While the app is running, a background check is handed to it. Otherwise the
/// background isolate marks itself busy and a starting app waits for it.
class AutomationIsolateBridge {
  static const String uiPortName = 'blorple_automation_ui';
  static const String backgroundPortName = 'blorple_automation_background';

  static ReceivePort? _requests;

  /// App side: claims the boxes. Call before opening them.
  static Future<void> claimForApp({
    Duration backgroundTimeout = const Duration(seconds: 8),
  }) async {
    _requests?.close();
    final requests = _requests = ReceivePort();
    IsolateNameServer.removePortNameMapping(uiPortName);
    IsolateNameServer.registerPortWithName(requests.sendPort, uiPortName);
    final waited = Stopwatch()..start();
    while (IsolateNameServer.lookupPortByName(backgroundPortName) != null &&
        waited.elapsed < backgroundTimeout) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    // Left over from a background isolate that was stopped mid-check.
    IsolateNameServer.removePortNameMapping(backgroundPortName);
  }

  /// App side: runs [onCheck] for checks handed over by the background job.
  /// Requests that arrived during startup are delivered here too.
  static void listen(Future<void> Function(String? automationId) onCheck) {
    _requests?.listen((message) {
      if (message is! List || message.length != 2) return;
      final reply = message[0];
      if (reply is! SendPort) return;
      reply.send(true);
      unawaited(onCheck(message[1] as String?));
    });
  }

  /// Background side: true when the running app accepted the check.
  static Future<bool> handOffToApp(
    String? automationId, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final app = IsolateNameServer.lookupPortByName(uiPortName);
    if (app == null) return false;
    final reply = ReceivePort();
    try {
      app.send([reply.sendPort, automationId]);
      return await reply.first.timeout(timeout) == true;
    } on TimeoutException {
      return false; // The app's isolate is gone; its mapping was left behind.
    } finally {
      reply.close();
    }
  }

  /// Background side: runs [check] while marked as using the boxes.
  static Future<T> whileBusy<T>(Future<T> Function() check) async {
    final busy = ReceivePort();
    IsolateNameServer.removePortNameMapping(backgroundPortName);
    IsolateNameServer.registerPortWithName(busy.sendPort, backgroundPortName);
    try {
      return await check();
    } finally {
      IsolateNameServer.removePortNameMapping(backgroundPortName);
      busy.close();
    }
  }
}
