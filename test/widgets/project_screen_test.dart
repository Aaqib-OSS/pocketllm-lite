import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:pocketllm_lite/core/avatar/pixel_orb_avatar.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/widgets/liquid_glass_chat/liquid_glass_sidebar.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/pocket_glass_sidebar.dart';
import 'package:pocketllm_lite/features/projects/domain/project.dart';
import 'package:pocketllm_lite/features/projects/presentation/screens/project_screen.dart';
import 'package:pocketllm_lite/features/projects/presentation/widgets/project_sheets.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/services/background_task_service.dart';
import 'package:pocketllm_lite/services/project_service.dart';
import 'package:pocketllm_lite/services/rag_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

/// Avoids Hive disk writes inside FakeAsync widget button callbacks while
/// keeping real Hive boxes available for listenables and seeded fixtures.
class _WidgetTestStorage extends StorageService {
  final Map<String, Project> _memoryProjects = {};

  @override
  List<Project> getProjects({bool includeArchived = false}) {
    final merged = <String, Project>{
      for (final p in super.getProjects(includeArchived: true)) p.id: p,
      ..._memoryProjects,
    };
    final items = merged.values
        .where((p) => includeArchived || !p.archived)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  }

  @override
  Project? getProject(String id) => _memoryProjects[id] ?? super.getProject(id);

  @override
  Future<void> saveProject(Project project, {bool log = true}) async {
    _memoryProjects[project.id] = project;
  }
}

void main() {
  late Directory dir;
  late _WidgetTestStorage storage;
  late VectorStoreService vectorStore;
  late BackgroundTaskService tasks;
  late ProjectService projectService;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pllm_proj_ui_');
    storage = _WidgetTestStorage();
    await storage.init(testPath: dir.path);
    vectorStore = VectorStoreService();
    await vectorStore.init();
    tasks = BackgroundTaskService();
    await tasks.init();
    projectService = ProjectService(
      storage: storage,
      vectorStore: vectorStore,
    );
  });

  tearDown(() async {
    await tasks.dispose();
    await Hive.close();
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  });

  Widget wrap(Widget child) {
    return ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        vectorStoreServiceProvider.overrideWithValue(vectorStore),
        backgroundTaskServiceProvider.overrideWithValue(tasks),
        projectServiceProvider.overrideWithValue(projectService),
      ],
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );
  }

  testWidgets('ProjectScreen displays Chats, Files, and editable Memory tabs',
      (tester) async {
    final project = (await tester.runAsync(() async {
      final created = await projectService.createProject(
        name: 'Field Notes',
        personaId: 'python_coder',
        modelId: 'qwen3-1.7b',
        memory: 'Keep replies brief.',
      );
      await storage.saveChatSession(
        ChatSession(
          id: 'chat-p1',
          title: 'Kickoff notes',
          model: 'qwen3-1.7b',
          messages: const [],
          createdAt: DateTime.utc(2026, 12, 1),
          projectId: created.id,
        ),
        log: false,
      );
      await vectorStore.storeDocument(
        IngestedDocument(
          id: 'doc-p1',
          title: 'Guide.md',
          filename: 'Guide.md',
          totalChunks: 1,
          sizeBytes: 42,
          ingestedAt: DateTime.utc(2026, 12, 1),
          metadata: {'retrievalMode': 'keyword', 'projectId': created.id},
        ),
        const [
          DocumentChunk(
            id: 'doc-p1-c0',
            documentId: 'doc-p1',
            content: 'Field guide text',
            index: 0,
            metadata: {'filename': 'Guide.md'},
          ),
        ],
        null,
      );
      return created;
    }))!;

    await tester.pumpWidget(wrap(ProjectScreen(projectId: project.id)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Field Notes'), findsWidgets);
    expect(find.text('Kickoff notes'), findsOneWidget);
    expect(find.text('New chat in project'), findsOneWidget);
    expect(find.byType(PixelOrbAvatar), findsOneWidget);

    // Switch to Files tab.
    await tester.tap(find.text('Files'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Guide.md'), findsOneWidget);

    // Switch to Memory tab and save an edit.
    await tester.tap(find.text('Memory'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(
      find.byType(TextField),
      'Keep replies brief and cite files.',
    );
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      storage.getProject(project.id)?.memory,
      'Keep replies brief and cite files.',
    );
  });

  testWidgets('Delete project dialog defaults to keeping chats and files',
      (tester) async {
    final project = await projectService.createProject(name: 'Temp Workspace');
    ({bool deleteChats, bool deleteFiles})? result;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showDeleteProjectDialog(context, project);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Delete project?'), findsOneWidget);
    await tester.tap(find.text('Delete project'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.deleteChats, isFalse);
    expect(result!.deleteFiles, isFalse);
  });

  testWidgets('Sidebar renders Projects section with PixelOrb avatar',
      (tester) async {
    await projectService.createProject(name: 'Research Hub');
    final sidebarController = LiquidGlassSidebarController();
    final filterController = PocketSidebarFilterController();
    addTearDown(() {
      sidebarController.dispose();
      filterController.dispose();
    });

    await tester.pumpWidget(
      wrap(
        Scaffold(
          body: PocketGlassSidebarBody(
            controller: sidebarController,
            filterController: filterController,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PROJECTS'), findsOneWidget);
    expect(find.text('Research Hub'), findsOneWidget);
    expect(find.byType(PixelOrbAvatar), findsOneWidget);

    // A search shows only what it found, so the keyboard does not cover it.
    filterController.setQuery('research');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Research Hub'), findsOneWidget);
    expect(find.text('Model Store'), findsNothing);
    expect(find.text('New Chat'), findsNothing);

    filterController.setQuery('nothing like this');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('PROJECTS'), findsNothing);
    expect(find.text('No matching chats.'), findsOneWidget);

    filterController.clearQuery();
    await tester.pump();
    expect(find.text('Model Store'), findsOneWidget);
  });
}
