import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/features/automations/domain/automation.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/services/automation_checker.dart';
import 'package:pocketllm_lite/services/network_gateway.dart';
import 'package:pocketllm_lite/services/network_policy_service.dart';
import 'package:pocketllm_lite/services/project_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

void main() {
  late Directory tempDir;
  late StorageService storage;
  late VectorStoreService vectorStore;
  late NetworkPolicyService policy;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pllm_auto_checker_');
    storage = StorageService();
    await storage.init(testPath: tempDir.path);
    vectorStore = VectorStoreService();
    await vectorStore.init();
    policy = NetworkPolicyService.test()..init(storage);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Automation makeAutomation({
    required AutomationSource source,
    String id = 'auto-1',
    String name = 'Daily watch',
    String? projectId,
  }) {
    return Automation(
      id: id,
      name: name,
      personaId: 'general_assistant',
      projectId: projectId,
      source: source,
      createdAt: DateTime.utc(2026, 12, 14, 10, 0),
    );
  }

  group('URL source', () {
    test('detects initial change, skips identical/304, queues on real change',
        () async {
      var body = '<html><head><script>var t=1;</script></head>'
          '<body><h1>Release</h1><p>Version 1.0</p></body></html>';
      var status = 200;
      String? seenIfNoneMatch;
      String? seenIfModifiedSince;

      final client = MockClient((request) async {
        seenIfNoneMatch = request.headers['If-None-Match'];
        seenIfModifiedSince = request.headers['If-Modified-Since'];
        if (status == 304) {
          return http.Response('', 304, headers: {'etag': '"v1"'});
        }
        return http.Response(
          body,
          status,
          headers: {
            'etag': '"v1"',
            'last-modified': 'Mon, 14 Dec 2026 10:00:00 GMT',
          },
        );
      });

      final checker = AutomationChecker(
        gateway: NetworkGateway(client: client, policy: policy),
        storage: storage,
        vectorStore: vectorStore,
      );

      var auto = makeAutomation(
        source: const AutomationSource(
          type: AutomationSourceType.url,
          url: 'https://example.com/changelog',
        ),
      );

      // 1. Initial check detects content and queues 1 run.
      final first = await checker.check(auto);
      expect(first.status, AutomationCheckStatus.changed);
      expect(first.changeCount, 1);
      expect(first.payloadText, contains('Release Version 1.0'));
      expect(first.payloadText, isNot(contains('var t=1')));
      auto = checker.applyCheckOutcome(auto, first);
      expect(auto.pendingRun, isNotNull);
      expect(auto.lastEtag, '"v1"');
      expect(auto.lastModified, 'Mon, 14 Dec 2026 10:00:00 GMT');

      // Clear pendingRun as if foreground ran it.
      auto = auto.copyWith(pendingRun: null);

      // 2. Script-only change yields identical visible text -> unchanged.
      body = '<html><head><script>var t=999;</script></head>'
          '<body><h1>Release</h1><p>Version 1.0</p></body></html>';
      final second = await checker.check(auto);
      expect(second.status, AutomationCheckStatus.unchanged);
      expect(seenIfNoneMatch, '"v1"');
      expect(seenIfModifiedSince, 'Mon, 14 Dec 2026 10:00:00 GMT');
      auto = checker.applyCheckOutcome(auto, second);
      expect(auto.pendingRun, isNull);

      // 3. HTTP 304 Not Modified -> unchanged.
      status = 304;
      final third = await checker.check(auto);
      expect(third.status, AutomationCheckStatus.unchanged);

      // 4. Visible text updates -> changed, queues one run.
      status = 200;
      body = '<html><body><h1>Release</h1><p>Version 2.0</p></body></html>';
      final fourth = await checker.check(auto);
      expect(fourth.status, AutomationCheckStatus.changed);
      expect(fourth.changeCount, 1);
      expect(fourth.payloadText, contains('Version 2.0'));
      auto = checker.applyCheckOutcome(auto, fourth);
      expect(auto.pendingRun, isNotNull);
      expect(auto.pendingRun!.changeCount, 1);
    });
  });

  group('RSS and Atom feeds', () {
    test('tracks seen RSS item ids and summarizes only new entries', () async {
      var rss = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel>
  <title>Blorple News</title>
  <item>
    <guid>post-1</guid>
    <title>First Post</title>
    <link>https://example.com/1</link>
    <description><![CDATA[<p>Hello &amp; welcome</p>]]></description>
  </item>
  <item>
    <guid>post-2</guid>
    <title>Second Post</title>
    <link>https://example.com/2</link>
    <description>Summary two</description>
  </item>
</channel></rss>
''';

      final checker = AutomationChecker(
        gateway: NetworkGateway(
          client: MockClient((_) async => http.Response(rss, 200)),
          policy: policy,
        ),
        storage: storage,
      );

      var auto = makeAutomation(
        source: const AutomationSource(
          type: AutomationSourceType.rssFeed,
          url: 'https://example.com/feed.xml',
        ),
      );

      final first = await checker.check(auto);
      expect(first.status, AutomationCheckStatus.changed);
      expect(first.changeCount, 2);
      expect(first.payloadText, contains('Hello & welcome'));
      auto = checker.applyCheckOutcome(auto, first).copyWith(pendingRun: null);
      expect(auto.seenItemIds, containsAll(['post-1', 'post-2']));

      // Same feed again -> unchanged.
      final second = await checker.check(auto);
      expect(second.status, AutomationCheckStatus.unchanged);

      // New item arrives -> only new item reported.
      rss = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel>
  <item><guid>post-3</guid><title>Third Post</title><description>Fresh news</description></item>
  <item><guid>post-2</guid><title>Second Post</title><description>Summary two</description></item>
  <item><guid>post-1</guid><title>First Post</title><description>Hello</description></item>
</channel></rss>
''';
      final third = await checker.check(auto);
      expect(third.status, AutomationCheckStatus.changed);
      expect(third.changeCount, 1);
      expect(third.payloadText, contains('Third Post'));
      expect(third.payloadText, isNot(contains('First Post')));
    });

    test('parses Atom entries', () async {
      const atom = '''
<feed xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <id>urn:uuid:atom-1</id>
    <title>Atom Release</title>
    <link href="https://example.com/atom-1" />
    <updated>2026-12-14T12:00:00Z</updated>
    <summary>Atom summary text</summary>
  </entry>
</feed>
''';
      final items = AutomationChecker.parseFeedItems(atom);
      expect(items, hasLength(1));
      expect(items.single.id, 'urn:uuid:atom-1');
      expect(items.single.title, 'Atom Release');
      expect(items.single.link, 'https://example.com/atom-1');
      expect(items.single.summary, 'Atom summary text');
    });
  });

  group('Project files source', () {
    test('skips empty/unchanged project and detects newly added document',
        () async {
      final projectService = ProjectService(
        storage: storage,
        vectorStore: vectorStore,
      );
      final project = await projectService.createProject(name: 'Research');
      final checker = AutomationChecker(
        gateway: NetworkGateway(
          client: MockClient((_) async => throw StateError('No network')),
          policy: policy,
        ),
        storage: storage,
        vectorStore: vectorStore,
      );

      var auto = makeAutomation(
        projectId: project.id,
        source: AutomationSource(
          type: AutomationSourceType.projectFiles,
          projectId: project.id,
        ),
      );

      // Empty project on first check -> unchanged.
      final emptyCheck = await checker.check(auto);
      expect(emptyCheck.status, AutomationCheckStatus.unchanged);

      // Store a document linked to the project.
      final doc1 = IngestedDocument(
        id: 'doc-1',
        title: 'Spec.md',
        filename: 'Spec.md',
        totalChunks: 1,
        sizeBytes: 120,
        ingestedAt: DateTime.utc(2026, 12, 14, 11, 0),
        metadata: {'projectId': project.id, 'retrievalMode': 'keyword'},
      );
      await vectorStore.storeDocument(
        doc1,
        const [
          DocumentChunk(
            id: 'c1',
            documentId: 'doc-1',
            content: 'Key milestone: ship automations cleanly.',
            index: 0,
          ),
        ],
        null,
      );

      final firstChange = await checker.check(auto);
      expect(firstChange.status, AutomationCheckStatus.changed);
      expect(firstChange.changeCount, 1);
      expect(firstChange.payloadText, contains('Spec.md'));
      expect(firstChange.payloadText, contains('ship automations cleanly'));
      auto = checker.applyCheckOutcome(auto, firstChange).copyWith(
            pendingRun: null,
          );

      // Re-check without changes -> unchanged.
      final unchanged = await checker.check(auto);
      expect(unchanged.status, AutomationCheckStatus.unchanged);
    });
  });

  group('Notes source', () {
    test('detects note edits and skips unchanged checks', () async {
      final note = await storage.createLocalNote(
        title: 'Reading list',
        content: 'Item one',
      );
      final checker = AutomationChecker(
        gateway: NetworkGateway(
          client: MockClient((_) async => throw StateError('No network')),
          policy: policy,
        ),
        storage: storage,
      );

      var auto = makeAutomation(
        source: AutomationSource(
          type: AutomationSourceType.notes,
          noteId: note['id'] as String,
        ),
      );

      final first = await checker.check(auto);
      expect(first.status, AutomationCheckStatus.changed);
      expect(first.payloadText, contains('Item one'));
      auto = checker.applyCheckOutcome(auto, first).copyWith(pendingRun: null);

      final second = await checker.check(auto);
      expect(second.status, AutomationCheckStatus.unchanged);

      await storage.updateLocalNote(
        id: note['id'] as String,
        title: 'Reading list',
        content: 'Item one and item two',
      );
      final third = await checker.check(auto);
      expect(third.status, AutomationCheckStatus.changed);
      expect(third.payloadText, contains('item two'));
    });
  });

  group('Strict Offline enforcement', () {
    test('blocks URL and RSS sources without touching HTTP client', () async {
      await storage.saveSetting(AppConstants.strictOfflineModeKey, true);
      var networkCalled = false;
      final checker = AutomationChecker(
        gateway: NetworkGateway(
          client: MockClient((_) async {
            networkCalled = true;
            return http.Response('ok', 200);
          }),
          policy: policy,
        ),
        storage: storage,
      );

      for (final type in [
        AutomationSourceType.url,
        AutomationSourceType.rssFeed,
      ]) {
        final auto = makeAutomation(
          source: AutomationSource(
            type: type,
            url: 'https://example.com/resource',
          ),
        );
        final outcome = await checker.check(auto);
        expect(outcome.status, AutomationCheckStatus.blocked);
        expect(outcome.blockedByOffline, isTrue);
        expect(outcome.errorMessage, contains('Strict Offline'));
        expect(networkCalled, isFalse);

        final updated = checker.applyCheckOutcome(auto, outcome);
        expect(updated.lastResult?.status, AutomationRunStatus.blocked);
        expect(updated.pendingRun, isNull);
      }
    });

    test('still allows local notes checks while Strict Offline is enabled',
        () async {
      await storage.saveSetting(AppConstants.strictOfflineModeKey, true);
      await storage.createLocalNote(title: 'Local', content: 'Offline note');
      final checker = AutomationChecker(
        gateway: NetworkGateway(
          client: MockClient((_) async => throw StateError('No network')),
          policy: policy,
        ),
        storage: storage,
      );

      final auto = makeAutomation(
        source: const AutomationSource(type: AutomationSourceType.notes),
      );
      final outcome = await checker.check(auto);
      expect(outcome.status, AutomationCheckStatus.changed);
      expect(outcome.blockedByOffline, isFalse);
    });
  });
}
