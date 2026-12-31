import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';
import 'package:pocketllm_lite/features/code/services/agents/acp_engine.dart';
import 'package:pocketllm_lite/features/code/services/agents/agent_engine.dart';
import 'package:pocketllm_lite/features/code/services/agents/claude_agent_engine.dart';
import 'package:pocketllm_lite/features/code/services/agents/codex_engine.dart';
import 'package:pocketllm_lite/features/code/services/agents/opencode_refusal.dart';
import 'package:pocketllm_lite/features/code/services/agents/pi_engine.dart';
import 'package:pocketllm_lite/features/code/services/bridge_client.dart';
import 'package:pocketllm_lite/services/app_secret_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _StubBridgeClient extends LocalBridgeClient {
  String lastStartedAgentId = '';
  CodePermissionMode? lastMode;
  bool lastEgressFilter = false;
  int deleteCount = 0;
  final List<String> deletedSessionIds = [];
  final List<String> commands = [];
  String execOutput = '';
  int? execExitCode;

  @override
  Future<BridgeExecResult> execCommand({
    required BridgeDevice device,
    required String token,
    required String command,
    String? sessionId,
    String? title,
    String ownerType = 'agent',
    String? ownerId,
    String? cwd,
    bool background = false,
    int timeoutSeconds = 30,
  }) async {
    commands.add(command);
    return BridgeExecResult.fromJson(
        {'output': execOutput, 'exitCode': execExitCode});
  }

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
    lastStartedAgentId = agentId;
    lastMode = permissionMode;
    lastEgressFilter = egressFilter;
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
  }) async {
    lastMode = permissionMode;
  }

  @override
  Future<void> deleteAgentSession({
    required BridgeDevice device,
    required String token,
    required String agentSessionId,
  }) async {
    deleteCount++;
    deletedSessionIds.add(agentSessionId);
  }
}

class _InMemoryStorageService extends StorageService {
  final Map<String, dynamic> settings = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      settings.containsKey(key) ? settings[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    settings[key] = value;
  }

  @override
  Future<void> deleteSetting(String key) async {
    settings.remove(key);
  }
}

class _FakeSecretService extends AppSecretService {
  final Map<String, String> tokens;
  _FakeSecretService(this.tokens);

  @override
  Future<String?> readBridgeToken(String deviceId) async => tokens[deviceId];
}

/// Plays fixed events as soon as it is prompted.
class _ScriptedAgentEngine extends _DeferredStartAgentEngine {
  _ScriptedAgentEngine(this.script)
      : super(
          Completer<AgentSessionHandle>()
            ..complete(
              const AgentSessionHandle(
                bridgeSessionId: 'bridge_1',
                protocolSessionId: 'thread_1',
                cwd: '/tmp/ws',
              ),
            ),
        );

  final List<AgentTurnEvent> script;

  @override
  Future<void> prompt(String text, {List<String>? images}) async {
    script.forEach(_events.add);
  }
}

class _DeferredStartAgentEngine implements AgentEngine {
  _DeferredStartAgentEngine(this.startGate);

  final Completer<AgentSessionHandle> startGate;
  final StreamController<AgentTurnEvent> _events =
      StreamController<AgentTurnEvent>.broadcast();
  bool startCalled = false;
  bool promptCalled = false;
  int disposeCount = 0;
  String? _bridgeSessionId;
  String? _protocolSessionId;

  @override
  CodeEngineKind get kind => CodeEngineKind.codex;

  @override
  Stream<AgentTurnEvent> get events => _events.stream;

  @override
  String? get bridgeSessionId => _bridgeSessionId;

