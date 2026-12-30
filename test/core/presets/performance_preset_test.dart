import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:llamadart/llamadart.dart'
    show ComputeDevice, KvCacheType, LlamaEngine;
import 'package:path/path.dart' as p;
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/presets/performance_preset.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_persona.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/chat/domain/models/skill.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/chat_provider.dart';
import 'package:pocketllm_lite/features/model_browser/providers/model_store_provider.dart';
import 'package:pocketllm_lite/features/onboarding/onboarding_screen.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/features/settings/settings_screen.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/models/local_model.dart';
import 'package:pocketllm_lite/models/model_manifest.dart';
import 'package:pocketllm_lite/providers/model_manager_provider.dart';
import 'package:pocketllm_lite/services/device_model_fit_service.dart';
import 'package:pocketllm_lite/services/device_spec_service.dart';
import 'package:pocketllm_lite/services/error_log_service.dart';
import 'package:pocketllm_lite/services/gguf_starter_catalog.dart';
import 'package:pocketllm_lite/services/generation_pipeline.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/inference_service_factory.dart';
import 'package:pocketllm_lite/services/llama_cpp_inference_service.dart';
import 'package:pocketllm_lite/services/ollama_service.dart';
import 'package:pocketllm_lite/features/rag/domain/rag_models.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';
import 'package:pocketllm_lite/services/rag_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/thermal_guard.dart';
import 'package:pocketllm_lite/services/tool_calling_service.dart';

class _MemoryStorage extends StorageService {
  final Map<String, dynamic> values = <String, dynamic>{};
  final List<ChatSession> savedSessions = <ChatSession>[];

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      values.containsKey(key) ? values[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    values[key] = value;
  }

  @override
  Future<void> deleteSetting(String key) async {
    values.remove(key);
  }

  @override
  List<Skill> getSkills() => const [];

  @override
  List<ChatPersona> getPersonas() => const [];

  @override
  List<ChatSession> getChatSessions() => savedSessions;

  @override
  ChatSession? getChatSession(String id) =>
      savedSessions.where((s) => s.id == id).firstOrNull;

  @override
  Future<void> saveChatSession(ChatSession session, {bool log = true}) async {
    savedSessions.removeWhere((s) => s.id == session.id);
    savedSessions.add(session);
  }
}

class _FakeInference implements InferenceService {
  ChatRequest? received;
  int streamCalls = 0;

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    streamCalls++;
    received = request;
    yield const ChatToken(text: 'ok');
  }

  @override
  Future<InferenceMetrics> getMetrics() async =>
      const InferenceMetrics(completionTokens: 1);

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<LLMModel>> listModels() async => const [];

  @override
  Future<void> loadModel(String modelId,
      {ProgressCallback? onProgress}) async {}

  @override
  Future<void> unloadModel(String modelId) async {}

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [1, 0];
}

class _FakeEngine extends Fake implements LlamaEngine {
  bool disposed = false;

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

class _StaticDeviceSpecService extends DeviceSpecService {
  final DeviceHardwareProfile profile;

  _StaticDeviceSpecService(this.profile);

  @override
  Future<DeviceHardwareProfile> getHardwareProfile(
          {bool refresh = false}) async =>
      profile;
}

class _CabinDocuments extends Fake implements RAGService {
  @override
  Future<RetrievedDocumentContext> retrieveContext(
    String query, {
    int topK = 3,
    String? projectId,
    Set<String>? filterDocIds,
    String? chatModelId,
    RagSearchOptions? optionsOverride,
    RagSourceFilter? sourceFilterOverride,
    String? currentChatId,
  }) async =>
      RetrievedDocumentContext([
        DocumentSearchResult(
          const DocumentChunk(
            id: 'c1',
            documentId: 'd1',
            content: 'The main water valve is under the sink.',
            index: 0,
            metadata: {'filename': 'cabin.md', 'section': 1},
          ),
          0.9,
        ),
      ]);
}

class _NoMatchingDocuments extends Fake implements RAGService {
  @override
  Future<RetrievedDocumentContext> retrieveContext(
    String query, {
    int topK = 3,
    String? projectId,
    Set<String>? filterDocIds,
    String? chatModelId,
    RagSearchOptions? optionsOverride,
    RagSourceFilter? sourceFilterOverride,
    String? currentChatId,
  }) async =>
      const RetrievedDocumentContext([]);
}

class _RecordingLocalService implements InferenceService {
  int loadCalls = 0;
  int streamCalls = 0;

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    streamCalls++;
    yield const ChatToken(text: 'warm reply');
  }

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [];

