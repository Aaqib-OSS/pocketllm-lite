import 'dart:async';
import 'dart:convert';

import '../../domain/code_models.dart';
import '../bridge_client.dart';
import 'agent_engine.dart';

/// JSON-RPC 2.0 client for `codex app-server` over the bridge's stdio relay.
///
/// Uses Codex's documented app-server protocol (`initialize`, `account/read`,
/// `model/list`, `account/rateLimits/read`, `thread/start`, `turn/start`,
/// `turn/interrupt`, and approval callbacks) without ever reading `~/.codex`.
class CodexEngine implements AgentEngine {
  CodexEngine({
    required this.client,
    this.transportFactory,
    this.permissionTimeout = const Duration(minutes: 5),
  });

  final LocalBridgeClient client;
  final AgentLineTransport Function(
    BridgeDevice device,
    String token,
    String bridgeSessionId,
  )? transportFactory;
  final Duration permissionTimeout;

  final StreamController<AgentTurnEvent> _events =
      StreamController<AgentTurnEvent>.broadcast();

  AgentLineTransport? _transport;
  StreamSubscription<Map<String, dynamic>>? _transportSub;
  BridgeDevice? _device;
  String? _token;
  String? _bridgeSessionId;
  String? _threadId;
  String? _activeTurnId;

  int _nextRpcId = 1;
  final Map<int, Completer<Map<String, dynamic>>> _pendingRpc = {};
  final Map<String, ({dynamic rpcId, Timer? timer})> _pendingApprovals = {};

  List<AgentModelOption> _models = const [];
  String? _currentModelId;
  List<String> _reasoningEfforts = const [];
  String? _currentReasoningEffort;
  String? _rateLimitSummary;

  @override
  CodeEngineKind get kind => CodeEngineKind.codex;

  @override
  Stream<AgentTurnEvent> get events => _events.stream;

  @override
  String? get bridgeSessionId => _bridgeSessionId;

  @override
  String? get protocolSessionId => _threadId;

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

    final safeMode = permissionMode == CodePermissionMode.bypassAll
        ? CodePermissionMode.manual
        : permissionMode;

    final started = await client.startAgentSession(
      device: device,
      token: token,
      agentId: CodeEngineKind.codex.wireId,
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

    await _sendRpc('initialize', {
      'clientInfo': {'name': 'blorple', 'version': '1.0'},
    });

    // Check sign-in status via protocol (never reads ~/.codex/auth.json)
    try {
      final acct = await _sendRpc('account/read', const {});
      final signedIn = acct['authenticated'] == true ||
          acct['account'] != null ||
          acct['authMode'] != null;
      if (!signedIn) {
        _emit(const AgentErrorEvent(
          'Codex is not signed in. Run `codex login` in your shell first.',
          authRequired: true,
        ));
      }
    } catch (_) {}

    // Discover models & reasoning efforts dynamically
    try {
      final listRes = await _sendRpc('model/list', const {});
      final rawModels =
          listRes['data'] as List? ?? listRes['models'] as List? ?? const [];
      _models = [
        for (final item in rawModels)
          if (item is Map && (item['id'] is String || item['model'] is String))
            _parseCodexModel(Map<String, dynamic>.from(item)),
      ];
      if (_models.isNotEmpty) {
        final chosen = (preferredModelId != null &&
                _models.any((m) => m.id == preferredModelId))
            ? _models.firstWhere((m) => m.id == preferredModelId)
            : _models.first;
        _currentModelId = chosen.id;
        _reasoningEfforts = chosen.reasoningLevels;
        _currentReasoningEffort = (preferredReasoningLevel != null &&
                _reasoningEfforts.contains(preferredReasoningLevel))
            ? preferredReasoningLevel
            : chosen.defaultReasoning;
      }
    } catch (_) {}

    // Optional rate limit read
    try {
      final rl = await _sendRpc('account/rateLimits/read', const {});
      if (rl.isNotEmpty) {
        _rateLimitSummary = _formatRateLimitSummary(rl);
      }
    } catch (_) {}

    // Start or resume thread
    if (existingProtocolSessionId != null &&
        existingProtocolSessionId.isNotEmpty) {
      try {
        final res = await _sendRpc('thread/resume', {
          'threadId': existingProtocolSessionId,
        });
        _threadId = (res['threadId'] as String?) ?? existingProtocolSessionId;
      } catch (_) {
        final res = await _sendRpc('thread/start', {'cwd': resolvedCwd});
        _threadId = (res['threadId'] as String?) ??
            ((res['thread'] is Map) ? res['thread']['id'] as String? : null) ??
            bridgeSid;
      }
    } else {
      final res = await _sendRpc('thread/start', {'cwd': resolvedCwd});
      _threadId = (res['threadId'] as String?) ??
          ((res['thread'] is Map) ? res['thread']['id'] as String? : null) ??
          bridgeSid;
    }

    _emitConfigSnapshot();

    return AgentSessionHandle(
      bridgeSessionId: bridgeSid,
      protocolSessionId: _threadId ?? bridgeSid,
      cwd: resolvedCwd,
      models: _models,
      currentModelId: _currentModelId,
      reasoningLevels: _reasoningEfforts,
      currentReasoningLevel: _currentReasoningEffort,
    );
  }

