import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketllm_lite/features/automations/domain/automation.dart';
import 'package:pocketllm_lite/services/automation_checker.dart';
import 'package:pocketllm_lite/services/automation_runner.dart';
import 'package:pocketllm_lite/services/automation_scheduler.dart';
import 'package:pocketllm_lite/services/backup_migration_service.dart';
import 'package:pocketllm_lite/services/error_log_service.dart';
import 'package:pocketllm_lite/services/generation_pipeline.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/inference_service_factory.dart';
import 'package:pocketllm_lite/services/network_gateway.dart';
import 'package:pocketllm_lite/services/network_policy_service.dart';
import 'package:pocketllm_lite/services/ollama_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/tool_calling_service.dart';
import 'package:workmanager/workmanager.dart';

class _RegisteredJob {
  final String uniqueName;
  final String taskName;
  final Duration frequency;
  final Map<String, dynamic>? inputData;
  final Constraints? constraints;
  final ExistingPeriodicWorkPolicy? existingWorkPolicy;
  final String? tag;

  _RegisteredJob({
    required this.uniqueName,
    required this.taskName,
    required this.frequency,
    this.inputData,
    this.constraints,
    this.existingWorkPolicy,
    this.tag,
  });
}

class _FakeWorkmanagerBackend implements AutomationWorkmanagerBackend {
  int initCount = 0;
  final Map<String, _RegisteredJob> registered = {};
  final List<String> cancelledUniqueNames = [];
  final List<String> cancelledTags = [];

  @override
  Future<void> initialize(Function callbackDispatcher) async {
    initCount++;
  }

  @override
  Future<void> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    Map<String, dynamic>? inputData,
    Constraints? constraints,
    ExistingPeriodicWorkPolicy? existingWorkPolicy,
    String? tag,
  }) async {
    registered[uniqueName] = _RegisteredJob(
      uniqueName: uniqueName,
      taskName: taskName,
      frequency: frequency,
      inputData: inputData,
      constraints: constraints,
      existingWorkPolicy: existingWorkPolicy,
      tag: tag,
    );
  }

  @override
  Future<void> cancelByUniqueName(String uniqueName) async {
    registered.remove(uniqueName);
    cancelledUniqueNames.add(uniqueName);
  }

  @override
  Future<void> cancelByTag(String tag) async {
    registered.removeWhere((_, job) => job.tag == tag);
    cancelledTags.add(tag);
  }
}

class _RecordingNotifier implements AutomationNotifier {
  final List<(String automationId, int count)> notifications = [];
  int permissionRequests = 0;

  @override
  Future<void> notifyChangesDetected({
    required Automation automation,
    required int changeCount,
  }) async {
    notifications.add((automation.id, changeCount));
  }

  @override
  Future<void> requestPermissionIfNeeded() async {
    permissionRequests++;
  }
}

class _StubInferenceService implements InferenceService {
  int callCount = 0;
  ChatRequest? lastRequest;
  String replyText;

  _StubInferenceService({this.replyText = 'Summary: 1 new item detected.'});

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<LLMModel>> listModels() async => const [
        LLMModel(
          id: 'test-model',
          name: 'Test Model',
          backend: InferenceBackend.local,
          isDownloaded: true,
        ),
      ];

  @override
  Future<void> loadModel(
    String modelId, {
    ProgressCallback? onProgress,
  }) async {}

  @override
  Future<void> unloadModel(String modelId) async {}

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    callCount++;
    lastRequest = request;
    yield ChatToken(text: replyText);
  }

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [];

  @override
  Future<InferenceMetrics> getMetrics() async => const InferenceMetrics();
}

class _StubInferenceFactory extends InferenceServiceFactory {
  final _StubInferenceService stub;

  _StubInferenceFactory(this.stub)
      : super(
          ollamaService: OllamaService(),
          errorLogService: ErrorLogService(),
        );

  @override
  Future<InferenceService> chooseForModel(String modelId) async => stub;
}

