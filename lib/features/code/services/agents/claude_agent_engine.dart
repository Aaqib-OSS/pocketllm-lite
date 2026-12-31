import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../domain/code_models.dart';
import '../bridge_client.dart';
import 'agent_engine.dart';

/// Claude Agent adapter driving
/// the unmodified CLI in streaming JSON mode over the bridge's stdio relay.
///
/// Legal rules:
/// - Always displayed as "Claude Agent", never "Claude Code".
/// - Uses the user's own sign-in (`claude auth login`, kept by the CLI) or
///   `ANTHROPIC_API_KEY`; Blorple never reads or stores the sign-in.
/// - Never passes `--dangerously-skip-permissions`.
class ClaudeAgentEngine with AgentReconnection {
  ClaudeAgentEngine({
    required this.client,
    this.transportFactory,
    this.permissionTimeout = const Duration(minutes: 5),
    this.reconnectDelays = AgentReconnection.defaultReconnectDelays,
    this.initializeWait = const Duration(seconds: 20),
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
  String? _claudeSessionId;
  String? _activeModel;

  /// Models the CLI reports in its `initialize` reply (what this sign-in or
  /// API key can use). Empty until the reply arrives, or on CLIs without it.
  List<AgentModelOption> _discoveredModels = const [];

  /// `resolvedModel` -> picker id, so the concrete model the CLI reports in
  /// its `system` message maps back to the entry the user sees.
  Map<String, String> _resolvedToModelId = const {};

  /// Picker id -> `resolvedModel`, the reverse of [_resolvedToModelId].
  Map<String, String> _modelIdToResolved = const {};
  String? _initRequestId;

  /// Completes when the CLI answers `initialize` (with or without models).
  Completer<void>? _initReply;

  /// How long [startOrResume] waits for the CLI's model list.
  final Duration initializeWait;

  /// Built-in CLI `--model` aliases documented by Anthropic's CLI.
  static const List<AgentModelOption> cliAliases = [
    AgentModelOption(
      id: 'sonnet',
      name: 'Sonnet (latest)',
      providerId: 'agent:claude',
      providerLabel: 'Claude Agent',
      engine: CodeEngineKind.claude,
    ),
    AgentModelOption(
      id: 'opus',
      name: 'Opus (latest)',
      providerId: 'agent:claude',
      providerLabel: 'Claude Agent',
      engine: CodeEngineKind.claude,
    ),
    AgentModelOption(
      id: 'haiku',
      name: 'Haiku (latest)',
      providerId: 'agent:claude',
      providerLabel: 'Claude Agent',
      engine: CodeEngineKind.claude,
    ),
  ];

  final Map<String, ({String requestId, Timer? timer})> _pendingControls = {};
  final Map<
      String,
      ({
        String name,
        String? command,
        String? targetBgId,
        Map<String, dynamic> input,
        bool runInBackground,
      })> _toolUsesById = {};
  final Map<
      String,
      ({
        String toolUseId,
        String? command,
        String? bgTaskId,
        Map<String, dynamic> input,
      })> _bgBashByToolUseId = {};
  final Map<String, String> _bgTaskIdToToolUseId = {};

  @override
  CodeEngineKind get kind => CodeEngineKind.claude;

  @override
  Stream<AgentTurnEvent> get events => _events.stream;

  @override
  String? get bridgeSessionId => _bridgeSessionId;

  @override
  String? get protocolSessionId => _claudeSessionId;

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
    _claudeSessionId = existingProtocolSessionId;

    final safeMode = permissionMode == CodePermissionMode.bypassAll
        ? CodePermissionMode.manual
        : permissionMode;
    final requestedModel =
        (preferredModelId != null && preferredModelId.trim().isNotEmpty)
            ? preferredModelId.trim()
            : null;
    _activeModel = requestedModel ?? _activeModel;

    final started = await client.startAgentSession(
      device: device,
      token: token,
      agentId: CodeEngineKind.claude.wireId,
      cwd: cwd,
      permissionMode: safeMode,
      egressFilter: enableEgressFilter,
      model: requestedModel,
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

    // Ask the CLI which models this sign-in can use (stream-json handshake).
    final initId = 'init_${DateTime.now().microsecondsSinceEpoch}';
    _initRequestId = initId;
    final initReply = _initReply = Completer<void>();
    transport.sendLine(jsonEncode({
      'type': 'control_request',
      'request_id': initId,
      'request': {'subtype': 'initialize'},
    }));
    // Wait for the real model list; older CLIs never answer, so fall back to
    // the documented aliases after [initializeWait].
    await initReply.future.timeout(initializeWait, onTimeout: () {});

    final models = _buildModelOptions(_activeModel);
    final current = models.where((m) => m.id == _activeModel).firstOrNull;
    if (preferredReasoningLevel != null &&
        preferredReasoningLevel.isNotEmpty &&
        (current?.reasoningLevels.contains(preferredReasoningLevel) ?? false)) {
      await setReasoningLevel(preferredReasoningLevel);
    }
    return AgentSessionHandle(
      bridgeSessionId: bridgeSid,
      protocolSessionId: _claudeSessionId ?? bridgeSid,
      cwd: resolvedCwd,
      models: models,
      currentModelId: _activeModel ?? cliAliases.first.id,
      reasoningLevels: current?.reasoningLevels ?? const [],
      currentReasoningLevel: _activeEffort,
    );
  }

  @override
  Future<void> prompt(String text, {List<String>? images}) async {
    if (_transport?.isConnected == false) await reconnect();
    final transport = _transport;
    if (transport == null || !transport.isConnected) {
      throw StateError('Claude Agent relay is not connected.');
    }
    final contentBlocks = <Map<String, dynamic>>[
      {'type': 'text', 'text': text},
      if (images != null)
        for (final img in images)
          {
            'type': 'image',
            'source': {
              'type': 'base64',
              'media_type': 'image/jpeg',
              'data': img,
            },
          },
    ];
    transport.sendLine(jsonEncode({
      'type': 'user',
      'message': {
        'role': 'user',
        'content': contentBlocks,
      },
      if (_claudeSessionId != null && _claudeSessionId!.isNotEmpty)
        'session_id': _claudeSessionId,
    }));
  }

  @override
  Future<void> cancel() async {
    _denyAllPendingControls();
    final transport = _transport;
    if (transport != null && transport.isConnected) {
      transport.sendLine(jsonEncode({
        'type': 'control_request',
        'request_id': 'cancel_${DateTime.now().microsecondsSinceEpoch}',
        'request': {'subtype': 'interrupt'},
      }));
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
    final pending = _pendingControls.remove(requestId);
    if (pending == null) return;
    pending.timer?.cancel();
    final allow = approved && !cancelled;
    sendAnswer(jsonEncode({
      'type': 'control_response',
      'response': {
        'subtype': 'success',
        'request_id': pending.requestId,
        'response': {
          'behavior': allow ? 'allow' : 'deny',
          if (!allow) 'message': 'Denied by user in Blorple.',
        },
      },
    }));
  }

  @override
  Future<void> setModel(String modelId, {String? provider}) async {
    final trimmed = modelId.trim();
    if (trimmed.isEmpty) return;
    _activeModel = trimmed;
    final transport = _transport;
    if (transport != null && transport.isConnected) {
      transport.sendLine(jsonEncode({
        'type': 'control_request',
        'request_id': 'model_${DateTime.now().microsecondsSinceEpoch}',
        'request': {
          'subtype': 'set_model',
          'model': trimmed,
        },
      }));
    }
  }

  List<AgentModelOption> _buildModelOptions(String? reportedModel) {
    final out = <AgentModelOption>[
      ...(_discoveredModels.isNotEmpty ? _discoveredModels : cliAliases),
    ];
    if (reportedModel != null &&
        !_resolvedToModelId.containsKey(reportedModel) &&
        reportedModel.isNotEmpty &&
        !out.any((m) => m.id == reportedModel)) {
      out.insert(
        0,
        AgentModelOption(
          id: reportedModel,
          name: reportedModel,
          providerId: 'agent:claude',
          providerLabel: 'Claude Agent',
          engine: CodeEngineKind.claude,
        ),
      );
    }
    return out;
  }

  /// True once the CLI streams partial deltas, so the complete `assistant`
  /// message that follows does not repeat its text and thinking.
  bool _streamedText = false;

  /// Prompt size of the latest model request in the running turn.
  int? _lastPromptTokens;

  static int _promptTokens(Map<dynamic, dynamic> usage) => const [
        'input_tokens',
        'cache_read_input_tokens',
        'cache_creation_input_tokens',
      ].fold(0, (sum, key) => sum + ((usage[key] as num?)?.toInt() ?? 0));

  /// Effort level last applied with [setReasoningLevel].
  String? _activeEffort;

  /// Applies an effort level the current model reports in
  /// `supportedEffortLevels`, through the CLI's flag-settings control request.
  @override
  Future<void> setReasoningLevel(String level) async {
    final transport = _transport;
    if (transport == null || !transport.isConnected || level.isEmpty) return;
    transport.sendLine(jsonEncode({
      'type': 'control_request',
      'request_id': 'effort_${DateTime.now().microsecondsSinceEpoch}',
      'request': {
        'subtype': 'apply_flag_settings',
        'settings': {'effortLevel': level},
      },
    }));
    _activeEffort = level;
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
  void onConnectionLost(String reason, {required bool agentGone}) => agentGone
      ? _handleRelayFrame({'type': 'exit', 'message': reason})
      : _emit(AgentErrorEvent(reason));

  @override
  Future<void> dispose({bool killRemoteSession = false}) async {
    _denyAllPendingControls();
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
    if (!_events.isClosed) await _events.close();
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
            title: 'Claude Agent stderr',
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
        _denyAllPendingControls();
        _emit(AgentProcessExited(
          exitCode: (frame['exitCode'] as num?)?.toInt(),
          message: frame['message'] as String? ?? 'Claude Agent exited.',
        ));
      case 'transport_closed':
      case 'transport_error':
        _denyAllPendingControls();
        recoverConnection();
      default:
        break;
    }
  }

  void _handleStdoutLine(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !trimmed.startsWith('{')) return;
    Map<String, dynamic> rec;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map) return;
      rec = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return;
    }

    final type = rec['type'] as String? ?? '';
    switch (type) {
      case 'system':
        if (rec['subtype'] == 'compact_boundary') {
          final meta = rec['compact_metadata'];
          _emit(AgentContextCompacted(
            tokensBefore:
                meta is Map ? (meta['pre_tokens'] as num?)?.toInt() : null,
          ));
        }
        if (rec['session_id'] is String) {
          _claudeSessionId = rec['session_id'] as String;
        }
        if (rec['model'] is String) {
          final reported = rec['model'] as String;
          // Keep the user's pick (for example "default") when the CLI
          // reports the concrete model that pick resolves to.
          if (_modelIdToResolved[_activeModel] != reported) {
            _activeModel = _resolvedToModelId[reported] ?? reported;
          }
          _emit(AgentConfigUpdated(
            models: _buildModelOptions(_activeModel),
            currentModelId: _activeModel,
          ));
        }

      case 'control_response':
        final resp = rec['response'] is Map
            ? Map<String, dynamic>.from(rec['response'] as Map)
            : const <String, dynamic>{};
        if (resp['request_id'] == _initRequestId) {
          if (resp['subtype'] == 'success') {
            _applyInitializeResponse(resp['response']);
          }
          final reply = _initReply;
          if (reply != null && !reply.isCompleted) reply.complete();
        }

      // Token-by-token deltas (CLI run with --include-partial-messages).
      case 'stream_event':
        final ev = rec['event'];
        if (ev is! Map || ev['type'] != 'content_block_delta') return;
        final delta = ev['delta'];
        if (delta is! Map) return;
        if (delta['type'] == 'text_delta' && delta['text'] is String) {
          _streamedText = true;
          _emit(AgentTextDelta(delta['text'] as String));
        } else if (delta['type'] == 'thinking_delta' &&
            delta['thinking'] is String) {
          _streamedText = true;
          _emit(AgentThoughtDelta(delta['thinking'] as String));
        }

      case 'assistant':
        final msg = rec['message'];
        if (msg is! Map) return;
        final requestUsage = msg['usage'];
        // A subagent's requests fill its own window, not this session's.
        if (requestUsage is Map && rec['parent_tool_use_id'] == null) {
          final prompt = _promptTokens(requestUsage);
          if (prompt > 0) {
            _lastPromptTokens = prompt +
                ((requestUsage['output_tokens'] as num?)?.toInt() ?? 0);
          }
        }
        final content = msg['content'];
        if (content is List) {
          for (final block in content) {
            if (block is! Map) continue;
            final bType = block['type'] as String? ?? '';
            // Text and thinking already arrived as stream_event deltas.
            if (_streamedText && (bType == 'text' || bType == 'thinking')) {
              continue;
            }
            if (bType == 'text' && block['text'] is String) {
              _emit(AgentTextDelta(block['text'] as String));
            } else if (bType == 'thinking' && block['thinking'] is String) {
              _emit(AgentThoughtDelta(block['thinking'] as String));
            } else if (bType == 'tool_use') {
              final id = (block['id'] as String?) ??
                  'claude_tool_${DateTime.now().microsecondsSinceEpoch}';
              final name = (block['name'] as String?) ?? 'tool';
              final input = block['input'] is Map
                  ? Map<String, dynamic>.from(block['input'] as Map)
                  : const <String, dynamic>{};
              final isBash = name == 'Bash';
              final command = isBash ? input['command'] as String? : null;
              final runInBg = isBash && input['run_in_background'] == true;
              final targetBgId = (input['bash_id'] ??
                      input['shell_id'] ??
                      input['task_id'] ??
                      input['id'])
                  ?.toString();
              _toolUsesById[id] = (
                name: name,
                command: command,
                targetBgId: targetBgId,
                input: input,
                runInBackground: runInBg,
              );
              _emit(AgentToolCallEvent(
                id: id,
                toolName: name,
                title: command ?? input['file_path'] as String? ?? name,
                kind: _claudeToolKind(name),
                status: 'in_progress',
                input: input,
                command: command,
                isBackground: runInBg,
              ));
            }
          }
        }

      case 'user':
        final msg = rec['message'];
        if (msg is Map && msg['content'] is List) {
          for (final block in msg['content'] as List) {
            if (block is Map && block['type'] == 'tool_result') {
              final id = block['tool_use_id'] as String? ?? '';
              if (id.isEmpty) continue;
              final isErr = block['is_error'] == true;
              final rawContent = block['content'];
              final out = _extractClaudeToolResultText(rawContent);
              final use = _toolUsesById[id];
              final toolName = use?.name ?? 'tool';

              if (toolName == 'Bash') {
                final launchedAsync = !isErr &&
                    (use?.runInBackground == true ||
                        _looksLikeAsyncLaunched(out, rawContent));
                if (launchedAsync) {
                  final bgId = _extractClaudeBackgroundId(out, rawContent);
                  _bgBashByToolUseId[id] = (
                    toolUseId: id,
                    command: use?.command,
                    bgTaskId: bgId,
                    input: use?.input ?? const {},
                  );
                  if (bgId != null && bgId.isNotEmpty) {
                    _bgTaskIdToToolUseId[bgId] = id;
                  }
                  _emit(AgentToolCallEvent(
                    id: id,
                    toolName: 'Bash',
                    title: use?.command ?? 'Bash',
                    kind: 'execute',
                    status: 'in_progress',
                    input: use?.input ?? const {},
                    command: use?.command,
                    processId: bgId,
                    output: out,
                    isBackground: true,
                  ));
                } else {
                  // Only an error result's text is Claude's own "Exit code N";
                  // successful output may contain those words.
                  final exitCode = isErr || rawContent is Map
                      ? _extractClaudeExitCode(out, rawContent)
                      : null;
                  final failed = isErr || (exitCode != null && exitCode != 0);
                  _emit(AgentToolCallEvent(
                    id: id,
                    toolName: 'Bash',
                    title: use?.command ?? 'Bash',
                    kind: 'execute',
                    status: failed ? 'failed' : 'completed',
                    input: use?.input ?? const {},
                    command: use?.command,
                    output: out,
                    exitCode: exitCode,
                    error: failed ? out : null,
                  ));
                }
                continue;
              }

              _emit(AgentToolCallEvent(
                id: id,
                toolName: toolName,
                title: use?.command ?? toolName,
                kind: _claudeToolKind(toolName),
                status: isErr ? 'failed' : 'completed',
                input: use?.input ?? const {},
                output: out,
                error: isErr ? out : null,
              ));

              if (toolName == 'BashOutput') {
                final bg = _resolveBgBash(use?.targetBgId);
                if (bg != null) {
                  final parsed = _parseClaudeBackgroundOutput(out, rawContent);
                  final nextStatus = parsed.status;
                  if (nextStatus != 'in_progress') {
                    _bgBashByToolUseId.remove(bg.toolUseId);
                  }
                  _emit(AgentToolCallEvent(
                    id: bg.toolUseId,
                    toolName: 'Bash',
                    title: bg.command ?? 'Bash',
                    kind: 'execute',
                    status: nextStatus,
                    input: bg.input,
                    command: bg.command,
                    processId: bg.bgTaskId,
                    output: out,
                    appendOutput: true,
                    exitCode: parsed.exitCode,
                    isBackground: nextStatus == 'in_progress',
                  ));
                }
              } else if ((toolName == 'TaskStop' ||
                      toolName == 'KillShell' ||
                      toolName == 'KillBash') &&
                  !isErr) {
                final bg = _resolveBgBash(use?.targetBgId);
                if (bg != null) {
                  _bgBashByToolUseId.remove(bg.toolUseId);
                  _emit(AgentToolCallEvent(
                    id: bg.toolUseId,
                    toolName: 'Bash',
                    title: bg.command ?? 'Bash',
                    kind: 'execute',
                    status: 'cancelled',
                    input: bg.input,
                    command: bg.command,
                    processId: bg.bgTaskId,
                    output: out,
                    appendOutput: true,
                    isBackground: false,
                  ));
                }
              }
            }
          }
        }

      case 'control_request':
        final reqId = rec['request_id'] as String? ?? '';
        final req = rec['request'] is Map
            ? Map<String, dynamic>.from(rec['request'] as Map)
            : const <String, dynamic>{};
        if (reqId.isNotEmpty && req['subtype'] == 'can_use_tool') {
          final toolName = (req['tool_name'] as String?) ?? 'tool';
          final input = req['input'] is Map
              ? Map<String, dynamic>.from(req['input'] as Map)
              : const <String, dynamic>{};
          final timer = Timer(permissionTimeout, () {
            unawaited(answerPermission(reqId, cancelled: true));
          });
          _pendingControls[reqId] = (requestId: reqId, timer: timer);
          _emit(AgentPermissionRequested(
            AgentPermissionRequest(
              requestId: reqId,
              toolCallId: reqId,
              title: 'Allow Claude Agent to run $toolName?',
              toolName: toolName,
              command: input['command'] as String?,
              path: input['file_path'] as String? ?? input['path'] as String?,
              options: const [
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
              ],
              timeout: permissionTimeout,
            ),
          ));
        }

      case 'result':
        if (rec['usage'] is Map) {
          final u = rec['usage'] as Map;
          // `result.usage` adds up every request of the turn, so it is only
          // the fallback: the last request's prompt is what fills the window.
          final used = _lastPromptTokens ??
              _promptTokens(u) + ((u['output_tokens'] as num?)?.toInt() ?? 0);
          _lastPromptTokens = null;
          int? window;
          final perModel = rec['modelUsage'];
          if (perModel is Map) {
            for (final entry in perModel.values) {
              final size = entry is Map
                  ? (entry['contextWindow'] as num?)?.toInt()
                  : null;
              if (size != null && size > (window ?? 0)) window = size;
            }
          }
          final cost = (rec['total_cost_usd'] as num?)?.toDouble();
          _emit(AgentUsageUpdated(
            AgentUsageSnapshot(
              usedTokens: used,
              contextWindow: window,
              costAmount: cost,
              costCurrency: cost != null ? 'USD' : null,
            ),
          ));
        }
        if (rec['is_error'] == true) {
          final errText = (rec['result'] as String?) ?? 'Claude Agent error';
          _emit(AgentErrorEvent(
            errText,
            authRequired: errText.toLowerCase().contains('api key') ||
                errText.toLowerCase().contains('401'),
          ));
        }
        _emit(const AgentTurnCompleted('end_turn'));

      default:
        break;
    }
  }