  AgentModelOption _parseCodexModel(Map<String, dynamic> raw) {
    final id = (raw['id'] as String?) ?? (raw['model'] as String? ?? '');
    final name = (raw['display_name'] as String?) ??
        (raw['displayName'] as String?) ??
        id;
    final desc = raw['description'] as String?;
    final rawEfforts =
        raw['supported_reasoning_efforts'] ?? raw['supportedReasoningEfforts'];
    final efforts = <String>[];
    if (rawEfforts is List) {
      for (final e in rawEfforts) {
        if (e is String) {
          efforts.add(e);
        } else if (e is Map && e['reasoningEffort'] is String) {
          efforts.add(e['reasoningEffort'] as String);
        } else if (e is Map && e['effort'] is String) {
          efforts.add(e['effort'] as String);
        }
      }
    }
    final defaultEffort = (raw['default_reasoning_effort'] as String?) ??
        (raw['defaultReasoningEffort'] as String?);
    final modalities = raw['input_modalities'] ?? raw['inputModalities'];
    final supportsVision = modalities is List && modalities.contains('image');
    return AgentModelOption(
      id: id,
      name: name,
      providerId: 'agent:codex',
      providerLabel: 'Codex',
      engine: CodeEngineKind.codex,
      description: desc,
      reasoningLevels: efforts,
      defaultReasoning: defaultEffort,
      supportsVision: supportsVision,
    );
  }

  String? _formatRateLimitSummary(Map<String, dynamic> rl) {
    final primary = rl['primary'];
    if (primary is Map && primary['usedPercent'] != null) {
      return '${primary['usedPercent']}% of window used';
    }
    return null;
  }

  @override
  Future<void> prompt(String text, {List<String>? images}) async {
    final tid = _threadId;
    if (tid == null || tid.isEmpty) {
      throw StateError('Codex thread not initialized.');
    }
    final input = <Map<String, dynamic>>[
      {'type': 'text', 'text': text},
      if (images != null)
        for (final img in images)
          {
            'type': 'image',
            'url': 'data:image/jpeg;base64,$img',
          },
    ];
    final params = <String, dynamic>{
      'threadId': tid,
      'input': input,
      if (_currentModelId != null) 'model': _currentModelId,
      if (_currentReasoningEffort != null) 'effort': _currentReasoningEffort,
    };
    final res = await _sendRpc('turn/start', params);
    _activeTurnId = (res['turnId'] as String?) ??
        (res['turn'] is Map ? res['turn']['id'] as String? : null);
  }

  @override
  Future<void> cancel() async {
    _denyAllPendingApprovals();
    final tid = _threadId;
    if (tid == null || tid.isEmpty) return;
    try {
      await _sendRpc('turn/interrupt', {
        'threadId': tid,
        if (_activeTurnId != null) 'turnId': _activeTurnId,
      });
    } catch (_) {}
  }

  @override
  Future<void> answerPermission(
    String requestId, {
    String? selectedOptionId,
    bool approved = false,
    bool cancelled = false,
  }) async {
    final pending = _pendingApprovals.remove(requestId);
    if (pending == null) return;
    pending.timer?.cancel();
    final decision = (cancelled || !approved)
        ? 'decline'
        : (selectedOptionId == 'accept_for_session'
            ? 'acceptForSession'
            : 'accept');
    _sendRpcResult(pending.rpcId, {'decision': decision});
  }

