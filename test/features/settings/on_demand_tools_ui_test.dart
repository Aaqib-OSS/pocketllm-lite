import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/widgets/context_window_packer.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_persona.dart';
import 'package:pocketllm_lite/features/settings/presentation/widgets/web_search_connectors.dart'
    show showWebSearchPickerSheet;
import 'package:pocketllm_lite/features/settings/presentation/screens/tool_permissions_screen.dart';
import 'package:pocketllm_lite/features/settings/presentation/widgets/mcp_connectors_section.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/services/app_secret_service.dart';
import 'package:pocketllm_lite/services/device_telemetry_service.dart';
import 'package:pocketllm_lite/services/local_app_connector_service.dart';
import 'package:pocketllm_lite/services/mcp_client_service.dart';
import 'package:pocketllm_lite/services/search/search_settings.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/tool_permission_store.dart';

class _MemStorage extends StorageService {
  final Map<String, dynamic> settings = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      settings.containsKey(key) ? settings[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    settings[key] = value;
  }

  @override
  List<ChatPersona> getPersonas() => [
        ChatPersona(
          id: 'general_assistant',
          name: 'General',
          systemPrompt: 'Helpful',
          avatarSeed: 'av1_12345678',
        ),
      ];
}

class _MemSecureStorage extends FlutterSecureStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

void main() {
  testWidgets(
      'Settings > Connectors > Tools exposes Load tools when needed toggle (on by default)',
      (tester) async {
    final storage = _MemStorage();
    final secure = _MemSecureStorage();
    final connectors = LocalAppConnectorService(invoker: (_, [__]) async => {});
    final telemetry = DeviceTelemetryService(probe: () async => const {});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          appSecretServiceProvider
              .overrideWithValue(AppSecretService(storage: secure)),
          localAppConnectorServiceProvider.overrideWithValue(connectors),
          deviceTelemetryServiceProvider.overrideWithValue(telemetry),
          searchConfigSourceProvider.overrideWithValue(
            AppSearchConfigSource(
              storage: storage,
              secrets: AppSecretService(storage: secure),
              environment: () => const {},
            ),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeData(colorSchemeSeed: const Color(0xFF6750A4)),
          home: const ToolPermissionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final toggleFinder = find.byKey(const ValueKey('on-demand-tools-toggle'));
    await tester.scrollUntilVisible(
      toggleFinder,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.ensureVisible(toggleFinder);
    await tester.pumpAndSettle();
    expect(find.text('Load tools when needed'), findsOneWidget);

    final store = ToolPermissionStore(storage);
    expect(store.isOnDemandToolsEnabled, isTrue);

    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();
    expect(store.isOnDemandToolsEnabled, isFalse);

    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();
    expect(store.isOnDemandToolsEnabled, isTrue);
  });

  testWidgets('Use web search is in view without scrolling the list',
      (tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = _MemStorage();
    final secrets = AppSecretService(storage: _MemSecureStorage());
    bool? result;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          appSecretServiceProvider.overrideWithValue(secrets),
          searchConfigSourceProvider.overrideWithValue(
            AppSearchConfigSource(
              storage: storage,
              secrets: secrets,
              environment: () => const {},
            ),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async =>
                    result = await showWebSearchPickerSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Use web search').hitTestable());
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('Edit MCP server sheet lets user pin and save tools',
      (tester) async {
    final storage = _MemStorage();
    final secure = _MemSecureStorage();
    final registry = McpToolRegistry(
      storage: storage,
      secrets: AppSecretService(storage: secure),
    );
    const server = McpToolServerConfig(
      id: 'srv_demo',
      name: 'Demo MCP',
      url: 'https://mcp.example.com/mcp',
      cachedTools: [
        McpToolDescriptor(
          serverId: 'srv_demo',
          serverName: 'Demo MCP',
          toolName: 'create_issue',
          description: 'Create an issue',
          inputSchema: {'type': 'object', 'properties': {}},
        ),
        McpToolDescriptor(
          serverId: 'srv_demo',
          serverName: 'Demo MCP',
          toolName: 'list_repos',
          description: 'List repositories',
          inputSchema: {'type': 'object', 'properties': {}},
        ),
      ],
    );
    await registry.upsertServer(server);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          appSecretServiceProvider
              .overrideWithValue(AppSecretService(storage: secure)),
          mcpToolRegistryProvider.overrideWithValue(registry),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeData(colorSchemeSeed: const Color(0xFF6750A4)),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showMcpToolServerSheet(ctx, existing: server),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final tileFinder = find.byKey(const ValueKey('mcp-tool-pin-create_issue'));
    await tester.scrollUntilVisible(
      tileFinder,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    expect(find.text('Pinned'), findsNothing);

    await tester.tap(tileFinder);
    await tester.pumpAndSettle();
    expect(find.text('Pinned'), findsOneWidget);

    await tester.tap(find.text('Save server'));
    await tester.pumpAndSettle();

    final saved = registry.listServers().single;
    expect(saved.pinnedTools, ['create_issue']);
    expect(registry.pinnedToolIds(), {'mcp__srv_demo__create_issue'});
  });

  testWidgets('ContextWindowPacker shows saved tool tokens only when positive',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF6750A4)),
        home: const Scaffold(
          body: ContextWindowPacker(
            items: [],
            window: 8192,
            toolTokensSaved: 1240,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Saved 1,240 tool tokens'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF6750A4)),
        home: const Scaffold(
          body: ContextWindowPacker(items: [], window: 8192),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('context-tool-tokens-saved')),
      findsNothing,
    );
  });
}
