import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/domain/models/handoff_snapshot.dart';
import 'package:pocketllm_lite/services/context_budget_manager.dart';
import 'package:pocketllm_lite/services/context_compactor.dart';
import 'package:pocketllm_lite/services/generation_pipeline.dart';
import 'package:pocketllm_lite/services/inference_service.dart';

final DateTime _t0 = DateTime.utc(2026, 12, 1);
final DateTime _t1 = DateTime.utc(2026, 12, 2);

String _snapshotJson({
  String goal = 'Ship the Blorple bridge',
  List<String> constraints = const ['Termux only'],
  List<String> decisions = const ['Use Go'],
  List<String> progress = const ['Wrote the server'],
  List<String> openQuestions = const ['Which port?'],
}) =>
    jsonEncode({
      'goal': goal,
      'constraints': constraints,
      'decisions': decisions,
      'progress': progress,
      'openQuestions': openQuestions,
    });

class _MemoryRepository extends RollingSummaryRepository {
  final Map<String, CompactionCheckpoint> checkpoints = {};

  @override
  Future<String?> load(String conversationId) async =>
      checkpoints[conversationId]?.summary;

  @override
  Future<void> save(String conversationId, String summary) async {
    checkpoints[conversationId] = CompactionCheckpoint(
      summary: summary,
      compactedMessageCount: 0,
      updatedAt: _t0,
    );
  }

  @override
  Future<CompactionCheckpoint?> loadCheckpoint(String conversationId) async =>
      checkpoints[conversationId];

  @override
  Future<void> saveCheckpoint(
    String conversationId,
    CompactionCheckpoint checkpoint,
  ) async {
    checkpoints[conversationId] = checkpoint;
  }
}

/// Answers the snapshot request, the old summary request and the final reply
/// with whatever the test configures.
class _ScriptedBackend implements InferenceService {
  String? snapshotReply;
  String? legacyReply;
  final List<ChatRequest> requests = [];

  bool wasSnapshotRequest(ChatRequest r) => r.responseFormat != null;

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    requests.add(request);
    if (wasSnapshotRequest(request)) {
      yield ChatToken(text: snapshotReply ?? 'no json here');
    } else if ((request.systemPrompt ?? '').startsWith('Summarize')) {
      yield ChatToken(text: legacyReply ?? 'no json here either');
    } else {
      yield const ChatToken(text: 'ok');
    }
  }

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [];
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
}

List<ChatRequestMessage> _turns(int count) => [
      for (var i = 0; i < count; i++)
        ChatRequestMessage(
          role: i.isEven ? 'user' : 'assistant',
          content: 'Turn $i about the bridge and its port number.',
        ),
    ];

