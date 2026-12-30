import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_persona.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/chat/domain/models/skill.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/chat_provider.dart';
import 'package:pocketllm_lite/features/projects/domain/project.dart';
import 'package:pocketllm_lite/providers/model_manager_provider.dart';
import 'package:pocketllm_lite/services/background_task_service.dart';
import 'package:pocketllm_lite/services/error_log_service.dart';
import 'package:pocketllm_lite/services/generation_pipeline.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _Storage extends StorageService {
  final Map<String, dynamic> settings = {AppConstants.hapticFeedbackKey: false};
  final Map<String, ChatSession> sessions = {};
  final Map<String, Project> projects = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      settings.containsKey(key) ? settings[key] : defaultValue;
  @override
  Future<void> saveSetting(String key, dynamic value) async =>
      settings[key] = value;
  @override
  Future<void> deleteSetting(String key) async => settings.remove(key);
  @override
  List<ChatSession> getChatSessions() => sessions.values.toList();
  @override
  ChatSession? getChatSession(String id) => sessions[id];
  @override
  Future<void> saveChatSession(ChatSession session, {bool log = true}) async =>
      sessions[session.id] = session;
  @override
  Future<void> deleteChatSession(String id, {bool log = true}) async =>
      sessions.remove(id);
  @override
  List<ChatPersona> getPersonas() => const [];
  @override
  List<Skill> getSkills() => const [];
  @override
  Project? getProject(String id) => projects[id];
  @override
  List<Project> getProjects({bool includeArchived = false}) =>
      projects.values.toList();
  @override
  Future<void> saveProject(Project project, {bool log = true}) async =>
      projects[project.id] = project;
  @override
  Future<void> logActivity(String action, String details) async {}
}

class _Models extends ModelManagerNotifier {
  @override
  ModelManagerState build() => const ModelManagerState(models: {});
}

class _Inference implements InferenceService {
  _Inference(this.replies);

  final List<String> replies;
  final List<String> requests = [];

  @override
  Stream<ChatToken> chatStream(ChatRequest request) {
    requests.add([
      request.systemPrompt ?? '',
      for (final message in request.messages) message.content,
    ].join('\n'));
    return Stream.value(ChatToken(text: replies[requests.length - 1]));
  }

  @override
  Future<InferenceMetrics> getMetrics() async => const InferenceMetrics();
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<List<LLMModel>> listModels() async => const [];
  @override
  Future<void> loadModel(String modelId,
      {ProgressCallback? onProgress}) async {}
  @override
  Future<void> unloadModel(String modelId) async {}
  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [1, 0];
}

ChatSession _chat(String id, String project, String title, String text) =>
    ChatSession(
      id: id,
      title: title,
      model: 'm',
      projectId: project,
      createdAt: DateTime(2026, 12, 1),
      messages: [
        ChatMessage(
          role: 'assistant',
          content: text,
          timestamp: DateTime(2026, 12, 1),
        ),
      ],
    );

/// A chat in a project knows the project's other chats and can look into them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Storage storage;
  late ProviderContainer container;

  ChatNotifier open(_Inference inference) {
    storage = _Storage();
    for (final id in ['trip', 'work']) {
      storage.projects[id] = Project(
        id: id,
        name: id,
        avatarSeed: 'av1_12345678',
        createdAt: DateTime(2026),
      );
    }
    storage.sessions['a'] =
        _chat('a', 'trip', 'Hotel talk', 'The hotel budget is 900 euros.');
    storage.sessions['b'] =
        _chat('b', 'work', 'Payroll', 'The hotel budget for staff is secret.');
    container = ProviderContainer(overrides: [
      storageServiceProvider.overrideWithValue(storage),
      errorLogServiceProvider.overrideWithValue(ErrorLogService()),
      backgroundTaskServiceProvider.overrideWithValue(BackgroundTaskService()),
      modelManagerProvider.overrideWith(_Models.new),
      generationPipelineProvider.overrideWith(
        (ref) => GenerationPipeline(
          resolveInference: (_) async => inference,
          toolService: ref.watch(toolCallingServiceProvider),
        ),
      ),
    ]);
    addTearDown(container.dispose);
    return container.read(chatProvider.notifier);
  }

  test('the model gets the titles and searches the other chats', () async {
    final inference = _Inference([
      jsonEncode({
        'tool': 'project_chat_search',
        'arguments': {'query': 'hotel budget'},
      }),
      'It is 900 euros.',
    ]);
    final chat = open(inference);
    await chat.workInProject('trip');
    await chat.sendMessage('What hotel budget did we agree on?');

    expect(inference.requests.first, contains('Hotel talk'));
    expect(inference.requests.first, contains('project_chat_search'));
    expect(inference.requests.first, isNot(contains('900 euros')));
    expect(inference.requests, hasLength(2));
    expect(inference.requests.last, contains('900 euros'));
    for (final request in inference.requests) {
      expect(request, isNot(contains('Payroll')));
      expect(request, isNot(contains('secret')));
    }
    expect(
        container.read(chatProvider).messages.last.content, 'It is 900 euros.');
    // The new chat itself is saved in the project.
    expect(
      storage.sessions.values.where((s) => s.projectId == 'trip'),
      hasLength(2),
    );
  });

  test('with tools off the fitting excerpt comes with the message', () async {
    final inference = _Inference(['It is 900 euros.']);
    final chat = open(inference);
    chat.toggleTools();
    await chat.workInProject('trip');
    await chat.sendMessage('What hotel budget did we agree on?');
    expect(inference.requests.single, contains('900 euros'));
    expect(inference.requests.single, isNot(contains('project_chat_search')));
    expect(inference.requests.single, isNot(contains('secret')));
  });

  test('outside a project nothing of other chats is sent', () async {
    final inference = _Inference(['I do not know.']);
    await open(inference).sendMessage('What hotel budget did we agree on?');
    expect(inference.requests.single, isNot(contains('Hotel talk')));
    expect(inference.requests.single, isNot(contains('900 euros')));
    expect(inference.requests.single, isNot(contains('project_chat_search')));
  });
}
