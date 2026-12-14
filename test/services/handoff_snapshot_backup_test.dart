import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/features/chat/domain/models/handoff_snapshot.dart';
import 'package:pocketllm_lite/services/context_compactor.dart';
import 'package:pocketllm_lite/services/storage_rolling_summary_repository.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

void main() {
  const prefix = AppConstants.rollingSummaryPrefixKey;
  late Directory directory;
  late StorageService storage;
  late StorageRollingSummaryRepository repo;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('pocketllm-handoff-');
    storage = StorageService();
    await storage.init(testPath: directory.path);
    repo = StorageRollingSummaryRepository(storage);
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Map<String, dynamic> viaJson(Map<String, dynamic> data) =>
      jsonDecode(jsonEncode(data)) as Map<String, dynamic>;

  test('a snapshot checkpoint survives backup and restore', () async {
    final snapshot = HandoffSnapshot(
      goal: 'Ship it',
      decisions: const ['Use Go'],
      progress: const ['Server written'],
      updatedAt: DateTime.utc(2026, 12, 1),
      editedByUser: const {HandoffField.goal},
    );
    await repo.saveCheckpoint(
      'chat-a',
      CompactionCheckpoint(
        summary: snapshot.renderForPrompt(),
        compactedMessageCount: 6,
        updatedAt: DateTime.utc(2026, 12, 1),
        snapshot: snapshot,
      ),
    );

    final backup = viaJson(storage.exportBackupData());
    await storage.deleteSetting('${prefix}chat-a');
    expect(await repo.loadCheckpoint('chat-a'), isNull);

    await storage.restoreBackupDataAtomically(backup);

    final restored = (await repo.loadCheckpoint('chat-a'))!;
    expect(restored.compactedMessageCount, 6);
    expect(restored.snapshot, snapshot);
    expect(restored.snapshot!.isEdited(HandoffField.goal), isTrue);
  });

  test('an old plain-text summary in a backup still restores', () async {
    final backup = {
      'settings': {'${prefix}chat-b': 'Plain summary from a backup.'},
    };
    await storage.restoreBackupDataAtomically(backup);

    final restored = (await repo.loadCheckpoint('chat-b'))!;
    expect(restored.snapshot, isNull);
    expect(
        restored.effectiveSnapshot.progress, ['Plain summary from a backup.']);
  });

  test('a checkpoint map without a snapshot restores as before', () async {
    await storage.restoreBackupDataAtomically({
      'settings': {
        '${prefix}chat-c': {
          'summary': 'Older checkpoint',
          'compactedMessageCount': 4,
          'summaryTokens': 5,
          'updatedAt': DateTime.utc(2026, 11).toIso8601String(),
        },
      },
    });
    final restored = (await repo.loadCheckpoint('chat-c'))!;
    expect(restored.compactedMessageCount, 4);
    expect(restored.snapshot, isNull);
  });

  test('a malformed summary entry in a backup is skipped, not stored',
      () async {
    await storage.restoreBackupDataAtomically({
      'settings': {
        '${prefix}chat-d': {'nonsense': true},
        '${prefix}chat-e': 12,
      },
    });
    expect(await repo.loadCheckpoint('chat-d'), isNull);
    expect(storage.getSetting('${prefix}chat-e'), isNull);
  });
}
