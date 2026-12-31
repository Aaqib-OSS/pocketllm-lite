import '../../../../core/utils/chat_images.dart';
import '../../../../core/avatar/avatar_identity_service.dart';
import '../../../../core/avatar/pixel_orb_seed.dart';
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
import '../../../../services/reply_run_log.dart';
import '../../../../services/chat_diagnostics.dart';
import '../../../../services/chat_template_presets.dart';
import '../../../../services/connector_presets.dart';
import '../../../../services/context_budget_manager.dart';
import '../../../../services/folder_connector_service.dart';
import '../../../../services/context_compactor.dart'
    show CompactionCheckpoint, CompactionStatus;
import '../../../../services/device_model_fit_service.dart';
import '../../../../services/llama_cpp_inference_service.dart';
import '../../../../services/memory_estimator.dart';
import '../../../../services/project_chats.dart';
import '../../../../services/prompt_template_engine.dart';
import '../../../../services/paired_host.dart';
import '../../../../services/remote_provider_registry.dart';
import '../../../../services/turn_intent.dart';
import '../../../../services/search/search_module.dart'
    show contentExtractorIds, searchProviderCatalog;
import '../../domain/models/chat_message.dart';
import '../../domain/models/chat_session.dart';
import '../../domain/models/reply_fallback.dart';
import '../../domain/models/sampler_settings.dart';
import '../../domain/models/system_prompt.dart';
import '../../domain/models/text_file_attachment.dart';
import '../../../lorebooks/domain/lorebook.dart';
import '../../../lorebooks/services/lorebook_trigger_engine.dart';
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
import '../../../../services/tool_selector.dart';
import 'thermal_provider.dart';
import '../../../../services/inference_error_messages.dart';
import '../../../../services/remote_usage.dart';
import '../../../../services/voice_reply_utils.dart';
import '../../../settings/presentation/providers/voice_settings_provider.dart';
import 'audio_provider.dart';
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

/// The same figure for a reply that is still growing: only the new words are
/// counted.
class SpeedEstimate {
  final _thinking = _WordCount();
  final _answer = _WordCount();

  double tokensPerSecond(String thinking, String answer, Duration generating) {
    final words = _thinking.of(thinking) + _answer.of(answer);
    if (generating.inMilliseconds < 500) return 0;
    return (words * 1.3).ceil() * 1000 / generating.inMilliseconds;
  }
}

class _WordCount {
  /// Words before [_end], where the last word seen starts: it may still grow.
  int _words = 0;
  int _end = 0;

  int of(String text) {
    if (text.length < _end) _words = _end = 0;
    var words = _words;
    var end = _end;
    for (final match in _word.allMatches(text, _end)) {
      _words = words;
      end = match.start;
      words++;
    }
    _end = end;
    return words;
  }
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
  final SamplerSettings samplerOverrides;
  final Map<String, bool> lorebookOverrides;
  final int lastLorebookTokens;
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

  /// Why a new version of a reply could not be written. The earlier version is
  /// back in the chat, so this is shown once and not stored.
  final String? replyNotice;
  final int lastToolTokensSaved;
  final int? lastSelectedToolTokens;

  /// A tool the last message needed that is switched off.
  final String? offToolId;

  /// MCP servers switched off for this chat.
  final Set<String> offConnectors;

  /// How this chat treats tools that normally ask first. Not saved, so a new
  /// or reopened chat asks again.
  final ToolApprovalMode approvalMode;

  /// A service the last message asked about that is not connected yet.
  final String? connectorHintId;

  /// When true, this chat lives only in memory and writes nothing to storage.
  final bool isTemporary;

