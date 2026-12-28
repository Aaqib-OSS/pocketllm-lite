import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/chat_input.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/connector_picker_sheet.dart';
import 'package:pocketllm_lite/features/settings/presentation/widgets/web_search_connectors.dart'
    show webSearchViewProvider;
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/providers/model_manager_provider.dart';
import 'package:pocketllm_lite/services/folder_connector_service.dart';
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

class _Stt extends SttNotifier {
  @override
  SttState build() => SttState(isAvailable: true);
}

void main() {
  const channel = MethodChannel('test/composer_folders');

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
  }) async {
    tester.view.physicalSize = Size(width, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var picked = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'pick'
          ? picked = true
          : [
              if (picked) {'name': 'Vault', 'uri': 'content://v'},
            ],
    );
    final container = ProviderContainer(overrides: [
      storageServiceProvider.overrideWithValue(_MemoryStorage()),
      folderConnectorServiceProvider.overrideWithValue(
        FolderConnectorService(channel: channel, supported: true),
      ),
      chatProvider.overrideWith(
        () => _Chat(ChatState(
          messages: const [],
          selectedModel: model,
          useTools: useTools,
          useWebSearch: useWebSearch,
          isGenerating: isGenerating,
        )),
      ),
      unifiedModelsProvider.overrideWith((ref) async => const []),
      modelManagerProvider.overrideWith(_Models.new),
      sttProvider.overrideWith(_Stt.new),
      webSearchViewProvider.overrideWith((ref) => Completer<Never>().future),
    ]);
    addTearDown(container.dispose);
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ChatInput(),
          ),
        ),
      ),
      GoRoute(
        path: '/settings/tool-permissions',
        builder: (_, __) => const Scaffold(body: Text('Permissions page')),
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
    expect(find.text('Work in a folder'), findsOneWidget);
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

  testWidgets('the approval pill tells the truth and opens the permissions',
      (tester) async {
    final container = await pump(tester, model: 'local', width: 800);
    await container
        .read(toolPermissionStoreProvider)
        .setPolicyFor('notes', ToolExecutionPolicy.autoRun);
    await tester.pumpAndSettle();
    expect(find.text('Custom approval'), findsOneWidget);
    await tester.tap(find.text('Custom approval'));
    await tester.pumpAndSettle();
    expect(find.text('Permissions page'), findsOneWidget);
  });

  testWidgets('with tools off, a tap turns them on', (tester) async {
    final container =
        await pump(tester, model: 'local', useTools: false, width: 800);
    await tester.tap(find.text('Tools off'));
    await tester.pumpAndSettle();
    expect(container.read(chatProvider).useTools, isTrue);
    expect(find.text('Request approval'), findsOneWidget);
  });

  testWidgets('picking a folder names it and turns its tools on',
      (tester) async {
    final container = await pump(tester, useTools: false);
    await tester.tap(find.text('Work in a folder'));
    await tester.pumpAndSettle();
    expect(find.text('Vault'), findsOneWidget);
    expect(container.read(chatProvider).useTools, isTrue);
    expect(
      container.read(toolPermissionStoreProvider).isToolEnabled('folder_read'),
      isTrue,
    );

    // Off for this chat: the tray offers it again and switches it back on
    // without asking for a folder.
    await container
        .read(chatProvider.notifier)
        .setConnectorOn(FolderConnectorService.chatId, false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work in a folder'));
    await tester.pumpAndSettle();
    expect(find.text('Vault'), findsOneWidget);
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
