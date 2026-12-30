import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/core/widgets/chat_bottom_scroll_controller.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_persona.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/chat/domain/models/skill.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/audio_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/chat_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/connection_status_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/chat_body.dart';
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

class _TestConnectionNotifier extends ConnectionCheckerNotifier {
  @override
  Future<bool> build() async => true;
}

class _OfflineConnectionNotifier extends ConnectionCheckerNotifier {
  @override
  Future<bool> build() async => false;
}

class _TestChatNotifier extends ChatNotifier {
  _TestChatNotifier(this._initial);

  final ChatState _initial;

  @override
  ChatState build() => _initial;

  void switchSession(String id, List<ChatMessage> messages) {
    state = state.copyWith(
      currentSessionId: id,
      messages: messages,
      isGenerating: false,
      streamingContent: '',
    );
  }

  void setStreaming(String content) {
    state = state.copyWith(
      isGenerating: true,
      streamingContent: content,
    );
  }
}

class _TestDevicesNotifier extends CodeDevicesNotifier {
  @override
  CodeDevicesState build() => const CodeDevicesState();

  @override
  Future<void> refreshAll() async {}

  @override
  Future<void> refreshDevice(String deviceId) async {}
}

class _TestCodeSessionsNotifier extends CodeSessionsNotifier {
  _TestCodeSessionsNotifier(this._initial);

  final CodeSessionsState _initial;

  @override
  CodeSessionsState build() => _initial;

  @override
  void openSession(String sessionId) {}

  @override
  Future<void> reconnectActiveAgent(String sessionId) async {}

  @override
  Future<void> refreshAgentBackgroundTasks() async {}

  void setStreaming(String content) {
    state = state.copyWith(
      isGenerating: true,
      streamingContent: content,
    );
  }
}

class _TestModelManagerNotifier extends ModelManagerNotifier {
  @override
  ModelManagerState build() => const ModelManagerState(models: {});
}

class _TestSttNotifier extends SttNotifier {
  @override
  SttState build() => SttState();
}

List<ChatMessage> _buildMessages(String prefix, int count) {
  final base = DateTime(2026, 12, 16, 10, 0);
  return List.generate(count, (i) {
    final isUser = i.isEven;
    // Variable heights: early items short, later items tall.
    final body = i < 5
        ? '$prefix #$i'
        : '$prefix #$i\n${List.filled(isUser ? 4 : 8, 'Paragraph line for item $i.').join('\n')}';
    return ChatMessage(
      role: isUser ? 'user' : 'assistant',
      content: body,
      timestamp: base.add(Duration(seconds: i * 10)),
    );
  });
}

