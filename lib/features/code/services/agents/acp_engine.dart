import 'dart:async';
import 'dart:convert';

import '../../domain/code_models.dart';
import '../bridge_client.dart';
import 'agent_engine.dart';
import 'opencode_refusal.dart';

/// Agent Client Protocol (ACP v1) JSON-RPC 2.0 client over the bridge's
/// LF-delimited stdio relay.
///
/// Primary target: Google Antigravity (`agy acp`), and compatible with any
/// standard ACP server. Models and reasoning levels come strictly from the
/// protocol's `configOptions` — zero hardcoded model lists.
class AcpEngine implements AgentEngine {
  AcpEngine({
    required this.client,
    this.kind = CodeEngineKind.agy,
    this.transportFactory,
    this.permissionTimeout = const Duration(minutes: 5),
    this.reconnectDelays = defaultReconnectDelays,
    this.silenceBeforeRefusalCheck = const Duration(seconds: 12),
  });

  final LocalBridgeClient client;
  @override
  final CodeEngineKind kind;
  final AgentLineTransport Function(
    BridgeDevice device,
    String token,
    String bridgeSessionId,
  )? transportFactory;
  final Duration permissionTimeout;

  /// Waits between attempts to reopen a dropped relay socket, about five
  /// minutes in all. The agent keeps working on the bridge meanwhile.
  final List<Duration> reconnectDelays;

  /// How long an OpenCode turn may say nothing before its log is checked for
  /// a usage-limit refusal.
  final Duration silenceBeforeRefusalCheck;

  DateTime _lastUpdateAt = DateTime.now();
  Timer? _refusalTimer;

  /// Ends the turn if OpenCode was refused for a usage limit, which it does
  /// not report over ACP.
  void _watchForRefusal(String sessionId) {
    final device = _device;
    final token = _token;
    final command = opencodeRefusalCommand(sessionId);
    if (kind != CodeEngineKind.opencode ||
        device == null ||
        token == null ||
        command == null) {
      return;
    }
    // Some slack for a paired device whose clock is a little behind.
    final since = DateTime.now().subtract(const Duration(seconds: 10));
    _lastUpdateAt = DateTime.now();
    var checking = false;
    _refusalTimer = Timer.periodic(silenceBeforeRefusalCheck, (timer) async {
      final quiet = DateTime.now().difference(_lastUpdateAt);
      if (checking ||
          quiet < silenceBeforeRefusalCheck ||
          _pendingPermissions.isNotEmpty) {
        return;
      }
      checking = true;
      try {
        final result = await client.execCommand(
          device: device,
          token: token,
          command: command,
          title: 'OpenCode usage limit check',
          timeoutSeconds: 20,
        );
        final message = opencodeRefusalMessage(result.output, since: since);
        if (message != null && timer.isActive) {
          timer.cancel();
          _sendNotification('session/cancel', {'sessionId': sessionId});
          _failPendingRpcsWith(_TurnRefused(message));
        }
      } catch (_) {
        // The check is best effort; the turn keeps waiting.
      } finally {
        checking = false;
      }
    });
  }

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

  /// What the agent has said in the current turn.
  final StringBuffer _turnText = StringBuffer();

  /// Antigravity's whole reply when Google wants the account verified. Over
  /// ACP it sends only this; the link is printed by its command line.
  static final _verificationRequired =
      RegExp(r'^\u26A0\uFE0F?\s*Verification Required$');

  /// What the same process answers once the account has been verified after
  /// it started.
  static final _licenseRefused =
      RegExp(r'^⚠️?\s*You do not have a valid license of this product');
  static final _verificationLink =
      RegExp(r'https://accounts\.google\.com/[^\s"<>]+');

  Future<String> _verificationHelp() async {
    const intro =
        'Google wants to verify your account before Antigravity can answer.';
    final device = _device;
    final token = _token;
    if (device != null && token != null) {
      try {
        final result = await client.execCommand(
          device: device,
          token: token,
          command: 'agy -p hi 2>&1',
          title: 'Antigravity verification link',
          timeoutSeconds: 45,
        );
        final link = _verificationLink.firstMatch(result.output)?.group(0);
        if (link != null) {
          return '\n\n$intro\n\n[Verify with Google]($link)\n\n'
              'When you are done, send your message again.';
        }
        if (result.exitCode == 0) {
          return '\n\nYour Google account is already verified. Send your '
              'message again and Antigravity will answer.';
        }
      } catch (_) {
        // Fall through to the manual steps.
      }
    }
    return '\n\n$intro Open a terminal, run `agy -p hi` and open the link '
        'it prints. Then send your message again.';
  }

  /// The running attempt to reopen a dropped socket, if any.
  Future<void>? _recovery;

  /// Answers to the agent that could not be written while the socket was down.
  final List<String> _unsentReplies = [];

  final StreamController<AgentTurnEvent> _events =
      StreamController<AgentTurnEvent>.broadcast();

  AgentLineTransport? _transport;
  StreamSubscription<Map<String, dynamic>>? _transportSub;
  BridgeDevice? _device;
  String? _token;
  String? _bridgeSessionId;
  String? _protocolSessionId;

  int _nextRpcId = 1;
  final Map<int, Completer<Map<String, dynamic>>> _pendingRpc = {};
  final Map<String,
          ({dynamic rpcId, List<AgentPermissionOption> options, Timer? timer})>
      _pendingPermissions = {};

  bool _replayingHistory = false;
  bool _loadSessionSupported = false;

  /// Antigravity checks the Google account when its process starts and keeps
  /// that answer, so a turn refused over the account needs a new process.
  bool _restartBeforeNextPrompt = false;
  String _cwd = '';
  bool _egressFilter = false;
  CodePermissionMode _permissionMode = CodePermissionMode.manual;
  final Map<
      String,
      ({
        String kind,
        String toolName,
        String title,
        String? command,
        String? cwd,
        String? terminalId,
      })> _toolCallMeta = {};
  final Map<
      String,
      ({
        String toolCallId,
        String? command,
        String? cwd,
        bool canCancel,
      })> _terminalMeta = {};
  String? _modelConfigId;
  String? _thoughtConfigId;
  String? _modeConfigId;
  List<AgentModelOption> _lastModels = const [];
  String? _currentModelId;
  List<String> _lastReasoningLevels = const [];
  String? _currentReasoningLevel;
  List<String> _lastModes = const [];
  String? _currentMode;
  List<AgentSlashCommand> _lastCommands = const [];

