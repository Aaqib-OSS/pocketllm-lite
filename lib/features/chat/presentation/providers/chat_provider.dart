import '../../../../core/avatar/avatar_identity_service.dart';
import '../../../../core/avatar/pixel_orb_seed.dart';
import '../../domain/models/message_citation.dart';
import '../../domain/models/tool_call_record.dart';
import 'dart:async';

import '../../../code/domain/agent_models.dart' show AgentToolCallEvent;
import '../../../code/services/agents/agent_tool_records.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:llamadart/llamadart.dart' show ComputeDevice, KvCacheType;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/providers.dart';
import '../../../../services/chat_diagnostics.dart';
import '../../../../services/context_budget_manager.dart';
import '../../../../services/context_compactor.dart' show CompactionStatus;
import '../../../../services/device_model_fit_service.dart';
import '../../../../services/llama_cpp_inference_service.dart';
import '../../../../services/memory_estimator.dart';
import '../../../../services/prompt_template_engine.dart';
import '../../../../services/remote_provider_registry.dart';
import '../../../../services/turn_intent.dart';
import '../../../../services/search/search_module.dart'
    show contentExtractorIds, searchProviderCatalog;
import '../../domain/models/chat_message.dart';
import '../../domain/models/chat_session.dart';
import '../../domain/models/text_file_attachment.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/presets/performance_preset.dart';
import '../../../../services/inference_service.dart';
import '../../../../services/rag_service.dart';
import '../../domain/models/chat_persona.dart';
import '../../domain/models/skill.dart';
import '../../../../providers/model_manager_provider.dart';
import '../../../../models/local_model.dart';
import '../../../../services/generation_pipeline.dart';
import '../../../../services/interrupted_reply_store.dart';
import '../../../../services/keep_alive_service.dart';
import '../../../../services/network_policy_service.dart';
import '../../../../services/thermal_guard.dart';
import '../../../../services/tiny_tool_router_service.dart';
import '../../../../services/tool_calling_service.dart';
import '../../../../services/tool_permission_store.dart';
import 'thermal_provider.dart';
import '../../../../services/inference_error_messages.dart';
import 'reported_context_provider.dart';
import '../../../../services/chatgpt_responses_inference_service.dart';
import '../../../../services/openai_compatible_inference_service.dart';

const Object _chatStateUnset = Object();

/// Longest reply a chat turn may write, thinking included.
const int chatReplyMaxTokens = 2048;

/// Longest Code mode turn, thinking included. Writing a whole file in one
/// tool call needs far more room than a chat answer.
const int codeReplyMaxTokens = 4096;

/// Most tokens a reasoning model may spend thinking before it must answer.
/// About 20-30 seconds on a mid-range phone; the rest of
/// [chatReplyMaxTokens] stays free for the reply itself.
const int chatThinkingBudgetTokens = 512;

class ThinkingParseResult {
  final String thinking;
  final String mainContent;
  ThinkingParseResult({required this.thinking, required this.mainContent});
}

final _word = RegExp(r'\S+');

/// Estimated generation speed in tokens per second. Reasoning counts as output,
/// and [generating] starts at the first token so model loading does not drag the
/// figure down. Zero, which hides the figure, when the window is too short.
double estimateTokensPerSecond(
  String thinking,
  String answer,
  Duration generating,
) {
  if (generating.inMilliseconds < 500) return 0;
  final words =
      _word.allMatches(thinking).length + _word.allMatches(answer).length;
  return (words * 1.3).ceil() * 1000 / generating.inMilliseconds;
}

ThinkingParseResult parseThinking(String rawText) {
  const tagPairs = [
    MapEntry('<think>', '</think>'),
    MapEntry('<thought>', '</thought>'),
    MapEntry('<thinking>', '</thinking>'),
    MapEntry('[thought]', '[/thought]'),
    MapEntry('[thinking]', '[/thinking]'),
  ];

  final thinkingBlocks = <String>[];
  final mainBuffer = StringBuffer();
  var cursor = 0;
  var foundTag = false;

  while (cursor < rawText.length) {
    var bestStart = -1;
    MapEntry<String, String>? bestTag;
    for (final tag in tagPairs) {
      final idx = rawText.indexOf(tag.key, cursor);
      if (idx >= 0 && (bestStart < 0 || idx < bestStart)) {
        bestStart = idx;
        bestTag = tag;
      }
    }

    if (bestStart < 0 || bestTag == null) {
      mainBuffer.write(rawText.substring(cursor));
      break;
    }

    foundTag = true;
    mainBuffer.write(rawText.substring(cursor, bestStart));
    final contentStart = bestStart + bestTag.key.length;
    final closeIdx = rawText.indexOf(bestTag.value, contentStart);
    if (closeIdx >= 0) {
      final block = rawText.substring(contentStart, closeIdx).trim();
      if (block.isNotEmpty) thinkingBlocks.add(block);
      cursor = closeIdx + bestTag.value.length;
    } else {
      final block = rawText.substring(contentStart).trim();
      if (block.isNotEmpty) thinkingBlocks.add(block);
      break;
    }
  }

  if (foundTag) {
    return ThinkingParseResult(
      thinking: thinkingBlocks.join('\n\n'),
      mainContent: mainBuffer.toString().trim(),
    );
  }

  final List<String> prefixes = ['thinking process:', 'thought:', 'thinking:'];

  final rawLower = rawText.toLowerCase().trim();
  for (final prefix in prefixes) {
    if (rawLower.startsWith(prefix)) {
      final startIndex = rawText.toLowerCase().indexOf(prefix) + prefix.length;
      int splitIndex = rawText.indexOf('\n\n', startIndex);
      if (splitIndex == -1) {
        splitIndex = rawText.indexOf('\r\n\r\n', startIndex);
      }

      if (splitIndex != -1) {
        final thinking = rawText.substring(startIndex, splitIndex).trim();
        final mainContent = rawText.substring(splitIndex).trim();
        return ThinkingParseResult(
          thinking: thinking,
          mainContent: mainContent,
        );
      }
    }
  }

  return ThinkingParseResult(thinking: '', mainContent: rawText);
}

class ChatState {
  final List<ChatMessage> messages;
  final bool isGenerating;
  final bool isModelLoading;
  final String? currentSessionId;
  final String? currentProjectId;
  final String selectedModel;
  final String? systemPrompt;
  final String? systemPromptId;
  final double temperature;
  final double topP;
  final int topK;
  final String streamingContent;
  final String streamingThinkingContent;
  final bool useRag;
  final double? lastTps;
  final int? lastTtftMs;
  final String? activePersonaId;
  final bool useTools;
  final bool useWebSearch;
  final bool isSearchingWeb;
  final List<ToolCallRecord> activeToolCalls;
  final bool isCompactingContext;
  final String? lastCompactionNotice;
  final bool contextFullPrompt;
  final String? contextFullReason;
  final int activeContextLength;
  final String activeKvCacheType;
  final String activeComputeDevice;
  final ModelFitAssessment? modelFitAlert;
  final int lastToolTokensSaved;
  final int? lastSelectedToolTokens;

  /// A tool the last message needed that is switched off.
  final String? offToolId;

