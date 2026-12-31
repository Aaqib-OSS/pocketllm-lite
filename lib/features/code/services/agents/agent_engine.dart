import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../domain/code_models.dart';
import '../bridge_client.dart';

/// Handle returned once an agent subprocess + protocol session is ready.
class AgentSessionHandle {
  final String bridgeSessionId;
  final String protocolSessionId;
  final String cwd;
  final List<AgentModelOption> models;
  final String? currentModelId;
  final List<String> reasoningLevels;
  final String? currentReasoningLevel;
  final List<AgentSlashCommand> commands;

  const AgentSessionHandle({
    required this.bridgeSessionId,
    required this.protocolSessionId,
    required this.cwd,
    this.models = const [],
    this.currentModelId,
    this.reasoningLevels = const [],
    this.currentReasoningLevel,
    this.commands = const [],
  });
}

/// Unified interface implemented by every cloud coding agent adapter
/// (`AcpEngine`, `PiEngine`, `CodexEngine`, `ClaudeAgentEngine`).
abstract class AgentEngine {
  CodeEngineKind get kind;

  Stream<AgentTurnEvent> get events;

  String? get bridgeSessionId;

  String? get protocolSessionId;

  int get lastSequenceNumber;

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
  });

  Future<void> prompt(String text, {List<String>? images});

  Future<void> cancel();

  /// Stops a single running command/terminal when the protocol supports it
  /// (e.g. Codex `thread/backgroundTerminals/terminate` or ACP v2
  /// `terminal/cancel`). Returns `true` if that individual command was
  /// terminated, `false` if unsupported so callers can fall back to turn stop.
  Future<bool> stopCommand({
    required String toolCallId,
    String? processId,
  }) async =>
      false;

  /// Answers a pending permission request.
  ///
  /// Security rule: any unanswered, timed-out, cancelled, or disconnected
  /// permission request MUST resolve as a **deny**.
  Future<void> answerPermission(
    String requestId, {
    String? selectedOptionId,
    bool approved = false,
    bool cancelled = false,
  });

  Future<void> setModel(String modelId, {String? provider});

  Future<void> setReasoningLevel(String level);

  Future<void> setPermissionMode(CodePermissionMode mode);

  Future<void> reconnect();

  Future<void> dispose({bool killRemoteSession = false});
}

/// Gets a dropped connection to the bridge back. The agent keeps working there
/// meanwhile, and the bridge replays what was missed.
mixin AgentReconnection implements AgentEngine {
  static const defaultReconnectDelays = <Duration>[
    Duration.zero,
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(seconds: 30),
    Duration(seconds: 30),
    Duration(seconds: 30),
    Duration(seconds: 30),
    Duration(seconds: 30),
    Duration(seconds: 30),
    Duration(seconds: 30),
  ];

  /// Waits between attempts, about five minutes in all.
  List<Duration> get reconnectDelays;

  /// The connection in use, or null once the engine is disposed.
  AgentLineTransport? get relay;

  /// Ends the running turn with [reason]. With [agentGone] the bridge no longer
  /// has this agent, so the next message needs a new one.
  void onConnectionLost(String reason, {required bool agentGone});

  /// Whether the bridge answered that it no longer has this agent.
  bool agentGone = false;

  /// The running attempt to get the connection back, if any.
  Future<void>? _recovery;

  /// Answers to the agent that could not be written while it was down.
  final List<String> _unsentAnswers = [];

  /// Sends an answer the agent waits for, now or once the connection is back.
  void sendAnswer(String line) {
    final transport = relay;
    if (transport == null) return;
    if (transport.isConnected) {
      transport.sendLine(line);
    } else {
      _unsentAnswers.add(line);
    }
  }

  @override
  Future<void> reconnect() async {
    if (_recovery case final running?) return running;
    if (relay case final transport?) await _reopen(transport);
  }

  void recoverConnection() =>
      _recovery ??= _recover().whenComplete(() => _recovery = null);

  Future<void> _reopen(AgentLineTransport transport) async {
    await transport.connect(afterSeq: transport.lastSeq);
    final answers = List<String>.of(_unsentAnswers);
    _unsentAnswers.clear();
    answers.forEach(transport.sendLine);
  }

  Future<void> _recover() async {
    Object? lastError;
    for (final delay in reconnectDelays) {
      await Future<void>.delayed(delay);
      final transport = relay;
      if (transport == null || transport.isConnected) return;
      try {
        return await _reopen(transport);
      } on WebSocketException catch (e) {
        if (e.httpStatusCode == HttpStatus.notFound) {
          _unsentAnswers.clear();
          agentGone = true;
          return onConnectionLost(
            'The bridge was restarted, which stopped this task. '
            'Send your message again to go on.',
            agentGone: true,
          );
        }
        lastError = e;
      } catch (e) {
        lastError = e;
      }
    }
    if (relay == null) return;
    onConnectionLost(
      'Lost the connection to the bridge and could not get it back. '
      'Check that the bridge is running, then send your message again.'
      '${lastError == null ? '' : ' ($lastError)'}',
      agentGone: false,
    );
  }
}

