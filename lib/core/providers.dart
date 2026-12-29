import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../services/error_log_service.dart';
import '../services/inference_service_factory.dart';
import '../services/inference_service.dart';
import '../services/ollama_service.dart';
import '../services/storage_service.dart';
import '../services/huggingface_service.dart';
import '../services/tool_calling_service.dart';
import '../services/generation_pipeline.dart';
import '../services/storage_rolling_summary_repository.dart';
import '../services/remote_provider_registry.dart';
import '../services/reminder_service.dart';
import '../services/remote_usage.dart';
import '../services/chat_diagnostics.dart';
import '../services/chat_template_presets.dart';
import '../services/chatgpt_auth_service.dart';
import '../services/openai_server_service.dart';
import '../services/openai_compatible_inference_service.dart';
import '../services/app_secret_service.dart';
import '../services/device_tool_action_service.dart';
import '../services/device_spec_service.dart';
import '../services/device_telemetry_service.dart';
import '../services/external_navigation_service.dart';
import '../services/folder_connector_service.dart';
import '../services/local_app_connector_service.dart';
import '../services/mcp_client_service.dart';
import '../services/automation_checker.dart';
import '../services/automation_runner.dart';
import '../services/automation_scheduler.dart';
import '../services/project_service.dart';
import '../services/embedding_service.dart';
import '../services/rag_service.dart';
import '../services/tool_permission_store.dart';
import '../services/background_task_service.dart';
import '../services/audio_recording_service.dart';
import '../services/audio_transcription_service.dart';
import '../services/model_download_service.dart';
import '../services/model_storage_service.dart';
import '../services/network_gateway.dart';
import '../services/network_policy_service.dart';
import '../services/search/search_module.dart';
import '../features/automations/domain/automation.dart';
import '../features/chat/presentation/providers/audio_provider.dart';
import '../features/chat/presentation/providers/chat_provider.dart';
import '../features/code/domain/code_models.dart' show CodeSession;
import '../features/code/providers/code_providers.dart';
import '../features/code/services/code_bridge_tools.dart';
import '../services/project_chats.dart';
import '../features/rag/domain/rag_models.dart' show activeEmbeddingModelId;
import 'constants/app_constants.dart';
import 'presets/performance_preset_provider.dart';

export 'presets/performance_preset_provider.dart'
    show
        LiteSuggestionDismissedNotifier,
        PerformancePresetNotifier,
        liteSuggestionDismissedProvider,
        performancePresetProvider;

final storageServiceProvider = Provider<StorageService>((ref) {
  throw UnimplementedError('StorageService must be initialized in main.dart');
});

final backgroundTaskServiceProvider = Provider<BackgroundTaskService>((ref) {
  throw UnimplementedError(
    'BackgroundTaskService must be initialized in main.dart',
  );
});

final audioRecordingServiceProvider = Provider<AudioRecordingService>((ref) {
  final service = AudioRecordingService(
    onBeforeStart: () => ref.read(ttsProvider.notifier).stop(),
  );
  ref.onDispose(service.dispose);
  return service;
});

final audioTranscriptionServiceProvider = Provider<AudioTranscriptionService>((
  ref,
) {
  final service = AudioTranscriptionService(
    storage: ref.read(storageServiceProvider),
    tasks: ref.read(backgroundTaskServiceProvider),
    models: ref.read(modelStorageServiceProvider),
    makeRoom: (bytes) =>
        ref.read(inferenceServiceFactoryProvider).makeRoomForSpeech(bytes),
    documentsDirectory: getApplicationDocumentsDirectory,
  );
  unawaited(service.restore());
  return service;
});

final modelStorageServiceProvider = Provider<ModelStorageService>((ref) {
  return ModelStorageService.instance;
});

final modelDownloadServiceProvider = Provider<ModelDownloadService>((ref) {
  return ModelDownloadService(
    tasks: ref.watch(backgroundTaskServiceProvider),
    storage: ref.watch(modelStorageServiceProvider),
  );
});

final appSecretServiceProvider = Provider<AppSecretService>((ref) {
  return const AppSecretService();
});

/// Web search settings, keys and MCP servers (see lib/services/search/).
final searchConfigSourceProvider = Provider<AppSearchConfigSource>((ref) {
  return AppSearchConfigSource(
    storage: ref.watch(storageServiceProvider),
    secrets: ref.watch(appSecretServiceProvider),
    webSearchAllowed: () => NetworkPolicyService().isTavilySearchEnabled,
  );
});