  @override
  Future<InferenceMetrics> getMetrics() async => const InferenceMetrics();

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<LLMModel>> listModels() async => const [];

  @override
  Future<void> loadModel(String modelId, {ProgressCallback? onProgress}) async {
    loadCalls++;
  }

  @override
  Future<void> unloadModel(String modelId) async {}
}

class _TestInferenceFactory extends InferenceServiceFactory {
  final _RecordingLocalService recordingLocal;
  final LlamaCppInferenceService testLlama;

  _TestInferenceFactory({
    required this.recordingLocal,
    required this.testLlama,
  }) : super(
          ollamaService: OllamaService(baseUrl: 'http://127.0.0.1:11434'),
          errorLogService: ErrorLogService(),
        );

  @override
  LlamaCppInferenceService llamaCpp() => testLlama;

  @override
  InferenceService local() => recordingLocal;

  @override
  Future<InferenceService> chooseForModel(String modelId) async =>
      recordingLocal;
}

class _SeededModelManager extends ModelManagerNotifier {
  final Map<String, LocalModel> initialModels;

  _SeededModelManager(this.initialModels);

  @override
  ModelManagerState build() => ModelManagerState(models: initialModels);

  @override
  Future<void> scanLocalModels() async {}
}

/// A phone that can only load 2K, whatever it is asked for.
class _CappedLlama extends LlamaCppInferenceService {
  @override
  int get contextSize => 2048;

  @override
  Future<void> reloadWithRuntimeConfig({
    String? modelId,
    int? contextSize,
    KvCacheType? cacheTypeK,
    KvCacheType? cacheTypeV,
    ComputeDevice? computeDevice,
    bool clearLearnedLimit = true,
    ProgressCallback? onProgress,
  }) async {}
}

DeviceHardwareProfile _profile({
  double? totalRamGB = 4.0,
  String? thermalState,
}) {
  return DeviceHardwareProfile(
    totalRamGB: totalRamGB,
    availableRamGB: totalRamGB == null ? null : totalRamGB / 2,
    cpuArchitecture: 'arm64-v8a',
    cpuCores: 8,
    hasGpuAcceleration: null,
    availableStorageGB: 24,
    thermalState: thermalState,
  );
}

