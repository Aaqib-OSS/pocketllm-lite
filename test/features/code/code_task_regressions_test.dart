import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';

AgentToolCallEvent _bash(String id, String status, {String? output}) =>
    AgentToolCallEvent(
      id: id,
      toolName: 'Bash',
      title: 'make',
      kind: 'execute',
      status: status,
      command: 'make',
      output: output,
    );

void main() {
  late ProviderContainer container;

  setUp(() => container = ProviderContainer());
  tearDown(() => container.dispose());

  AgentCommandTasksNotifier notifier() =>
      container.read(agentCommandTasksProvider.notifier);

  CodeTaskItem only() => container.read(agentCommandTasksProvider).single;

  void record(String session, String status, {String? output}) =>
      notifier().recordAgentToolCall(
        deviceId: 'd1',
        sessionId: session,
        engine: CodeEngineKind.claude,
        event: _bash('t1', status, output: output),
      );

  test('a command started from Chat offers no Stop it cannot honour', () {
    record('chat', 'in_progress');
    expect(only().isRunning, isTrue);
    expect(only().stopMode, CodeTaskStopMode.none);
  });

  test('a later live frame revives a command marked interrupted', () {
    record('s1', 'in_progress');
    notifier().markDeviceInterrupted('d1');
    record('s1', 'in_progress');
    expect(only().isRunning, isTrue);
  });

  test('a finished command is not revived by a repeated start', () {
    record('s1', 'completed');
    record('s1', 'in_progress');
    expect(only().isRunning, isFalse);
  });
}
