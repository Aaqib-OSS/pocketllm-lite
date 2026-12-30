import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as p;
import 'package:pocketllm_lite/services/compatibility_report.dart';
import 'package:pocketllm_lite/services/device_spec_service.dart';
import 'package:pocketllm_lite/services/engine_tuner.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/llama_cpp_inference_service.dart';
import 'package:pocketllm_lite/services/processor_comparison.dart';

class _Engine extends Fake implements LlamaEngine {
  @override
  Future<void> dispose() async {}
}

/// A phone whose GPU is twice as fast and whose NPU refuses the model.
class _Phone extends Fake implements LlamaCppInferenceService {
  _Phone({
    this.gpuAnswer = 'Paris',
    this.gpuRunsOn = ComputeDevice.gpu,
    bool freezes = false,
  }) : gpuFreezes = Future.value(freezes);

  @override
  final Future<bool> gpuFreezes;

  @override
  late final Future<EngineTuner> tuner = Future.value(
    EngineTuner(
      stateFile: File('${Directory.systemTemp.path}/no/such/folder/speed'),
    ),
  );

  final String gpuAnswer;
  final ComputeDevice gpuRunsOn;
  final prompts = <String>[];
  final reloads = <(String?, ComputeDevice?, int?)>[];
  void Function()? onReply;

  @override
  String? loadedModelId = 'chat-model';
  @override
  ComputeDevice computeDevice = ComputeDevice.auto;
  @override
  int configuredContextSize = 4096;

  ComputeDevice get _runsOn =>
      computeDevice == ComputeDevice.gpu ? gpuRunsOn : computeDevice;

  @override
  Future<GgufModelLocation?> findLocation(String modelId) async =>
      GgufModelLocation(
        id: modelId,
        file: File('$modelId.litertlm'),
        totalBytes: 1,
        isLiteRtLm: true,
      );

  @override
  Future<void> reloadWithRuntimeConfig({
    String? modelId,
    int? contextSize,
    KvCacheType? cacheTypeK,
    KvCacheType? cacheTypeV,
    ComputeDevice? computeDevice,
    bool clearLearnedLimit = true,
    ProgressCallback? onProgress,
  }) async {
    expect(clearLearnedLimit, isFalse);
    reloads.add((modelId, computeDevice, contextSize));
    this.computeDevice = computeDevice!;
    loadedModelId = modelId;
    if (computeDevice == ComputeDevice.npu) {
      throw const InferenceError('no NPU in /data/secret/path');
    }
  }

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    prompts.add(request.messages.single.content);
    onReply?.call();
    yield ChatToken(
      text: _runsOn == ComputeDevice.gpu ? gpuAnswer : 'Paris',
    );
  }

  @override
  Future<InferenceMetrics> getMetrics() async => InferenceMetrics(
        tokensPerSecond: _runsOn == ComputeDevice.gpu ? 30 : 15,
        completionTokens: 128,
      );

  @override
  Future<ComputeDevice?> activeProcessor() async => _runsOn;
}

ProcessorComparison _compare(_Phone phone) => ProcessorComparison(
      service: phone,
      readMemory: () => 1500000000,
      readDevice: () async => const DeviceHardwareProfile(
        totalRamGB: 12,
        availableRamGB: 6,
        cpuArchitecture: 'arm64-v8a',
        cpuCores: 8,
        hasGpuAcceleration: null,
        availableStorageGB: 50,
        thermalState: 'none',
        batteryTemperatureC: 27.5,
      ),
    );