/// The multi-provider search router shared by tools and Settings.
final searchRouterProvider = Provider<SearchRouter>((ref) {
  final router = buildSearchRouter(
    gateway: NetworkGateway(),
    configSource: ref.watch(searchConfigSourceProvider),
  );
  ref.onDispose(router.dispose);
  return router;
});

final externalNavigationServiceProvider = Provider<ExternalNavigationService>((
  ref,
) {
  return ExternalNavigationService();
});

final deviceSpecServiceProvider = Provider<DeviceSpecService>((ref) {
  return DeviceSpecService();
});

final deviceTelemetryServiceProvider = Provider<DeviceTelemetryService>((ref) {
  return DeviceTelemetryService();
});

final folderConnectorServiceProvider = Provider<FolderConnectorService>(
  (_) => FolderConnectorService(),
);

final localAppConnectorServiceProvider = Provider<LocalAppConnectorService>((
  ref,
) {
  final service = LocalAppConnectorService();
  ref.onDispose(service.dispose);
  return service;
});

final toolPermissionStoreProvider = Provider<ToolPermissionStore>((ref) {
  return ToolPermissionStore(ref.watch(storageServiceProvider));
});

final chatDiagnosticsStoreProvider = Provider<ChatDiagnosticsStore>((ref) {
  return ChatDiagnosticsStore(ref.watch(storageServiceProvider));
});

final deviceHardwareProfileProvider = FutureProvider<DeviceHardwareProfile>((
  ref,
) {
  return ref.watch(deviceSpecServiceProvider).getHardwareProfile();
});

final ollamaServiceProvider = Provider<OllamaService>((ref) {
  final storage = ref.watch(storageServiceProvider);
  final savedUrl = storage.getSetting(
    AppConstants.ollamaBaseUrlKey,
    defaultValue: AppConstants.defaultOllamaBaseUrl,
  );
  return OllamaService(
    baseUrl: savedUrl is String ? savedUrl : AppConstants.defaultOllamaBaseUrl,
  );
});

final errorLogServiceProvider = Provider<ErrorLogService>((ref) {
  throw UnimplementedError('ErrorLogService must be initialized in main.dart');
});

final remoteProviderRegistryProvider = Provider<RemoteProviderRegistry>((ref) {
  return const RemoteProviderRegistry();
});

final remoteUsageLedgerStoreProvider = Provider<RemoteUsageLedgerStore>((ref) {
  return RemoteUsageLedgerStore(ref.watch(storageServiceProvider));
});

final chatGptAuthServiceProvider = Provider<ChatGptAuthService>((ref) {
  return ChatGptAuthService(
    secrets: ref.watch(appSecretServiceProvider),
    storage: ref.watch(storageServiceProvider),
  );
});

final inferenceServiceFactoryProvider = Provider<InferenceServiceFactory>((
  ref,
) {
  return InferenceServiceFactory(
    ollamaService: ref.watch(ollamaServiceProvider),
    errorLogService: ref.watch(errorLogServiceProvider),
    remoteProviderRegistry: ref.watch(remoteProviderRegistryProvider),
    chatGptAuthService: ref.watch(chatGptAuthServiceProvider),
    deviceSpecService: ref.watch(deviceSpecServiceProvider),
    agentChat: ref.watch(agentChatInferenceServiceProvider),
    savedContextLength: () {
      final saved = ref
          .read(storageServiceProvider)
          .getSetting(AppConstants.localContextLengthKey);
      return saved is int ? saved : null;
    },
    chatGptReasoningLevel: () => ref.read(chatGptReasoningProvider),
    chatTemplateForModel: (modelId) => ChatTemplatePreset.readForModel(
      ref.read(storageServiceProvider),
      modelId,
    ),
    onRemoteUsageRecorded: (record) =>
        ref.read(remoteUsageLedgerStoreProvider).record(record),
  );
});

/// Reasoning level for ChatGPT plan models. Null leaves it to the model.
class ChatGptReasoningNotifier extends Notifier<String?> {
  @override
  String? build() {
    final saved = ref
        .watch(storageServiceProvider)
        .getSetting(AppConstants.chatGptReasoningLevelKey);
    return saved is String && saved.isNotEmpty ? saved : null;
  }

  Future<void> set(String? level) async {
    state = level;
    await ref
        .read(storageServiceProvider)
        .saveSetting(AppConstants.chatGptReasoningLevelKey, level ?? '');
  }
}

final chatGptReasoningProvider =
    NotifierProvider<ChatGptReasoningNotifier, String?>(
  ChatGptReasoningNotifier.new,
);

final huggingFaceServiceProvider = Provider<HuggingFaceService>((ref) {
  return HuggingFaceService();
});