  ChatState({
    required this.messages,
    required this.isGenerating,
    this.isModelLoading = false,
    this.currentSessionId,
    this.currentProjectId,
    this.selectedModel = 'llama3',
    this.systemPrompt,
    this.systemPromptId,
    this.temperature = 0.7,
    this.topP = 0.9,
    this.topK = 40,
    this.streamingContent = '',
    this.streamingThinkingContent = '',
    this.useRag = false,
    this.lastTps,
    this.lastTtftMs,
    this.activePersonaId = 'general_assistant',
    this.useTools = true,
    this.useWebSearch = false,
    this.isSearchingWeb = false,
    this.activeToolCalls = const [],
    this.isCompactingContext = false,
    this.lastCompactionNotice,
    this.contextFullPrompt = false,
    this.contextFullReason,
    this.activeContextLength = 8192,
    this.activeKvCacheType = 'q8_0',
    this.activeComputeDevice = 'auto',
    this.modelFitAlert,
    this.lastToolTokensSaved = 0,
    this.lastSelectedToolTokens,
    this.offToolId,
  });

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isGenerating,
    bool? isModelLoading,
    String? currentSessionId,
    Object? currentProjectId = _chatStateUnset,
    String? selectedModel,
    Object? systemPrompt = _chatStateUnset,
    Object? systemPromptId = _chatStateUnset,
    double? temperature,
    double? topP,
    int? topK,
    String? streamingContent,
    String? streamingThinkingContent,
    bool? useRag,
    double? lastTps,
    int? lastTtftMs,
    String? activePersonaId,
    bool? useTools,
    bool? useWebSearch,
    bool? isSearchingWeb,
    List<ToolCallRecord>? activeToolCalls,
    bool? isCompactingContext,
    Object? lastCompactionNotice = _chatStateUnset,
    bool? contextFullPrompt,
    Object? contextFullReason = _chatStateUnset,
    int? activeContextLength,
    String? activeKvCacheType,
    String? activeComputeDevice,
    Object? modelFitAlert = _chatStateUnset,
    int? lastToolTokensSaved,
    Object? lastSelectedToolTokens = _chatStateUnset,
    Object? offToolId = _chatStateUnset,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isGenerating: isGenerating ?? this.isGenerating,
      isModelLoading: isModelLoading ?? this.isModelLoading,
      currentSessionId: currentSessionId ?? this.currentSessionId,
      currentProjectId: identical(currentProjectId, _chatStateUnset)
          ? this.currentProjectId
          : currentProjectId as String?,
      selectedModel: selectedModel ?? this.selectedModel,
      systemPrompt: identical(systemPrompt, _chatStateUnset)
          ? this.systemPrompt
          : systemPrompt as String?,
      systemPromptId: identical(systemPromptId, _chatStateUnset)
          ? this.systemPromptId
          : systemPromptId as String?,
      temperature: temperature ?? this.temperature,
      topP: topP ?? this.topP,
      topK: topK ?? this.topK,
      streamingContent: streamingContent ?? this.streamingContent,
      streamingThinkingContent:
          streamingThinkingContent ?? this.streamingThinkingContent,
      useRag: useRag ?? this.useRag,
      lastTps: lastTps ?? this.lastTps,
      lastTtftMs: lastTtftMs ?? this.lastTtftMs,
      activePersonaId: activePersonaId ?? this.activePersonaId,
      useTools: useTools ?? this.useTools,
      useWebSearch: useWebSearch ?? this.useWebSearch,
      isSearchingWeb: isSearchingWeb ?? this.isSearchingWeb,
      activeToolCalls: activeToolCalls ?? this.activeToolCalls,
      isCompactingContext: isCompactingContext ?? this.isCompactingContext,
      lastCompactionNotice: identical(lastCompactionNotice, _chatStateUnset)
          ? this.lastCompactionNotice
          : lastCompactionNotice as String?,
      contextFullPrompt: contextFullPrompt ?? this.contextFullPrompt,
      contextFullReason: identical(contextFullReason, _chatStateUnset)
          ? this.contextFullReason
          : contextFullReason as String?,
      activeContextLength: activeContextLength ?? this.activeContextLength,
      activeKvCacheType: activeKvCacheType ?? this.activeKvCacheType,
      activeComputeDevice: activeComputeDevice ?? this.activeComputeDevice,
      modelFitAlert: identical(modelFitAlert, _chatStateUnset)
          ? this.modelFitAlert
          : modelFitAlert as ModelFitAssessment?,
      lastToolTokensSaved: lastToolTokensSaved ?? this.lastToolTokensSaved,
      offToolId: identical(offToolId, _chatStateUnset)
          ? this.offToolId
          : offToolId as String?,
      lastSelectedToolTokens: identical(lastSelectedToolTokens, _chatStateUnset)
          ? this.lastSelectedToolTokens
          : lastSelectedToolTokens as int?,
    );
  }
}

class ChatNotifier extends Notifier<ChatState> {
  /// Shows a coding agent's sub-agents and picture generation in the reply
  /// being written. Its other steps stay in the reasoning text.
  void recordAgentToolCall(
    AgentToolCallEvent event, {
    required String appName,
  }) {
    if (!state.isGenerating) return;
    final updated =
        upsertAgentToolRecord(state.activeToolCalls, event, appName: appName);
    final record = updated.firstWhere((r) => r.id == event.id);
    final known = updated.length == state.activeToolCalls.length;
    if (!known && !record.isSubagentRun && !record.isGeneratingImage) return;
    state = state.copyWith(isModelLoading: false, activeToolCalls: updated);
  }

  static String? _cachedAppVersion;

  GenerationCancellationToken? _activeCancellation;
  ThermalWatcher? _thermalWatcher;
  bool _thermalStopped = false;
  final Map<String, ({Completer<bool> completer, ParsedToolCall call})>
      _pendingConfirmations = {};

  @override
  ChatState build() {
    var savedCtx = 8192;
    var savedKv = 'q8_0';
    var savedDevice = 'auto';
    try {
      final storage = ref.read(storageServiceProvider);
      final rawCtx = storage.getSetting(AppConstants.localContextLengthKey);
      if (rawCtx is int && rawCtx >= 512) savedCtx = rawCtx;
      final rawKv = storage.getSetting(AppConstants.localKvCacheTypeKey);
      if (rawKv is String && rawKv.isNotEmpty) savedKv = rawKv;
      final rawDev = storage.getSetting(AppConstants.localComputeDeviceKey);
      if (rawDev is String && rawDev.isNotEmpty) savedDevice = rawDev;
      final savedPreset = PerformancePreset.fromStorage(
        storage.getSetting(AppConstants.performancePresetKey),
      );
      final kvType = RuntimeMemoryEstimator.parseKvType(savedKv);
      final devType = LlamaCppInferenceService.parseComputeDevice(savedDevice);
      ref.read(inferenceServiceFactoryProvider).llamaCpp().configureRuntime(
            contextSize: savedCtx,
            cacheTypeK: kvType,
            cacheTypeV: kvType,
            computeDevice: devType,
            performancePreset: savedPreset,
          );
    } catch (_) {
      // Tests without initialized storage fall back to defaults.
    }
    return ChatState(
      messages: [],
      isGenerating: false,
      isModelLoading: false,
      streamingContent: '',
      streamingThinkingContent: '',
      useRag: false,
      activePersonaId: 'general_assistant',
      useTools: true,
      useWebSearch: false,
      isSearchingWeb: false,
      activeContextLength: savedCtx,
      activeKvCacheType: savedKv,
      activeComputeDevice: savedDevice,
    );
  }

  void dismissContextFullBanner() {
    state = state.copyWith(
      contextFullPrompt: false,
      contextFullReason: null,
    );
  }

  void clearCompactionNotice() {
    state = state.copyWith(lastCompactionNotice: null);
  }

  /// Persists the chosen context window, KV cache precision & compute device
  /// and reloads the active local model with the new parameters.
  /// Saves the window and reloads an on-device model with it. Returns the size
  /// actually loaded, which can be smaller on a phone low on memory.
  Future<int> raiseContextAndReload({
    String? modelId,
    required int newContextLength,
    required KvCacheType kvCacheType,
    ComputeDevice? computeDevice,
  }) async {
    final effectiveDevice = computeDevice ??
        LlamaCppInferenceService.parseComputeDevice(state.activeComputeDevice);
    final storage = ref.read(storageServiceProvider);
    await storage.saveSetting(
      AppConstants.localKvCacheTypeKey,
      kvCacheType.name,
    );
    await storage.saveSetting(
      AppConstants.localComputeDeviceKey,
      effectiveDevice.name,
    );

    final llama = ref.read(inferenceServiceFactoryProvider).llamaCpp();
    final localState = ref.read(modelManagerProvider);
    final target = modelId ?? state.selectedModel;
    final isLocalModel = localState.models.containsKey(target) &&
        localState.models[target]?.status == DownloadStatus.downloaded;

    if (isLocalModel) {
      await llama.reloadWithRuntimeConfig(
        modelId: target,
        contextSize: newContextLength,
        cacheTypeK: kvCacheType,
        cacheTypeV: kvCacheType,
        computeDevice: effectiveDevice,
      );
    } else {
      llama.configureRuntime(
        contextSize: newContextLength,
        cacheTypeK: kvCacheType,
        cacheTypeV: kvCacheType,
        computeDevice: effectiveDevice,
      );
    }

    // A low-memory retry can load a smaller window than asked for: prompts
    // must be trimmed to what actually loaded.
    final loaded = isLocalModel ? llama.contextSize : newContextLength;
    await storage.saveSetting(AppConstants.localContextLengthKey, loaded);
    state = state.copyWith(
      activeContextLength: loaded,
      activeKvCacheType: kvCacheType.name,
      activeComputeDevice: effectiveDevice.name,
      contextFullPrompt: false,
      contextFullReason: null,
    );
    return loaded;
  }

  void toggleRag() {
    state = state.copyWith(useRag: !state.useRag);
  }

  void toggleTools() {
    state = state.copyWith(useTools: !state.useTools);
  }

  void toggleWebSearch() {
    state = state.copyWith(useWebSearch: !state.useWebSearch);
  }

  void setPersona(ChatPersona persona) {
    state = state.copyWith(
      activePersonaId: persona.id,
      systemPrompt: persona.systemPrompt,
      systemPromptId: null,
      temperature: persona.temperature,
    );
    if (persona.modelId != null) {
      setModel(persona.modelId!);
    }
  }

