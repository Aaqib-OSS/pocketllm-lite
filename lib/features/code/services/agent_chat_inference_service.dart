import 'dart:async';

import '../../../core/utils/chat_images.dart';
import '../../../services/inference_service.dart';
import '../domain/agent_environment_brief.dart';
import '../domain/code_models.dart';
import 'agents/agent_engine.dart';
import 'command_safety_guard.dart';

/// Where a chat turn with a coding agent runs: the paired bridge device, its
/// token and the agent's working folder.
typedef AgentChatTarget = ({BridgeDevice device, String token, String cwd});

/// Lets the normal chat screen talk to a signed-in coding agent (OpenCode,
/// Claude Agent, Codex, ...) through the Blorple bridge.
///
/// Chat model ids look like `agent:<engine>:<model>`. One agent session is
/// kept per conversation thread: when the next request continues the same
/// history, only the new message is sent; otherwise a fresh session starts
/// with Blorple's context, the system prompt (tools, connectors, memory) and
/// the transcript so far.
class AgentChatInferenceService implements InferenceService, ContextWindowHint {
  AgentChatInferenceService({
    required this.resolveTarget,
    required this.createEngine,
    this.reasoningLevelFor,
    this.onAgentEvent,
    this.refuseTools = false,
  });

  /// For callers that only want text back: the agent starts in its read-only
  /// mode and every tool it asks for is refused.
  final bool refuseTools;

  static const String prefix = 'agent:';

  /// Finds the device, token and folder for [kind], or throws
  /// [InferenceError] with a user-facing reason.
  final Future<AgentChatTarget> Function(CodeEngineKind kind) resolveTarget;
  final AgentEngine Function(CodeEngineKind kind) createEngine;

  /// The reasoning level the user picked for [kind], if any.
  final String? Function(CodeEngineKind kind)? reasoningLevelFor;

  /// Optional observer for agent events (used to mirror commands into
  /// Background Tasks).
  final void Function(
    BridgeDevice device,
    CodeEngineKind kind,
    AgentTurnEvent event,
  )? onAgentEvent;

  static const _guard = CommandSafetyGuard();

  CodePermissionMode get _mode =>
      refuseTools ? CodePermissionMode.plan : CodePermissionMode.manual;

  _AgentChatSession? _session;

  static String modelIdFor(CodeEngineKind kind, String modelId) =>
      '$prefix${kind.wireId}:$modelId';

  static bool isAgentModel(String id) => id.startsWith(prefix);

  static ({CodeEngineKind kind, String modelId})? parse(String id) {
    if (!isAgentModel(id)) return null;
    final rest = id.substring(prefix.length);
    final sep = rest.indexOf(':');
    if (sep <= 0) return null;
    final kind = CodeEngineKind.fromWire(rest.substring(0, sep));
    if (!kind.isCloud) return null;
    return (kind: kind, modelId: rest.substring(sep + 1));
  }

  @override
  int get contextWindow => 128000;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<LLMModel>> listModels() async => const [];

  @override
  Future<void> loadModel(String modelId,
      {ProgressCallback? onProgress}) async {}

