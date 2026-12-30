import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/core/widgets/ascii_art_engine/ascii_art_engine.dart';
import 'package:pocketllm_lite/design_system/design_system.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_persona.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/chat/domain/models/skill.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/audio_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/chat_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/active_persona_orb.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/model_picker_chip.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/presentation/screens/code_home_screen.dart';
import 'package:pocketllm_lite/features/code/presentation/screens/code_session_screen.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';
import 'package:pocketllm_lite/features/settings/presentation/providers/appearance_provider.dart';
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

  void notify() => notifyListeners();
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
    _settingsListenable.notify();
  }

  @override
  List<ChatSession> getChatSessions() => const [];

  @override
  List<String> getPinnedChatIds() => const [];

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

class _TestAppearanceNotifier extends AppearanceNotifier {
  _TestAppearanceNotifier(this._initial);

  final AppearanceState _initial;

  @override
  AppearanceState build() => _initial;
}

class _TestModelManagerNotifier extends ModelManagerNotifier {
  _TestModelManagerNotifier(this._initial);

  final ModelManagerState _initial;

  @override
  ModelManagerState build() => _initial;
}

class _TestChatNotifier extends ChatNotifier {
  _TestChatNotifier(this._initial);

  final ChatState _initial;

  @override
  ChatState build() => _initial;
}

class _TestSttNotifier extends SttNotifier {
  @override
  SttState build() => SttState();
}

