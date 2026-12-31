import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/utils/chat_images.dart';
import '../../../core/avatar/inkfolk/inkfolk.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers.dart';
import '../../../core/router.dart';
import '../../../models/local_model.dart';
import '../../../providers/model_manager_provider.dart';
import '../../../services/generation_pipeline.dart';
import '../../../services/inference_service.dart';
import '../../../services/tool_calling_service.dart';
import '../../../services/tool_permission_store.dart';
import '../../chat/domain/models/chat_message.dart';
import '../../chat/domain/models/tool_call_record.dart';
import '../../chat/presentation/providers/chat_provider.dart';
import '../domain/code_models.dart';
import '../presentation/widgets/pairing_confirm_dialog.dart';
import '../services/agents/acp_engine.dart';
import '../services/agents/agent_tool_records.dart';
import '../services/agents/agent_engine.dart';
import '../services/agents/claude_agent_engine.dart';
import '../services/agents/codex_engine.dart';
import '../services/agents/pi_engine.dart';
import '../services/bridge_client.dart';
import '../services/bridge_pairing_service.dart';
import '../services/code_bridge_tools.dart';
import '../domain/agent_environment_brief.dart';
import '../services/agent_chat_inference_service.dart';
import '../services/command_safety_guard.dart';
import '../../chat/presentation/providers/reported_context_provider.dart';

typedef AgentEngineFactory = AgentEngine Function(
  CodeEngineKind kind,
  LocalBridgeClient client,
);

final agentEngineFactoryProvider = Provider<AgentEngineFactory>((ref) {
  return (kind, client) => switch (kind) {
        CodeEngineKind.agy ||
        CodeEngineKind.opencode ||
        CodeEngineKind.gemini ||
        CodeEngineKind.qwen =>
          AcpEngine(client: client, kind: kind),
        CodeEngineKind.pi => PiEngine(client: client),
        CodeEngineKind.codex => CodexEngine(client: client),
        CodeEngineKind.claude => ClaudeAgentEngine(client: client),
        CodeEngineKind.local =>
          throw StateError('Local engine does not use AgentEngine'),
      };
});

/// Chat backend for signed-in coding agents (model ids `agent:<engine>:<id>`).
final agentChatInferenceServiceProvider =
    Provider<AgentChatInferenceService>((ref) => _agentService(ref));

/// The same agents for connected apps: a session of their own, no tools, and
/// nothing recorded in the open chat.
final connectedAppsAgentProvider = Provider<AgentChatInferenceService>(
  (ref) => _agentService(ref, forConnectedApps: true),
);

AgentChatInferenceService _agentService(
  Ref ref, {
  bool forConnectedApps = false,
}) {
  final service = AgentChatInferenceService(
    refuseTools: forConnectedApps,
    resolveTarget: (kind) async {
      final strictOffline = ref.read(storageServiceProvider).getSetting(
                AppConstants.strictOfflineModeKey,
                defaultValue: false,
              ) ==
          true;
      if (strictOffline) {
        throw InferenceError(
          'Strict Offline is on. Turn it off to use ${kind.displayName}.',
        );
      }
      if (!ref.read(cloudAgentConsentsProvider.notifier).hasConsent(kind)) {
        throw InferenceError(
          'Allow ${kind.displayName} first: pick it again in the model list.',
        );
      }
      final device = ref.read(codeDevicesProvider).activeDevice;
      if (device == null) {
        throw const InferenceError(
          'No Termux bridge is paired. Pair one in Code mode first.',
        );
      }
      if (!device.isConnected) {
        throw const InferenceError(
          'The Termux bridge is not reachable. Open Termux and try again.',
        );
      }
      final token = await ref
          .read(codeDevicesProvider.notifier)
          .tokenForDevice(device.id);
      if (token == null || token.isEmpty) {
        throw const InferenceError(
          'The bridge token is missing. Pair the bridge again.',
        );
      }
      final defaults =
          ref.read(agentDefaultsProvider.notifier).defaultsFor(kind);
      final folder = defaults.workingFolder;
      final cwd = (folder != null && folder.isNotEmpty)
          ? folder
          : ((device.workspaceRoot ?? '').isNotEmpty
              ? device.workspaceRoot!
              : '.');
      return (device: device, token: token, cwd: cwd);
    },
    createEngine: (kind) => ref.read(agentEngineFactoryProvider)(
      kind,
      ref.read(localBridgeClientProvider),
    ),
    reasoningLevelFor: (kind) => ref
        .read(agentDefaultsProvider.notifier)
        .defaultsFor(kind)
        .reasoningLevel,
    onAgentEvent: (device, kind, event) {
      if (forConnectedApps) return;
      final tasks = ref.read(agentCommandTasksProvider.notifier);
      switch (event) {
        case AgentUsageUpdated(:final usage):
          final chat = ref.read(chatProvider);
          ref.read(reportedContextProvider.notifier).record(
                chat.currentSessionId,
                chat.selectedModel,
                ReportedContext(
                  usedTokens: usage.usedTokens,
                  contextWindow: usage.contextWindow,
                ),
              );
        case AgentToolCallEvent():
          ref
              .read(chatProvider.notifier)
              .recordAgentToolCall(event, appName: kind.displayName);
          tasks.recordAgentToolCall(
            deviceId: device.id,
            deviceName: device.name,
            backend: device.backend,
            sessionId: 'chat',
            engine: kind,
            event: event,
          );
        case AgentHistoryGap():
          tasks.markSessionGap(device.id, 'chat');
        case AgentTurnCompleted(:final stopReason):
          tasks.settleSessionTurn(
            device.id,
            'chat',
            cancelled: stopReason == 'cancelled',
          );
        case AgentProcessExited():
          tasks.markSessionExited(device.id, 'chat');
        case AgentErrorEvent():
          tasks.settleSessionTurn(device.id, 'chat', failed: true);
        default:
          break;
      }
    },
  );
  ref.onDispose(() => service.unloadModel(''));
  return service;
}

final localBridgeClientProvider = Provider<LocalBridgeClient>((ref) {
  final client = LocalBridgeClient();
  ref.onDispose(client.close);
  return client;
});

final bridgePairingChannelProvider = Provider<BridgePairingChannel>((ref) {
  final channel = BridgePairingChannel();
  ref.onDispose(channel.dispose);
  return channel;
});

/// Per-vendor consent map for cloud coding agents (off by default).
class CloudAgentConsentsNotifier extends Notifier<Map<String, bool>> {
  @override
  Map<String, bool> build() {
    try {
      final raw = ref
          .read(storageServiceProvider)
          .getSetting(AppConstants.cloudAgentConsentsKey);
      if (raw is Map) {
        return {
          for (final entry in raw.entries)
            entry.key.toString(): entry.value == true,
        };
      }
    } catch (_) {}
    return const {};
  }

  bool hasConsent(CodeEngineKind kind) {
    if (!kind.isCloud) return true;
    return state[kind.wireId] == true;
  }

  Future<void> setConsent(CodeEngineKind kind, bool granted) async {
    if (!kind.isCloud) return;
    final next = Map<String, bool>.from(state)..[kind.wireId] = granted;
    state = next;
    try {
      await ref
          .read(storageServiceProvider)
          .saveSetting(AppConstants.cloudAgentConsentsKey, next);
    } catch (_) {}
  }
}

final cloudAgentConsentsProvider =
    NotifierProvider<CloudAgentConsentsNotifier, Map<String, bool>>(
  CloudAgentConsentsNotifier.new,
);

/// Persisted last-known model list per cloud agent engine so the model sheet
/// renders immediately even before a bridge session connects.
class CachedAgentModelsNotifier
    extends Notifier<Map<String, List<AgentModelOption>>> {
  @override
  Map<String, List<AgentModelOption>> build() {
    try {
      final raw = ref
          .read(storageServiceProvider)
          .getSetting(AppConstants.cloudAgentCatalogCacheKey);
      if (raw is Map) {
        final out = <String, List<AgentModelOption>>{};
        for (final entry in raw.entries) {
          final list = entry.value;
          if (list is List) {
            final models = [
              for (final item in list)
                if (item is Map)
                  // Lists cached by older builds keep the agent's own prefix
                  // ("OpenCode/…"); drop it the same way the engine now does.
                  () {
                    final json = Map<String, dynamic>.from(item);
                    final model = AgentModelOption.fromJson(json);
                    final title = model.engine.modelTitle(model.name);
                    return title == model.name
                        ? model
                        : AgentModelOption.fromJson({...json, 'name': title});
                  }(),
            ];
            out[entry.key.toString()] =
                entry.key.toString() == CodeEngineKind.claude.wireId
                    ? relabelClaudeModels(models)
                    : models;
          }
        }
        return out;
      }
    } catch (_) {}
    return const {};
  }

  List<AgentModelOption> modelsFor(CodeEngineKind kind) {
    final cached = state[kind.wireId];
    if (cached != null && cached.isNotEmpty) return cached;
    if (kind == CodeEngineKind.claude) return ClaudeAgentEngine.cliAliases;
    return const [];
  }

  Future<void> clearModels(CodeEngineKind kind) async {
    if (!state.containsKey(kind.wireId)) return;
    final next = Map<String, List<AgentModelOption>>.from(state)
      ..remove(kind.wireId);
    state = next;
    try {
      final serialized = <String, dynamic>{
        for (final entry in next.entries)
          entry.key: [for (final m in entry.value) m.toJson()],
      };
      await ref
          .read(storageServiceProvider)
          .saveSetting(AppConstants.cloudAgentCatalogCacheKey, serialized);
    } catch (_) {}
  }

  Future<void> cacheModels(
    CodeEngineKind kind,
    List<AgentModelOption> models,
  ) async {
    if (!kind.isCloud || models.isEmpty) return;
    final next = Map<String, List<AgentModelOption>>.from(state)
      ..[kind.wireId] = List<AgentModelOption>.unmodifiable(models);
    state = next;
    try {
      final serialized = <String, dynamic>{
        for (final entry in next.entries)
          entry.key: [for (final m in entry.value) m.toJson()],
      };
      await ref
          .read(storageServiceProvider)
          .saveSetting(AppConstants.cloudAgentCatalogCacheKey, serialized);
    } catch (_) {}
  }
}

final cachedAgentModelsProvider = NotifierProvider<CachedAgentModelsNotifier,
    Map<String, List<AgentModelOption>>>(
  CachedAgentModelsNotifier.new,
);

/// Per-agent defaults configured in Settings › Providers (working folder,
/// preferred model ID, preferred reasoning effort, and last backend-reported
/// reasoning levels).
class AgentProviderDefaults {
  final String? workingFolder;
  final String? modelId;
  final String? reasoningLevel;
  final List<String> reasoningLevels;

  const AgentProviderDefaults({
    this.workingFolder,
    this.modelId,
    this.reasoningLevel,
    this.reasoningLevels = const [],
  });

  AgentProviderDefaults copyWith({
    String? workingFolder,
    bool clearWorkingFolder = false,
    String? modelId,
    bool clearModelId = false,
    String? reasoningLevel,
    bool clearReasoningLevel = false,
    List<String>? reasoningLevels,
  }) {
    return AgentProviderDefaults(
      workingFolder:
          clearWorkingFolder ? null : (workingFolder ?? this.workingFolder),
      modelId: clearModelId ? null : (modelId ?? this.modelId),
      reasoningLevel:
          clearReasoningLevel ? null : (reasoningLevel ?? this.reasoningLevel),
      reasoningLevels: reasoningLevels ?? this.reasoningLevels,
    );
  }

  Map<String, dynamic> toJson() => {
        if (workingFolder != null && workingFolder!.isNotEmpty)
          'workingFolder': workingFolder,
        if (modelId != null && modelId!.isNotEmpty) 'modelId': modelId,
        if (reasoningLevel != null && reasoningLevel!.isNotEmpty)
          'reasoningLevel': reasoningLevel,
        if (reasoningLevels.isNotEmpty) 'reasoningLevels': reasoningLevels,
      };

  factory AgentProviderDefaults.fromJson(Map<String, dynamic> json) {
    final folder = (json['workingFolder'] as String?)?.trim();
    final model = (json['modelId'] as String?)?.trim();
    final reasoning = (json['reasoningLevel'] as String?)?.trim();
    return AgentProviderDefaults(
      workingFolder: (folder != null && folder.isNotEmpty) ? folder : null,
      modelId: (model != null && model.isNotEmpty) ? model : null,
      reasoningLevel:
          (reasoning != null && reasoning.isNotEmpty) ? reasoning : null,
      reasoningLevels: (json['reasoningLevels'] as List?)
              ?.whereType<String>()
              .toList(growable: false) ??
          const [],
    );
  }
}

class AgentDefaultsNotifier
    extends Notifier<Map<String, AgentProviderDefaults>> {
  @override
  Map<String, AgentProviderDefaults> build() {
    try {
      final raw = ref
          .read(storageServiceProvider)
          .getSetting(AppConstants.cloudAgentDefaultsKey);
      if (raw is Map) {
        final out = <String, AgentProviderDefaults>{};
        raw.forEach((key, value) {
          if (key is String && value is Map) {
            out[key] = AgentProviderDefaults.fromJson(
              Map<String, dynamic>.from(value),
            );
          }
        });
        return out;
      }
    } catch (_) {}
    return const {};
  }

  AgentProviderDefaults defaultsFor(CodeEngineKind kind) =>
      state[kind.wireId] ?? const AgentProviderDefaults();

  Future<void> updateDefaults(
    CodeEngineKind kind,
    AgentProviderDefaults Function(AgentProviderDefaults current) transform,
  ) async {
    if (!kind.isCloud) return;
    final current = defaultsFor(kind);
    final updated = transform(current);
    final next = Map<String, AgentProviderDefaults>.from(state)
      ..[kind.wireId] = updated;
    state = next;
    try {
      final serialized = <String, dynamic>{
        for (final entry in next.entries) entry.key: entry.value.toJson(),
      };
      await ref
          .read(storageServiceProvider)
          .saveSetting(AppConstants.cloudAgentDefaultsKey, serialized);
    } catch (_) {}
  }
}

final agentDefaultsProvider =
    NotifierProvider<AgentDefaultsNotifier, Map<String, AgentProviderDefaults>>(
  AgentDefaultsNotifier.new,
);