void main() {
  test('runs every processor and puts the chat model back', () async {
    final phone = _Phone();
    final results = await _compare(phone).run('test-model');

    expect(results.map((r) => r.requested),
        [ComputeDevice.cpu, ComputeDevice.gpu, ComputeDevice.npu]);
    expect(results[0].tokensPerSecond, 15);
    expect(results[1].tokensPerSecond, 30);
    expect(results[1].fellBack, isFalse);
    expect(results[1].tokens, 3 * 128);
    expect(results[1].batteryEndC, 27.5);
    expect(results[2].error, isNotNull);
    expect(phone.reloads.last, ('chat-model', ComputeDevice.auto, 4096));
    // No round may reuse the prompt the model has just read.
    expect(phone.prompts.toSet(), hasLength(4));
  });

  test('never touches a GPU that freezes the phone', () async {
    final phone = _Phone(freezes: true);
    await _compare(phone).run('m');
    expect(phone.reloads.map((r) => r.$2), isNot(contains(ComputeDevice.gpu)));
  });

  test('shows a GPU that answers nonsense and one that was not used', () async {
    final wrong = await _compare(_Phone(gpuAnswer: '@@@@')).run('m');
    expect(wrong[0].answeredCorrectly, isTrue);
    expect(wrong[1].answeredCorrectly, isFalse);

    final unused = await _compare(_Phone(gpuRunsOn: ComputeDevice.cpu)).run(
      'm',
    );
    expect(unused[1].fellBack, isTrue);
  });

  test('stopping keeps what is finished and restores the model', () async {
    final phone = _Phone();
    final comparison = _compare(phone);
    phone.onReply = () {
      if (phone.computeDevice == ComputeDevice.gpu) comparison.cancel();
    };
    final results = await comparison.run('test-model');
    expect(results.map((r) => r.requested), [ComputeDevice.cpu]);
    expect(phone.loadedModelId, 'chat-model');
  });

  test('the report lists the processors without error texts', () async {
    final results = await _compare(_Phone()).run('m');
    final report = CompatibilityReport(
      generatedAtUtc: DateTime.utc(2026, 12, 23),
      appVersion: '1.0.69',
      cpuArchitecture: 'arm64-v8a',
      cpuCores: 8,
      chip: 'Tensor G5',
      modelName: 'm',
      backend: 'GPU',
      promptType: 'Processor Test',
      timeToFirstTokenMs: 1,
      tokensPerSecond: 30,
      totalTokens: 384,
      totalTimeMs: 1,
      tokenCountsEstimated: false,
      processors: results,
    );
    final text = report.toMarkdown();
    expect(text, contains('arm64-v8a, 8 cores, Tensor G5'));
    expect(text, contains('| GPU | GPU | 30.0 | 30.0 |'));
    expect(text, contains('27.5 to 27.5 C'));
    expect(text, contains('| NPU | did not run |'));
    expect('$text${report.toJsonString()}', isNot(contains('secret')));
  });

  group('loading falls back to the CPU', () {
    late Directory root;
    setUp(() {
      root = Directory.systemTemp.createTempSync('fallback');
      File(p.join(root.path, 'tiny.gguf'))
          .writeAsBytesSync([0x47, 0x47, 0x55, 0x46, 3, 0, 0, 0]);
    });
    tearDown(() => root.deleteSync(recursive: true));

    Future<List<(ComputeDevice, int)>> attempts(
      Object Function(ComputeDevice device, int context) fail, {
      required bool Function(ComputeDevice device, int context) works,
      ComputeDevice device = ComputeDevice.gpu,
    }) async {
      final seen = <(ComputeDevice, int)>[];
      final service = LlamaCppInferenceService(
        modelsDirectory: () async => root,
        contextSize: 4096,
        computeDevice: device,
        configuredLoader: (
          _,
          context,
          __, {
          cacheTypeK = KvCacheType.f16,
          cacheTypeV = KvCacheType.f16,
          computeDevice = ComputeDevice.auto,
          isLiteRtLm = false,
        }) async {
          seen.add((computeDevice, context));
          if (works(computeDevice, context)) return _Engine();
          throw fail(computeDevice, context);
        },
      );
      await service.loadModel('tiny');
      expect(service.loadedModelId, 'tiny');
      return seen;
    }

    test('after a driver error', () async {
      expect(
        await attempts(
          (_, __) => StateError('vulkan device lost'),
          works: (device, _) => device == ComputeDevice.cpu,
        ),
        [(ComputeDevice.gpu, 4096), (ComputeDevice.cpu, 4096)],
      );
    });

    test('after running out of memory twice', () async {
      expect(
        await attempts(
          (_, __) => StateError('failed to allocate buffer'),
          works: (device, _) => device == ComputeDevice.cpu,
        ),
        [
          (ComputeDevice.gpu, 4096),
          (ComputeDevice.gpu, 2048),
          (ComputeDevice.cpu, 4096),
        ],
      );
    });

    test('when the phone has no such processor', () async {
      expect(
        await attempts(
          (_, __) => LlamaUnsupportedException('no NPU'),
          works: (device, _) => device == ComputeDevice.auto,
          device: ComputeDevice.npu,
        ),
        [(ComputeDevice.npu, 4096), (ComputeDevice.auto, 4096)],
      );
    });

    test('but a broken file is still reported', () async {
      await expectLater(
        attempts((_, __) => StateError('unknown tensor'),
            works: (_, __) => false),
        throwsA(isA<InferenceException>()),
      );
    });
  });

  test('reads the processor from the runtime name', () {
    ComputeDevice? of(String name) =>
        LlamaCppInferenceService.processorFromBackendName(name);
    expect(of('Vulkan'), ComputeDevice.gpu);
    expect(of('LiteRT-LM gpu'), ComputeDevice.gpu);
    expect(of('LiteRT-LM npu'), ComputeDevice.npu);
    expect(of('CPU'), ComputeDevice.cpu);
    expect(of('something new'), isNull);
  });
}