  @override
  Stream<AgentTurnEvent> get events => _events.stream;

  @override
  String? get bridgeSessionId => _bridgeSessionId;

  @override
  String? get protocolSessionId => _protocolSessionId;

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
    _cwd = cwd;
    _egressFilter = enableEgressFilter;

    String bridgeSid;
    String resolvedCwd = cwd;
    if (existingBridgeSessionId != null && existingBridgeSessionId.isNotEmpty) {
      try {
        final info = await client.getAgentSession(
          device: device,
          token: token,
          agentSessionId: existingBridgeSessionId,
        );
        if (info['status'] == 'running') {
          bridgeSid = existingBridgeSessionId;
          resolvedCwd = (info['cwd'] as String?) ?? cwd;
        } else {
          final started = await client.startAgentSession(
            device: device,
            token: token,
            agentId: kind.wireId,
            cwd: cwd,
            permissionMode: permissionMode,
            egressFilter: enableEgressFilter,
          );
          bridgeSid = started['id'] as String;
          resolvedCwd = (started['cwd'] as String?) ?? cwd;
        }
      } catch (_) {
        final started = await client.startAgentSession(
          device: device,
          token: token,
          agentId: kind.wireId,
          cwd: cwd,
          permissionMode: permissionMode,
          egressFilter: enableEgressFilter,
        );
        bridgeSid = started['id'] as String;
        resolvedCwd = (started['cwd'] as String?) ?? cwd;
      }
    } else {
      final started = await client.startAgentSession(
        device: device,
        token: token,
        agentId: kind.wireId,
        cwd: cwd,
        permissionMode: permissionMode,
        egressFilter: enableEgressFilter,
      );
      bridgeSid = started['id'] as String;
      resolvedCwd = (started['cwd'] as String?) ?? cwd;
    }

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

    // 1. ACP initialize handshake
    final initRes = await _sendRpc('initialize', {
      'protocolVersion': 1,
      'clientInfo': {'name': 'blorple', 'version': '1.0'},
      'clientCapabilities': {
        'fs': {'readTextFile': false, 'writeTextFile': false},
        'terminal': false,
        'session': {
          'notices': <String, dynamic>{},
        },
      },
    });
    final agentCaps = initRes['agentCapabilities'];
    if (agentCaps is Map) {
      _loadSessionSupported = agentCaps['loadSession'] == true;
    }

    // 2. Load existing session (suppressing duplicate replay) or create new
    Map<String, dynamic> sessionRes;
    if (existingProtocolSessionId != null &&
        existingProtocolSessionId.isNotEmpty &&
        _loadSessionSupported) {
      _replayingHistory = true;
      try {
        sessionRes = await _sendRpc('session/load', {
          'sessionId': existingProtocolSessionId,
          'cwd': resolvedCwd,
          'mcpServers': const <dynamic>[],
        });
        _protocolSessionId =
            (sessionRes['sessionId'] as String?) ?? existingProtocolSessionId;
      } catch (_) {
        // Fallback to a fresh session if old protocol session expired.
        sessionRes = await _sendRpc('session/new', {
          'cwd': resolvedCwd,
          'mcpServers': const <dynamic>[],
        });
        _protocolSessionId = sessionRes['sessionId'] as String? ?? '';
      } finally {
        _replayingHistory = false;
      }
    } else {
      sessionRes = await _sendRpc('session/new', {
        'cwd': resolvedCwd,
        'mcpServers': const <dynamic>[],
      });
      _protocolSessionId = sessionRes['sessionId'] as String? ?? '';
    }

    _applyConfigOptionsPayload(
        sessionRes['configOptions'], sessionRes['modes']);

    // Apply preferred model/reasoning only if advertised by the agent
    if (preferredModelId != null &&
        preferredModelId.isNotEmpty &&
        _lastModels.any((m) => m.id == preferredModelId) &&
        preferredModelId != _currentModelId) {
      await setModel(preferredModelId);
    }
    if (preferredReasoningLevel != null &&
        preferredReasoningLevel.isNotEmpty &&
        _lastReasoningLevels.contains(preferredReasoningLevel) &&
        preferredReasoningLevel != _currentReasoningLevel) {
      await setReasoningLevel(preferredReasoningLevel);
    }

    await setPermissionMode(permissionMode);

