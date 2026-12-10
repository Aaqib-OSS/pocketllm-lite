import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/connect_mcp_sheet.dart';
import 'package:pocketllm_lite/features/settings/presentation/widgets/mcp_connectors_section.dart';
import 'package:pocketllm_lite/services/app_secret_service.dart';
import 'package:pocketllm_lite/services/mcp_client_service.dart';
import 'package:pocketllm_lite/services/network_policy_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/tool_calling_service.dart';

class _MemStorage extends StorageService {
  final Map<String, dynamic> settings = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      settings[key] ?? defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    settings[key] = value;
  }
}

class _MemSecrets extends AppSecretService {
  final Map<String, String> values = {};

  @override
  Future<String?> readSearchSecret(String envVar) async => values[envVar];

  @override
  Future<void> writeSearchSecret(String envVar, String value) async {
    if (value.isEmpty) {
      values.remove(envVar);
    } else {
      values[envVar] = value;
    }
  }
}

class _TestMcpRegistry extends McpToolRegistry {
  _TestMcpRegistry({
    required super.storage,
    required super.secrets,
    this.httpClient,
    this.onDiscover,
  });

  final http.Client? httpClient;
  final Future<McpToolServerConfig> Function(
    McpToolServerConfig config,
    String? authToken,
    ToolCallingService? toolService,
  )? onDiscover;

  int discoverCalls = 0;

  @override
  Future<McpToolServerConfig> discoverAndSync(
    McpToolServerConfig config, {
    String? authToken,
    ToolCallingService? toolService,
    http.Client? httpClient,
  }) {
    discoverCalls++;
    final override = onDiscover;
    if (override != null) {
      return override(config, authToken, toolService);
    }
    return super.discoverAndSync(
      config,
      authToken: authToken,
      toolService: toolService,
      httpClient: httpClient ?? this.httpClient,
    );
  }
}

