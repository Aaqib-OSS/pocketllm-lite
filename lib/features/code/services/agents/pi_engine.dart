import 'dart:async';
import 'dart:convert';

import '../../domain/code_models.dart';
import '../bridge_client.dart';
import 'agent_engine.dart';

/// Client for `pi --mode rpc` over the bridge's strict LF-delimited JSONL relay.
///
/// Works together with the bridge's mandatory SHA-256 verified permission gate
/// extension (`blorple-permission-gate.ts`) which routes every tool approval
/// through pi's `extension_ui_request` (`confirm` / `select`) subprotocol.
class PiEngine with AgentReconnection {
  PiEngine({
    required this.client,
    this.transportFactory,
    this.permissionTimeout = const Duration(minutes: 5),
    this.reconnectDelays = AgentReconnection.defaultReconnectDelays,
  });

  final LocalBridgeClient client;
  final AgentLineTransport Function(
    BridgeDevice device,
    String token,
    String bridgeSessionId,
  )? transportFactory;
  final Duration permissionTimeout;
  @override
  final List<Duration> reconnectDelays;

  final StreamController<AgentTurnEvent> _events =
      StreamController<AgentTurnEvent>.broadcast();

  AgentLineTransport? _transport;
  StreamSubscription<Map<String, dynamic>>? _transportSub;
  BridgeDevice? _device;
  String? _token;
  String? _bridgeSessionId;
  String? _sessionFilePath;

  int _nextCmdId = 1;
  final Map<String, Completer<Map<String, dynamic>>> _pendingCmds = {};
  final Map<String, ({String method, List<String> options, Timer? timer})>
      _pendingUi = {};

  List<AgentModelOption> _models = const [];
  String? _currentModelId;
  String? _currentProvider;
  List<String> _thinkingLevels = const [];
  String? _currentThinkingLevel;
  List<AgentSlashCommand> _commands = const [];
  bool _turnActive = false;
  Timer? _agentEndFallbackTimer;
  final Map<String, ({String name, String kind, String? command, String? cwd})>
      _toolMeta = {};

  @override
  CodeEngineKind get kind => CodeEngineKind.pi;

  @override
  Stream<AgentTurnEvent> get events => _events.stream;

  @override
  String? get bridgeSessionId => _bridgeSessionId;

  @override
  String? get protocolSessionId => _sessionFilePath;

  @override
  int get lastSequenceNumber => _transport?.lastSeq ?? 0;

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
    _device = device;
    _token = token;

    // Never allow bypassAll for cloud agents.
    final safeMode = permissionMode == CodePermissionMode.bypassAll
        ? CodePermissionMode.manual
        : permissionMode;

    final started = await client.startAgentSession(
      device: device,
      token: token,
      agentId: CodeEngineKind.pi.wireId,
      cwd: cwd,
      permissionMode: safeMode,
      egressFilter: enableEgressFilter,
    );
    final bridgeSid = started['id'] as String;
    final resolvedCwd = (started['cwd'] as String?) ?? cwd;
    _bridgeSessionId = bridgeSid;

    final transport = transportFactory?.call(device, token, bridgeSid) ??
        BridgeAgentLineTransport(
          client: client,
          device: device,
          token: token,
          bridgeSessionId: bridgeSid,
        );
    _transport = transport;
    _transportSub = transport.frames.listen(_handleRelayFrame);
    await transport.connect(afterSeq: 0);

    // Resume existing pi session file if provided
    if (existingProtocolSessionId != null &&
        existingProtocolSessionId.isNotEmpty) {
      try {
        await _sendCommand({
          'type': 'switch_session',
          'sessionPath': existingProtocolSessionId,
        });
      } catch (_) {}
    }

    // Discover state, available models, thinking levels, and commands dynamically
    final stateData = await _sendCommand({'type': 'get_state'});
    _sessionFilePath = stateData['sessionFile'] as String? ??
        stateData['sessionId'] as String?;
    _currentThinkingLevel = stateData['thinkingLevel'] as String?;
    if (stateData['model'] is Map) {
      final m = stateData['model'] as Map;
      _currentModelId = m['id'] as String?;
      _currentProvider = m['provider'] as String?;
    }