  /// The PixelOrb seed of the persona answering now, so a reply keeps the look
  /// of whoever wrote it. Falls back to the id-derived seed for personas that
  /// predate avatars.
  String? get activeAvatarSeed {
    final id = state.activePersonaId;
    if (id == null) return null;
    final storage = ref.read(storageServiceProvider);
    for (final persona in storage.getPersonas()) {
      if (persona.id == id) {
        return const AvatarIdentityService().ensureSeed(persona).avatarSeed;
      }
    }
    return PixelOrbSeedGenerator.fromLegacyKey(id);
  }

  void setModel(String model) {
    // If we are starting a new chat (no messages), load the model's settings
    if (state.messages.isEmpty) {
      final storage = ref.read(storageServiceProvider);
      final key = '${AppConstants.modelSettingsPrefixKey}$model';
      final settings = storage.getSetting(key);

      if (settings != null && settings is Map) {
        state = state.copyWith(
          selectedModel: model,
          systemPrompt: settings['systemPrompt'],
          systemPromptId: null,
          temperature: (settings['temperature'] as num?)?.toDouble() ?? 0.7,
          topP: (settings['topP'] as num?)?.toDouble() ?? 0.9,
          topK: (settings['topK'] as num?)?.toInt() ?? 40,
        );
        return;
      }
    }
    state = state.copyWith(selectedModel: model);
  }

  void updateSettings({
    String? systemPrompt,
    String? systemPromptId,
    double? temperature,
    double? topP,
    int? topK,
  }) {
    state = state.copyWith(
      systemPrompt: systemPrompt,
      systemPromptId: systemPromptId,
      temperature: temperature,
      topP: topP,
      topK: topK,
    );
  }

  void loadSession(ChatSession session) {
    state = state.copyWith(
      messages: session.messages,
      currentSessionId: session.id,
      currentProjectId: session.projectId,
      selectedModel: session.model,
      systemPrompt: session.systemPrompt,
      systemPromptId: session.systemPromptId,
      temperature: session.temperature ?? 0.7,
      topP: session.topP ?? 0.9,
      topK: session.topK ?? 40,
      lastToolTokensSaved: 0,
      lastSelectedToolTokens: null,
    );
  }

  void newChat({String? projectId}) {
    // Load default model if available
    final storage = ref.read(storageServiceProvider);
    final project = projectId != null && projectId.isNotEmpty
        ? storage.getProject(projectId)
        : null;
    ChatPersona? projectPersona;
    if (project?.personaId != null) {
      for (final persona in storage.getPersonas()) {
        if (persona.id == project!.personaId) {
          projectPersona = persona;
          break;
        }
      }
    }

    final defaultModel = storage.getSetting(AppConstants.defaultModelKey);
    final modelToUse = project?.modelId ??
        projectPersona?.modelId ??
        defaultModel ??
        state.selectedModel;

    // Load settings for modelToUse
    final key = '${AppConstants.modelSettingsPrefixKey}$modelToUse';
    final settings = storage.getSetting(key);

    String? sysPrompt;
    double temp = 0.7;
    double topP = 0.9;
    int topK = 40;

    if (settings != null && settings is Map) {
      sysPrompt = settings['systemPrompt'];
      temp = (settings['temperature'] as num?)?.toDouble() ?? 0.7;
      topP = (settings['topP'] as num?)?.toDouble() ?? 0.9;
      topK = (settings['topK'] as num?)?.toInt() ?? 40;
    }

    if (projectPersona != null) {
      sysPrompt = projectPersona.systemPrompt;
      temp = projectPersona.temperature;
    }

    state = ChatState(
      messages: [],
      isGenerating: false,
      currentProjectId: project?.id,
      selectedModel: modelToUse,
      systemPrompt: sysPrompt,
      temperature: temp,
      topP: topP,
      topK: topK,
      activePersonaId: projectPersona?.id ?? 'general_assistant',
      streamingContent: '',
      streamingThinkingContent: '',
      useRag: false,
      useTools: state.useTools,
      useWebSearch: false,
      isSearchingWeb: false,
      activeContextLength: state.activeContextLength,
      activeKvCacheType: state.activeKvCacheType,
      activeComputeDevice: state.activeComputeDevice,
    );
  }

  /// Keeps the token counts an API provider reported for the reply just
  /// received. Coding agents report theirs through their own usage events.
  Future<void> _recordProviderContext(String modelId) async {
    final remote = RemoteProviderConfig.decodeSelection(modelId);
    if (remote == null &&
        !ChatGptResponsesInferenceService.isChatGptPlanModel(modelId)) {
      return;
    }
    try {
      final service = await ref
          .read(inferenceServiceFactoryProvider)
          .chooseForModel(modelId);
      final metrics = await service.getMetrics();
      if (metrics.promptTokens <= 0) return;
      ref.read(reportedContextProvider.notifier).record(
            state.currentSessionId,
            modelId,
            ReportedContext(
              usedTokens: metrics.promptTokens + metrics.completionTokens,
              contextWindow: service is OpenAiCompatibleInferenceService
                  ? service.config.contextLength
                  : null,
            ),
          );
    } catch (_) {
      // Usage is informational; a reply must never fail because of it.
    }
  }

  Future<void> moveSessionToProject(
    ChatSession session,
    String? projectId,
  ) async {
    final normalized =
        projectId != null && projectId.trim().isNotEmpty ? projectId : null;
    await ref
        .read(projectServiceProvider)
        .assignChatToProject(session.id, normalized);
    if (state.currentSessionId == session.id) {
      state = state.copyWith(currentProjectId: normalized);
    }
  }

  void setCurrentChatProject(String? projectId) {
    final normalized =
        projectId != null && projectId.trim().isNotEmpty ? projectId : null;
    state = state.copyWith(currentProjectId: normalized);
  }

  void handleProjectDeleted(String projectId, {required bool deletedChats}) {
    if (state.currentProjectId != projectId) return;
    if (deletedChats) {
      newChat();
    } else {
      state = state.copyWith(currentProjectId: null);
    }
  }

  String _buildAttachmentContext(
    String content,
    List<TextFileAttachment> attachments,
  ) {
    if (attachments.isEmpty) return content;
    final buffer = StringBuffer(content.trim());
    buffer.writeln('\n\n---');
    buffer.writeln('Attached files:');
    for (final attachment in attachments) {
      buffer.writeln('Filename: ${attachment.name}');
      buffer.writeln('```');
      buffer.writeln(attachment.content);
      buffer.writeln('```');
    }
    return buffer.toString();
  }

  String _buildMessageContent(ChatMessage message) {
    if (message.role != 'user') return message.content;
    final attachments = message.attachments;
    if (attachments == null || attachments.isEmpty) {
      return message.content;
    }
    return _buildAttachmentContext(message.content, attachments);
  }

  Future<void> sendMessage(
    String text, {
    List<String>? images,
    List<TextFileAttachment>? attachments,
  }) async {
    if (state.isGenerating) return;

    final userMsg = ChatMessage(
      role: 'user',
      content: text,
      timestamp: DateTime.now(),
      images: images,
      attachments: attachments,
    );

    final nextMessages = [...state.messages, userMsg];
    final inputForTokens = attachments == null || attachments.isEmpty
        ? text
        : _buildAttachmentContext(text, attachments);
    await _generateAssistantResponse(nextMessages, userInput: inputForTokens);
  }

  void _invalidateBackgroundCompaction(String? sessionId) {
    if (sessionId == null || !ref.exists(generationPipelineProvider)) return;
    ref.read(generationPipelineProvider).invalidateConversation(sessionId);
  }

  void deleteMessage(ChatMessage message) {
    _invalidateBackgroundCompaction(state.currentSessionId);
    final updatedMessages = state.messages.where((m) => m != message).toList();
    state = state.copyWith(messages: updatedMessages);
    _saveSession();
  }

  Future<void> editMessage(
    ChatMessage message,
    String newContent, {
    List<TextFileAttachment>? attachments,
  }) async {
    if (state.isGenerating) return;
    _invalidateBackgroundCompaction(state.currentSessionId);

    final index = state.messages.indexOf(message);
    if (index == -1) {
      await sendMessage(newContent, attachments: attachments);
      return;
    }

    final updated = message.copyWith(
      content: newContent,
      attachments: attachments,
      timestamp: DateTime.now(),
      isEdited: true,
    );

    final updatedMessages = [...state.messages.take(index), updated];

    final inputForTokens = attachments == null || attachments.isEmpty
        ? newContent
        : _buildAttachmentContext(newContent, attachments);
    await _generateAssistantResponse(
      updatedMessages,
      userInput: inputForTokens,
    );
  }

  void dismissOffTool() => state = state.copyWith(offToolId: null);

