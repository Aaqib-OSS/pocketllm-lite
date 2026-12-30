import 'dart:async';
import 'dart:io';

import 'package:llamadart/llamadart.dart' show ComputeDevice;

import 'device_spec_service.dart';
import 'inference_service.dart';
import 'llama_cpp_inference_service.dart';

/// How one processor of the phone handled a model.
class ProcessorResult {
  final ComputeDevice requested;

  /// What the runtime really used. Differs from [requested] when it fell back.
  final ComputeDevice? used;

  /// From the start of loading to the first word of a warm-up answer.
  final int readyMs;

  /// Median over the rounds, each with a prompt of a few hundred tokens.
  final int firstWordMs;
  final double tokensPerSecond;
  final double slowestTokensPerSecond;

  /// Words written over all rounds, in tokens, and the time they took.
  final int tokens;
  final int totalMs;

  /// Most memory the app held. The part a GPU driver keeps is not in it.
  final int peakMemoryBytes;
  final double? batteryStartC;
  final double? batteryEndC;
  final String? thermalState;

  /// Some GPU drivers run a model fast and return nonsense.
  final bool answeredCorrectly;

  /// Set when the model did not run at all.
  final String? error;

  const ProcessorResult({
    required this.requested,
    this.used,
    this.readyMs = 0,
    this.firstWordMs = 0,
    this.tokensPerSecond = 0,
    this.slowestTokensPerSecond = 0,
    this.tokens = 0,
    this.totalMs = 0,
    this.peakMemoryBytes = 0,
    this.batteryStartC,
    this.batteryEndC,
    this.thermalState,
    this.answeredCorrectly = true,
    this.error,
  });

  bool get fellBack => used != null && used != requested;
}

/// Runs the same prompts on the CPU, the GPU unless it is known to freeze the
/// phone and, where the model format has
/// one, the NPU. Everything stays on the phone.
class ProcessorComparison {
  final LlamaCppInferenceService service;
  final Future<DeviceHardwareProfile> Function() readDevice;
  final int Function() readMemory;
  final int rounds;
  final int tokensPerRound;

  ProcessorComparison({
    required this.service,
    required this.readDevice,
    int Function()? readMemory,
    this.rounds = 3,
    this.tokensPerRound = 128,
  }) : readMemory = readMemory ?? (() => ProcessInfo.currentRss);

  bool _cancelled = false;

  void cancel() => _cancelled = true;

  /// Returns the processors finished before [cancel], and puts the model and
  /// settings back as they were.
  Future<List<ProcessorResult>> run(
    String modelId, {
    void Function(ComputeDevice device, int round)? onRound,
  }) async {
    final previousModel = service.loadedModelId;
    final previousDevice = service.computeDevice;
    final previousContext = service.configuredContextSize;
    final location = await service.findLocation(modelId);
    final results = <ProcessorResult>[];
    try {
      for (final device in [
        ComputeDevice.cpu,
        if (!await service.gpuFreezes) ComputeDevice.gpu,
        if (location?.isLiteRtLm ?? false) ComputeDevice.npu,
      ]) {
        if (_cancelled) break;
        try {
          final result = await _measure(modelId, device, onRound);
          if (result != null) results.add(result);
        } catch (error) {
          results.add(ProcessorResult(requested: device, error: '$error'));
        }
      }
    } finally {
      // A limit learned from a crash stays: only the person clears it.
      if (previousModel == null) {
        service.configureRuntime(
          computeDevice: previousDevice,
          contextSize: previousContext,
        );
        await service.unloadAll();
      } else {
        await service.reloadWithRuntimeConfig(
          modelId: previousModel,
          computeDevice: previousDevice,
          contextSize: previousContext,
          clearLearnedLimit: false,
        );
      }
    }
    final cpu =
        results.where((r) => r.requested == ComputeDevice.cpu).firstOrNull;
    final gpu =
        results.where((r) => r.requested == ComputeDevice.gpu).firstOrNull;
    if (cpu != null && gpu != null && !_cancelled) {
      double speed(ProcessorResult r) =>
          r.answeredCorrectly && r.error == null && !r.fellBack
              ? r.tokensPerSecond
              : 0;
      await (await service.tuner).recordComparison(
        modelId,
        cpu: speed(cpu),
        gpu: speed(gpu),
      );
    }
    return results;
  }

