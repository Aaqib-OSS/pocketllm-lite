import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/features/chat/domain/models/ollama_model.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/model_setup_sheet.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/providers/model_manager_provider.dart';
import 'package:pocketllm_lite/services/chatgpt_auth_service.dart';
import 'package:pocketllm_lite/services/error_log_service.dart';
import 'package:pocketllm_lite/services/ollama_service.dart';
import 'package:pocketllm_lite/services/remote_provider_registry.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

const _server = 'http://192.168.1.20:11434';

class _InMemoryStorage extends StorageService {
  final Map<String, dynamic> _settings = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      _settings[key] ?? defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async =>
      _settings[key] = value;
}

/// Only [_server] answers, like a phone without Ollama of its own.
class _OllamaOnTheNetwork extends OllamaService {
  _OllamaOnTheNetwork(OllamaService real)
      : super(savedBaseUrl: () => real.baseUrl);

  @override
  Future<bool> checkConnection() async => baseUrl == _server;

  @override
  Future<List<OllamaModel>> listModels() async => [
        OllamaModel(
          name: 'garden:latest',
          modifiedAt: '',
          size: 1,
          digest: 'a',
        ),
      ];
}

class _NoRemoteProviders extends RemoteProviderRegistry {
  @override
  Future<List<RemoteProviderConfig>> load() async => const [];
}

class _NoLocalModels extends ModelManagerNotifier {
  @override
  ModelManagerState build() => const ModelManagerState(models: {});
}

class _NoDevices extends CodeDevicesNotifier {
  @override
  CodeDevicesState build() => const CodeDevicesState();
}

void main() {
  testWidgets('Save & Connect offers the models of the new server at once',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final storage = _InMemoryStorage();
    // The app's own provider decides which address is used.
    final app = ProviderContainer(
      overrides: [storageServiceProvider.overrideWithValue(storage)],
    );
    addTearDown(app.dispose);
    final ollama = _OllamaOnTheNetwork(app.read(ollamaServiceProvider));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          ollamaServiceProvider.overrideWithValue(ollama),
          errorLogServiceProvider.overrideWithValue(ErrorLogService()),
          remoteProviderRegistryProvider.overrideWithValue(
            _NoRemoteProviders(),
          ),
          modelManagerProvider.overrideWith(_NoLocalModels.new),
          codeDevicesProvider.overrideWith(_NoDevices.new),
          chatGptAccountProvider.overrideWith(
            (_) async => const ChatGptAccountState(signedIn: false),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showModelSetupSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.text('open')),
    );
    final chat = container.listen(unifiedModelsProvider, (_, __) {});
    addTearDown(chat.close);
    await tester.pumpAndSettle();
    expect(chat.read().value, isEmpty);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Connect Local Ollama'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), _server);
    await tester.tap(find.text('Save & Connect'));
    await tester.pumpAndSettle();

    expect(storage.getSetting(AppConstants.ollamaBaseUrlKey), _server);
    expect([for (final m in chat.read().value!) m.name], ['garden:latest']);
  });
}