  /// Switches on what the last request needed and answers it again.
  Future<void> turnOnOffTool() async {
    final id = state.offToolId;
    if (id == null || state.isGenerating) return;
    state = state.copyWith(offToolId: null);
    if (ToolPermissionStore.webSearchToolIds.contains(id)) {
      if (!state.useWebSearch) toggleWebSearch();
    } else {
      await ToolPermissionStore(ref.read(storageServiceProvider))
          .setToolEnabled(id, true);
      if (!state.useTools) toggleTools();
    }
    final last = state.messages.lastOrNull;
    if (last != null && last.role == 'assistant') {
      await regenerateMessage(last);
    }
  }

  Future<void> regenerateMessage(ChatMessage assistantMessage) async {
    if (state.isGenerating) return;
    _invalidateBackgroundCompaction(state.currentSessionId);

    final index = state.messages.indexOf(assistantMessage);
    if (index == -1 || index == 0) return;

    final updatedMessages = state.messages.take(index).toList();
    await _generateAssistantResponse(updatedMessages);
  }

  Future<void> _generateAssistantResponse(
    List<ChatMessage> baseMessages, {
    String? userInput,
  }) async {
    final attemptStart = DateTime.now();
    final selectedModel = state.selectedModel;
    final localState = ref.read(modelManagerProvider);
    final isLocalModel = localState.models.containsKey(selectedModel) &&
        localState.models[selectedModel]?.status == DownloadStatus.downloaded;
    // Lite saves the phone's memory and heat, so cloud replies keep full limits.
    final preset = isLocalModel
        ? ref.read(performancePresetProvider)
        : PerformancePreset.standard;
    String? lastThermalState;

    final conversationId = state.currentSessionId ?? const Uuid().v4();
    if (isLocalModel) {
      // Lite pre-flight thermal guard: if the phone is already hot, do not
      // load the model or start a reply. Standard mode is unchanged and
      // moderate (warm) starts run uninterrupted under both presets.
      final preFlight = await evaluateThermalPreFlight(
        preset: preset,
        readThermalState: () async {
          final thermal = (await ref
                  .read(deviceSpecServiceProvider)
                  .getHardwareProfile(refresh: true))
              .thermalState;
          lastThermalState = thermal;
          return thermal;
        },
      );
      if (preFlight.blocked) {
        state = state.copyWith(
          messages: [
            ...baseMessages,
            ChatMessage(
              role: 'assistant',
              content: '🌡️ ${preFlight.message ?? thermalStopMessage}',
              timestamp: DateTime.now(),
            ),
          ],
          currentSessionId: conversationId,
        );
        await _saveSession();
        unawaited(
          _recordChatDiagnostic(
            selectedModel: selectedModel,
            isLocalModel: isLocalModel,
            preset: preset,
            conversationId: conversationId,
            baseMessages: baseMessages,
            completionText: '',
            totalTimeMs: DateTime.now().difference(attemptStart).inMilliseconds,
            outcome: ChatDiagnosticOutcome.thermalStop,
            thermalState: lastThermalState,
          ),
        );
        return;
      }
    }
    _activeCancellation = GenerationCancellationToken();
    _thermalStopped = false;
    // Only on-device models heat the phone, so only they are watched.
    if (ref
        .read(modelManagerProvider)
        .models
        .containsKey(state.selectedModel)) {
      _thermalWatcher = ThermalWatcher(
        readState: () async {
          final thermal = (await ref
                  .read(deviceSpecServiceProvider)
                  .getHardwareProfile(refresh: true))
              .thermalState;
          lastThermalState = thermal;
          return thermal;
        },
        onLevel: (level) => ref.read(thermalLevelProvider.notifier).set(level),
        onHot: () {
          _thermalStopped = true;
          cancelGeneration();
        },
      )..start();
    }
    var modelAlreadyLoaded = false;
    if (isLocalModel) {
      // Pre-flight dynamic hardware & bundle compatibility guard: stop before
      // running a model that is oversized for this device's RAM/CPU or is an
      // incompatible bundle (e.g. a browser -web.litertlm file).
      try {
        final factory = ref.read(inferenceServiceFactoryProvider);
        final llama = factory.llamaCpp();
        llama.setPerformancePreset(preset);
        final location = await llama.findLocation(
          state.selectedModel,
        );
        if (location != null) {
          final alreadyLoaded = llama.hasLoadedModel &&
              llama.loadedPreset == preset &&
              llama.loadedModelId?.toLowerCase() == location.id.toLowerCase();
          modelAlreadyLoaded = alreadyLoaded;
          if (alreadyLoaded) {
            ref
                .read(modelManagerProvider.notifier)
                .markModelLoaded(state.selectedModel);
          }
          final profile = await ref
              .read(deviceSpecServiceProvider)
              .getHardwareProfile(refresh: !alreadyLoaded);
          lastThermalState ??= profile.thermalState;
          final installed = alreadyLoaded
              ? const <LLMModel>[]
              : await factory.localRouter().listModels();
          final kv = RuntimeMemoryEstimator.parseKvType(
            state.activeKvCacheType,
          );
          final assessment = const DeviceModelFitService().evaluate(
            profile: profile,
            modelName: state.selectedModel,
            modelId: location.id,
            filePath: location.file.path,
            modelBytes: location.totalBytes,
            contextSize:
                preset.effectiveContextLength(state.activeContextLength),
            cacheTypeK: kv,
            cacheTypeV: kv,
            installedModels: installed,
            isAlreadyLoaded: alreadyLoaded,
            liteMode: preset.isLite,
          );
          if (assessment.isBlocked) {
            state = state.copyWith(
              messages: baseMessages,
              currentSessionId: conversationId,
              modelFitAlert: assessment,
            );
            await _saveSession();
            unawaited(
              _recordChatDiagnostic(
                selectedModel: selectedModel,
                isLocalModel: isLocalModel,
                preset: preset,
                conversationId: conversationId,
                baseMessages: baseMessages,
                completionText: '',
                totalTimeMs:
                    DateTime.now().difference(attemptStart).inMilliseconds,
                outcome: ChatDiagnosticOutcome.error,
                errorType: 'ModelFitBlocked',
                thermalState: lastThermalState,
              ),
            );
            return;
          }
        }
      } catch (_) {
        // Never block inference if hardware probing itself fails.
      }
    }

    final replyStore = InterruptedReplyStore(ref.read(storageServiceProvider));
    state = state.copyWith(
      messages: baseMessages,
      currentSessionId: conversationId,
      isGenerating: true,
      isModelLoading: isLocalModel && !modelAlreadyLoaded,
      isCompactingContext: false,
      contextFullPrompt: false,
      contextFullReason: null,
      modelFitAlert: null,
      streamingContent: '',
      streamingThinkingContent: '',
      activeToolCalls: const [],
      lastTps: 0.0,
      lastTtftMs: 0,
    );

    // Save the question now, before the model starts, so it survives a crash.
    await _saveSession();

    // An on-device reply keeps the app alive if the person switches apps.
    final replyLease = isLocalModel
        ? await ProcessKeepAlive.instance.acquire(
            'Blorple is replying',
            'Writing a reply on this phone',
            kind: KeepAliveKind.reply,
          )
        : null;

    final buffer = StringBuffer();
    var diagnosticOutcome = ChatDiagnosticOutcome.completed;
    Object? diagnosticError;
    int? recordedTtftMs;
    double? recordedTps;
    String? resolvedSystemPromptForDiag;
    String? documentContextForDiag;
    DateTime? compactionStartedAt;
    int? compactionDurationMs;
    var turnsCompactedOrDropped = 0;
    String? compactionMode;
    var toolCallsCount = 0;

    try {
      final messages = <ChatRequestMessage>[];
      for (int i = 0; i < baseMessages.length; i++) {
        final m = baseMessages[i];
        messages.add(
          ChatRequestMessage(
            role: m.role,
            content: _buildMessageContent(m),
            images: m.images,
          ),
        );
      }

      // Check for skill triggers inside user message
      final allSkills = ref.read(storageServiceProvider).getSkills();
      final activeSkills = <Skill>[];
      if (baseMessages.isNotEmpty) {
        final lastUserMessage = baseMessages.lastWhere(
          (m) => m.role == 'user',
          orElse: () => ChatMessage(
            role: 'user',
            content: '',
            timestamp: DateTime.now(),
          ),
        );
        if (lastUserMessage.content.isNotEmpty) {
          for (final skill in allSkills) {
            if (skill.isEnabled &&
                lastUserMessage.content.contains('/${skill.id}')) {
              activeSkills.add(skill);
            }
          }
        }
      }

      // What this turn needs: small talk gets no tools, no lookups and no
      // thinking; other turns only get the tools their message points at.
      final userTurns = baseMessages
          .where((message) => message.role == 'user')
          .toList(growable: false);
      final lastUserText =
          userInput ?? (userTurns.isEmpty ? '' : userTurns.last.content);
      final intent = const TurnIntentClassifier().classify(
        lastUserText,
        previousUserMessage: userTurns.length >= 2
            ? userTurns[userTurns.length - 2].content
            : null,
      );

      final activeProject = state.currentProjectId == null
          ? null
          : ref
              .read(storageServiceProvider)
              .getProject(state.currentProjectId!);
      String? documentContext;
      var ragAttempted = false;
      var replyCitations = const <MessageCitation>[];
      if (state.useRag && intent.wantsDocuments) {
        final query = lastUserText;
        if (query.trim().isNotEmpty) {
          final retrieved = await ref.read(ragServiceProvider).retrieveContext(
                query,
                topK: preset.ragTopK,
                projectId: activeProject?.id,
                filterDocIds:
                    activeProject == null || activeProject.documentIds.isEmpty
                        ? null
                        : activeProject.documentIds.toSet(),
              );
          ragAttempted = true;
          documentContext = retrieved.promptContext;
          documentContextForDiag = documentContext;
          replyCitations = retrieved.citations;
        }
      }

      // Native grounding: with web search on, a remote model on its own
      // vendor API may search by itself when the person allowed it and has
      // no dedicated search key (Settings › Connectors).
      var webGrounding = false;
      String? groundingRegion;
      if (state.useWebSearch &&
          RemoteProviderConfig.decodeSelection(state.selectedModel) != null) {
        try {
          final runtime = await ref.read(searchConfigSourceProvider).load();
          final hasSearchKey = searchProviderCatalog.any(
            (info) =>
                info.keyRequired &&
                !contentExtractorIds.contains(info.id) &&
                runtime.credential(info.keyEnvVar) != null,
          );
          webGrounding = runtime.settings.nativeGrounding && !hasSearchKey;
          groundingRegion = runtime.settings.defaultRegion;
        } catch (_) {
          // Settings unreadable: answer without native grounding.
        }
      }

      final rawSystemPrompt = state.systemPrompt;
      final profileName = ref
          .read(storageServiceProvider)
          .getSetting(AppConstants.profileNameKey) as String?;
      final resolvedSystemPrompt = rawSystemPrompt == null
          ? null
          : const PromptTemplateEngine().render(
              rawSystemPrompt,
              userName: profileName,
            );
      resolvedSystemPromptForDiag = resolvedSystemPrompt;

      final request = ChatRequest(
        modelId: state.selectedModel,
        messages: messages,
        systemPrompt: resolvedSystemPrompt,
        temperature: state.temperature,
        topP: state.topP,
        topK: state.topK,
        // Reasoning models often spend several hundred tokens thinking before
        // they answer; the 512 default ended many replies mid-thought.
        maxTokens: preset.effectiveMaxOutputTokens(chatReplyMaxTokens),
        webGrounding: webGrounding,
        groundingRegion: groundingRegion,
        // Reasoning models think only when the request needs it, and within
        // a budget, so they always get to the answer.
        enableThinking: intent.needsReasoning,
        thinkingBudgetTokens: chatThinkingBudgetTokens,
      );

      final effectiveUseTools = preset.allowTools && state.useTools;
      final effectiveUseWebSearch = preset.allowTools && state.useWebSearch;
      final toolsEnabled = effectiveUseTools || effectiveUseWebSearch;
      final storage = ref.read(storageServiceProvider);
      final permissionStore = ToolPermissionStore(storage);
      final strictOffline = NetworkPolicyService().isStrictOfflineMode;
      final connectors = ref.read(localAppConnectorServiceProvider);
      if (!connectors.isLoaded) {
        unawaited(connectors.resolveAllApps());
      }

      String? runtimeContext;
      if (permissionStore.isRuntimeContextEnabled && !intent.chitChat) {
        try {
          final snap = await ref.read(deviceTelemetryServiceProvider).collect();
          runtimeContext = snap.formatRuntimeContext(
            strictOffline: strictOffline,
          );
        } catch (_) {
          // Non-fatal: generation proceeds cleanly if telemetry fails.
        }
      }

      // A small local model will otherwise announce a search it cannot make.
      if (isLocalModel && intent.wantsWeb && !effectiveUseWebSearch) {
        runtimeContext = [
          if (runtimeContext != null) runtimeContext,
          'You cannot browse the web in this reply. Do not say you will fetch '
              'anything and do not cite web sources.',
        ].join('\n');
      }

      final mcpRegistry = ref.read(mcpToolRegistryProvider);
      final mcpToolIds = mcpRegistry.enabledToolIds();
      final pinnedMcpToolIds = mcpRegistry.pinnedToolIds();
      final onDemandTools = permissionStore.isOnDemandToolsEnabled;
      final permittedTools = permissionStore.allowedToolsForTurn(
        personaId: state.activePersonaId,
        toolsEnabled: effectiveUseTools,
        webSearchEnabled: effectiveUseWebSearch,
        strictOffline: strictOffline,
        dynamicNetworkToolIds: mcpToolIds,
      );
      // Say so when what the message needs is switched off here.
      String? offTool;
      if (preset.allowTools &&
          !intent.chitChat &&
          !intent.tools.any(permittedTools.contains)) {
        for (final id in intent.tools) {
          if (!ToolCatalog.byId.containsKey(id)) continue;
          final isWeb = ToolPermissionStore.webSearchToolIds.contains(id);
          final off = isWeb
              ? !state.useWebSearch && !strictOffline
              : !state.useTools || !permissionStore.isToolEnabled(id);
          if (off) {
            offTool = id;
            break;
          }
        }
      }
      state = state.copyWith(offToolId: offTool);

      // Offer only what the message asks for. Web search, when the person
      // switched it on, joins any factual or current question. When enabled
      // SKILL.md skills exist, expose `load_skill` for progressive disclosure.
      // Connected MCP server tools are also available on non-chitchat turns
      // (always gated by ToolPermissionStore & Strict Offline).
      final hasEnabledSkills = allSkills.any((skill) => skill.isEnabled);
      final allowedTools = <String>{
        for (final id in permittedTools)
          if (intent.tools.contains(id) ||
              (effectiveUseWebSearch &&
                  intent.wantsWeb &&
                  ToolPermissionStore.webSearchToolIds.contains(id)) ||
              (id == 'load_skill' &&
                  hasEnabledSkills &&
                  !intent.chitChat &&
                  effectiveUseTools) ||
              (id.startsWith('mcp__') && !intent.chitChat && effectiveUseTools))
            id,
      };
      // A request that clearly needs one tool (a sum, a timer) gets only that
      // tool, and the first step must call it.
      final forced = intent.forcedTool;
      final forceTool = forced != null && allowedTools.contains(forced);
      if (forceTool) {
        allowedTools
          ..clear()
          ..add(forced);
      }
      final turnUsesTools = toolsEnabled && allowedTools.isNotEmpty;
      if (!turnUsesTools) {
        state = state.copyWith(
          lastToolTokensSaved: 0,
          lastSelectedToolTokens: null,
        );
      }

      final Map<String, ParsedToolCall> activeParsedCalls = {};

      final searchBudget = ref
          .read(searchConfigSourceProvider)
          .readSettings()
          .searchBudgetPerTurn;
      final stream = ref.read(generationPipelineProvider).stream(
            request.withToolRequirement(forceTool && turnUsesTools),
            options: GenerationOptions(
              enableTools: turnUsesTools,
              enableMemory: !intent.chitChat,
              enableMemoryExtraction: storage.getSetting(
                    AppConstants.autoMemoryExtractionKey,
                    defaultValue: false,
                  ) ==
                  true,
              allowedTools: allowedTools,
              onDemandTools: onDemandTools,
              pinnedTools: pinnedMcpToolIds,
              onToolSelection: (selection) {
                state = state.copyWith(
                  lastToolTokensSaved: selection.tokensSaved,
                  lastSelectedToolTokens: selection.selectedToolTokens,
                );
              },
              contextLength: isLocalModel
                  ? preset.effectiveContextLength(state.activeContextLength)
                  : null,
              performancePreset: preset,
              conversationId: conversationId,
              projectMemory: !intent.chitChat ? activeProject?.memory : null,
              documentContext: documentContext,
              runtimeContext: runtimeContext,
              maxSearchCallsPerTurn: searchBudget,
              toolRouterModelId:
                  ref.read(tinyToolRouterServiceProvider).configuredModelId,
              skillIndexEntries: allSkills
                  .where((skill) => skill.isEnabled)
                  .map((skill) => '- ${skill.id}: ${skill.description}'),
              skillInstructions: activeSkills.map(
                (skill) => '${skill.title} (/${skill.id})\n${skill.body}',
              ),
              cancellationToken: _activeCancellation,
              onCompactionEvent: (event) {
                if (!state.isGenerating) return;
                if (event.isRunning) {
                  compactionStartedAt = DateTime.now();
                } else {
                  if (compactionStartedAt != null) {
                    final elapsedMs = DateTime.now()
                        .difference(compactionStartedAt!)
                        .inMilliseconds;
                    compactionDurationMs =
                        (compactionDurationMs ?? 0) + elapsedMs;
                    compactionStartedAt = null;
                  }
                  if (event.omittedCount > turnsCompactedOrDropped) {
                    turnsCompactedOrDropped = event.omittedCount;
                  }
                  compactionMode = switch (event.status) {
                    CompactionStatus.compacted => 'compacted',
                    CompactionStatus.truncatedFallback => 'truncated',
                    CompactionStatus.failed => 'failed',
                    CompactionStatus.notNeeded || null => compactionMode,
                  };
                }
                state = state.copyWith(
                  isCompactingContext: event.isRunning,
                  lastCompactionNotice:
                      event.isRunning || event.status == CompactionStatus.failed
                          ? state.lastCompactionNotice
                          : event.notice,
                );
              },
              toolPolicyResolver: (tool) =>
                  permissionStore.policyFor(tool.name),
              confirmTool: (tool, call) async {
                activeParsedCalls[call.id] = call;
                final updated = [
                  for (final r in state.activeToolCalls)
                    if (r.id == call.id)
                      r.copyWith(
                        status: ToolCallStatus.awaitingConfirmation,
                        humanSummary: ToolCallRecord.buildHumanSummary(
                          call.name,
                          call.arguments,
                          status: ToolCallStatus.awaitingConfirmation,
                          appName: r.appName,
                        ),
                      )
                    else
                      r,
                ];
                state = state.copyWith(
                  isModelLoading: false,
                  activeToolCalls: updated,
                );
                final completer = Completer<bool>();
                _pendingConfirmations[call.id] = (
                  completer: completer,
                  call: call,
                );
                try {
                  return await completer.future;
                } finally {
                  _pendingConfirmations.remove(call.id);
                }
              },
              onToolEvent: (event) async {
                if (event.call.name == 'web_search') {
                  state = state.copyWith(
                    isSearchingWeb: event.type == GenerationToolEventType.call,
                  );
                }
                final connectorId =
                    ToolCallRecord.connectorFor(event.call.name);
                final appInfo = connectorId != null
                    ? connectors.getCachedApp(connectorId)
                    : null;
                final appName = appInfo?.appName;
                final packageName = appInfo?.packageName;

                if (event.type == GenerationToolEventType.call) {
                  toolCallsCount++;
                  activeParsedCalls[event.call.id] = event.call;
                  String? targetPersonaId;
                  String? targetAvatarSeed;
                  String? targetName;
                  String? targetModel;
                  String? subagentSeed;
                  if (event.call.name == 'handoff_persona') {
                    final rawTarget = event.call.arguments['persona_id'];
                    if (rawTarget is String && rawTarget.isNotEmpty) {
                      targetPersonaId = rawTarget;
                      targetName = rawTarget;
                      final lowerTarget = rawTarget.toLowerCase();
                      for (final p in storage.getPersonas()) {
                        if (p.id.toLowerCase() == lowerTarget ||
                            p.name.toLowerCase().contains(lowerTarget)) {
                          targetPersonaId = p.id;
                          targetName = p.name;
                          targetAvatarSeed = p.avatarSeed;
                          break;
                        }
                      }
                      subagentSeed = ref
                          .read(avatarIdentityServiceProvider)
                          .legacySeed(targetPersonaId!);
                    }
                    if (request.modelId.trim().isNotEmpty) {
                      targetModel = request.modelId.trim();
                    }
                  }
                  final record = ToolCallRecord(
                    id: event.call.id,
                    toolName: event.call.name,
                    connectorId: connectorId,
                    packageName: packageName,
                    appName: appName,
                    humanSummary: ToolCallRecord.buildHumanSummary(
                      event.call.name,
                      event.call.arguments,
                      status: ToolCallStatus.running,
                      appName: appName,
                    ),
                    status: ToolCallStatus.running,
                    arguments: Map<String, dynamic>.from(event.call.arguments),
                    targetPersonaId: targetPersonaId,
                    targetAvatarSeed: targetAvatarSeed,
                    targetName: targetName,
                    targetModel: targetModel,
                    subagentSeed: subagentSeed,
                  );
                  state = state.copyWith(
                    isModelLoading: false,
                    activeToolCalls: [...state.activeToolCalls, record],
                  );
                } else {
                  final res = event.result;
                  final isSuccess = res?.success == true;
                  final errorText = res?.error;
                  final status = isSuccess
                      ? ToolCallStatus.success
                      : (res?.blockedByPolicy == true
                          ? ToolCallStatus.blocked
                          : (errorText?.contains('not confirmed') == true
                              ? ToolCallStatus.cancelled
                              : ToolCallStatus.failed));
                  final updated = [
                    for (final r in state.activeToolCalls)
                      if (r.id == event.call.id)
                        r.copyWith(
                          status: status,
                          arguments: Map<String, dynamic>.from(
                            event.call.arguments,
                          ),
                          humanSummary: ToolCallRecord.buildHumanSummary(
                            event.call.name,
                            event.call.arguments,
                            status: status,
                            appName: r.appName,
                          ),
                          rawOutput: res?.output,
                          outputSummary: _summarizeOutput(res?.output),
                          error: errorText,
                          durationMs: res?.durationMs,
                        )
                      else
                        r,
                  ];
                  state = state.copyWith(activeToolCalls: updated);
                }
              },
            ),
          );

      final hapticEnabled = ref
          .read(storageServiceProvider)
          .getSetting(AppConstants.hapticFeedbackKey, defaultValue: true);

      DateTime? lastHapticTime;
      DateTime? lastUiUpdateTime;
      DateTime? lastDiskSaveTime;
      bool sawMainContent = false;
      final startTime = DateTime.now();
      int? timeToFirstTokenMs;

      await for (final chunk in stream) {
        final now = DateTime.now();
        if (timeToFirstTokenMs == null) {
          timeToFirstTokenMs = now.difference(startTime).inMilliseconds;
          recordedTtftMs = timeToFirstTokenMs;
          if (isLocalModel) {
            ref
                .read(modelManagerProvider.notifier)
                .markModelLoaded(state.selectedModel);
          }
          state = state.copyWith(
            isModelLoading: false,
            isCompactingContext: false,
          );
        }

        if (hapticEnabled) {
          if (lastHapticTime == null ||
              now.difference(lastHapticTime) >
                  const Duration(milliseconds: 120)) {
            HapticFeedback.lightImpact();
            lastHapticTime = now;
          }
        }
        buffer.write(chunk.text);

        final rawText = buffer.toString();
        final parseResult = parseThinking(rawText);
        final thinking = parseResult.thinking;
        final mainContent = parseResult.mainContent;
        final firstMainToken = !sawMainContent && mainContent.isNotEmpty;
        if (firstMainToken) {
          sawMainContent = true;
        }

        // ~15 UI updates a second: fluid to read, and it leaves the CPU to
        // the model instead of re-rendering the Markdown 50 times a second.
        if (firstMainToken ||
            lastUiUpdateTime == null ||
            now.difference(lastUiUpdateTime) >=
                const Duration(milliseconds: 66)) {
          final tps = estimateTokensPerSecond(
            thinking,
            mainContent,
            now.difference(startTime) -
                Duration(milliseconds: timeToFirstTokenMs),
          );

          state = state.copyWith(
            streamingContent: mainContent,
            streamingThinkingContent: thinking,
            lastTps: tps,
            lastTtftMs: timeToFirstTokenMs,
          );
          lastUiUpdateTime = now;
        }

        if (lastDiskSaveTime == null ||
            now.difference(lastDiskSaveTime) >=
                const Duration(milliseconds: 450)) {
          lastDiskSaveTime = now;
          unawaited(
            replyStore.save(
              sessionId: conversationId,
              partial: mainContent,
              thinking: thinking,
            ),
          );
        }
      }

      final finalRaw = buffer.toString();
      final finalResult = parseThinking(finalRaw);
      final finalThinking = finalResult.thinking;
      final finalMainContent = finalResult.mainContent;

      final elapsed = DateTime.now().difference(startTime).inMilliseconds;
      // Turns with tools wait on approvals and commands: no honest figure.
      final finalTps = state.activeToolCalls.isNotEmpty
          ? 0.0
          : estimateTokensPerSecond(
              finalThinking,
              finalMainContent,
              Duration(milliseconds: elapsed - (timeToFirstTokenMs ?? 0)),
            );
      recordedTps = finalTps > 0 ? finalTps : null;
      recordedTtftMs = timeToFirstTokenMs ?? elapsed;

      if (state.streamingContent != finalMainContent ||
          state.streamingThinkingContent != finalThinking) {
        state = state.copyWith(
          streamingContent: finalMainContent,
          streamingThinkingContent: finalThinking,
          lastTps: finalTps,
          lastTtftMs: timeToFirstTokenMs ?? elapsed,
        );
      }

      await _recordProviderContext(state.selectedModel);

      final assistantMessage = ChatMessage(
        role: 'assistant',
        content: finalMainContent,
        timestamp: DateTime.now(),
        thinkingContent: finalThinking.isNotEmpty ? finalThinking : null,
        citations:
            !ragAttempted ? null : [for (final c in replyCitations) c.encode()],
        avatarSeed: activeAvatarSeed,
        toolCalls: state.activeToolCalls.isEmpty
            ? null
            : [for (final r in state.activeToolCalls) r.encode()],
        tokensPerSecond: finalTps > 0 ? finalTps : null,
      );

      state = state.copyWith(
        messages: [...state.messages, assistantMessage],
        streamingContent: '',
        streamingThinkingContent: '',
        activeToolCalls: const [],
        lastTps: finalTps,
        lastTtftMs: timeToFirstTokenMs ?? elapsed,
      );
    } on GenerationCancelledError {
      diagnosticOutcome = _thermalStopped
          ? ChatDiagnosticOutcome.thermalStop
          : ChatDiagnosticOutcome.cancelled;
      // User cancellation does not create a message. A stop caused by heat
      // does, so the person knows why the reply ended.
      if (_thermalStopped) {
        state = state.copyWith(messages: [
          ...state.messages,
          ChatMessage(
            role: 'assistant',
            content: '🌡️ $thermalStopMessage',
            timestamp: DateTime.now(),
          ),
        ]);
      }
    } on ContextExhaustedError catch (e) {
      diagnosticOutcome = ChatDiagnosticOutcome.error;
      diagnosticError = e;
      // Preserve any partial reply that already streamed (PocketPal pattern)
      // and surface the actionable Raise Context banner.
      final streamedPartial = state.streamingContent.trim().isNotEmpty
          ? state.streamingContent
          : parseThinking(e.partialOutput).mainContent;
      final streamedThinking = state.streamingThinkingContent.trim();
      final nextMessages = [...state.messages];
      if (streamedPartial.isNotEmpty) {
        nextMessages.add(
          ChatMessage(
            role: 'assistant',
            content: streamedPartial,
            timestamp: DateTime.now(),
            thinkingContent:
                streamedThinking.isNotEmpty ? streamedThinking : null,
            avatarSeed: activeAvatarSeed,
            toolCalls: state.activeToolCalls.isEmpty
                ? null
                : [for (final r in state.activeToolCalls) r.encode()],
          ),
        );
      }
      state = state.copyWith(
        messages: nextMessages,
        contextFullPrompt: true,
        contextFullReason: e.message,
      );
    } on ContextWindowError catch (e) {
      diagnosticOutcome = ChatDiagnosticOutcome.error;
      diagnosticError = e;
      state = state.copyWith(
        contextFullPrompt: true,
        contextFullReason: e.message,
      );
    } catch (e) {
      diagnosticOutcome = ChatDiagnosticOutcome.error;
      diagnosticError = e;
      // Handle potential errors, e.g., show a message to the user
      debugPrint('Inference Error: $e');
      ModelFitAssessment? fitAlert;
      if (isLocalModel &&
          (e is InsufficientMemoryError ||
              e is ModelFormatUnsupportedError ||
              e is InferenceException)) {
        try {
          final factory = ref.read(inferenceServiceFactoryProvider);
          final profile = await ref
              .read(deviceSpecServiceProvider)
              .getHardwareProfile(refresh: true);
          final location = await factory.llamaCpp().findLocation(
                state.selectedModel,
              );
          final installed = await factory.localRouter().listModels();
          fitAlert = const DeviceModelFitService().fromRuntimeError(
            profile: profile,
            modelName: state.selectedModel,
            modelId: location?.id ?? state.selectedModel,
            modelBytes: location?.totalBytes,
            error: e,
            installedModels: installed,
            liteMode: preset.isLite,
          );
        } catch (_) {
          // Best-effort hardware recommendation popup.
        }
      }
      final errorMessage = ChatMessage(
        role: 'assistant',
        content: '⚠️ ${friendlyInferenceError(e)}',
        timestamp: DateTime.now(),
      );
      state = state.copyWith(
        messages: [...state.messages, errorMessage],
        modelFitAlert: fitAlert,
      );
    } finally {
      for (final entry in _pendingConfirmations.values) {
        if (!entry.completer.isCompleted) entry.completer.complete(false);
      }
      _pendingConfirmations.clear();
      state = state.copyWith(
        isGenerating: false,
        isModelLoading: false,
        isCompactingContext: false,
        streamingContent: '',
        streamingThinkingContent: '',
        activeToolCalls: const [],
      );
      _activeCancellation = null;
      unawaited(replyStore.clear());
      unawaited(replyLease?.release());
      _thermalWatcher?.stop();
      _thermalWatcher = null;
      _saveSession();
      unawaited(
        _recordChatDiagnostic(
          selectedModel: selectedModel,
          isLocalModel: isLocalModel,
          preset: preset,
          conversationId: conversationId,
          baseMessages: baseMessages,
          systemPrompt: resolvedSystemPromptForDiag,
          documentContext: documentContextForDiag,
          completionText: buffer.toString(),
          timeToFirstTokenMs: recordedTtftMs,
          tokensPerSecond: recordedTps,
          totalTimeMs: DateTime.now().difference(attemptStart).inMilliseconds,
          outcome: diagnosticOutcome,
          error: diagnosticError,
          turnsCompactedOrDropped: turnsCompactedOrDropped,
          compactionMode: compactionMode,
          compactionDurationMs: compactionDurationMs,
          toolCallsCount: toolCallsCount,
          thermalState: lastThermalState,
        ),
      );
    }
  }

