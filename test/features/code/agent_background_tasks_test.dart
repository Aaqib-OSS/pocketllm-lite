import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';
import 'package:pocketllm_lite/features/code/services/agents/acp_engine.dart';
import 'package:pocketllm_lite/features/code/services/agents/agent_engine.dart';
import 'package:pocketllm_lite/features/code/services/agents/claude_agent_engine.dart';
import 'package:pocketllm_lite/features/code/services/agents/codex_engine.dart';
import 'package:pocketllm_lite/features/code/services/agents/pi_engine.dart';
import 'package:pocketllm_lite/features/code/services/bridge_client.dart';

class _StubBridgeClient extends LocalBridgeClient {
  @override
  Future<Map<String, dynamic>> startAgentSession({
    required BridgeDevice device,
    required String token,
    required String agentId,
    String? sessionId,
    String? cwd,
    CodePermissionMode permissionMode = CodePermissionMode.manual,
    bool egressFilter = false,
    String? model,
  }) async {
    return {
      'id': sessionId ?? 'bridge_agent_1',
      'agentId': agentId,
      'cwd': cwd ?? '/tmp/ws',
    };
  }

  @override
  Future<void> setAgentPermissionMode({
    required BridgeDevice device,
    required String token,
    required String agentSessionId,
    required CodePermissionMode permissionMode,
  }) async {}

  @override
  Future<void> deleteAgentSession({
    required BridgeDevice device,
    required String token,
    required String agentSessionId,
  }) async {}
}

class _FakeLineTransport implements AgentLineTransport {
  final StreamController<Map<String, dynamic>> _controller =
      StreamController<Map<String, dynamic>>.broadcast();
  final List<String> sentLines = [];
  bool _connected = false;
  int _seq = 0;
  void Function(String rawJsonLine)? onSent;

  @override
  Stream<Map<String, dynamic>> get frames => _controller.stream;

  @override
  int get lastSeq => _seq;

  @override
  bool get isConnected => _connected;

  @override
  Future<void> connect({int afterSeq = 0}) async {
    _connected = true;
  }

  void pushJson(Map<String, dynamic> obj) {
    _seq++;
    _controller.add({'type': 'line', 'seq': _seq, 'data': jsonEncode(obj)});
  }

  void pushFrame(Map<String, dynamic> frame) {
    _controller.add(frame);
  }

  @override
  void sendLine(String rawJsonLine) {
    sentLines.add(rawJsonLine);
    onSent?.call(rawJsonLine);
  }

  @override
  void sendEof() {}

  @override
  Future<void> close() async {
    _connected = false;
    await _controller.close();
  }
}

class _StaticDevicesNotifier extends CodeDevicesNotifier {
  _StaticDevicesNotifier(this._initial);
  final CodeDevicesState _initial;

  @override
  CodeDevicesState build() => _initial;

  @override
  Future<void> refreshAll() async {}

  @override
  Future<void> refreshDevice(String deviceId) async {}
}

BridgeDevice _device({String id = 'dev_1'}) => BridgeDevice(
      id: id,
      name: 'Termux',
      backend: ShellBackendType.termux,
      host: '127.0.0.1',
      port: 8765,
      isConnected: true,
      os: 'android',
      arch: 'arm64',
      workspaceRoot: '/tmp/ws',
      bridgeVersion: '1.2.3',
      supportsAgentRelay: true,
    );

void _pipeEngineEventsToTasks({
  required ProviderContainer container,
  required AgentEngine engine,
  required String deviceId,
  required String sessionId,
}) {
  final sub = engine.events.listen((event) {
    final notifier = container.read(agentCommandTasksProvider.notifier);
    switch (event) {
      case AgentToolCallEvent():
        notifier.recordAgentToolCall(
          deviceId: deviceId,
          sessionId: sessionId,
          engine: engine.kind,
          event: event,
        );
      case AgentHistoryGap():
        notifier.markSessionGap(deviceId, sessionId);
      case AgentTurnCompleted(:final stopReason):
        notifier.settleSessionTurn(
          deviceId,
          sessionId,
          cancelled: stopReason == 'cancelled',
        );
      case AgentProcessExited():
        notifier.markSessionExited(deviceId, sessionId);
      case AgentErrorEvent():
        notifier.settleSessionTurn(deviceId, sessionId, failed: true);
      default:
        break;
    }
  });
  addTearDown(sub.cancel);
}