MockClient _mockMcpServerClient({
  List<Map<String, dynamic>> tools = const [
    {'name': 'search_docs', 'description': 'Search docs'},
    {'name': 'create_issue', 'description': 'Create issue'},
  ],
  Completer<void>? gate,
}) {
  return MockClient((request) async {
    if (gate != null) await gate.future;
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final method = body['method'] as String;
    final id = body['id'];

    if (method == 'initialize') {
      return http.Response(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': id,
          'result': {'protocolVersion': '2025-06-18', 'capabilities': {}},
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (method == 'notifications/initialized') {
      return http.Response('', 202);
    }
    if (method == 'tools/list') {
      return http.Response(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': id,
          'result': {'tools': tools},
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    return http.Response('not found', 404);
  });
}

Widget _harness({
  required _MemStorage storage,
  required _TestMcpRegistry registry,
  required ToolCallingService toolService,
  String? initialUrl,
}) {
  return ProviderScope(
    overrides: [
      storageServiceProvider.overrideWithValue(storage),
      mcpToolRegistryProvider.overrideWithValue(registry),
      toolCallingServiceProvider.overrideWithValue(toolService),
    ],
    child: MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6750A4),
          brightness: Brightness.dark,
        ),
      ),
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () =>
                  showConnectMcpServerSheet(ctx, initialUrl: initialUrl),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('looksLikeMcpServerUrl', () {
    test('accepts single https URLs ending in /mcp or /sse', () {
      expect(looksLikeMcpServerUrl('https://mcp.example.com/mcp'), isTrue);
      expect(looksLikeMcpServerUrl('  https://mcp.example.com/mcp/  '), isTrue);
      expect(
        looksLikeMcpServerUrl('https://api.example.com/v1/mcp?token=abc'),
        isTrue,
      );
      expect(
        looksLikeMcpServerUrl('https://api.example.com/v1/mcp/?a=1&b=2'),
        isTrue,
      );
      expect(looksLikeMcpServerUrl('https://mcp.example.com/sse'), isTrue);
      expect(looksLikeMcpServerUrl('https://mcp.example.com/api/sse/'), isTrue);
      expect(
        looksLikeMcpServerUrl('https://mcp.example.com/sse?key=xyz'),
        isTrue,
      );
      expect(looksLikeMcpServerUrl('HTTPS://MCP.EXAMPLE.COM/MCP'), isTrue);
    });

    test('accepts loopback http URLs ending in /mcp or /sse', () {
      expect(looksLikeMcpServerUrl('http://localhost:8080/mcp'), isTrue);
      expect(looksLikeMcpServerUrl('http://127.0.0.1:9000/sse/'), isTrue);
      expect(looksLikeMcpServerUrl('http://[::1]:3000/mcp?x=1'), isTrue);
      expect(looksLikeMcpServerUrl('http://dev.localhost:4000/sse'), isTrue);
    });

    test('rejects non-loopback http, wrong schemes, wrong paths, or prose', () {
      expect(looksLikeMcpServerUrl('http://mcp.example.com/mcp'), isFalse);
      expect(looksLikeMcpServerUrl('http://192.168.1.20:8080/mcp'), isFalse);
      expect(looksLikeMcpServerUrl('http://0.0.0.0:8080/mcp'), isFalse);
      expect(looksLikeMcpServerUrl('ftp://mcp.example.com/mcp'), isFalse);
      expect(looksLikeMcpServerUrl('wss://mcp.example.com/mcp'), isFalse);
      expect(looksLikeMcpServerUrl('https://mcp.example.com'), isFalse);
      expect(looksLikeMcpServerUrl('https://mcp.example.com/'), isFalse);
      expect(looksLikeMcpServerUrl('https://mcp.example.com/notmcp'), isFalse);
      expect(looksLikeMcpServerUrl('https://mcp.example.com/my-sse'), isFalse);
      expect(
        looksLikeMcpServerUrl('https://mcp.example.com/mcp/tools'),
        isFalse,
      );
      expect(looksLikeMcpServerUrl('https://mcp.example.com/mcp//'), isFalse);
      expect(
        looksLikeMcpServerUrl('https://mcp.example.com/mcp#docs'),
        isFalse,
      );
      expect(
        looksLikeMcpServerUrl('connect https://mcp.example.com/mcp'),
        isFalse,
      );
      expect(
        looksLikeMcpServerUrl(
          'https://a.example.com/mcp https://b.example.com/sse',
        ),
        isFalse,
      );
      expect(looksLikeMcpServerUrl('https:///mcp'), isFalse);
      expect(looksLikeMcpServerUrl(''), isFalse);
      expect(looksLikeMcpServerUrl('   '), isFalse);
    });
  });

  group('validateMcpServerUrl', () {
    test('enforces Strict Offline for non-loopback URLs only', () {
      final storage = _MemStorage()
        ..settings[AppConstants.strictOfflineModeKey] = true;
      final policy = NetworkPolicyService.test()..init(storage);

      expect(
        validateMcpServerUrl(
          'https://mcp.example.com/mcp',
          checkStrictOffline: true,
          policy: policy,
        ),
        'Strict Offline is on.',
      );
      expect(
        validateMcpServerUrl(
          'http://192.168.1.10:8080/mcp',
          checkStrictOffline: true,
          policy: policy,
        ),
        'Strict Offline is on.',
      );
      expect(
        validateMcpServerUrl(
          'http://127.0.0.1:8080/mcp',
          checkStrictOffline: true,
          policy: policy,
        ),
        isNull,
      );
      expect(
        validateMcpServerUrl(
          'http://mcp.example.com/mcp',
          checkStrictOffline: true,
          policy: policy,
        ),
        isNotNull,
      );
    });
  });

  group('showConnectMcpServerSheet', () {
    late _MemStorage storage;
    late _MemSecrets secrets;
    late ToolCallingService toolService;

    setUp(() {
      storage = _MemStorage();
      secrets = _MemSecrets();
      toolService = ToolCallingService();
      NetworkPolicyService().init(storage);
    });

    testWidgets(
      'renders prefilled URL, name, obscured token, and blocks non-https remote URL',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        final registry = _TestMcpRegistry(
          storage: storage,
          secrets: secrets,
          httpClient: _mockMcpServerClient(),
        );

        await tester.pumpWidget(
          _harness(
            storage: storage,
            registry: registry,
            toolService: toolService,
            initialUrl: 'http://mcp.example.com/mcp',
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('Connect MCP server'), findsOneWidget);
        expect(find.text('Server URL'), findsOneWidget);
        expect(find.text('Name (optional)'), findsOneWidget);
        expect(find.text('Bearer token (optional)'), findsOneWidget);
        expect(find.text('Connect'), findsOneWidget);
        expect(find.text('http://mcp.example.com/mcp'), findsOneWidget);

        // Bearer token input must be obscured.
        final tokenField = tester.widget<TextField>(
          find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.labelText == 'Bearer token (optional)',
          ),
        );
        expect(tokenField.obscureText, isTrue);

        // Never auto-connects when opened.
        expect(registry.discoverCalls, 0);

        // Pressing Connect blocks non-https remote URL without calling network.
        await tester.tap(find.text('Connect'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Plain http:// is only allowed on this device or your local network.',
          ),
          findsOneWidget,
        );
        expect(registry.discoverCalls, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('refuses non-loopback URL when Strict Offline is on',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      storage.settings[AppConstants.strictOfflineModeKey] = true;
      NetworkPolicyService().init(storage);

      final registry = _TestMcpRegistry(
        storage: storage,
        secrets: secrets,
        httpClient: _mockMcpServerClient(),
      );

      await tester.pumpWidget(
        _harness(
          storage: storage,
          registry: registry,
          toolService: toolService,
          initialUrl: 'https://mcp.example.com/mcp',
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();

      expect(find.text('Strict Offline is on.'), findsOneWidget);
      expect(registry.discoverCalls, 0);
    });

    testWidgets(
      'shows progress, registers tools immediately, then shows server name, tool count, and Done',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        final gate = Completer<void>();
        final registry = _TestMcpRegistry(
          storage: storage,
          secrets: secrets,
          httpClient: _mockMcpServerClient(gate: gate),
        );

        await tester.pumpWidget(
          _harness(
            storage: storage,
            registry: registry,
            toolService: toolService,
            initialUrl: 'https://mcp.example.com/mcp',
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byWidgetPredicate(
            (w) =>
                w is TextField && w.decoration?.labelText == 'Name (optional)',
          ),
          'Docs MCP',
        );
        await tester.enterText(
          find.byWidgetPredicate(
            (w) =>
                w is TextField &&
                w.decoration?.labelText == 'Bearer token (optional)',
          ),
          'secret-tok',
        );

        await tester.tap(find.text('Connect'));
        await tester.pump();

        expect(find.text('Connecting…'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        gate.complete();
        await tester.pumpAndSettle();

        expect(registry.discoverCalls, 1);
        expect(find.text('Docs MCP'), findsOneWidget);
        expect(find.text('2 tools'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);

        // Tools are registered immediately in ToolCallingService.
        final registered = registry.enabledToolIds();
        expect(registered, hasLength(2));
        for (final id in registered) {
          expect(toolService.getTool(id), isNotNull);
        }

        // Token was stored securely.
        final savedServer = registry.listServers().single;
        expect(await registry.readAuthToken(savedServer.id), 'secret-tok');

        // Done closes the sheet.
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(find.text('Done'), findsNothing);
      },
    );

    testWidgets('shows short error and keeps form on discovery failure',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final registry = _TestMcpRegistry(
        storage: storage,
        secrets: secrets,
        onDiscover: (_, __, ___) async =>
            throw const McpClientException('MCP server returned HTTP 401.'),
      );

      await tester.pumpWidget(
        _harness(
          storage: storage,
          registry: registry,
          toolService: toolService,
          initialUrl: 'https://api.example.com/mcp',
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();

      expect(find.text('MCP server returned HTTP 401.'), findsOneWidget);
      expect(find.text('Connect'), findsOneWidget);
      final urlField = tester.widget<TextField>(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'Server URL',
        ),
      );
      expect(urlField.controller?.text, 'https://api.example.com/mcp');
      expect(find.text('Done'), findsNothing);
    });
  });
}