  void _applyInitializeResponse(Object? body) {
    if (body is! Map || body['models'] is! List) return;
    final models = <AgentModelOption>[];
    final resolved = <String, String>{};
    final byId = <String, String>{};
    for (final m in body['models'] as List) {
      if (m is! Map) continue;
      final id = (m['value'] as String?)?.trim() ?? '';
      if (id.isEmpty || models.any((o) => o.id == id)) continue;
      final label = claudeModelLabel(
        (m['displayName'] as String?)?.trim() ?? '',
        (m['description'] as String?)?.trim() ?? '',
      );
      final name = label.name;
      final description = label.description;
      final efforts = m['supportedEffortLevels'];
      models.add(AgentModelOption(
        id: id,
        name: (name.isEmpty) ? id : name,
        providerId: 'agent:claude',
        providerLabel: 'Claude Agent',
        engine: CodeEngineKind.claude,
        description: description.isEmpty ? null : description,
        reasoningLevels: efforts is List
            ? [
                for (final e in efforts)
                  if (e is String && e.trim().isNotEmpty) e.trim(),
              ]
            : const [],
      ));
      final concrete = (m['resolvedModel'] as String?)?.trim() ?? '';
      if (concrete.isNotEmpty) {
        resolved.putIfAbsent(concrete, () => id);
        byId[id] = concrete;
      }
    }
    if (models.isEmpty) return;
    _discoveredModels = models;
    _resolvedToModelId = resolved;
    _modelIdToResolved = byId;
    final current = _activeModel;
    if (current == null || !models.any((o) => o.id == current)) {
      _activeModel = resolved[current] ?? models.first.id;
    }
    _emit(AgentConfigUpdated(
      models: _buildModelOptions(_activeModel),
      currentModelId: _activeModel,
    ));
  }