void main() {
  group('ACP command mirroring (AcpEngine)', () {
    test(
        'keeps terminal:false, mirrors execute tool calls + _meta output/exit, ignores file reads and history replay',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final transport = _FakeLineTransport();
      final engine = AcpEngine(
        client: _StubBridgeClient(),
        kind: CodeEngineKind.opencode,
        transportFactory: (_, __, ___) => transport,
      );
      _pipeEngineEventsToTasks(
        container: container,
        engine: engine,
        deviceId: 'dev_1',
        sessionId: 'sess_acp',
      );

      Map<String, dynamic>? initParams;
      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        final method = req['method'];
        if (method == 'initialize') {
          initParams = Map<String, dynamic>.from(req['params'] as Map);
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': req['id'],
            'result': {
              'protocolVersion': 1,
              'agentCapabilities': {'loadSession': true},
            },
          });
        } else if (method == 'session/load') {
          // Replay old tool call during session/load: must NOT appear in tasks.
          transport.pushJson({
            'jsonrpc': '2.0',
            'method': 'session/update',
            'params': {
              'update': {
                'sessionUpdate': 'tool_call',
                'toolCallId': 'replayed_cmd',
                'kind': 'execute',
                'title': 'echo old',
                'status': 'in_progress',
                'rawInput': {'command': 'echo old'},
              },
            },
          });
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': req['id'],
            'result': {'sessionId': 'acp_s1'},
          });
        }
      };

      await engine.startOrResume(
        device: _device(),
        token: 'tok',
        cwd: '/tmp/ws',
        existingProtocolSessionId: 'acp_s1',
        permissionMode: CodePermissionMode.manual,
      );

      // Verify initialize keeps terminal: false.
      expect(
        (initParams?['clientCapabilities'] as Map?)?['terminal'],
        isFalse,
      );
      expect(container.read(agentCommandTasksProvider), isEmpty);

      // File read must NOT enter Background Tasks.
      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'tool_call',
            'toolCallId': 'tc_read',
            'kind': 'read',
            'name': 'read_file',
            'title': 'Read pubspec.yaml',
            'status': 'completed',
          },
        },
      });

      // Live execute command with v1 _meta terminal output & exit code.
      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'tool_call',
            'toolCallId': 'tc_exec_1',
            'kind': 'execute',
            'name': 'bash',
            'title': 'flutter test',
            'status': 'in_progress',
            'rawInput': {'command': 'flutter test', 'cwd': '/tmp/ws'},
            '_meta': {
              'terminal_info': {
                'terminal_id': 'term_1',
                'cwd': '/tmp/ws',
              },
            },
          },
        },
      });
      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'tool_call_update',
            'toolCallId': 'tc_exec_1',
            'status': 'in_progress',
            '_meta': {
              'terminal_output': {
                'terminal_id': 'term_1',
                'data': 'Running...\n'
              },
            },
          },
        },
      });
      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'tool_call_update',
            'toolCallId': 'tc_exec_1',
            'status': 'completed',
            '_meta': {
              'terminal_output': {
                'terminal_id': 'term_1',
                'data': 'All passed\n'
              },
              'terminal_exit': {'terminal_id': 'term_1', 'exit_code': 0},
            },
          },
        },
      });

      await Future<void>.delayed(const Duration(milliseconds: 20));
      final tasks = container.read(agentCommandTasksProvider);
      expect(tasks.length, 1);
      final task = tasks.first;
      expect(task.source, CodeTaskSource.acp);
      expect(task.agentKind, CodeEngineKind.opencode);
      expect(task.command, 'flutter test');
      expect(task.cwd, '/tmp/ws');
      expect(task.status, CodeTaskStatus.completed);
      expect(task.exitCode, 0);
      expect(task.output, 'Running...\nAll passed\n');

      await engine.dispose();
    });

    test(
        'supports ACP v2 terminal_update, terminal_output_chunk and terminal/cancel',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final transport = _FakeLineTransport();
      final engine = AcpEngine(
        client: _StubBridgeClient(),
        kind: CodeEngineKind.agy,
        transportFactory: (_, __, ___) => transport,
      );
      _pipeEngineEventsToTasks(
        container: container,
        engine: engine,
        deviceId: 'dev_1',
        sessionId: 'sess_acp_v2',
      );

      final cancelRequests = <Map<String, dynamic>>[];
      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        final method = req['method'];
        if (method == 'initialize') {
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': req['id'],
            'result': {'protocolVersion': 2},
          });
        } else if (method == 'session/new') {
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': req['id'],
            'result': {'sessionId': 'acp_v2_s1'},
          });
        } else if (method == 'terminal/cancel') {
          cancelRequests.add(req);
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': req['id'],
            'result': {},
          });
        }
      };

      await engine.startOrResume(
        device: _device(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );

      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'terminal_update',
            'terminalId': 'term_v2_1',
            'command': 'npm run dev',
            'cwd': '/tmp/ws/web',
            'capabilities': {'cancel': {}},
          },
        },
      });
      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'terminal_output_chunk',
            'terminalId': 'term_v2_1',
            'data': 'listening on :3000\n',
          },
        },
      });

      await Future<void>.delayed(const Duration(milliseconds: 20));
      var task = container.read(agentCommandTasksProvider).single;
      expect(task.command, 'npm run dev');
      expect(task.cwd, '/tmp/ws/web');
      expect(task.status, CodeTaskStatus.running);
      expect(task.stopMode, CodeTaskStopMode.exact);
      expect(task.output, 'listening on :3000\n');

      final cancelled = await engine.stopCommand(
        toolCallId: task.toolCallId!,
        processId: task.externalProcessId,
      );
      expect(cancelled, isTrue);
      expect(cancelRequests.length, 1);
      expect(cancelRequests.single['params']['terminalId'], 'term_v2_1');

      await engine.dispose();
    });
  });

  group('Codex command mirroring (CodexEngine)', () {
    test(
        'streams outputDelta, extracts cwd/exitCode/durationMs, ignores fileChange, and supports backgroundTerminals terminate',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final transport = _FakeLineTransport();
      final engine = CodexEngine(
        client: _StubBridgeClient(),
        transportFactory: (_, __, ___) => transport,
      );
      _pipeEngineEventsToTasks(
        container: container,
        engine: engine,
        deviceId: 'dev_1',
        sessionId: 'sess_codex',
      );

      final terminatedPids = <String>[];
      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        final method = req['method'];
        final id = req['id'];
        switch (method) {
          case 'initialize':
          case 'account/rateLimits/read':
            transport.pushJson({'jsonrpc': '2.0', 'id': id, 'result': {}});
          case 'account/read':
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {'authenticated': true},
            });
          case 'model/list':
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {'data': []},
            });
          case 'thread/start':
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {
                'thread': {'id': 'thr_1'},
              },
            });
          case 'thread/backgroundTerminals/list':
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {
                'terminals': [
                  {
                    'itemId': 'cmd_bg',
                    'processId': 'proc_bg_9',
                    'command': 'python3 -m http.server',
                    'cwd': '/tmp/ws',
                  },
                ],
              },
            });
          case 'thread/backgroundTerminals/terminate':
            terminatedPids.add(req['params']['processId'] as String);
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {'terminated': true},
            });
        }
      };

      await engine.startOrResume(
        device: _device(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );

      // File change must NOT enter Background Tasks.
      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'item/started',
        'params': {
          'item': {
            'type': 'fileChange',
            'id': 'fc_1',
            'path': 'lib/main.dart',
          },
        },
      });

      // Foreground command execution with live outputDelta and non-zero exitCode.
      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'item/started',
        'params': {
          'item': {
            'type': 'commandExecution',
            'id': 'cmd_1',
            'command': 'dart analyze',
            'cwd': '/tmp/ws/app',
            'status': 'inProgress',
          },
        },
      });
      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'item/commandExecution/outputDelta',
        'params': {'itemId': 'cmd_1', 'delta': 'Analyzing...\n'},
      });
      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'item/commandExecution/outputDelta',
        'params': {'itemId': 'cmd_1', 'delta': '1 issue found\n'},
      });

      await Future<void>.delayed(const Duration(milliseconds: 20));
      var runningTask = container
          .read(agentCommandTasksProvider)
          .firstWhere((t) => t.toolCallId == 'cmd_1');
      expect(runningTask.status, CodeTaskStatus.running);
      expect(runningTask.stopMode, CodeTaskStopMode.turn);
      expect(runningTask.output, 'Analyzing...\n1 issue found\n');
      expect(runningTask.cwd, '/tmp/ws/app');

      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'item/completed',
        'params': {
          'item': {
            'type': 'commandExecution',
            'id': 'cmd_1',
            'command': 'dart analyze',
            'cwd': '/tmp/ws/app',
            'status': 'failed',
            'exitCode': 2,
            'durationMs': 1420,
            'aggregatedOutput': 'Analyzing...\n1 issue found\n',
          },
        },
      });

      await engine.probeBackgroundTerminals();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final tasks = container.read(agentCommandTasksProvider);
      expect(tasks.length, 2);

      final done = tasks.firstWhere((t) => t.toolCallId == 'cmd_1');
      expect(done.status, CodeTaskStatus.failed);
      expect(done.exitCode, 2);
      expect(done.durationMs, 1420);
      expect(done.output, 'Analyzing...\n1 issue found\n');

      final bg = tasks.firstWhere((t) => t.toolCallId == 'cmd_bg');
      expect(bg.status, CodeTaskStatus.running);
      expect(bg.stopMode, CodeTaskStopMode.exact);

      final stopped = await engine.stopCommand(
        toolCallId: bg.toolCallId!,
        processId: bg.externalProcessId,
      );
      expect(stopped, isTrue);
      expect(terminatedPids, ['proc_bg_9']);

      await engine.dispose();
    });

    test(
        'feature-detects missing experimental backgroundTerminals RPC and falls back cleanly',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final transport = _FakeLineTransport();
      final engine = CodexEngine(
        client: _StubBridgeClient(),
        transportFactory: (_, __, ___) => transport,
      );
      _pipeEngineEventsToTasks(
        container: container,
        engine: engine,
        deviceId: 'dev_1',
        sessionId: 'sess_codex_old',
      );

      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        final method = req['method'];
        final id = req['id'];
        switch (method) {
          case 'initialize':
          case 'account/rateLimits/read':
            transport.pushJson({'jsonrpc': '2.0', 'id': id, 'result': {}});
          case 'account/read':
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {'authenticated': true},
            });
          case 'model/list':
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {'data': []},
            });
          case 'thread/start':
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {
                'thread': {'id': 'thr_old'},
              },
            });
          case 'thread/backgroundTerminals/list':
          case 'thread/backgroundTerminals/terminate':
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'error': {'code': -32601, 'message': 'Method not found'},
            });
        }
      };

      await engine.startOrResume(
        device: _device(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );

      transport.pushJson({
        'jsonrpc': '2.0',
        'method': 'item/started',
        'params': {
          'item': {
            'type': 'commandExecution',
            'id': 'cmd_fg',
            'command': 'sleep 30',
            'processId': 'p_99',
          },
        },
      });
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final task = container.read(agentCommandTasksProvider).single;
      expect(task.stopMode, CodeTaskStopMode.turn);
      final exact = await engine.stopCommand(
        toolCallId: 'cmd_fg',
        processId: 'p_99',
      );
      expect(exact, isFalse);

      await engine.dispose();
    });
  });

  group('Claude command mirroring (ClaudeAgentEngine)', () {
    test(
        'mirrors foreground Bash, keeps run_in_background running across turn end, updates via BashOutput, stops on exit',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final transport = _FakeLineTransport();
      final engine = ClaudeAgentEngine(
        client: _StubBridgeClient(),
        transportFactory: (_, __, ___) => transport,
        initializeWait: const Duration(milliseconds: 20),
      );
      _pipeEngineEventsToTasks(
        container: container,
        engine: engine,
        deviceId: 'dev_1',
        sessionId: 'sess_claude',
      );

      await engine.startOrResume(
        device: _device(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );

      // File Read must NOT enter Background Tasks.
      transport.pushJson({
        'type': 'assistant',
        'message': {
          'content': [
            {
              'type': 'tool_use',
              'id': 'toolu_read',
              'name': 'Read',
              'input': {'file_path': 'README.md'},
            },
          ],
        },
      });
      transport.pushJson({
        'type': 'user',
        'message': {
          'content': [
            {
              'type': 'tool_result',
              'tool_use_id': 'toolu_read',
              'content': '# Blorple',
            },
          ],
        },
      });

      // Foreground Bash: final output and exit code.
      transport.pushJson({
        'type': 'assistant',
        'message': {
          'content': [
            {
              'type': 'tool_use',
              'id': 'toolu_fg',
              'name': 'Bash',
              'input': {'command': 'git status --short'},
            },
          ],
        },
      });
      transport.pushJson({
        'type': 'user',
        'message': {
          'content': [
            {
              'type': 'tool_result',
              'tool_use_id': 'toolu_fg',
              'content': 'M lib/main.dart\n',
            },
          ],
        },
      });

      // Background Bash: stays running after async_launched and after turn end!
      transport.pushJson({
        'type': 'assistant',
        'message': {
          'content': [
            {
              'type': 'tool_use',
              'id': 'toolu_bg',
              'name': 'Bash',
              'input': {
                'command': 'npm run watch',
                'run_in_background': true,
              },
            },
          ],
        },
      });
      transport.pushJson({
        'type': 'user',
        'message': {
          'content': [
            {
              'type': 'tool_result',
              'tool_use_id': 'toolu_bg',
              'content': 'Command running in background with ID bg_42',
            },
          ],
        },
      });

      // Turn completes: bg command MUST remain running & managed by Claude.
      transport.pushJson({'type': 'result', 'subtype': 'success'});
      await Future<void>.delayed(const Duration(milliseconds: 20));

      var tasks = container.read(agentCommandTasksProvider);
      expect(tasks.length, 2);
      final fg = tasks.firstWhere((t) => t.toolCallId == 'toolu_fg');
      expect(fg.command, 'git status --short');
      expect(fg.status, CodeTaskStatus.completed);
      expect(fg.output, 'M lib/main.dart\n');

      var bg = tasks.firstWhere((t) => t.toolCallId == 'toolu_bg');
      expect(bg.command, 'npm run watch');
      expect(bg.status, CodeTaskStatus.running);
      expect(bg.isBackgroundManaged, isTrue);
      expect(bg.stopMode, CodeTaskStopMode.none);

      // Later BashOutput appends output while keeping it running.
      transport.pushJson({
        'type': 'assistant',
        'message': {
          'content': [
            {
              'type': 'tool_use',
              'id': 'toolu_poll',
              'name': 'BashOutput',
              'input': {'bash_id': 'bg_42'},
            },
          ],
        },
      });
      transport.pushJson({
        'type': 'user',
        'message': {
          'content': [
            {
              'type': 'tool_result',
              'tool_use_id': 'toolu_poll',
              'content': '\nCompiled successfully.',
            },
          ],
        },
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bg = container
          .read(agentCommandTasksProvider)
          .firstWhere((t) => t.toolCallId == 'toolu_bg');
      expect(bg.status, CodeTaskStatus.running);
      expect(bg.output, contains('Compiled successfully.'));

      // Agent exits -> background command transitions cleanly to stopped.
      transport.pushFrame({'type': 'exit', 'exitCode': 0});
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bg = container
          .read(agentCommandTasksProvider)
          .firstWhere((t) => t.toolCallId == 'toolu_bg');
      expect(bg.status, CodeTaskStatus.stopped);
      expect(bg.isRunning, isFalse);

      await engine.dispose();
    });
  });

  group('Pi command mirroring (PiEngine)', () {
    test('mirrors bash tool start/update/end with exitCode and ignores read',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final transport = _FakeLineTransport();
      final engine = PiEngine(
        client: _StubBridgeClient(),
        transportFactory: (_, __, ___) => transport,
      );
      _pipeEngineEventsToTasks(
        container: container,
        engine: engine,
        deviceId: 'dev_1',
        sessionId: 'sess_pi',
      );

      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        final type = req['type'];
        final id = req['id'];
        if (type == 'get_state') {
          transport.pushJson({
            'type': 'response',
            'id': id,
            'success': true,
            'data': {'sessionId': 'pi_s1'},
          });
        } else if (type == 'get_available_thinking_levels') {
          transport.pushJson({
            'type': 'response',
            'id': id,
            'success': true,
            'data': {'levels': []},
          });
        } else if (type == 'get_available_models') {
          transport.pushJson({
            'type': 'response',
            'id': id,
            'success': true,
            'data': {'models': []},
          });
        } else if (type == 'get_commands') {
          transport.pushJson({
            'type': 'response',
            'id': id,
            'success': true,
            'data': {'commands': []},
          });
        }
      };

      await engine.startOrResume(
        device: _device(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );

      // read tool ignored
      transport.pushJson({
        'type': 'tool_execution_start',
        'toolCallId': 'pi_read_1',
        'toolName': 'read',
        'args': {'path': 'pubspec.yaml'},
      });
      transport.pushJson({
        'type': 'tool_execution_end',
        'toolCallId': 'pi_read_1',
        'toolName': 'read',
        'isError': false,
        'result': 'name: pocketllm_lite',
      });

      // bash tool mirrored
      transport.pushJson({
        'type': 'tool_execution_start',
        'toolCallId': 'pi_bash_1',
        'toolName': 'bash',
        'args': {'command': 'pytest -q', 'cwd': '/tmp/ws/py'},
      });
      transport.pushJson({
        'type': 'tool_execution_update',
        'toolCallId': 'pi_bash_1',
        'toolName': 'bash',
        'partialResult': {
          'content': [
            {'type': 'text', 'text': 'collecting ...\n'},
          ],
        },
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));

      var task = container.read(agentCommandTasksProvider).single;
      expect(task.source, CodeTaskSource.pi);
      expect(task.command, 'pytest -q');
      expect(task.cwd, '/tmp/ws/py');
      expect(task.status, CodeTaskStatus.running);
      expect(task.stopMode, CodeTaskStopMode.turn);
      expect(task.output, 'collecting ...\n');

      transport.pushJson({
        'type': 'tool_execution_end',
        'toolCallId': 'pi_bash_1',
        'toolName': 'bash',
        'isError': false,
        'result': {
          'content': [
            {'type': 'text', 'text': 'collecting ...\n3 passed\n'},
          ],
          'details': {'exitCode': 0},
        },
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));

      task = container.read(agentCommandTasksProvider).single;
      expect(task.status, CodeTaskStatus.completed);
      expect(task.exitCode, 0);
      expect(task.output, 'collecting ...\n3 passed\n');

      await engine.dispose();
    });
  });

  group('codeTasksProvider merge, bounds, buffer cap, dedupe & lifecycle', () {
    test(
        'merges bridge jobs and agent commands, caps 100/device and 512 KiB output',
        () {
      final now = DateTime.utc(2026, 12, 14, 12, 0, 0);
      final bridgeJob = BridgeJobInfo(
        id: 'job_1',
        deviceId: 'dev_1',
        deviceName: 'Termux',
        backend: ShellBackendType.termux,
        title: 'Build APK',
        command: 'flutter build',
        sessionId: 'term_1',
        ownerType: 'agent',
        ownerId: 's1',
        cwd: '/ws',
        status: 'running',
        startedAt: now,
        durationMs: 0,
      );

      final container = ProviderContainer(
        overrides: [
          codeDevicesProvider.overrideWith(
            () => _StaticDevicesNotifier(
              CodeDevicesState(devices: [_device()], jobs: [bridgeJob]),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(agentCommandTasksProvider.notifier);

      // Push 105 finished commands for dev_1 + 2 for dev_2.
      for (var i = 0; i < 105; i++) {
        notifier.recordAgentToolCall(
          deviceId: 'dev_1',
          sessionId: 's1',
          engine: CodeEngineKind.opencode,
          event: AgentToolCallEvent(
            id: 'tc_$i',
            toolName: 'bash',
            title: 'echo $i',
            kind: 'execute',
            status: 'completed',
            command: 'echo $i',
          ),
          now: now.add(Duration(seconds: i)),
        );
      }
      for (var i = 0; i < 2; i++) {
        notifier.recordAgentToolCall(
          deviceId: 'dev_2',
          sessionId: 's1',
          engine: CodeEngineKind.codex,
          event: AgentToolCallEvent(
            id: 'tc_$i',
            toolName: 'shell_exec',
            title: 'ls $i',
            kind: 'execute',
            status: 'completed',
            command: 'ls $i',
          ),
          now: now.add(Duration(seconds: i)),
        );
      }

      final agentTasks = container.read(agentCommandTasksProvider);
      expect(agentTasks.where((t) => t.deviceId == 'dev_1').length, 100);
      expect(agentTasks.where((t) => t.deviceId == 'dev_2').length, 2);

      // Replay of an already-completed call must not duplicate or flip to running.
      notifier.recordAgentToolCall(
        deviceId: 'dev_1',
        sessionId: 's1',
        engine: CodeEngineKind.opencode,
        event: const AgentToolCallEvent(
          id: 'tc_104',
          toolName: 'bash',
          title: 'echo 104',
          kind: 'execute',
          status: 'in_progress',
          command: 'echo 104',
        ),
      );
      final tc104 = container
          .read(agentCommandTasksProvider)
          .firstWhere((t) => t.toolCallId == 'tc_104');
      expect(tc104.status, CodeTaskStatus.completed);

      // Merged list includes the bridge job + 102 mirrored tasks.
      final merged = container.read(codeTasksProvider);
      expect(merged.length, 103);
      expect(merged.any((t) => t.isBridgeJob && t.bridgeJob?.id == 'job_1'),
          isTrue);
      expect(container.read(runningCodeTasksCountProvider), 1);

      // 512 KiB ring buffer cap on huge output.
      final hugeChunk = 'A' * (300 * 1024);
      final tailMarker = 'TAIL_MARKER_END';
      notifier.recordAgentToolCall(
        deviceId: 'dev_2',
        sessionId: 's_huge',
        engine: CodeEngineKind.codex,
        event: AgentToolCallEvent(
          id: 'tc_huge',
          toolName: 'shell_exec',
          title: 'gradle build',
          kind: 'execute',
          status: 'in_progress',
          command: 'gradle build',
          output: hugeChunk,
          appendOutput: true,
        ),
      );
      notifier.recordAgentToolCall(
        deviceId: 'dev_2',
        sessionId: 's_huge',
        engine: CodeEngineKind.codex,
        event: AgentToolCallEvent(
          id: 'tc_huge',
          toolName: 'shell_exec',
          title: 'gradle build',
          kind: 'execute',
          status: 'in_progress',
          command: 'gradle build',
          output: '$hugeChunk$tailMarker',
          appendOutput: true,
        ),
      );

      final hugeTask = container
          .read(agentCommandTasksProvider)
          .firstWhere((t) => t.toolCallId == 'tc_huge');
      expect(hugeTask.outputTruncated, isTrue);
      expect(
        utf8.encode(hugeTask.output).length,
        lessThanOrEqualTo(kCodeTaskOutputCapBytes),
      );
      expect(hugeTask.output.endsWith(tailMarker), isTrue);

      // Gap marks running task unknown; bridge interrupt clears running tasks.
      notifier.markSessionGap('dev_2', 's_huge');
      expect(
        container
            .read(agentCommandTasksProvider)
            .firstWhere((t) => t.toolCallId == 'tc_huge')
            .status,
        CodeTaskStatus.unknown,
      );

      notifier.recordAgentToolCall(
        deviceId: 'dev_2',
        sessionId: 's_int',
        engine: CodeEngineKind.pi,
        event: const AgentToolCallEvent(
          id: 'tc_int',
          toolName: 'bash',
          title: 'sleep 99',
          kind: 'execute',
          status: 'in_progress',
          command: 'sleep 99',
        ),
      );
      notifier.markDeviceInterrupted('dev_2');
      expect(
        container
            .read(agentCommandTasksProvider)
            .firstWhere((t) => t.toolCallId == 'tc_int')
            .status,
        CodeTaskStatus.interrupted,
      );
    });
  });
}
