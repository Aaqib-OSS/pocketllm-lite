import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/features/chat/domain/models/handoff_snapshot.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/handoff_snapshot_card.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/services/context_compactor.dart';
import 'package:pocketllm_lite/services/storage_rolling_summary_repository.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _MemoryStorage extends StorageService {
  final Map<String, dynamic> values = <String, dynamic>{};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      values.containsKey(key) ? values[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    values[key] = value;
  }
}

void main() {
  late _MemoryStorage storage;
  const conversationId = 'chat-42';
  final key = '${AppConstants.rollingSummaryPrefixKey}$conversationId';

  Future<void> pumpCard(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(storage)],
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(404, 840),
            disableAnimations: true,
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: HandoffSnapshotCard(
                  conversationId: conversationId,
                  windowTokens: 4096,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() => storage = _MemoryStorage());

  testWidgets('shows nothing before the chat has been compacted',
      (tester) async {
    await pumpCard(tester);
    expect(find.text('Snapshot'), findsNothing);
    expect(find.byKey(const ValueKey('handoff-row-goal')), findsNothing);
  });

  testWidgets('an old plain summary appears under Progress', (tester) async {
    storage.values[key] = 'Plain summary from an older version.';
    await pumpCard(tester);

    expect(find.text('Snapshot'), findsOneWidget);
    for (final title in [
      'Goal',
      'Constraints',
      'Decisions',
      'Progress',
      'Open questions',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    // Progress holds the one migrated entry.
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('editing a section saves it flagged and keeps the rest',
      (tester) async {
    final repo = StorageRollingSummaryRepository(storage);
    await repo.saveCheckpoint(
      conversationId,
      CompactionCheckpoint(
        summary: '### HANDOFF\nGoal: Model goal',
        compactedMessageCount: 6,
        updatedAt: DateTime.utc(2026, 12, 1),
        snapshot: HandoffSnapshot(
          goal: 'Model goal',
          decisions: const ['Use Go'],
          updatedAt: DateTime.utc(2026, 12, 1),
        ),
      ),
    );
    await pumpCard(tester);

    await tester.tap(find.byKey(const ValueKey('handoff-row-goal')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Model goal'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'My goal');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final saved = (await repo.loadCheckpoint(conversationId))!;
    expect(saved.compactedMessageCount, 6);
    expect(saved.snapshot!.goal, 'My goal');
    expect(saved.snapshot!.isEdited(HandoffField.goal), isTrue);
    expect(saved.snapshot!.isEdited(HandoffField.decisions), isFalse);
    expect(saved.snapshot!.decisions, ['Use Go']);
    expect(saved.summary, contains('Goal: My goal'));
  });

  testWidgets('cancelling the editor changes nothing', (tester) async {
    storage.values[key] = 'Plain summary.';
    await pumpCard(tester);

    await tester.tap(find.byKey(const ValueKey('handoff-row-progress')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Something else');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(storage.values[key], 'Plain summary.');
  });
}