  /// Best-effort local diagnostics recording off the streaming hot path.
  Future<void> _recordChatDiagnostic({
    required String selectedModel,
    required bool isLocalModel,
    required PerformancePreset preset,
    required String conversationId,
    required List<ChatMessage> baseMessages,
    String? systemPrompt,
    String? documentContext,
    required String completionText,
    int? timeToFirstTokenMs,
    double? tokensPerSecond,
    required int totalTimeMs,
    required ChatDiagnosticOutcome outcome,
    Object? error,
    String? errorType,
    int turnsCompactedOrDropped = 0,
    String? compactionMode,
    int? compactionDurationMs,
    int toolCallsCount = 0,
    String? thermalState,
  }) async {
    try {
      final store = ref.read(chatDiagnosticsStoreProvider);
      if (!store.isRecordingAllowed) return;

      var appVersion = _cachedAppVersion;
      if (appVersion == null) {
        try {
          final info = await PackageInfo.fromPlatform();
          appVersion = info.version;
          _cachedAppVersion = appVersion;
        } catch (_) {
          appVersion = 'unknown';
        }
      }

      var effectiveThermal = thermalState;
      if (effectiveThermal == null) {
        try {
          effectiveThermal =
              (await ref.read(deviceSpecServiceProvider).getHardwareProfile())
                  .thermalState;
        } catch (_) {
          // Leave null when platform telemetry is unavailable.
        }
      }

      final localModel = ref.read(modelManagerProvider).models[selectedModel];
      final backend = _resolveDiagnosticBackend(
        selectedModel: selectedModel,
        isLocalModel: isLocalModel,
        localModel: localModel,
      );
      final modelName =
          isLocalModel ? (localModel?.name ?? selectedModel) : selectedModel;
      final quantFallback = isLocalModel
          ? (localModel?.localPath != null
              ? ChatDiagnosticEntry.sanitizeModelName(localModel!.localPath!)
              : modelName)
          : modelName;
      final reported = ref.read(reportedContextProvider)[
          ReportedContextNotifier.key(conversationId, selectedModel)];
      final contextWindowTokens = isLocalModel
          ? preset.effectiveContextLength(state.activeContextLength)
          : (reported?.contextWindow ?? localModel?.manifest?.contextLength);

      final budget = ContextBudgetManager();
      var promptTokens = budget.estimateTokens(
            systemPrompt ?? '',
            modelId: selectedModel,
          ) +
          budget.estimateTokens(
            documentContext ?? '',
            modelId: selectedModel,
          );
      for (final msg in baseMessages) {
        promptTokens += budget.estimateTokens(
          _buildMessageContent(msg),
          modelId: selectedModel,
        );
      }
      final completionTokens = budget.estimateTokens(
        completionText,
        modelId: selectedModel,
      );

      final entry = ChatDiagnosticEntry(
        timestampUtc: DateTime.now().toUtc(),
        appVersion: appVersion,
        modelName: modelName,
        quantization: localModel?.manifest?.quantization,
        quantizationFallbackSource: quantFallback,
        backend: backend,
        contextWindowTokens: contextWindowTokens,
        promptTokens: promptTokens,
        completionTokens: completionTokens,
        tokenCountsEstimated: true,
        timeToFirstTokenMs: timeToFirstTokenMs,
        tokensPerSecond: tokensPerSecond,
        totalTimeMs: totalTimeMs,
        outcome: outcome,
        error: error,
        errorType: errorType,
        historyMessageCount: baseMessages.length,
        turnsCompactedOrDropped: turnsCompactedOrDropped,
        compactionMode: compactionMode,
        compactionDurationMs: compactionDurationMs,
        toolCallsCount: toolCallsCount,
        thermalState: effectiveThermal,
      );
      await store.record(entry);
    } catch (_) {
      // Diagnostics recording must never disrupt chat flow.
    }
  }