  Future<ProcessorResult?> _measure(
    String modelId,
    ComputeDevice device,
    void Function(ComputeDevice device, int round)? onRound,
  ) async {
    onRound?.call(device, 0);
    final before = await readDevice();
    var peak = readMemory();
    final sampler = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final now = readMemory();
      if (now > peak) peak = now;
    });
    try {
      final ready = Stopwatch()..start();
      await service.reloadWithRuntimeConfig(
        modelId: modelId,
        computeDevice: device,
        clearLearnedLimit: false,
      );
      final warmUp = await _reply(
        modelId,
        'What is the capital of France? Answer with one word.',
        maxTokens: 96,
        startedAt: ready,
      );
      final used = await service.activeProcessor();

      final firstWords = <int>[];
      final speeds = <double>[];
      var tokens = 0;
      var totalMs = 0;
      for (var round = 1; round <= rounds && !_cancelled; round++) {
        onRound?.call(device, round);
        final watch = Stopwatch()..start();
        final reply = await _reply(
          modelId,
          // The number comes first so that no round reuses the last prompt.
          'Report $round. $_notes\n\nTurn these notes into a detailed story.',
          maxTokens: tokensPerRound,
          startedAt: watch,
        );
        final metrics = await service.getMetrics();
        if (_cancelled) break;
        firstWords.add(reply.firstWordMs);
        speeds.add(metrics.tokensPerSecond);
        tokens += metrics.completionTokens;
        totalMs += watch.elapsedMilliseconds;
      }
      if (_cancelled || speeds.isEmpty) return null;
      final after = await readDevice();
      return ProcessorResult(
        requested: device,
        used: used,
        readyMs: warmUp.firstWordMs,
        firstWordMs: _median(firstWords).round(),
        tokensPerSecond: _median(speeds),
        slowestTokensPerSecond: speeds.reduce((a, b) => a < b ? a : b),
        tokens: tokens,
        totalMs: totalMs,
        peakMemoryBytes: peak,
        batteryStartC: before.batteryTemperatureC,
        batteryEndC: after.batteryTemperatureC,
        thermalState: after.thermalState,
        answeredCorrectly: warmUp.text.toLowerCase().contains('paris'),
      );
    } finally {
      sampler.cancel();
    }
  }

  Future<({String text, int firstWordMs})> _reply(
    String modelId,
    String prompt, {
    required int maxTokens,
    required Stopwatch startedAt,
  }) async {
    final text = StringBuffer();
    int? firstWordMs;
    await for (final token in service.chatStream(
      ChatRequest(
        modelId: modelId,
        messages: [ChatRequestMessage(role: 'user', content: prompt)],
        temperature: 0,
        maxTokens: maxTokens,
        enableThinking: false,
      ),
    )) {
      if (_cancelled) break;
      firstWordMs ??= startedAt.elapsedMilliseconds;
      text.write(token.text);
    }
    return (
      text: text.toString(),
      firstWordMs: firstWordMs ?? startedAt.elapsedMilliseconds,
    );
  }

  static double _median(List<num> values) {
    final sorted = [...values]..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle].toDouble()
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }

  // About 250 tokens: long enough to show how fast a prompt is read.
  static const _notes =
      'The lighthouse stands on a small island two miles from the harbour. '
      'It was built from grey stone and has ninety steps. The keeper, Ada, '
      'came here eleven years ago with two boxes of books and a brown dog. '
      'Every evening she climbs the steps, cleans the glass, checks the oil '
      'and writes the weather in a green book. On Monday the wind turned to '
      'the north and the fishing boats stayed in. On Tuesday the supply boat '
      'brought bread, lamp wicks, a letter from her sister and a new rope. On '
      'Wednesday the sky went yellow before noon and the gulls flew inland. '
      'By four the waves reached the second landing. A small sailing boat was '
      'seen near the reef with a torn sail and two people on board. The radio '
      'worked for a minute and then went silent. Ada lit the lamp early, rang '
      'the bell every ten seconds and carried the new rope down to the rocks. '
      'The dog would not leave the door. The water was too rough for the '
      'rowing boat, so she tied the rope to the iron ring and waited for the '
      'boat to drift closer to the island.';
}