  String _claudeToolKind(String name) {
    switch (name) {
      case 'Bash':
        return 'execute';
      case 'Read':
      case 'Glob':
      case 'Grep':
      case 'LS':
        return 'read';
      case 'Edit':
      case 'Write':
      case 'MultiEdit':
      case 'NotebookEdit':
        return 'edit';
      default:
        return 'other';
    }
  }

  String? _extractClaudeToolResultText(dynamic content) {
    if (content == null) return null;
    if (content is String) return content;
    if (content is List) {
      final parts = <String>[];
      for (final item in content) {
        if (item is String) {
          parts.add(item);
        } else if (item is Map && item['text'] is String) {
          parts.add(item['text'] as String);
        }
      }
      if (parts.isNotEmpty) return parts.join('\n');
    }
    if (content is Map) {
      final stdout = content['stdout'] as String?;
      final stderr = content['stderr'] as String?;
      if (stdout != null || stderr != null) {
        return [
          if (stdout != null && stdout.isNotEmpty) stdout,
          if (stderr != null && stderr.isNotEmpty) stderr,
        ].join('\n');
      }
      return jsonEncode(content);
    }
    return content.toString();
  }

  bool _looksLikeAsyncLaunched(String? text, dynamic rawContent) {
    if (rawContent is Map && rawContent['status'] == 'async_launched') {
      return true;
    }
    // Anchored: a command's own output may mention background work.
    return RegExp(
      r'^\s*(command (is )?running in background|async_launched)',
      caseSensitive: false,
    ).hasMatch(text ?? '');
  }

