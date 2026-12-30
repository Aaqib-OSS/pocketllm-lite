import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/design_system/design_system.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_persona.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/chat/domain/models/skill.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/audio_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/chat_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/composer_dictation.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/model_picker_chip.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/presentation/screens/code_session_screen.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/providers/model_manager_provider.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _StubBox<T> implements Box<T> {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MutableBoxListenable<T> extends ChangeNotifier
    implements ValueListenable<Box<T>> {
  final Box<T> _box = _StubBox<T>();

  @override
  Box<T> get value => _box;
}

class _MemoryStorage extends StorageService {
  final _MutableBoxListenable<ChatSession> _chats =
      _MutableBoxListenable<ChatSession>();
  final _MutableBoxListenable<ChatPersona> _personas =
      _MutableBoxListenable<ChatPersona>();
  final _MutableBoxListenable<dynamic> _settingsListenable =
      _MutableBoxListenable<dynamic>();
  final Map<String, dynamic> _settings = <String, dynamic>{};

  @override
  ValueListenable<Box<ChatSession>> get chatBoxListenable => _chats;

  @override
  ValueListenable<Box<ChatPersona>> get personaBoxListenable => _personas;

  @override
  Listenable settingsListenable(List<String> keys) => settingsBoxListenable;

  @override
  ValueListenable<Box<dynamic>> get settingsBoxListenable =>
      _settingsListenable;

  @override
  ValueListenable<Box<dynamic>> get starredMessagesListenable =>
      _settingsListenable;

  @override
  bool isMessageStarred(ChatMessage message) => false;

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      _settings.containsKey(key) ? _settings[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    _settings[key] = value;
  }

  @override
  List<Skill> getSkills() => const [];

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

class _TestDevicesNotifier extends CodeDevicesNotifier {
  _TestDevicesNotifier(this._initial);

  final CodeDevicesState _initial;

  @override
  CodeDevicesState build() => _initial;

  @override
  Future<void> refreshAll() async {}

  @override
  Future<void> refreshDevice(String deviceId) async {}
}

class _TestSessionsNotifier extends CodeSessionsNotifier {
  _TestSessionsNotifier(this._initial);

  final CodeSessionsState _initial;

  @override
  CodeSessionsState build() => _initial;

  @override
  void openSession(String sessionId) {}

  @override
  Future<void> reconnectActiveAgent(String sessionId) async {}

  @override
  Future<void> refreshAgentBackgroundTasks() async {}
}

class _TestModelManagerNotifier extends ModelManagerNotifier {
  @override
  ModelManagerState build() => const ModelManagerState(models: {});
}

class _TestChatNotifier extends ChatNotifier {
  @override
  ChatState build() => ChatState(
        messages: const [],
        isGenerating: false,
        selectedModel: 'gemini-2.5-pro',
        activePersonaId: 'general_assistant',
      );
}

class _FakeSttNotifier extends SttNotifier {
  void Function(String)? _onResult;
  int startCount = 0;
  int stopCount = 0;

  @override
  SttState build() => SttState(isAvailable: true);

  @override
  Future<void> startListening(void Function(String) onResult) async {
    startCount++;
    _onResult = onResult;
    state = state.copyWith(isListening: true, lastWords: '');
  }

  void emitWords(String words) {
    state = state.copyWith(lastWords: words);
    _onResult?.call(words);
  }

  @override
  Future<void> stopListening() async {
    stopCount++;
    _onResult = null;
    state = state.copyWith(isListening: false);
  }
}

void main() {
  Widget buildHarness({
    required CodeSession session,
    required _FakeSttNotifier sttNotifier,
    List<AgentModelOption> agentModels = const [],
    List<String> reasoningLevels = const [],
    AgentUsageSnapshot? activeUsage,
  }) {
    final storage = _MemoryStorage();
    return ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        codeDevicesProvider.overrideWith(
          () => _TestDevicesNotifier(
            const CodeDevicesState(
              devices: [
                BridgeDevice(
                  id: 'dev_1',
                  name: 'Termux · This phone',
                  backend: ShellBackendType.termux,
                  isConnected: true,
                  bridgeVersion: '1.3.0',
                ),
              ],
              activeDeviceId: 'dev_1',
            ),
          ),
        ),
        codeSessionsProvider.overrideWith(
          () => _TestSessionsNotifier(
            CodeSessionsState(
              sessions: [session],
              activeSessionId: session.id,
              activeAgentModels: agentModels,
              activeReasoningLevels: reasoningLevels,
              activeUsage: activeUsage,
            ),
          ),
        ),
        runningCodeTasksCountProvider.overrideWithValue(0),
        unifiedModelsProvider.overrideWith((ref) async => const []),
        modelManagerProvider.overrideWith(_TestModelManagerNotifier.new),
        chatProvider.overrideWith(_TestChatNotifier.new),
        sttProvider.overrideWith(() => sttNotifier),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CodeSessionScreen(sessionId: session.id),
      ),
    );
  }

  testWidgets(
    'composer shows permissions and reasoning, no device or usage pills; model stays in the app bar',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime(2026, 12, 16, 12, 0);
      final session = CodeSession(
        id: 'sess_cloud',
        title: 'Build feature',
        deviceId: 'dev_1',
        terminalSessionId: 'term_1',
        engine: CodeEngineKind.agy,
        model: 'gemini-2.5-pro',
        permissionMode: CodePermissionMode.manual,
        reasoningLevel: 'medium',
        createdAt: now,
        updatedAt: now,
        messages: [
          ChatMessage(role: 'user', content: 'Hi', timestamp: now),
        ],
      );
      final stt = _FakeSttNotifier();

      await tester.pumpWidget(
        buildHarness(
          session: session,
          sttNotifier: stt,
          agentModels: const [
            AgentModelOption(
              id: 'gemini-2.5-pro',
              name: 'Gemini 2.5 Pro',
              providerId: 'google',
              providerLabel: 'Google',
              engine: CodeEngineKind.agy,
              reasoningLevels: ['low', 'medium', 'high'],
            ),
          ],
          reasoningLevels: const ['low', 'medium', 'high'],
          activeUsage: const AgentUsageSnapshot(
            usedTokens: 12400,
            contextWindow: 128000,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Model picker remains in the app bar.
      expect(find.byType(ModelPickerChip), findsOneWidget);

      // None of the old clutter pills or usage readout sit above/inside the composer.
      expect(find.text('Termux · This phone'), findsNothing);
      expect(find.text('Shell'), findsNothing);
      expect(find.text('12.4k / 128k'), findsNothing);
      expect(find.text('· Cloud'), findsNothing);

      // Permissions and reasoning sit in the composer and open their sheets.
      expect(find.byTooltip('Permissions'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
      // The folder is fixed once the conversation has started.
      expect(find.byType(ComposerTrayButton), findsNothing);

      // Switch device remains in the three-dot overflow menu.
      await tester.tap(find.byTooltip('Session options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Switch device'), findsOneWidget);
      expect(find.text('Open terminals'), findsNothing);
    },
  );

  testWidgets(
    '+ menu starts with Provider (name, logo, Cloud label), then Camera/Photos/Terminals',
    (tester) async {
      tester.view.physicalSize = const Size(520, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime(2026, 12, 16, 12, 0);
      final session = CodeSession(
        id: 'sess_cloud',
        title: 'Build feature',
        deviceId: 'dev_1',
        terminalSessionId: 'term_1',
        engine: CodeEngineKind.agy,
        model: 'gemini-2.5-pro',
        permissionMode: CodePermissionMode.manual,
        reasoningLevel: 'high',
        createdAt: now,
        updatedAt: now,
        messages: [
          ChatMessage(role: 'user', content: 'Hi', timestamp: now),
        ],
      );
      final stt = _FakeSttNotifier();

      await tester.pumpWidget(
        buildHarness(
          session: session,
          sttNotifier: stt,
          agentModels: const [
            AgentModelOption(
              id: 'gemini-2.5-pro',
              name: 'Gemini 2.5 Pro',
              providerId: 'google',
              providerLabel: 'Google',
              engine: CodeEngineKind.agy,
              reasoningLevels: ['low', 'medium', 'high'],
            ),
          ],
          reasoningLevels: const ['low', 'medium', 'high'],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byTooltip('More actions'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Provider'), findsOneWidget);
      expect(find.text('Permissions'), findsNothing);
      expect(find.text('Reasoning'), findsNothing);
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('Photos'), findsOneWidget);
      expect(find.text('Terminals'), findsOneWidget);

      // Provider row shows name, cloud label, and untinted logo.
      expect(find.text('Antigravity'), findsOneWidget);
      expect(find.text('· Cloud'), findsOneWidget);
      expect(find.byType(Image), findsWidgets);

      final providerTop = tester.getTopLeft(find.text('Provider')).dy;
      final cameraTop = tester.getTopLeft(find.text('Camera')).dy;

      expect(providerTop, lessThan(cameraTop));

      // Tapping Provider opens the existing Coding engine picker sheet.
      await tester.tap(find.text('Provider'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Coding engine'), findsOneWidget);
    },
  );

  testWidgets(
    'a local session has permissions but no reasoning and no folder',
    (tester) async {
      final now = DateTime(2026, 12, 16, 12, 0);
      final session = CodeSession(
        id: 'sess_local',
        title: 'Local session',
        deviceId: 'dev_1',
        terminalSessionId: 'term_1',
        engine: CodeEngineKind.local,
        model: 'local-model',
        permissionMode: CodePermissionMode.manual,
        createdAt: now,
        updatedAt: now,
      );
      final stt = _FakeSttNotifier();

      await tester.pumpWidget(
        buildHarness(session: session, sttNotifier: stt),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byTooltip('More actions'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Provider'), findsOneWidget);
      expect(find.text('Local'), findsOneWidget);
      expect(find.text('· Cloud'), findsNothing);
      expect(find.text('Terminals'), findsOneWidget);
      expect(find.byTooltip('Permissions'), findsOneWidget);
      expect(find.byTooltip('Reasoning'), findsNothing);
      expect(find.byType(ComposerTrayButton), findsNothing);
    },
  );

  testWidgets('a cloud agent offers its folder before the first message',
      (tester) async {
    final now = DateTime(2026, 12, 28);
    await tester.pumpWidget(
      buildHarness(
        session: CodeSession(
          id: 'sess_new',
          title: 'New',
          deviceId: 'dev_1',
          terminalSessionId: 'term_1',
          engine: CodeEngineKind.agy,
          model: 'gemini-2.5-pro',
          permissionMode: CodePermissionMode.bypassAll,
          createdAt: now,
          updatedAt: now,
        ),
        sttNotifier: _FakeSttNotifier(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Bypass all'), findsOneWidget);
    await tester.tap(find.text('Work in a folder'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField).last, '~/shop');
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('shop'), findsOneWidget);
  });

  testWidgets(
    'CodeSessionScreen reuses ComposerVoiceButton for speech-to-text into the code input',
    (tester) async {
      final now = DateTime(2026, 12, 16, 12, 0);
      final session = CodeSession(
        id: 'sess_voice',
        title: 'Voice test',
        deviceId: 'dev_1',
        terminalSessionId: 'term_1',
        engine: CodeEngineKind.local,
        model: 'local-model',
        createdAt: now,
        updatedAt: now,
      );
      final stt = _FakeSttNotifier();

      await tester.pumpWidget(
        buildHarness(session: session, sttNotifier: stt),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ComposerVoiceButton), findsOneWidget);
      // The mic sits next to Send, and there is no Enhance pill.
      expect(find.text('Enhance'), findsNothing);
      final mic = tester.getRect(find.byType(ComposerVoiceButton));
      final send = tester.getRect(find.byTooltip('Send'));
      expect(send.left - mic.right, inInclusiveRange(0, 12));

      // Pre-populate text to verify space-separated insertion at cursor.
      await tester.enterText(find.byType(TextField), 'Fix');
      await tester.pump();

      await tester.tap(find.byTooltip('Voice Input'));
      await tester.pump();
      expect(stt.startCount, 1);

      stt.emitWords('the layout bug');
      await tester.pump();

      // Stop listening and let the dictation dune settle back to the TextField.
      await tester.tap(find.byTooltip('Listening...'));
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(stt.stopCount, 1);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller?.text, 'Fix the layout bug');
    },
  );
}
