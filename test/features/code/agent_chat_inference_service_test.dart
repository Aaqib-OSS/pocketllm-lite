import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/services/agent_chat_inference_service.dart';
import 'package:pocketllm_lite/features/code/services/agents/agent_engine.dart';
import 'package:pocketllm_lite/services/inference_service.dart';

const _device = BridgeDevice(
  id: 'dev_1',
  name: 'Termux',
  backend: ShellBackendType.termux,
  host: '127.0.0.1',
  port: 8765,
  isConnected: true,
  workspaceRoot: '/ws',
);

/// Replies to each prompt with a thought, a tool permission request and text.
class _FakeEngine implements AgentEngine {
  final _events = StreamController<AgentTurnEvent>.broadcast();
  final prompts = <String>[];
  final answers = <({String requestId, bool approved})>[];
  int starts = 0;
  String command = 'ls -la';

  @override
  CodeEngineKind get kind => CodeEngineKind.opencode;
  @override
  Stream<AgentTurnEvent> get events => _events.stream;
  @override
  String? get bridgeSessionId => 'b1';
  @override
  String? get protocolSessionId => 'p1';
  @override
  int get lastSequenceNumber => 0;

  @override
  Future<AgentSessionHandle> startOrResume({
    required BridgeDevice device,
    required String token,
    required String cwd,
    String? existingBridgeSessionId,
    String? existingProtocolSessionId,
    required CodePermissionMode permissionMode,
    bool enableEgressFilter = false,
    String? preferredModelId,
    String? preferredReasoningLevel,
  }) async {
    starts++;
    return AgentSessionHandle(
      bridgeSessionId: 'b1',
      protocolSessionId: 'p1',
      cwd: cwd,
    );
  }

  @override
  Future<void> prompt(String text, {List<String>? images}) async {
    prompts.add(text);
    scheduleMicrotask(() {
      _events.add(const AgentThoughtDelta('Thinking'));
      _events.add(AgentPermissionRequested(
        AgentPermissionRequest(
          requestId: 'r${prompts.length}',
          toolCallId: 't${prompts.length}',
          title: 'Run',
          toolName: 'bash',
          command: command,
          options: const [
            AgentPermissionOption(
              optionId: 'yes',
              label: 'Allow',
              kind: 'allow_once',
            ),
            AgentPermissionOption(
              optionId: 'no',
              label: 'Deny',
              kind: 'reject_once',
            ),
          ],
        ),
      ));
      _events.add(const AgentTextDelta('Hello'));
      _events.add(const AgentTurnCompleted('end_turn'));
    });
  }

  @override
  Future<void> answerPermission(
    String requestId, {
    String? selectedOptionId,
    bool approved = false,
    bool cancelled = false,
  }) async =>
      answers.add((requestId: requestId, approved: approved));

  @override
  Future<void> cancel() async {}
  @override
  Future<bool> stopCommand({
    required String toolCallId,
    String? processId,
  }) async =>
      false;
  @override
  Future<void> setModel(String modelId, {String? provider}) async {}
  @override
  Future<void> setReasoningLevel(String level) async {}
  @override
  Future<void> setPermissionMode(CodePermissionMode mode) async {}
  @override
  Future<void> reconnect() async {}
  @override
  Future<void> dispose({bool killRemoteSession = false}) async {}
}

void main() {
  late _FakeEngine engine;
  late AgentChatInferenceService service;

  setUp(() {
    engine = _FakeEngine();
    service = AgentChatInferenceService(
      resolveTarget: (_) async => (device: _device, token: 't', cwd: '/ws'),
      createEngine: (_) => engine,
    );
  });

  final id = AgentChatInferenceService.modelIdFor(
    CodeEngineKind.opencode,
    'opencode/big-pickle',
  );

  test('parses agent model ids and rejects others', () {
    final parsed = AgentChatInferenceService.parse(id)!;
    expect(parsed.kind, CodeEngineKind.opencode);
    expect(parsed.modelId, 'opencode/big-pickle');
    expect(AgentChatInferenceService.parse('qwen3.gguf'), isNull);
  });

  test('streams thinking and text, briefs once and continues the session',
      () async {
    const system = 'You can call <tool_call name="web_search" />.';
    final first = await service
        .chatStream(ChatRequest(
          modelId: id,
          systemPrompt: system,
          messages: const [ChatRequestMessage(role: 'user', content: 'hi')],
        ))
        .toList();
    expect(
      first.where((t) => t.isThinking).map((t) => t.text),
      ['<think>', 'Thinking', '</think>'],
    );
    expect(first.map((t) => t.text).join(), '<think>Thinking</think>Hello');
    expect(first.where((t) => !t.isThinking).map((t) => t.text), ['Hello']);
    expect(engine.prompts.single, contains('Termux'));
    expect(engine.prompts.single, contains(system));
    expect(engine.prompts.single, endsWith('hi'));
    expect(engine.answers.single.approved, isTrue);

    await service
        .chatStream(ChatRequest(
          modelId: id,
          messages: const [
            ChatRequestMessage(role: 'user', content: 'hi'),
            ChatRequestMessage(role: 'assistant', content: 'Hello'),
            ChatRequestMessage(role: 'user', content: 'again'),
          ],
        ))
        .toList();
    expect(engine.starts, 1);
    expect(engine.prompts.last, 'again');
  });

  test('refuses data-wiping commands', () async {
    engine.command = 'rm -rf /';
    await service
        .chatStream(ChatRequest(
          modelId: id,
          messages: const [ChatRequestMessage(role: 'user', content: 'x')],
        ))
        .toList();
    expect(engine.answers.single.approved, isFalse);
  });
}