/// Holds the active Code Mode execution context for the currently running turn.
final activeCodeExecutionContextProvider =
    NotifierProvider<_ActiveCodeCtxNotifier, CodeBridgeExecutionContext?>(
  _ActiveCodeCtxNotifier.new,
);

class _ActiveCodeCtxNotifier extends Notifier<CodeBridgeExecutionContext?> {
  @override
  CodeBridgeExecutionContext? build() => null;

  void setContext(CodeBridgeExecutionContext? ctx) => state = ctx;
}

class CodeDevicesState {
  final List<BridgeDevice> devices;
  final String? activeDeviceId;
  final Map<String, List<TerminalSessionInfo>> sessionsByDevice;
  final Map<String, List<BridgeAgentDescriptor>> agentsByDevice;
  final List<BridgeJobInfo> jobs;
  final bool isPolling;
  final String? lastPairingNotice;

  const CodeDevicesState({
    this.devices = const [],
    this.activeDeviceId,
    this.sessionsByDevice = const {},
    this.agentsByDevice = const {},
    this.jobs = const [],
    this.isPolling = false,
    this.lastPairingNotice,
  });

  BridgeDevice? get activeDevice {
    if (devices.isEmpty) return null;
    if (activeDeviceId != null) {
      for (final d in devices) {
        if (d.id == activeDeviceId) return d;
      }
    }
    return devices.first;
  }

  List<TerminalSessionInfo> sessionsFor(String? deviceId) {
    if (deviceId == null) return const [];
    return sessionsByDevice[deviceId] ?? const [];
  }

  List<BridgeAgentDescriptor> agentsFor(String? deviceId) {
    if (deviceId == null) return const [];
    return agentsByDevice[deviceId] ?? const [];
  }

  int get runningJobsCount => jobs.where((j) => j.isRunning).length;

  CodeDevicesState copyWith({
    List<BridgeDevice>? devices,
    String? activeDeviceId,
    bool clearActiveDevice = false,
    Map<String, List<TerminalSessionInfo>>? sessionsByDevice,
    Map<String, List<BridgeAgentDescriptor>>? agentsByDevice,
    List<BridgeJobInfo>? jobs,
    bool? isPolling,
    String? lastPairingNotice,
    bool clearPairingNotice = false,
  }) {
    return CodeDevicesState(
      devices: devices ?? this.devices,
      activeDeviceId:
          clearActiveDevice ? null : (activeDeviceId ?? this.activeDeviceId),
      sessionsByDevice: sessionsByDevice ?? this.sessionsByDevice,
      agentsByDevice: agentsByDevice ?? this.agentsByDevice,
      jobs: jobs ?? this.jobs,
      isPolling: isPolling ?? this.isPolling,
      lastPairingNotice: clearPairingNotice
          ? null
          : (lastPairingNotice ?? this.lastPairingNotice),
    );
  }
}

/// Watched by the screens that show whether a device is reachable. While none
/// of them is on screen the devices are checked less often.
final codeDevicesLiveProvider = Provider.autoDispose<void>((ref) {
  final devices = ref.read(codeDevicesProvider.notifier);
  devices.setLive(true);
  ref.onCancel(() => devices.setLive(false));
  ref.onResume(() => devices.setLive(true));
});

class CodeDevicesNotifier extends Notifier<CodeDevicesState> {
  static const _checkEvery = Duration(seconds: 12);

  /// Checks between two looks at the devices while nobody watches them.
  static const _quietChecks = 5;

  Timer? _pollTimer;
  bool _live = false;
  int _skipped = 0;
  static const _uuid = Uuid();

  @override
  CodeDevicesState build() {
    ref.onDispose(() {
      _pollTimer?.cancel();
    });
    final loaded = _loadSavedDevices();
    _startHealthPolling();
    return loaded;
  }

  CodeDevicesState _loadSavedDevices() {
    try {
      final storage = ref.read(storageServiceProvider);
      final raw = storage.getSetting(AppConstants.codeDevicesKey);
      final devices = <BridgeDevice>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            devices.add(BridgeDevice.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }
      final activeId =
          storage.getSetting(AppConstants.activeCodeDeviceIdKey) as String?;
      return CodeDevicesState(
        devices: devices,
        activeDeviceId:
            activeId ?? (devices.isNotEmpty ? devices.first.id : null),
      );
    } catch (_) {
      return const CodeDevicesState();
    }
  }

  void _startHealthPolling() {
    _pollTimer?.cancel();
    // Initial async probe once provider initializes.
    Future.microtask(refreshAll);
    _pollTimer = Timer.periodic(_checkEvery, (_) {
      if (state.devices.isEmpty || state.isPolling) return;
      final phase = SchedulerBinding.instance.lifecycleState;
      final inFront = phase == null || phase == AppLifecycleState.resumed;
      final working = state.runningJobsCount > 0 ||
          ref.read(agentCommandTasksProvider).any((task) => task.isRunning);
      if (!working) {
        if (!inFront) return;
        if (!_live && ++_skipped < _quietChecks) return;
      }
      _skipped = 0;
      unawaited(refreshAll());
    });
  }

  /// Whether a screen that shows the devices is open.
  void setLive(bool live) {
    if (_live == live) return;
    _live = live;
    // The last look may be a minute old.
    if (live && _skipped > 0) {
      _skipped = 0;
      Future.microtask(() {
        if (ref.mounted) unawaited(refreshAll());
      });
    }
  }

  Future<void> _persistDevices(
    List<BridgeDevice> devices,
    String? activeId,
  ) async {
    try {
      final storage = ref.read(storageServiceProvider);
      await storage.saveSetting(
        AppConstants.codeDevicesKey,
        [for (final d in devices) d.toJson()],
      );
      if (activeId != null) {
        await storage.saveSetting(AppConstants.activeCodeDeviceIdKey, activeId);
      } else {
        await storage.deleteSetting(AppConstants.activeCodeDeviceIdKey);
      }
    } catch (_) {}
  }

  Future<String?> tokenForDevice(String deviceId) {
    return ref.read(appSecretServiceProvider).readBridgeToken(deviceId);
  }

  void clearPairingNotice() {
    state = state.copyWith(clearPairingNotice: true);
  }

  Future<void> selectActiveDevice(String deviceId) async {
    state = state.copyWith(activeDeviceId: deviceId);
    await _persistDevices(state.devices, deviceId);
    await refreshDevice(deviceId);
  }

  /// Pairs or updates a device from either a `blorple://pair?...` deep link
  /// or manual entry, saving the token in platform encrypted secure storage
  /// and verifying live connectivity over `127.0.0.1`.
  Future<BridgeDevice> pairDevice({
    required String name,
    required ShellBackendType backend,
    required String host,
    required int port,
    required String token,
  }) async {
    final normalizedHost = LocalBridgeClient.normalizeHost(host);
    final client = ref.read(localBridgeClientProvider);
    final secrets = ref.read(appSecretServiceProvider);

    final health = await client.checkHealth(
      host: normalizedHost,
      port: port,
      token: token,
    );
    if (!health.ok) {
      throw const BridgeException('Bridge health check returned ok=false');
    }

    // Reuse existing device ID if matching host:port already configured.
    BridgeDevice? existing;
    for (final d in state.devices) {
      if (d.host == normalizedHost && d.port == port) {
        existing = d;
        break;
      }
    }
    final id = existing?.id ?? 'dev_${_uuid.v4().substring(0, 8)}';
    await secrets.writeBridgeToken(id, token);

    final updatedDevice = BridgeDevice(
      id: id,
      name: name.trim().isEmpty ? health.backend.label : name.trim(),
      backend: backend == ShellBackendType.custom ? health.backend : backend,
      host: normalizedHost,
      port: port,
      isConnected: true,
      os: health.os,
      arch: health.arch,
      workspaceRoot: health.workspaceRoot,
      wakeLockActive: health.wakeLockActive,
      activeSessions: health.activeSessions,
      activeJobs: health.activeJobs,
      latencyMs: health.latencyMs,
      lastSeenAt: DateTime.now().toUtc(),
      bridgeVersion: health.version,
      supportsAgentRelay: health.agentRelay,
    );

    final nextDevices = [
      for (final d in state.devices)
        if (d.id == id) updatedDevice else d,
      if (existing == null) updatedDevice,
    ];
    state = state.copyWith(
      devices: nextDevices,
      activeDeviceId: id,
      lastPairingNotice: 'Connected ${updatedDevice.name}',
    );
    await _persistDevices(nextDevices, id);
    await refreshDevice(id);
    return updatedDevice;
  }

  Future<BridgeDevice> handlePairingPayload(
    BridgePairingPayload payload,
  ) {
    return pairDevice(
      name: payload.name,
      backend: payload.backend,
      host: payload.host,
      port: payload.port,
      token: payload.token,
    );
  }

  Future<void> removeDevice(String deviceId) async {
    await ref.read(appSecretServiceProvider).deleteBridgeToken(deviceId);
    await ref
        .read(storageServiceProvider)
        .deleteSetting('${AppConstants.codeUsagePrefixKey}$deviceId');
    final nextDevices =
        state.devices.where((d) => d.id != deviceId).toList(growable: false);
    final nextActive = state.activeDeviceId == deviceId
        ? (nextDevices.isNotEmpty ? nextDevices.first.id : null)
        : state.activeDeviceId;
    final nextSessions = Map<String, List<TerminalSessionInfo>>.from(
      state.sessionsByDevice,
    )..remove(deviceId);
    final nextAgents = Map<String, List<BridgeAgentDescriptor>>.from(
      state.agentsByDevice,
    )..remove(deviceId);
    final nextJobs =
        state.jobs.where((j) => j.deviceId != deviceId).toList(growable: false);
    state = state.copyWith(
      devices: nextDevices,
      activeDeviceId: nextActive,
      clearActiveDevice: nextActive == null,
      sessionsByDevice: nextSessions,
      agentsByDevice: nextAgents,
      jobs: nextJobs,
    );
    ref.read(agentCommandTasksProvider.notifier).removeDeviceTasks(deviceId);
    await _persistDevices(nextDevices, nextActive);
  }

  Future<void> refreshAll() async {
    if (state.devices.isEmpty) return;
    state = state.copyWith(isPolling: true);
    try {
      await Future.wait([
        for (final device in state.devices) refreshDevice(device.id),
      ]);
    } finally {
      state = state.copyWith(isPolling: false);
    }
  }

  Future<void> refreshDevice(String deviceId) async {
    BridgeDevice? target;
    for (final d in state.devices) {
      if (d.id == deviceId) {
        target = d;
        break;
      }
    }
    if (target == null) return;

    final token = await tokenForDevice(deviceId);
    if (token == null || token.isEmpty) {
      ref
          .read(agentCommandTasksProvider.notifier)
          .markDeviceInterrupted(deviceId);
      _replaceDevice(
        target.copyWith(
          isConnected: false,
          lastError: 'Missing auth token. Re-pair device.',
        ),
      );
      return;
    }

    final client = ref.read(localBridgeClientProvider);
    try {
      final health = await client.checkHealth(
        host: target.host,
        port: target.port,
        token: token,
      );
      final updated = target.copyWith(
        isConnected: health.ok,
        os: health.os,
        arch: health.arch,
        workspaceRoot: health.workspaceRoot,
        wakeLockActive: health.wakeLockActive,
        activeSessions: health.activeSessions,
        activeJobs: health.activeJobs,
        latencyMs: health.latencyMs,
        lastSeenAt: DateTime.now().toUtc(),
        bridgeVersion: health.version,
        supportsAgentRelay: health.agentRelay,
        clearError: true,
      );
      _replaceDevice(updated);

      Future<List<BridgeAgentDescriptor>> readAgents() async {
        if (!health.agentRelay) return const [];
        try {
          return await client.listAgents(device: updated, token: token);
        } catch (_) {
          return state.agentsFor(deviceId);
        }
      }

      final sessionsRead = client.listSessions(device: updated, token: token);
      final jobsRead = client.listJobs(device: updated, token: token);
      final agentsRead = readAgents();
      await Future.wait([sessionsRead, jobsRead, agentsRead]);
      final sessions = await sessionsRead;
      final jobs = await jobsRead;
      final agents = await agentsRead;

      final nextSessionsMap = Map<String, List<TerminalSessionInfo>>.from(
        state.sessionsByDevice,
      )..[deviceId] = sessions;
      final nextAgentsMap = Map<String, List<BridgeAgentDescriptor>>.from(
        state.agentsByDevice,
      )..[deviceId] = agents;

      final otherJobs =
          state.jobs.where((j) => j.deviceId != deviceId).toList();
      final mergedJobs = [...jobs, ...otherJobs]
        ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

      state = state.copyWith(
        sessionsByDevice: nextSessionsMap,
        agentsByDevice: nextAgentsMap,
        jobs: mergedJobs,
      );
      if (health.activeAgents == 0) {
        ref
            .read(agentCommandTasksProvider.notifier)
            .markDeviceInterrupted(deviceId);
      }
    } catch (e) {
      ref
          .read(agentCommandTasksProvider.notifier)
          .markDeviceInterrupted(deviceId);
      _replaceDevice(
        target.copyWith(
          isConnected: false,
          lastError: e.toString(),
        ),
      );
    }
  }

  void _replaceDevice(BridgeDevice updated) {
    final next = [
      for (final d in state.devices)
        if (d.id == updated.id) updated else d,
    ];
    state = state.copyWith(devices: next);
  }

  Future<TerminalSessionInfo> createUserTerminal({
    required BridgeDevice device,
    String? label,
  }) async {
    final token = await tokenForDevice(device.id);
    if (token == null || token.isEmpty) {
      throw const BridgeException('Device token missing.');
    }
    final existing = state.sessionsFor(device.id);
    final userCount = existing.where((s) => !s.isAgent).length + 1;
    final info = await ref.read(localBridgeClientProvider).createSession(
          device: device,
          token: token,
          label: label ?? 'Terminal #$userCount',
          ownerType: 'user',
        );
    await refreshDevice(device.id);
    return info;
  }

  Future<void> closeTerminal({
    required BridgeDevice device,
    required String sessionId,
  }) async {
    final token = await tokenForDevice(device.id);
    if (token == null || token.isEmpty) return;
    await ref.read(localBridgeClientProvider).deleteSession(
          device: device,
          token: token,
          sessionId: sessionId,
        );
    await refreshDevice(device.id);
  }

