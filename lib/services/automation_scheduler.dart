import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hive_ce/hive.dart';
import 'package:workmanager/workmanager.dart';

import '../core/constants/app_constants.dart';
import '../features/automations/domain/automation.dart';
import 'automation_checker.dart';
import 'automation_isolate_bridge.dart';
import 'network_gateway.dart';
import 'network_policy_service.dart';
import 'storage_service.dart';
import 'vector_store_service.dart';

const String automationCheckTaskName = 'blorple_automation_check';
const String automationTaskTag = 'blorple_automations';
const String automationNotificationChannelId = 'pocketllm_automations';
const String automationNotificationPayloadPrefix = 'automation:';

String automationUniqueWorkName(String automationId) =>
    'blorple_automation_$automationId';

String? parseAutomationIdFromPayload(String? payload) {
  if (payload == null) return null;
  if (!payload.startsWith(automationNotificationPayloadPrefix)) return null;
  final id =
      payload.substring(automationNotificationPayloadPrefix.length).trim();
  return id.isEmpty ? null : id;
}

/// Thin abstraction over `workmanager` so scheduling and cancellation can be
/// unit-tested cleanly without platform channels.
abstract class AutomationWorkmanagerBackend {
  Future<void> initialize(Function callbackDispatcher);

  Future<void> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    Map<String, dynamic>? inputData,
    Constraints? constraints,
    ExistingPeriodicWorkPolicy? existingWorkPolicy,
    String? tag,
  });

  Future<void> cancelByUniqueName(String uniqueName);

  Future<void> cancelByTag(String tag);
}

class PlatformWorkmanagerBackend implements AutomationWorkmanagerBackend {
  final Workmanager _workmanager;

  PlatformWorkmanagerBackend({Workmanager? workmanager})
      : _workmanager = workmanager ?? Workmanager();

  @override
  Future<void> initialize(Function callbackDispatcher) {
    return _workmanager.initialize(callbackDispatcher);
  }

  @override
  Future<void> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    Map<String, dynamic>? inputData,
    Constraints? constraints,
    ExistingPeriodicWorkPolicy? existingWorkPolicy,
    String? tag,
  }) {
    // Never pass foregroundServiceConfig: background checks are lightweight
    // HTTP/local comparisons and never run a foreground service or load models.
    return _workmanager.registerPeriodicTask(
      uniqueName,
      taskName,
      frequency: frequency,
      inputData: inputData,
      constraints: constraints,
      existingWorkPolicy: existingWorkPolicy,
      tag: tag,
    );
  }

  @override
  Future<void> cancelByUniqueName(String uniqueName) {
    return _workmanager.cancelByUniqueName(uniqueName);
  }

  @override
  Future<void> cancelByTag(String tag) {
    return _workmanager.cancelByTag(tag);
  }
}

/// Posts local notifications when a background check detects changes to
/// summarize in the foreground.
abstract class AutomationNotifier {
  Future<void> notifyChangesDetected({
    required Automation automation,
    required int changeCount,
  });

  Future<void> requestPermissionIfNeeded();
}

class LocalAutomationNotifier implements AutomationNotifier {
  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  void Function(String automationId)? _onSelectAutomation;

  LocalAutomationNotifier({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  bool get _isMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<String?> initializeForForeground({
    required void Function(String automationId) onSelectAutomation,
  }) async {
    _onSelectAutomation = onSelectAutomation;
    if (!_isMobilePlatform) return null;
    await _ensureInitialized();
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp == true) {
        return parseAutomationIdFromPayload(
          details?.notificationResponse?.payload,
        );
      }
    } catch (_) {}
    return null;
  }

  Future<bool> _ensureInitialized() async {
    if (_initialized) return true;
    if (!_isMobilePlatform) return false;
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('launcher_icon'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      final ok = await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (response) {
          final id = parseAutomationIdFromPayload(response.payload);
          if (id != null) {
            _onSelectAutomation?.call(id);
          }
        },
      );
      _initialized = ok != false;
      return _initialized;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Automation notifications init skipped: $e');
      }
      return false;
    }
  }

  @override
  Future<void> requestPermissionIfNeeded() async {
    if (!_isMobilePlatform) return;
    try {
      await _ensureInitialized();
      if (Platform.isAndroid) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      } else if (Platform.isIOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      }
    } catch (_) {
      // Never block creating or running an automation if notification
      // permission is denied or unavailable.
    }
  }

  @override
  Future<void> notifyChangesDetected({
    required Automation automation,
    required int changeCount,
  }) async {
    if (!_isMobilePlatform) return;
    final ready = await _ensureInitialized();
    if (!ready) return;
    final body = changeCount == 1
        ? '1 change to summarize'
        : '$changeCount changes to summarize';
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        automationNotificationChannelId,
        'Automations',
        channelDescription:
            'Notifications when a scheduled automation finds changes to summarize',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
      iOS: DarwinNotificationDetails(),
    );
    try {
      await _plugin.show(
        automation.id.hashCode & 0x7fffffff,
        automation.name,
        body,
        details,
        payload: '$automationNotificationPayloadPrefix${automation.id}',
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Automation notification skipped: $e');
      }
    }
  }
}

/// Schedules and cancels lightweight periodic change-check jobs via WorkManager.
///
/// No LLM model is ever loaded by scheduled jobs.
class AutomationScheduler {
  final AutomationWorkmanagerBackend _backend;
  final bool _isSupportedPlatform;
  bool _initialized = false;