    return AgentSessionHandle(
      bridgeSessionId: bridgeSid,
      protocolSessionId: _protocolSessionId ?? '',
      cwd: resolvedCwd,
      models: _lastModels,
      currentModelId: _currentModelId,
      reasoningLevels: _lastReasoningLevels,
      currentReasoningLevel: _currentReasoningLevel,
      commands: _lastCommands,
    );
  }

  /// Replaces the agent's process and loads the same conversation into it.
  Future<void> _restartAgent() async {
    final device = _device!;
    final token = _token!;
    final old = _bridgeSessionId;
    await _transportSub?.cancel();
    _transportSub = null;
    await _transport?.close();
    _transport = null;
    if (old != null) {
      try {
        await client.deleteAgentSession(
          device: device,
          token: token,
          agentSessionId: old,
        );
      } catch (_) {
        // Already gone; a new one is started either way.
      }
    }
    await startOrResume(
      device: device,
      token: token,
      cwd: _cwd,
      existingProtocolSessionId: _protocolSessionId,
      permissionMode: _permissionMode,
      enableEgressFilter: _egressFilter,
      preferredModelId: _currentModelId,
      preferredReasoningLevel: _currentReasoningLevel,
    );
    _restartBeforeNextPrompt = false;
  }

  @override
  Future<void> prompt(String text, {List<String>? images}) async {
    var sid = _protocolSessionId;
    if (sid == null || sid.isEmpty) {
      throw StateError('ACP session not initialized.');
    }
    final blocks = <Map<String, dynamic>>[
      {'type': 'text', 'text': text},
      if (images != null)
        for (final img in images)
          {
            'type': 'image',
            'data': img,
            'mimeType': 'image/jpeg',
          },
    ];
    try {
      if (_restartBeforeNextPrompt) {
        await _restartAgent();
        sid = _protocolSessionId!;
      } else if (_transport?.isConnected != true) {
        await reconnect();
      }
      _turnText.clear();
      _watchForRefusal(sid);
      // No deadline: a turn that runs sub-agents or a long build can stay
      // silent for hours. It ends on the agent's answer, its exit, a lost
      // bridge connection or the user pressing Stop.
      final res = await _sendRpc(
          'session/prompt',
          {
            'sessionId': sid,
            'prompt': blocks,
          },
          timeout: null);
      if (res['usage'] is Map) {
        _emitUsageFromMap(Map<String, dynamic>.from(res['usage'] as Map));
      }
      if (kind == CodeEngineKind.agy) {
        final reply = _turnText.toString().trim();
        if (_verificationRequired.hasMatch(reply)) {
          _restartBeforeNextPrompt = true;
          _emit(AgentTextDelta(await _verificationHelp()));
        } else if (_licenseRefused.hasMatch(reply)) {
          _restartBeforeNextPrompt = true;
          _emit(const AgentTextDelta(
            '\n\nIf you just verified your Google account, send your message '
            'again. Blorple will restart Antigravity for it.',
          ));
        }
      }
      final stopReason = (res['stopReason'] as String?) ?? 'end_turn';
      _emit(AgentTurnCompleted(stopReason));
    } catch (e) {
      final msg = e is StateError ? e.message : e.toString();
      final authReq = _looksLikeAuthError(msg);
      _emit(AgentErrorEvent(msg, authRequired: authReq));
      rethrow;
    } finally {
      _refusalTimer?.cancel();
      _refusalTimer = null;
    }
  }

  @override
  Future<void> cancel() async {
    // Deny any pending permission requests immediately so nothing races to allow.
    _denyAllPendingPermissions();
    final sid = _protocolSessionId;
    if (sid == null || sid.isEmpty) return;
    _sendNotification('session/cancel', {'sessionId': sid});
  }

  @override
  Future<bool> stopCommand({
    required String toolCallId,
    String? processId,
  }) async {
    final sid = _protocolSessionId;
    if (sid == null || sid.isEmpty) return false;
    final terminalId = processId ??
        _toolCallMeta[toolCallId]?.terminalId ??
        (_terminalMeta.containsKey(toolCallId) ? toolCallId : null);
    if (terminalId == null || terminalId.isEmpty) return false;
    final meta = _terminalMeta[terminalId];
    if (meta == null || !meta.canCancel) return false;
    try {
      await _sendRpc(
        'terminal/cancel',
        {'sessionId': sid, 'terminalId': terminalId},
        timeout: const Duration(seconds: 5),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> answerPermission(
    String requestId, {
    String? selectedOptionId,
    bool approved = false,
    bool cancelled = false,
  }) async {
    final pending = _pendingPermissions.remove(requestId);
    if (pending == null) return;
    pending.timer?.cancel();

    Map<String, dynamic> outcome;
    if (cancelled) {
      outcome = {'outcome': 'cancelled'};
    } else if (selectedOptionId != null && selectedOptionId.isNotEmpty) {
      outcome = {'outcome': 'selected', 'optionId': selectedOptionId};
    } else if (approved) {
      final allowOpt = pending.options
          .where((o) => o.kind == 'allow_once' || o.isAllow)
          .firstOrNull;
      outcome = allowOpt != null
          ? {'outcome': 'selected', 'optionId': allowOpt.optionId}
          : {'outcome': 'cancelled'};
    } else {
      final rejectOpt = pending.options
          .where((o) => o.kind == 'reject_once' || o.isReject)
          .firstOrNull;
      outcome = rejectOpt != null
          ? {'outcome': 'selected', 'optionId': rejectOpt.optionId}
          : {'outcome': 'cancelled'};
    }

    _sendRpcResult(pending.rpcId, {'outcome': outcome});
  }

  @override
  Future<void> setModel(String modelId, {String? provider}) async {
    final sid = _protocolSessionId;
    final cfgId = _modelConfigId;
    if (sid == null || sid.isEmpty || cfgId == null) return;
    final res = await _sendRpc('session/set_config_option', {
      'sessionId': sid,
      'configId': cfgId,
      'value': modelId,
    });
    _applyConfigOptionsPayload(res['configOptions'], null);
  }

  @override
  Future<void> setReasoningLevel(String level) async {
    final sid = _protocolSessionId;
    final cfgId = _thoughtConfigId;
    if (sid == null || sid.isEmpty || cfgId == null) return;
    final res = await _sendRpc('session/set_config_option', {
      'sessionId': sid,
      'configId': cfgId,
      'value': level,
    });
    _applyConfigOptionsPayload(res['configOptions'], null);
  }

  @override
  Future<void> setPermissionMode(CodePermissionMode mode) async {
    _permissionMode = mode;
    final sid = _protocolSessionId;
    final cfgId = _modeConfigId;
    if (sid == null || sid.isEmpty || cfgId == null || _lastModes.isEmpty) {
      return;
    }
    // Map only to conservative advertised ACP modes; never invent a looser one
    // and never map Bypass all.
    final safeMode =
        mode == CodePermissionMode.bypassAll ? CodePermissionMode.manual : mode;
    final target = _matchAdvertisedMode(safeMode, _lastModes);
    if (target == null || target == _currentMode) return;
    try {
      final res = await _sendRpc('session/set_config_option', {
        'sessionId': sid,
        'configId': cfgId,
        'value': target,
      });
      _applyConfigOptionsPayload(res['configOptions'], null);
    } catch (_) {
      // Ignore if agent rejects mode switch in current state.
    }
  }

  String? _matchAdvertisedMode(CodePermissionMode mode, List<String> modes) {
    final preferred = switch (mode) {
      CodePermissionMode.manual => const ['ask', 'default', 'manual', 'safe'],
      CodePermissionMode.plan => const [
          'plan',
          'architect',
          'read_only',
          'ask'
        ],
      CodePermissionMode.acceptEdits => const ['accept_edits', 'edit', 'ask'],
      CodePermissionMode.build => const ['code', 'build', 'auto_edit', 'ask'],
      CodePermissionMode.bypassAll => const ['ask', 'default'],
    };
    for (final candidate in preferred) {
      for (final m in modes) {
        if (m.toLowerCase() == candidate) return m;
      }
    }
    return null;
  }

  @override
  Future<void> reconnect() async {
    final recovering = _recovery;
    if (recovering != null) return recovering;
    final transport = _transport;
    if (transport == null) return;
    await _reopen(transport);
  }

  Future<void> _reopen(AgentLineTransport transport) async {
    // Frames missed while the socket was down, the turn's answer included,
    // are replayed by the bridge after this sequence number.
    await transport.connect(afterSeq: transport.lastSeq);
    final replies = List<String>.of(_unsentReplies);
    _unsentReplies.clear();
    replies.forEach(transport.sendLine);
  }

  Future<void> _recoverTransport() async {
    Object? lastError;
    for (final delay in reconnectDelays) {
      await Future<void>.delayed(delay);
      final transport = _transport;
      if (transport == null || _events.isClosed) return;
      if (transport.isConnected) return;
      try {
        await _reopen(transport);
        return;
      } catch (e) {
        lastError = e;
      }
    }
    _failPendingRpcs(
      'Lost the connection to the bridge and could not get it back. '
      'Check that the bridge is running, then send your message again.'
      '${lastError == null ? '' : ' ($lastError)'}',
    );
  }

  @override
  Future<void> dispose({bool killRemoteSession = false}) async {
    _refusalTimer?.cancel();
    _denyAllPendingPermissions();
    for (final completer in _pendingRpc.values) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('ACP engine disposed.'));
      }
    }
    _pendingRpc.clear();
    await _transportSub?.cancel();
    _transportSub = null;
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
        final raw = frame['data'] as String? ?? '';
        _handleStdoutLine(raw);
      case 'stderr':
        final text = (frame['data'] as String? ?? '').trim();
        if (text.isNotEmpty) {
          _emit(AgentNotice(
            severity: 'info',
            title: '${kind.displayName} stderr',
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
        _denyAllPendingPermissions();
        _failPendingRpcs('Agent process exited.');
        _emit(AgentProcessExited(
          exitCode: (frame['exitCode'] as num?)?.toInt(),
          message: '${kind.displayName} exited.',
        ));
      case 'transport_closed':
      case 'transport_error':
        // Connection dropped: any unanswered permission request is a DENY.
        // The turn itself is still running on the bridge, so reconnect.
        _denyAllPendingPermissions();
        _recovery ??= _recoverTransport().whenComplete(() => _recovery = null);
      default:
        // Unknown relay frame types are safely ignored.
        break;
    }
  }

  void _handleStdoutLine(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    // Safely ignore non-JSON banner/noise lines on stdout.
    if (!trimmed.startsWith('{')) return;
    Map<String, dynamic> msg;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map) return;
      msg = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return;
    }

    final hasMethod = msg['method'] is String;
    final hasId = msg.containsKey('id') && msg['id'] != null;

    // 1. JSON-RPC Response to our request
    if (!hasMethod && hasId) {
      final idNum = (msg['id'] is num)
          ? (msg['id'] as num).toInt()
          : int.tryParse(msg['id'].toString());
      if (idNum == null) return;
      final completer = _pendingRpc.remove(idNum);
      if (completer == null || completer.isCompleted) return;
      if (msg['error'] != null) {
        final errObj = msg['error'];
        final errMsg = errObj is Map
            ? (errObj['message'] as String? ?? errObj.toString())
            : errObj.toString();
        completer.completeError(StateError(errMsg));
      } else {
        final result = msg['result'];
        completer.complete(
          result is Map ? Map<String, dynamic>.from(result) : const {},
        );
      }
      return;
    }

    // 2. JSON-RPC Request from Agent -> Client (e.g. session/request_permission)
    if (hasMethod && hasId) {
      final method = msg['method'] as String;
      final params = msg['params'] is Map
          ? Map<String, dynamic>.from(msg['params'] as Map)
          : const <String, dynamic>{};
      if (method == 'session/request_permission') {
        _handlePermissionRequest(msg['id'], params);
      } else {
        // Unknown agent->client method: return JSON-RPC method not found safely.
        _sendRpcError(msg['id'], -32601, 'Method not supported: $method');
      }
      return;
    }

    // 3. JSON-RPC Notification from Agent (e.g. session/update)
    if (hasMethod) {
      final method = msg['method'] as String;
      final params = msg['params'] is Map
          ? Map<String, dynamic>.from(msg['params'] as Map)
          : const <String, dynamic>{};
      if (method == 'session/update') {
        _handleSessionUpdate(params);
      }
      // Unknown notifications are silently ignored per ACP forward compatibility.
    }
  }

  void _handleSessionUpdate(Map<String, dynamic> params) {
    _lastUpdateAt = DateTime.now();
    final updateRaw = params['update'];
    if (updateRaw is! Map) return;
    final update = Map<String, dynamic>.from(updateRaw);
    final kindStr = update['sessionUpdate'] as String? ?? '';

    switch (kindStr) {
      case 'agent_message_chunk':
        if (_replayingHistory) return;
        final text = _extractTextContent(update['content']);
        if (text.isNotEmpty) {
          _turnText.write(text);
          _emit(AgentTextDelta(
            text,
            messageId: update['messageId'] as String?,
          ));
        }

      case 'agent_thought_chunk':
        if (_replayingHistory) return;
        final text = _extractTextContent(update['content']);
        if (text.isNotEmpty) {
          _emit(AgentThoughtDelta(text));
        }

      case 'user_message_chunk':
        // History replay of user messages — already stored in Blorple session.
        return;

      case 'tool_call':
      case 'tool_call_update':
        if (_replayingHistory) return;
        final toolCallId = update['toolCallId'] as String? ?? '';
        if (toolCallId.isEmpty) return;
        final prev = _toolCallMeta[toolCallId];
        final toolName = (update['name'] as String?) ??
            prev?.toolName ??
            (update['kind'] as String?) ??
            'agent_tool';
        final toolKind = (update['kind'] as String?) ?? prev?.kind ?? 'other';
        final title = (update['title'] as String?) ?? prev?.title ?? toolName;
        final parsedContent = _parseToolContentList(update['content']);
        final locs = <String>[];
        if (update['locations'] is List) {
          for (final l in update['locations'] as List) {
            if (l is Map && l['path'] is String) {
              final line = l['line'];
              locs.add(
                  line != null ? '${l['path']}:$line' : l['path'] as String);
            }
          }
        }
        final rawInput = update['rawInput'] is Map
            ? Map<String, dynamic>.from(update['rawInput'] as Map)
            : (update['rawInput'] != null
                ? <String, dynamic>{'input': update['rawInput']}
                : const <String, dynamic>{});
        final meta = update['_meta'] is Map
            ? Map<String, dynamic>.from(update['_meta'] as Map)
            : const <String, dynamic>{};
        final termMeta = _parseAcpTerminalMeta(meta);
        final terminalId =
            termMeta.terminalId ?? parsedContent.terminalId ?? prev?.terminalId;
        final command = _extractCommand(rawInput) ??
            termMeta.command ??
            prev?.command ??
            (toolKind == 'execute' ? title : null);
        final cwd = (rawInput['cwd'] as String?) ?? termMeta.cwd ?? prev?.cwd;
        final rawOutput = update['rawOutput'] is String
            ? update['rawOutput'] as String
            : (update['rawOutput'] != null
                ? jsonEncode(update['rawOutput'])
                : null);
        final rawOutputExit = update['rawOutput'] is Map
            ? (((update['rawOutput'] as Map)['exitCode'] ??
                    (update['rawOutput'] as Map)['exit_code']) as num?)
                ?.toInt()
            : null;
        final exitCode = termMeta.exitCode ?? rawOutputExit;

        var status = (update['status'] as String?) ??
            (kindStr == 'tool_call' ? 'pending' : 'in_progress');
        if (termMeta.hasExit &&
            status != 'completed' &&
            status != 'failed' &&
            status != 'cancelled') {
          status = (termMeta.signal != null && termMeta.signal!.isNotEmpty)
              ? 'cancelled'
              : (exitCode != null && exitCode != 0 ? 'failed' : 'completed');
        } else if (status == 'completed' && exitCode != null && exitCode != 0) {
          status = 'failed';
        }

        String? outputText;
        var appendOutput = false;
        if (parsedContent.text != null) {
          outputText = parsedContent.text;
        } else if (termMeta.outputDelta != null) {
          outputText = termMeta.outputDelta;
          appendOutput = true;
        } else if (termMeta.output != null && rawOutput == null) {
          outputText = termMeta.output;
          appendOutput = kindStr == 'tool_call_update';
        } else {
          outputText = rawOutput;
        }

        _toolCallMeta[toolCallId] = (
          kind: toolKind,
          toolName: toolName,
          title: title,
          command: command,
          cwd: cwd,
          terminalId: terminalId,
        );
        if (terminalId != null && terminalId.isNotEmpty) {
          final existingTerm = _terminalMeta[terminalId];
          _terminalMeta[terminalId] = (
            toolCallId: toolCallId,
            command: command ?? existingTerm?.command,
            cwd: cwd ?? existingTerm?.cwd,
            canCancel: existingTerm?.canCancel ?? false,
          );
        }

        final canCancel = terminalId != null &&
            (_terminalMeta[terminalId]?.canCancel == true);

        _emit(AgentToolCallEvent(
          id: toolCallId,
          toolName: toolName,
          title: title,
          kind: toolKind,
          status: status,
          input: rawInput,
          output: outputText,
          appendOutput: appendOutput,
          command: command,
          cwd: cwd,
          processId: terminalId,
          exitCode: exitCode,
          canCancelIndividually: canCancel,
          diffPath: parsedContent.diffPath,
          diffOldText: parsedContent.diffOld,
          diffNewText: parsedContent.diffNew,
          locations: locs,
        ));

      case 'terminal_update':
        if (_replayingHistory) return;
        final terminalId = (update['terminalId'] as String?) ??
            (update['terminal_id'] as String?) ??
            '';
        if (terminalId.isEmpty) return;
        final existingTerm = _terminalMeta[terminalId];
        final toolCallId = (update['toolCallId'] as String?) ??
            existingTerm?.toolCallId ??
            terminalId;
        final rawCmd = update['command'];
        final command = rawCmd is List
            ? rawCmd.join(' ')
            : (rawCmd as String?) ?? existingTerm?.command;
        final cwd = (update['cwd'] as String?) ?? existingTerm?.cwd;
        final caps = update['capabilities'];
        final canCancel = caps is Map
            ? (caps.containsKey('cancel') &&
                caps['cancel'] != false &&
                caps['cancel'] != null)
            : (existingTerm?.canCancel ?? false);
        final exitStatus = update['exitStatus'] is Map
            ? Map<String, dynamic>.from(update['exitStatus'] as Map)
            : null;
        final exitCode =
            ((exitStatus?['exitCode'] ?? exitStatus?['exit_code']) as num?)
                ?.toInt();
        final signal = exitStatus?['signal'] as String?;
        String status;
        if (exitStatus != null) {
          if (signal != null && signal.isNotEmpty) {
            status = 'cancelled';
          } else if (exitCode != null && exitCode != 0) {
            status = 'failed';
          } else {
            status = 'completed';
          }
        } else {
          final rawStatus = (update['status'] as String?)?.toLowerCase();
          status = switch (rawStatus) {
            'completed' => 'completed',
            'failed' => 'failed',
            'cancelled' || 'canceled' || 'stopped' => 'cancelled',
            _ => 'in_progress',
          };
        }
        final output = update['output'] as String?;

        _terminalMeta[terminalId] = (
          toolCallId: toolCallId,
          command: command,
          cwd: cwd,
          canCancel: canCancel,
        );
        _toolCallMeta[toolCallId] = (
          kind: 'execute',
          toolName: 'terminal',
          title: command ?? terminalId,
          command: command,
          cwd: cwd,
          terminalId: terminalId,
        );

        _emit(AgentToolCallEvent(
          id: toolCallId,
          toolName: 'terminal',
          title: command ?? terminalId,
          kind: 'execute',
          status: status,
          command: command,
          cwd: cwd,
          processId: terminalId,
          exitCode: exitCode,
          output: output,
          appendOutput: false,
          canCancelIndividually: canCancel,
        ));

      case 'terminal_output_chunk':
        if (_replayingHistory) return;
        final terminalId = (update['terminalId'] as String?) ??
            (update['terminal_id'] as String?) ??
            '';
        if (terminalId.isEmpty) return;
        final chunk = (update['data'] as String?) ??
            (update['chunk'] as String?) ??
            (update['output'] as String?) ??
            '';
        if (chunk.isEmpty) return;
        final existingTerm = _terminalMeta[terminalId];
        final toolCallId = (update['toolCallId'] as String?) ??
            existingTerm?.toolCallId ??
            terminalId;
        final command = existingTerm?.command;
        final cwd = existingTerm?.cwd;
        final canCancel = existingTerm?.canCancel ?? false;
        _emit(AgentToolCallEvent(
          id: toolCallId,
          toolName: 'terminal',
          title: command ?? terminalId,
          kind: 'execute',
          status: 'in_progress',
          command: command,
          cwd: cwd,
          processId: terminalId,
          output: chunk,
          appendOutput: true,
          canCancelIndividually: canCancel,
        ));

      case 'plan':
        final rawEntries = update['entries'] as List? ?? const [];
        final entries = <AgentPlanEntry>[
          for (final e in rawEntries)
            if (e is Map)
              AgentPlanEntry(
                content: e['content'] as String? ?? '',
                priority: e['priority'] as String? ?? 'medium',
                status: e['status'] as String? ?? 'pending',
              ),
        ];
        _emit(AgentPlanUpdated(entries));

      case 'usage_update':
        _emitUsageFromMap(update);

      case 'config_option_update':
        _applyConfigOptionsPayload(update['configOptions'], null);

      case 'current_mode_update':
        final nextMode = update['currentModeId'] as String?;
        if (nextMode != null && nextMode.isNotEmpty) {
          _currentMode = nextMode;
          _emitConfigSnapshot();
        }

      case 'available_commands_update':
        final rawCmds = update['availableCommands'] as List? ?? const [];
        _lastCommands = [
          for (final c in rawCmds)
            if (c is Map && c['name'] is String)
              AgentSlashCommand(
                name: c['name'] as String,
                description: c['description'] as String?,
              ),
        ];
        _emit(AgentCommandsUpdated(_lastCommands));

      case 'notice':
        _emit(AgentNotice(
          severity: update['severity'] as String? ?? 'info',
          title: update['title'] as String? ?? kind.displayName,
          description: update['description'] as String?,
        ));

      default:
        // Unknown sessionUpdate variants MUST be ignored safely without crashing.
        break;
    }
  }

  void _handlePermissionRequest(dynamic rpcId, Map<String, dynamic> params) {
    final toolCall = params['toolCall'] is Map
        ? Map<String, dynamic>.from(params['toolCall'] as Map)
        : const <String, dynamic>{};
    final toolCallId =
        (toolCall['toolCallId'] as String?) ?? 'perm_${rpcId.toString()}';
    final title =
        (toolCall['title'] as String?) ?? 'Allow ${kind.displayName} action?';
    final toolName = (toolCall['name'] as String?) ??
        (toolCall['kind'] as String?) ??
        'agent_tool';
    final toolKind = (toolCall['kind'] as String?) ?? 'other';
    final parsedContent = _parseToolContentList(toolCall['content']);
    final rawInput = toolCall['rawInput'] is Map
        ? Map<String, dynamic>.from(toolCall['rawInput'] as Map)
        : const <String, dynamic>{};
    final command = rawInput['command'] as String? ??
        rawInput['cmd'] as String? ??
        parsedContent.text;
    final path = parsedContent.diffPath ??
        rawInput['path'] as String? ??
        rawInput['file_path'] as String?;

    final rawOpts = params['options'] as List? ?? const [];
    final options = <AgentPermissionOption>[
      for (final o in rawOpts)
        if (o is Map && o['optionId'] is String)
          AgentPermissionOption(
            optionId: o['optionId'] as String,
            label: o['name'] as String? ?? (o['optionId'] as String),
            kind: o['kind'] as String? ?? 'allow_once',
          ),
    ];

    final requestId = 'acp_perm_${rpcId.toString()}';
    // Fail-closed timeout: unanswered permission request is ALWAYS a deny!
    final timer = Timer(permissionTimeout, () {
      unawaited(answerPermission(requestId, cancelled: true));
    });
    _pendingPermissions[requestId] = (
      rpcId: rpcId,
      options: options,
      timer: timer,
    );

    _emit(AgentPermissionRequested(
      AgentPermissionRequest(
        requestId: requestId,
        toolCallId: toolCallId,
        title: title,
        toolName: toolName,
        kind: toolKind,
        command: command,
        path: path,
        diffOldText: parsedContent.diffOld,
        diffNewText: parsedContent.diffNew,
        options: options,
        timeout: permissionTimeout,
      ),
    ));
  }

  void _applyConfigOptionsPayload(dynamic rawConfigOptions, dynamic rawModes) {
    var changed = false;

    if (rawConfigOptions is List) {
      final discoveredModels = <AgentModelOption>[];
      final discoveredThoughts = <String>[];
      final discoveredModes = <String>[];

      for (final item in rawConfigOptions) {
        if (item is! Map) continue;
        final id = item['id'] as String? ?? '';
        final category = (item['category'] as String? ?? '').toLowerCase();
        final type = (item['type'] as String? ?? 'select').toLowerCase();
        if (type != 'select') continue;
        final currentVal = item['currentValue']?.toString();
        final flatOpts = _flattenSelectOptions(item['options']);

        if (category == 'model' || id == 'model') {
          _modelConfigId = id;
          _currentModelId = currentVal;
          for (final opt in flatOpts) {
            discoveredModels.add(AgentModelOption(
              id: opt.value,
              name: kind.modelTitle(opt.name),
              providerId: 'agent:${kind.wireId}',
              providerLabel: kind.displayName,
              engine: kind,
              description: opt.description,
            ));
          }
          changed = true;
        } else if (category == 'thought_level' ||
            id == 'thought_level' ||
            id == 'reasoning_effort') {
          _thoughtConfigId = id;
          _currentReasoningLevel = currentVal;
          for (final opt in flatOpts) {
            discoveredThoughts.add(opt.value);
          }
          changed = true;
        } else if (category == 'mode' || id == 'mode') {
          _modeConfigId = id;
          _currentMode = currentVal;
          for (final opt in flatOpts) {
            discoveredModes.add(opt.value);
          }
          changed = true;
        }
      }

      if (discoveredThoughts.isNotEmpty) {
        _lastReasoningLevels = discoveredThoughts;
      }
      if (discoveredModels.isNotEmpty) {
        _lastModels = [
          for (final m in discoveredModels)
            AgentModelOption(
              id: m.id,
              name: m.name,
              providerId: m.providerId,
              providerLabel: m.providerLabel,
              engine: m.engine,
              description: m.description,
              reasoningLevels: _lastReasoningLevels,
              defaultReasoning: _currentReasoningLevel,
            ),
        ];
      }
      if (discoveredModes.isNotEmpty) {
        _lastModes = discoveredModes;
      }
    }

    // Legacy ACP Session Modes fallback if configOptions didn't include mode
    if (_modeConfigId == null && rawModes is Map) {
      final avail = rawModes['availableModes'] as List? ?? const [];
      _lastModes = [
        for (final m in avail)
          if (m is Map && m['id'] is String) m['id'] as String,
      ];
      _currentMode = rawModes['currentModeId'] as String?;
      changed = true;
    }

    if (changed) {
      _emitConfigSnapshot();
    }
  }

  List<({String value, String name, String? description})>
      _flattenSelectOptions(dynamic rawOptions) {
    final out = <({String value, String name, String? description})>[];
    if (rawOptions is! List) return out;
    for (final entry in rawOptions) {
      if (entry is! Map) continue;
      // Grouped select option: {group, name, options: [...]}
      if (entry['options'] is List) {
        out.addAll(_flattenSelectOptions(entry['options']));
      } else if (entry['value'] != null) {
        out.add((
          value: entry['value'].toString(),
          name: (entry['name'] as String?) ?? entry['value'].toString(),
          description: entry['description'] as String?,
        ));
      }
    }
    return out;
  }

  void _emitConfigSnapshot() {
    _emit(AgentConfigUpdated(
      models: _lastModels,
      currentModelId: _currentModelId,
      reasoningLevels: _lastReasoningLevels,
      currentReasoningLevel: _currentReasoningLevel,
      availableModes: _lastModes,
      currentMode: _currentMode,
    ));
  }

  void _emitUsageFromMap(Map<String, dynamic> map) {
    final used = (map['used'] as num?)?.toInt() ??
        (map['inputTokens'] as num?)?.toInt() ??
        (map['totalTokens'] as num?)?.toInt() ??
        0;
    final size = (map['size'] as num?)?.toInt() ??
        (map['contextWindow'] as num?)?.toInt();
    double? costAmount;
    String? costCurrency;
    if (map['cost'] is Map) {
      final c = map['cost'] as Map;
      costAmount = (c['amount'] as num?)?.toDouble();
      costCurrency = c['currency'] as String?;
    }
    _emit(AgentUsageUpdated(
      AgentUsageSnapshot(
        usedTokens: used,
        contextWindow: size,
        costAmount: costAmount,
        costCurrency: costCurrency,
      ),
    ));
  }

  String _extractTextContent(dynamic content) {
    if (content is String) return content;
    if (content is Map) {
      if (content['text'] is String) return content['text'] as String;
      if (content['content'] is Map) {
        return _extractTextContent(content['content']);
      }
    }
    return '';
  }

  String? _extractCommand(Map<String, dynamic> rawInput) {
    final raw = rawInput['command'] ?? rawInput['cmd'];
    if (raw is String && raw.trim().isNotEmpty) return raw;
    if (raw is List && raw.isNotEmpty) return raw.join(' ');
    return null;
  }

  ({
    String? terminalId,
    String? command,
    String? cwd,
    String? output,
    String? outputDelta,
    int? exitCode,
    String? signal,
    bool hasExit,
  }) _parseAcpTerminalMeta(Map<String, dynamic> meta) {
    if (meta.isEmpty) {
      return (
        terminalId: null,
        command: null,
        cwd: null,
        output: null,
        outputDelta: null,
        exitCode: null,
        signal: null,
        hasExit: false,
      );
    }
    String? terminalId;
    String? command;
    String? cwd;
    String? output;
    String? outputDelta;
    int? exitCode;
    String? signal;
    var hasExit = false;

    final info = meta['terminal_info'] ?? meta['terminalInfo'];
    if (info is Map) {
      terminalId ??=
          (info['terminal_id'] as String?) ?? (info['terminalId'] as String?);
      cwd ??= info['cwd'] as String?;
      final cmd = info['command'];
      if (cmd is String && cmd.isNotEmpty) {
        command = cmd;
      } else if (cmd is List && cmd.isNotEmpty) {
        command = cmd.join(' ');
      }
    }

    final outRaw = meta['terminal_output'] ?? meta['terminalOutput'];
    if (outRaw is String) {
      output = outRaw;
    } else if (outRaw is Map) {
      terminalId ??= (outRaw['terminal_id'] as String?) ??
          (outRaw['terminalId'] as String?);
      output = (outRaw['data'] as String?) ?? (outRaw['output'] as String?);
    }

    final deltaRaw =
        meta['terminal_output_delta'] ?? meta['terminalOutputDelta'];
    if (deltaRaw is String) {
      outputDelta = deltaRaw;
    } else if (deltaRaw is Map) {
      terminalId ??= (deltaRaw['terminal_id'] as String?) ??
          (deltaRaw['terminalId'] as String?);
      outputDelta =
          (deltaRaw['data'] as String?) ?? (deltaRaw['delta'] as String?);
    }

    final exitRaw = meta['terminal_exit'] ?? meta['terminalExit'];
    if (exitRaw is Map) {
      hasExit = true;
      terminalId ??= (exitRaw['terminal_id'] as String?) ??
          (exitRaw['terminalId'] as String?);
      exitCode =
          ((exitRaw['exit_code'] ?? exitRaw['exitCode']) as num?)?.toInt();
      signal = exitRaw['signal'] as String?;
    }

    return (
      terminalId: terminalId,
      command: command,
      cwd: cwd,
      output: output,
      outputDelta: outputDelta,
      exitCode: exitCode,
      signal: signal,
      hasExit: hasExit,
    );
  }

  ({
    String? text,
    String? diffPath,
    String? diffOld,
    String? diffNew,
    String? terminalId,
  }) _parseToolContentList(dynamic rawContent) {
    if (rawContent is! List) {
      return (
        text: null,
        diffPath: null,
        diffOld: null,
        diffNew: null,
        terminalId: null,
      );
    }
    final textBuf = StringBuffer();
    String? diffPath;
    String? diffOld;
    String? diffNew;
    String? terminalId;
    for (final item in rawContent) {
      if (item is! Map) continue;
      final type = item['type'] as String? ?? '';
      if (type == 'diff') {
        diffPath = item['path'] as String?;
        diffOld = item['oldText'] as String?;
        diffNew = item['newText'] as String?;
      } else if (type == 'terminal') {
        terminalId ??=
            (item['terminalId'] as String?) ?? (item['terminal_id'] as String?);
      } else if (type == 'content') {
        final t = _extractTextContent(item['content']);
        if (t.isNotEmpty) {
          if (textBuf.isNotEmpty) textBuf.writeln();
          textBuf.write(t);
        }
      } else if (item['text'] is String) {
        if (textBuf.isNotEmpty) textBuf.writeln();
        textBuf.write(item['text'] as String);
      }
    }
    return (
      text: textBuf.isEmpty ? null : textBuf.toString(),
      diffPath: diffPath,
      diffOld: diffOld,
      diffNew: diffNew,
      terminalId: terminalId,
    );
  }

  bool _looksLikeAuthError(String msg) {
    final lower = msg.toLowerCase();
    return lower.contains('auth') ||
        lower.contains('login') ||
        lower.contains('sign in') ||
        lower.contains('unauthenticated') ||
        lower.contains('unauthorized');
  }

  Future<Map<String, dynamic>> _sendRpc(
    String method,
    Map<String, dynamic> params, {
    Duration? timeout = const Duration(seconds: 30),
  }) {
    final transport = _transport;
    if (transport == null) {
      return Future.error(StateError('ACP transport not connected.'));
    }
    final id = _nextRpcId++;
    final completer = Completer<Map<String, dynamic>>();
    _pendingRpc[id] = completer;
    transport.sendLine(jsonEncode({
      'jsonrpc': '2.0',
      'id': id,
      'method': method,
      'params': params,
    }));
    if (timeout == null) return completer.future;
    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _pendingRpc.remove(id);
        throw TimeoutException('ACP request $method timed out.');
      },
    );
  }

  void _sendNotification(String method, Map<String, dynamic> params) {
    final transport = _transport;
    if (transport == null || !transport.isConnected) return;
    transport.sendLine(jsonEncode({
      'jsonrpc': '2.0',
      'method': method,
      'params': params,
    }));
  }

  void _sendRpcResult(dynamic id, Map<String, dynamic> result) {
    final transport = _transport;
    if (transport == null) return;
    final line = jsonEncode({
      'jsonrpc': '2.0',
      'id': id,
      'result': result,
    });
    if (!transport.isConnected) {
      // Otherwise the agent would wait for this answer forever.
      _unsentReplies.add(line);
      return;
    }
    transport.sendLine(line);
  }

  void _sendRpcError(dynamic id, int code, String message) {
    final transport = _transport;
    if (transport == null || !transport.isConnected) return;
    transport.sendLine(jsonEncode({
      'jsonrpc': '2.0',
      'id': id,
      'error': {'code': code, 'message': message},
    }));
  }

  void _denyAllPendingPermissions() {
    final ids = _pendingPermissions.keys.toList(growable: false);
    for (final id in ids) {
      final entry = _pendingPermissions.remove(id);
      if (entry == null) continue;
      entry.timer?.cancel();
      _sendRpcResult(entry.rpcId, {
        'outcome': {'outcome': 'cancelled'},
      });
    }
  }

  void _failPendingRpcs(String reason) =>
      _failPendingRpcsWith(StateError(reason));

  void _failPendingRpcsWith(StateError error) {
    final entries = _pendingRpc.values.toList(growable: false);
    _pendingRpc.clear();
    for (final c in entries) {
      if (!c.isCompleted) {
        c.completeError(error);
      }
    }
  }

  void _emit(AgentTurnEvent event) {
    if (!_events.isClosed) {
      _events.add(event);
    }
  }
}

/// A refusal whose message is shown to the user as it is written.
class _TurnRefused extends StateError {
  _TurnRefused(super.message);

  @override
  String toString() => message;
}
