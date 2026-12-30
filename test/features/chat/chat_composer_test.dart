import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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
import 'package:pocketllm_lite/features/chat/presentation/providers/connection_status_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/chat_body.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/chat_input.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/connector_picker_sheet.dart';
import 'package:pocketllm_lite/features/projects/domain/project.dart';
import 'package:pocketllm_lite/features/settings/presentation/widgets/web_search_connectors.dart'
    show webSearchViewProvider;
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/providers/model_manager_provider.dart';
import 'package:pocketllm_lite/services/background_task_service.dart';
import 'package:pocketllm_lite/services/error_log_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/tool_permission_store.dart';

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

  final Map<String, Project> projects = {};
  final Map<String, ChatSession> sessions = {};

  @override
  Listenable get projectsBoxListenable => _settingsListenable;

  @override
  List<Project> getProjects({bool includeArchived = false}) => [
        for (final project in projects.values)
          if (includeArchived || !project.archived) project,
      ];

  @override
  Project? getProject(String id) => projects[id];

  @override
  Future<void> saveProject(Project project, {bool log = true}) async {
    projects[project.id] = project;
    _settingsListenable.notify();
  }

  @override
  ChatSession? getChatSession(String id) => sessions[id];

  @override
  Future<void> saveChatSession(ChatSession session, {bool log = true}) async {
    sessions[session.id] = session;
  }

  @override
  List<Skill> getSkills() => const [];

  @override
  String? getDraft(String chatId) => null;

  @override
  Future<void> saveDraft(String chatId, String content) async {}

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

class _Models extends ModelManagerNotifier {
  @override
  ModelManagerState build() => const ModelManagerState(models: {});
}

class _Chat extends ChatNotifier {
  _Chat(this._initial);

  final ChatState _initial;

  @override
  ChatState build() => _initial;

  @override
  void toggleTools() => state = state.copyWith(useTools: !state.useTools);
}

class _Connection extends ConnectionCheckerNotifier {
  _Connection(this._connected);

  final bool _connected;

  @override
  Future<bool> build() async => _connected;
}