    final levelsData =
        await _sendCommand({'type': 'get_available_thinking_levels'});
    _thinkingLevels = (levelsData['levels'] as List?)
            ?.whereType<String>()
            .toList(growable: false) ??
        const [];

    final modelsData = await _sendCommand({'type': 'get_available_models'});
    final rawModels = modelsData['models'] as List? ?? const [];
    _models = [
      for (final raw in rawModels)
        if (raw is Map && raw['id'] is String)
          AgentModelOption(
            id: raw['id'] as String,
            name: (raw['name'] as String?) ?? (raw['id'] as String),
            providerId: 'pi:${raw['provider'] ?? 'default'}',
            providerLabel: _formatProviderLabel(raw['provider'] as String?),
            engine: CodeEngineKind.pi,
            reasoningLevels:
                raw['reasoning'] == true ? _thinkingLevels : const [],
            defaultReasoning:
                raw['reasoning'] == true ? _currentThinkingLevel : null,
            contextWindow: (raw['contextWindow'] as num?)?.toInt(),
            supportsVision: (raw['input'] is List) &&
                (raw['input'] as List).contains('image'),
          ),
    ];

    try {
      final cmdsData = await _sendCommand({'type': 'get_commands'});
      final rawCmds = cmdsData['commands'] as List? ?? const [];
      _commands = [
        for (final c in rawCmds)
          if (c is Map && c['name'] is String)
            AgentSlashCommand(
              name: c['name'] as String,
              description: c['description'] as String?,
            ),
      ];
    } catch (_) {}

    if (preferredModelId != null &&
        preferredModelId.isNotEmpty &&
        preferredModelId != _currentModelId) {
      final match = _models.where((m) => m.id == preferredModelId).firstOrNull;
      if (match != null) {
        final provider = match.providerId.startsWith('pi:')
            ? match.providerId.substring(3)
            : null;
        await setModel(match.id, provider: provider);
      }
    }

    if (preferredReasoningLevel != null &&
        preferredReasoningLevel.isNotEmpty &&
        _thinkingLevels.contains(preferredReasoningLevel) &&
        preferredReasoningLevel != _currentThinkingLevel) {
      await setReasoningLevel(preferredReasoningLevel);
    }

    _emitConfigSnapshot();
    if (_commands.isNotEmpty) {
      _emit(AgentCommandsUpdated(_commands));
    }