  /// True until the person has sent something. The chat may already show the
  /// greeting of its persona.
  bool get isUnsent =>
      currentSessionId == null &&
      messages.every((message) => message.role == 'assistant');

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
    this.samplerOverrides = SamplerSettings.empty,
    this.lorebookOverrides = const {},
    this.lastLorebookTokens = 0,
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
    this.replyNotice,
    this.lastToolTokensSaved = 0,
    this.lastSelectedToolTokens,
    this.offToolId,
    this.offConnectors = const {},
    this.approvalMode = ToolApprovalMode.saved,
    this.connectorHintId,
    this.isTemporary = false,
  });

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isGenerating,
    bool? isModelLoading,
    Object? currentSessionId = _chatStateUnset,
    Object? currentProjectId = _chatStateUnset,
    String? selectedModel,
    Object? systemPrompt = _chatStateUnset,
    Object? systemPromptId = _chatStateUnset,
    double? temperature,
    double? topP,
    int? topK,
    SamplerSettings? samplerOverrides,
    Map<String, bool>? lorebookOverrides,
    int? lastLorebookTokens,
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
    Object? replyNotice = _chatStateUnset,
    int? lastToolTokensSaved,
    Object? lastSelectedToolTokens = _chatStateUnset,
    Object? offToolId = _chatStateUnset,
    Set<String>? offConnectors,
    ToolApprovalMode? approvalMode,
    Object? connectorHintId = _chatStateUnset,
    bool? isTemporary,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isGenerating: isGenerating ?? this.isGenerating,
      isModelLoading: isModelLoading ?? this.isModelLoading,
      currentSessionId: identical(currentSessionId, _chatStateUnset)
          ? this.currentSessionId
          : currentSessionId as String?,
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
      samplerOverrides: samplerOverrides ?? this.samplerOverrides,
      lorebookOverrides: lorebookOverrides ?? this.lorebookOverrides,
      lastLorebookTokens: lastLorebookTokens ?? this.lastLorebookTokens,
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
      replyNotice: identical(replyNotice, _chatStateUnset)
          ? this.replyNotice
          : replyNotice as String?,
      lastToolTokensSaved: lastToolTokensSaved ?? this.lastToolTokensSaved,
      offToolId: identical(offToolId, _chatStateUnset)
          ? this.offToolId
          : offToolId as String?,
      offConnectors: offConnectors ?? this.offConnectors,
      approvalMode: approvalMode ?? this.approvalMode,
      connectorHintId: identical(connectorHintId, _chatStateUnset)
          ? this.connectorHintId
          : connectorHintId as String?,
      lastSelectedToolTokens: identical(lastSelectedToolTokens, _chatStateUnset)
          ? this.lastSelectedToolTokens
          : lastSelectedToolTokens as int?,
      isTemporary: isTemporary ?? this.isTemporary,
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
  ({
    ChatMessage replacing,
    List<ChatMessage> originalMessages,
    String? previousModelId,
  })? _activeRegenContext;

  /// Completes when the reply started last has fully stopped.
  Future<void> _lastReply = Future.value();
  final Map<String, ({Completer<bool> completer, ParsedToolCall call})>
      _pendingConfirmations = {};

  @override
  ChatState build() {
    var savedCtx = 8192;
    var savedKv = 'q8_0';
    var savedDevice = 'auto';
    var savedWebSearch = false;
    try {
      final storage = ref.read(storageServiceProvider);
      savedWebSearch =
          storage.getSetting(AppConstants.webSearchEnabledKey) == true;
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
      useWebSearch: savedWebSearch,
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

  void clearReplyNotice() => state = state.copyWith(replyNotice: null);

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
    unawaited(_saveSession());
  }

  /// A file was added to [projectId], or to no project. The open chat uses it
  /// from now on when it can find it: a chat only searches its own project.
  bool useAddedFile({String? projectId}) {
    if (state.currentProjectId != projectId) return false;
    if (!state.useRag) toggleRag();
    return true;
  }

  bool _projectHasFiles(String? projectId) =>
      projectId != null &&
      (ref
              .read(storageServiceProvider)
              .getProject(projectId)
              ?.documentIds
              .isNotEmpty ??
          false);

  void toggleTools() {
    state = state.copyWith(useTools: !state.useTools);
    unawaited(_saveSession());
  }

  void setApprovalMode(ToolApprovalMode mode) =>
      state = state.copyWith(approvalMode: mode);

  /// Switches a connector on or off in the open chat only.
  Future<void> setConnectorOn(String serverId, bool on) async {
    final off = {...state.offConnectors};
    on ? off.remove(serverId) : off.add(serverId);
    state = state.copyWith(offConnectors: off);
    final id = state.currentSessionId;
    if (!state.isTemporary && id != null) await _saveOffConnectors(id);
  }

  Map<String, dynamic> _savedOffConnectors() {
    final raw = ref
        .read(storageServiceProvider)
        .getSetting(AppConstants.chatConnectorsOffKey);
    return raw is Map ? Map<String, dynamic>.from(raw) : {};
  }

  Future<void> _saveOffConnectors(String chatId) async {
    if (state.isTemporary) return;
    final all = _savedOffConnectors();
    if (state.offConnectors.isEmpty) {
      if (all.remove(chatId) == null) return;
    } else {
      all[chatId] = state.offConnectors.toList();
    }
    await ref
        .read(storageServiceProvider)
        .saveSetting(AppConstants.chatConnectorsOffKey, all);
  }

  void toggleWebSearch() {
    final enabled = !state.useWebSearch;
    state = state.copyWith(useWebSearch: enabled);
    // A temporary chat leaves nothing behind.
    if (state.isTemporary) return;
    try {
      ref
          .read(storageServiceProvider)
          .saveSetting(AppConstants.webSearchEnabledKey, enabled);
    } catch (_) {
      // Storage unavailable (e.g. unit tests): the toggle still works in memory.
    }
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
    if (state.isUnsent) {
      state = state.copyWith(messages: _greetingOf(persona));
    }
  }

  List<ChatMessage> _greetingOf(ChatPersona? persona) {
    final greeting = persona?.greeting?.trim() ?? '';
    return [
      if (greeting.isNotEmpty)
        ChatMessage(
          role: 'assistant',
          content: greeting,
          timestamp: DateTime.now(),
          avatarSeed: persona!.avatarSeed,
        ),
    ];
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

  /// Uses a saved prompt in the open chat, or the persona's own with null.
  Future<void> setSystemPrompt(SystemPrompt? prompt) async {
    state = state.copyWith(
      systemPrompt: prompt?.content ?? _activePersona()?.systemPrompt,
      systemPromptId: prompt?.id,
    );
    await _saveSession();
  }

  /// Model-level sampler defaults stored under `model_settings_<modelId>`.
  SamplerSettings modelSamplerSettings(String modelId) {
    final storage = ref.read(storageServiceProvider);
    final raw =
        storage.getSetting('${AppConstants.modelSettingsPrefixKey}$modelId');
    if (raw is! Map) return SamplerSettings.empty;
    return SamplerSettings(
      temperature: (raw['temperature'] as num?)?.toDouble(),
      topP: (raw['topP'] as num?)?.toDouble(),
      topK: (raw['topK'] as num?)?.toInt(),
    );
  }

  ChatPersona? _activePersona() {
    final id = state.activePersonaId;
    if (id == null) return null;
    for (final persona in ref.read(storageServiceProvider).getPersonas()) {
      if (persona.id == id) return persona;
    }
    return null;
  }

  /// Persona-level sampler defaults (temperature when non-default / custom).
  SamplerSettings personaSamplerSettings() {
    final persona = _activePersona();
    if (persona == null) return SamplerSettings.empty;
    if (persona.id == 'general_assistant' &&
        (persona.temperature - SamplerSettings.defaultTemperature).abs() <
            1e-6) {
      return SamplerSettings.empty;
    }
    return SamplerSettings(temperature: persona.temperature);
  }

  /// Explicit overrides across chat → persona → model (no system defaults).
  SamplerSettings explicitSamplerForCurrentChat() => state.samplerOverrides
      .mergeFallback(personaSamplerSettings())
      .mergeFallback(modelSamplerSettings(state.selectedModel));

  /// Effective resolved sampler across chat → persona → model → defaults.
  SamplerSettings effectiveSamplerForCurrentChat() => SamplerSettings.resolve(
        chat: state.samplerOverrides,
        persona: personaSamplerSettings(),
        model: modelSamplerSettings(state.selectedModel),
      );

  /// Updates per-chat sampler overrides and saves the active session.
  Future<void> updateSamplerOverrides(SamplerSettings overrides) async {
    final resolved = SamplerSettings.resolve(
      chat: overrides,
      persona: personaSamplerSettings(),
      model: modelSamplerSettings(state.selectedModel),
    );
    state = state.copyWith(
      samplerOverrides: overrides,
      temperature: resolved.temperature ?? SamplerSettings.defaultTemperature,
      topP: resolved.topP ?? SamplerSettings.defaultTopP,
      topK: resolved.topK ?? SamplerSettings.defaultTopK,
    );
    await _saveSession();
  }

  /// Clears per-chat sampler overrides back to persona/model/app defaults.
  Future<void> resetSamplerOverrides() =>
      updateSamplerOverrides(SamplerSettings.empty);

  /// Switches a lorebook on or off for the open chat only and saves.
  Future<void> setLorebookOverride(String bookId, bool enabled) async {
    final next = Map<String, bool>.from(state.lorebookOverrides)
      ..[bookId] = enabled;
    final eval = evaluateLorebooksForMessages(
      state.messages,
      overrides: next,
    );
    state = state.copyWith(
      lorebookOverrides: next,
      lastLorebookTokens: eval.totalTokens,
    );
    await _saveSession();
  }

  /// Evaluates active lorebooks (persona-linked + chat overrides) for [messages].
  LorebookTriggerResult evaluateLorebooksForMessages(
    List<ChatMessage> messages, {
    int? contextWindow,
    Map<String, bool>? overrides,
  }) {
    final storage = ref.read(storageServiceProvider);
    final allBooks = storage.getLorebooks();
    if (allBooks.isEmpty) return LorebookTriggerResult.empty;
    final persona = _activePersona();
    final activeBooks = resolveActiveLorebooks(
      allBooks: allBooks,
      personaBookIds: persona?.lorebookIds ?? const [],
      chatOverrides: overrides ?? state.lorebookOverrides,
    );
    if (activeBooks.isEmpty) return LorebookTriggerResult.empty;
    final window = contextWindow ?? state.activeContextLength;
    return const LorebookTriggerEngine().evaluate(
      books: activeBooks,
      recentMessages: [for (final m in messages) m.content],
      contextWindowTokens: window,
    );
  }

  void loadSession(ChatSession session) {
    if (session.id != state.currentSessionId || state.isTemporary) {
      _leaveReply();
      _stopSpeechQuietly();
    }
    final overrides = session.samplerSettings;
    final loreOverrides = Map<String, bool>.from(
      session.lorebookOverrides ?? const <String, bool>{},
    );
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
      samplerOverrides: overrides,
      lorebookOverrides: loreOverrides,
      useRag: session.useRag ?? false,
      useTools: session.useTools ?? true,
      lastLorebookTokens: 0,
      offConnectors: {
        for (final id
            in (_savedOffConnectors()[session.id] as List?) ?? const [])
          '$id',
      },
      approvalMode: session.id == state.currentSessionId
          ? state.approvalMode
          : ToolApprovalMode.saved,
      offToolId: null,
      connectorHintId: null,
      lastToolTokensSaved: 0,
      lastSelectedToolTokens: null,
      isTemporary: false,
    );
  }

  void _stopSpeechQuietly() {
    try {
      if (ref.exists(ttsProvider)) {
        unawaited(ref.read(ttsProvider.notifier).stop());
      }
    } catch (_) {}
  }

  /// The steps of a reply that ended early, or null without any. A finished
  /// step stays as it was, since what it did is done. One still open is shown
  /// as cancelled.
  static List<String>? _stoppedToolCalls(
    List<ToolCallRecord> calls,
  ) {
    if (calls.isEmpty) return null;
    return [
      for (final call in calls)
        (call.status == ToolCallStatus.running ||
                    call.status == ToolCallStatus.awaitingConfirmation
                ? call.copyWith(
                    status: ToolCallStatus.cancelled,
                    humanSummary: ToolCallRecord.buildHumanSummary(
                      call.toolName,
                      call.arguments,
                      status: ToolCallStatus.cancelled,
                      appName: call.appName,
                    ),
                  )
                : call)
            .encode(),
    ];
  }

  /// Stops the reply being written before another chat opens. What it wrote
  /// so far stays in its own chat, and nothing it does later reaches the
  /// chat opened next.
  void _leaveReply() {
    _stopSpeechQuietly();
    final cancellation = _activeCancellation;
    if (cancellation == null) return;
    final left = state;
    final regen = _activeRegenContext;
    _activeCancellation = null;
    _activeRegenContext = null;
    for (final entry in _pendingConfirmations.values) {
      if (!entry.completer.isCompleted) entry.completer.complete(false);
    }
    _pendingConfirmations.clear();
    cancellation.cancel();
    _thermalWatcher?.stop();
    _thermalWatcher = null;
    if (!left.isGenerating) return;

    if (!left.isTemporary) {
      final storage = ref.read(storageServiceProvider);
      final id = left.currentSessionId;
      final text = left.streamingContent.trim();
      // A chat that was just deleted must not come back.
      if (id != null && storage.getChatSession(id) != null) {
        if (text.isNotEmpty || left.activeToolCalls.isNotEmpty) {
          final thinking = left.streamingThinkingContent.trim();
          final partial = ChatMessage(
            role: 'assistant',
            content: text,
            timestamp: DateTime.now(),
            thinkingContent: thinking.isEmpty ? null : thinking,
            avatarSeed: activeAvatarSeed,
            toolCalls: _stoppedToolCalls(left.activeToolCalls),
          );
          final savedMessage = regen == null
              ? partial
              : regen.replacing.withAddedVersion(
                  partial,
                  previousModelId: regen.previousModelId,
                  newModelId: left.selectedModel,
                );
          unawaited(
            _saveSession(
              left.copyWith(messages: [...left.messages, savedMessage]),
            ),
          );
        } else if (regen != null) {
          unawaited(
            _saveSession(left.copyWith(messages: regen.originalMessages)),
          );
        }
      }
      unawaited(InterruptedReplyStore(storage).clear());
    }
    state = left.copyWith(
      isGenerating: false,
      isModelLoading: false,
      isCompactingContext: false,
      isSearchingWeb: false,
      streamingContent: '',
      streamingThinkingContent: '',
      activeToolCalls: const [],
    );
  }

  void newChat({String? projectId, bool temporary = false}) {
    _leaveReply();
    _stopSpeechQuietly();
    // Load default model if available
    final storage = ref.read(storageServiceProvider);
    final project = !temporary && projectId != null && projectId.isNotEmpty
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
      messages: _greetingOf(projectPersona),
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
      useRag: project != null && project.documentIds.isNotEmpty,
      useTools: state.useTools,
      useWebSearch: _startsWithWebSearch(temporary: temporary),
      isSearchingWeb: false,
      activeContextLength: state.activeContextLength,
      activeKvCacheType: state.activeKvCacheType,
      activeComputeDevice: state.activeComputeDevice,
      isTemporary: temporary,
    );
  }

  /// A temporary chat starts without web search, whatever the last choice was.
  bool _startsWithWebSearch({required bool temporary}) =>
      !temporary &&
      ref.read(storageServiceProvider).getSetting(
                AppConstants.webSearchEnabledKey,
              ) ==
          true;

  /// Toggles temporary mode on an empty chat (before the first message).
  /// Returns true when the mode changed or already matched [temporary].
  bool setTemporaryMode(bool temporary) {
    if (!state.isUnsent || state.isGenerating) return false;
    if (state.isTemporary == temporary) return true;
    state = state.copyWith(
      isTemporary: temporary,
      currentSessionId: temporary ? null : state.currentSessionId,
      currentProjectId: temporary ? null : state.currentProjectId,
      useWebSearch: _startsWithWebSearch(temporary: temporary),
    );
    return true;
  }

  /// Drops an in-memory temporary chat without writing anything to storage.
  void discardTemporaryChat() {
    newChat(temporary: false);
  }

  /// Converts the current temporary chat into a normal saved chat.
  Future<ChatSession?> keepTemporaryChat() async {
    if (!state.isTemporary) {
      final id = state.currentSessionId;
      return id == null
          ? null
          : ref.read(storageServiceProvider).getChatSession(id);
    }
    final id = state.currentSessionId ?? const Uuid().v4();
    state = state.copyWith(
      isTemporary: false,
      currentSessionId: id,
    );
    if (state.offConnectors.isNotEmpty) {
      await _saveOffConnectors(id);
    }
    if (state.messages.isNotEmpty) {
      await _saveSession();
      return ref.read(storageServiceProvider).getChatSession(id);
    }
    return null;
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
              contextWindow: switch (service) {
                OpenAiCompatibleInferenceService() =>
                  service.contextWindowFor(modelId),
                ChatGptResponsesInferenceService() =>
                  service.reportedWindows[modelId],
                _ => null,
              },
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
      if (_projectHasFiles(normalized)) useAddedFile(projectId: normalized);
    }
  }

  void setCurrentChatProject(String? projectId) {
    if (state.isTemporary) return;
    final normalized =
        projectId != null && projectId.trim().isNotEmpty ? projectId : null;
    state = state.copyWith(
      currentProjectId: normalized,
      useRag: state.useRag || _projectHasFiles(normalized),
    );
  }

  /// Puts the open chat in a project, or takes it out with null.
  Future<void> workInProject(String? projectId) async {
    final id = state.currentSessionId;
    final saved =
        id == null ? null : ref.read(storageServiceProvider).getChatSession(id);
    if (saved != null && !state.isTemporary) {
      await moveSessionToProject(saved, projectId);
    } else {
      setCurrentChatProject(projectId);
    }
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
    bool autoSpeak = true,
  }) async {
    if (state.isGenerating) return;

    final userMsg = ChatMessage(
      role: 'user',
      content: text,
      timestamp: DateTime.now(),
      // A temporary chat leaves nothing on the phone.
      images: images == null || state.isTemporary
          ? images
          : ChatImages.storeAll(images),
      attachments: attachments,
    );

    final nextMessages = [...state.messages, userMsg];
    final inputForTokens = attachments == null || attachments.isEmpty
        ? text
        : _buildAttachmentContext(text, attachments);
    await _generateAssistantResponse(
      nextMessages,
      userInput: inputForTokens,
      autoSpeak: autoSpeak,
    );
  }

  void _invalidateBackgroundCompaction(String? sessionId) {
    if (sessionId == null || !ref.exists(generationPipelineProvider)) return;
    ref.read(generationPipelineProvider).invalidateConversation(sessionId);
  }

  /// Cancels any in-flight background compaction and clears a stored rolling
  /// summary when it covered [messageIndex] (or all messages when omitted).
  Future<void> _invalidateCompactionForMessage(
    String? sessionId, {
    int? messageIndex,
  }) async {
    _invalidateBackgroundCompaction(sessionId);
    if (sessionId == null || state.isTemporary) return;
    final storage = ref.read(storageServiceProvider);
    final key = '${AppConstants.rollingSummaryPrefixKey}$sessionId';
    final raw = storage.getSetting(key);
    if (raw == null) return;
    final checkpoint = CompactionCheckpoint.fromRaw(raw);
    if (checkpoint == null ||
        messageIndex == null ||
        checkpoint.compactedMessageCount == 0 ||
        messageIndex < checkpoint.compactedMessageCount) {
      await storage.deleteRollingSummary(sessionId);
    }
  }

  Future<void> switchMessageVersion(
    ChatMessage message,
    int targetIndex,
  ) async {
    if (state.isGenerating) return;
    _stopSpeechQuietly();
    final index = state.messages.indexOf(message);
    if (index == -1) return;
    final updated = message.switchToVersion(
      targetIndex,
      activeModelId: state.selectedModel,
    );
    if (updated == message) return;
    final messages = List<ChatMessage>.of(state.messages);
    messages[index] = updated;
    await _invalidateCompactionForMessage(
      state.currentSessionId,
      messageIndex: index,
    );
    state = state.copyWith(messages: messages);
    await _saveSession();
  }

  Future<void> deleteMessageVersion(ChatMessage message) async {
    if (state.isGenerating) return;
    final index = state.messages.indexOf(message);
    if (index == -1 || !message.hasMultipleVersions) return;
    final updated = message.deleteActiveVersion(
      activeModelId: state.selectedModel,
    );
    if (updated == message) return;
    final messages = List<ChatMessage>.of(state.messages);
    messages[index] = updated;
    await _invalidateCompactionForMessage(
      state.currentSessionId,
      messageIndex: index,
    );
    state = state.copyWith(messages: messages);
    await _saveSession();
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

  void dismissConnectorHint() => state = state.copyWith(connectorHintId: null);

  /// Answers the last request again now that [serverId] is connected.
  Future<void> answerWithConnector(String serverId) async {
    if (state.isGenerating) return;
    state = state.copyWith(connectorHintId: null);
    await setConnectorOn(serverId, true);
    if (!state.useTools) toggleTools();
    final last = state.messages.lastOrNull;
    if (last != null && last.role == 'assistant') {
      await regenerateMessage(last);
    }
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
    final index = state.messages.indexOf(assistantMessage);
    if (index == -1 || index == 0) return;

    await _invalidateCompactionForMessage(
      state.currentSessionId,
      messageIndex: index,
    );

    final originalMessages = List<ChatMessage>.of(state.messages);
    final updatedMessages = state.messages.take(index).toList();
    await _generateAssistantResponse(
      updatedMessages,
      replacingMessage: assistantMessage,
      originalMessages: originalMessages,
    );
  }

  static bool _isUnclosedThinkingPrefix(String rawText) {
    // Long enough for the longest prefix and some space before it.
    final start = rawText.length > 200 ? rawText.substring(0, 200) : rawText;
    final lower = start.trimLeft().toLowerCase();
    final hasPrefix = lower.startsWith('thinking process:') ||
        lower.startsWith('thought:') ||
        lower.startsWith('thinking:');
    if (!hasPrefix) return false;
    return !rawText.contains('\n\n') && !rawText.contains('\r\n\r\n');
  }

  Future<void> _generateAssistantResponse(
    List<ChatMessage> baseMessages, {
    String? userInput,
    ChatMessage? replacingMessage,
    List<ChatMessage>? originalMessages,
    bool autoSpeak = true,
    ReplyFallback? fallback,
    String? fallbackModelId,
  }) async {
    final attemptStart = DateTime.now();
    // This reply owns the open chat only while its token is the active one.
    final cancellation = GenerationCancellationToken();
    _activeCancellation = cancellation;
    bool live() => identical(_activeCancellation, cancellation);
    void emit(ChatState next) {
      if (live()) state = next;
    }

    final origin = state;
    final isTemporary = origin.isTemporary;
    // A paired computer that did not answer leaves this one reply to a model
    // on this phone. The chat keeps its own model.
    final selectedModel = fallbackModelId ?? state.selectedModel;
    final localState = ref.read(modelManagerProvider);
    final isLocalModel = localState.models.containsKey(selectedModel) &&
        localState.models[selectedModel]?.status == DownloadStatus.downloaded;
    // Lite saves the phone's memory and heat, so cloud replies keep full limits.
    final preset = isLocalModel
        ? ref.read(performancePresetProvider)
        : PerformancePreset.standard;
    String? lastThermalState;

    final conversationId =
        isTemporary ? null : (state.currentSessionId ?? const Uuid().v4());

    ChatMessage wrapAssistantMessage(ChatMessage reply) {
      if (replacingMessage == null) return reply;
      return replacingMessage.withAddedVersion(
        reply,
        previousModelId: origin.selectedModel,
        newModelId: selectedModel,
      );
    }

    List<ChatMessage> restoredMessages(List<ChatMessage> fallback) {
      if (replacingMessage != null && originalMessages != null) {
        return originalMessages;
      }
      return fallback;
    }

    _activeRegenContext = replacingMessage != null && originalMessages != null
        ? (
            replacing: replacingMessage,
            originalMessages: originalMessages,
            previousModelId: origin.selectedModel,
          )
        : null;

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
      if (live() && preFlight.blocked) {
        emit(state.copyWith(
          replyNotice: replacingMessage == null
              ? null
              : preFlight.message ?? thermalStopMessage,
          messages: restoredMessages([
            ...baseMessages,
            ChatMessage(
              role: 'assistant',
              content: '🌡️ ${preFlight.message ?? thermalStopMessage}',
              timestamp: DateTime.now(),
            ),
          ]),
          currentSessionId: conversationId,
        ));
        _activeCancellation = null;
        _activeRegenContext = null;
        if (!isTemporary) {
          await _saveSession();
          unawaited(
            _recordChatDiagnostic(
              selectedModel: selectedModel,
              isLocalModel: isLocalModel,
              preset: preset,
              conversationId: conversationId!,
              baseMessages: baseMessages,
              completionText: '',
              totalTimeMs:
                  DateTime.now().difference(attemptStart).inMilliseconds,
              outcome: ChatDiagnosticOutcome.thermalStop,
              thermalState: lastThermalState,
            ),
          );
        }
        return;
      }
    }
    _thermalStopped = false;
    // Only on-device models heat the phone, so only they are watched.
    if (live() &&
        ref.read(modelManagerProvider).models.containsKey(selectedModel)) {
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
          selectedModel,
        );
        if (location != null) {
          final alreadyLoaded =
              llama.isLoadedAndCurrent(location.id, preset: preset);
          modelAlreadyLoaded = alreadyLoaded;
          if (alreadyLoaded) {
            ref
                .read(modelManagerProvider.notifier)
                .markModelLoaded(selectedModel);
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
            modelName: selectedModel,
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
          if (live() && assessment.isBlocked) {
            emit(state.copyWith(
              messages: restoredMessages(baseMessages),
              currentSessionId: conversationId,
              modelFitAlert: assessment,
            ));
            _activeCancellation = null;
            _activeRegenContext = null;
            if (!isTemporary) {
              await _saveSession();
              unawaited(
                _recordChatDiagnostic(
                  selectedModel: selectedModel,
                  isLocalModel: isLocalModel,
                  preset: preset,
                  conversationId: conversationId!,
                  baseMessages: baseMessages,
                  completionText: '',
                  totalTimeMs:
                      DateTime.now().difference(attemptStart).inMilliseconds,
                  outcome: ChatDiagnosticOutcome.error,
                  errorType: 'ModelFitBlocked',
                  thermalState: lastThermalState,
                ),
              );
            }
            return;
          }
        }
      } catch (_) {
        // Never block inference if hardware probing itself fails.
      }
    }

    if (!live()) {
      // The person opened another chat first: keep the question in its own.
      if (!isTemporary) {
        await _saveSession(
          origin.copyWith(
            messages: restoredMessages(baseMessages),
            currentSessionId: conversationId,
          ),
        );
      }
      return;
    }
    if (!isTemporary &&
        conversationId != null &&
        state.currentSessionId != conversationId &&
        state.offConnectors.isNotEmpty) {
      unawaited(_saveOffConnectors(conversationId));
    }
    final replyStore = isTemporary
        ? null
        : InterruptedReplyStore(ref.read(storageServiceProvider));
    emit(state.copyWith(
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
    ));

    // Save the question now, before the model starts, so it survives a crash.
    // Skip during regeneration so the previous reply stays intact on disk
    // until the new version finishes.
    final saving = !isTemporary && replacingMessage == null
        ? _saveSession()
        : Future<void>.value();
    // An on-device reply keeps the app alive if the person switches apps.
    final replyLease = isLocalModel
        ? await ProcessKeepAlive.instance.acquire(
            'Blorple is replying',
            'Writing a reply on this phone',
            kind: KeepAliveKind.reply,
          )
        : null;
    try {
      await saving;
    } catch (_) {
      unawaited(replyLease?.release());
      rethrow;
    }

    final buffer = StringBuffer();
    ({String modelId, ReplyFallback note})? retryOn;

    // A reply that ended early keeps the words written and the steps run: a
    // note that was saved stays saved, so the chat has to show it. [note]
    // says why it ended. With nothing to keep, a regenerated reply goes back
    // to the version it had, and [notice] says why on screen.
    void keepUnfinished({
      String? note,
      String? notice,
      ModelFitAssessment? fitAlert,
      String fallbackText = '',
    }) {
      // Not the throttled streaming state: that can miss the last words.
      final written = parseThinking(
        buffer.isEmpty ? fallbackText : buffer.toString(),
      );
      final text = written.mainContent.trim();
      final toolCalls = _stoppedToolCalls(state.activeToolCalls);
      final regenerating = replacingMessage != null && originalMessages != null;
      if (text.isEmpty && toolCalls == null && (note == null || regenerating)) {
        emit(state.copyWith(
          messages: restoredMessages(state.messages),
          replyNotice: notice ?? state.replyNotice,
          modelFitAlert: fitAlert ?? state.modelFitAlert,
        ));
        return;
      }
      emit(state.copyWith(
        messages: [
          ...state.messages,
          wrapAssistantMessage(
            ChatMessage(
              role: 'assistant',
              content: [
                if (text.isNotEmpty) text,
                if (note != null) note,
              ].join('\n\n'),
              timestamp: DateTime.now(),
              thinkingContent:
                  written.thinking.isEmpty ? null : written.thinking,
              avatarSeed: activeAvatarSeed,
              toolCalls: toolCalls,
            ),
          ),
        ],
        modelFitAlert: fitAlert ?? state.modelFitAlert,
      ));
    }

    RemoteUsage? replyRemoteUsage;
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
    final toolSteps = <String>[];
    final previousReply = _lastReply;
    final replyDone = Completer<void>();
    _lastReply = replyDone.future;

    VoiceSettingsState voiceSettings = const VoiceSettingsState();
    TtsNotifier? ttsNotifier;
    try {
      voiceSettings = ref.read(voiceSettingsProvider);
      ttsNotifier = ref.read(ttsProvider.notifier);
    } catch (_) {
      ttsNotifier = null;
    }
    final shouldAutoSpeak = autoSpeak &&
        voiceSettings.autoRead &&
        ttsNotifier != null &&
        !ttsNotifier.isVoiceModeActive;
    final effectiveVoice = voiceSettings.effectiveVoice(
      strictOffline: NetworkPolicyService().isStrictOfflineMode,
    );
    final streamSpeechLive = shouldAutoSpeak && !effectiveVoice.isNeural;
    final replySpeechId = 'stream_${attemptStart.microsecondsSinceEpoch}';
    final speechSplitter = SentenceSplitter();
    var speechStreamStarted = false;
    var fedMainLength = 0;
    if (shouldAutoSpeak) {
      unawaited(ttsNotifier.stop());
    }

    try {
      // One on-device model at a time: let a reply that was just left wind
      // down before starting it again.
      if (isLocalModel) {
        await previousReply.timeout(
          const Duration(seconds: 5),
          onTimeout: () {},
        );
      }
      final messages = <ChatRequestMessage>[];
      for (int i = 0; i < baseMessages.length; i++) {
        final m = baseMessages[i];
        // A reply stopped after its steps, before a word of text.
        if (m.role == 'assistant' && m.content.isEmpty) continue;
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
      var replyCitations = const <String>[];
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
                chatModelId: selectedModel,
                currentChatId: conversationId,
              );
          ragAttempted = true;
          documentContext = retrieved.promptContext;
          documentContextForDiag = documentContext;
          replyCitations = retrieved.encodedCitationsWithNotice;
        }
      }

      // Native grounding: with web search on, a remote model on its own
      // vendor API may search by itself when the person allowed it and has
      // no dedicated search key (Settings › Connectors).
      var webGrounding = false;
      String? groundingRegion;
      if (state.useWebSearch &&
          RemoteProviderConfig.decodeSelection(selectedModel) != null) {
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

      final lorebookEval = evaluateLorebooksForMessages(
        baseMessages,
        contextWindow: isLocalModel
            ? preset.effectiveContextLength(state.activeContextLength)
            : state.activeContextLength,
      );
      final lorebookContext =
          lorebookEval.isEmpty ? null : lorebookEval.formattedContext;
      emit(state.copyWith(lastLorebookTokens: lorebookEval.totalTokens));

      final explicitSampler = explicitSamplerForCurrentChat();
      final resolvedSampler = effectiveSamplerForCurrentChat();

      final request = ChatRequest(
        modelId: selectedModel,
        messages:
            replyCitations.isEmpty ? messages : withoutEarlierAsks(messages),
        systemPrompt: resolvedSystemPrompt,
        temperature:
            resolvedSampler.temperature ?? SamplerSettings.defaultTemperature,
        topP: resolvedSampler.topP ?? SamplerSettings.defaultTopP,
        topK: resolvedSampler.topK ?? SamplerSettings.defaultTopK,
        // Reasoning models often spend several hundred tokens thinking before
        // they answer; the 512 default ended many replies mid-thought.
        maxTokens: preset.effectiveMaxOutputTokens(
          resolvedSampler.maxTokens ?? chatReplyMaxTokens,
        ),
        sampler: explicitSampler,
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
      final approvalMode = state.approvalMode;
      final strictOffline = NetworkPolicyService().isStrictOfflineMode;
      final connectors = ref.read(localAppConnectorServiceProvider);
      if (!connectors.isLoaded) {
        unawaited(connectors.resolveAllApps());
      }

      String? runtimeContext;
      final documentsAnswer = isLocalModel &&
          replyCitations.isNotEmpty &&
          !TurnIntentClassifier.dependsOnToday(lastUserText);
      if (permissionStore.isRuntimeContextEnabled &&
          !intent.chitChat &&
          !documentsAnswer) {
        try {
          final snap = await ref.read(deviceTelemetryServiceProvider).collect();
          runtimeContext = snap.formatRuntimeContext(
            strictOffline: strictOffline,
            deviceStatus: !isLocalModel ||
                intent.tools.contains('system_info') ||
                intent.tools.contains('device_telemetry'),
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
      final mcpToolIds =
          mcpRegistry.enabledToolIds(except: state.offConnectors);
      final pinnedMcpToolIds = mcpRegistry.pinnedToolIds();
      final onDemandTools = permissionStore.isOnDemandToolsEnabled;
      final permittedTools = permissionStore.allowedToolsForTurn(
        personaId: state.activePersonaId,
        toolsEnabled: effectiveUseTools,
        webSearchEnabled: effectiveUseWebSearch,
        strictOffline: strictOffline,
        dynamicNetworkToolIds: mcpToolIds,
      );
      // The other chats of this project. A model that can call tools searches
      // them itself; the others get the excerpts that fit the message.
      final projectChats = activeProject == null || intent.chitChat
          ? null
          : ProjectChats(
              ref
                  .read(projectServiceProvider)
                  .getChatsForProject(activeProject.id),
              currentChatId: conversationId,
            );
      final queriesProjectChats = projectChats != null &&
          !projectChats.isEmpty &&
          permittedTools.contains(ProjectChats.searchToolId) &&
          (!isLocalModel ||
              ToolSelector.isAskedFor(
                lastUserText,
                name: ProjectChats.topicWords,
              ));
      final projectChatContext = projectChats == null || projectChats.isEmpty
          ? null
          : [
              projectChats.index(),
              if (!queriesProjectChats)
                if (projectChats.excerptsFor(lastUserText) case final excerpts?)
                  excerpts,
            ].join('\n\n');
      var folders = const <ConnectedFolder>[];
      if (permittedTools.any(FolderConnectorService.toolIds.contains) &&
          !state.offConnectors.contains(FolderConnectorService.chatId)) {
        try {
          folders = [
            for (final folder
                in await ref.read(folderConnectorServiceProvider).list())
              if (folder.available) folder,
          ];
        } catch (_) {
          // The reply goes on without the folder tools.
        }
      }
      if (folders.isEmpty) {
        permittedTools.removeAll(FolderConnectorService.toolIds);
      }
      // Say so when what the message needs is switched off here. A question
      // the documents cover ("where is the valve?") does not need the tool.
      String? offTool;
      if (preset.allowTools &&
          (replyCitations.isEmpty || intent.forcedTool != null) &&
          !intent.chitChat &&
          !intent.tools.any(permittedTools.contains)) {
        for (final id in intent.tools) {
          if (!ToolCatalog.byId.containsKey(id)) continue;
          // The documents were searched for this message, tool or not.
          if (ragAttempted && id == 'local_rag_search') continue;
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
      final asked = strictOffline || !preset.allowTools
          ? null
          : ConnectorPreset.namedIn(lastUserText);
      emit(state.copyWith(
        offToolId: offTool,
        connectorHintId: asked == null ||
                mcpRegistry
                    .listServers()
                    .any((s) => s.id == asked.id || s.url == asked.url)
            ? null
            : asked.id,
      ));

      // Offer only what the message asks for. Web search, when the person
      // switched it on, joins any factual or current question. When enabled
      // SKILL.md skills exist, expose `load_skill` for progressive disclosure.
      // Connected MCP server tools are also available on non-chitchat turns
      // (always gated by ToolPermissionStore & Strict Offline).
      // On-device models are offered connectors, folders and skills only when
      // a recent message asks for them: a small model calls whatever it is
      // given.
      final recentAsks = request.messages
          .where((message) => message.role == 'user')
          .map((message) => message.content)
          .toList()
          .reversed
          .take(3)
          .toList();
      final hasEnabledSkills = allSkills.any(
        (skill) =>
            skill.isEnabled &&
            (!isLocalModel ||
                ToolSelector.isAskedFor(
                  recentAsks.join('\n'),
                  name: '${skill.id} ${skill.title}',
                  description: skill.description,
                )),
      );
      final mcpTools = [
        for (final server in mcpRegistry.listServers())
          for (final tool in server.cachedTools)
            if (permittedTools.contains(tool.registeredName))
              (
                id: tool.registeredName,
                server: server.name,
                tool: tool.toolName,
                readOnly: tool.readOnly,
              ),
      ];
      final askedMcpTools = isLocalModel
          ? {
              ...pinnedMcpToolIds,
              ...ToolSelector.forOnDevice(recentAsks, mcpTools),
            }
          : {for (final tool in mcpTools) tool.id};
      final askedFolders = !isLocalModel ||
          FolderConnectorService.isAskedFor(
            recentAsks.join('\n'),
            folders,
            documentsSearched: replyCitations.isNotEmpty,
          );
      // The Knowledge Base was searched for this message already. A second
      // search costs an on-device model a whole extra round.
      // The same goes for a message that names a folder: a small model picks
      // the wrong one of two searches.
      final namesFolder = isLocalModel &&
          permittedTools.contains('folder_search') &&
          folders.isNotEmpty &&
          FolderConnectorService.isAskedFor(
            recentAsks.take(1).join(),
            folders,
            documentsSearched: true,
          );
      final wanted = isLocalModel && (ragAttempted || namesFolder)
          ? intent.tools.difference(const {'local_rag_search'})
          : intent.tools;
      final allowedTools = <String>{
        for (final id in permittedTools)
          if (wanted.contains(id) ||
              (effectiveUseWebSearch &&
                  !intent.chitChat &&
                  ToolPermissionStore.webSearchToolIds.contains(id)) ||
              (queriesProjectChats && ProjectChats.toolIds.contains(id)) ||
              (id == 'load_skill' &&
                  hasEnabledSkills &&
                  !intent.chitChat &&
                  effectiveUseTools) ||
              ((askedMcpTools.contains(id) ||
                      (askedFolders &&
                          FolderConnectorService.toolIds.contains(id))) &&
                  !intent.chitChat &&
                  effectiveUseTools))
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
        emit(state.copyWith(
          lastToolTokensSaved: 0,
          lastSelectedToolTokens: null,
        ));
      }

      if (!live()) throw const GenerationCancelledError();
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
              enableMemoryExtraction: !isTemporary &&
                  storage.getSetting(
                        AppConstants.autoMemoryExtractionKey,
                        defaultValue: false,
                      ) ==
                      true,
              enableBackgroundCompaction: !isTemporary,
              isTemporary: isTemporary,
              allowedTools: allowedTools,
              // The tools for an on-device model are already chosen above.
              onDemandTools: onDemandTools && !isLocalModel,
              onDevice: isLocalModel,
              replyBudget: !isLocalModel
                  ? null
                  : preset.isLite
                      ? ReplyBudget.lite
                      : ReplyBudget.standard,
              pinnedTools: pinnedMcpToolIds,
              onToolSelection: (selection) {
                emit(state.copyWith(
                  lastToolTokensSaved: selection.tokensSaved,
                  lastSelectedToolTokens: selection.selectedToolTokens,
                ));
              },
              contextLength: isLocalModel
                  ? preset.effectiveContextLength(state.activeContextLength)
                  : null,
              performancePreset: preset,
              conversationId: isTemporary ? null : conversationId,
              projectMemory: !intent.chitChat ? activeProject?.memory : null,
              projectChats: projectChatContext,
              lorebookContext: lorebookContext,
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
              cancellationToken: cancellation,
              onMetrics: (metrics) {
                if (metrics.remoteUsage != null) {
                  replyRemoteUsage = metrics.remoteUsage;
                }
              },
              onCompactionEvent: (event) {
                if (!live() || !state.isGenerating) return;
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
                emit(state.copyWith(
                  isCompactingContext: event.isRunning,
                  lastCompactionNotice:
                      event.isRunning || event.status == CompactionStatus.failed
                          ? state.lastCompactionNotice
                          : event.notice,
                ));
              },
              toolPolicyResolver: (tool) =>
                  permissionStore.policyForTool(tool, mode: approvalMode),
              confirmTool: (tool, call) async {
                if (!live()) return false;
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
                emit(state.copyWith(
                  isModelLoading: false,
                  activeToolCalls: updated,
                ));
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
                if (!live()) return;
                if (event.call.name == 'web_search') {
                  emit(state.copyWith(
                    isSearchingWeb: event.type == GenerationToolEventType.call,
                  ));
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
                    writesTo: event.writesTo,
                  );
                  emit(state.copyWith(
                    isModelLoading: false,
                    activeToolCalls: [...state.activeToolCalls, record],
                  ));
                } else {
                  final res = event.result;
                  final isSuccess = res?.success == true;
                  toolSteps.add(ChatDiagnosticEntry.toolStep(
                    event.call.name,
                    success: isSuccess,
                    blocked: res?.blockedByPolicy == true,
                    durationMs: res?.durationMs,
                  ));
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
                  emit(state.copyWith(activeToolCalls: updated));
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
      final speed = SpeedEstimate();
      final startTime = DateTime.now();
      int? timeToFirstTokenMs;

      await for (final chunk in stream) {
        if (!live()) throw const GenerationCancelledError();
        final now = DateTime.now();
        if (timeToFirstTokenMs == null) {
          timeToFirstTokenMs = now.difference(startTime).inMilliseconds;
          recordedTtftMs = timeToFirstTokenMs;
          if (isLocalModel) {
            ref
                .read(modelManagerProvider.notifier)
                .markModelLoaded(selectedModel);
          }
          emit(state.copyWith(
            isModelLoading: false,
            isCompactingContext: false,
          ));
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

        // ~15 looks at the text a second: fluid to read, and it leaves the
        // CPU to the model. What arrives in between shows with the next one.
        if (lastUiUpdateTime != null &&
            now.difference(lastUiUpdateTime) <
                const Duration(milliseconds: 66)) {
          continue;
        }
        lastUiUpdateTime = now;

        final rawText = buffer.toString();
        final parseResult = parseThinking(rawText);
        final thinking = parseResult.thinking;
        final mainContent = parseResult.mainContent;

        if (streamSpeechLive &&
            !ttsNotifier.isVoiceModeActive &&
            mainContent.length > fedMainLength &&
            !_isUnclosedThinkingPrefix(rawText) &&
            !mainContent.startsWith('🔧 [TOOL_')) {
          final delta = mainContent.substring(fedMainLength);
          fedMainLength = mainContent.length;
          final completedSentences = speechSplitter.addChunk(delta);
          for (final sentence in completedSentences) {
            final cleaned = cleanTextForSpeech(sentence);
            if (cleaned.isEmpty) continue;
            if (!speechStreamStarted) {
              speechStreamStarted = true;
              unawaited(ttsNotifier.startStream(replySpeechId));
            }
            ttsNotifier.enqueueSentence(cleaned, replySpeechId);
          }
        }

        emit(state.copyWith(
          streamingContent: mainContent,
          streamingThinkingContent: thinking,
          lastTps: speed.tokensPerSecond(
            thinking,
            mainContent,
            now.difference(startTime) -
                Duration(milliseconds: timeToFirstTokenMs),
          ),
          lastTtftMs: timeToFirstTokenMs,
        ));

        if (replyStore != null &&
            conversationId != null &&
            (lastDiskSaveTime == null ||
                now.difference(lastDiskSaveTime) >=
                    const Duration(milliseconds: 450))) {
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

      // A stopped engine may also just end its stream.
      if (!live() || cancellation.isCancelled) {
        throw const GenerationCancelledError();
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
        emit(state.copyWith(
          streamingContent: finalMainContent,
          streamingThinkingContent: finalThinking,
          lastTps: finalTps,
          lastTtftMs: timeToFirstTokenMs ?? elapsed,
        ));
      }

      await _recordProviderContext(selectedModel);

      if (replacingMessage != null &&
          originalMessages != null &&
          finalMainContent.isEmpty &&
          finalThinking.isEmpty &&
          state.activeToolCalls.isEmpty) {
        if (speechStreamStarted) {
          unawaited(ttsNotifier?.stop());
        }
        emit(state.copyWith(
          messages: originalMessages,
          streamingContent: '',
          streamingThinkingContent: '',
          activeToolCalls: const [],
          lastTps: finalTps,
          lastTtftMs: timeToFirstTokenMs ?? elapsed,
        ));
      } else {
        final replyTimestamp = DateTime.now();
        final messageSpeechId = '${replyTimestamp.millisecondsSinceEpoch}';
        final assistantMessage = wrapAssistantMessage(
          ChatMessage(
            role: 'assistant',
            content: finalMainContent,
            timestamp: replyTimestamp,
            thinkingContent: finalThinking.isNotEmpty ? finalThinking : null,
            citations: !ragAttempted ? null : replyCitations,
            avatarSeed: activeAvatarSeed,
            toolCalls: state.activeToolCalls.isEmpty
                ? null
                : [for (final r in state.activeToolCalls) r.encode()],
            tokensPerSecond: finalTps > 0 ? finalTps : null,
            remoteUsage: replyRemoteUsage?.encode(),
            fallback: fallback?.encode(),
          ),
        );

        emit(state.copyWith(
          messages: [...state.messages, assistantMessage],
          streamingContent: '',
          streamingThinkingContent: '',
          activeToolCalls: const [],
          lastTps: finalTps,
          lastTtftMs: timeToFirstTokenMs ?? elapsed,
        ));

        if (shouldAutoSpeak &&
            !ttsNotifier.isVoiceModeActive &&
            finalMainContent.trim().isNotEmpty &&
            !finalMainContent.startsWith('🔧 [TOOL_')) {
          if (streamSpeechLive) {
            final trailing = <String>[];
            if (finalMainContent.length > fedMainLength) {
              trailing.addAll(
                speechSplitter
                    .addChunk(finalMainContent.substring(fedMainLength)),
              );
            }
            trailing.addAll(speechSplitter.flush());
            for (final sentence in trailing) {
              final cleaned = cleanTextForSpeech(sentence);
              if (cleaned.isEmpty) continue;
              if (!speechStreamStarted) {
                speechStreamStarted = true;
                unawaited(ttsNotifier.startStream(replySpeechId));
              }
              ttsNotifier.enqueueSentence(cleaned, replySpeechId);
            }
            if (speechStreamStarted) {
              ttsNotifier.retagActiveId(replySpeechId, messageSpeechId);
              ttsNotifier.finishStream(messageSpeechId);
            }
          } else {
            unawaited(ttsNotifier.speak(finalMainContent, messageSpeechId));
          }
        } else if (speechStreamStarted) {
          ttsNotifier?.finishStream(replySpeechId);
        }
      }
    } on GenerationCancelledError {
      if (speechStreamStarted) unawaited(ttsNotifier?.stop());
      diagnosticOutcome = live() && _thermalStopped
          ? ChatDiagnosticOutcome.thermalStop
          : ChatDiagnosticOutcome.cancelled;
      // Only a stop caused by heat says why: the person pressed Stop.
      if (live() && _thermalStopped) {
        keepUnfinished(
          note: '🌡️ $thermalStopMessage',
          notice: thermalStopMessage,
        );
      } else {
        keepUnfinished();
      }
    } on ReplyBudgetExceededError catch (e) {
      if (speechStreamStarted) ttsNotifier?.finishStream(replySpeechId);
      diagnosticOutcome = ChatDiagnosticOutcome.budgetStop;
      keepUnfinished(note: '⏱️ ${e.message}', notice: e.message);
    } on ContextExhaustedError catch (e) {
      if (speechStreamStarted) ttsNotifier?.finishStream(replySpeechId);
      diagnosticOutcome = ChatDiagnosticOutcome.error;
      diagnosticError = e;
      // Keep what was written and show the banner to raise the context.
      keepUnfinished(fallbackText: e.partialOutput);
      emit(state.copyWith(
        contextFullPrompt: true,
        contextFullReason: e.message,
      ));
    } on ContextWindowError catch (e) {
      if (speechStreamStarted) unawaited(ttsNotifier?.stop());
      diagnosticOutcome = ChatDiagnosticOutcome.error;
      diagnosticError = e;
      keepUnfinished();
      emit(state.copyWith(
        contextFullPrompt: true,
        contextFullReason: e.message,
      ));
    } on PairedHostUnreachableError catch (e) {
      if (speechStreamStarted) unawaited(ttsNotifier?.stop());
      diagnosticOutcome = ChatDiagnosticOutcome.error;
      diagnosticError = e;
      retryOn = await _fallbackFor(e, selectedModel, baseMessages);
      if (!live() || cancellation.isCancelled) {
        retryOn = null;
        keepUnfinished();
      } else if (retryOn == null) {
        final reason = friendlyInferenceError(e);
        keepUnfinished(note: '⚠️ $reason', notice: reason);
      }
    } catch (e) {
      if (speechStreamStarted) unawaited(ttsNotifier?.stop());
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
                selectedModel,
              );
          final installed = await factory.localRouter().listModels();
          fitAlert = const DeviceModelFitService().fromRuntimeError(
            profile: profile,
            modelName: selectedModel,
            modelId: location?.id ?? selectedModel,
            modelBytes: location?.totalBytes,
            error: e,
            installedModels: installed,
            liteMode: preset.isLite,
          );
        } catch (_) {
          // Best-effort hardware recommendation popup.
        }
      }
      final reason = friendlyInferenceError(e);
      keepUnfinished(
        note: '⚠️ $reason',
        notice: fitAlert == null ? reason : null,
        fitAlert: fitAlert,
      );
    } finally {
      replyDone.complete();
      unawaited(replyLease?.release());
      // With a retry the reply goes on, so the chat stays busy.
      if (live() && retryOn == null) {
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
        _activeRegenContext = null;
        if (isLocalModel &&
            ref.read(storageServiceProvider).getSetting(
                      AppConstants.ragConnectionsEnabledKey,
                      defaultValue: false,
                    ) ==
                true) {
          ref.read(ragServiceProvider).resumeConnectionsAfterReply();
        }
        if (replyStore != null) {
          unawaited(replyStore.clear());
        }
        _thermalWatcher?.stop();
        _thermalWatcher = null;
        if (!isTemporary) {
          _saveSession();
        }
      }
      if (!isTemporary && conversationId != null) {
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
            toolSteps: toolSteps,
            thermalState: lastThermalState,
          ),
        );
      }
    }
    if (retryOn case final retry?) {
      await _generateAssistantResponse(
        baseMessages,
        userInput: userInput,
        replacingMessage: replacingMessage,
        originalMessages: originalMessages,
        autoSpeak: autoSpeak,
        fallback: retry.note,
        fallbackModelId: retry.modelId,
      );
    }
  }

  /// The on-device model that takes over for a paired computer, or null when
  /// the person chose none, deleted it, or it cannot read an attached picture.
  Future<({String modelId, ReplyFallback note})?> _fallbackFor(
    PairedHostUnreachableError error,
    String selectedModel,
    List<ChatMessage> messages,
  ) async {
    final remote = RemoteProviderConfig.decodeSelection(selectedModel);
    if (remote == null) return null;
    try {
      final config = await ref
          .read(remoteProviderRegistryProvider)
          .find(remote.providerId);
      final modelId = config?.fallbackModelId;
      if (modelId == null) return null;
      final model = ref.read(modelManagerProvider).models[modelId];
      if (model == null || model.status != DownloadStatus.downloaded) {
        return null;
      }
      final readsPictures =
          ref.read(performancePresetProvider).loadVisionProjector &&
              model.manifest?.supportsVision == true;
      if (!readsPictures &&
          messages.any((message) => message.images?.isNotEmpty ?? false)) {
        return null;
      }
      return (
        modelId: modelId,
        note: ReplyFallback(computer: error.hostName, model: model.name),
      );
    } catch (_) {
      return null; // The error itself is what the person needs to see.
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
    List<String> toolSteps = const [],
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

      final chatTemplateId = backend == 'llama.cpp'
          ? ChatTemplatePreset.readForModel(
              ref.read(storageServiceProvider),
              selectedModel,
            ).id
          : null;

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
        toolSteps: toolSteps,
        thermalState: effectiveThermal,
        chatTemplate: chatTemplateId,
      );
      await store.record(entry);
      await ReplyRunLog.record(
        chatId: conversationId,
        entry: entry,
        error: outcome == ChatDiagnosticOutcome.error ? error : null,
      );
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
    _stopSpeechQuietly();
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

  /// Saves [snapshot], or the open chat when left out.
  Future<void> _saveSession([ChatState? snapshot]) async {
    final chat = snapshot ?? state;
    if (chat.isTemporary || chat.isUnsent) return;

    final storage = ref.read(storageServiceProvider);
    final id = chat.currentSessionId ?? const Uuid().v4();

    String? existingTitle;
    if (chat.currentSessionId != null) {
      final saved = storage.getChatSession(id)?.title.trim() ?? '';
      // 'New chat' is a placeholder until the person has typed something.
      if (saved.isNotEmpty && saved != 'New chat') existingTitle = saved;
    }

    String title = existingTitle ?? 'New chat';
    if (existingTitle == null) {
      final userMsg = chat.messages.firstWhere(
        (m) => m.role == 'user',
        orElse: () =>
            ChatMessage(role: 'user', content: '', timestamp: DateTime.now()),
      );
      if (userMsg.content.isNotEmpty) {
        title = userMsg.content.split('\n').first;
        if (title.length > 30) title = '${title.substring(0, 30)}...';
      }
    }

    final sampler = chat.samplerOverrides;
    final session = ChatSession(
      id: id,
      title: title,
      model: chat.selectedModel,
      messages: chat.messages,
      createdAt: DateTime.now(),
      systemPrompt: chat.systemPrompt,
      systemPromptId: chat.systemPromptId,
      temperature: sampler.temperature,
      topP: sampler.topP,
      topK: sampler.topK,
      minP: sampler.minP,
      repeatPenalty: sampler.repeatPenalty,
      presencePenalty: sampler.presencePenalty,
      frequencyPenalty: sampler.frequencyPenalty,
      seed: sampler.seed,
      maxTokens: sampler.maxTokens,
      lorebookOverrides: chat.lorebookOverrides.isEmpty
          ? null
          : Map<String, bool>.from(chat.lorebookOverrides),
      useRag: chat.useRag,
      useTools: chat.useTools,
      projectId: chat.currentProjectId,
    );

    await storage.saveChatSession(session);

    if (snapshot == null && state.currentSessionId == null) {
      state = state.copyWith(currentSessionId: id);
    }
  }
}

final chatProvider = NotifierProvider<ChatNotifier, ChatState>(
  ChatNotifier.new,
);