  AutomationScheduler({
    AutomationWorkmanagerBackend? backend,
    bool? isSupportedPlatform,
  })  : _backend = backend ?? PlatformWorkmanagerBackend(),
        _isSupportedPlatform = isSupportedPlatform ??
            (!kIsWeb && (Platform.isAndroid || Platform.isIOS));

  bool get isSupportedPlatform => _isSupportedPlatform;

  Future<void> initialize() async {
    if (!_isSupportedPlatform || _initialized) return;
    await _backend.initialize(automationCallbackDispatcher);
    _initialized = true;
  }

  Future<void> scheduleAutomation(Automation automation) async {
    if (!_isSupportedPlatform) return;
    if (!automation.enabled) {
      await cancelAutomation(automation.id);
      return;
    }
    await initialize();
    final frequency =
        automation.schedule.interval < AutomationSchedule.minimumInterval
            ? AutomationSchedule.minimumInterval
            : automation.schedule.interval;
    final networkType = automation.source.type.usesNetwork
        ? (automation.schedule.wifiOnly
            ? NetworkType.unmetered
            : NetworkType.connected)
        : NetworkType.notRequired;

    await _backend.registerPeriodicTask(
      uniqueName: automationUniqueWorkName(automation.id),
      taskName: automationCheckTaskName,
      frequency: frequency,
      inputData: {'automationId': automation.id},
      constraints: Constraints(
        networkType: networkType,
        requiresBatteryNotLow: true,
      ),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      tag: automationTaskTag,
    );
  }

  Future<void> cancelAutomation(String automationId) async {
    if (!_isSupportedPlatform) return;
    await initialize();
    await _backend.cancelByUniqueName(automationUniqueWorkName(automationId));
  }

  Future<void> syncAll(List<Automation> automations) async {
    if (!_isSupportedPlatform) return;
    await initialize();
    for (final automation in automations) {
      if (automation.enabled) {
        await scheduleAutomation(automation);
      } else {
        await cancelAutomation(automation.id);
      }
    }
  }

  Future<void> cancelAll() async {
    if (!_isSupportedPlatform) return;
    await initialize();
    await _backend.cancelByTag(automationTaskTag);
  }
}

/// Top-level WorkManager entry point invoked in a background isolate.
///
/// Strictly check-only: fetches source metadata/text via [NetworkGateway]
/// (respecting Strict Offline), compares hashes/ETag/Last-Modified/item IDs,
/// queues pending runs, and posts a local notification. Never loads a model.
@pragma('vm:entry-point')
void automationCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName != automationCheckTaskName &&
        taskName != Workmanager.iOSBackgroundTask) {
      return true;
    }
    final automationId = inputData?['automationId'] as String?;
    if (await AutomationIsolateBridge.handOffToApp(automationId)) return true;
    return AutomationIsolateBridge.whileBusy(
      () => runBackgroundAutomationCheck(automationId: automationId),
    );
  });
}

/// Runs the lightweight background check pass for [automationId] (or all enabled
/// automations when [automationId] is null).
///
/// Exposed for unit testing with injected [storage], [checker], and [notifier].
Future<bool> runBackgroundAutomationCheck({
  String? automationId,
  StorageService? storage,
  VectorStoreService? vectorStore,
  AutomationChecker? checker,
  AutomationNotifier? notifier,
}) async {
  final manageStorageLifecycle =
      storage == null && !Hive.isBoxOpen(AppConstants.automationsBoxName);
  final activeStorage = storage ?? StorageService();
  final activeVectorStore = vectorStore ?? VectorStoreService();
  final activeNotifier = notifier ?? LocalAutomationNotifier();
  NetworkGateway? ownedGateway;

  try {
    if (storage == null) {
      await activeStorage.initForBackgroundCheck();
      NetworkPolicyService().init(activeStorage);
    }

    final targets = automationId != null && automationId.isNotEmpty
        ? [
            if (activeStorage.getAutomation(automationId) != null)
              activeStorage.getAutomation(automationId)!,
          ]
        : activeStorage
            .getAutomations()
            .where((a) => a.enabled)
            .toList(growable: false);

    if (targets.isEmpty) return true;

    final needsVectorStore =
        targets.any((a) => a.source.type == AutomationSourceType.projectFiles);
    if (needsVectorStore && vectorStore == null) {
      await activeVectorStore.init();
    }

    final activeChecker = checker ??
        AutomationChecker(
          gateway: ownedGateway = NetworkGateway(),
          storage: activeStorage,
          vectorStore: needsVectorStore ? activeVectorStore : vectorStore,
        );

    for (final automation in targets) {
      if (!automation.enabled) continue;
      final outcome = await activeChecker.check(automation);
      final updated = activeChecker.applyCheckOutcome(automation, outcome);
      await activeStorage.saveAutomation(updated, log: false);

      if (outcome.status == AutomationCheckStatus.changed &&
          updated.pendingRun != null) {
        await activeNotifier.notifyChangesDetected(
          automation: updated,
          changeCount: updated.pendingRun!.changeCount,
        );
      }
    }
    return true;
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Background automation check failed: $e');
    }
    return false;
  } finally {
    ownedGateway?.close();
    if (manageStorageLifecycle) {
      try {
        await Hive.close();
      } catch (_) {}
    }
  }
}