  @override
  String? get protocolSessionId => _protocolSessionId;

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
    startCalled = true;
    final handle = await startGate.future;
    _bridgeSessionId = handle.bridgeSessionId;
    _protocolSessionId = handle.protocolSessionId;
    return handle;
  }

  @override
  Future<void> prompt(String text, {List<String>? images}) async {
    promptCalled = true;
  }

  @override
  Future<void> cancel() async {}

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
  }) async {}

  @override
  Future<void> setModel(String modelId, {String? provider}) async {}

  @override
  Future<void> setReasoningLevel(String level) async {}

  @override
  Future<void> setPermissionMode(CodePermissionMode mode) async {}

  @override
  Future<void> reconnect() async {}

  @override
  Future<void> dispose({bool killRemoteSession = false}) async {
    disposeCount++;
    if (!_events.isClosed) {
      await _events.close();
    }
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

  void pushStdout(String line) {
    _seq++;
    _controller.add({'type': 'line', 'seq': _seq, 'data': line});
  }

  void pushJson(Map<String, dynamic> obj) => pushStdout(jsonEncode(obj));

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

/// A relay whose socket the test can drop and refuse to reopen.
class _DroppableTransport extends _FakeLineTransport {
  int connects = 0;
  bool refuse = false;

  /// The bridge was restarted and has no such agent any more.
  bool gone = false;

  @override
  Future<void> connect({int afterSeq = 0}) async {
    if (gone) throw const WebSocketException('not upgraded', 404);
    if (refuse) throw const SocketException('Connection refused');
    connects++;
    await super.connect(afterSeq: afterSeq);
  }

  void drop() {
    _connected = false;
    pushFrame({'type': 'transport_closed'});
  }
}

Future<(AcpEngine, _DroppableTransport, List<AgentTurnEvent>, List<int>)>
    _startDroppableAcp() async {
  final transport = _DroppableTransport();
  final engine = AcpEngine(
    client: _StubBridgeClient(),
    kind: CodeEngineKind.opencode,
    transportFactory: (_, __, ___) => transport,
    reconnectDelays: const [Duration.zero, Duration(milliseconds: 5)],
  );
  final events = <AgentTurnEvent>[];
  engine.events.listen(events.add);
  final promptIds = <int>[];
  transport.onSent = (line) {
    final req = jsonDecode(line) as Map<String, dynamic>;
    final id = req['id'];
    switch (req['method']) {
      case 'initialize':
        transport.pushJson({'jsonrpc': '2.0', 'id': id, 'result': {}});
      case 'session/new':
        transport.pushJson({
          'jsonrpc': '2.0',
          'id': id,
          'result': {'sessionId': 'ses_1'},
        });
      case 'session/prompt':
        promptIds.add(id as int);
    }
  };
  await engine.startOrResume(
    device: _testDevice(),
    token: 'tok',
    cwd: '/tmp/ws',
    permissionMode: CodePermissionMode.manual,
  );
  return (engine, transport, events, promptIds);
}

BridgeDevice _testDevice({String arch = 'arm64', String version = '1.2.2'}) =>
    BridgeDevice(
      id: 'dev_1',
      name: 'Termux',
      backend: ShellBackendType.termux,
      host: '127.0.0.1',
      port: 8765,
      isConnected: true,
      os: 'android',
      arch: arch,
      workspaceRoot: '/tmp/ws',
      bridgeVersion: version,
      supportsAgentRelay:
          version.startsWith('1.1') || version.startsWith('1.2'),
    );

void main() {
  group('Domain models & backwards compatibility', () {
    test(
        'CodeSession defaults engine to local and keeps the chosen mode for cloud',
        () {
      final legacy = CodeSession.fromJson({
        'id': 's1',
        'title': 'Old session',
        'terminalSessionId': 'agent_s1',
        'model': 'qwen3',
        'permissionMode': 'bypassAll',
        'createdAt': '2026-12-01T00:00:00Z',
        'updatedAt': '2026-12-01T00:00:00Z',
      });
      expect(legacy.engine, CodeEngineKind.local);
      expect(legacy.isCloudAgent, isFalse);
      expect(legacy.permissionMode, CodePermissionMode.bypassAll);

      final cloud = CodeSession.fromJson({
        'id': 's2',
        'title': 'Cloud session',
        'terminalSessionId': 'agent_s2',
        'model': 'gemini-3-pro',
        'permissionMode': 'bypassAll',
        'engine': 'agy',
        'createdAt': '2026-12-01T00:00:00Z',
        'updatedAt': '2026-12-01T00:00:00Z',
      });
      expect(cloud.engine, CodeEngineKind.agy);
      expect(cloud.isCloudAgent, isTrue);
      // Bypass all is the user's choice for cloud agents too.
      expect(cloud.permissionMode, CodePermissionMode.bypassAll);
    });

    test('BridgeDevice detects outdated bridge and 32-bit ARM', () {
      final oldBridge = _testDevice(version: '1.0.4');
      expect(oldBridge.needsBridgeUpdate, isTrue);

      final prevBridge = _testDevice(version: '1.1.0');
      expect(prevBridge.needsBridgeUpdate, isTrue);

      // 1.2.0 could not find proot-distro 5 containers.
      final prevPatch = _testDevice(version: '1.2.0');
      expect(prevPatch.needsBridgeUpdate, isTrue);

      // 1.2.1 could not detect a Claude sign-in.
      final prevClaude = _testDevice(version: '1.2.1');
      expect(prevClaude.needsBridgeUpdate, isTrue);

      final newBridge = _testDevice(version: '1.2.2');
      expect(newBridge.needsBridgeUpdate, isFalse);

      final arm32 = _testDevice(arch: 'arm');
      expect(arm32.is32BitArm, isTrue);
      expect(CodeEngineKind.agy.requires64Bit, isTrue);
      expect(CodeEngineKind.pi.requires64Bit, isFalse);
    });

    test('Claude UI display name is strictly Claude Agent, never Claude Code',
        () {
      expect(CodeEngineKind.claude.displayName, 'Claude Agent');
      final desc = BridgeAgentDescriptor.fromJson({
        'id': 'claude',
        'name': 'Claude Code',
        'protocol': 'stream-json',
        'installed': true,
        'state': 'api_key_required',
      });
      expect(desc.name, 'Claude Agent');
      expect(desc.availability, BridgeAgentAvailability.apiKeyRequired);
    });
  });

  group('Antigravity account verification', () {
    Future<(String, _StubBridgeClient)> replyTo(
      String agentText, {
      String execOutput = '',
      int? execExitCode,
    }) async {
      final bridge = _StubBridgeClient()
        ..execOutput = execOutput
        ..execExitCode = execExitCode;
      final transport = _FakeLineTransport();
      final engine = AcpEngine(
        client: bridge,
        kind: CodeEngineKind.agy,
        transportFactory: (_, __, ___) => transport,
      );
      final text = StringBuffer();
      engine.events.listen((event) {
        if (event is AgentTextDelta) text.write(event.text);
      });
      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        final id = req['id'];
        switch (req['method']) {
          case 'initialize':
            transport.pushJson({'jsonrpc': '2.0', 'id': id, 'result': {}});
          case 'session/new':
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {'sessionId': 'ses_1'},
            });
          case 'session/prompt':
            transport.pushJson({
              'jsonrpc': '2.0',
              'method': 'session/update',
              'params': {
                'sessionId': 'ses_1',
                'update': {
                  'sessionUpdate': 'agent_message_chunk',
                  'content': {'type': 'text', 'text': agentText},
                },
              },
            });
            Future<void>.delayed(const Duration(milliseconds: 10), () {
              transport.pushJson({
                'jsonrpc': '2.0',
                'id': id,
                'result': {'stopReason': 'end_turn'},
              });
            });
        }
      };
      await engine.startOrResume(
        device: _testDevice(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );
      await engine.prompt('hi');
      await Future<void>.delayed(Duration.zero);
      await engine.dispose();
      return (text.toString(), bridge);
    }

    test('adds the Google link the command line prints', () async {
      final (text, bridge) = await replyTo(
        '\n\u26a0 Verification Required\n',
        execOutput: 'error: Eligibility check failed.\nPlease verify:\n'
            'https://accounts.google.com/v3/signin/continue?plt=abc&scc=1\n',
      );
      expect(bridge.commands, ['agy -p hi 2>&1']);
      expect(
        text,
        contains('[Verify with Google]'
            '(https://accounts.google.com/v3/signin/continue?plt=abc&scc=1)'),
      );
    });

    test('gives the manual steps when no Google link is printed', () async {
      final (text, _) = await replyTo(
        '\u26a0 Verification Required',
        execOutput: 'see https://example.com/not-google',
      );
      expect(text, contains('run `agy -p hi`'));
      expect(text, isNot(contains('example.com')));
    });

    test('says so when the command line already answers', () async {
      final (text, _) = await replyTo(
        '⚠ Verification Required',
        execOutput: 'Hello!',
        execExitCode: 0,
      );
      expect(text, contains('already verified'));
    });

    for (final refusal in [
      '⚠ Verification Required',
      '⚠ You do not have a valid license of this product. (#3501)',
    ]) {
      test('the message after "$refusal" goes to a new process', () async {
        final bridge = _StubBridgeClient();
        final transports = <_FakeLineTransport>[];
        _FakeLineTransport open() {
          final transport = _FakeLineTransport();
          final reply = transports.isEmpty ? refusal : 'pong';
          transport.onSent = (line) {
            final req = jsonDecode(line) as Map<String, dynamic>;
            final id = req['id'];
            switch (req['method']) {
              case 'initialize':
                transport.pushJson({
                  'jsonrpc': '2.0',
                  'id': id,
                  'result': {
                    'agentCapabilities': {'loadSession': true},
                  },
                });
              case 'session/new' || 'session/load':
                transport.pushJson({
                  'jsonrpc': '2.0',
                  'id': id,
                  'result': {'sessionId': 'ses_1'},
                });
              case 'session/prompt':
                transport.pushJson({
                  'jsonrpc': '2.0',
                  'method': 'session/update',
                  'params': {
                    'sessionId': 'ses_1',
                    'update': {
                      'sessionUpdate': 'agent_message_chunk',
                      'content': {'type': 'text', 'text': reply},
                    },
                  },
                });
                Future<void>.delayed(const Duration(milliseconds: 10), () {
                  transport.pushJson({
                    'jsonrpc': '2.0',
                    'id': id,
                    'result': {'stopReason': 'end_turn'},
                  });
                });
            }
          };
          transports.add(transport);
          return transport;
        }

        final engine = AcpEngine(
          client: bridge,
          kind: CodeEngineKind.agy,
          transportFactory: (_, __, ___) => open(),
        );
        List<String> methods(_FakeLineTransport t) => [
              for (final line in t.sentLines)
                (jsonDecode(line) as Map)['method'] as String,
            ];
        await engine.startOrResume(
          device: _testDevice(),
          token: 'tok',
          cwd: '/tmp/ws',
          permissionMode: CodePermissionMode.manual,
        );
        await engine.prompt('hi');
        expect(transports, hasLength(1));
        expect(bridge.deletedSessionIds, isEmpty);

        await engine.prompt('hi again');
        expect(bridge.deletedSessionIds, ['bridge_agent_1']);
        expect(transports, hasLength(2));
        expect(methods(transports[0]).where((m) => m == 'session/prompt'),
            hasLength(1));
        expect(methods(transports[1]),
            ['initialize', 'session/load', 'session/prompt']);

        // That one was answered, so the process is kept.
        await engine.prompt('and again');
        expect(transports, hasLength(2));
        await engine.dispose();
      });
    }

    test('leaves an ordinary reply alone', () async {
      final (text, bridge) = await replyTo('pong');
      expect(text, 'pong');
      expect(bridge.commands, isEmpty);
    });
  });

  group('OpenCode usage limit', () {
    String logLine(DateTime at, String error) =>
        'timestamp=${at.toUtc().toIso8601String()} level=ERROR '
        'message="stream error" session.id=ses_1 error.error="$error"';

    test('reads a refusal logged during the turn, and nothing older', () {
      final since = DateTime.now();
      final during = since.add(const Duration(seconds: 3));
      final before = since.subtract(const Duration(hours: 1));
      const limit = 'AI_APICallError: Free usage limit reached.';
      expect(
        opencodeRefusalMessage(logLine(during, limit), since: since),
        contains('free usage limit is reached'),
      );
      expect(
        opencodeRefusalMessage(logLine(before, limit), since: since),
        isNull,
      );
      expect(
        opencodeRefusalMessage(
          logLine(during, 'AI_APICallError: Insufficient balance'),
          since: since,
        ),
        'The model provider refused OpenCode: Insufficient balance',
      );
      expect(
        opencodeRefusalMessage(
          logLine(during, 'AI_APICallError: Overloaded'),
          since: since,
        ),
        isNull,
      );
      expect(opencodeRefusalMessage('', since: since), isNull);
    });

    test('never puts an unsafe session id in a command', () {
      expect(opencodeRefusalCommand('ses_1; rm -rf ~'), isNull);
      expect(opencodeRefusalCommand('ses_1'), contains('ses_1'));
    });

    test('a silent turn that was refused ends with the reason', () async {
      final bridge = _StubBridgeClient();
      final transport = _FakeLineTransport();
      final engine = AcpEngine(
        client: bridge,
        kind: CodeEngineKind.opencode,
        transportFactory: (_, __, ___) => transport,
        silenceBeforeRefusalCheck: const Duration(milliseconds: 20),
      );
      final events = <AgentTurnEvent>[];
      engine.events.listen(events.add);
      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        final id = req['id'];
        switch (req['method']) {
          case 'initialize':
            transport.pushJson({'jsonrpc': '2.0', 'id': id, 'result': {}});
          case 'session/new':
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {'sessionId': 'ses_1'},
            });
          case 'session/prompt':
            bridge.execOutput = logLine(
              DateTime.now(),
              'AI_APICallError: Free usage limit reached.',
            );
        }
      };
      await engine.startOrResume(
        device: _testDevice(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );
      await expectLater(
        engine.prompt('hi').timeout(const Duration(seconds: 5)),
        throwsA(
          isA<StateError>().having(
            (e) => e.toString(),
            'what the user sees',
            startsWith("OpenCode's free usage limit is reached"),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        events.whereType<AgentErrorEvent>().single.message,
        contains('free usage limit is reached'),
      );
      expect(
        transport.sentLines.where((l) => l.contains('session/cancel')),
        isNotEmpty,
      );
      await engine.dispose();
    });
  });

  group('AcpEngine long turns', () {
    testWidgets('a turn that is silent for hours still finishes',
        (tester) async {
      final (engine, transport, events, promptIds) =
          (await tester.runAsync(_startDroppableAcp))!;
      var finished = false;
      Object? error;
      unawaited(
        engine
            .prompt('Audit the app with five sub-agents')
            .then((_) => finished = true)
            .catchError((Object e) {
          error = e;
          return false;
        }),
      );
      await tester.pump(const Duration(hours: 3));
      expect(error, isNull);
      expect(finished, isFalse);

      transport.pushJson({
        'jsonrpc': '2.0',
        'id': promptIds.single,
        'result': {'stopReason': 'end_turn'},
      });
      await tester.pump();
      await tester.pump();
      expect(finished, isTrue);
      expect(events.whereType<AgentErrorEvent>(), isEmpty);
    });

    test('a dropped socket is reopened and the turn carries on', () async {
      final (engine, transport, events, promptIds) = await _startDroppableAcp();
      final turn = engine.prompt('Run sub-agents');
      await Future<void>.delayed(Duration.zero);

      transport.drop();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(transport.connects, 2);
      expect(events.whereType<AgentErrorEvent>(), isEmpty);

      transport.pushJson({
        'jsonrpc': '2.0',
        'id': promptIds.single,
        'result': {'stopReason': 'end_turn'},
      });
      await turn;
      await Future<void>.delayed(Duration.zero);
      expect(events.whereType<AgentTurnCompleted>(), hasLength(1));
      await engine.dispose();
    });

    test('a bridge that never comes back ends the turn with a message',
        () async {
      final (engine, transport, events, _) = await _startDroppableAcp();
      final turn = engine.prompt('Run sub-agents');
      final failure = expectLater(
        turn,
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Lost the connection to the bridge'),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      transport
        ..refuse = true
        ..drop();
      await failure;
      await Future<void>.delayed(Duration.zero);
      expect(events.whereType<AgentErrorEvent>(), hasLength(1));
      await engine.dispose();
    });

    test('a restarted bridge ends the turn at once', () async {
      final (engine, transport, events, _) = await _startDroppableAcp();
      final failure = expectLater(
        engine.prompt('Run sub-agents'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('The bridge was restarted'),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      transport
        ..gone = true
        ..drop();
      await failure;
      await Future<void>.delayed(Duration.zero);
      expect(events.whereType<AgentProcessExited>(), hasLength(1));
      expect(engine.agentGone, isTrue);
      await engine.dispose();
    });

    for (final (name, create)
        in <(String, AgentEngine Function(AgentLineTransport, List<Duration>))>[
      (
        'Claude',
        (transport, delays) => ClaudeAgentEngine(
              client: _StubBridgeClient(),
              transportFactory: (_, __, ___) => transport,
              initializeWait: Duration.zero,
              reconnectDelays: delays,
            ),
      ),
      (
        'Codex',
        (transport, delays) => CodexEngine(
              client: _StubBridgeClient(),
              transportFactory: (_, __, ___) => transport,
              reconnectDelays: delays,
            ),
      ),
      (
        'pi',
        (transport, delays) => PiEngine(
              client: _StubBridgeClient(),
              transportFactory: (_, __, ___) => transport,
              reconnectDelays: delays,
            ),
      ),
    ]) {
      test('$name gets a dropped connection back, or says why not', () async {
        final transport = _DroppableTransport();
        transport.onSent = (line) {
          final request = jsonDecode(line) as Map<String, dynamic>;
          final id = request['id'];
          if (id == null) return;
          transport.pushJson(
            name == 'pi'
                ? {
                    'type': 'response',
                    'id': id,
                    'command': request['type'],
                    'success': true,
                    'data': <String, dynamic>{},
                  }
                : {
                    'jsonrpc': '2.0',
                    'id': id,
                    'result': {
                      'authenticated': true,
                      'thread': {'id': 't1'},
                      'turn': {'id': 'u1'},
                    },
                  },
          );
        };
        final engine = create(
          transport,
          const [Duration.zero, Duration(milliseconds: 5)],
        );
        final events = <AgentTurnEvent>[];
        engine.events.listen(events.add);
        await engine.startOrResume(
          device: _testDevice(),
          token: 'tok',
          cwd: '/tmp/ws',
          permissionMode: CodePermissionMode.manual,
        );

        transport.drop();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(transport.connects, 2);
        expect(transport.isConnected, isTrue);
        expect(events.whereType<AgentErrorEvent>(), isEmpty);

        transport
          ..refuse = true
          ..drop();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(
          events.whereType<AgentErrorEvent>().single.message,
          contains('Lost the connection to the bridge'),
        );

        transport
          ..gone = true
          ..drop();
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(
          events.whereType<AgentProcessExited>().single.message,
          contains('The bridge was restarted'),
        );
        await engine.dispose();
      });
    }

    test('a permission denied while offline reaches the agent afterwards',
        () async {
      final (engine, transport, _, _) = await _startDroppableAcp();
      transport.pushJson({
        'jsonrpc': '2.0',
        'id': 77,
        'method': 'session/request_permission',
        'params': {
          'toolCall': {'toolCallId': 't1', 'title': 'Run rm'},
          'options': [
            {'optionId': 'yes', 'kind': 'allow_once', 'name': 'Allow'},
          ],
        },
      });
      await Future<void>.delayed(Duration.zero);

      transport.drop();
      await Future<void>.delayed(const Duration(milliseconds: 40));

      final reply = transport.sentLines
          .map((l) => jsonDecode(l) as Map<String, dynamic>)
          .singleWhere((m) => m['id'] == 77);
      expect(reply['result']['outcome']['outcome'], 'cancelled');
      await engine.dispose();
    });
  });

  group('AcpEngine (Antigravity / ACP v1)', () {
    test(
        'replays redacted ACP fixture: configOptions, thoughts, diff, approval, plan, usage, U+2028, unknown tolerance',
        () async {
      final fixture = jsonDecode(
        File('test/fixtures/acp_transcript_fixture.json').readAsStringSync(),
      ) as Map<String, dynamic>;

      final bridge = _StubBridgeClient();
      final transport = _FakeLineTransport();
      final engine = AcpEngine(
        client: bridge,
        kind: CodeEngineKind.agy,
        transportFactory: (_, __, ___) => transport,
      );

      final events = <AgentTurnEvent>[];
      final sub = engine.events.listen(events.add);

      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        final method = req['method'];
        final id = req['id'];
        if (method == 'initialize') {
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': id,
            'result': fixture['initializeResult'],
          });
        } else if (method == 'session/new') {
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': id,
            'result': fixture['sessionNewResult'],
          });
        } else if (method == 'session/prompt') {
          for (final frame in (fixture['turnFrames'] as List)) {
            if (frame is String) {
              transport.pushStdout(frame);
            } else if (frame is Map) {
              transport.pushJson(Map<String, dynamic>.from(frame));
            }
          }
          // Wait briefly for permission answer before finishing prompt RPC
          Future<void>.delayed(const Duration(milliseconds: 30), () {
            transport.pushJson({
              'jsonrpc': '2.0',
              'id': id,
              'result': {'stopReason': 'end_turn'},
            });
          });
        }
      };

      final handle = await engine.startOrResume(
        device: _testDevice(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
        enableEgressFilter: true,
      );

      expect(bridge.lastStartedAgentId, 'agy');
      expect(bridge.lastEgressFilter, isTrue);
      expect(handle.protocolSessionId, 'acp_sess_demo_01');
      expect(
          handle.models.map((m) => m.id), ['gemini-3-pro', 'gemini-3-flash']);
      expect(handle.reasoningLevels, ['off', 'low', 'medium', 'high']);

      final permFuture = engine.events
          .where((e) => e is AgentPermissionRequested)
          .cast<AgentPermissionRequested>()
          .first;

      final promptFuture = engine.prompt('Update main.dart');
      final permEvt = await permFuture;
      expect(permEvt.request.options.length, 2);
      expect(permEvt.request.options.first.optionId, 'allow-once');

      await engine.answerPermission(
        permEvt.request.requestId,
        selectedOptionId: 'allow-once',
        approved: true,
      );
      await promptFuture;
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Verify exact ACP permission response was written
      final permReply = transport.sentLines
          .map((l) => jsonDecode(l) as Map<String, dynamic>)
          .firstWhere((m) => m['id'] == 99);
      expect(permReply['result']['outcome']['outcome'], 'selected');
      expect(permReply['result']['outcome']['optionId'], 'allow-once');

      // Verify text (with U+2028 intact), thought, diff, plan, usage, commands
      final text = events.whereType<AgentTextDelta>().map((e) => e.text).join();
      expect(text, 'Updated line\u2028safely.');
      final thought =
          events.whereType<AgentThoughtDelta>().map((e) => e.text).join();
      expect(thought, 'Checking diff target...');
      final diffTool = events
          .whereType<AgentToolCallEvent>()
          .firstWhere((t) => t.diffPath == 'lib/main.dart');
      expect(diffTool.diffOldText, 'final a = 1;');
      expect(diffTool.diffNewText, 'final a = 2;');
      expect(events.whereType<AgentPlanUpdated>().last.entries.length, 2);
      expect(
          events.whereType<AgentUsageUpdated>().last.usage.usedTokens, 12400);
      expect(events.whereType<AgentCommandsUpdated>().last.commands.first.name,
          'fix');

      await sub.cancel();
      await engine.dispose();
    });

    test('fails closed (denies) unanswered permission requests on timeout',
        () async {
      final bridge = _StubBridgeClient();
      final transport = _FakeLineTransport();
      final engine = AcpEngine(
        client: bridge,
        transportFactory: (_, __, ___) => transport,
        permissionTimeout: const Duration(milliseconds: 40),
      );

      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        if (req['method'] == 'initialize') {
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': req['id'],
            'result': {'protocolVersion': 1},
          });
        } else if (req['method'] == 'session/new') {
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': req['id'],
            'result': {'sessionId': 's_timeout'},
          });
        }
      };

      await engine.startOrResume(
        device: _testDevice(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );

      transport.pushJson({
        'jsonrpc': '2.0',
        'id': 77,
        'method': 'session/request_permission',
        'params': {
          'sessionId': 's_timeout',
          'toolCall': {'toolCallId': 'tc_x', 'title': 'Run rm'},
          'options': [
            {'optionId': 'allow', 'name': 'Allow', 'kind': 'allow_once'},
            {'optionId': 'deny', 'name': 'Deny', 'kind': 'reject_once'},
          ],
        },
      });

      await Future<void>.delayed(const Duration(milliseconds: 90));
      final reply = transport.sentLines
          .map((l) => jsonDecode(l) as Map<String, dynamic>)
          .firstWhere((m) => m['id'] == 77);
      // Timed out permission MUST fail closed!
      expect(reply['result']['outcome']['outcome'], isNot('selected'));

      await engine.dispose();
    });
  });

  group('PiEngine (pi --mode rpc)', () {
    test(
        'replays redacted pi RPC fixture and handles confirm UI + agent_settled',
        () async {
      final fixture = jsonDecode(
        File('test/fixtures/pi_rpc_transcript_fixture.json').readAsStringSync(),
      ) as Map<String, dynamic>;

      final bridge = _StubBridgeClient();
      final transport = _FakeLineTransport();
      final engine = PiEngine(
        client: bridge,
        transportFactory: (_, __, ___) => transport,
      );

      final events = <AgentTurnEvent>[];
      final sub = engine.events.listen(events.add);

      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        final type = req['type'];
        final id = req['id'];
        if (type == 'get_state') {
          transport.pushJson({
            'type': 'response',
            'id': id,
            'command': 'get_state',
            'success': true,
            'data': fixture['stateData'],
          });
        } else if (type == 'get_available_models') {
          transport.pushJson({
            'type': 'response',
            'id': id,
            'command': 'get_available_models',
            'success': true,
            'data': {'models': fixture['availableModels']},
          });
        } else if (type == 'get_available_thinking_levels') {
          transport.pushJson({
            'type': 'response',
            'id': id,
            'command': 'get_available_thinking_levels',
            'success': true,
            'data': {'levels': fixture['thinkingLevels']},
          });
        } else if (type == 'get_commands') {
          transport.pushJson({
            'type': 'response',
            'id': id,
            'command': 'get_commands',
            'success': true,
            'data': {'commands': []},
          });
        } else if (type == 'prompt') {
          transport.pushJson({
            'type': 'response',
            'id': id,
            'command': 'prompt',
            'success': true,
          });
          for (final evt in (fixture['turnEvents'] as List)) {
            transport.pushJson(Map<String, dynamic>.from(evt as Map));
          }
        }
      };

      final handle = await engine.startOrResume(
        device: _testDevice(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );

      expect(handle.models.length, 2);
      expect(handle.reasoningLevels, ['off', 'low', 'medium', 'high']);

      final permFuture = engine.events
          .where((e) => e is AgentPermissionRequested)
          .cast<AgentPermissionRequested>()
          .first;
      final doneFuture = engine.events
          .where((e) => e is AgentTurnCompleted)
          .cast<AgentTurnCompleted>()
          .first;

      await engine.prompt('Check git status');
      final permEvt = await permFuture;
      await engine.answerPermission(permEvt.request.requestId, approved: true);
      await doneFuture;

      final uiReply = transport.sentLines
          .map((l) => jsonDecode(l) as Map<String, dynamic>)
          .firstWhere((m) => m['type'] == 'extension_ui_response');
      expect(uiReply['id'], 'ui_req_1');
      expect(uiReply['confirmed'], isTrue);

      final text = events.whereType<AgentTextDelta>().map((e) => e.text).join();
      expect(text, 'Working tree clean\u2028ready.');

      transport.pushJson({'type': 'compaction_end', 'aborted': false});
      transport.pushJson({
        'type': 'compaction_end',
        'aborted': false,
        'result': {'tokensBefore': 150000},
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        events.whereType<AgentContextCompacted>().map((e) => e.tokensBefore),
        [150000],
      );

      await sub.cancel();
      await engine.dispose();
    });
  });

  group('CodexEngine & ClaudeAgentEngine', () {
    test(
        'CodexEngine discovers models, streams deltas, and fails closed on approval',
        () async {
      final bridge = _StubBridgeClient();
      final transport = _FakeLineTransport();
      final engine = CodexEngine(
        client: bridge,
        transportFactory: (_, __, ___) => transport,
        permissionTimeout: const Duration(milliseconds: 40),
      );

      final events = <AgentTurnEvent>[];
      final sub = engine.events.listen(events.add);

      transport.onSent = (line) {
        final req = jsonDecode(line) as Map<String, dynamic>;
        final method = req['method'];
        final id = req['id'];
        if (method == 'initialize') {
          transport.pushJson({'jsonrpc': '2.0', 'id': id, 'result': {}});
        } else if (method == 'account/read') {
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': id,
            'result': {'signedIn': true},
          });
        } else if (method == 'model/list') {
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'data': [
                {
                  'id': 'gpt-5.2-codex',
                  'name': 'GPT-5.2 Codex',
                  'reasoningEfforts': ['low', 'medium', 'high'],
                }
              ]
            },
          });
        } else if (method == 'account/rateLimits/read') {
          transport.pushJson({'jsonrpc': '2.0', 'id': id, 'result': {}});
        } else if (method == 'thread/start') {
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'thread': {'id': 'thr_1'}
            },
          });
        } else if (method == 'turn/start') {
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': id,
            'result': {
              'turn': {'id': 'turn_1'}
            },
          });
          transport.pushJson({
            'jsonrpc': '2.0',
            'method': 'item/agentMessage/delta',
            'params': {'delta': 'Codex hello'},
          });
          transport.pushJson({
            'jsonrpc': '2.0',
            'id': 501,
            'method': 'item/commandExecution/requestApproval',
            'params': {'command': 'rm -rf build', 'itemId': 'cmd_1'},
          });
          transport.pushJson({
            'jsonrpc': '2.0',
            'method': 'thread/tokenUsage/updated',
            'params': {
              'tokenUsage': {
                'total': {'totalTokens': 90000},
                'last': {'totalTokens': 12000},
                'modelContextWindow': 272000,
              },
            },
          });
          transport.pushJson({
            'jsonrpc': '2.0',
            'method': 'turn/completed',
            'params': {'status': 'completed'},
          });
        }
      };

      final handle = await engine.startOrResume(
        device: _testDevice(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );
      expect(handle.models.first.id, 'gpt-5.2-codex');

      await engine.prompt('Say hi');
      await Future<void>.delayed(const Duration(milliseconds: 90));

      final approvalReply = transport.sentLines
          .map((l) => jsonDecode(l) as Map<String, dynamic>)
          .firstWhere((m) => m['id'] == 501);
      expect(approvalReply['result']['decision'], 'decline');
      expect(events.whereType<AgentTextDelta>().map((e) => e.text).join(),
          'Codex hello');
      final usage = events.whereType<AgentUsageUpdated>().last.usage;
      expect(usage.usedTokens, 12000);
      expect(usage.contextWindow, 272000);

      await sub.cancel();
      await engine.dispose();
    });

    test(
        'ClaudeAgentEngine parses stream-json and fails closed on control_request',
        () async {
      final bridge = _StubBridgeClient();
      final transport = _FakeLineTransport();
      final engine = ClaudeAgentEngine(
        initializeWait: const Duration(milliseconds: 50),
        client: bridge,
        transportFactory: (_, __, ___) => transport,
        permissionTimeout: const Duration(milliseconds: 40),
      );

      final events = <AgentTurnEvent>[];
      final sub = engine.events.listen(events.add);

      await engine.startOrResume(
        device: _testDevice(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );
      expect(bridge.lastStartedAgentId, 'claude');

      transport.pushJson({
        'type': 'system',
        'subtype': 'init',
        'session_id': 'claude_s1',
        'model': 'claude-sonnet-4-5',
      });
      transport.pushJson({
        'type': 'assistant',
        'message': {
          'content': [
            {'type': 'text', 'text': 'Hello from Claude Agent'},
          ],
        },
      });
      transport.pushJson({
        'type': 'control_request',
        'request_id': 'ctrl_1',
        'request': {
          'subtype': 'can_use_tool',
          'tool_name': 'Bash',
          'input': {'command': 'ls'},
        },
      });
      transport.pushJson({
        'type': 'result',
        'subtype': 'success',
        'usage': {'input_tokens': 100, 'output_tokens': 50},
      });

      await Future<void>.delayed(const Duration(milliseconds: 90));
      final ctrlReply = transport.sentLines
          .map((l) => jsonDecode(l) as Map<String, dynamic>)
          .firstWhere((m) => m['type'] == 'control_response');
      expect(ctrlReply['response']['response']['behavior'], 'deny');
      expect(events.whereType<AgentTextDelta>().map((e) => e.text).join(),
          'Hello from Claude Agent');
      // No thinking blocks emitted -> zero AgentThoughtDelta events (no empty thinking box)
      expect(events.whereType<AgentThoughtDelta>(), isEmpty);

      await sub.cancel();
      await engine.dispose();
    });

    test('ClaudeAgentEngine lists the models its initialize reply reports',
        () async {
      final bridge = _StubBridgeClient();
      final transport = _FakeLineTransport();
      final engine = ClaudeAgentEngine(
        initializeWait: const Duration(milliseconds: 50),
        client: bridge,
        transportFactory: (_, __, ___) => transport,
      );
      final events = <AgentTurnEvent>[];
      final sub = engine.events.listen(events.add);

      await engine.startOrResume(
        device: _testDevice(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );

      final init = transport.sentLines
          .map((l) => jsonDecode(l) as Map<String, dynamic>)
          .firstWhere((m) => m['type'] == 'control_request');
      expect(init['request']['subtype'], 'initialize');

      transport.pushJson({
        'type': 'control_response',
        'response': {
          'subtype': 'success',
          'request_id': init['request_id'],
          'response': {
            'models': [
              {
                'value': 'default',
                'resolvedModel': 'claude-opus-5-5',
                'displayName': 'Default (recommended)',
                'description': 'Use the default model',
              },
              {
                'value': 'sonnet',
                'resolvedModel': 'claude-sonnet-5-5',
                'displayName': 'Sonnet',
              },
            ],
          },
        },
      });
      // The CLI then reports the concrete model "default" resolves to.
      transport.pushJson({
        'type': 'system',
        'subtype': 'init',
        'session_id': 'claude_s2',
        'model': 'claude-opus-5-5',
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final config = events.whereType<AgentConfigUpdated>().last;
      expect(config.models.map((m) => m.id), ['default', 'sonnet']);
      expect(config.models.first.name, 'Default (recommended)');
      expect(config.currentModelId, 'default');

      await sub.cancel();
      await engine.dispose();
    });
  });

  group('ClaudeAgentEngine live streaming', () {
    test('streams thinking and text deltas once, and reads effort levels',
        () async {
      final transport = _FakeLineTransport();
      final engine = ClaudeAgentEngine(
        initializeWait: const Duration(milliseconds: 50),
        client: _StubBridgeClient(),
        transportFactory: (_, __, ___) => transport,
      );
      final events = <AgentTurnEvent>[];
      final sub = engine.events.listen(events.add);
      await engine.startOrResume(
        device: _testDevice(),
        token: 'tok',
        cwd: '/tmp/ws',
        permissionMode: CodePermissionMode.manual,
      );
      final init = transport.sentLines
          .map((l) => jsonDecode(l) as Map<String, dynamic>)
          .firstWhere((m) => m['type'] == 'control_request');
      transport.pushJson({
        'type': 'control_response',
        'response': {
          'subtype': 'success',
          'request_id': init['request_id'],
          'response': {
            'models': [
              {
                'value': 'opus',
                'displayName': 'Opus',
                'supportedEffortLevels': ['low', 'medium', 'high'],
              },
            ],
          },
        },
      });
      for (final delta in [
        {'type': 'thinking_delta', 'thinking': 'Let me '},
        {'type': 'thinking_delta', 'thinking': 'check.'},
        {'type': 'text_delta', 'text': 'Done'},
      ]) {
        transport.pushJson({
          'type': 'stream_event',
          'event': {'type': 'content_block_delta', 'delta': delta},
        });
      }
      transport.pushJson({
        'type': 'assistant',
        'message': {
          'content': [
            {'type': 'thinking', 'thinking': 'Let me check.'},
            {'type': 'text', 'text': 'Done'},
          ],
        },
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(
        events.whereType<AgentThoughtDelta>().map((e) => e.text).join(),
        'Let me check.',
      );
      expect(
        events.whereType<AgentTextDelta>().map((e) => e.text).join(),
        'Done',
      );
      final config = events.whereType<AgentConfigUpdated>().last;
      expect(config.models.single.reasoningLevels, ['low', 'medium', 'high']);

      // Two requests in one turn: the context holds the latest one, while
      // `result.usage` adds both up. A subagent's request has its own window.
      for (final (cached, parent) in [(1000, null), (3000, null), (90, 't1')]) {
        transport.pushJson({
          'type': 'assistant',
          'parent_tool_use_id': parent,
          'message': {
            'content': <Object>[],
            'usage': {
              'input_tokens': 10,
              'cache_read_input_tokens': cached,
              'output_tokens': 5,
            },
          },
        });
      }
      transport.pushJson({
        'type': 'result',
        'subtype': 'success',
        'usage': {'input_tokens': 20, 'output_tokens': 400},
        'modelUsage': {
          'claude-opus': {'contextWindow': 200000},
        },
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final usage = events.whereType<AgentUsageUpdated>().last.usage;
      expect(usage.usedTokens, 3015);
      expect(usage.contextWindow, 200000);

      await sub.cancel();
      await engine.dispose();
    });
  });

  test('a cloud reply keeps text, steps and compaction in order', () async {
    final storage = _InMemoryStorageService();
    storage.settings[AppConstants.cloudAgentConsentsKey] = {
      CodeEngineKind.codex.wireId: true,
    };
    final engine = _ScriptedAgentEngine(const [
      AgentTextDelta('Looking first.'),
      AgentToolCallEvent(
        id: 't1',
        toolName: 'shell_exec',
        title: 'Run ls',
        status: 'completed',
      ),
      AgentContextCompacted(tokensBefore: 294100),
      AgentTextDelta('Found it.'),
      AgentTurnCompleted('end_turn'),
    ]);
    final device = _testDevice();
    final container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        appSecretServiceProvider
            .overrideWithValue(_FakeSecretService({device.id: 'tok'})),
        localBridgeClientProvider.overrideWithValue(_StubBridgeClient()),
        agentEngineFactoryProvider.overrideWithValue((_, __) => engine),
        codeDevicesProvider.overrideWith(
          () => _StaticDevicesNotifier(
            CodeDevicesState(devices: [device], activeDeviceId: device.id),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(codeSessionsProvider.notifier);
    final session = notifier.createNewSession(
      deviceId: device.id,
      engine: CodeEngineKind.codex,
    );
    await notifier.sendMessage(session.id, 'Fix bug');

    final messages =
        container.read(codeSessionsProvider).activeSession!.messages;
    expect(messages.map((m) => m.content).toList(),
        ['Fix bug', 'Looking first.', '', '', 'Found it.']);
    // The command ran after the first text, so it sits below it.
    expect(messages[1].decodedToolCalls, isEmpty);
    expect(messages[2].decodedToolCalls.single.id, 't1');
    expect(isCompactionMarker(messages[3]), isTrue);
    expect(messages[3].decodedToolCalls.single.humanSummary,
        'Compacted conversation · was 294.1k tokens');
  });

  group('Strict Offline race protection during cloud agent startup', () {
    test(
      'deletes bridge session and skips prompt when Strict Offline is enabled while startOrResume is awaiting',
      () async {
        final storage = _InMemoryStorageService();
        storage.settings[AppConstants.cloudAgentConsentsKey] = {
          CodeEngineKind.codex.wireId: true,
        };
        final bridge = _StubBridgeClient();
        final startGate = Completer<AgentSessionHandle>();
        final fakeEngine = _DeferredStartAgentEngine(startGate);
        final device = _testDevice();

        final container = ProviderContainer(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            appSecretServiceProvider
                .overrideWithValue(_FakeSecretService({device.id: 'tok'})),
            localBridgeClientProvider.overrideWithValue(bridge),
            agentEngineFactoryProvider.overrideWithValue((_, __) => fakeEngine),
            codeDevicesProvider.overrideWith(
              () => _StaticDevicesNotifier(
                CodeDevicesState(
                  devices: [device],
                  activeDeviceId: device.id,
                ),
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(codeSessionsProvider.notifier);
        final session = notifier.createNewSession(
          deviceId: device.id,
          engine: CodeEngineKind.codex,
        );

        final sendFuture = notifier.sendMessage(session.id, 'Fix bug');
        // Wait until startOrResume has been entered and is awaiting the bridge.
        for (var i = 0; i < 20 && !fakeEngine.startCalled; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        expect(fakeEngine.startCalled, isTrue);

        // User enables Strict Offline while startOrResume is still in flight.
        await storage.saveSetting(AppConstants.strictOfflineModeKey, true);
        await notifier.stopAllCloudAgents();
        expect(bridge.deleteCount, 0);

        // Bridge finishes starting the agent and returns the new bridge session ID.
        startGate.complete(
          const AgentSessionHandle(
            bridgeSessionId: 'bridge_race_99',
            protocolSessionId: 'thr_race_99',
            cwd: '/tmp/ws',
          ),
        );
        await sendFuture;

        expect(fakeEngine.promptCalled, isFalse);
        expect(bridge.deletedSessionIds, contains('bridge_race_99'));
        final state = container.read(codeSessionsProvider);
        expect(state.isGenerating, isFalse);
        expect(state.error, contains('Strict Offline'));
        expect(state.activeSession?.status, 'stopped');
      },
    );
  });
}