  String? _extractClaudeBackgroundId(String? text, dynamic rawContent) {
    if (rawContent is Map) {
      final id = rawContent['task_id'] ??
          rawContent['bash_id'] ??
          rawContent['shell_id'] ??
          rawContent['id'];
      if (id != null && id.toString().isNotEmpty) return id.toString();
    }
    if (text == null || text.isEmpty) return null;
    final trimmed = text.trim();
    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final id = decoded['task_id'] ??
              decoded['bash_id'] ??
              decoded['shell_id'] ??
              decoded['id'];
          if (id != null && id.toString().isNotEmpty) return id.toString();
        }
      } catch (_) {}
    }
    final match = RegExp(
      r'(?:task_id|bash_id|shell_id|with\s+ID)\s*[:=#]?\s*([A-Za-z0-9_-]+)',
      caseSensitive: false,
    ).firstMatch(text);
    return match?.group(1);
  }

  int? _extractClaudeExitCode(String? text, dynamic rawContent) {
    if (rawContent is Map) {
      final raw = rawContent['exit_code'] ?? rawContent['exitCode'];
      if (raw is num) return raw.toInt();
    }
    if (text == null || text.isEmpty) return null;
    final match = RegExp(
      r'exit(?:ed\s+with)?\s+code\s*[:=]?\s*(-?\d+)',
      caseSensitive: false,
    ).firstMatch(text);
    return match != null ? int.tryParse(match.group(1)!) : null;
  }

  ({
    String toolUseId,
    String? command,
    String? bgTaskId,
    Map<String, dynamic> input,
  })? _resolveBgBash(String? targetBgId) {
    if (targetBgId != null && targetBgId.isNotEmpty) {
      final mapped = _bgTaskIdToToolUseId[targetBgId];
      if (mapped != null && _bgBashByToolUseId.containsKey(mapped)) {
        return _bgBashByToolUseId[mapped];
      }
      if (_bgBashByToolUseId.containsKey(targetBgId)) {
        return _bgBashByToolUseId[targetBgId];
      }
    }
    // A named id that matches nothing belongs to some other task.
    if ((targetBgId == null || targetBgId.isEmpty) &&
        _bgBashByToolUseId.length == 1) {
      return _bgBashByToolUseId.values.first;
    }
    return null;
  }

  ({String status, int? exitCode}) _parseClaudeBackgroundOutput(
    String? text,
    dynamic rawContent,
  ) {
    final tagExit =
        RegExp(r'<exit_code>\s*(-?\d+)\s*</exit_code>').firstMatch(text ?? '');
    final tagStatus =
        RegExp(r'<status>\s*(\w+)\s*</status>').firstMatch(text ?? '');
    var exitCode = tagExit != null ? int.tryParse(tagExit.group(1)!) : null;
    String? rawStatus = tagStatus?.group(1)?.toLowerCase();
    if (rawStatus != null) {
      // Claude's tagged form.
    } else if (rawContent is Map && rawContent['status'] is String) {
      rawStatus = (rawContent['status'] as String).toLowerCase();
    } else if (text != null) {
      final trimmed = text.trim();
      if (trimmed.startsWith('{')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map && decoded['status'] is String) {
            rawStatus = (decoded['status'] as String).toLowerCase();
          }
        } catch (_) {}
      }
      if (rawStatus == null) {
        final match = RegExp(
          r'status\s*[:=]\s*(completed|failed|killed|stopped|running)',
          caseSensitive: false,
        ).firstMatch(text);
        rawStatus = match?.group(1)?.toLowerCase();
      }
    }
    if (rawStatus == 'running') {
      return (status: 'in_progress', exitCode: null);
    }
    exitCode ??= _extractClaudeExitCode(text, rawContent);
    if (rawStatus == 'killed' || rawStatus == 'stopped') {
      return (status: 'cancelled', exitCode: exitCode);
    }
    if (rawStatus == 'failed') {
      return (status: 'failed', exitCode: exitCode);
    }
    if (rawStatus == 'completed') {
      return (
        status: (exitCode != null && exitCode != 0) ? 'failed' : 'completed',
        exitCode: exitCode,
      );
    }
    if (exitCode != null) {
      return (
        status: exitCode != 0 ? 'failed' : 'completed',
        exitCode: exitCode,
      );
    }
    return (status: 'in_progress', exitCode: null);
  }

  void _denyAllPendingControls() {
    final ids = _pendingControls.keys.toList(growable: false);
    for (final id in ids) {
      unawaited(answerPermission(id, cancelled: true));
    }
  }

  void _emit(AgentTurnEvent event) {
    if (!_events.isClosed) _events.add(event);
  }
}