  Future<void> stopJob(BridgeJobInfo job) async {
    BridgeDevice? device;
    for (final d in state.devices) {
      if (d.id == job.deviceId) {
        device = d;
        break;
      }
    }
    if (device == null) return;
    final token = await tokenForDevice(device.id);
    if (token == null || token.isEmpty) return;
    await ref.read(localBridgeClientProvider).stopJob(
          device: device,
          token: token,
          jobId: job.id,
        );
    await refreshDevice(device.id);
  }

  Future<void> setAgentCustomPath({
    required BridgeDevice device,
    required CodeEngineKind engine,
    required String path,
  }) async {
    final token = await tokenForDevice(device.id);
    if (token == null || token.isEmpty) return;
    try {
      await ref.read(localBridgeClientProvider).setAgentCustomPath(
            device: device,
            token: token,
            agentId: engine.wireId,
            path: path,
          );
    } catch (_) {
      // Older bridges without /v1/agents/{id}/path safely ignore this.
    }
    await refreshDevice(device.id);
  }

  Future<void> uninstallAgent({
    required BridgeDevice device,
    required CodeEngineKind engine,
  }) async {
    final token = await tokenForDevice(device.id);
    if (token == null || token.isEmpty) return;
    try {
      await ref.read(localBridgeClientProvider).uninstallAgent(
            device: device,
            token: token,
            agentId: engine.wireId,
          );
    } catch (_) {}
    await ref.read(cachedAgentModelsProvider.notifier).clearModels(engine);
    await refreshDevice(device.id);
  }

  Future<String> fetchJobLogs(BridgeJobInfo job) async {
    BridgeDevice? device;
    for (final d in state.devices) {
      if (d.id == job.deviceId) {
        device = d;
        break;
      }
    }
    if (device == null) return '';
    final token = await tokenForDevice(device.id);
    if (token == null || token.isEmpty) return '';
    return ref.read(localBridgeClientProvider).getJobLogs(
          device: device,
          token: token,
          jobId: job.id,
        );
  }
}

final codeDevicesProvider =
    NotifierProvider<CodeDevicesNotifier, CodeDevicesState>(
  CodeDevicesNotifier.new,
);

/// Listens for incoming `blorple://pair?...` deep links on Android, completes
/// encrypted token storage + health verification, and navigates to `/code`.
final bridgePairingCoordinatorProvider = Provider<void>((ref) {
  final channel = ref.watch(bridgePairingChannelProvider);

  Future<void> process(BridgePairingPayload payload) async {
    await waitForStartup(ref.read(routerProvider));
    final replacing = ref
        .read(codeDevicesProvider)
        .devices
        .any((d) => d.host == payload.host && d.port == payload.port);
    if (!await confirmBridgePairing(payload, replacing: replacing)) return;
    try {
      await ref
          .read(codeDevicesProvider.notifier)
          .handlePairingPayload(payload);
    } catch (_) {
      // Code mode still shows the device status and lets the user retry.
    }
    openCodeHome(ref.read(routerProvider));
  }

  // Any web page can hold such a link, so it only opens the page that asks.
  final computers = channel.computers.listen((link) async {
    final router = ref.read(routerProvider);
    await waitForStartup(router);
    unawaited(router.push<void>('/settings/computers', extra: link));
  });
  ref.onDispose(computers.cancel);

  unawaited(
    channel.takeInitialPairing().then((initial) {
      if (initial != null) unawaited(process(initial));
    }),
  );

  final sub = channel.pairings.listen((payload) {
    unawaited(process(payload));
  });
  ref.onDispose(sub.cancel);
});

class CodeSessionsState {
  final List<CodeSession> sessions;
  final String? activeSessionId;
  final bool isGenerating;
  final bool isModelLoading;
  final String streamingContent;
  final String streamingThinkingContent;
  final List<ToolCallRecord> activeToolCalls;
  final List<AgentPlanEntry> activePlanEntries;
  final List<SubagentRecord> activeSubagents;
  final AgentUsageSnapshot? activeUsage;
  final List<AgentModelOption> activeAgentModels;
  final List<String> activeReasoningLevels;
  final List<AgentSlashCommand> activeSlashCommands;
  final bool historyGapDetected;
  final List<String> blockedEgressHosts;
  final String? error;

  const CodeSessionsState({
    this.sessions = const [],
    this.activeSessionId,
    this.isGenerating = false,
    this.isModelLoading = false,
    this.streamingContent = '',
    this.streamingThinkingContent = '',
    this.activeToolCalls = const [],
    this.activePlanEntries = const [],
    this.activeSubagents = const [],
    this.activeUsage,
    this.activeAgentModels = const [],
    this.activeReasoningLevels = const [],
    this.activeSlashCommands = const [],
    this.historyGapDetected = false,
    this.blockedEgressHosts = const [],
    this.error,
  });

  /// What the page of session [id] shows, without the reply being written:
  /// that is drawn by its own bubble.
  Object pageOf(String id) => (
        sessions.where((session) => session.id == id).firstOrNull,
        isGenerating,
        activePlanEntries,
        activeSubagents,
        activeUsage,
        activeAgentModels,
        activeReasoningLevels,
        activeSlashCommands,
        historyGapDetected,
        blockedEgressHosts,
        error,
      );

  CodeSession? get activeSession {
    if (activeSessionId == null) return null;
    for (final s in sessions) {
      if (s.id == activeSessionId) return s;
    }
    return null;
  }