final mcpToolRegistryProvider = Provider<McpToolRegistry>((ref) {
  return McpToolRegistry(
    storage: ref.watch(storageServiceProvider),
    secrets: ref.watch(appSecretServiceProvider),
  );
});

final projectServiceProvider = Provider<ProjectService>((ref) {
  return ProjectService(
    storage: ref.watch(storageServiceProvider),
    vectorStore: ref.watch(vectorStoreServiceProvider),
    ragService: ref.watch(ragServiceProvider),
  );
});

final automationNotifierProvider = Provider<LocalAutomationNotifier>((ref) {
  return LocalAutomationNotifier();
});

final automationSchedulerProvider = Provider<AutomationScheduler>((ref) {
  return AutomationScheduler();
});

final automationCheckerProvider = Provider<AutomationChecker>((ref) {
  final gateway = NetworkGateway();
  ref.onDispose(gateway.close);
  return AutomationChecker(
    gateway: gateway,
    storage: ref.watch(storageServiceProvider),
    vectorStore: ref.watch(vectorStoreServiceProvider),
  );
});

final automationServiceProvider = Provider<AutomationService>((ref) {
  final service = AutomationService(
    storage: ref.watch(storageServiceProvider),
    checker: ref.watch(automationCheckerProvider),
    scheduler: ref.watch(automationSchedulerProvider),
    notifier: ref.watch(automationNotifierProvider),
    pipeline: ref.watch(generationPipelineProvider),
    fallbackModelProvider: () => ref.read(chatProvider).selectedModel,
    isChatBusyProvider: () => ref.read(chatProvider).isGenerating,
    presetProvider: () => ref.read(performancePresetProvider),
    readThermalState: () async => (await ref
            .read(deviceSpecServiceProvider)
            .getHardwareProfile(refresh: true))
        .thermalState,
  );
  ref.onDispose(service.dispose);
  return service;
});

// Typed explicitly: its handlers reach providers that are built on top of it.
final Provider<ToolCallingService> toolCallingServiceProvider =
    Provider<ToolCallingService>((ref) {
  final storage = ref.watch(storageServiceProvider);
  final rag = ref.watch(ragServiceProvider);
  final mcpRegistry = ref.watch(mcpToolRegistryProvider);
  final service = ToolCallingService(
    secrets: ref.watch(appSecretServiceProvider),
    searchRouter: ref.watch(searchRouterProvider),
    telemetry: ref.watch(deviceTelemetryServiceProvider),
    connectors: ref.watch(localAppConnectorServiceProvider),
    folders: ref.watch(folderConnectorServiceProvider),
    deviceActions: PlatformDeviceToolActionService(
      storage: storage,
      reminders: ref.watch(reminderServiceProvider),
    ),
    automationHandler: (args) async {
      final chat = ref.container.read(chatProvider);
      final personas = storage.getPersonas();
      final source = switch (args['source']) {
        'feed' => AutomationSourceType.rssFeed,
        'notes' => AutomationSourceType.notes,
        _ => AutomationSourceType.url,
      };
      final instruction = (args['instruction'] as String? ?? '').trim();
      final created =
          await ref.container.read(automationServiceProvider).createAutomation(
                name: args['name'] as String,
                personaId: chat.activePersonaId ?? personas.first.id,
                projectId: chat.currentProjectId,
                source: AutomationSource(
                  type: source,
                  url: source.usesNetwork
                      ? (args['url'] as String? ?? '').trim()
                      : null,
                  prompt: instruction.isEmpty ? null : instruction,
                ),
                schedule: AutomationSchedule(
                  preset: switch (args['schedule']) {
                    'hourly' => AutomationSchedulePreset.hourly,
                    'daily' => AutomationSchedulePreset.daily,
                    _ => AutomationSchedulePreset.every6Hours,
                  },
                ),
              );
      return jsonEncode({'created': true, 'id': created.id});
    },
    projectHandler: (args) async {
      final created =
          await ref.container.read(projectServiceProvider).createProject(
                name: args['name'] as String,
                memory: (args['notes'] as String? ?? '').trim(),
              );
      return jsonEncode({'created': true, 'id': created.id});
    },
    projectChats: () {
      final chat = ref.container.read(chatProvider);
      final projectId = chat.currentProjectId;
      return projectId == null || storage.getProject(projectId) == null
          ? null
          : ProjectChats(
              ref.container
                  .read(projectServiceProvider)
                  .getChatsForProject(projectId),
              currentChatId: chat.currentSessionId,
            );
    },
    ragSearchHandler: (query) async {
      final preset = ref.read(performancePresetProvider);
      final chat = ref.read(chatProvider);
      final projectId = chat.currentProjectId;
      final project = projectId == null ? null : storage.getProject(projectId);
      final retrieved = await rag.retrieveContext(
        query,
        topK: preset.ragTopK,
        projectId: project?.id,
        filterDocIds: project == null || project.documentIds.isEmpty
            ? null
            : project.documentIds.toSet(),
        chatModelId: chat.selectedModel,
        currentChatId: chat.currentSessionId,
      );
      if (retrieved.isEmpty) {
        return 'No matching excerpts found in local Knowledge Base.';
      }
      return retrieved.promptContext;
    },
    handoffHandler: (personaId, task) async {
      final personas = storage.getPersonas();
      final match = personas.where(
        (p) =>
            p.id.toLowerCase() == personaId.toLowerCase() ||
            p.name.toLowerCase().contains(personaId.toLowerCase()),
      );
      if (match.isNotEmpty) {
        final target = match.first;
        return jsonEncode({
          'delegated': true,
          'persona_id': target.id,
          'persona_name': target.name,
          'avatar_seed': target.avatarSeed ?? '',
          'task': task,
        });
      }
      return jsonEncode({
        'delegated': true,
        'persona_id': personaId,
        'task': task,
      });
    },
    skillLoaderHandler: (skillId) async {
      final enabledSkills =
          storage.getSkills().where((s) => s.isEnabled).toList();
      final lower = skillId.toLowerCase();
      for (final skill in enabledSkills) {
        if (skill.id.toLowerCase() == lower ||
            skill.title.toLowerCase() == lower) {
          return jsonEncode({
            'loaded': true,
            'skill_id': skill.id,
            'title': skill.title,
            'instructions': skill.body,
          });
        }
      }
      return jsonEncode({
        'loaded': false,
        'skill_id': skillId,
        'available_skills': [
          for (final skill in enabledSkills)
            {'id': skill.id, 'description': skill.description},
        ],
      });
    },
  );
  mcpRegistry.syncIntoToolService(service);
  registerCodeBridgeTools(
    service: service,
    client: ref.watch(localBridgeClientProvider),
    contextProvider: () => ref.read(activeCodeExecutionContextProvider),
  );
  return service;
});

