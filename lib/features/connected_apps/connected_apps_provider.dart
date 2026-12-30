import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../services/generation_pipeline.dart';
import '../../services/inference_service.dart';
import '../../services/network_policy_service.dart';
import '../../services/openai_server_service.dart';
import '../chat/presentation/providers/chat_provider.dart';
import '../chat/presentation/providers/models_provider.dart';
import '../code/providers/code_providers.dart';
import '../code/services/agent_chat_inference_service.dart';

/// Another app the user lets use Blorple's models.
typedef ConnectedApp = ({String package, String label});

/// Answers connected apps on 127.0.0.1. Separate from the API server in
/// Settings, so neither one changes who can reach the other.
final connectedAppsServerProvider = Provider<OpenAiServerService>((ref) {
  Timer? idle;
  final models = ServedModels(ref);
  final service = OpenAiServerService(
    pipeline: ref.watch(generationPipelineProvider),
    listModels: () async {
      final list = await models.read();
      final selected = ref.read(chatProvider).selectedModel;
      return [
        for (final model in list)
          if (model.availabilityState == 'ready')
            ServedModel(
              id: model.id,
              name: model.name,
              backend: model.isLocal
                  ? InferenceBackend.local
                  : InferenceBackend.remote,
              supportsVision: model.supportsVision,
              provider: model.providerLabel,
              engine: model.engine,
              leavesDevice: model.leavesDevice,
              selected: model.id == selected,
            ),
      ];
    },
    embed: (_, __) => throw const FormatException('Not available.'),
    isStrictOffline: () => NetworkPolicyService().isStrictOfflineMode,
    reply: (request, cancel) {
      final split = _systemApart(request);
      if (!AgentChatInferenceService.isAgentModel(request.modelId)) {
        return ref.read(generationPipelineProvider).stream(
              split,
              options: GenerationOptions(
                enableMemory: false,
                enableTools: false,
                enableMemoryExtraction: false,
                enableBackgroundCompaction: false,
                cancellationToken: cancel,
              ),
            );
      }
      // A session of its own that shares nothing with the chat and may use
      // none of the agent's tools. It ends when the app goes quiet.
      if (NetworkPolicyService().isStrictOfflineMode) {
        throw const InferenceError('Strict Offline is on.');
      }
      final agents = ref.read(connectedAppsAgentProvider);
      idle?.cancel();
      idle = Timer(
        const Duration(minutes: 5),
        () => unawaited(agents.unloadModel(request.modelId)),
      );
      return agents.chatStream(split);
    },
  );
  ref.onDispose(() {
    idle?.cancel();
    unawaited(service.stopServer());
  });
  return service;
});

/// The models for connected apps. Finding them asks every provider, which can
/// take seconds, so an app gets the last list and the next one is found behind
/// it.
class ServedModels {
  ServedModels(this._ref);

  final Ref _ref;
  Future<List<UnifiedModel>>? _finding;
  final _found = Stopwatch();

  /// How old a list may get before a request has it found again.
  static const _fresh = Duration(seconds: 30);

  /// How long an app waits when something changed since the last list.
  static const _patience = Duration(seconds: 1);

  Future<List<UnifiedModel>> read() async {
    if (!_ref.exists(unifiedModelsProvider)) return _find();
    final now = _ref.read(unifiedModelsProvider);
    final last = now.value ?? const [];
    final offline = NetworkPolicyService().isStrictOfflineMode;
    final wasOffline =
        last.any((model) => model.availabilityState == 'strict_offline');
    if (last.isEmpty || wasOffline && !offline) return _find();
    final list = applyStrictOfflineAvailability(last, strictOffline: offline);
    if (now.isLoading) return _find().timeout(_patience, onTimeout: () => list);
    if (!_found.isRunning || _found.elapsed > _fresh) {
      _find().ignore();
    }
    return list;
  }

  Future<List<UnifiedModel>> _find() =>
      _finding ??= readModelsAfresh(_ref).whenComplete(() {
        _finding = null;
        _found
          ..reset()
          ..start();
      });
}

/// [request] with its system messages as the system prompt, which is where
/// every backend expects them.
ChatRequest _systemApart(ChatRequest request) => ChatRequest(
      modelId: request.modelId,
      messages: [
        for (final message in request.messages)
          if (message.role != 'system') message,
      ],
      systemPrompt: [
        for (final message in request.messages)
          if (message.role == 'system') message.content,
      ].join('\n\n'),
      temperature: request.temperature,
      topP: request.topP,
      maxTokens: request.maxTokens,
      enableThinking: request.enableThinking,
      responseFormat: request.responseFormat,
    );

/// The apps the user allowed. Android keeps the list, because it is Android
/// that knows which app is asking (see ConnectedApps.kt).
class ConnectedAppsNotifier extends AsyncNotifier<List<ConnectedApp>> {
  static const channel = MethodChannel('pocketllm_lite/connected_apps');

  @override
  Future<List<ConnectedApp>> build() async {
    channel.setMethodCallHandler(_onCall);
    ref.onDispose(() => channel.setMethodCallHandler(null));
    try {
      await channel.invokeMethod<void>('ready');
      return await _load();
    } on MissingPluginException {
      return const []; // not Android
    }
  }

  Future<List<ConnectedApp>> _load() async {
    final list = await channel.invokeListMethod<Object?>('list') ?? const [];
    return [
      for (final app in list.cast<Map<Object?, Object?>>())
        (package: '${app['package']}', label: '${app['label']}'),
    ];
  }

  Future<Object?> _onCall(MethodCall call) async {
    if (call.method != 'connect') throw MissingPluginException();
    final server = ref.read(connectedAppsServerProvider);
    if (!server.isRunning) {
      await server.startServer(
        OpenAiServerConfig(
          enabled: true,
          port: 0,
          // Nobody gets this one: each app has its own.
          apiKey: OpenAiServerService.generateApiKey(),
          requestTimeout: const Duration(minutes: 3),
        ),
      );
    }
    final key = server.issueAppKey(call.arguments as String);
    state = AsyncData(await _load());
    return {'port': server.boundPort, 'key': key};
  }

  Future<void> remove(String package) async {
    ref.read(connectedAppsServerProvider).revokeAppKey(package);
    await channel.invokeMethod<void>('remove', package);
    state = AsyncData(await _load());
  }
}

final connectedAppsProvider =
    AsyncNotifierProvider<ConnectedAppsNotifier, List<ConnectedApp>>(
  ConnectedAppsNotifier.new,
);