void main() {
  group('HandoffSnapshot migration', () {
    test('an old plain summary loads into progress without loss', () {
      const plain = 'The user is building a Go bridge for Termux. '
          'They chose port 8787 and want colour output.';
      final cp = CompactionCheckpoint.fromRaw(plain)!;
      final snap = cp.effectiveSnapshot;

      expect(snap.progress, [plain]);
      expect(snap.goal, isEmpty);
      expect(snap.editedByUser, isEmpty);
      expect(snap.renderForPrompt(), contains('port 8787'));
    });

    test('a stored plain-summary map checkpoint migrates the same way', () {
      final cp = CompactionCheckpoint.fromRaw({
        'summary': 'Plain text from before snapshots.',
        'compactedMessageCount': 6,
        'summaryTokens': 9,
        'updatedAt': _t0.toIso8601String(),
      })!;
      expect(cp.snapshot, isNull);
      expect(cp.compactedMessageCount, 6);
      expect(
          cp.effectiveSnapshot.progress, ['Plain text from before snapshots.']);
    });

    test('the previous v1 JSON summary migrates every item, uncapped', () {
      final facts = [for (var i = 0; i < 12; i++) 'fact $i'];
      final v1 = jsonEncode({
        'facts': facts,
        'unresolved_questions': ['open one'],
        'decisions': ['decided one', 'decided two'],
        'references': ['ref one'],
        'task_state': ['state one'],
      });
      final snap = HandoffSnapshot.fromLegacySummary(v1);

      expect(snap.decisions, ['decided one', 'decided two']);
      expect(snap.openQuestions, ['open one']);
      expect(snap.progress.length, 14);
      expect(snap.progress.first, 'state one');
      expect(snap.progress, containsAll(facts));
      expect(snap.progress.last, 'ref one');
    });

    test('empty and malformed text never throws', () {
      expect(HandoffSnapshot.fromLegacySummary('  ').isEmpty, isTrue);
      final broken = HandoffSnapshot.fromLegacySummary('{not json at all');
      expect(broken.progress, ['{not json at all']);
    });

    test('a checkpoint without a snapshot still serializes as before', () {
      final cp = CompactionCheckpoint(
        summary: 'old',
        compactedMessageCount: 2,
        updatedAt: _t0,
      );
      expect(cp.toJson().keys, isNot(contains('snapshot')));
      final back = CompactionCheckpoint.fromRaw(cp.toJson())!;
      expect(back.snapshot, isNull);
      expect(back.summary, 'old');
    });

    test('a snapshot checkpoint round-trips and keeps summary for old apps',
        () {
      final snap = HandoffSnapshot(
        goal: 'Goal',
        decisions: const ['A'],
        progress: const ['B'],
        updatedAt: _t0,
        editedByUser: const {HandoffField.goal},
      );
      final cp = CompactionCheckpoint(
        summary: snap.renderForPrompt(),
        compactedMessageCount: 4,
        updatedAt: _t1,
        snapshot: snap,
      );
      final json = jsonDecode(jsonEncode(cp.toJson())) as Map<String, dynamic>;
      expect(json['summary'], contains('### HANDOFF'));
      expect(json['schema'], 2);

      final back = CompactionCheckpoint.fromRaw(json)!;
      expect(back.snapshot, snap);
      expect(back.snapshot!.isEdited(HandoffField.goal), isTrue);
      expect(back.compactedMessageCount, 4);
    });

    test('a snapshot the user emptied by hand still loads', () {
      final cp = CompactionCheckpoint(
        summary: '',
        compactedMessageCount: 4,
        updatedAt: _t1,
        snapshot: HandoffSnapshot(
          updatedAt: _t1,
          editedByUser: const {HandoffField.progress},
        ),
      );
      final back = CompactionCheckpoint.fromRaw(cp.toJson());
      expect(back, isNotNull);
      expect(back!.snapshot!.isEdited(HandoffField.progress), isTrue);
    });

    test('garbage in the snapshot field is ignored, not fatal', () {
      final cp = CompactionCheckpoint.fromRaw({
        'summary': 'keep me',
        'snapshot': 'not a map',
        'updatedAt': 42,
      })!;
      expect(cp.snapshot, isNull);
      expect(cp.summary, 'keep me');
    });
  });

  group('HandoffSnapshot merge', () {
    final previous = HandoffSnapshot(
      goal: 'My own goal',
      constraints: const ['No cloud'],
      decisions: const ['Use SQLite'],
      progress: const ['Old progress'],
      openQuestions: const ['Old question'],
      updatedAt: _t0,
      editedByUser: const {HandoffField.goal, HandoffField.decisions},
    );
    final incoming = HandoffSnapshot(
      goal: 'Model guess',
      constraints: const ['No cloud', 'Offline first'],
      decisions: const ['Use Hive'],
      progress: const ['New progress'],
      openQuestions: const ['New question'],
      updatedAt: _t1,
    );

    test('user-edited fields survive recompaction', () {
      final merged = previous.mergeFromCompaction(incoming, updatedAt: _t1);
      expect(merged.goal, 'My own goal');
      expect(merged.decisions, ['Use SQLite']);
      expect(merged.editedByUser, previous.editedByUser);
    });

    test('other fields update and decisions otherwise append', () {
      final merged = previous.mergeFromCompaction(incoming, updatedAt: _t1);
      expect(merged.progress, ['New progress']);
      expect(merged.openQuestions, ['New question']);
      expect(merged.constraints, ['No cloud', 'Offline first']);

      final open = previous
          .copyWith(editedByUser: const <HandoffField>{}).mergeFromCompaction(
              incoming,
              updatedAt: _t1);
      expect(open.decisions, ['Use SQLite', 'Use Hive']);
      expect(open.goal, 'Model guess');
    });

    test('an empty model answer keeps the old progress and goal', () {
      final merged = previous
          .copyWith(editedByUser: const <HandoffField>{}).mergeFromCompaction(
        HandoffSnapshot(decisions: const ['x'], updatedAt: _t1),
        updatedAt: _t1,
      );
      expect(merged.progress, ['Old progress']);
      expect(merged.goal, 'My own goal');
    });

    test('a user edit empties a section and keeps it empty', () {
      final edited = previous.withUserField(HandoffField.progress, const []);
      expect(edited.progress, isEmpty);
      expect(edited.isEdited(HandoffField.progress), isTrue);
      final merged = edited.mergeFromCompaction(incoming, updatedAt: _t1);
      expect(merged.progress, isEmpty);
    });

    test('applyUserEdit keeps the compacted turn count and flags the field',
        () {
      final cp = CompactionCheckpoint(
        summary: 'Plain legacy summary.',
        compactedMessageCount: 8,
        updatedAt: _t0,
      );
      final updated = cp.applyUserEdit(
        HandoffField.goal,
        const ['Ship it'],
        maxTokens: 300,
        now: _t1,
      );
      expect(updated.compactedMessageCount, 8);
      expect(updated.snapshot!.goal, 'Ship it');
      expect(updated.snapshot!.isEdited(HandoffField.goal), isTrue);
      expect(updated.snapshot!.progress, ['Plain legacy summary.']);
      expect(updated.summary, contains('Goal: Ship it'));
    });
  });

  group('HandoffSnapshot injection block', () {
    HandoffSnapshot big() => HandoffSnapshot(
          goal: 'g' * 400,
          constraints: [
            for (var i = 0; i < 12; i++) 'constraint $i ${'c' * 160}'
          ],
          decisions: [for (var i = 0; i < 12; i++) 'decision $i ${'d' * 160}'],
          progress: [for (var i = 0; i < 12; i++) 'progress $i ${'p' * 160}'],
          openQuestions: [
            for (var i = 0; i < 12; i++) 'question $i ${'q' * 160}'
          ],
          updatedAt: _t0,
        );

    test('uses the fixed block layout', () {
      final text = HandoffSnapshot(
        goal: 'Goal text',
        constraints: const ['C1'],
        decisions: const ['D1'],
        progress: const ['P1'],
        openQuestions: const ['Q1'],
        updatedAt: _t0,
      ).renderForPrompt();
      expect(
        text,
        '### HANDOFF\nGoal: Goal text\nConstraints:\n- C1\nDecisions:\n- D1\n'
        'Progress:\n- P1\nOpen questions:\n- Q1',
      );
    });

    test('stays within its token budget at every window size', () {
      final manager = ContextBudgetManager();
      for (final window in [512, 1024, 2048, 4096, 8192, 32768]) {
        final budget = HandoffSnapshot.tokenBudgetForWindow(window);
        final text = big().renderForPrompt(
          maxTokens: budget,
          estimateTokens: manager.estimateTokens,
        );
        expect(text, isNotEmpty, reason: 'window $window');
        expect(
          manager.estimateTokens(text),
          lessThanOrEqualTo(budget),
          reason: 'window $window',
        );
      }
    });

    test('budget is a small share of a small window', () {
      expect(HandoffSnapshot.tokenBudgetForWindow(2048), lessThan(2048 ~/ 4));
      expect(
          HandoffSnapshot.tokenBudgetForWindow(32768), lessThanOrEqualTo(480));
    });

    test('stays within budget for CJK text, which costs more per character',
        () {
      final manager = ContextBudgetManager();
      final cjk = HandoffSnapshot(
        goal: '目标' * 100,
        progress: [for (var i = 0; i < 8; i++) '进度更新内容' * 20],
        updatedAt: _t0,
      );
      const budget = 200;
      final text = cjk.renderForPrompt(
        maxTokens: budget,
        estimateTokens: manager.estimateTokens,
      );
      expect(manager.estimateTokens(text), lessThanOrEqualTo(budget));
    });

    test('a tiny budget injects nothing rather than overrun', () {
      expect(big().renderForPrompt(maxTokens: 1), isEmpty);
      expect(big().renderForPrompt(maxTokens: 0), isEmpty);
    });

    test('an empty snapshot renders nothing', () {
      expect(HandoffSnapshot.empty().renderForPrompt(), isEmpty);
    });
  });

  group('HandoffSnapshotParser', () {
    test('accepts plain JSON, fenced JSON and JSON after reasoning', () {
      final json = _snapshotJson();
      for (final raw in [
        json,
        '```json\n$json\n```',
        '<think>hmm {"a": 1}</think>\nHere you go:\n$json',
      ]) {
        final snap = HandoffSnapshotParser.parseModelOutput(raw);
        expect(snap, isNotNull, reason: raw);
        expect(snap!.goal, 'Ship the Blorple bridge');
        expect(snap.decisions, ['Use Go']);
      }
    });

    test('rejects prose, missing keys, extra keys and wrong types', () {
      for (final raw in [
        '',
        'Sorry, I cannot do that.',
        '{"goal": "x"}',
        jsonEncode({
          'goal': 'x',
          'constraints': <String>[],
          'decisions': <String>[],
          'progress': ['p'],
          'openQuestions': <String>[],
          'extra': 1,
        }),
        jsonEncode({
          'goal': 'x',
          'constraints': 'not a list',
          'decisions': <String>[],
          'progress': <String>[],
          'openQuestions': <String>[],
        }),
        '{"goal": "x", "constraints": [',
        // Valid shape but nothing in it.
        _snapshotJson(
          goal: '',
          constraints: const [],
          decisions: const [],
          progress: const [],
          openQuestions: const [],
        ),
      ]) {
        expect(HandoffSnapshotParser.parseModelOutput(raw), isNull,
            reason: raw);
      }
    });

    test('drops secrets and bounds list and item sizes', () {
      final snap = HandoffSnapshotParser.parseModelOutput(
        _snapshotJson(
          goal: 'password is hunter2',
          progress: [
            'safe item',
            'password is hunter2',
            for (var i = 0; i < 20; i++) 'extra $i ${'x' * 400}',
          ],
        ),
        isSensitive: (text) => text.contains('hunter2'),
      )!;
      expect(snap.goal, isEmpty);
      expect(snap.progress, contains('safe item'));
      expect(snap.progress.any((p) => p.contains('hunter2')), isFalse);
      expect(snap.progress.length, HandoffSnapshot.maxItemsPerList);
      expect(
        snap.progress.every((p) => p.length <= HandoffSnapshot.maxItemChars),
        isTrue,
      );
    });

    test('the response format schema names every field', () {
      final format = HandoffSnapshotSchema.responseFormat();
      final schema = (format['json_schema'] as Map)['schema'] as Map;
      expect((schema['properties'] as Map).keys, [
        'goal',
        'constraints',
        'decisions',
        'progress',
        'openQuestions',
      ]);
    });
  });

  group('compaction through GenerationPipeline', () {
    late _MemoryRepository repo;
    late _ScriptedBackend backend;

    GenerationPipeline pipeline() => GenerationPipeline(
          resolveInference: (_) async => backend,
          summaryRepository: repo,
        );

    Future<GenerationResult> run({String id = 'conv-1'}) {
      return pipeline().complete(
        ChatRequest(modelId: 'test-model', messages: _turns(8)),
        options: GenerationOptions(
          contextLength: 4096,
          conversationId: id,
          forceCompaction: true,
          enableMemory: false,
        ),
      );
    }

    setUp(() {
      repo = _MemoryRepository();
      backend = _ScriptedBackend();
    });

    test('stores a snapshot and injects the HANDOFF block', () async {
      backend.snapshotReply = _snapshotJson();
      final result = await run();

      final stored = repo.checkpoints['conv-1']!;
      expect(stored.snapshot, isNotNull);
      expect(stored.snapshot!.goal, 'Ship the Blorple bridge');
      expect(stored.summary, startsWith('### HANDOFF'));
      expect(stored.compactedMessageCount, greaterThan(0));
      expect(result.rollingSummary, startsWith('### HANDOFF'));

      final reply = backend.requests.last;
      expect(reply.responseFormat, isNull);
      expect(
        reply.messages.first.content,
        startsWith('Rolling conversation summary:\n### HANDOFF'),
      );
      // The snapshot request asked for the schema and no reasoning.
      final ask = backend.requests.firstWhere(backend.wasSnapshotRequest);
      expect(ask.enableThinking, isFalse);
    });

    test('bad model JSON falls back to the old summary prompt', () async {
      backend
        ..snapshotReply = 'I think the user likes bridges.'
        ..legacyReply = jsonEncode({
          'facts': ['Legacy fact'],
          'unresolved_questions': ['Legacy question'],
          'decisions': ['Legacy decision'],
          'references': <String>[],
          'task_state': ['Legacy task'],
        });
      await run();

      final stored = repo.checkpoints['conv-1']!;
      expect(stored.snapshot, isNotNull);
      expect(stored.snapshot!.decisions, ['Legacy decision']);
      expect(stored.snapshot!.openQuestions, ['Legacy question']);
      expect(stored.snapshot!.progress, ['Legacy task', 'Legacy fact']);
      expect(
        backend.requests.where(backend.wasSnapshotRequest).length,
        1,
      );
      expect(
        backend.requests
            .where((r) => (r.systemPrompt ?? '').startsWith('Summarize'))
            .length,
        1,
      );
    });

    test('bad JSON and a failed fallback truncates instead of crashing',
        () async {
      backend
        ..snapshotReply = 'nope'
        ..legacyReply = 'also nope';
      final result = await run();
      expect(result.text, 'ok');
      expect(repo.checkpoints['conv-1']?.snapshot, isNull);
    });

    test('an old plain checkpoint keeps injecting its text until recompaction',
        () async {
      repo.checkpoints['conv-1'] = CompactionCheckpoint(
        summary: 'Old plain summary of turns one to two.',
        compactedMessageCount: 2,
        updatedAt: _t0,
      );
      backend.snapshotReply = _snapshotJson();
      final result = await pipeline().complete(
        ChatRequest(modelId: 'test-model', messages: _turns(4)),
        options: const GenerationOptions(
          contextLength: 4096,
          conversationId: 'conv-1',
          enableMemory: false,
        ),
      );
      expect(result.text, 'ok');
      expect(backend.requests.any(backend.wasSnapshotRequest), isFalse);
      expect(
        backend.requests.last.messages.first.content,
        contains('Old plain summary of turns one to two.'),
      );
      expect(repo.checkpoints['conv-1']!.snapshot, isNull);
    });

    test('a legacy checkpoint is migrated and folded in on recompaction',
        () async {
      repo.checkpoints['conv-1'] = CompactionCheckpoint(
        summary: 'Old plain summary of turns one to two.',
        compactedMessageCount: 2,
        updatedAt: _t0,
      );
      backend.snapshotReply = _snapshotJson();
      await run();

      final ask = backend.requests.firstWhere(backend.wasSnapshotRequest);
      expect(
        ask.messages.single.content,
        contains('Old plain summary of turns one to two.'),
      );
      expect(repo.checkpoints['conv-1']!.snapshot, isNotNull);
    });

    test('user-edited fields survive a recompaction through the pipeline',
        () async {
      backend.snapshotReply = _snapshotJson();
      await run();

      final edited = repo.checkpoints['conv-1']!.applyUserEdit(
        HandoffField.goal,
        const ['My goal, not the model\'s'],
        maxTokens: 300,
      );
      repo.checkpoints['conv-1'] = edited;

      backend.snapshotReply = _snapshotJson(
        goal: 'A different goal',
        progress: const ['Second round progress'],
      );
      await run();

      final after = repo.checkpoints['conv-1']!.snapshot!;
      expect(after.goal, 'My goal, not the model\'s');
      expect(after.progress, ['Second round progress']);
      expect(after.isEdited(HandoffField.goal), isTrue);
    });

    test('the injected block respects the window budget', () async {
      backend.snapshotReply = _snapshotJson(
        progress: [for (var i = 0; i < 8; i++) 'progress $i ${'p' * 170}'],
        decisions: [for (var i = 0; i < 8; i++) 'decision $i ${'d' * 170}'],
      );
      await run();
      final manager = ContextBudgetManager();
      final injected = backend.requests.last.messages.first.content
          .replaceFirst('Rolling conversation summary:\n', '');
      expect(
        manager.estimateTokens(injected),
        lessThanOrEqualTo(HandoffSnapshot.tokenBudgetForWindow(4096)),
      );
    });
  });
}