void main() {
  group('PerformancePreset values & serialization', () {
    test('exposes exact Lite and Standard preset values in one place', () {
      expect(PerformancePreset.lite.contextLength, 2048);
      expect(PerformancePreset.lite.maxOutputTokens, 512);
      expect(PerformancePreset.lite.allowTools, isFalse);
      expect(PerformancePreset.lite.loadVisionProjector, isFalse);
      expect(PerformancePreset.lite.ragTopK, 3);
      expect(PerformancePreset.lite.blocksHotStart, isTrue);

      expect(PerformancePreset.standard.contextLength, isNull);
      expect(PerformancePreset.standard.maxOutputTokens, isNull);
      expect(PerformancePreset.standard.allowTools, isTrue);
      expect(PerformancePreset.standard.loadVisionProjector, isTrue);
      expect(PerformancePreset.standard.ragTopK, 4);
      expect(PerformancePreset.standard.blocksHotStart, isFalse);
    });

    test('round-trips storage value safely', () {
      expect(PerformancePreset.fromStorage('lite'), PerformancePreset.lite);
      expect(PerformancePreset.fromStorage('standard'),
          PerformancePreset.standard);
      expect(PerformancePreset.fromStorage(null), PerformancePreset.standard);
      expect(
          PerformancePreset.fromStorage('unknown'), PerformancePreset.standard);
    });
  });

  group('Starter catalog liteEligible flag & model pick', () {
    test('marks exactly the four <=1B text-only Q4 models as liteEligible', () {
      final eligibleIds = ggufLiteStarterCatalog().map((m) => m.id).toList();
      expect(
        eligibleIds,
        equals([
          'smollm2-360m-instruct-q4_k_m',
          'qwen3-0.6b-q4_k_m',
          'gemma-3-1b-it-q4_k_m',
          'llama-3.2-1b-instruct-q4_k_m',
        ]),
      );

      for (final model in ggufLiteStarterCatalog()) {
        expect(model.companion, isNull,
            reason: 'vision models must never be Lite-eligible');
        expect(model.liteEligible, isTrue);
      }

      final visionIds =
          ggufStarterCatalog.where((m) => m.companion != null).map((m) => m.id);
      expect(
          visionIds,
          containsAll(
              ['smolvlm-500m-instruct-q8_0', 'minicpm-v-4_7-1b-q4_k_m']));
      for (final m in ggufStarterCatalog.where((m) => m.companion != null)) {
        expect(m.liteEligible, isFalse);
      }
    });

    test('offers smallest eligible model when none installed', () {
      expect(
        smallestLiteStarterModel().id,
        'smollm2-360m-instruct-q4_k_m',
      );
      expect(
        suggestedLiteModelWhenNoneInstalled(
          preset: PerformancePreset.lite,
          installedModelIds: const [],
        )?.id,
        'smollm2-360m-instruct-q4_k_m',
      );
      expect(
        suggestedLiteModelWhenNoneInstalled(
          preset: PerformancePreset.lite,
          installedModelIds: const ['smolvlm-500m-instruct-q8_0'],
        ),
        isNull,
        reason: 'an already installed vision model still works as text only',
      );
      expect(
        suggestedLiteModelWhenNoneInstalled(
          preset: PerformancePreset.standard,
          installedModelIds: const [],
        ),
        isNull,
      );
    });

    test('modelStoreCatalogProvider hides vision and >1B models in Lite mode',
        () async {
      final storage = _MemoryStorage()
        ..values[AppConstants.performancePresetKey] = 'lite';
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container.dispose);

      final liteModels = await container.read(modelStoreCatalogProvider.future);
      expect(
        liteModels.map((m) => m.id).toList(),
        equals([
          'smollm2-360m-instruct-q4_k_m',
          'qwen3-0.6b-q4_k_m',
          'gemma-3-1b-it-q4_k_m',
          'llama-3.2-1b-instruct-q4_k_m',
          'bge-small-en-v1.5-q8_0',
          'nomic-embed-text-v1.5.q8_0',
          'embeddinggemma-300m-q8_0',
          'whisper-tiny-en',
        ]),
      );
      expect(liteModels.every((m) => m.liteEligible), isTrue);
      expect(liteModels.any((m) => m.hasCompanion), isFalse);

      // Turning Lite off restores full catalog including vision entries.
      await container
          .read(performancePresetProvider.notifier)
          .setPreset(PerformancePreset.standard);
      final standardModels =
          await container.read(modelStoreCatalogProvider.future);
      expect(
        standardModels.map((m) => m.id),
        contains('smolvlm-500m-instruct-q8_0'),
      );
      expect(
        standardModels.map((m) => m.id),
        contains('minicpm-v-4_7-1b-q4_k_m'),
      );
    });

    test('DeviceModelFitService respects liteMode filter', () {
      final suggestions = const DeviceModelFitService().suggestModelsForDevice(
        profile: _profile(totalRamGB: 4.0),
        liteMode: true,
      );
      expect(suggestions, isNotEmpty);
      final eligibleIds = ggufLiteStarterCatalog().map((m) => m.id).toSet();
      for (final suggestion in suggestions) {
        expect(eligibleIds, contains(suggestion.id));
      }
    });
  });

  group('GenerationPipeline preset overrides', () {
    test(
        'applies Lite caps (ctx 2048, maxTokens 512, tools off) while keeping sampling values',
        () async {
      final backend = _FakeInference();
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        toolService: ToolCallingService(),
      );
      final longHistory = <ChatRequestMessage>[
        for (var i = 0; i < 30; i++)
          ChatRequestMessage(
            role: i.isEven ? 'user' : 'assistant',
            content: 'Message $i ${'word ' * 60}',
          ),
        const ChatRequestMessage(role: 'user', content: 'Final question'),
      ];
      final request = ChatRequest(
        modelId: 'qwen3-0.6b-q4_k_m',
        messages: longHistory,
        temperature: 1.15,
        topP: 0.77,
        topK: 23,
        maxTokens: 2048,
        requireToolCall: true,
      );

      final litePrepared = await pipeline.prepare(
        request,
        options: const GenerationOptions(
          enableTools: true,
          allowedTools: {'calculator'},
          contextLength: 8192,
          performancePreset: PerformancePreset.lite,
        ),
      );

      expect(litePrepared.request.maxTokens, lessThanOrEqualTo(512));
      expect(litePrepared.request.tools, isEmpty);
      expect(litePrepared.request.requireToolCall, isFalse);
      // Session sampling settings are never overwritten.
      expect(litePrepared.request.temperature, 1.15);
      expect(litePrepared.request.topP, 0.77);
      expect(litePrepared.request.topK, 23);
      // 2048 context budget compacts/drops far more messages than 8192.
      final standardPrepared = await pipeline.prepare(
        request,
        options: const GenerationOptions(
          enableTools: true,
          allowedTools: {'calculator'},
          contextLength: 8192,
          performancePreset: PerformancePreset.standard,
        ),
      );
      expect(
        litePrepared.request.messages.length,
        lessThan(standardPrepared.request.messages.length),
      );
      expect(standardPrepared.request.maxTokens, greaterThan(512));
      expect(standardPrepared.request.tools, isNotEmpty);
      expect(standardPrepared.request.requireToolCall, isTrue);
    });
  });

  group('LlamaCppInferenceService Lite model load overrides', () {
    late Directory root;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('llama_lite_test_');
    });

    tearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });

    File writeGguf(String relative, {int extraBytes = 32}) {
      final file = File(p.join(root.path, relative))
        ..createSync(recursive: true)
        ..writeAsBytesSync(
            [...'GGUF'.codeUnits, ...List.filled(extraBytes, 1)]);
      return file;
    }

    test(
        'skips mmproj and loads with n_ctx=2048 in Lite, restores full config when off',
        () async {
      writeGguf('smolvlm/model-Q8_0.gguf', extraBytes: 400);
      writeGguf('smolvlm/mmproj-model-Q8_0.gguf', extraBytes: 100);

      final loadCalls = <({int ctx, String? projector})>[];
      final service = LlamaCppInferenceService(
        modelsDirectory: () async => root,
        contextSize: 8192,
        performancePreset: PerformancePreset.lite,
        loader: (path, ctx, projector) async {
          loadCalls.add((ctx: ctx, projector: projector));
          return _FakeEngine();
        },
      );

      // Installed vision model is still listed in Lite mode, as text-only.
      final liteListed = await service.listModels();
      expect(liteListed.single.id, 'smolvlm');
      expect(liteListed.single.supportsVision, isFalse);

      // Load in Lite mode: n_ctx=2048, mmproj skipped, configuredContextSize untouched.
      await service.loadModel('smolvlm');
      expect(loadCalls, hasLength(1));
      expect(loadCalls.first.ctx, 2048);
      expect(loadCalls.first.projector, isNull);
      expect(service.visionReady, isFalse);
      expect(service.contextSize, 2048);
      expect(service.configuredContextSize, 8192);

      // Turn Lite off -> full context (8192) and mmproj restored on next load.
      service.setPerformancePreset(PerformancePreset.standard);
      expect(service.contextSize, 8192);
      final standardListed = await service.listModels();
      expect(standardListed.single.supportsVision, isTrue);

      await service.loadModel('smolvlm');
      expect(loadCalls, hasLength(2));
      expect(loadCalls.last.ctx, 8192);
      expect(loadCalls.last.projector, isNotNull);
      expect(service.visionReady, isTrue);
    });
  });

  group('Thermal pre-flight cap', () {
    test('Lite blocks hot starts, allows moderate/cool; Standard unchanged',
        () async {
      for (final hot in ['severe', 'critical', 'emergency', 'shutdown']) {
        final liteRes = await evaluateThermalPreFlight(
          preset: PerformancePreset.lite,
          readThermalState: () async => hot,
        );
        expect(liteRes.blocked, isTrue, reason: 'Lite must block $hot');
        expect(liteRes.message, thermalStopMessage);

        final stdRes = await evaluateThermalPreFlight(
          preset: PerformancePreset.standard,
          readThermalState: () async => hot,
        );
        expect(stdRes.blocked, isFalse, reason: 'Standard must stay unchanged');
      }

      for (final allowed in [null, 'none', 'light', 'moderate']) {
        final liteRes = await evaluateThermalPreFlight(
          preset: PerformancePreset.lite,
          readThermalState: () async => allowed,
        );
        expect(liteRes.blocked, isFalse, reason: 'Lite must allow $allowed');
      }
    });

    test('ModelManagerNotifier blocks hot model load in Lite, allows Standard',
        () async {
      const modelId = 'qwen3-0.6b-q4_k_m';
      final localModel = LocalModel(
        id: modelId,
        name: 'Qwen3 0.6B',
        downloadUrl: '',
        fileSizeInBytes: 396705472,
        localPath: '/models/$modelId/model.gguf',
        status: DownloadStatus.downloaded,
        manifest: ModelManifest(
          id: modelId,
          displayName: 'Qwen3 0.6B',
          source: 'local',
          fileSizeBytes: 396705472,
          status: ModelSupportStatus.tested,
          lastVerified: DateTime.utc(2026, 12, 14),
        ),
      );
      final storage = _MemoryStorage()
        ..values[AppConstants.performancePresetKey] = 'lite';
      final recorder = _RecordingLocalService();
      final factory = _TestInferenceFactory(
        recordingLocal: recorder,
        testLlama: LlamaCppInferenceService(),
      );
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          deviceSpecServiceProvider.overrideWithValue(
            _StaticDeviceSpecService(_profile(thermalState: 'severe')),
          ),
          inferenceServiceFactoryProvider.overrideWithValue(factory),
          modelManagerProvider.overrideWith(
            () => _SeededModelManager({modelId: localModel}),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Lite + hot -> blocked without loading.
      final liteLoaded =
          await container.read(modelManagerProvider.notifier).loadModelToRAM(
                modelId,
              );
      expect(liteLoaded, isFalse);
      expect(recorder.loadCalls, 0);
      expect(container.read(modelManagerProvider).error, thermalStopMessage);

      // Standard + hot -> unchanged, loads normally.
      await container
          .read(performancePresetProvider.notifier)
          .setPreset(PerformancePreset.standard);
      final stdLoaded =
          await container.read(modelManagerProvider.notifier).loadModelToRAM(
                modelId,
              );
      expect(stdLoaded, isTrue);
      expect(recorder.loadCalls, 1);
    });

    test('a smaller window than asked for is the one kept', () async {
      const modelId = 'qwen3-0.6b-q4_k_m';
      final storage = _MemoryStorage();
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          inferenceServiceFactoryProvider.overrideWithValue(
            _TestInferenceFactory(
              recordingLocal: _RecordingLocalService(),
              testLlama: _CappedLlama(),
            ),
          ),
          modelManagerProvider.overrideWith(
            () => _SeededModelManager({
              modelId: LocalModel(
                id: modelId,
                name: 'Qwen3 0.6B',
                downloadUrl: '',
                fileSizeInBytes: 396705472,
                localPath: '/models/$modelId/model.gguf',
                status: DownloadStatus.downloaded,
              ),
            }),
          ),
        ],
      );
      addTearDown(container.dispose);

      final loaded =
          await container.read(chatProvider.notifier).raiseContextAndReload(
                modelId: modelId,
                newContextLength: 16384,
                kvCacheType: KvCacheType.f16,
              );

      expect(loaded, 2048);
      expect(container.read(chatProvider).activeContextLength, 2048);
      expect(storage.values[AppConstants.localContextLengthKey], 2048);
    });

    test(
        'ChatNotifier blocks hot start in Lite without calling pipeline, allows moderate',
        () async {
      const modelId = 'qwen3-0.6b-q4_k_m';
      final localModel = LocalModel(
        id: modelId,
        name: 'Qwen3 0.6B',
        downloadUrl: '',
        fileSizeInBytes: 396705472,
        localPath: '/models/$modelId/model.gguf',
        status: DownloadStatus.downloaded,
      );
      final storage = _MemoryStorage()
        ..values[AppConstants.performancePresetKey] = 'lite';
      final recorder = _RecordingLocalService();
      final factory = _TestInferenceFactory(
        recordingLocal: recorder,
        testLlama: LlamaCppInferenceService(),
      );

      final hotContainer = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          deviceSpecServiceProvider.overrideWithValue(
            _StaticDeviceSpecService(_profile(thermalState: 'severe')),
          ),
          inferenceServiceFactoryProvider.overrideWithValue(factory),
          modelManagerProvider.overrideWith(
            () => _SeededModelManager({modelId: localModel}),
          ),
          generationPipelineProvider.overrideWithValue(
            GenerationPipeline(resolveInference: (_) async => recorder),
          ),
        ],
      );
      addTearDown(hotContainer.dispose);

      hotContainer.read(chatProvider.notifier).setModel(modelId);
      await hotContainer.read(chatProvider.notifier).sendMessage('Hello');

      expect(recorder.loadCalls, 0);
      expect(recorder.streamCalls, 0);
      final messages = hotContainer.read(chatProvider).messages;
      expect(messages.last.role, 'assistant');
      expect(messages.last.content, contains(thermalStopMessage));

      // Moderate (warm) runs uninterrupted in Lite mode.
      final warmContainer = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          deviceSpecServiceProvider.overrideWithValue(
            _StaticDeviceSpecService(_profile(thermalState: 'moderate')),
          ),
          inferenceServiceFactoryProvider.overrideWithValue(factory),
          modelManagerProvider.overrideWith(
            () => _SeededModelManager({modelId: localModel}),
          ),
          generationPipelineProvider.overrideWithValue(
            GenerationPipeline(resolveInference: (_) async => recorder),
          ),
        ],
      );
      addTearDown(warmContainer.dispose);

      warmContainer.read(chatProvider.notifier).setModel(modelId);
      await warmContainer.read(chatProvider.notifier).sendMessage('Hello warm');

      expect(recorder.streamCalls, 1);
      expect(
          warmContainer.read(chatProvider).messages.last.content, 'warm reply');
    });

    test('a switched-off tool is offered, then turned on by the person',
        () async {
      const modelId = 'qwen3-0.6b-q4_k_m';
      final storage = _MemoryStorage();
      final recorder = _RecordingLocalService();
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          deviceSpecServiceProvider.overrideWithValue(
            _StaticDeviceSpecService(_profile(thermalState: 'none')),
          ),
          inferenceServiceFactoryProvider.overrideWithValue(
            _TestInferenceFactory(
              recordingLocal: recorder,
              testLlama: LlamaCppInferenceService(),
            ),
          ),
          modelManagerProvider.overrideWith(
            () => _SeededModelManager({
              modelId: LocalModel(
                id: modelId,
                name: 'Qwen3 0.6B',
                downloadUrl: '',
                fileSizeInBytes: 396705472,
                localPath: '/models/$modelId/model.gguf',
                status: DownloadStatus.downloaded,
              ),
            }),
          ),
          generationPipelineProvider.overrideWithValue(
            GenerationPipeline(resolveInference: (_) async => recorder),
          ),
        ],
      );
      addTearDown(container.dispose);
      final chat = container.read(chatProvider.notifier)..setModel(modelId);
      if (container.read(chatProvider).useTools) chat.toggleTools();

      await chat.sendMessage('Set a timer for 5 minutes');
      expect(container.read(chatProvider).offToolId, 'set_timer');

      await chat.turnOnOffTool();
      expect(container.read(chatProvider).useTools, isTrue);
      expect(container.read(chatProvider).offToolId, isNull);
    });

    test('no tool is offered when the documents cover the question', () async {
      const modelId = 'qwen3-0.6b-q4_k_m';
      final storage = _MemoryStorage();
      final recorder = _RecordingLocalService();
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          ragServiceProvider.overrideWithValue(_CabinDocuments()),
          deviceSpecServiceProvider.overrideWithValue(
            _StaticDeviceSpecService(_profile(thermalState: 'none')),
          ),
          inferenceServiceFactoryProvider.overrideWithValue(
            _TestInferenceFactory(
              recordingLocal: recorder,
              testLlama: LlamaCppInferenceService(),
            ),
          ),
          modelManagerProvider.overrideWith(
            () => _SeededModelManager({
              modelId: LocalModel(
                id: modelId,
                name: 'Qwen3 0.6B',
                downloadUrl: '',
                fileSizeInBytes: 396705472,
                localPath: '/models/$modelId/model.gguf',
                status: DownloadStatus.downloaded,
              ),
            }),
          ),
          generationPipelineProvider.overrideWithValue(
            GenerationPipeline(resolveInference: (_) async => recorder),
          ),
        ],
      );
      addTearDown(container.dispose);
      final chat = container.read(chatProvider.notifier)..setModel(modelId);
      if (container.read(chatProvider).useTools) chat.toggleTools();

      await chat.sendMessage('Where is the main water valve?');
      expect(container.read(chatProvider).offToolId, 'search_maps');

      chat.toggleRag();
      await chat.sendMessage('Where is the main water valve?');
      expect(container.read(chatProvider).offToolId, isNull);

      await chat.sendMessage('Set a timer for 5 minutes');
      expect(container.read(chatProvider).offToolId, 'set_timer');
    });

    test('documents that are on are never reported as off', () async {
      const modelId = 'qwen3-0.6b-q4_k_m';
      final recorder = _RecordingLocalService();
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(_MemoryStorage()),
          ragServiceProvider.overrideWithValue(_NoMatchingDocuments()),
          deviceSpecServiceProvider.overrideWithValue(
            _StaticDeviceSpecService(_profile(thermalState: 'none')),
          ),
          inferenceServiceFactoryProvider.overrideWithValue(
            _TestInferenceFactory(
              recordingLocal: recorder,
              testLlama: LlamaCppInferenceService(),
            ),
          ),
          modelManagerProvider.overrideWith(
            () => _SeededModelManager({
              modelId: LocalModel(
                id: modelId,
                name: 'Qwen3 0.6B',
                downloadUrl: '',
                fileSizeInBytes: 396705472,
                localPath: '/models/$modelId/model.gguf',
                status: DownloadStatus.downloaded,
              ),
            }),
          ),
          generationPipelineProvider.overrideWithValue(
            GenerationPipeline(resolveInference: (_) async => recorder),
          ),
        ],
      );
      addTearDown(container.dispose);
      final chat = container.read(chatProvider.notifier)..setModel(modelId);
      if (container.read(chatProvider).useTools) chat.toggleTools();

      await chat.sendMessage('What does page 2 of my document say?');
      expect(container.read(chatProvider).offToolId, 'local_rag_search');

      chat.toggleRag();
      await chat.sendMessage('What does page 2 of my document say?');
      expect(container.read(chatProvider).offToolId, isNull);
    });
  });

  group('One-time < 6 GB RAM Lite suggestion', () {
    test('shouldSuggestLitePreset gates on < 6 GB RAM and dismissed flag', () {
      expect(
        shouldSuggestLitePreset(
          profile: _profile(totalRamGB: 4.0),
          dismissed: false,
        ),
        isTrue,
      );
      expect(
        shouldSuggestLitePreset(
          profile: _profile(totalRamGB: 5.9),
          dismissed: false,
        ),
        isTrue,
      );
      expect(
        shouldSuggestLitePreset(
          profile: _profile(totalRamGB: 6.0),
          dismissed: false,
        ),
        isFalse,
      );
      expect(
        shouldSuggestLitePreset(
          profile: _profile(totalRamGB: 8.0),
          dismissed: false,
        ),
        isFalse,
      );
      expect(
        shouldSuggestLitePreset(
          profile: _profile(totalRamGB: null),
          dismissed: false,
        ),
        isFalse,
      );
      expect(
        shouldSuggestLitePreset(
          profile: _profile(totalRamGB: 4.0),
          dismissed: true,
        ),
        isFalse,
      );
      expect(
        shouldSuggestLitePreset(
          profile: _profile(totalRamGB: 4.0),
          dismissed: false,
          currentPreset: PerformancePreset.lite,
        ),
        isFalse,
      );
    });

    Future<void> pumpOnboardingWithProfile(
      WidgetTester tester, {
      required _MemoryStorage storage,
      required DeviceHardwareProfile profile,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            deviceHardwareProfileProvider.overrideWith((ref) async => profile),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(404, 840),
              disableAnimations: true,
            ),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const OnboardingScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows once for < 6 GB RAM and stays dismissed on re-entry',
        (tester) async {
      final storage = _MemoryStorage();
      await pumpOnboardingWithProfile(
        tester,
        storage: storage,
        profile: _profile(totalRamGB: 4.0),
      );

      expect(find.byKey(const ValueKey('onboarding_lite_suggestion')),
          findsOneWidget);
      expect(find.text('Try Lite mode'), findsOneWidget);

      await tester.tap(find.byTooltip('Not now'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('onboarding_lite_suggestion')),
          findsNothing);
      expect(storage.values[AppConstants.liteSuggestionDismissedKey], isTrue);
      expect(storage.values[AppConstants.performancePresetKey], isNull);

      // Re-entering onboarding with the same storage never suggests again.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await pumpOnboardingWithProfile(
        tester,
        storage: storage,
        profile: _profile(totalRamGB: 4.0),
      );
      expect(find.byKey(const ValueKey('onboarding_lite_suggestion')),
          findsNothing);
    });

    testWidgets('does not suggest on >= 6 GB RAM devices', (tester) async {
      final storage = _MemoryStorage();
      await pumpOnboardingWithProfile(
        tester,
        storage: storage,
        profile: _profile(totalRamGB: 8.0),
      );
      expect(find.byKey(const ValueKey('onboarding_lite_suggestion')),
          findsNothing);
    });

    testWidgets('tapping Turn on enables Lite mode and stores dismissed flag',
        (tester) async {
      final storage = _MemoryStorage();
      await pumpOnboardingWithProfile(
        tester,
        storage: storage,
        profile: _profile(totalRamGB: 4.0),
      );

      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();

      expect(storage.values[AppConstants.performancePresetKey], 'lite');
      expect(storage.values[AppConstants.liteSuggestionDismissedKey], isTrue);
      expect(find.byKey(const ValueKey('onboarding_lite_suggestion')),
          findsNothing);
    });
  });

  group('Settings Lite mode toggle', () {
    testWidgets(
        'toggles Lite mode without overwriting saved context, offers smallest model when none installed',
        (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = _MemoryStorage()
        ..values[AppConstants.localContextLengthKey] = 8192;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            modelManagerProvider.overrideWith(() => _SeededModelManager({})),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final liteTile = find.text('Lite mode');
      await tester.drag(find.byType(ListView), const Offset(0, -180));
      await tester.pump(const Duration(milliseconds: 100));
      expect(liteTile, findsOneWidget);

      await tester.tap(liteTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(storage.values[AppConstants.performancePresetKey], 'lite');
      expect(storage.values[AppConstants.localContextLengthKey], 8192,
          reason: 'Lite must never overwrite saved context settings');
      expect(find.textContaining('SmolLM2 360M Instruct'), findsOneWidget);

      // Turning Lite off restores Standard without altering saved settings.
      await tester.tap(liteTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(storage.values[AppConstants.performancePresetKey], 'standard');
      expect(storage.values[AppConstants.localContextLengthKey], 8192);
    });
  });
}
