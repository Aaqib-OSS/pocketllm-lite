import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:llamadart/llamadart.dart' show ComputeDevice;
import 'package:pocketllm_lite/features/chat/presentation/providers/chat_provider.dart';
import 'package:pocketllm_lite/services/engine_tuner.dart';

void main() {
  late Directory directory;
  late File state;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('engine_tuner');
    state = File('${directory.path}/speed.json');
  });
  tearDown(() => directory.delete(recursive: true));

  EngineTuner tuner({int fast = 8}) =>
      EngineTuner(stateFile: state, fastCores: () async => fast);

  test('tries each number of threads, then stays with the fastest', () async {
    final speeds = tuner();
    for (final (threads, speed) in [(4, 9.0), (5, 12.0), (6, 10.0)]) {
      expect(await speeds.threads('m'), threads);
      await speeds.recordReply('m',
          threads: threads, tokensPerSecond: speed, tokens: 100);
    }
    expect(await speeds.threads('m'), 5);
    expect(await tuner().threads('m'), 5, reason: 'kept after a restart');
    expect(await speeds.threads('other'), 4);
  });

  test('never uses more threads than fast cores', () async {
    expect(await tuner(fast: 4).threads('m'), 0);
    expect(await tuner(fast: 0).threads('m'), 0);
  });

  test('short replies say nothing', () async {
    final speeds = tuner();
    await speeds.recordReply('m', threads: 4, tokensPerSecond: 9, tokens: 3);
    expect(await speeds.threads('m'), 4);
    expect(state.existsSync(), isFalse);
  });

  test('a comparison decides the processor', () async {
    final speeds = tuner();
    expect(await speeds.fasterProcessor('m'), isNull);
    await speeds.recordComparison('m', cpu: 9, gpu: 0);
    expect(await speeds.fasterProcessor('m'), ComputeDevice.cpu);
    await speeds.recordComparison('m', cpu: 9, gpu: 20);
    expect(await speeds.fasterProcessor('m'), ComputeDevice.gpu);
  });

  test('a damaged file is measured again', () async {
    await state.writeAsString('{oops');
    expect(await tuner().threads('m'), 4);
  });

  test('counts the cores above the slowest group', () {
    expect(EngineTuner.countFastCores([1, 1, 1, 1, 2, 2, 2, 3]), 4);
    expect(EngineTuner.countFastCores([2, 2, 2, 2]), 4);
    expect(EngineTuner.countFastCores([]), 0);
  });

  test('the speed of a growing reply matches a full count', () {
    const answer = 'The sky is blue because short waves scatter more.';
    const time = Duration(seconds: 2);
    final growing = SpeedEstimate();
    for (var end = 0; end <= answer.length; end += 3) {
      final part = answer.substring(0, end);
      expect(
        growing.tokensPerSecond('', part, time),
        estimateTokensPerSecond('', part, time),
      );
    }
  });
}