void main() {
  late Directory tempDir;
  late StorageService storage;
  late NetworkPolicyService policy;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pllm_auto_sched_');
    storage = StorageService();
    await storage.init(testPath: tempDir.path);
    policy = NetworkPolicyService.test()..init(storage);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('AutomationScheduler', () {
    test('registers periodic tasks with battery and network constraints',
        () async {
      final backend = _FakeWorkmanagerBackend();
      final scheduler = AutomationScheduler(
        backend: backend,
        isSupportedPlatform: true,
      );

      final wifiUrl = Automation(
        id: 'a-url',
        name: 'Site watch',
        personaId: 'general_assistant',
        source: const AutomationSource(
          type: AutomationSourceType.url,
          url: 'https://example.com',
        ),
        schedule: const AutomationSchedule(
          preset: AutomationSchedulePreset.hourly,
          wifiOnly: true,
        ),
        createdAt: DateTime.utc(2026, 12, 14),
      );
      final localNotes = Automation(
        id: 'a-notes',
        name: 'Notes digest',
        personaId: 'general_assistant',
        source: const AutomationSource(type: AutomationSourceType.notes),
        schedule: const AutomationSchedule(
          preset: AutomationSchedulePreset.daily,
        ),
        createdAt: DateTime.utc(2026, 12, 14),
      );
      final disabled = wifiUrl.copyWith(id: 'a-disabled', enabled: false);

      await scheduler.syncAll([wifiUrl, localNotes, disabled]);

      expect(backend.initCount, 1);
      final urlJob = backend.registered[automationUniqueWorkName('a-url')];
      expect(urlJob, isNotNull);
      expect(urlJob!.frequency, const Duration(hours: 1));
      expect(urlJob.constraints?.requiresBatteryNotLow, isTrue);
      expect(urlJob.constraints?.networkType, NetworkType.unmetered);
      expect(urlJob.inputData, {'automationId': 'a-url'});
      expect(urlJob.tag, automationTaskTag);

      final notesJob = backend.registered[automationUniqueWorkName('a-notes')];
      expect(notesJob, isNotNull);
      expect(notesJob!.frequency, const Duration(hours: 24));
      expect(notesJob.constraints?.requiresBatteryNotLow, isTrue);
      expect(notesJob.constraints?.networkType, NetworkType.notRequired);

      expect(
        backend.cancelledUniqueNames,
        contains(automationUniqueWorkName('a-disabled')),
      );

      await scheduler.cancelAutomation('a-url');
      expect(backend.registered.containsKey(automationUniqueWorkName('a-url')),
          isFalse);

      await scheduler.cancelAll();
      expect(backend.cancelledTags, contains(automationTaskTag));
      expect(backend.registered, isEmpty);
    });
  });

  group('Background check worker & foreground runner', () {
    test(
        'background check queues and notifies only when changed, never calls model',
        () async {
      var page = '<html><body>Hello v1</body></html>';
      final notifier = _RecordingNotifier();
      final checker = AutomationChecker(
        gateway: NetworkGateway(
          client: MockClient((_) async => http.Response(page, 200)),
          policy: policy,
        ),
        storage: storage,
      );

      final auto = Automation(
        id: 'bg-1',
        name: 'Release Watch',
        personaId: 'general_assistant',
        source: const AutomationSource(
          type: AutomationSourceType.url,
          url: 'https://example.com/releases',
        ),
        createdAt: DateTime.utc(2026, 12, 14),
      );
      await storage.saveAutomation(auto, log: false);

      final ok1 = await runBackgroundAutomationCheck(
        automationId: auto.id,
        storage: storage,
        checker: checker,
        notifier: notifier,
      );
      expect(ok1, isTrue);
      expect(notifier.notifications, [('bg-1', 1)]);
      final after1 = storage.getAutomation('bg-1')!;
      expect(after1.pendingRun, isNotNull);

      // Second check with unchanged content does not notify again.
      final ok2 = await runBackgroundAutomationCheck(
        automationId: auto.id,
        storage: storage,
        checker: checker,
        notifier: notifier,
      );
      expect(ok2, isTrue);
      expect(notifier.notifications, hasLength(1));

      // Foreground runner spends model once and saves chat titled with automation name.
      final stubInference = _StubInferenceService(
        replyText: 'Detected Hello v1.',
      );
      final pipeline = GenerationPipeline(
        inferenceFactory: _StubInferenceFactory(stubInference),
        toolService: ToolCallingService(),
      );
      final service = AutomationService(
        storage: storage,
        checker: checker,
        scheduler: AutomationScheduler(
          backend: _FakeWorkmanagerBackend(),
          isSupportedPlatform: true,
        ),
        notifier: notifier,
        pipeline: pipeline,
        fallbackModelProvider: () => 'test-model',
      );

      final runResult = await service.runInForeground('bg-1');
      expect(runResult.ranModel, isTrue);
      expect(runResult.chatSessionId, isNotNull);
      expect(stubInference.callCount, 1);

      final savedChat = storage.getChatSession(runResult.chatSessionId!);
      expect(savedChat, isNotNull);
      expect(savedChat!.title, 'Release Watch');
      expect(savedChat.messages, hasLength(2));
      expect(savedChat.messages.last.content, 'Detected Hello v1.');

      final afterRun = storage.getAutomation('bg-1')!;
      expect(afterRun.pendingRun, isNull);
      expect(afterRun.lastRunAt, isNotNull);
      expect(afterRun.lastResult?.status, AutomationRunStatus.completed);
      expect(afterRun.lastResult?.chatSessionId, runResult.chatSessionId);

      // Running again with unchanged page skips the model completely.
      final secondRun = await service.runInForeground('bg-1');
      expect(secondRun.ranModel, isFalse);
      expect(secondRun.unchanged, isTrue);
      expect(stubInference.callCount, 1);
    });
  });

  group('Backup compatibility and secret scrubbing', () {
    test('round-trips automations in encrypted backup without URL secrets',
        () async {
      final targetDir =
          await Directory.systemTemp.createTemp('pllm_auto_backup_dst_');
      try {
        final auto = Automation(
          id: 'auto-backup-1',
          name: 'Private Feed',
          personaId: 'general_assistant',
          source: const AutomationSource(
            type: AutomationSourceType.rssFeed,
            url: 'https://alice:supersecret@example.com/feed.xml',
          ),
          schedule: const AutomationSchedule(
            preset: AutomationSchedulePreset.hourly,
            wifiOnly: true,
          ),
          createdAt: DateTime.utc(2026, 12, 14, 9, 0),
        );
        await storage.saveAutomation(auto, log: false);

        final backupData = storage.exportBackupData();
        final backupService = BackupMigrationService();
        final encrypted = await backupService.createEncryptedBackup(
          password: 'strong-password-123',
          settings: Map<String, dynamic>.from(backupData['settings'] as Map),
          chats: List<dynamic>.from(backupData['chats'] as List),
          memories: List<dynamic>.from(backupData['memories'] as List),
          personas: List<dynamic>.from(backupData['personas'] as List),
          prompts: List<dynamic>.from(backupData['prompts'] as List),
          skills: List<dynamic>.from(backupData['skills'] as List),
          projects: List<dynamic>.from(backupData['projects'] as List),
          automations: List<dynamic>.from(backupData['automations'] as List),
        );

        final decrypted = await backupService.decryptBackup(
          encryptedJson: encrypted,
          password: 'strong-password-123',
        );
        expect(decrypted.schemaVersion, 3);
        expect(decrypted.automations, hasLength(1));
        final serializedUrl =
            (decrypted.automations.single as Map)['source']['url'] as String;
        expect(serializedUrl, 'https://example.com/feed.xml');
        expect(serializedUrl, isNot(contains('supersecret')));

        // Restore into a fresh storage instance.
        await Hive.close();
        final restoredStorage = StorageService();
        await restoredStorage.init(testPath: targetDir.path);
        final counts = await restoredStorage.restoreBackupDataAtomically({
          'chats': decrypted.chats,
          'prompts': decrypted.prompts,
          'settings': decrypted.settings,
          'personas': decrypted.personas,
          'memories': decrypted.memories,
          'skills': decrypted.skills,
          'projects': decrypted.projects,
          'automations': decrypted.automations,
        });
        expect(counts['automations'], 1);
        final restored = restoredStorage.getAutomation('auto-backup-1');
        expect(restored, isNotNull);
        expect(restored!.name, 'Private Feed');
        expect(restored.source.url, 'https://example.com/feed.xml');
        expect(restored.schedule.preset, AutomationSchedulePreset.hourly);
        expect(restored.schedule.wifiOnly, isTrue);

        // Old backup payload missing the `automations` key loads cleanly.
        final legacyPayload = BackupArchivePayload.fromJson({
          'schemaVersion': 3,
          'appVersion': '1.0.67',
          'exportedAt': DateTime.utc(2026, 12, 10).toIso8601String(),
          'settings': const {},
          'chats': const [],
          'memories': const [],
          'personas': const [],
        });
        expect(legacyPayload.automations, isEmpty);
      } finally {
        await Hive.close();
        if (targetDir.existsSync()) {
          await targetDir.delete(recursive: true);
        }
      }
    });
  });
}