void main() {
  testWidgets(
    'LiquidGlassDetachedAppBar bareTitle + ungrouped actions matches chat header geometry without altering defaults',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            appBar: LiquidGlassDetachedAppBar(
              title: 'Code',
              centerTitle: false,
              bareTitle: true,
              groupActions: false,
              actionSpacing: 6,
              leading: IconButton(
                tooltip: 'Sidebar',
                onPressed: () {},
                icon: const Icon(LucideIcons.alignLeft, size: 19),
              ),
              actions: [
                IconButton(
                  tooltip: 'Search sessions',
                  onPressed: () {},
                  icon: const Icon(LucideIcons.search, size: 19),
                ),
                IconButton(
                  tooltip: 'More',
                  onPressed: () {},
                  icon: const Icon(LucideIcons.ellipsis, size: 19),
                ),
              ],
            ),
            body: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final appBarFinder = find.byType(LiquidGlassDetachedAppBar);
      final panels = tester
          .widgetList<GlassPanel>(
            find.descendant(
              of: appBarFinder,
              matching: find.byType(GlassPanel),
            ),
          )
          .toList();
      // 1 leading + 2 separate trailing tiles; no title capsule and no grouped capsule.
      expect(panels, hasLength(3));
      for (final panel in panels) {
        expect(panel.radius, 14);
      }

      final leadingRect = tester.getRect(find.byTooltip('Sidebar'));
      final titleRect = tester.getRect(find.text('Code'));
      final searchRect = tester.getRect(find.byTooltip('Search sessions'));
      final moreRect = tester.getRect(find.byTooltip('More'));

      expect(leadingRect.size, const Size(42, 42));
      expect(searchRect.size, const Size(42, 42));
      expect(moreRect.size, const Size(42, 42));
      expect(leadingRect.left, closeTo(14.0, 0.5));
      expect(390.0 - moreRect.right, closeTo(14.0, 0.5));
      expect(moreRect.left - searchRect.right, closeTo(6.0, 0.5));
      expect(titleRect.left - leadingRect.right, closeTo(8.0, 0.5));
    },
  );

  testWidgets(
    'CodeHomeScreen header uses separate square glass tiles, bare left-aligned title, horizontal ellipsis, badge, and working search',
    (tester) async {
      final storage = _MemoryStorage();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime(2026, 12, 14, 10, 0);
      final sessions = [
        CodeSession(
          id: 'sess_alpha',
          title: 'Alpha parser refactor',
          terminalSessionId: 'term_alpha',
          model: 'gemma-4-E2B',
          createdAt: now,
          updatedAt: now,
        ),
        CodeSession(
          id: 'sess_beta',
          title: 'Beta shader fix',
          terminalSessionId: 'term_beta',
          model: 'gemma-4-E2B',
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final router = GoRouter(
        initialLocation: '/code',
        routes: [
          GoRoute(path: '/code', builder: (_, __) => const CodeHomeScreen()),
          GoRoute(
            path: '/code/docs',
            builder: (_, __) => const Scaffold(body: Text('Docs route')),
          ),
          GoRoute(
            path: '/settings',
            builder: (_, __) => const Scaffold(body: Text('Settings route')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            codeDevicesProvider.overrideWith(
              () => _TestDevicesNotifier(
                const CodeDevicesState(
                  devices: [
                    BridgeDevice(
                      id: 'dev_1',
                      name: 'Termux',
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
              () =>
                  _TestSessionsNotifier(CodeSessionsState(sessions: sessions)),
            ),
            runningCodeTasksCountProvider.overrideWithValue(2),
            chatProvider.overrideWith(
              () => _TestChatNotifier(
                ChatState(
                  messages: const [],
                  isGenerating: false,
                  selectedModel: 'gemma-4-E2B',
                  activePersonaId: 'general_assistant',
                ),
              ),
            ),
            unifiedModelsProvider.overrideWith((ref) async => const []),
            modelManagerProvider.overrideWith(
              () => _TestModelManagerNotifier(
                const ModelManagerState(models: {}),
              ),
            ),
            appearanceProvider.overrideWith(
              () => _TestAppearanceNotifier(
                AppearanceState(
                  userMsgColor: 0,
                  aiMsgColor: 0,
                  bubbleRadius: 18,
                  fontSize: 15,
                  asciiAnimations: false,
                ),
              ),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      final appBarFinder = find.byType(LiquidGlassDetachedAppBar);
      expect(appBarFinder, findsOneWidget);

      final appBar = tester.widget<LiquidGlassDetachedAppBar>(appBarFinder);
      expect(appBar.bareTitle, isTrue);
      expect(appBar.groupActions, isFalse);
      expect(appBar.centerTitle, isFalse);
      expect(appBar.actionSpacing, 6);

      // 4 separate glass tiles (Sidebar, Search, Tasks, More) — no title capsule,
      // no grouped action capsule.
      final barPanelsFinder = find.descendant(
        of: appBarFinder,
        matching: find.byType(GlassPanel),
      );
      expect(barPanelsFinder, findsNWidgets(4));
      for (final panel in tester.widgetList<GlassPanel>(barPanelsFinder)) {
        expect(panel.radius, 14);
      }

      // Horizontal ellipsis overflow (no vertical more_vert_rounded).
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.byIcon(LucideIcons.ellipsis),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.byIcon(Icons.more_vert_rounded),
        ),
        findsNothing,
      );

      // Running tasks spinner + count badge present in the header.
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: appBarFinder, matching: find.text('2')),
        findsOneWidget,
      );

      // Title sits bare and left-aligned right after the leading tile.
      final leadingRect = tester.getRect(find.byTooltip('Sidebar'));
      final titleRect = tester.getRect(
        find.descendant(of: appBarFinder, matching: find.text('Code')),
      );
      final searchRect = tester.getRect(find.byTooltip('Search sessions'));
      final tasksRect = tester.getRect(find.byTooltip('Background tasks'));
      final moreRect = tester.getRect(find.byTooltip('More'));

      expect(titleRect.left - leadingRect.right, closeTo(8.0, 1.0));
      expect(tasksRect.left - searchRect.right, closeTo(6.0, 0.5));
      expect(moreRect.left - tasksRect.right, closeTo(6.0, 0.5));

      // Search action opens search bar, filters sessions, and closes cleanly.
      expect(find.text('Alpha parser refactor'), findsOneWidget);
      expect(find.text('Beta shader fix'), findsOneWidget);

      await tester.tap(find.byTooltip('Search sessions'));
      await tester.pump();
      expect(find.byTooltip('Close search'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'beta');
      await tester.pump();
      expect(find.text('Alpha parser refactor'), findsNothing);
      expect(find.text('Beta shader fix'), findsOneWidget);

      await tester.tap(find.byTooltip('Close search'));
      await tester.pump();
      expect(find.byTooltip('Search sessions'), findsOneWidget);
      expect(find.text('Alpha parser refactor'), findsOneWidget);
      expect(find.text('Beta shader fix'), findsOneWidget);

      // More menu action opens glass menu with expected entries.
      await tester.tap(find.byTooltip('More'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.text('Background tasks'), findsOneWidget);
      expect(find.text('Terminals'), findsOneWidget);
      expect(find.text('Refresh devices'), findsOneWidget);
      expect(find.text('Code Mode Guide'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);

      // Dismiss menu and tap Background tasks tile.
      await tester.tapAt(const Offset(10, 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));

      await tester.tap(find.byTooltip('Background tasks'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.text('Background tasks'), findsOneWidget);

      // Dismiss sheet and verify Sidebar action is tappable without error.
      await tester.tapAt(const Offset(10, 40));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));

      await tester.tap(find.byTooltip('Sidebar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CodeSessionScreen header matches chat layout with bare orb + two-line title, separate square tiles, horizontal ellipsis, and under-header fade',
    (tester) async {
      final storage = _MemoryStorage();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime(2026, 12, 14, 10, 0);
      final session = CodeSession(
        id: 'sess_1',
        title: 'Create squares.sh script',
        terminalSessionId: 'term_1',
        model: 'gemma-4-E2B',
        createdAt: now,
        updatedAt: now,
        messages: [
          ChatMessage(
            role: 'user',
            content: 'Create squares.sh',
            timestamp: now,
          ),
        ],
      );

      final models = [
        UnifiedModel(
          id: 'gemma-4-E2B',
          name: 'gemma-4-E2B-it.litertlm',
          isLocal: true,
          size: 1024 * 1024 * 800,
          backend: 'litert',
          providerId: 'local',
          providerLabel: 'On this device',
          engine: 'local',
          leavesDevice: false,
        ),
      ];

      var navigatedBackToCode = false;
      final router = GoRouter(
        initialLocation: '/code/session/sess_1',
        routes: [
          GoRoute(
            path: '/code',
            builder: (_, __) {
              navigatedBackToCode = true;
              return const Scaffold(body: Text('Code Home'));
            },
          ),
          GoRoute(
            path: '/code/session/:id',
            builder: (_, state) =>
                CodeSessionScreen(sessionId: state.pathParameters['id']!),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            codeDevicesProvider.overrideWith(
              () => _TestDevicesNotifier(
                const CodeDevicesState(
                  devices: [
                    BridgeDevice(
                      id: 'dev_1',
                      name: 'Termux',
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
                ),
              ),
            ),
            runningCodeTasksCountProvider.overrideWithValue(3),
            unifiedModelsProvider.overrideWith((ref) async => models),
            modelManagerProvider.overrideWith(
              () => _TestModelManagerNotifier(
                const ModelManagerState(
                  models: {},
                  activeLoadedId: 'gemma-4-E2B',
                ),
              ),
            ),
            chatProvider.overrideWith(
              () => _TestChatNotifier(
                ChatState(
                  messages: const [],
                  isGenerating: false,
                  selectedModel: 'gemma-4-E2B',
                  activePersonaId: 'general_assistant',
                ),
              ),
            ),
            sttProvider.overrideWith(_TestSttNotifier.new),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      final appBarFinder = find.byType(LiquidGlassDetachedAppBar);
      expect(appBarFinder, findsOneWidget);

      final appBar = tester.widget<LiquidGlassDetachedAppBar>(appBarFinder);
      expect(appBar.bareTitle, isTrue);
      expect(appBar.groupActions, isFalse);
      expect(appBar.centerTitle, isFalse);
      expect(appBar.expandTitle, isTrue);
      expect(appBar.actionSpacing, 6);

      // 3 separate square glass tiles (Back, Tasks, Session options) — no title
      // capsule and no grouped action capsule.
      final barPanelsFinder = find.descendant(
        of: appBarFinder,
        matching: find.byType(GlassPanel),
      );
      expect(barPanelsFinder, findsNWidgets(3));
      for (final panel in tester.widgetList<GlassPanel>(barPanelsFinder)) {
        expect(panel.radius, 14);
      }

      // Orb (32dp) sits first, followed by two-line title + model via ModelPickerChip.
      final orbFinder = find.descendant(
        of: appBarFinder,
        matching: find.byType(ActivePersonaOrb),
      );
      expect(orbFinder, findsOneWidget);
      expect(tester.widget<ActivePersonaOrb>(orbFinder).size, 32);

      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.byType(ModelPickerChip),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.text('Create squares.sh script'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.text('gemma-4-E2B-it.litertlm'),
        ),
        findsOneWidget,
      );

      // Horizontal ellipsis overflow (no vertical more_vert_rounded).
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.byIcon(LucideIcons.ellipsis),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.byIcon(Icons.more_vert_rounded),
        ),
        findsNothing,
      );

      // Running tasks indicator + badge present.
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: appBarFinder, matching: find.text('3')),
        findsOneWidget,
      );

      // Geometry: Back tile, 8dp gap, Orb, 8dp gap, Title; trailing tiles 6dp apart.
      final backRect = tester.getRect(find.byTooltip('Back to Code'));
      final orbRect = tester.getRect(orbFinder);
      final tasksRect = tester.getRect(find.byTooltip('Background tasks'));
      final moreRect = tester.getRect(find.byTooltip('Session options'));
      expect(orbRect.left - backRect.right, closeTo(8.0, 1.0));
      expect(moreRect.left - tasksRect.right, closeTo(6.0, 0.5));

      // Under-header EdgeFade stays mounted for message list.
      expect(find.byType(EdgeFade), findsOneWidget);

      // Overflow menu opens cleanly.
      await tester.tap(find.byTooltip('Session options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.text('Context'), findsOneWidget);
      expect(find.text('Background tasks'), findsOneWidget);
      expect(find.text('Open terminals'), findsNothing);
      expect(find.text('Switch device'), findsOneWidget);
      expect(find.text('Code Mode Guide'), findsOneWidget);
      expect(find.text('App settings'), findsOneWidget);

      // Dismiss menu and tap Background tasks tile.
      await tester.tapAt(const Offset(10, 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));

      await tester.tap(find.byTooltip('Background tasks'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.text('Background tasks'), findsOneWidget);

      // Dismiss sheet and tap Back button.
      await tester.tapAt(const Offset(10, 40));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));

      await tester.tap(find.byTooltip('Back to Code'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(navigatedBackToCode, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CodeHomeScreen keeps puppy animation and header keys intact on empty state',
    (tester) async {
      final storage = _MemoryStorage();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            codeDevicesProvider.overrideWith(
              () => _TestDevicesNotifier(
                const CodeDevicesState(
                  devices: [
                    BridgeDevice(
                      id: 'dev_1',
                      name: 'Termux',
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
              () => _TestSessionsNotifier(const CodeSessionsState()),
            ),
            runningCodeTasksCountProvider.overrideWithValue(0),
            chatProvider.overrideWith(
              () => _TestChatNotifier(
                ChatState(
                  messages: const [],
                  isGenerating: false,
                  selectedModel: 'gemma-4-E2B',
                  activePersonaId: 'general_assistant',
                ),
              ),
            ),
            unifiedModelsProvider.overrideWith((ref) async => const []),
            modelManagerProvider.overrideWith(
              () => _TestModelManagerNotifier(
                const ModelManagerState(models: {}),
              ),
            ),
            appearanceProvider.overrideWith(
              () => _TestAppearanceNotifier(
                AppearanceState(
                  userMsgColor: 0,
                  aiMsgColor: 0,
                  bubbleRadius: 18,
                  fontSize: 15,
                  asciiAnimations: true,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const CodeHomeScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byType(InteractivePuppyCanvas), findsOneWidget);
      // The title moves letter by letter but is read as one word.
      expect(find.bySemanticsLabel('Code'), findsOneWidget);
      expect(find.bySemanticsLabel('C'), findsNothing);
      expect(find.bySemanticsLabel('No code sessions yet'), findsOneWidget);
      expect(find.bySemanticsLabel('sessions'), findsNothing);
      final appBarFinder = find.byType(LiquidGlassDetachedAppBar);
      expect(
        find.descendant(of: appBarFinder, matching: find.byType(GlassPanel)),
        findsNWidgets(4),
      );
      // Tap Search to enter search mode (puppy hides cleanly, search opens).
      await tester.tap(find.byTooltip('Search sessions'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(InteractivePuppyCanvas), findsNothing);
      expect(find.byTooltip('Close search'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CodeHomeScreen Devices row opens anchored popover with paired devices and Add device',
    (tester) async {
      final storage = _MemoryStorage();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            codeDevicesProvider.overrideWith(
              () => _TestDevicesNotifier(
                const CodeDevicesState(
                  devices: [
                    BridgeDevice(
                      id: 'dev_1',
                      name: 'Termux',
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
              () => _TestSessionsNotifier(const CodeSessionsState()),
            ),
            runningCodeTasksCountProvider.overrideWithValue(0),
            chatProvider.overrideWith(
              () => _TestChatNotifier(
                ChatState(
                  messages: const [],
                  isGenerating: false,
                  selectedModel: 'gemma-4-E2B',
                  activePersonaId: 'general_assistant',
                ),
              ),
            ),
            unifiedModelsProvider.overrideWith((ref) async => const []),
            modelManagerProvider.overrideWith(
              () => _TestModelManagerNotifier(
                const ModelManagerState(models: {}),
              ),
            ),
            appearanceProvider.overrideWith(
              () => _TestAppearanceNotifier(
                AppearanceState(
                  userMsgColor: 0,
                  aiMsgColor: 0,
                  bubbleRadius: 18,
                  fontSize: 15,
                  asciiAnimations: false,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const CodeHomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Devices'), findsOneWidget);
      expect(find.text('Termux'), findsOneWidget);
      expect(find.byIcon(LucideIcons.chevronsUpDown), findsOneWidget);

      await tester.tap(find.text('Termux'));
      await tester.pumpAndSettle();

      expect(find.text('Add device'), findsOneWidget);
      expect(find.byIcon(LucideIcons.check), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