  CodeSessionsState copyWith({
    List<CodeSession>? sessions,
    String? activeSessionId,
    bool? isGenerating,
    bool? isModelLoading,
    String? streamingContent,
    String? streamingThinkingContent,
    List<ToolCallRecord>? activeToolCalls,
    List<AgentPlanEntry>? activePlanEntries,
    List<SubagentRecord>? activeSubagents,
    AgentUsageSnapshot? activeUsage,
    bool clearActiveUsage = false,
    List<AgentModelOption>? activeAgentModels,
    List<String>? activeReasoningLevels,
    List<AgentSlashCommand>? activeSlashCommands,
    bool? historyGapDetected,
    List<String>? blockedEgressHosts,
    String? error,
    bool clearError = false,
  }) {
    return CodeSessionsState(
      sessions: sessions ?? this.sessions,
      activeSessionId: activeSessionId ?? this.activeSessionId,
      isGenerating: isGenerating ?? this.isGenerating,
      isModelLoading: isModelLoading ?? this.isModelLoading,
      streamingContent: streamingContent ?? this.streamingContent,
      streamingThinkingContent:
          streamingThinkingContent ?? this.streamingThinkingContent,
      activeToolCalls: activeToolCalls ?? this.activeToolCalls,
      activePlanEntries: activePlanEntries ?? this.activePlanEntries,
      activeSubagents: activeSubagents ?? this.activeSubagents,
      activeUsage: clearActiveUsage ? null : (activeUsage ?? this.activeUsage),
      activeAgentModels: activeAgentModels ?? this.activeAgentModels,
      activeReasoningLevels:
          activeReasoningLevels ?? this.activeReasoningLevels,
      activeSlashCommands: activeSlashCommands ?? this.activeSlashCommands,
      historyGapDetected: historyGapDetected ?? this.historyGapDetected,
      blockedEgressHosts: blockedEgressHosts ?? this.blockedEgressHosts,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

const _compactionToolName = 'context_compaction';

/// A line in the transcript saying the context was compacted here.
ChatMessage compactionMarker(int? tokensBefore) => ChatMessage(
      role: 'assistant',
      content: '',
      timestamp: DateTime.now(),
      toolCalls: [
        ToolCallRecord(
          id: 'compact_${DateTime.now().microsecondsSinceEpoch}',
          toolName: _compactionToolName,
          humanSummary: tokensBefore == null
              ? 'Compacted conversation'
              : 'Compacted conversation · was ${(tokensBefore / 1000).toStringAsFixed(1)}k tokens',
          status: ToolCallStatus.success,
        ).encode(),
      ],
    );

bool isCompactionMarker(ChatMessage message) =>
    message.content.isEmpty &&
    message.decodedToolCalls.length == 1 &&
    message.decodedToolCalls.first.toolName == _compactionToolName;

class _ActiveCloudAgent {
  _ActiveCloudAgent({
    required this.engine,
    required this.deviceId,
  });

  final AgentEngine engine;
  final String deviceId;
  StreamSubscription<AgentTurnEvent>? subscription;
  Completer<void>? activeTurnCompleter;

  /// Runs until the next look at the growing reply is due.
  Timer? nextUpdate;
  bool updateWaits = false;
  final StringBuffer textBuffer = StringBuffer();
  final StringBuffer thoughtBuffer = StringBuffer();
  String? lastTurnError;

  /// The agent's process ended: the next message starts a new one.
  bool exited = false;

  /// Parts of the running reply already saved, and the steps inside them.
  int savedParts = 0;
  final Set<String> savedCallIds = {};

  /// Where-you-are context sent with the first prompt of a bridge session.
  String? pendingBrief;
}

class CodeSessionsNotifier extends Notifier<CodeSessionsState> {
  static const _uuid = Uuid();
  static const _safetyGuard = CommandSafetyGuard();
  GenerationCancellationToken? _activeCancellation;
  final Map<String, ({Completer<bool> completer, ParsedToolCall call})>
      _pendingConfirmations = {};
  final Map<String, _ActiveCloudAgent> _cloudAgents = {};
  final Map<String, ({String sessionId, String requestId})>
      _pendingAgentPermissions = {};

  @override
  CodeSessionsState build() {
    ref.onDispose(() {
      for (final entry in _cloudAgents.values) {
        entry.nextUpdate?.cancel();
        unawaited(entry.subscription?.cancel());
        unawaited(entry.engine.dispose());
      }
      _cloudAgents.clear();
      _pendingAgentPermissions.clear();
    });
    return _loadSavedSessions();
  }

  /// Takes over sessions that a cloud backup wrote, and keeps the open one.
  void reloadFromStorage() {
    if (state.isGenerating) return;
    final open = state.activeSessionId;
    final sessions = _loadSavedSessions().sessions;
    state = state.copyWith(sessions: sessions);
    if (open != null && !sessions.any((session) => session.id == open)) {
      state = CodeSessionsState(sessions: sessions);
    }
  }

  CodeSessionsState _loadSavedSessions() {
    try {
      final storage = ref.read(storageServiceProvider);
      final raw = storage.getSetting(AppConstants.codeSessionsKey);
      final sessions = <CodeSession>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            sessions.add(CodeSession.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }
      sessions.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return CodeSessionsState(sessions: sessions);
    } catch (_) {
      return const CodeSessionsState();
    }
  }

  /// The stored form of each session, so only a changed one is written again.
  static final _saved = Expando<Map<String, dynamic>>();

  Future<void> _persist(List<CodeSession> sessions) async {
    try {
      final storage = ref.read(storageServiceProvider);
      await storage.saveSetting(
        AppConstants.codeSessionsKey,
        [for (final s in sessions) _saved[s] ??= s.toJson()],
      );
    } catch (_) {}
  }

  bool _isStrictOffline() {
    try {
      return ref.read(storageServiceProvider).getSetting(
                AppConstants.strictOfflineModeKey,
                defaultValue: false,
              ) ==
          true;
    } catch (_) {
      return false;
    }
  }

  AgentEngine _createAgentEngine(
      CodeEngineKind kind, LocalBridgeClient client) {
    return ref.read(agentEngineFactoryProvider)(kind, client);
  }

  CodeSession createNewSession({
    String? deviceId,
    String? model,
    CodeEngineKind engine = CodeEngineKind.local,
  }) {
    final now = DateTime.now().toUtc();
    final id = _uuid.v4().substring(0, 12);
    final selectedDeviceId =
        deviceId ?? ref.read(codeDevicesProvider).activeDevice?.id;
    final agentDefaults = engine.isCloud
        ? ref.read(agentDefaultsProvider.notifier).defaultsFor(engine)
        : null;
    final selectedModel = engine.isCloud
        ? (model ?? agentDefaults?.modelId ?? '')
        : (model ?? ref.read(chatProvider).selectedModel);
    final savedModeRaw = ref
        .read(storageServiceProvider)
        .getSetting(AppConstants.defaultCodePermissionModeKey) as String?;
    var initialMode = CodePermissionMode.fromName(savedModeRaw);
    if (engine.isCloud && initialMode == CodePermissionMode.bypassAll) {
      initialMode = CodePermissionMode.manual;
    }
    final session = CodeSession(
      id: id,
      title: 'New session',
      deviceId: selectedDeviceId,
      terminalSessionId: 'agent_$id',
      model: selectedModel,
      reasoningLevel: engine.isCloud ? agentDefaults?.reasoningLevel : null,
      permissionMode: initialMode,
      engine: engine,
      createdAt: now,
      updatedAt: now,
    );
    final next = [session, ...state.sessions];
    final cachedModels = engine.isCloud
        ? ref.read(cachedAgentModelsProvider.notifier).modelsFor(engine)
        : const <AgentModelOption>[];
    state = state.copyWith(
      sessions: next,
      activeSessionId: session.id,
      activePlanEntries: const [],
      clearActiveUsage: true,
      activeAgentModels: cachedModels,
      activeReasoningLevels: const [],
      activeSlashCommands: const [],
      historyGapDetected: false,
      blockedEgressHosts: const [],
      clearError: true,
    );
    unawaited(_persist(next));
    return session;
  }

  void openSession(String sessionId) {
    final target = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    final cachedModels = target != null && target.isCloudAgent
        ? ref.read(cachedAgentModelsProvider.notifier).modelsFor(target.engine)
        : const <AgentModelOption>[];
    state = state.copyWith(
      activeSessionId: sessionId,
      activeAgentModels: target?.isCloudAgent == true ? cachedModels : const [],
      activePlanEntries: const [],
      clearActiveUsage: true,
      historyGapDetected: false,
      clearError: true,
    );
  }

  /// Changes the engine of a session ONLY before any messages have been sent.
  /// Returns `false` if the session already has conversation history.
  Future<bool> setSessionEngine(
    String sessionId,
    CodeEngineKind engine,
  ) async {
    final target = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (target == null) return false;
    if (target.engine == engine) return true;
    if (target.messages.isNotEmpty) {
      return false;
    }

    await _disposeCloudAgent(sessionId, killRemoteSession: true);
    final safeMode = target.permissionMode;
    final cachedModels = engine.isCloud
        ? ref.read(cachedAgentModelsProvider.notifier).modelsFor(engine)
        : const <AgentModelOption>[];
    final agentDefaults = engine.isCloud
        ? ref.read(agentDefaultsProvider.notifier).defaultsFor(engine)
        : null;
    final next = [
      for (final s in state.sessions)
        if (s.id == sessionId)
          s.copyWith(
            engine: engine,
            model: engine.isCloud
                ? ((agentDefaults?.modelId?.isNotEmpty == true)
                    ? agentDefaults!.modelId!
                    : (cachedModels.isNotEmpty ? cachedModels.first.id : ''))
                : ref.read(chatProvider).selectedModel,
            permissionMode: safeMode,
            clearAgentSessionId: true,
            reasoningLevel:
                engine.isCloud ? agentDefaults?.reasoningLevel : null,
            clearReasoningLevel:
                !engine.isCloud || agentDefaults?.reasoningLevel == null,
            updatedAt: DateTime.now().toUtc(),
          )
        else
          s,
    ];
    state = state.copyWith(
      sessions: next,
      activeAgentModels: cachedModels,
      activeReasoningLevels: const [],
      activePlanEntries: const [],
      clearActiveUsage: true,
      historyGapDetected: false,
      blockedEgressHosts: const [],
      clearError: true,
    );
    await _persist(next);
    return true;
  }

  /// Starts the agent again in its new working folder. Only before the first
  /// message: afterwards the conversation belongs to its folder.
  Future<void> restartIdleAgent(String sessionId) async {
    final target = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (target == null || !target.isCloudAgent || target.messages.isNotEmpty) {
      return;
    }
    await _disposeCloudAgent(sessionId, killRemoteSession: true);
    final next = [
      for (final s in state.sessions)
        s.id == sessionId ? s.copyWith(clearAgentSessionId: true) : s,
    ];
    state = state.copyWith(sessions: next);
    await _persist(next);
    await discoverCloudAgentModels(sessionId);
  }

  /// Connects the cloud agent session over the bridge (when installed & ready)
  /// to discover its live models and reasoning levels before the first turn.
  Future<List<AgentModelOption>> discoverCloudAgentModels(
    String sessionId,
  ) async {
    final session = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (session == null || !session.isCloudAgent) return const [];
    if (_isStrictOffline()) return const [];
    if (!ref
        .read(cloudAgentConsentsProvider.notifier)
        .hasConsent(session.engine)) {
      return const [];
    }

    final devicesState = ref.read(codeDevicesProvider);
    final device = (session.deviceId != null
            ? devicesState.devices
                .where((d) => d.id == session.deviceId)
                .firstOrNull
            : null) ??
        devicesState.activeDevice;
    if (device == null || !device.isConnected || device.needsBridgeUpdate) {
      return const [];
    }
    final desc = devicesState
        .agentsFor(device.id)
        .where((a) => a.engine == session.engine)
        .firstOrNull;
    if (desc != null && desc.availability != BridgeAgentAvailability.ready) {
      return const [];
    }

    final token =
        await ref.read(codeDevicesProvider.notifier).tokenForDevice(device.id);
    if (token == null || token.isEmpty) return const [];

    if (_cloudAgents[sessionId] != null && state.activeAgentModels.isNotEmpty) {
      return state.activeAgentModels;
    }

    final client = ref.read(localBridgeClientProvider);
    final engine = _createAgentEngine(session.engine, client);
    final active = _ActiveCloudAgent(engine: engine, deviceId: device.id);
    _cloudAgents[sessionId] = active;
    active.subscription = engine.events.listen(
      (event) => _handleAgentEvent(sessionId, active, event),
      onError: (_) {},
    );

    final agentDefaults =
        ref.read(agentDefaultsProvider.notifier).defaultsFor(session.engine);
    final resolvedCwd = (agentDefaults.workingFolder != null &&
            agentDefaults.workingFolder!.isNotEmpty)
        ? agentDefaults.workingFolder!
        : ((device.workspaceRoot != null && device.workspaceRoot!.isNotEmpty)
            ? device.workspaceRoot!
            : '.');

    try {
      final handle = await engine.startOrResume(
        device: device,
        token: token,
        cwd: resolvedCwd,
        existingProtocolSessionId: session.agentSessionId,
        permissionMode: session.permissionMode,
        enableEgressFilter: session.egressFilterEnabled,
        preferredModelId: session.model.isNotEmpty ? session.model : null,
        preferredReasoningLevel: session.reasoningLevel,
      );
      active.pendingBrief = agentEnvironmentBrief(
        kind: engine.kind,
        device: device,
        cwd: handle.cwd,
        mode: session.permissionMode,
      );

      if (_isStrictOffline() || !identical(_cloudAgents[sessionId], active)) {
        if (identical(_cloudAgents[sessionId], active)) {
          _cloudAgents.remove(sessionId);
        }
        await active.subscription?.cancel();
        final remoteSid = handle.bridgeSessionId.isNotEmpty
            ? handle.bridgeSessionId
            : (engine.bridgeSessionId ?? '');
        try {
          await engine.dispose(killRemoteSession: remoteSid.isEmpty);
        } catch (_) {}
        if (remoteSid.isNotEmpty) {
          try {
            await client.deleteAgentSession(
              device: device,
              token: token,
              agentSessionId: remoteSid,
            );
          } catch (_) {}
        }
        return const [];
      }

      if (handle.models.isNotEmpty) {
        unawaited(
          ref
              .read(cachedAgentModelsProvider.notifier)
              .cacheModels(session.engine, handle.models),
        );
      }
      if (handle.reasoningLevels.isNotEmpty) {
        unawaited(
          ref.read(agentDefaultsProvider.notifier).updateDefaults(
                session.engine,
                (cur) => cur.copyWith(reasoningLevels: handle.reasoningLevels),
              ),
        );
      }
      final latest =
          state.sessions.where((s) => s.id == sessionId).firstOrNull ?? session;
      final resolvedModel = handle.currentModelId ??
          (latest.model.isNotEmpty
              ? latest.model
              : (handle.models.isNotEmpty ? handle.models.first.id : ''));
      _updateSession(
        latest.copyWith(
          agentSessionId: handle.protocolSessionId,
          model: resolvedModel,
          reasoningLevel: handle.currentReasoningLevel ?? latest.reasoningLevel,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      if (state.activeSessionId == sessionId) {
        state = state.copyWith(
          activeAgentModels: handle.models.isNotEmpty
              ? handle.models
              : state.activeAgentModels,
          activeReasoningLevels: handle.reasoningLevels,
          activeSlashCommands: handle.commands,
        );
      }
      return handle.models;
    } catch (_) {
      if (identical(_cloudAgents[sessionId], active)) {
        await _disposeCloudAgent(sessionId, killRemoteSession: true);
      }
      return const [];
    }
  }

  /// Probes a connected cloud coding agent directly over the active bridge
  /// (without creating a chat session) so Settings › Providers displays the
  /// exact live models and reasoning efforts reported by the agent backend.
  Future<
      ({
        List<AgentModelOption> models,
        List<String> reasoningLevels,
        String? error
      })> probeCloudAgentBackend(CodeEngineKind kind) async {
    if (!kind.isCloud || _isStrictOffline()) {
      return (
        models: const <AgentModelOption>[],
        reasoningLevels: const <String>[],
        error: kind.isCloud ? 'Strict Offline is on.' : 'Not a coding agent.',
      );
    }
    final devicesState = ref.read(codeDevicesProvider);
    final device = devicesState.activeDevice;
    if (device == null || !device.isConnected || device.needsBridgeUpdate) {
      return (
        models: const <AgentModelOption>[],
        reasoningLevels: const <String>[],
        error: device == null
            ? 'No bridge is paired. Open Code mode to connect one.'
            : (device.needsBridgeUpdate
                ? 'Update the bridge first.'
                : 'The bridge is not reachable. Is Termux running?'),
      );
    }
    final desc = devicesState
        .agentsFor(device.id)
        .where((a) => a.engine == kind)
        .firstOrNull;
    if (desc != null && desc.availability != BridgeAgentAvailability.ready) {
      return (
        models: const <AgentModelOption>[],
        reasoningLevels: const <String>[],
        error:
            '${kind.displayName} is not ready: ${desc.availability.badgeLabel}.',
      );
    }
    final token =
        await ref.read(codeDevicesProvider.notifier).tokenForDevice(device.id);
    if (token == null || token.isEmpty) {
      return (
        models: const <AgentModelOption>[],
        reasoningLevels: const <String>[],
        error: 'The bridge token is missing. Pair the bridge again.',
      );
    }

    final defaults = ref.read(agentDefaultsProvider.notifier).defaultsFor(kind);
    final cwd = (defaults.workingFolder != null &&
            defaults.workingFolder!.isNotEmpty)
        ? defaults.workingFolder!
        : ((device.workspaceRoot != null && device.workspaceRoot!.isNotEmpty)
            ? device.workspaceRoot!
            : '.');

    final client = ref.read(localBridgeClientProvider);
    final engine = _createAgentEngine(kind, client);
    String remoteSid = '';
    try {
      final handle = await engine.startOrResume(
        device: device,
        token: token,
        cwd: cwd,
        permissionMode: CodePermissionMode.plan,
        enableEgressFilter: false,
        preferredModelId: defaults.modelId,
        preferredReasoningLevel: defaults.reasoningLevel,
      );
      remoteSid = handle.bridgeSessionId.isNotEmpty
          ? handle.bridgeSessionId
          : (engine.bridgeSessionId ?? '');
      if (handle.models.isNotEmpty) {
        await ref
            .read(cachedAgentModelsProvider.notifier)
            .cacheModels(kind, handle.models);
      }
      await ref.read(agentDefaultsProvider.notifier).updateDefaults(
            kind,
            (cur) => cur.copyWith(
              modelId: cur.modelId ?? handle.currentModelId,
              reasoningLevel:
                  cur.reasoningLevel ?? handle.currentReasoningLevel,
              reasoningLevels: handle.reasoningLevels.isNotEmpty
                  ? handle.reasoningLevels
                  : cur.reasoningLevels,
            ),
          );
      return (
        models: handle.models,
        reasoningLevels: handle.reasoningLevels,
        error: handle.models.isEmpty
            ? '${kind.displayName} started but listed no models.'
            : null,
      );
    } catch (e) {
      return (
        models: ref.read(cachedAgentModelsProvider.notifier).modelsFor(kind),
        reasoningLevels: defaults.reasoningLevels,
        error: '${kind.displayName} could not start: $e',
      );
    } finally {
      try {
        await engine.dispose(killRemoteSession: remoteSid.isEmpty);
      } catch (_) {}
      if (remoteSid.isNotEmpty) {
        try {
          await client.deleteAgentSession(
            device: device,
            token: token,
            agentSessionId: remoteSid,
          );
        } catch (_) {}
      }
    }
  }

  Future<void> setSessionReasoningLevel(
    String sessionId,
    String level,
  ) async {
    final next = [
      for (final s in state.sessions)
        if (s.id == sessionId)
          s.copyWith(reasoningLevel: level, updatedAt: DateTime.now().toUtc())
        else
          s,
    ];
    state = state.copyWith(sessions: next);
    await _persist(next);

    final active = _cloudAgents[sessionId];
    if (active != null) {
      try {
        await active.engine.setReasoningLevel(level);
      } catch (_) {}
    }
  }

  Future<void> setSessionEgressFilter(
    String sessionId,
    bool enabled,
  ) async {
    final next = [
      for (final s in state.sessions)
        if (s.id == sessionId)
          s.copyWith(
            egressFilterEnabled: enabled,
            updatedAt: DateTime.now().toUtc(),
          )
        else
          s,
    ];
    state = state.copyWith(sessions: next);
    await _persist(next);
  }

  Future<void> renameSession(String sessionId, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    final next = [
      for (final s in state.sessions)
        if (s.id == sessionId)
          s.copyWith(title: trimmed, updatedAt: DateTime.now().toUtc())
        else
          s,
    ];
    state = state.copyWith(sessions: next);
    await _persist(next);
  }

  Future<void> deleteSession(String sessionId) async {
    await _disposeCloudAgent(sessionId, killRemoteSession: true);
    await ref
        .read(storageServiceProvider)
        .deleteRollingSummary('code_$sessionId');
    final next =
        state.sessions.where((s) => s.id != sessionId).toList(growable: false);
    state = state.copyWith(
      sessions: next,
      activeSessionId:
          state.activeSessionId == sessionId ? null : state.activeSessionId,
    );
    await _persist(next);
  }

  Future<void> setSessionDevice(String sessionId, String deviceId) async {
    final next = [
      for (final s in state.sessions)
        if (s.id == sessionId)
          s.copyWith(deviceId: deviceId, updatedAt: DateTime.now().toUtc())
        else
          s,
    ];
    state = state.copyWith(sessions: next);
    await _persist(next);
  }

  Future<void> setSessionModel(String sessionId, String modelId) async {
    final next = [
      for (final s in state.sessions)
        if (s.id == sessionId)
          s.copyWith(model: modelId, updatedAt: DateTime.now().toUtc())
        else
          s,
    ];
    state = state.copyWith(sessions: next);
    await _persist(next);

    final active = _cloudAgents[sessionId];
    if (active != null) {
      String? provider;
      for (final m in state.activeAgentModels) {
        if (m.id == modelId) {
          provider = m.providerId;
          break;
        }
      }
      try {
        await active.engine.setModel(modelId, provider: provider);
      } catch (_) {}
    }
  }

  Future<void> setPermissionMode(
    String sessionId,
    CodePermissionMode mode,
  ) async {
    // Cloud agents keep asking over the bridge; in Bypass all Blorple answers
    // their requests itself (see [_autoApproveInBypassAll]).
    final effectiveMode = mode;
    final next = [
      for (final s in state.sessions)
        if (s.id == sessionId)
          s.copyWith(
            permissionMode: effectiveMode,
            updatedAt: DateTime.now().toUtc(),
          )
        else
          s,
    ];
    state = state.copyWith(sessions: next);
    await _persist(next);
    // Persist default mode (never persist dangerous bypassAll across new sessions).
    if (effectiveMode != CodePermissionMode.bypassAll) {
      await ref.read(storageServiceProvider).saveSetting(
            AppConstants.defaultCodePermissionModeKey,
            effectiveMode.name,
          );
    }

    final active = _cloudAgents[sessionId];
    if (active != null) {
      try {
        await active.engine.setPermissionMode(effectiveMode);
      } catch (_) {}
    }
  }

  /// Stops all running cloud coding agent subprocesses immediately (for example,
  /// when the user turns Strict Offline Mode ON).
  Future<void> stopAllCloudAgents() async {
    final ids = List<String>.from(_cloudAgents.keys);
    for (final sessionId in ids) {
      await _disposeCloudAgent(sessionId, killRemoteSession: true);
    }
    _pendingAgentPermissions.clear();
    if (state.isGenerating && state.activeSession?.isCloudAgent == true) {
      state = state.copyWith(
        isGenerating: false,
        streamingContent: '',
        streamingThinkingContent: '',
        activeToolCalls: const [],
        error: 'Strict Offline Mode enabled. Cloud coding agents were stopped.',
      );
    }
  }

  /// Reconnects the WebSocket relay for an active cloud agent after the app
  /// returns from background, replaying buffered events without duplicating text.
  Future<void> reconnectActiveAgent(String sessionId) async {
    final active = _cloudAgents[sessionId];
    if (active == null) return;
    if (_isStrictOffline()) {
      await stopAllCloudAgents();
      return;
    }
    try {
      await active.engine.reconnect();
    } catch (_) {}
  }

  Future<void> _disposeCloudAgent(
    String sessionId, {
    bool killRemoteSession = false,
  }) async {
    final existing = _cloudAgents.remove(sessionId);
    if (existing == null) return;
    ref
        .read(agentCommandTasksProvider.notifier)
        .markSessionExited(existing.deviceId, sessionId);
    if (existing.activeTurnCompleter != null &&
        !existing.activeTurnCompleter!.isCompleted) {
      existing.activeTurnCompleter!.complete();
    }
    await existing.subscription?.cancel();
    await existing.engine.dispose(killRemoteSession: killRemoteSession);
  }

  /// Attempts to stop a single mirrored agent command (Codex background
  /// terminal or ACP v2 cancellable terminal). Returns `true` if that exact
  /// command was stopped; `false` if unsupported so the UI can fall back to
  /// stopping the turn.
  Future<bool> stopAgentTask(CodeTaskItem task) async {
    final active = _cloudAgents[task.sessionId];
    if (active == null) {
      ref
          .read(agentCommandTasksProvider.notifier)
          .markSessionExited(task.deviceId, task.sessionId);
      return false;
    }
    final stopped = await active.engine.stopCommand(
      toolCallId: task.toolCallId ?? '',
      processId: task.externalProcessId,
    );
    if (stopped) {
      ref.read(agentCommandTasksProvider.notifier).markTaskStopped(task.id);
      return true;
    }
    ref
        .read(agentCommandTasksProvider.notifier)
        .downgradeStopModeToTurn(task.id);
    return false;
  }

  /// Stops the active turn for [sessionId] (used when a cloud agent command
  /// cannot be cancelled individually).
  Future<void> stopAgentTurn(String sessionId) async {
    final active = _cloudAgents[sessionId];
    if (active != null) {
      await active.engine.cancel();
      ref
          .read(agentCommandTasksProvider.notifier)
          .settleSessionTurn(active.deviceId, sessionId, cancelled: true);
    }
    if (state.activeSessionId == sessionId) {
      stopGeneration();
    }
  }

  /// Refreshes experimental background terminal state on any active Codex
  /// sessions (called when Background Tasks opens or refreshes).
  Future<void> refreshAgentBackgroundTasks() async {
    for (final active in _cloudAgents.values) {
      final engine = active.engine;
      if (engine is CodexEngine) {
        unawaited(engine.probeBackgroundTerminals());
      }
    }
  }

  void appendTerminalOutputToSession(
    String sessionId, {
    required String command,
    required String output,
  }) {
    final target = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (target == null) return;
    final snippet = output.length > 4000
        ? '${output.substring(0, 4000)}\n... [truncated]'
        : output;
    final msg = ChatMessage(
      role: 'user',
      content: 'Shared terminal output for `$command`:\n```\n$snippet\n```',
      timestamp: DateTime.now(),
    );
    _updateSession(
      target.copyWith(
        messages: [...target.messages, msg],
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  void resolveToolConfirmation(
    String callId,
    bool approved, {
    Map<String, dynamic>? editedArgs,
  }) {
    // 1. Check cloud agent permission requests first.
    final agentPending = _pendingAgentPermissions.remove(callId);
    if (agentPending != null) {
      final active = _cloudAgents[agentPending.sessionId];
      final selectedOptionId = editedArgs?['selectedOptionId']?.toString();
      final updated = [
        for (final r in state.activeToolCalls)
          if (r.id == callId)
            r.copyWith(
              status:
                  approved ? ToolCallStatus.running : ToolCallStatus.cancelled,
              clearPermissionOptions: true,
            )
          else
            r,
      ];
      state = state.copyWith(activeToolCalls: updated);
      if (active != null) {
        unawaited(
          active.engine.answerPermission(
            agentPending.requestId,
            selectedOptionId: selectedOptionId,
            approved: approved,
            cancelled: !approved && selectedOptionId == null,
          ),
        );
      }
      return;
    }

    // 2. Local tool confirmation flow.
    final pending = _pendingConfirmations.remove(callId);
    if (pending == null || pending.completer.isCompleted) return;
    if (approved && editedArgs != null) {
      pending.call.arguments
        ..clear()
        ..addAll(editedArgs);
    }
    final updated = [
      for (final r in state.activeToolCalls)
        if (r.id == callId)
          r.copyWith(
            arguments: editedArgs ?? r.arguments,
            status:
                approved ? ToolCallStatus.running : ToolCallStatus.cancelled,
            humanSummary: ToolCallRecord.buildHumanSummary(
              r.toolName,
              editedArgs ?? r.arguments,
              status:
                  approved ? ToolCallStatus.running : ToolCallStatus.cancelled,
            ),
          )
        else
          r,
    ];
    state = state.copyWith(activeToolCalls: updated);
    pending.completer.complete(approved);
  }

  void stopGeneration() {
    _activeCancellation?.cancel();
    for (final entry in _pendingConfirmations.values) {
      if (!entry.completer.isCompleted) {
        entry.completer.complete(false);
      }
    }
    _pendingConfirmations.clear();

    // Fail-closed deny all pending cloud agent permissions & cancel active turn.
    final pendingAgent =
        Map<String, ({String sessionId, String requestId})>.from(
      _pendingAgentPermissions,
    );
    _pendingAgentPermissions.clear();
    for (final item in pendingAgent.values) {
      final active = _cloudAgents[item.sessionId];
      if (active != null) {
        unawaited(
          active.engine.answerPermission(
            item.requestId,
            approved: false,
            cancelled: true,
          ),
        );
      }
    }
    final activeId = state.activeSessionId;
    if (activeId != null) {
      final active = _cloudAgents[activeId];
      if (active != null) {
        unawaited(active.engine.cancel());
      }
    }
  }

  Future<void> editMessage(
    String sessionId,
    ChatMessage target,
    String newContent,
  ) async {
    final trimmed = newContent.trim();
    if (trimmed.isEmpty || state.isGenerating) return;
    final session = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (session == null) return;
    final idx = session.messages.indexOf(target);
    if (idx < 0) return;

    final prefix = session.messages.sublist(0, idx);
    final edited = ChatMessage(
      role: 'user',
      content: trimmed,
      timestamp: DateTime.now(),
      images: target.images,
      attachments: target.attachments,
      isEdited: true,
    );
    _updateSession(
      session.copyWith(
        messages: prefix,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    await sendMessage(
      sessionId,
      edited.content,
      images: edited.images,
      isEdited: true,
    );
  }

  Future<void> sendMessage(
    String sessionId,
    String text, {
    List<String>? images,
    bool isEdited = false,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isGenerating) return;

    final session = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (session == null) return;
    if (images != null) images = ChatImages.storeAll(images);

    final devicesState = ref.read(codeDevicesProvider);
    BridgeDevice? device;
    if (session.deviceId != null) {
      device = devicesState.devices
          .where((d) => d.id == session.deviceId)
          .firstOrNull;
    }
    device ??= devicesState.activeDevice;

    if (session.isCloudAgent) {
      await _sendCloudAgentMessage(
        session: session,
        device: device,
        trimmed: trimmed,
        images: images,
        isEdited: isEdited,
      );
      return;
    }

    final userMsg = ChatMessage(
      role: 'user',
      content: trimmed,
      timestamp: DateTime.now(),
      images: images,
      isEdited: isEdited,
    );
    final newTitle = session.messages.isEmpty
        ? (trimmed.length > 48 ? '${trimmed.substring(0, 48)}…' : trimmed)
        : session.title;
    final updatedSession = session.copyWith(
      title: newTitle,
      deviceId: device?.id,
      messages: [...session.messages, userMsg],
      status: 'running',
      updatedAt: DateTime.now().toUtc(),
    );
    _updateSession(updatedSession);

    final chatState = ref.read(chatProvider);
    final localState = ref.read(modelManagerProvider);
    var modelId = updatedSession.model.isNotEmpty
        ? updatedSession.model
        : chatState.selectedModel;
    final isLocalModel = localState.models.containsKey(modelId) &&
        localState.models[modelId]?.status == DownloadStatus.downloaded;
    if (modelId.trim().isEmpty) {
      final firstDownloaded = localState.models.entries
          .where((e) => e.value.status == DownloadStatus.downloaded)
          .map((e) => e.key)
          .firstOrNull;
      if (firstDownloaded != null) {
        modelId = firstDownloaded;
      }
    }
    final resolvedIsLocal = isLocalModel ||
        (localState.models.containsKey(modelId) &&
            localState.models[modelId]?.status == DownloadStatus.downloaded);

    String? bridgeToken;
    if (device != null) {
      bridgeToken = await ref
          .read(codeDevicesProvider.notifier)
          .tokenForDevice(device.id);
    }

    final capturedArtifacts = <BridgeArtifact>[];
    if (device != null && bridgeToken != null && bridgeToken.isNotEmpty) {
      ref.read(activeCodeExecutionContextProvider.notifier).setContext(
            CodeBridgeExecutionContext(
              device: device,
              token: bridgeToken,
              codeSessionId: updatedSession.id,
              terminalSessionId: updatedSession.terminalSessionId,
              permissionMode: updatedSession.permissionMode,
              onArtifact: (artifact) {
                capturedArtifacts.add(artifact);
                final cur =
                    state.sessions.where((s) => s.id == sessionId).firstOrNull;
                if (cur != null) {
                  _updateSession(
                    cur.copyWith(artifacts: [...cur.artifacts, artifact]),
                  );
                }
              },
              onJobsChanged: () => ref
                  .read(codeDevicesProvider.notifier)
                  .refreshDevice(device!.id),
            ),
          );
    } else {
      ref.read(activeCodeExecutionContextProvider.notifier).setContext(null);
    }

    final llama = ref.read(inferenceServiceFactoryProvider).llamaCpp();
    final alreadyLoaded = llama.hasLoadedModel &&
        llama.loadedModelId?.toLowerCase() == modelId.toLowerCase();
    if (alreadyLoaded) {
      ref.read(modelManagerProvider.notifier).markModelLoaded(modelId);
    }

    _activeCancellation = GenerationCancellationToken();
    state = state.copyWith(
      isGenerating: true,
      isModelLoading: resolvedIsLocal && !alreadyLoaded,
      streamingContent: '',
      streamingThinkingContent: '',
      activeToolCalls: const [],
      clearError: true,
    );

    // Kept outside: a reply that hits its limit still shows what it wrote.
    final written = StringBuffer();
    try {
      final hasBridge =
          device != null && bridgeToken != null && bridgeToken.isNotEmpty;
      final runtimePrompt = hasBridge
          ? buildCodeRuntimeContext(
              device: device,
              terminalSessionId: updatedSession.terminalSessionId,
              permissionMode: updatedSession.permissionMode,
            )
          : 'No local shell device is currently connected. Ask the user to connect Termux or Android Linux Terminal from the device pill below before running shell commands.';

      final reqMessages = [
        for (final m in updatedSession.messages)
          if (!isCompactionMarker(m))
            ChatRequestMessage(
              role: m.role,
              content: m.content,
              images: m.images,
            ),
      ];

      final request = ChatRequest(
        modelId: modelId,
        messages: reqMessages,
        systemPrompt:
            'You are Blorple Code, a concise local software engineering agent connected to the user\'s device shell. '
            'When asked to install packages, run commands, inspect files, or write code, directly invoke shell_exec or workspace_write rather than only suggesting commands. '
            'Keep reasoning brief so you act and report actual tool outputs clearly.',
        temperature: chatState.temperature,
        topP: chatState.topP,
        topK: chatState.topK,
        maxTokens: codeReplyMaxTokens,
        enableThinking: true,
        thinkingBudgetTokens: chatThinkingBudgetTokens,
      );

      final pipeline = ref.read(generationPipelineProvider);
      final buffer = written;
      var savedParts = 0;

      final stream = pipeline.stream(
        request,
        options: GenerationOptions(
          enableMemory: false,
          enableTools: hasBridge,
          allowedTools: hasBridge ? codeBridgeToolNames : const <String>{},
          maxToolRounds: 8,
          replyBudget: resolvedIsLocal ? ReplyBudget.code : null,
          contextLength: resolvedIsLocal ? chatState.activeContextLength : null,
          conversationId: 'code_${updatedSession.id}',
          runtimeContext: runtimePrompt,
          cancellationToken: _activeCancellation,
          toolPolicyResolver: (tool) {
            if (!codeBridgeToolNames.contains(tool.name)) {
              return ToolExecutionPolicy.disabled;
            }
            // In Plan mode, disable workspace_write directly so schema & policy stay consistent.
            if (updatedSession.permissionMode == CodePermissionMode.plan &&
                tool.name == 'workspace_write') {
              return ToolExecutionPolicy.disabled;
            }
            // Ask confirmTool to make the exact argument-aware safety decision!
            return ToolExecutionPolicy.askBeforeRunning;
          },
          confirmTool: (tool, call) async {
            final curSession =
                state.sessions.where((s) => s.id == sessionId).firstOrNull ??
                    updatedSession;
            final assessment = _safetyGuard.evaluateTool(
              toolName: call.name,
              arguments: call.arguments,
              mode: curSession.permissionMode,
            );
            if (assessment.decision == PermissionDecision.autoAllow) {
              return true;
            }
            if (assessment.decision == PermissionDecision.blockInPlanMode ||
                assessment.decision == PermissionDecision.hardBlocked) {
              return false;
            }

            // Show inline Approve / Edit / Deny card in the Code stream!
            final updatedCalls = [
              for (final r in state.activeToolCalls)
                if (r.id == call.id)
                  r.copyWith(
                    status: ToolCallStatus.awaitingConfirmation,
                    humanSummary: ToolCallRecord.buildHumanSummary(
                      call.name,
                      call.arguments,
                      status: ToolCallStatus.awaitingConfirmation,
                    ),
                    error: assessment.riskClass ==
                                CommandRiskClass.catastrophicDestructive ||
                            assessment.riskClass ==
                                CommandRiskClass.sensitiveTermuxApi
                        ? assessment.reason
                        : null,
                  )
                else
                  r,
            ];
            state = state.copyWith(activeToolCalls: updatedCalls);

            final completer = Completer<bool>();
            _pendingConfirmations[call.id] = (completer: completer, call: call);
            try {
              return await completer.future;
            } finally {
              _pendingConfirmations.remove(call.id);
            }
          },
          onToolEvent: (event) async {
            if (event.type == GenerationToolEventType.call) {
              final sofar = parseThinking(buffer.toString());
              if (_saveReplyPart(
                sessionId,
                sofar.mainContent,
                sofar.thinking,
              )) {
                savedParts++;
                buffer.clear();
              }
              final record = ToolCallRecord(
                id: event.call.id,
                toolName: event.call.name,
                humanSummary: ToolCallRecord.buildHumanSummary(
                  event.call.name,
                  event.call.arguments,
                  status: ToolCallStatus.running,
                ),
                status: ToolCallStatus.running,
                arguments: Map<String, dynamic>.from(event.call.arguments),
              );
              state = state.copyWith(
                activeToolCalls: [...state.activeToolCalls, record],
              );
            } else {
              final res = event.result;
              final ok = res?.success == true;
              final status = ok
                  ? ToolCallStatus.success
                  : (res?.blockedByPolicy == true
                      ? ToolCallStatus.blocked
                      : (res?.error?.contains('not confirmed') == true
                          ? ToolCallStatus.cancelled
                          : ToolCallStatus.failed));
              final updatedCalls = [
                for (final r in state.activeToolCalls)
                  if (r.id == event.call.id)
                    r.copyWith(
                      status: status,
                      arguments: Map<String, dynamic>.from(
                        event.result?.call.arguments ?? event.call.arguments,
                      ),
                      humanSummary: ToolCallRecord.buildHumanSummary(
                        event.call.name,
                        event.result?.call.arguments ?? event.call.arguments,
                        status: status,
                      ),
                      rawOutput: res?.output,
                      outputSummary: res?.output,
                      error: res?.error,
                      durationMs: res?.durationMs,
                    )
                  else
                    r,
              ];
              state = state.copyWith(activeToolCalls: updatedCalls);
            }
          },
        ),
      );

      DateTime? firstTokenAt;
      final sinceUpdate = Stopwatch();
      await for (final chunk in stream) {
        if (firstTokenAt == null) {
          firstTokenAt = DateTime.now();
          if (resolvedIsLocal) {
            ref.read(modelManagerProvider.notifier).markModelLoaded(modelId);
          }
          if (state.isModelLoading) {
            state = state.copyWith(isModelLoading: false);
          }
        }
        buffer.write(chunk.text);
        if (sinceUpdate.isRunning && sinceUpdate.elapsed < _screenInterval) {
          continue;
        }
        sinceUpdate
          ..reset()
          ..start();
        final parsed = parseThinking(buffer.toString());
        state = state.copyWith(
          streamingContent: parsed.mainContent,
          streamingThinkingContent: parsed.thinking,
        );
      }

      final parsed = parseThinking(buffer.toString());
      // Turns with tools wait on approvals and commands: no honest figure.
      final tps = state.activeToolCalls.isNotEmpty
          ? 0.0
          : estimateTokensPerSecond(
              parsed.thinking,
              parsed.mainContent,
              DateTime.now().difference(firstTokenAt ?? DateTime.now()),
            );
      final assistantMsg = ChatMessage(
        role: 'assistant',
        content: parsed.mainContent.isNotEmpty
            ? parsed.mainContent
            : (savedParts > 0
                ? ''
                : (state.activeToolCalls.isNotEmpty
                    ? 'Done.'
                    : (parsed.thinking.isNotEmpty
                        ? ''
                        : 'No response generated.'))),
        timestamp: DateTime.now(),
        thinkingContent: parsed.thinking.isNotEmpty ? parsed.thinking : null,
        toolCalls: state.activeToolCalls.isNotEmpty
            ? [for (final r in state.activeToolCalls) r.encode()]
            : null,
        tokensPerSecond: tps > 0 ? tps : null,
      );

      final latest =
          state.sessions.where((s) => s.id == sessionId).firstOrNull ??
              updatedSession;
      final nothingLeft = savedParts > 0 &&
          assistantMsg.content.isEmpty &&
          assistantMsg.thinkingContent == null &&
          assistantMsg.toolCalls == null;
      _updateSession(
        latest.copyWith(
          messages: [...latest.messages, if (!nothingLeft) assistantMsg],
          status: 'idle',
          updatedAt: DateTime.now().toUtc(),
        ),
      );
    } on GenerationCancelledError {
      final latest =
          state.sessions.where((s) => s.id == sessionId).firstOrNull ??
              updatedSession;
      _updateSession(
        latest.copyWith(status: 'stopped', updatedAt: DateTime.now().toUtc()),
      );
    } catch (e) {
      final latest =
          state.sessions.where((s) => s.id == sessionId).firstOrNull ??
              updatedSession;
      final errMsg = ChatMessage(
        role: 'assistant',
        // A reply that hit its limit keeps what it wrote.
        content: e is ReplyBudgetExceededError
            ? [
                if (parseThinking(written.toString()).mainContent.trim()
                    case final text when text.isNotEmpty)
                  text,
                '⏱️ ${e.message}',
              ].join('\n\n')
            : e is InferenceException
                ? e.message
                : 'Error: $e',
        timestamp: DateTime.now(),
        toolCalls: state.activeToolCalls.isNotEmpty
            ? [for (final r in _settledToolCalls()) r.encode()]
            : null,
      );
      _updateSession(
        latest.copyWith(
          messages: [...latest.messages, errMsg],
          status: 'stopped',
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      state = state.copyWith(error: e is StateError ? e.message : '$e');
    } finally {
      ref.read(activeCodeExecutionContextProvider.notifier).setContext(null);
      _activeCancellation = null;
      state = state.copyWith(
        isGenerating: false,
        isModelLoading: false,
        streamingContent: '',
        streamingThinkingContent: '',
        activeToolCalls: const [],
      );
    }
  }

  Future<void> _sendCloudAgentMessage({
    required CodeSession session,
    required BridgeDevice? device,
    required String trimmed,
    List<String>? images,
    bool isEdited = false,
  }) async {
    final sessionId = session.id;
    if (_isStrictOffline()) {
      state = state.copyWith(
        error:
            'Strict Offline Mode is enabled. Turn it off in Privacy & Network to use ${session.engine.displayName}.',
      );
      return;
    }

    if (!ref
        .read(cloudAgentConsentsProvider.notifier)
        .hasConsent(session.engine)) {
      state = state.copyWith(
        error:
            'Consent is required before sending code to ${session.engine.displayName}.',
      );
      return;
    }

    if (device == null || !device.isConnected) {
      state = state.copyWith(
        error:
            'Connect a Termux or Android Linux Terminal bridge first to run ${session.engine.displayName}.',
      );
      return;
    }
    if (!device.supportsAgentRelay) {
      state = state.copyWith(
        error:
            'Update blorple-bridge to v1.1.0+ on ${device.name} to run cloud coding agents.',
      );
      return;
    }

    final token =
        await ref.read(codeDevicesProvider.notifier).tokenForDevice(device.id);
    if (_isStrictOffline()) {
      state = state.copyWith(
        error:
            'Strict Offline Mode is enabled. Turn it off in Privacy & Network to use ${session.engine.displayName}.',
      );
      return;
    }
    if (token == null || token.isEmpty) {
      state = state.copyWith(
        error:
            'Bridge auth token is missing for ${device.name}. Re-pair the device.',
      );
      return;
    }

    final userMsg = ChatMessage(
      role: 'user',
      content: trimmed,
      timestamp: DateTime.now(),
      images: images,
      isEdited: isEdited,
    );
    final newTitle = session.messages.isEmpty
        ? (trimmed.length > 48 ? '${trimmed.substring(0, 48)}…' : trimmed)
        : session.title;
    final updatedSession = session.copyWith(
      title: newTitle,
      deviceId: device.id,
      messages: [...session.messages, userMsg],
      status: 'running',
      updatedAt: DateTime.now().toUtc(),
    );
    _updateSession(updatedSession);

    state = state.copyWith(
      isGenerating: true,
      isModelLoading: false,
      streamingContent: '',
      streamingThinkingContent: '',
      activeToolCalls: const [],
      historyGapDetected: false,
      clearError: true,
    );

    final client = ref.read(localBridgeClientProvider);
    _ActiveCloudAgent? startedActive;

    try {
      var active = _cloudAgents[sessionId];
      if (active == null || active.exited || active.deviceId != device.id) {
        await _disposeCloudAgent(sessionId, killRemoteSession: true);
        if (_isStrictOffline()) {
          final latest =
              state.sessions.where((s) => s.id == sessionId).firstOrNull ??
                  updatedSession;
          _updateSession(
            latest.copyWith(
              status: 'stopped',
              updatedAt: DateTime.now().toUtc(),
            ),
          );
          state = state.copyWith(
            error:
                'Strict Offline Mode enabled. Cloud coding agents were stopped.',
          );
          return;
        }
        final engine = _createAgentEngine(session.engine, client);
        active = _ActiveCloudAgent(engine: engine, deviceId: device.id);
        startedActive = active;
        _cloudAgents[sessionId] = active;

        active.subscription = engine.events.listen(
          (event) => _handleAgentEvent(sessionId, active!, event),
          onError: (Object err) {
            active!.lastTurnError = err.toString();
            if (active.activeTurnCompleter != null &&
                !active.activeTurnCompleter!.isCompleted) {
              active.activeTurnCompleter!.complete();
            }
          },
        );

        final agentDefaults = ref
            .read(agentDefaultsProvider.notifier)
            .defaultsFor(updatedSession.engine);
        final resolvedCwd = (agentDefaults.workingFolder != null &&
                agentDefaults.workingFolder!.isNotEmpty)
            ? agentDefaults.workingFolder!
            : ((device.workspaceRoot != null &&
                    device.workspaceRoot!.isNotEmpty)
                ? device.workspaceRoot!
                : '.');

        final handle = await engine.startOrResume(
          device: device,
          token: token,
          cwd: resolvedCwd,
          existingProtocolSessionId: updatedSession.agentSessionId,
          permissionMode: updatedSession.permissionMode,
          enableEgressFilter: updatedSession.egressFilterEnabled,
          preferredModelId:
              updatedSession.model.isNotEmpty ? updatedSession.model : null,
          preferredReasoningLevel: updatedSession.reasoningLevel,
        );
        active.pendingBrief = agentEnvironmentBrief(
          kind: engine.kind,
          device: device,
          cwd: handle.cwd,
          mode: updatedSession.permissionMode,
        );

        // Recheck Strict Offline and agent ownership after awaiting startup:
        // stopAllCloudAgents() may have run before the bridge session ID was
        // known, leaving the newly started remote session alive.
        final offlineAfterStart = _isStrictOffline();
        if (offlineAfterStart || !identical(_cloudAgents[sessionId], active)) {
          if (identical(_cloudAgents[sessionId], active)) {
            _cloudAgents.remove(sessionId);
          }
          await active.subscription?.cancel();
          final remoteBridgeId = handle.bridgeSessionId.isNotEmpty
              ? handle.bridgeSessionId
              : (engine.bridgeSessionId ?? '');
          try {
            await engine.dispose(killRemoteSession: remoteBridgeId.isEmpty);
          } catch (_) {}
          if (remoteBridgeId.isNotEmpty) {
            try {
              await client.deleteAgentSession(
                device: device,
                token: token,
                agentSessionId: remoteBridgeId,
              );
            } catch (_) {}
          }
          if (offlineAfterStart) {
            final latest =
                state.sessions.where((s) => s.id == sessionId).firstOrNull ??
                    updatedSession;
            _updateSession(
              latest.copyWith(
                status: 'stopped',
                updatedAt: DateTime.now().toUtc(),
              ),
            );
            state = state.copyWith(
              error:
                  'Strict Offline Mode enabled. Cloud coding agents were stopped.',
            );
          }
          return;
        }

        if (handle.models.isNotEmpty) {
          unawaited(
            ref
                .read(cachedAgentModelsProvider.notifier)
                .cacheModels(session.engine, handle.models),
          );
        }
        final latestAfterStart =
            state.sessions.where((s) => s.id == sessionId).firstOrNull ??
                updatedSession;
        final resolvedModel = handle.currentModelId ??
            (latestAfterStart.model.isNotEmpty
                ? latestAfterStart.model
                : (handle.models.isNotEmpty ? handle.models.first.id : ''));
        _updateSession(
          latestAfterStart.copyWith(
            agentSessionId: handle.protocolSessionId,
            model: resolvedModel,
            reasoningLevel:
                handle.currentReasoningLevel ?? latestAfterStart.reasoningLevel,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
        state = state.copyWith(
          activeAgentModels: handle.models.isNotEmpty
              ? handle.models
              : state.activeAgentModels,
          activeReasoningLevels: handle.reasoningLevels,
          activeSlashCommands: handle.commands,
        );
      }

      if (_isStrictOffline() || !identical(_cloudAgents[sessionId], active)) {
        if (identical(_cloudAgents[sessionId], active)) {
          await _disposeCloudAgent(sessionId, killRemoteSession: true);
        }
        if (_isStrictOffline()) {
          final latest =
              state.sessions.where((s) => s.id == sessionId).firstOrNull ??
                  updatedSession;
          _updateSession(
            latest.copyWith(
              status: 'stopped',
              updatedAt: DateTime.now().toUtc(),
            ),
          );
          state = state.copyWith(
            error:
                'Strict Offline Mode enabled. Cloud coding agents were stopped.',
          );
        }
        return;
      }

      active.textBuffer.clear();
      active.thoughtBuffer.clear();
      active.lastTurnError = null;
      active.savedParts = 0;
      active.savedCallIds.clear();
      final turnDone = Completer<void>();
      active.activeTurnCompleter = turnDone;

      final brief = active.pendingBrief;
      active.pendingBrief = null;
      await active.engine.prompt(
        brief == null ? trimmed : '$brief\n\n$trimmed',
        images: images == null ? null : ChatImages.embed(images),
      );
      await turnDone.future;

      final mainText = active.textBuffer.toString().trim();
      final thinkingText = active.thoughtBuffer.toString().trim();
      final errText = active.lastTurnError;
      final settledCalls = state.activeToolCalls.isNotEmpty
          ? [for (final r in _settledToolCalls()) r.encode()]
          : null;

      final content = errText != null && mainText.isEmpty
          ? errText
          : (mainText.isNotEmpty
              ? mainText
              : (active.savedParts > 0
                  ? ''
                  : (settledCalls != null
                      ? 'Done.'
                      : 'No response generated.')));
      final nothingLeft =
          content.isEmpty && thinkingText.isEmpty && settledCalls == null;

      final assistantMsg = ChatMessage(
        role: 'assistant',
        content: content,
        timestamp: DateTime.now(),
        thinkingContent: thinkingText.isNotEmpty ? thinkingText : null,
        toolCalls: settledCalls,
      );

      final latest =
          state.sessions.where((s) => s.id == sessionId).firstOrNull ??
              updatedSession;
      _updateSession(
        latest.copyWith(
          messages: [...latest.messages, if (!nothingLeft) assistantMsg],
          status: errText != null ? 'stopped' : 'idle',
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      if (errText != null) {
        state = state.copyWith(error: errText);
      }
    } catch (e) {
      final offline = _isStrictOffline();
      await _disposeCloudAgent(sessionId, killRemoteSession: offline);
      if (startedActive != null) {
        final sid = startedActive.engine.bridgeSessionId ?? '';
        await startedActive.subscription?.cancel();
        if (offline || !identical(_cloudAgents[sessionId], startedActive)) {
          try {
            await startedActive.engine.dispose(
              killRemoteSession: sid.isEmpty && offline,
            );
          } catch (_) {}
          if (sid.isNotEmpty && offline) {
            try {
              await client.deleteAgentSession(
                device: device,
                token: token,
                agentSessionId: sid,
              );
            } catch (_) {}
          }
        }
      }
      final latest =
          state.sessions.where((s) => s.id == sessionId).firstOrNull ??
              updatedSession;
      if (offline) {
        _updateSession(
          latest.copyWith(
            status: 'stopped',
            updatedAt: DateTime.now().toUtc(),
          ),
        );
        state = state.copyWith(
          error:
              'Strict Offline Mode enabled. Cloud coding agents were stopped.',
        );
      } else {
        final errMsg = ChatMessage(
          role: 'assistant',
          content: 'Agent error: ${e is StateError ? e.message : e}',
          timestamp: DateTime.now(),
          toolCalls: state.activeToolCalls.isNotEmpty
              ? [for (final r in _settledToolCalls()) r.encode()]
              : null,
        );
        _updateSession(
          latest.copyWith(
            messages: [...latest.messages, errMsg],
            status: 'stopped',
            updatedAt: DateTime.now().toUtc(),
          ),
        );
        state = state.copyWith(error: e is StateError ? e.message : '$e');
      }
    } finally {
      _pendingAgentPermissions
          .removeWhere((_, value) => value.sessionId == sessionId);
      ref
          .read(agentCommandTasksProvider.notifier)
          .settleSessionTurn(device.id, sessionId);
      state = state.copyWith(
        isGenerating: false,
        isModelLoading: false,
        streamingContent: '',
        streamingThinkingContent: '',
        activeToolCalls: const [],
      );
    }
  }

  /// In Bypass all, answers a cloud agent's permission request with "allow"
  /// without showing it to the user, whatever it asks for.
  bool _autoApproveInBypassAll(
    String sessionId,
    _ActiveCloudAgent active,
    AgentPermissionRequest request,
    String callId,
  ) {
    final session = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (session?.permissionMode != CodePermissionMode.bypassAll) return false;
    final allow = request.options
            .where((o) => o.kind == 'allow_once')
            .firstOrNull ??
        request.options.where((o) => o.kind.startsWith('allow')).firstOrNull;
    unawaited(
      active.engine.answerPermission(
        request.requestId,
        selectedOptionId: allow?.optionId,
        approved: true,
        cancelled: false,
      ),
    );
    if (state.activeSessionId == sessionId) {
      state = state.copyWith(activeToolCalls: [
        for (final r in state.activeToolCalls)
          if (r.id == callId) r.copyWith(status: ToolCallStatus.running) else r,
      ]);
    }
    return true;
  }

  /// How often a growing reply is drawn: about 15 times a second.
  static const _screenInterval = Duration(milliseconds: 66);

  /// Shows what the agent wrote so far. Pieces that follow each other closely
  /// are shown together.
  void _showStreaming(String sessionId, _ActiveCloudAgent active) {
    if (active.nextUpdate?.isActive ?? false) {
      active.updateWaits = true;
      return;
    }
    if (state.activeSessionId == sessionId && state.isGenerating) {
      state = state.copyWith(
        streamingContent: active.textBuffer.toString(),
        streamingThinkingContent: active.thoughtBuffer.toString(),
      );
    }
    active.updateWaits = false;
    active.nextUpdate = Timer(_screenInterval, () {
      if (active.updateWaits) _showStreaming(sessionId, active);
    });
  }

  void _handleAgentEvent(
    String sessionId,
    _ActiveCloudAgent active,
    AgentTurnEvent event,
  ) {
    final isCurrent = state.activeSessionId == sessionId;
    switch (event) {
      case AgentContextCompacted(:final tokensBefore):
        // Steps run before compacting stay above its line.
        _saveCloudPart(sessionId, active, stepsAlone: true);
        if (isCurrent) {
          _appendMessage(sessionId, compactionMarker(tokensBefore));
          active.savedParts++;
        }
      case AgentTextDelta(:final text):
        active.textBuffer.write(text);
        _showStreaming(sessionId, active);
      case AgentThoughtDelta(:final text):
        _saveCloudPart(sessionId, active);
        active.thoughtBuffer.write(text);
        _showStreaming(sessionId, active);
      case AgentToolCallEvent():
        // A late update to a step that is already saved needs no new card.
        if (active.savedCallIds.contains(event.id)) return;
        if (!state.activeToolCalls.any((r) => r.id == event.id)) {
          _saveCloudPart(sessionId, active);
        }
        final device = ref
            .read(codeDevicesProvider)
            .devices
            .where((d) => d.id == active.deviceId)
            .firstOrNull;
        final session =
            state.sessions.where((s) => s.id == sessionId).firstOrNull;
        final sessionModel =
            (session != null && session.model.trim().isNotEmpty)
                ? session.model.trim()
                : null;
        ref.read(agentCommandTasksProvider.notifier).recordAgentToolCall(
              deviceId: active.deviceId,
              deviceName: device?.name,
              backend: device?.backend,
              sessionId: sessionId,
              engine: active.engine.kind,
              event: event,
              model: sessionModel,
            );
        final updatedCalls = upsertAgentToolRecord(
          state.activeToolCalls,
          event,
          appName: active.engine.kind.displayName,
        );
        if (isCurrent) {
          state = state.copyWith(activeToolCalls: updatedCalls);
        }
      case AgentPermissionRequested(:final request):
        final callId = request.toolCallId.isNotEmpty
            ? request.toolCallId
            : request.requestId;
        if (!state.activeToolCalls.any((r) => r.id == callId)) {
          _saveCloudPart(sessionId, active);
        }
        if (_autoApproveInBypassAll(sessionId, active, request, callId)) {
          return;
        }
        _pendingAgentPermissions[callId] = (
          sessionId: sessionId,
          requestId: request.requestId,
        );
        final permOptions = [
          for (final opt in request.options)
            {
              'optionId': opt.optionId,
              'name': opt.label,
              'kind': opt.kind,
            },
        ];
        final args = <String, dynamic>{
          if (request.command != null && request.command!.isNotEmpty)
            'command': request.command,
          if (request.path != null && request.path!.isNotEmpty)
            'path': request.path,
        };
        final existingIdx =
            state.activeToolCalls.indexWhere((r) => r.id == callId);
        final updatedCalls = List<ToolCallRecord>.from(state.activeToolCalls);
        if (existingIdx >= 0) {
          final prev = updatedCalls[existingIdx];
          updatedCalls[existingIdx] = prev.copyWith(
            humanSummary:
                request.title.isNotEmpty ? request.title : prev.humanSummary,
            status: ToolCallStatus.awaitingConfirmation,
            arguments: args.isNotEmpty ? args : prev.arguments,
            diffPath: request.path ?? prev.diffPath,
            diffOldText: request.diffOldText ?? prev.diffOldText,
            diffNewText: request.diffNewText ?? prev.diffNewText,
            permissionOptions: permOptions,
          );
        } else {
          updatedCalls.add(
            ToolCallRecord(
              id: callId,
              toolName: request.toolName,
              appName: active.engine.kind.displayName,
              humanSummary: request.title,
              status: ToolCallStatus.awaitingConfirmation,
              arguments: args,
              diffPath: request.path,
              diffOldText: request.diffOldText,
              diffNewText: request.diffNewText,
              permissionOptions: permOptions,
            ),
          );
        }
        if (isCurrent) {
          state = state.copyWith(activeToolCalls: updatedCalls);
        }
      case AgentPlanUpdated(:final entries):
        if (isCurrent) {
          state = state.copyWith(activePlanEntries: entries);
        }
      case AgentUsageUpdated(:final usage):
        if (isCurrent) {
          state = state.copyWith(activeUsage: usage);
        }
      case AgentConfigUpdated():
        if (event.models.isNotEmpty) {
          unawaited(
            ref
                .read(cachedAgentModelsProvider.notifier)
                .cacheModels(active.engine.kind, event.models),
          );
        }
        if (isCurrent) {
          state = state.copyWith(
            activeAgentModels: event.models.isNotEmpty
                ? event.models
                : state.activeAgentModels,
            activeReasoningLevels: event.reasoningLevels.isNotEmpty
                ? event.reasoningLevels
                : state.activeReasoningLevels,
          );
        }
        if (event.currentModelId != null ||
            event.currentReasoningLevel != null) {
          final target =
              state.sessions.where((s) => s.id == sessionId).firstOrNull;
          if (target != null) {
            _updateSession(
              target.copyWith(
                model: event.currentModelId ?? target.model,
                reasoningLevel:
                    event.currentReasoningLevel ?? target.reasoningLevel,
              ),
            );
          }
        }
      case AgentCommandsUpdated(:final commands):
        if (isCurrent) {
          state = state.copyWith(activeSlashCommands: commands);
        }
      case AgentHistoryGap():
        ref
            .read(agentCommandTasksProvider.notifier)
            .markSessionGap(active.deviceId, sessionId);
        if (isCurrent) {
          state = state.copyWith(historyGapDetected: true);
        }
      case AgentEgressBlocked(:final host):
        if (isCurrent && !state.blockedEgressHosts.contains(host)) {
          state = state.copyWith(
            blockedEgressHosts: [...state.blockedEgressHosts, host],
          );
        }
      case AgentNotice():
        break;
      case AgentTurnCompleted(:final stopReason):
        ref.read(agentCommandTasksProvider.notifier).settleSessionTurn(
              active.deviceId,
              sessionId,
              cancelled: stopReason == 'cancelled',
            );
        if (active.activeTurnCompleter != null &&
            !active.activeTurnCompleter!.isCompleted) {
          active.activeTurnCompleter!.complete();
        }
      case AgentProcessExited(:final exitCode, :final message):
        ref
            .read(agentCommandTasksProvider.notifier)
            .markSessionExited(active.deviceId, sessionId);
        active.exited = true;
        active.lastTurnError = message ??
            '${active.engine.kind.displayName} exited (code ${exitCode ?? -1}).';
        if (active.activeTurnCompleter != null &&
            !active.activeTurnCompleter!.isCompleted) {
          active.activeTurnCompleter!.complete();
        }
      case AgentErrorEvent(:final message):
        ref
            .read(agentCommandTasksProvider.notifier)
            .settleSessionTurn(active.deviceId, sessionId, failed: true);
        active.lastTurnError = message;
        if (active.activeTurnCompleter != null &&
            !active.activeTurnCompleter!.isCompleted) {
          active.activeTurnCompleter!.complete();
        }
    }
  }

  /// Saves the reply so far as its own message once text is followed by more
  /// thinking or steps, so what comes next shows below the text, in order.
  /// Waits while a step is still running, whose card would then be split off.
  bool _saveReplyPart(
    String sessionId,
    String text,
    String thinking, {
    bool stepsAlone = false,
  }) {
    final busy = state.activeToolCalls.any(
      (r) =>
          r.status == ToolCallStatus.running ||
          r.status == ToolCallStatus.awaitingConfirmation,
    );
    final empty = text.trim().isEmpty &&
        !(stepsAlone && state.activeToolCalls.isNotEmpty);
    if (state.activeSessionId != sessionId || empty || busy) {
      return false;
    }
    _appendMessage(
      sessionId,
      ChatMessage(
        role: 'assistant',
        content: text.trim(),
        timestamp: DateTime.now(),
        thinkingContent: thinking.trim().isEmpty ? null : thinking.trim(),
        toolCalls: state.activeToolCalls.isEmpty
            ? null
            : [for (final r in state.activeToolCalls) r.encode()],
      ),
    );
    state = state.copyWith(
      activeToolCalls: const [],
      streamingContent: '',
      streamingThinkingContent: '',
    );
    return true;
  }

  void _saveCloudPart(
    String sessionId,
    _ActiveCloudAgent active, {
    bool stepsAlone = false,
  }) {
    final ids = [for (final r in state.activeToolCalls) r.id];
    final saved = _saveReplyPart(
      sessionId,
      active.textBuffer.toString(),
      active.thoughtBuffer.toString(),
      stepsAlone: stepsAlone,
    );
    if (!saved) return;
    active.updateWaits = false;
    active.savedParts++;
    active.savedCallIds.addAll(ids);
    active.textBuffer.clear();
    active.thoughtBuffer.clear();
  }

  void _appendMessage(String sessionId, ChatMessage message) {
    final session = state.sessions.where((s) => s.id == sessionId).firstOrNull;
    if (session == null) return;
    _updateSession(
      session.copyWith(
        messages: [...session.messages, message],
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  /// Tool cards that never got a result (the turn failed or stopped) are
  /// saved as failed, so a run the user approved is not shown as still
  /// running or as declined.
  List<ToolCallRecord> _settledToolCalls() => [
        for (final r in state.activeToolCalls)
          if (r.status == ToolCallStatus.running ||
              r.status == ToolCallStatus.awaitingConfirmation)
            r.copyWith(
              status: ToolCallStatus.failed,
              error: r.error ?? 'The reply stopped before this step finished.',
              humanSummary: ToolCallRecord.buildHumanSummary(
                r.toolName,
                r.arguments,
                status: ToolCallStatus.failed,
              ),
            )
          else
            r,
      ];

  void _updateSession(CodeSession updated) {
    final next = [
      for (final s in state.sessions)
        if (s.id == updated.id) updated else s,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    state = state.copyWith(sessions: next);
    unawaited(_persist(next));
  }
}

final codeSessionsProvider =
    NotifierProvider<CodeSessionsNotifier, CodeSessionsState>(
  CodeSessionsNotifier.new,
);

/// Mirrors command executions emitted by cloud coding agents (`AcpEngine`,
/// `CodexEngine`, `ClaudeAgentEngine`, `PiEngine`) into a bounded per-device
/// history (up to [kMaxAgentTasksPerDevice] per device, 512 KiB output buffer
/// per item) that outlives per-turn `activeToolCalls`.
class AgentCommandTasksNotifier extends Notifier<List<CodeTaskItem>> {
  @override
  List<CodeTaskItem> build() => const [];

  static bool isCommandExecution(
    CodeEngineKind engine,
    AgentToolCallEvent event,
  ) {
    if (!engine.isCloud) return false;
    if (event.kind == 'execute') return true;
    if (engine == CodeEngineKind.claude && event.toolName == 'Bash') {
      return true;
    }
    if (engine == CodeEngineKind.pi && event.toolName.toLowerCase() == 'bash') {
      return true;
    }
    return false;
  }

  void recordAgentToolCall({
    required String deviceId,
    required String sessionId,
    required CodeEngineKind engine,
    required AgentToolCallEvent event,
    String? deviceName,
    ShellBackendType? backend,
    String? model,
    String? subagentName,
    String? subagentSeed,
    DateTime? now,
  }) {
    final id = CodeTaskItem.agentTaskId(
      deviceId: deviceId,
      sessionId: sessionId,
      toolCallId: event.id,
    );
    final existingIdx = state.indexWhere((t) => t.id == id);
    if (existingIdx < 0 && !isCommandExecution(engine, event)) {
      return;
    }

    final ts = (now ?? DateTime.now()).toUtc();
    final nextStatus = CodeTaskStatus.fromAgentToolStatus(event.status);
    final existing = existingIdx >= 0 ? state[existingIdx] : null;

    // Protect against history replay or duplicate start frames resurrecting an
    // already finished task into a stuck running spinner.
    // `interrupted` and `unknown` are guesses (lost connection, replay gap), so
    // a later live frame may set them running again.
    if (existing != null &&
        !existing.isRunning &&
        nextStatus.isRunning &&
        existing.status != CodeTaskStatus.interrupted &&
        existing.status != CodeTaskStatus.unknown) {
      return;
    }

    final inputCmd = event.input['command'];
    final commandFromInput = inputCmd is List
        ? inputCmd.join(' ')
        : (inputCmd is String && inputCmd.trim().isNotEmpty ? inputCmd : null);
    final command = event.command ??
        commandFromInput ??
        existing?.command ??
        (event.title.isNotEmpty ? event.title : event.toolName);
    final cwd = event.cwd ??
        (event.input['cwd'] is String ? event.input['cwd'] as String : null) ??
        existing?.cwd ??
        '';
    final isBackgroundManaged = engine == CodeEngineKind.claude &&
        nextStatus.isRunning &&
        (event.isBackground || (existing?.isBackgroundManaged ?? false));

    final CodeTaskStopMode stopMode;
    if (!nextStatus.isRunning || sessionId == 'chat') {
      // Chat commands stop with the chat's own Stop button.
      stopMode = CodeTaskStopMode.none;
    } else if (event.canCancelIndividually ||
        existing?.stopMode == CodeTaskStopMode.exact) {
      stopMode = CodeTaskStopMode.exact;
    } else {
      stopMode = CodeTaskStopMode.turn;
    }

    CodeTaskItem updated;
    if (existing == null) {
      final capped = capTaskOutput(event.output ?? '');
      updated = CodeTaskItem(
        id: id,
        deviceId: deviceId,
        deviceName: deviceName,
        backend: backend,
        source: CodeTaskSource.fromEngine(engine),
        agentKind: engine,
        agentId: engine.wireId,
        sessionId: sessionId,
        toolCallId: event.id,
        externalProcessId: event.processId,
        title: event.title.isNotEmpty ? event.title : command,
        command: command,
        cwd: cwd,
        status: nextStatus,
        startedAt: ts,
        finishedAt: nextStatus.isRunning ? null : ts,
        durationMs: event.durationMs,
        exitCode: event.exitCode,
        output: capped.text,
        outputTruncated: capped.truncated,
        stopMode: stopMode,
        isBackgroundManaged: isBackgroundManaged,
        model: model,
        subagentName: subagentName,
        subagentSeed: subagentSeed,
      );
    } else {
      updated = existing.copyWith(
        deviceName: deviceName ?? existing.deviceName,
        backend: backend ?? existing.backend,
        externalProcessId: event.processId ?? existing.externalProcessId,
        title: event.title.isNotEmpty ? event.title : existing.title,
        command: command,
        cwd: cwd,
        status: nextStatus,
        finishedAt: nextStatus.isRunning ? null : (existing.finishedAt ?? ts),
        clearFinishedAt: nextStatus.isRunning,
        durationMs: event.durationMs ?? existing.durationMs,
        exitCode: event.exitCode ?? existing.exitCode,
        stopMode: stopMode,
        isBackgroundManaged: isBackgroundManaged,
        model: model ?? existing.model,
        subagentName: subagentName ?? existing.subagentName,
        subagentSeed: subagentSeed ?? existing.subagentSeed,
      );
      if (event.output != null) {
        updated = event.appendOutput
            ? updated.withAppendedOutput(event.output!)
            : updated.withReplacedOutput(event.output!);
      }
    }

    final next = List<CodeTaskItem>.from(state);
    if (existingIdx >= 0) {
      next[existingIdx] = updated;
    } else {
      next.insert(0, updated);
    }
    state = _enforcePerDeviceLimit(next, deviceId);
  }

  /// Marks any currently running tasks for ([deviceId], [sessionId]) as
  /// [CodeTaskStatus.unknown] when the bridge replay buffer reports a `gap`.
  void markSessionGap(String deviceId, String sessionId) {
    var changed = false;
    final next = [
      for (final t in state)
        if (t.deviceId == deviceId && t.sessionId == sessionId && t.isRunning)
          () {
            changed = true;
            return t.copyWith(
              status: CodeTaskStatus.unknown,
              stopMode: CodeTaskStopMode.none,
              isBackgroundManaged: false,
            );
          }()
        else
          t,
    ];
    if (changed) state = next;
  }

  /// Settles foreground commands when a turn ends without a final tool event.
  /// Claude `run_in_background` tasks remain running (with [CodeTaskStopMode.none])
  /// until the agent session exits or `TaskStop`/`KillShell` completes.
  void settleSessionTurn(
    String deviceId,
    String sessionId, {
    bool cancelled = false,
    bool failed = false,
    DateTime? now,
  }) {
    final ts = (now ?? DateTime.now()).toUtc();
    var changed = false;
    final next = [
      for (final t in state)
        if (t.deviceId == deviceId && t.sessionId == sessionId && t.isRunning)
          () {
            if (!cancelled &&
                !failed &&
                t.source == CodeTaskSource.codex &&
                t.stopMode == CodeTaskStopMode.exact) {
              return t;
            }
            changed = true;
            if (t.isBackgroundManaged) {
              return t.copyWith(stopMode: CodeTaskStopMode.none);
            }
            return t.copyWith(
              status: cancelled
                  ? CodeTaskStatus.stopped
                  : (failed
                      ? CodeTaskStatus.interrupted
                      : CodeTaskStatus.completed),
              finishedAt: ts,
              stopMode: CodeTaskStopMode.none,
            );
          }()
        else
          t,
    ];
    if (changed) state = next;
  }

  /// Transitions all running commands for ([deviceId], [sessionId]) when the
  /// agent subprocess exits so no spinner is left stuck.
  void markSessionExited(
    String deviceId,
    String sessionId, {
    DateTime? now,
  }) {
    final ts = (now ?? DateTime.now()).toUtc();
    var changed = false;
    final next = [
      for (final t in state)
        if (t.deviceId == deviceId && t.sessionId == sessionId && t.isRunning)
          () {
            changed = true;
            return t.copyWith(
              status: t.isBackgroundManaged
                  ? CodeTaskStatus.stopped
                  : CodeTaskStatus.interrupted,
              finishedAt: ts,
              stopMode: CodeTaskStopMode.none,
              isBackgroundManaged: false,
            );
          }()
        else
          t,
    ];
    if (changed) state = next;
  }

  /// Marks all running commands for [deviceId] as interrupted (for example,
  /// after a bridge restart or disconnect).
  void markDeviceInterrupted(String deviceId, {DateTime? now}) {
    final ts = (now ?? DateTime.now()).toUtc();
    var changed = false;
    final next = [
      for (final t in state)
        if (t.deviceId == deviceId && t.isRunning)
          () {
            changed = true;
            return t.copyWith(
              status: CodeTaskStatus.interrupted,
              finishedAt: ts,
              stopMode: CodeTaskStopMode.none,
              isBackgroundManaged: false,
            );
          }()
        else
          t,
    ];
    if (changed) state = next;
  }

  void markTaskStopped(String taskId, {DateTime? now}) {
    final ts = (now ?? DateTime.now()).toUtc();
    var changed = false;
    final next = [
      for (final t in state)
        if (t.id == taskId && t.isRunning)
          () {
            changed = true;
            return t.copyWith(
              status: CodeTaskStatus.stopped,
              finishedAt: ts,
              stopMode: CodeTaskStopMode.none,
              isBackgroundManaged: false,
            );
          }()
        else
          t,
    ];
    if (changed) state = next;
  }

  void downgradeStopModeToTurn(String taskId) {
    var changed = false;
    final next = [
      for (final t in state)
        if (t.id == taskId &&
            t.isRunning &&
            t.stopMode == CodeTaskStopMode.exact)
          () {
            changed = true;
            return t.copyWith(stopMode: CodeTaskStopMode.turn);
          }()
        else
          t,
    ];
    if (changed) state = next;
  }

  void removeDeviceTasks(String deviceId) {
    final next =
        state.where((t) => t.deviceId != deviceId).toList(growable: false);
    if (next.length != state.length) {
      state = next;
    }
  }

  List<CodeTaskItem> _enforcePerDeviceLimit(
    List<CodeTaskItem> items,
    String deviceId,
  ) {
    final deviceItems = items.where((t) => t.deviceId == deviceId).toList();
    if (deviceItems.length <= kMaxAgentTasksPerDevice) {
      return List<CodeTaskItem>.unmodifiable(items);
    }
    final overflow = deviceItems.length - kMaxAgentTasksPerDevice;
    // Prefer evicting oldest finished items first; fall back to oldest overall.
    final evictionOrder = List<CodeTaskItem>.from(deviceItems)
      ..sort((a, b) {
        if (a.isRunning != b.isRunning) {
          return a.isRunning ? 1 : -1;
        }
        return a.startedAt.compareTo(b.startedAt);
      });
    final toDrop = evictionOrder.take(overflow).map((t) => t.id).toSet();
    return List<CodeTaskItem>.unmodifiable(
      items.where((t) => !toDrop.contains(t.id)),
    );
  }
}

final agentCommandTasksProvider =
    NotifierProvider<AgentCommandTasksNotifier, List<CodeTaskItem>>(
  AgentCommandTasksNotifier.new,
);

/// Unified Background Tasks list merging bridge `/v1/jobs` and mirrored cloud
/// agent commands, sorted newest first.
final codeTasksProvider = Provider<List<CodeTaskItem>>((ref) {
  final bridgeJobs = ref.watch(codeDevicesProvider.select((s) => s.jobs));
  final agentTasks = ref.watch(agentCommandTasksProvider);
  final merged = <CodeTaskItem>[
    for (final job in bridgeJobs) CodeTaskItem.fromBridgeJob(job),
    ...agentTasks,
  ]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  return List<CodeTaskItem>.unmodifiable(merged);
});

/// Total count of currently running tasks (bridge jobs + agent commands).
final runningCodeTasksCountProvider = Provider<int>((ref) {
  return ref.watch(codeTasksProvider).where((t) => t.isRunning).length;
});