class _Stt extends SttNotifier {
  @override
  SttState build() => SttState(isAvailable: true);
}

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    double width = 412,
    double textScale = 1,
    bool dark = false,
    Locale locale = const Locale('en'),
    String model = 'chatgpt_plan::gpt-5',
    bool useTools = true,
    bool useWebSearch = false,
    bool isGenerating = false,
    bool isTemporary = false,
    bool? connected,
    String? sessionId,
    List<String> projects = const [],
  }) async {
    tester.view.physicalSize = Size(width, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = _MemoryStorage();
    for (final name in projects) {
      storage.projects[name] = Project(
        id: name,
        name: name,
        avatarSeed: 'av1_12345678',
        createdAt: DateTime(2026),
      );
    }
    if (sessionId != null) {
      storage.sessions[sessionId] = ChatSession(
        id: sessionId,
        title: 'Saved',
        model: model,
        messages: const [],
        createdAt: DateTime(2026),
      );
    }
    final container = ProviderContainer(overrides: [
      storageServiceProvider.overrideWithValue(storage),
      chatProvider.overrideWith(
        () => _Chat(ChatState(
          messages: const [],
          selectedModel: model,
          useTools: useTools,
          useWebSearch: useWebSearch,
          isGenerating: isGenerating,
          isTemporary: isTemporary,
          currentSessionId: sessionId,
        )),
      ),
      unifiedModelsProvider.overrideWith((ref) async => const []),
      errorLogServiceProvider.overrideWithValue(ErrorLogService()),
      backgroundTaskServiceProvider.overrideWithValue(BackgroundTaskService()),
      modelManagerProvider.overrideWith(_Models.new),
      sttProvider.overrideWith(_Stt.new),
      autoConnectionStatusProvider
          .overrideWith(() => _Connection(connected ?? false)),
      webSearchViewProvider.overrideWith((ref) => Completer<Never>().future),
    ]);
    addTearDown(container.dispose);
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(
          body: connected == null
              ? const Align(
                  alignment: Alignment.bottomCenter,
                  child: ChatInput(),
                )
              : const ComposerStage(body: ChatBody(), composer: ChatInput()),
        ),
      ),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        routerConfig: router,
      ),
    ));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('shows approval, reasoning, mic, send and the tray',
      (tester) async {
    await pump(tester, width: 800);
    expect(find.byTooltip('Tool approval'), findsOneWidget);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Work in a project'), findsOneWidget);
    expect(find.text('Connect apps'), findsOneWidget);
    expect(find.byType(BrandLogo), findsNWidgets(3));
    // Voice mode while the box is empty, Send once there is text.
    expect(find.byTooltip('Voice conversation'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Hi');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Send (Ctrl/⌘ + Enter)'), findsOneWidget);
  });

  testWidgets('fits narrow phones, large text and every language',
      (tester) async {
    for (final scale in const [1.0, 2.0]) {
      await pump(tester, textScale: scale, useWebSearch: true);
      for (final width in const [320.0, 360.0, 412.0]) {
        tester.view.physicalSize = Size(width, 860);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$width at $scale');
      }
      await tester.pumpWidget(const SizedBox());
    }
    for (final locale in AppLocalizations.supportedLocales) {
      await pump(tester, width: 360, locale: locale);
      expect(tester.takeException(), isNull, reason: '$locale');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the approval pill keeps its label only when it fits',
      (tester) async {
    await pump(tester, width: 800);
    expect(find.text('Request approval'), findsOneWidget);
    tester.view.physicalSize = const Size(320, 860);
    await tester.pumpAndSettle();
    expect(find.text('Request approval'), findsNothing);
    expect(find.byTooltip('Tool approval'), findsOneWidget);
  });

  testWidgets('the approval pill opens a menu with the choices',
      (tester) async {
    final container = await pump(tester, model: 'local', width: 800);
    ToolApprovalMode mode() => container.read(chatProvider).approvalMode;
    await tester.tap(find.byTooltip('Tool approval'));
    await tester.pumpAndSettle();
    expect(find.text('Request approval'), findsNWidgets(2));
    expect(find.text('Custom approval'), findsNothing);

    // Nothing changes until the warning is accepted.
    await tester.tap(find.text('Run without asking'));
    await tester.pumpAndSettle();
    expect(find.text('Let tools run without asking?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(mode(), ToolApprovalMode.saved);

    await tester.tap(find.byTooltip('Tool approval'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run without asking'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(mode(), ToolApprovalMode.never);
    expect(find.text('Run without asking'), findsOneWidget);
  });

  testWidgets('own rules from Settings show as custom and can be overruled',
      (tester) async {
    final container = await pump(tester, model: 'local', width: 800);
    await container
        .read(toolPermissionStoreProvider)
        .setPolicyFor('notes', ToolExecutionPolicy.autoRun);
    await tester.pumpAndSettle();
    expect(find.text('Custom approval'), findsOneWidget);
    await tester.tap(find.text('Custom approval'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request approval'));
    await tester.pumpAndSettle();
    expect(find.text('Request approval'), findsOneWidget);
    expect(container.read(chatProvider).approvalMode, ToolApprovalMode.ask);
  });

  testWidgets('no approval pill while the chat uses no tools', (tester) async {
    await pump(tester, useTools: false, width: 800);
    expect(find.byTooltip('Tool approval'), findsNothing);
  });

  testWidgets('the text on the home page never goes under the message box',
      (tester) async {
    for (final connected in const [false, true]) {
      for (final scale in const [1.0, 2.0]) {
        await pump(
          tester,
          model: 'local',
          textScale: scale,
          connected: connected,
        );
        final text = find.textContaining(
          connected ? 'is active' : 'Tap Set up a model',
        );
        void check(String when) {
          expect(tester.takeException(), isNull, reason: when);
          expect(
            tester.getBottomLeft(text).dy,
            lessThan(tester.getTopLeft(find.byType(ComposerShell)).dy),
            reason: '$when, connected $connected, text $scale',
          );
        }

        for (final width in const [320.0, 412.0]) {
          tester.view.physicalSize = Size(width, 860);
          await tester.pumpAndSettle();
          check('$width wide');
        }
        await tester.enterText(find.byType(TextField), 'line\n' * 6);
        await tester.pumpAndSettle();
        check('with a long message');
        tester.view.viewInsets = const FakeViewPadding(bottom: 320);
        await tester.pumpAndSettle();
        check('with the keyboard');
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('Work in a project lists the projects and joins one',
      (tester) async {
    final container =
        await pump(tester, projects: ['Trip', 'Thesis'], sessionId: 'c1');
    String? saved() =>
        container.read(storageServiceProvider).getChatSession('c1')!.projectId;
    await tester.tap(find.text('Work in a project'));
    await tester.pumpAndSettle();
    expect(find.text('Thesis'), findsOneWidget);
    expect(find.text('New project'), findsOneWidget);
    expect(find.text('No project'), findsNothing);
    await tester.tap(find.text('Trip'));
    await tester.pumpAndSettle();
    expect(container.read(chatProvider).currentProjectId, 'Trip');
    expect(saved(), 'Trip');
    expect(find.text('Trip'), findsOneWidget);

    await tester.tap(find.text('Trip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No project'));
    await tester.pumpAndSettle();
    expect(container.read(chatProvider).currentProjectId, isNull);
    expect(saved(), isNull);
    expect(find.text('Work in a project'), findsOneWidget);
  });

  testWidgets('a long project list and a long name fit', (tester) async {
    final names = [for (var i = 0; i < 30; i++) 'Project with a long name $i'];
    await pump(tester, width: 320, projects: names);
    await tester.tap(find.text('Work in a project'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(names.first));
    await tester.pumpAndSettle();
    expect(find.text(names.first), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a temporary chat cannot join a project', (tester) async {
    await pump(tester, isTemporary: true, projects: ['Trip']);
    expect(find.text('Work in a project'), findsNothing);
    expect(find.text('Connect apps'), findsOneWidget);
  });

  testWidgets('Connect apps opens the connectors', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Connect apps'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectorPickerSheet), findsOneWidget);
  });

  testWidgets('while a reply is written only Stop works', (tester) async {
    await pump(tester, isGenerating: true);
    expect(find.byTooltip('Stop generating'), findsOneWidget);
    await tester.tap(find.text('Connect apps'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectorPickerSheet), findsNothing);
  });

  testWidgets('controls are at least 48 dp and labelled', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