/// The CLI reports `displayName: "Fable"` and `description: "Fable 5.2 ·
/// Most capable …"`. The title should carry the full model name and the
/// subtitle the rest: ("Fable 5.2", "Most capable …"). "Default" keeps its
/// word and names the model it resolves to: "Default (Opus 5.5)".
@visibleForTesting
({String name, String description}) claudeModelLabel(
  String displayName,
  String description,
) {
  final parts = description.split(' · ');
  final head = parts.first.trim();
  final rest = parts.skip(1).join(' · ').trim();
  if (parts.length < 2 || head.isEmpty) {
    return (name: displayName, description: description);
  }
  final lowerName = displayName.toLowerCase();
  if (lowerName.startsWith('default')) {
    return (name: 'Default ($head)', description: rest);
  }
  if (displayName.isEmpty || head.toLowerCase().startsWith(lowerName)) {
    return (name: head, description: rest);
  }
  return (name: displayName, description: description);
}

/// Applies [claudeModelLabel] to models cached by an older build, which kept
/// the CLI's short names ("Opus", "Default (recommended)"). Already-labelled
/// entries pass through unchanged.
List<AgentModelOption> relabelClaudeModels(List<AgentModelOption> models) => [
      for (final m in models)
        () {
          final label = claudeModelLabel(m.name, m.description ?? '');
          return AgentModelOption(
            id: m.id,
            name: label.name.isEmpty ? m.id : label.name,
            providerId: m.providerId,
            providerLabel: m.providerLabel,
            engine: m.engine,
            description: label.description.isEmpty ? null : label.description,
            reasoningLevels: m.reasoningLevels,
            defaultReasoning: m.defaultReasoning,
            contextWindow: m.contextWindow,
            supportsVision: m.supportsVision,
          );
        }(),
    ];
