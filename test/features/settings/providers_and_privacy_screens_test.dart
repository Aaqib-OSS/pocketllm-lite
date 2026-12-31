import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/design_system/pocket_controls.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/design_system/design_system.dart';
import 'package:pocketllm_lite/features/chat/domain/models/ollama_model.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';
import 'package:pocketllm_lite/features/settings/presentation/screens/network_audit_log_screen.dart';
import 'package:pocketllm_lite/features/settings/presentation/screens/privacy_network_screen.dart';
import 'package:pocketllm_lite/features/settings/presentation/screens/providers_settings_screen.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/providers/model_manager_provider.dart';
import 'package:pocketllm_lite/services/chatgpt_auth_service.dart';
import 'package:pocketllm_lite/services/error_log_service.dart';
import 'package:pocketllm_lite/services/ollama_service.dart';
import 'package:pocketllm_lite/services/openai_server_service.dart';
import 'package:pocketllm_lite/services/remote_provider_registry.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _InMemoryStorage extends StorageService {
  final Map<String, dynamic> _settings = <String, dynamic>{};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      _settings.containsKey(key) ? _settings[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    _settings[key] = value;
  }
}

class _StubCodeDevicesNotifier extends CodeDevicesNotifier {
  _StubCodeDevicesNotifier(this._initial);
  final CodeDevicesState _initial;

  @override
  CodeDevicesState build() => _initial;

  @override
  Future<void> refreshAll() async {}
}

class _StubCachedAgentModelsNotifier extends CachedAgentModelsNotifier {
  _StubCachedAgentModelsNotifier(this._initial);
  final Map<String, List<AgentModelOption>> _initial;

  @override
  Map<String, List<AgentModelOption>> build() => _initial;
}

class _StubOpenAiServerService implements OpenAiServerService {
  @override
  bool get isRunning => false;

  @override
  int? get boundPort => null;

  @override
  String? get activeApiKey => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _StubRemoteProviderRegistry extends RemoteProviderRegistry {
  @override
  Future<List<RemoteProviderConfig>> load() async => const [];
}

class _EmptyModelManager extends ModelManagerNotifier {
  @override
  ModelManagerState build() => const ModelManagerState(models: {});
}

class _FakeOllamaService extends OllamaService {
  final names = ['garden:latest'];

  @override
  Future<bool> checkConnection() async => true;

  @override
  Future<List<OllamaModel>> listModels() async => [
        for (final name in names)
          OllamaModel(name: name, modifiedAt: '', size: 1, digest: name),
      ];