  @override
  Future<void> unloadModel(String modelId) => _endSession();

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) {
    throw const InferenceError('Coding agents do not provide embeddings.');
  }

  @override
  Future<InferenceMetrics> getMetrics() async => const InferenceMetrics();

  static String _historyKey(Iterable<ChatRequestMessage> messages) => [
        for (final m in messages) '${m.role}\u0001${m.content.trim()}',
      ].join('\u0002');

  static String _label(String role) => switch (role) {
        'assistant' => 'Assistant',
        'tool' => 'Tool result',
        'system' => 'System',
        _ => 'User',
      };

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    final parsed = parse(request.modelId);
    if (parsed == null) {
      throw InferenceError('"${request.modelId}" is not a coding agent model.');
    }
    if (request.messages.isEmpty) return;
    final last = request.messages.last;
    final history = request.messages.sublist(0, request.messages.length - 1);
    final key = _historyKey(history);

    var session = _session;
    var fresh = false;
    if (session == null ||
        session.kind != parsed.kind ||
        session.modelId != parsed.modelId ||
        session.engine is AgentReconnection &&
            (session.engine as AgentReconnection).agentGone ||
        session.historyKey != key) {
      await _endSession();
      final target = await resolveTarget(parsed.kind);
      final engine = createEngine(parsed.kind);
      final handle = await engine.startOrResume(
        device: target.device,
        token: target.token,
        cwd: target.cwd,
        permissionMode: _mode,
        preferredModelId: parsed.modelId,
        preferredReasoningLevel: reasoningLevelFor?.call(parsed.kind),
      );
      session = _session = _AgentChatSession(
        kind: parsed.kind,
        modelId: parsed.modelId,
        device: target.device,
        engine: engine,
        brief: agentEnvironmentBrief(
          kind: parsed.kind,
          device: target.device,
          cwd: handle.cwd,
          mode: _mode,
          fromChat: true,
        ),
        reasoning: reasoningLevelFor?.call(parsed.kind),
      );
      fresh = true;
    } else {
      final wanted = reasoningLevelFor?.call(parsed.kind);
      if (wanted != null && wanted != session.reasoning) {
        await session.engine.setReasoningLevel(wanted);
        session.reasoning = wanted;
      }
    }

    final prompt = StringBuffer();
    if (fresh) {
      prompt.writeln(session.brief);
      final system = request.systemPrompt?.trim() ?? '';
      if (system.isNotEmpty) {
        prompt
          ..writeln()
          ..writeln('[Blorple instructions and tools]')
          ..writeln(system);
      }
      if (history.isNotEmpty) {
        prompt
          ..writeln()
          ..writeln('[Conversation so far]');
        for (final m in history) {
          prompt.writeln('${_label(m.role)}: ${m.content.trim()}');
        }
      }
      prompt.writeln();
    }
    prompt.write(
      last.role == 'user'
          ? last.content
          : '${_label(last.role)}: ${last.content}',
    );

    final active = session;
    final reply = StringBuffer();
    final out = StreamController<ChatToken>();
    final announced = <String>{};
    // The chat shows reasoning from `<think>` blocks in the text stream (as
    // for ChatGPT and llama.cpp); the agent's thoughts and tool steps go
    // there, its answer outside.
    var inThink = false;
    void think(String text) {
      if (out.isClosed) return;
      if (!inThink) {
        inThink = true;
        out.add(const ChatToken(text: '<think>', isThinking: true));
      }
      out.add(ChatToken(text: text, isThinking: true));
    }

    void endThink() {
      if (!inThink || out.isClosed) return;
      inThink = false;
      out.add(const ChatToken(text: '</think>', isThinking: true));
    }

    late final StreamSubscription<AgentTurnEvent> sub;
    sub = active.engine.events.listen((event) {
      onAgentEvent?.call(active.device, active.kind, event);
      switch (event) {
        case AgentTextDelta(:final text):
          endThink();
          reply.write(text);
          out.add(ChatToken(text: text));
        case AgentThoughtDelta(:final text):
          think(text);
        case AgentToolCallEvent():
          if (announced.add(event.id) && event.title.isNotEmpty) {
            think('\n› ${event.title}\n');
          }
        case AgentPermissionRequested(:final request):
          unawaited(_answerPermission(active.engine, request));
        case AgentErrorEvent(:final message):
          if (!out.isClosed) {
            out.addError(
                InferenceError('${parsed.kind.displayName}: $message'));
            unawaited(out.close());
          }
        case AgentProcessExited(:final message):
          if (!out.isClosed) {
            out.addError(
              InferenceError(
                '${parsed.kind.displayName} stopped'
                '${message == null || message.isEmpty ? '' : ': $message'}',
              ),
            );
            unawaited(out.close());
          }
        case AgentTurnCompleted():
          endThink();
          if (!out.isClosed) unawaited(out.close());
        default:
          break;
      }
    });
    out.onCancel = () {
      // The user stopped generation: stop the agent too.
      if (!out.isClosed) unawaited(active.engine.cancel());
    };

    var completed = false;
    try {
      // Not awaited first: the reply streams while the turn runs, and a
      // turn with sub-agents can run for a long time.
      Object? failure;
      final turn = active.engine
          .prompt(prompt.toString(),
              images: switch (last.images) {
                final images? => ChatImages.embed(images),
                null => null,
              })
          .then<void>((_) {}, onError: (Object e) {
        failure = e;
        if (!out.isClosed) {
          out.addError(e);
          unawaited(out.close());
        }
      });
      yield* out.stream;
      await turn;
      if (failure != null) throw failure!;
      completed = true;
    } finally {
      await sub.cancel();
      if (completed && identical(_session, active)) {
        active.historyKey = _historyKey([
          ...request.messages,
          ChatRequestMessage(role: 'assistant', content: reply.toString()),
        ]);
      } else if (identical(_session, active)) {
        // Interrupted or failed: the next turn starts a clean session.
        await _endSession();
      }
    }
  }

  /// Chat has no approval cards for agent requests: safe ones are approved,
  /// data-wiping commands, credential files and device APIs are refused.
  Future<void> _answerPermission(
    AgentEngine engine,
    AgentPermissionRequest request,
  ) async {
    final command = request.command?.trim() ?? '';
    final risky = refuseTools ||
        command.isNotEmpty &&
            switch (_guard.classifyCommand(command)) {
              CommandRiskClass.catastrophicDestructive ||
              CommandRiskClass.credentialAccess ||
              CommandRiskClass.sensitiveTermuxApi =>
                true,
              _ => false,
            };
    final option = request.options
            .where((o) => o.kind == (risky ? 'reject_once' : 'allow_once'))
            .firstOrNull ??
        request.options
            .where((o) => o.kind.startsWith(risky ? 'reject' : 'allow'))
            .firstOrNull;
    await engine.answerPermission(
      request.requestId,
      selectedOptionId: option?.optionId,
      approved: !risky,
    );
  }

  Future<void> _endSession() async {
    final session = _session;
    _session = null;
    if (session == null) return;
    onAgentEvent?.call(
      session.device,
      session.kind,
      const AgentProcessExited(message: 'Chat agent session closed.'),
    );
    try {
      await session.engine.dispose(killRemoteSession: true);
    } catch (_) {}
  }
}

class _AgentChatSession {
  _AgentChatSession({
    required this.kind,
    required this.modelId,
    required this.device,
    required this.engine,
    required this.brief,
    this.reasoning,
  });

  final CodeEngineKind kind;
  final String modelId;
  final BridgeDevice device;
  final AgentEngine engine;
  final String brief;
  String? reasoning;

  /// History (all messages, the agent's reply included) the session has seen.
  String historyKey = '';
}