  @override
  Future<void> setModel(String modelId, {String? provider}) async {
    _currentModelId = modelId;
    final match = _models.where((m) => m.id == modelId).firstOrNull;
    if (match != null) {
      _reasoningEfforts = match.reasoningLevels;
      if (_currentReasoningEffort == null ||
          !_reasoningEfforts.contains(_currentReasoningEffort)) {
        _currentReasoningEffort = match.defaultReasoning;
      }
    }
    _emitConfigSnapshot();
  }

  @override
  Future<void> setReasoningLevel(String level) async {
    _currentReasoningEffort = level;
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
  Future<void> reconnect() async {
    final transport = _transport;
    if (transport == null) return;
    await transport.connect(afterSeq: transport.lastSeq);
  }

  @override
  Future<void> dispose({bool killRemoteSession = false}) async {
    _denyAllPendingApprovals();
    for (final c in _pendingRpc.values) {
      if (!c.isCompleted) {
        c.completeError(StateError('Codex engine disposed.'));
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
        _handleStdoutLine(frame['data'] as String? ?? '');
      case 'stderr':
        final text = (frame['data'] as String? ?? '').trim();
        if (text.isNotEmpty) {
          _emit(AgentNotice(
            severity: 'info',
            title: 'Codex stderr',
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
        _denyAllPendingApprovals();
        _emit(AgentProcessExited(
          exitCode: (frame['exitCode'] as num?)?.toInt(),
          message: 'Codex exited.',
        ));
      case 'transport_closed':
      case 'transport_error':
        _denyAllPendingApprovals();
      default:
        break;
    }
  }

  void _handleStdoutLine(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !trimmed.startsWith('{')) return;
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

    if (!hasMethod && hasId) {
      final idNum = (msg['id'] is num)
          ? (msg['id'] as num).toInt()
          : int.tryParse(msg['id'].toString());
      if (idNum == null) return;
      final completer = _pendingRpc.remove(idNum);
      if (completer == null || completer.isCompleted) return;
      if (msg['error'] != null) {
        completer.completeError(StateError(msg['error'].toString()));
      } else {
        final result = msg['result'];
        completer.complete(
          result is Map ? Map<String, dynamic>.from(result) : const {},
        );
      }
      return;
    }

    if (hasMethod && hasId) {
      final method = msg['method'] as String;
      final params = msg['params'] is Map
          ? Map<String, dynamic>.from(msg['params'] as Map)
          : const <String, dynamic>{};
      if (method == 'item/commandExecution/requestApproval' ||
          method == 'item/fileChange/requestApproval') {
        _handleApprovalRequest(msg['id'], method, params);
      } else {
        _sendRpcResult(msg['id'], {'decision': 'decline'});
      }
      return;
    }

    if (hasMethod) {
      final method = msg['method'] as String;
      final params = msg['params'] is Map
          ? Map<String, dynamic>.from(msg['params'] as Map)
          : const <String, dynamic>{};
      _handleNotification(method, params);
    }
  }

  void _handleApprovalRequest(
    dynamic rpcId,
    String method,
    Map<String, dynamic> params,
  ) {
    final requestId = 'codex_perm_${rpcId.toString()}';
    final isCommand = method.contains('commandExecution');
    final command = params['command'] is List
        ? (params['command'] as List).join(' ')
        : (params['command'] as String?);
    final path = params['path'] as String? ?? params['file'] as String?;
    final title = isCommand
        ? (command != null ? 'Run $command?' : 'Run command in Codex?')
        : (path != null ? 'Edit $path?' : 'Apply file change in Codex?');

    final timer = Timer(permissionTimeout, () {
      unawaited(answerPermission(requestId, cancelled: true));
    });
    _pendingApprovals[requestId] = (rpcId: rpcId, timer: timer);

    _emit(AgentPermissionRequested(
      AgentPermissionRequest(
        requestId: requestId,
        toolCallId: (params['itemId'] as String?) ?? requestId,
        title: title,
        toolName: isCommand ? 'shell_exec' : 'workspace_write',
        kind: isCommand ? 'execute' : 'edit',
        command: command,
        path: path,
        diffOldText: params['oldText'] as String?,
        diffNewText: params['newText'] as String? ?? params['diff'] as String?,
        options: const [
          AgentPermissionOption(
            optionId: 'accept',
            label: 'Allow once',
            kind: 'allow_once',
          ),
          AgentPermissionOption(
            optionId: 'accept_for_session',
            label: 'Allow for session',
            kind: 'allow_always',
          ),
          AgentPermissionOption(
            optionId: 'decline',
            label: 'Decline',
            kind: 'reject_once',
          ),
        ],
        timeout: permissionTimeout,
      ),
    ));
  }

  void _handleNotification(String method, Map<String, dynamic> params) {
    switch (method) {
      case 'item/agentMessage/delta':
        final delta = params['delta'] as String? ?? '';
        if (delta.isNotEmpty) _emit(AgentTextDelta(delta));
      case 'item/reasoning/summaryTextDelta':
      case 'item/reasoning/textDelta':
        final delta = params['delta'] as String? ?? '';
        if (delta.isNotEmpty) _emit(AgentThoughtDelta(delta));
      case 'item/started':
      case 'item/completed':
        final item = params['item'] is Map
            ? Map<String, dynamic>.from(params['item'] as Map)
            : params;
        final itemType = item['type'] as String? ?? '';
        if (itemType == 'commandExecution' || itemType == 'fileChange') {
          final id = (item['id'] as String?) ?? 'codex_item';
          final isCmd = itemType == 'commandExecution';
          _emit(AgentToolCallEvent(
            id: id,
            toolName: isCmd ? 'shell_exec' : 'workspace_write',
            title: (item['command']?.toString()) ??
                (item['path'] as String?) ??
                itemType,
            kind: isCmd ? 'execute' : 'edit',
            status: method == 'item/completed' ? 'completed' : 'in_progress',
            output: item['aggregatedOutput'] as String? ??
                item['output'] as String?,
            diffPath: item['path'] as String?,
            diffNewText: item['diff'] as String?,
          ));
        }
      case 'thread/tokenUsage/updated':
        final usage = params['tokenUsage'] is Map
            ? Map<String, dynamic>.from(params['tokenUsage'] as Map)
            : params;
        final used = (usage['totalTokens'] as num?)?.toInt() ??
            (usage['inputTokens'] as num?)?.toInt() ??
            0;
        final window = (usage['modelContextWindow'] as num?)?.toInt();
        _emit(AgentUsageUpdated(
          AgentUsageSnapshot(
            usedTokens: used,
            contextWindow: window,
            rateLimitSummary: _rateLimitSummary,
          ),
        ));
      case 'turn/completed':
        _activeTurnId = null;
        _emit(AgentTurnCompleted(
          (params['status'] as String?) ?? 'end_turn',
        ));
      default:
        break;
    }
  }

  void _emitConfigSnapshot() {
    _emit(AgentConfigUpdated(
      models: _models,
      currentModelId: _currentModelId,
      reasoningLevels: _reasoningEfforts,
      currentReasoningLevel: _currentReasoningEffort,
    ));
  }

  Future<Map<String, dynamic>> _sendRpc(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) {
    final transport = _transport;
    if (transport == null) {
      return Future.error(StateError('Codex transport not connected.'));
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
    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _pendingRpc.remove(id);
        throw TimeoutException('Codex RPC $method timed out.');
      },
    );
  }

  void _sendRpcResult(dynamic id, Map<String, dynamic> result) {
    final transport = _transport;
    if (transport == null || !transport.isConnected) return;
    transport.sendLine(jsonEncode({
      'jsonrpc': '2.0',
      'id': id,
      'result': result,
    }));
  }

  void _denyAllPendingApprovals() {
    final ids = _pendingApprovals.keys.toList(growable: false);
    for (final id in ids) {
      final entry = _pendingApprovals.remove(id);
      if (entry == null) continue;
      entry.timer?.cancel();
      _sendRpcResult(entry.rpcId, {'decision': 'decline'});
    }
  }

  void _emit(AgentTurnEvent event) {
    if (!_events.isClosed) _events.add(event);
  }
}