  @override
  Future<void> deleteModel(String name) async => names.remove(name);
}

void main() {
  testWidgets(
      'ProvidersSettingsScreen splits Connected/Not connected with pill slider and shows agent folder, model & reasoning',
      (tester) async {
    final storage = _InMemoryStorage();
    const device = BridgeDevice(
      id: 'dev-1',
      name: 'Termux',
      backend: ShellBackendType.termux,
      isConnected: true,
      bridgeVersion: '1.2.2',
      supportsAgentRelay: true,
      workspaceRoot: '/data/workspace',
    );
    const codexAgent = BridgeAgentDescriptor(
      engine: CodeEngineKind.codex,
      name: 'Codex',
      protocol: 'codex_app_server',
      installed: true,
      version: '0.1.2',
      availability: BridgeAgentAvailability.ready,
      runtime: 'proot',
      arch: 'arm64',
      supportedOnArch: true,
      installCommand: '',
      signInCommand: '',
      telemetryNote: '',
      docsUrl: '',
      privacyUrl: '',
    );
    const codexModel = AgentModelOption(
      id: 'gpt-5.3-codex',
      name: 'GPT-5.3 Codex',
      providerId: 'openai',
      providerLabel: 'OpenAI',
      engine: CodeEngineKind.codex,
      reasoningLevels: ['low', 'medium', 'high'],
      defaultReasoning: 'medium',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          openAiServerServiceProvider.overrideWithValue(
            _StubOpenAiServerService(),
          ),
          remoteProviderRegistryProvider.overrideWithValue(
            _StubRemoteProviderRegistry(),
          ),
          ollamaConnectionProvider.overrideWith(
            (_) async => const OllamaConnectionSnapshot(
              phase: OllamaConnectionPhase.disconnected,
              endpoint: 'http://127.0.0.1:11434',
              models: [],
              message: 'Offline',
            ),
          ),
          chatGptAccountProvider.overrideWith(
            (_) async => const ChatGptAccountState(signedIn: false),
          ),
          codeDevicesProvider.overrideWith(
            () => _StubCodeDevicesNotifier(
              const CodeDevicesState(
                devices: [device],
                activeDeviceId: 'dev-1',
                agentsByDevice: {
                  'dev-1': [codexAgent],
                },
              ),
            ),
          ),
          cachedAgentModelsProvider.overrideWith(
            () => _StubCachedAgentModelsNotifier(
              const {
                'codex': [codexModel],
              },
            ),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.lightTheme,
          home: const ProvidersSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // App bar is Providers (never Models & Inference) with separate action buttons.
    expect(find.text('Providers'), findsOneWidget);
    expect(find.text('Models & Inference'), findsNothing);
    final appBar = tester.widget<LiquidGlassDetachedAppBar>(
      find.byType(LiquidGlassDetachedAppBar),
    );
    expect(appBar.groupActions, isFalse);

    // No redundant empty-state card or View available providers button.
    expect(find.text('No providers connected'), findsNothing);
    expect(find.text('View available providers'), findsNothing);

    // Connected / Not connected pill slider exists.
    expect(
      find.byType(PocketGlassSegmentedControl<dynamic>),
      findsNothing,
    );
    expect(find.textContaining('Connected ('), findsOneWidget);
    expect(find.textContaining('Not connected ('), findsOneWidget);

    // Connected Codex agent shows its backend model, folder, and reasoning effort.
    expect(find.text('Codex'), findsOneWidget);
    expect(find.text('/data/workspace'), findsOneWidget);
    expect(find.text('GPT-5.3 Codex'), findsOneWidget);
    expect(find.text('Reasoning effort'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);

    // Switch to Not connected tab: ChatGPT, Ollama, and other coding agents appear
    // with untinted brand PNG logos (never solid-square tinted).
    await tester.tap(find.textContaining('Not connected ('));
    await tester.pumpAndSettle();
    expect(find.text('ChatGPT'), findsOneWidget);
    expect(find.text('Ollama'), findsOneWidget);
    for (final widget in tester.widgetList<Image>(find.byType(Image))) {
      expect(widget.color, isNull);
    }
    await tester.scrollUntilVisible(
      find.text('OpenAI-compatible Local API'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('OpenAI-compatible Local API'), findsOneWidget);
  });

  testWidgets(
      'ProvidersSettingsScreen omits No providers connected card when 0 connected in dark theme',
      (tester) async {
    final storage = _InMemoryStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          openAiServerServiceProvider.overrideWithValue(
            _StubOpenAiServerService(),
          ),
          remoteProviderRegistryProvider.overrideWithValue(
            _StubRemoteProviderRegistry(),
          ),
          ollamaConnectionProvider.overrideWith(
            (_) async => const OllamaConnectionSnapshot(
              phase: OllamaConnectionPhase.disconnected,
              endpoint: 'http://127.0.0.1:11434',
              models: [],
              message: 'Offline',
            ),
          ),
          chatGptAccountProvider.overrideWith(
            (_) async => const ChatGptAccountState(signedIn: false),
          ),
          codeDevicesProvider.overrideWith(
            () => _StubCodeDevicesNotifier(const CodeDevicesState()),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.darkTheme,
          home: const ProvidersSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Connected (0)'), findsOneWidget);
    expect(find.text('No providers connected'), findsNothing);
    expect(find.text('View available providers'), findsNothing);
  });

  testWidgets(
      'the chat model list follows Ollama after Save, Refresh and Delete',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final ollama = _FakeOllamaService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(_InMemoryStorage()),
          openAiServerServiceProvider.overrideWithValue(
            _StubOpenAiServerService(),
          ),
          remoteProviderRegistryProvider.overrideWithValue(
            _StubRemoteProviderRegistry(),
          ),
          errorLogServiceProvider.overrideWithValue(ErrorLogService()),
          ollamaServiceProvider.overrideWithValue(ollama),
          modelManagerProvider.overrideWith(_EmptyModelManager.new),
          chatGptAccountProvider.overrideWith(
            (_) async => const ChatGptAccountState(signedIn: false),
          ),
          codeDevicesProvider.overrideWith(
            () => _StubCodeDevicesNotifier(const CodeDevicesState()),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.lightTheme,
          home: const ProvidersSettingsScreen(),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ProvidersSettingsScreen)),
    );
    // The chat behind the settings page keeps this list open.
    final chat = container.listen(unifiedModelsProvider, (_, __) {});
    addTearDown(chat.close);
    await tester.pumpAndSettle();
    List<String> offered() => [
          for (final model in chat.read().value ?? const <UnifiedModel>[])
            if (model.providerId == 'ollama') model.name,
        ];
    expect(offered(), ['garden:latest']);

    ollama.names.add('rose:latest');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(offered(), ['garden:latest', 'rose:latest']);

    ollama.names.add('tulip:latest');
    await tester.tap(find.byTooltip('Refresh providers'));
    await tester.pumpAndSettle();
    expect(offered(), ['garden:latest', 'rose:latest', 'tulip:latest']);

    final delete = find.byTooltip('Delete model').first;
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(offered(), ['rose:latest', 'tulip:latest']);
  });

  testWidgets(
      'PrivacyNetworkScreen omits Ollama, ChatGPT, Local API and links to separate Network Audit Log',
      (tester) async {
    final storage = _InMemoryStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.lightTheme,
          home: const PrivacyNetworkScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Privacy & Network Centre'), findsOneWidget);
    expect(find.text('Strict Offline Mode'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Network Audit Log'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Network Audit Log'), findsOneWidget);

    // Moved to Providers / separate page:
    expect(find.text('Ollama destination'), findsNothing);
    expect(find.text('ChatGPT'), findsNothing);
    expect(find.text('OpenAI-compatible local API'), findsNothing);
  });

  testWidgets('NetworkAuditLogScreen renders standalone audit log page',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.lightTheme,
        home: const NetworkAuditLogScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Network Audit Log'), findsOneWidget);
  });
}