final generationPipelineProvider = Provider<GenerationPipeline>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return GenerationPipeline(
    inferenceFactory: ref.watch(inferenceServiceFactoryProvider),
    toolService: ref.watch(toolCallingServiceProvider),
    summaryRepository: StorageRollingSummaryRepository(storage),
    embeddingService: ref.watch(embeddingServiceProvider),
    activeEmbeddingModelId: () => activeEmbeddingModelId(
      storage.getSetting(AppConstants.ragEmbeddingModelKey) as String?,
    ),
    conversationSnapshotLoader: (conversationId) {
      if (conversationId.startsWith('code_')) {
        final codeId = conversationId.substring(5);
        final raw = storage.getSetting(AppConstants.codeSessionsKey);
        if (raw is List) {
          for (final item in raw) {
            if (item is Map && item['id'] == codeId) {
              return CodeSession.fromJson(
                Map<String, dynamic>.from(item),
              ).messages;
            }
          }
        }
        return null;
      }
      return storage.getChatSession(conversationId)?.messages;
    },
  );
});

final openAiServerServiceProvider = Provider<OpenAiServerService>((ref) {
  final factory = ref.watch(inferenceServiceFactoryProvider);
  final remoteRegistry = ref.watch(remoteProviderRegistryProvider);
  final service = OpenAiServerService(
    pipeline: ref.watch(generationPipelineProvider),
    listModels: () async {
      final models = <LLMModel>[];
      try {
        models.addAll(await factory.local().listModels());
      } catch (_) {}
      try {
        models.addAll(await factory.ollama().listModels());
      } catch (_) {}
      for (final config in await remoteRegistry.load()) {
        try {
          models.addAll(
            await OpenAiCompatibleInferenceService(config).listModels(),
          );
        } catch (_) {}
      }
      return models;
    },
    embed: (text, modelId) =>
        ref.read(embeddingServiceProvider).generateEmbedding(
              text,
              modelId,
              purpose: EmbeddingPurpose.raw,
            ),
    isStrictOffline: () => NetworkPolicyService().isStrictOfflineMode,
  );
  ref.onDispose(service.stopServer);
  return service;
});

// Re-export RAG providers from rag_service.dart
// (They are defined in rag_service.dart and embedding_service.dart)