  String _resolveDiagnosticBackend({
    required String selectedModel,
    required bool isLocalModel,
    required LocalModel? localModel,
  }) {
    if (isLocalModel) {
      final pathLower = (localModel?.localPath ?? '').toLowerCase();
      if (pathLower.endsWith('.litertlm')) return 'litertlm';
      if (pathLower.endsWith('.gguf')) return 'llama.cpp';
      final compat = localModel?.manifest?.backendCompatibility ?? const [];
      if (compat.any((b) => b.toLowerCase().contains('cactus'))) {
        return 'cactus';
      }
      return 'local';
    }
    if (RemoteProviderConfig.decodeSelection(selectedModel) != null) {
      return 'remote';
    }
    if (ChatGptResponsesInferenceService.isChatGptPlanModel(selectedModel)) {
      return 'chatgpt_plan';
    }
    if (selectedModel.startsWith('agent:')) {
      final rest = selectedModel.substring('agent:'.length);
      final sep = rest.indexOf(':');
      if (sep > 0) return 'agent:${rest.substring(0, sep)}';
      return 'agent';
    }
    return 'ollama';
  }

  void clearModelFitAlert() {
    if (state.modelFitAlert != null) {
      state = state.copyWith(modelFitAlert: null);
    }
  }

  void resolveToolConfirmation(
    String callId,
    bool approved, {
    Map<String, dynamic>? editedArgs,
  }) {
    final nextStatus =
        approved ? ToolCallStatus.running : ToolCallStatus.cancelled;
    state = state.copyWith(
      activeToolCalls: [
        for (final r in state.activeToolCalls)
          if (r.id == callId)
            r.copyWith(
              status: nextStatus,
              arguments: editedArgs ?? r.arguments,
              humanSummary: ToolCallRecord.buildHumanSummary(
                r.toolName,
                editedArgs ?? r.arguments,
                status: nextStatus,
                appName: r.appName,
              ),
            )
          else
            r,
      ],
    );
    final pending = _pendingConfirmations.remove(callId);
    if (pending != null) {
      if (editedArgs != null) {
        pending.call.arguments
          ..clear()
          ..addAll(editedArgs);
      }
      if (!pending.completer.isCompleted) {
        pending.completer.complete(approved);
      }
    }
  }