/// Transport abstraction so engines can run against either a live bridge
/// WebSocket or a deterministic in-memory mock in unit tests.
abstract class AgentLineTransport {
  Stream<Map<String, dynamic>> get frames;
  int get lastSeq;
  bool get isConnected;

  Future<void> connect({int afterSeq = 0});
  void sendLine(String rawJsonLine);
  void sendEof();
  Future<void> close();
}

/// WebSocket line-relay transport talking to `/v1/agents/sessions/{sid}/ws`.
class BridgeAgentLineTransport implements AgentLineTransport {
  BridgeAgentLineTransport({
    required this.client,
    required this.device,
    required this.token,
    required this.bridgeSessionId,
  });

  final LocalBridgeClient client;
  final BridgeDevice device;
  final String token;
  final String bridgeSessionId;

  final StreamController<Map<String, dynamic>> _controller =
      StreamController<Map<String, dynamic>>.broadcast();
  WebSocket? _ws;
  StreamSubscription<dynamic>? _sub;
  int _lastSeq = 0;
  bool _disposed = false;

  @override
  Stream<Map<String, dynamic>> get frames => _controller.stream;

  @override
  int get lastSeq => _lastSeq;

  @override
  bool get isConnected =>
      _ws != null && _ws!.readyState == WebSocket.open && !_disposed;

  @override
  Future<void> connect({int afterSeq = 0}) async {
    await _closeSocketOnly();
    final seqToRequest = afterSeq > 0 ? afterSeq : _lastSeq;
    final ws = await client.connectAgentWebSocket(
      device: device,
      token: token,
      agentSessionId: bridgeSessionId,
      afterSeq: seqToRequest,
    );
    // Without pings a socket killed in the background looks open forever.
    ws.pingInterval = const Duration(seconds: 20);
    _ws = ws;
    _sub = ws.listen(
      (raw) {
        if (raw is! String) return;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map) return;
          final map = Map<String, dynamic>.from(decoded);
          final seq = (map['seq'] as num?)?.toInt();
          if (seq != null) {
            if (seq <= _lastSeq) {
              // Deduplicate frames already processed before reconnect.
              return;
            }
            _lastSeq = seq;
          }
          if (!_controller.isClosed) {
            _controller.add(map);
          }
        } catch (_) {
          // Ignore malformed relay frames cleanly.
        }
      },
      onError: (Object err) {
        if (!_controller.isClosed) {
          _controller.add({
            'type': 'transport_error',
            'error': err.toString(),
          });
        }
      },
      onDone: () {
        if (!_controller.isClosed && !_disposed) {
          _controller.add({'type': 'transport_closed'});
        }
      },
      cancelOnError: false,
    );
  }

  @override
  void sendLine(String rawJsonLine) {
    final ws = _ws;
    if (ws == null || ws.readyState != WebSocket.open) {
      throw StateError('Agent relay socket is not connected.');
    }
    ws.add(jsonEncode({'type': 'line', 'data': rawJsonLine}));
  }

  @override
  void sendEof() {
    final ws = _ws;
    if (ws != null && ws.readyState == WebSocket.open) {
      ws.add(jsonEncode({'type': 'eof'}));
    }
  }

  Future<void> _closeSocketOnly() async {
    await _sub?.cancel();
    _sub = null;
    try {
      await _ws?.close();
    } catch (_) {}
    _ws = null;
  }

  @override
  Future<void> close() async {
    _disposed = true;
    await _closeSocketOnly();
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }
}