    return AgentSessionHandle(
      bridgeSessionId: bridgeSid,
      protocolSessionId: _sessionFilePath ?? bridgeSid,
      cwd: resolvedCwd,
      models: _models,
      currentModelId: _currentModelId,
      reasoningLevels: _thinkingLevels,
      currentReasoningLevel: _currentThinkingLevel,
      commands: _commands,
    );
  }

  String _formatProviderLabel(String? provider) {
    if (provider == null || provider.trim().isEmpty) return 'pi';
    final p = provider.trim();
    return 'pi · ${p[0].toUpperCase()}${p.substring(1)}';
  }

  @override
  Future<void> prompt(String text, {List<String>? images}) async {
    if (_transport?.isConnected == false) await reconnect();
    _turnActive = true;
    final payload = <String, dynamic>{
      'type': 'prompt',
      'message': text,
      if (images != null && images.isNotEmpty)
        'images': [
          for (final img in images)
            {'type': 'image', 'data': img, 'mimeType': 'image/jpeg'},
        ],
    };
    final data = await _sendCommand(payload);
    final disposition = data['disposition'] as String? ?? 'started';
    if (disposition == 'handled') {
      // Extension command consumed the prompt without starting an LLM run.
      _turnActive = false;
      _emit(const AgentTurnCompleted('handled'));
    }
  }

  @override
  Future<void> cancel() async {
    _denyAllPendingUi();
    try {
      await _sendCommand({'type': 'clear_queue'});
    } catch (_) {}
    try {
      await _sendCommand({'type': 'abort'});
    } catch (_) {}
    if (_turnActive) {
      _turnActive = false;
      _emit(const AgentTurnCompleted('cancelled'));
    }
  }

  @override
  Future<bool> stopCommand({
    required String toolCallId,
    String? processId,
  }) async =>
      false;

  @override
  Future<void> answerPermission(
    String requestId, {
    String? selectedOptionId,
    bool approved = false,
    bool cancelled = false,
  }) async {
    final pending = _pendingUi.remove(requestId);
    if (pending == null) return;
    pending.timer?.cancel();

    if (cancelled) {
      sendAnswer(jsonEncode({
        'type': 'extension_ui_response',
        'id': requestId,
        'cancelled': true,
      }));
      return;
    }

    if (pending.method == 'select') {
      final value = selectedOptionId ??
          (approved && pending.options.isNotEmpty
              ? pending.options.first
              : null);
      if (value != null) {
        sendAnswer(jsonEncode({
          'type': 'extension_ui_response',
          'id': requestId,
          'value': value,
        }));
      } else {
        sendAnswer(jsonEncode({
          'type': 'extension_ui_response',
          'id': requestId,
          'cancelled': true,
        }));
      }
      return;
    }

    // Confirm dialog response
    sendAnswer(jsonEncode({
      'type': 'extension_ui_response',
      'id': requestId,
      'confirmed': approved,
    }));
  }

  @override
  Future<void> setModel(String modelId, {String? provider}) async {
    final resolvedProvider = provider ?? _currentProvider ?? '';
    final payload = <String, dynamic>{
      'type': 'set_model',
      if (resolvedProvider.isNotEmpty) 'provider': resolvedProvider,
      'modelId': modelId,
    };
    final data = await _sendCommand(payload);
    _currentModelId = (data['id'] as String?) ?? modelId;
    _currentProvider = (data['provider'] as String?) ?? resolvedProvider;
    try {
      final levelsData =
          await _sendCommand({'type': 'get_available_thinking_levels'});
      _thinkingLevels = (levelsData['levels'] as List?)
              ?.whereType<String>()
              .toList(growable: false) ??
          const [];
    } catch (_) {}
    _emitConfigSnapshot();
  }

  @override
  Future<void> setReasoningLevel(String level) async {
    await _sendCommand({'type': 'set_thinking_level', 'level': level});
    _currentThinkingLevel = level;
    _emitConfigSnapshot();
  }

  @override
  Future<void> setPermissionMode(CodePermissionMode mode) async {
    final safeMode =
        mode == CodePermissionMode.bypassAll ? CodePermissionMode.manual : mode;
    if (_device != null && _token != null && _bridgeSessionId != null) {
      await client.setAgentPermissionMode(
        device: _device!,
        token: _token!,
        agentSessionId: _bridgeSessionId!,
        permissionMode: safeMode,
      );
    }
  }

  @override
  AgentLineTransport? get relay => _transport;

  @override
  void onConnectionLost(String reason, {required bool agentGone}) {
    _turnActive = false;
    if (agentGone) {
      _handleRelayFrame({'type': 'exit', 'message': reason});
    } else {
      _failPendingCmds(reason);
      _emit(AgentErrorEvent(reason));
    }
  }

  @override
  Future<void> dispose({bool killRemoteSession = false}) async {
    _agentEndFallbackTimer?.cancel();
    _denyAllPendingUi();
    for (final c in _pendingCmds.values) {
      if (!c.isCompleted) {
        c.completeError(StateError('pi engine disposed.'));
      }
    }
    _pendingCmds.clear();
    await _transportSub?.cancel();
    _transportSub = null;
    try {
      _transport?.sendEof();
    } catch (_) {}
    await _transport?.close();
    _transport = null;
    if (killRemoteSession &&
        _device != null &&
        _token != null &&
        _bridgeSessionId != null) {
      try {
        await client.deleteAgentSession(
          device: _device!,
          token: _token!,
          agentSessionId: _bridgeSessionId!,
        );
      } catch (_) {}
    }
    if (!_events.isClosed) {
      await _events.close();
    }
  }

  void _handleRelayFrame(Map<String, dynamic> frame) {
    final type = frame['type'] as String? ?? '';
    switch (type) {
      case 'line':
        _handleStdoutLine(frame['data'] as String? ?? '');
      case 'stderr':
        final text = (frame['data'] as String? ?? '').trim();
        if (text.isNotEmpty) {
          _emit(AgentNotice(
            severity: 'info',
            title: 'pi stderr',
            description: text,
          ));
        }
      case 'gap':
        _emit(AgentHistoryGap(
          missedBefore: (frame['missedBefore'] as num?)?.toInt() ?? 0,
          lastSeq: (frame['lastSeq'] as num?)?.toInt() ?? 0,
        ));
      case 'egress_blocked':
        final host = frame['host'] as String? ?? '';
        if (host.isNotEmpty) _emit(AgentEgressBlocked(host));
      case 'exit':
        _denyAllPendingUi();
        _failPendingCmds('pi process exited.');
        _emit(AgentProcessExited(
          exitCode: (frame['exitCode'] as num?)?.toInt(),
          message: frame['message'] as String? ?? 'pi exited.',
        ));
      case 'transport_closed':
      case 'transport_error':
        _denyAllPendingUi();
        recoverConnection();
      default:
        break;
    }
  }

  void _handleStdoutLine(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !trimmed.startsWith('{')) return;
    Map<String, dynamic> record;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map) return;
      record = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return;
    }

    final type = record['type'] as String? ?? '';
    switch (type) {
      case 'response':
        final id = record['id']?.toString();
        if (id == null) return;
        final completer = _pendingCmds.remove(id);
        if (completer == null || completer.isCompleted) return;
        if (record['success'] == true) {
          final data = record['data'];
          completer.complete(
            data is Map ? Map<String, dynamic>.from(data) : const {},
          );
        } else {
          completer.completeError(
            StateError(record['error'] as String? ?? 'pi command failed'),
          );
        }

      case 'message_update':
        final ev = record['assistantMessageEvent'];
        if (ev is! Map) return;
        final evType = ev['type'] as String? ?? '';
        if (evType == 'text_delta') {
          final delta = ev['delta'] as String? ?? '';
          if (delta.isNotEmpty) _emit(AgentTextDelta(delta));
        } else if (evType == 'thinking_delta') {
          final delta = ev['delta'] as String? ?? '';
          if (delta.isNotEmpty) _emit(AgentThoughtDelta(delta));
        }

      case 'tool_execution_start':
        final id = record['toolCallId'] as String? ??
            'pi_tool_${DateTime.now().microsecondsSinceEpoch}';
        final name = record['toolName'] as String? ?? 'tool';
        final args = record['args'] is Map
            ? Map<String, dynamic>.from(record['args'] as Map)
            : const <String, dynamic>{};
        final lower = name.toLowerCase();
        final isBash = lower == 'bash';
        final toolKind = isBash
            ? 'execute'
            : (lower == 'read'
                ? 'read'
                : (lower == 'edit' || lower == 'write' ? 'edit' : 'other'));
        final command = isBash ? args['command'] as String? : null;
        final cwd = args['cwd'] as String?;
        _toolMeta[id] = (
          name: name,
          kind: toolKind,
          command: command,
          cwd: cwd,
        );
        _emit(AgentToolCallEvent(
          id: id,
          toolName: name,
          title: command ?? args['path'] as String? ?? name,
          kind: toolKind,
          status: 'in_progress',
          input: args,
          command: command,
          cwd: cwd,
        ));

      case 'tool_execution_update':
        final id = record['toolCallId'] as String? ?? '';
        if (id.isEmpty) return;
        final meta = _toolMeta[id];
        final name = record['toolName'] as String? ?? meta?.name ?? 'tool';
        final partial = record['partialResult'] != null
            ? _extractPiToolResult(record['partialResult'])
            : null;
        final toolKind =
            meta?.kind ?? (name.toLowerCase() == 'bash' ? 'execute' : 'other');
        _emit(AgentToolCallEvent(
          id: id,
          toolName: name,
          title: meta?.command ?? name,
          kind: toolKind,
          status: 'in_progress',
          command: meta?.command,
          cwd: meta?.cwd,
          output: partial,
        ));

      case 'tool_execution_end':
        final id = record['toolCallId'] as String? ?? '';
        if (id.isEmpty) return;
        final meta = _toolMeta.remove(id);
        final name = record['toolName'] as String? ?? meta?.name ?? 'tool';
        final isErr = record['isError'] == true;
        final resultText = _extractPiToolResult(record['result']);
        final exitCode = _extractPiExitCode(record);
        final toolKind =
            meta?.kind ?? (name.toLowerCase() == 'bash' ? 'execute' : 'other');
        final failed = isErr || (exitCode != null && exitCode != 0);
        _emit(AgentToolCallEvent(
          id: id,
          toolName: name,
          title: meta?.command ?? name,
          kind: toolKind,
          status: failed ? 'failed' : 'completed',
          command: meta?.command,
          cwd: meta?.cwd,
          exitCode: exitCode,
          output: resultText,
          error: failed ? resultText : null,
        ));

      case 'extension_ui_request':
        _handleExtensionUiRequest(record);

      case 'compaction_end':
      case 'auto_compaction_end':
        // Only a compaction that produced a result happened: an aborted or
        // failed one ends without it.
        final result = record['result'];
        if (result is Map) {
          _emit(AgentContextCompacted(
            tokensBefore: (result['tokensBefore'] as num?)?.toInt(),
          ));
        }

      case 'agent_settled':
        _agentEndFallbackTimer?.cancel();
        _turnActive = false;
        unawaited(_refreshSessionStats());
        _emit(const AgentTurnCompleted('end_turn'));

      case 'agent_end':
        // Older pi versions emit agent_end without agent_settled; wait briefly
        // so retries/compaction or agent_settled can supersede it cleanly.
        _agentEndFallbackTimer?.cancel();
        _agentEndFallbackTimer = Timer(const Duration(milliseconds: 250), () {
          if (_turnActive) {
            _turnActive = false;
            unawaited(_refreshSessionStats());
            _emit(const AgentTurnCompleted('end_turn'));
          }
        });

      case 'error':
        final msg = record['error'] as String? ??
            record['message'] as String? ??
            'pi error';
        _emit(AgentErrorEvent(
          msg,
          authRequired: msg.toLowerCase().contains('auth') ||
              msg.toLowerCase().contains('api key') ||
              msg.toLowerCase().contains('login'),
        ));

      default:
        // Unknown record types are safely ignored.
        break;
    }
  }

  void _handleExtensionUiRequest(Map<String, dynamic> record) {
    final id = record['id']?.toString() ?? '';
    final method = record['method'] as String? ?? '';
    if (id.isEmpty || method.isEmpty) return;

    if (method == 'notify' || method == 'setStatus') {
      _emit(AgentNotice(
        severity: record['notifyType'] as String? ?? 'info',
        title: record['statusKey'] as String? ?? 'pi',
        description:
            record['message'] as String? ?? record['statusText'] as String?,
      ));
      return;
    }

    if (method == 'confirm' || method == 'select') {
      final title = record['title'] as String? ?? 'Allow pi action?';
      final message = record['message'] as String? ?? '';
      final rawOpts =
          (record['options'] as List?)?.whereType<String>().toList() ??
              const <String>[];
      final options = method == 'select' && rawOpts.isNotEmpty
          ? [
              for (final opt in rawOpts)
                AgentPermissionOption(
                  optionId: opt,
                  label: opt,
                  kind: opt.toLowerCase().contains('block') ||
                          opt.toLowerCase().contains('deny')
                      ? 'reject_once'
                      : 'allow_once',
                ),
            ]
          : const [
              AgentPermissionOption(
                optionId: 'allow',
                label: 'Allow',
                kind: 'allow_once',
              ),
              AgentPermissionOption(
                optionId: 'deny',
                label: 'Deny',
                kind: 'reject_once',
              ),
            ];

      final timeoutMs = (record['timeout'] as num?)?.toInt();
      final effectiveTimeout = timeoutMs != null && timeoutMs > 0
          ? Duration(milliseconds: timeoutMs)
          : permissionTimeout;
      final timer = Timer(effectiveTimeout, () {
        unawaited(answerPermission(id, cancelled: true));
      });
      _pendingUi[id] = (method: method, options: rawOpts, timer: timer);

      _emit(AgentPermissionRequested(
        AgentPermissionRequest(
          requestId: id,
          toolCallId: id,
          title: title,
          toolName: 'pi_tool',
          command: message.isNotEmpty ? message : null,
          options: options,
          timeout: effectiveTimeout,
        ),
      ));
    }
  }

  Future<void> _refreshSessionStats() async {
    try {
      final stats = await _sendCommand({'type': 'get_session_stats'});
      final ctx = stats['contextUsage'];
      // `tokens.total` is cumulative for the session, not what is in context.
      final used = (ctx is Map ? (ctx['tokens'] as num?)?.toInt() : null) ?? 0;
      final window =
          ctx is Map ? (ctx['contextWindow'] as num?)?.toInt() : null;
      final cost = (stats['cost'] as num?)?.toDouble();
      _emit(AgentUsageUpdated(
        AgentUsageSnapshot(
          usedTokens: used,
          contextWindow: window,
          costAmount: cost,
          costCurrency: cost != null ? 'USD' : null,
        ),
      ));
    } catch (_) {}
  }

  int? _extractPiExitCode(Map<String, dynamic> record) {
    final top = record['exitCode'] ?? record['exit_code'];
    if (top is num) return top.toInt();
    final res = record['result'];
    if (res is Map) {
      final direct = res['exitCode'] ?? res['exit_code'];
      if (direct is num) return direct.toInt();
      final details = res['details'];
      if (details is Map) {
        final det = details['exitCode'] ?? details['exit_code'];
        if (det is num) return det.toInt();
      }
    }
    return null;
  }

  String _extractPiToolResult(dynamic result) {
    if (result == null) return '';
    if (result is String) return result;
    if (result is Map && result['content'] is List) {
      final parts = <String>[];
      for (final item in result['content'] as List) {
        if (item is Map && item['text'] is String) {
          parts.add(item['text'] as String);
        }
      }
      if (parts.isNotEmpty) return parts.join('\n');
    }
    return jsonEncode(result);
  }

  void _emitConfigSnapshot() {
    _emit(AgentConfigUpdated(
      models: _models,
      currentModelId: _currentModelId,
      reasoningLevels: _thinkingLevels,
      currentReasoningLevel: _currentThinkingLevel,
    ));
  }

  Future<Map<String, dynamic>> _sendCommand(
    Map<String, dynamic> cmd, {
    Duration timeout = const Duration(seconds: 25),
  }) {
    final transport = _transport;
    if (transport == null) {
      return Future.error(StateError('pi transport not connected.'));
    }
    final id = 'pi_${_nextCmdId++}';
    final completer = Completer<Map<String, dynamic>>();
    _pendingCmds[id] = completer;
    transport.sendLine(jsonEncode({'id': id, ...cmd}));
    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _pendingCmds.remove(id);
        throw TimeoutException('pi command ${cmd['type']} timed out.');
      },
    );
  }

  void _denyAllPendingUi() {
    final ids = _pendingUi.keys.toList(growable: false);
    for (final id in ids) {
      final entry = _pendingUi.remove(id);
      entry?.timer?.cancel();
      sendAnswer(jsonEncode({
        'type': 'extension_ui_response',
        'id': id,
        'cancelled': true,
      }));
    }
  }

  void _failPendingCmds(String reason) {
    final entries = _pendingCmds.values.toList(growable: false);
    _pendingCmds.clear();
    for (final c in entries) {
      if (!c.isCompleted) {
        c.completeError(StateError(reason));
      }
    }
  }

  void _emit(AgentTurnEvent event) {
    if (!_events.isClosed) {
      _events.add(event);
    }
  }
}