  String? _summarizeOutput(String? output) {
    if (output == null || output.trim().isEmpty) return null;
    final clean = output.trim().replaceAll(RegExp(r'\s+'), ' ');
    return clean.length > 140 ? '${clean.substring(0, 140)}...' : clean;
  }

  void cancelGeneration() {
    for (final entry in _pendingConfirmations.values) {
      if (!entry.completer.isCompleted) entry.completer.complete(false);
    }
    _pendingConfirmations.clear();
    _activeCancellation?.cancel();
  }

  Future<void> renameSession(ChatSession session, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    final storage = ref.read(storageServiceProvider);
    await storage.saveChatSession(session.copyWith(title: trimmed));
  }

  Future<void> deleteSessionById(String sessionId) async {
    _invalidateBackgroundCompaction(sessionId);
    final storage = ref.read(storageServiceProvider);
    await storage.deleteChatSession(sessionId);
    if (state.currentSessionId == sessionId) {
      newChat();
    }
  }

  /// Generates a concise 2–5 word title for [session] using the active
  /// on-device or connected model, falling back to a clean local summary.
  Future<String> generateChatTitle(ChatSession session) async {
    final transcript = session.messages
        .where((m) => m.content.trim().isNotEmpty)
        .take(4)
        .map((m) {
      final cleaned = m.content.replaceAll(RegExp(r'\s+'), ' ').trim();
      final clipped =
          cleaned.length > 220 ? '${cleaned.substring(0, 220)}...' : cleaned;
      return '${m.role}: $clipped';
    }).join('\n');

    if (transcript.isEmpty) {
      return _fallbackTitleFromSession(session);
    }

    final localState = ref.read(modelManagerProvider);
    final isStrictOffline = NetworkPolicyService().isStrictOfflineMode;
    bool isDownloadedLocal(String? id) {
      if (id == null || id.isEmpty) return false;
      return localState.models[id]?.status == DownloadStatus.downloaded;
    }

    String? modelId =
        session.model.trim().isNotEmpty ? session.model : state.selectedModel;
    if (isStrictOffline && !isDownloadedLocal(modelId)) {
      modelId = isDownloadedLocal(localState.activeLoadedId)
          ? localState.activeLoadedId
          : localState.models.values
              .where((m) => m.status == DownloadStatus.downloaded)
              .map((m) => m.id)
              .firstOrNull;
    }

    if (modelId == null || modelId.isEmpty) {
      return _fallbackTitleFromSession(session);
    }

    try {
      final result = await ref.read(generationPipelineProvider).complete(
            ChatRequest(
              modelId: modelId,
              messages: [
                ChatRequestMessage(
                  role: 'user',
                  content: 'Conversation:\n$transcript',
                ),
              ],
              systemPrompt:
                  'Write a short, descriptive 2 to 5 word title for this chat. Output only the title without quotes, prefixes, or trailing punctuation.',
              temperature: 0.3,
              topP: 0.85,
              maxTokens: 28,
            ),
            options: const GenerationOptions(
              enableMemory: false,
              enableTools: false,
            ),
          );
      final parsed = parseThinking(result.text).mainContent;
      final firstLine = parsed
          .split('\n')
          .map((l) => l.trim())
          .firstWhere((l) => l.isNotEmpty, orElse: () => '');
      final cleaned = firstLine
          .replaceAll(RegExp(r'^["\x27`*#\-\s]+|["\x27`.,:;!?\-\s]+$'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (cleaned.isNotEmpty) {
        return cleaned.length > 42 ? cleaned.substring(0, 42).trim() : cleaned;
      }
    } catch (_) {
      // Fall back cleanly if no model is loaded/reachable right now.
    }

    return _fallbackTitleFromSession(session);
  }

  String _fallbackTitleFromSession(ChatSession session) {
    final userMsg = session.messages.firstWhere(
      (m) => m.role == 'user' && m.content.trim().isNotEmpty,
      orElse: () => session.messages.firstWhere(
        (m) => m.content.trim().isNotEmpty,
        orElse: () => ChatMessage(
          role: 'user',
          content: '',
          timestamp: DateTime.now(),
        ),
      ),
    );
    final raw = userMsg.content.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (raw.isEmpty) return 'New Conversation';
    final words = raw.split(' ').where((w) => w.isNotEmpty).take(5).join(' ');
    final trimmed = words.replaceAll(RegExp(r'[.,:;!?]+$'), '').trim();
    if (trimmed.isEmpty) return 'New Conversation';
    return trimmed[0].toUpperCase() + trimmed.substring(1);
  }

  Future<void> _saveSession() async {
    if (state.messages.isEmpty) return;

    final storage = ref.read(storageServiceProvider);
    final id = state.currentSessionId ?? const Uuid().v4();

    String? existingTitle;
    if (state.currentSessionId != null) {
      for (final s in storage.getChatSessions()) {
        // 'New chat' is a placeholder until the person has typed something.
        if (s.id == id &&
            s.title.trim().isNotEmpty &&
            s.title.trim() != 'New chat') {
          existingTitle = s.title.trim();
          break;
        }
      }
    }

    String title = existingTitle ?? 'New chat';
    if (existingTitle == null) {
      final userMsg = state.messages.firstWhere(
        (m) => m.role == 'user',
        orElse: () =>
            ChatMessage(role: 'user', content: '', timestamp: DateTime.now()),
      );
      if (userMsg.content.isNotEmpty) {
        title = userMsg.content.split('\n').first;
        if (title.length > 30) title = '${title.substring(0, 30)}...';
      }
    }

    final session = ChatSession(
      id: id,
      title: title,
      model: state.selectedModel,
      messages: state.messages,
      createdAt: DateTime.now(),
      systemPrompt: state.systemPrompt,
      systemPromptId: state.systemPromptId,
      temperature: state.temperature,
      topP: state.topP,
      topK: state.topK,
      projectId: state.currentProjectId,
    );

    await storage.saveChatSession(session);

    if (state.currentSessionId == null) {
      state = state.copyWith(currentSessionId: id);
    }
  }
}

final chatProvider = NotifierProvider<ChatNotifier, ChatState>(
  ChatNotifier.new,
);