void main() {
  testWidgets(
    'ChatBottomScrollController converges variable-height list to bottom on open, handles session switch, and never yanks back down after user scrolls up',
    (tester) async {
      final controller = ChatBottomScrollController();
      addTearDown(controller.dispose);

      var sessionKey = 'session_a';
      var itemPrefix = 'A';
      var lastItemHeight = 240.0;
      late StateSetter setHostState;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                controller.syncSession(sessionKey, hasContent: true);
                return NotificationListener<ScrollNotification>(
                  onNotification: controller.handleScrollNotification,
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: controller.handleScrollMetricsNotification,
                    child: ListView.builder(
                      controller: controller.scrollController,
                      itemCount: 40,
                      itemBuilder: (context, index) {
                        // Early items are tiny (44px); later items are tall (240px+)
                        // so initial SliverList maxScrollExtent estimate is far too small.
                        final height = index < 6
                            ? 44.0
                            : (index == 39 ? lastItemHeight : 240.0);
                        return SizedBox(
                          height: height,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text('$itemPrefix item $index'),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.isSettling, isFalse);
      expect(find.text('A item 39'), findsOneWidget);
      final posA = controller.scrollController.position;
      expect(posA.maxScrollExtent - posA.pixels, lessThanOrEqualTo(1.0));

      // Async content expansion while pinned keeps bottom visible.
      setHostState(() => lastItemHeight = 520.0);
      await tester.pumpAndSettle();
      expect(posA.maxScrollExtent - posA.pixels, lessThanOrEqualTo(1.0));

      // User scrolls up -> controller unsticks and does not yank back down.
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(controller.stickToBottom, isFalse);
      final scrolledUpPixels = posA.pixels;
      expect(posA.maxScrollExtent - scrolledUpPixels, greaterThan(200));

      // Streaming / async growth while scrolled up must NOT yank user back down.
      setHostState(() => lastItemHeight = 800.0);
      controller.follow();
      await tester.pumpAndSettle();
      expect(posA.pixels, closeTo(scrolledUpPixels, 2.0));

      // Switching to another saved session lands immediately at its last item.
      setHostState(() {
        sessionKey = 'session_b';
        itemPrefix = 'B';
        lastItemHeight = 240.0;
      });
      await tester.pumpAndSettle();

      expect(find.text('B item 39'), findsOneWidget);
      expect(posA.maxScrollExtent - posA.pixels, lessThanOrEqualTo(1.0));
    },
  );

  testWidgets('a saved chat stays readable without its model', (tester) async {
    final notifier = _TestChatNotifier(
      ChatState(
        currentSessionId: 'chat_a',
        messages: _buildMessages('ChatA', 2),
        isGenerating: false,
        selectedModel: 'model-that-is-gone',
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(_MemoryStorage()),
          autoConnectionStatusProvider
              .overrideWith(_OfflineConnectionNotifier.new),
          chatProvider.overrideWith(() => notifier),
          modelManagerProvider.overrideWith(_TestModelManagerNotifier.new),
          unifiedModelsProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ChatBody()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('ChatA #1'), findsOneWidget);
    expect(find.textContaining('No model'), findsNothing);
  });

  testWidgets(
    'ChatBody opens existing long chat on last message, switches sessions to bottom, and does not yank when scrolled up during streaming',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final storage = _MemoryStorage();
      final messagesA = _buildMessages('ChatA', 30);
      final messagesB = _buildMessages('ChatB', 30);
      final chatNotifier = _TestChatNotifier(
        ChatState(
          currentSessionId: 'chat_a',
          messages: messagesA,
          isGenerating: false,
          selectedModel: 'test-model',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            autoConnectionStatusProvider.overrideWith(
              _TestConnectionNotifier.new,
            ),
            chatProvider.overrideWith(() => chatNotifier),
            modelManagerProvider.overrideWith(_TestModelManagerNotifier.new),
            unifiedModelsProvider.overrideWith((ref) async => const []),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: ChatBody()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Last message of ChatA is visible; first message is scrolled off top.
      expect(find.textContaining('ChatA #29'), findsOneWidget);
      expect(find.text('ChatA #0'), findsNothing);

      // Scroll up manually and simulate streaming tokens -> must stay scrolled up.
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();
      final list = tester.widget<ListView>(find.byType(ListView));
      final scrollPos = list.controller!.position;
      final pixelsBeforeStream = scrollPos.pixels;
      expect(scrollPos.maxScrollExtent - pixelsBeforeStream, greaterThan(200));

      chatNotifier.setStreaming('Streaming line 1\nStreaming line 2\n' * 8);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(scrollPos.pixels, closeTo(pixelsBeforeStream, 2.0));

      // Switching to saved ChatB lands on ChatB's last message.
      chatNotifier.switchSession('chat_b', messagesB);
      await tester.pumpAndSettle();
      expect(find.textContaining('ChatB #29'), findsOneWidget);
      expect(find.text('ChatB #0'), findsNothing);
    },
  );

  testWidgets(
    'CodeSessionScreen opens saved long session on last message and does not yank when scrolled up during streaming',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final storage = _MemoryStorage();
      final now = DateTime(2026, 12, 16, 10, 0);
      final sessionA = CodeSession(
        id: 'code_a',
        title: 'Long Code Session A',
        terminalSessionId: 'term_1',
        model: 'test-model',
        createdAt: now,
        updatedAt: now,
        messages: _buildMessages('CodeA', 30),
      );
      final sessionB = CodeSession(
        id: 'code_b',
        title: 'Long Code Session B',
        terminalSessionId: 'term_2',
        model: 'test-model',
        createdAt: now,
        updatedAt: now,
        messages: _buildMessages('CodeB', 30),
      );
      final codeNotifier = _TestCodeSessionsNotifier(
        CodeSessionsState(
          sessions: [sessionA, sessionB],
          activeSessionId: sessionA.id,
        ),
      );
      final chatNotifier = _TestChatNotifier(
        ChatState(
          messages: const [],
          isGenerating: false,
          selectedModel: 'test-model',
        ),
      );

      var activeId = 'code_a';
      late StateSetter setHostState;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            codeDevicesProvider.overrideWith(_TestDevicesNotifier.new),
            codeSessionsProvider.overrideWith(() => codeNotifier),
            runningCodeTasksCountProvider.overrideWithValue(0),
            unifiedModelsProvider.overrideWith((ref) async => const []),
            modelManagerProvider.overrideWith(_TestModelManagerNotifier.new),
            chatProvider.overrideWith(() => chatNotifier),
            sttProvider.overrideWith(_TestSttNotifier.new),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return CodeSessionScreen(sessionId: activeId);
              },
            ),
          ),
        ),
      );
      // Pump frames for initial bottom-scroll convergence (ActivePersonaOrb
      // animates continuously so pumpAndSettle is not used here).
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }

      // Lands on last message of CodeA.
      expect(find.textContaining('CodeA #29'), findsOneWidget);
      expect(find.text('CodeA #0'), findsNothing);

      // Scroll up manually and stream -> must not yank back down.
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      final list = tester.widget<ListView>(find.byType(ListView));
      final scrollPos = list.controller!.position;
      final pixelsBeforeStream = scrollPos.pixels;
      expect(scrollPos.maxScrollExtent - pixelsBeforeStream, greaterThan(200));

      codeNotifier.setStreaming('Streaming code output\n' * 15);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(scrollPos.pixels, closeTo(pixelsBeforeStream, 2.0));

      // Switch to saved session B -> lands on last message of CodeB.
      setHostState(() => activeId = 'code_b');
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.textContaining('CodeB #29'), findsOneWidget);
      expect(find.text('CodeB #0'), findsNothing);
    },
  );
}
