import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/chat_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/quick_decision_sheet.dart';
import 'package:pocketllm_lite/providers/model_manager_provider.dart';
import 'package:pocketllm_lite/services/decision/quick_decision_service.dart';
import 'package:pocketllm_lite/services/inference_service.dart';

class _StubChatNotifier extends ChatNotifier {
  _StubChatNotifier(this._selectedModel);

  final String _selectedModel;

  @override
  ChatState build() => ChatState(
        messages: const [],
        isGenerating: false,
        selectedModel: _selectedModel,
      );
}

class _StubModelManagerNotifier extends ModelManagerNotifier {
  _StubModelManagerNotifier(this._state);

  final ModelManagerState _state;

  @override
  ModelManagerState build() => _state;
}

class _StubInferenceService implements InferenceService {
  _StubInferenceService(this.reply);

  final String reply;

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    yield ChatToken(text: reply);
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

Widget _wrapSheet({
  required String selectedModel,
  required List<UnifiedModel> models,
  String? activeLoadedId,
  String reply =
      '{"answer": true, "confidence": 0.82, "reason": "Looks solid."}',
}) {
  return ProviderScope(
    overrides: [
      chatProvider.overrideWith(() => _StubChatNotifier(selectedModel)),
      modelManagerProvider.overrideWith(
        () => _StubModelManagerNotifier(
          ModelManagerState(models: const {}, activeLoadedId: activeLoadedId),
        ),
      ),
      unifiedModelsProvider.overrideWith((ref) async => models),
      quickDecisionServiceProvider.overrideWithValue(
        QuickDecisionService.forService(_StubInferenceService(reply)),
      ),
    ],
    child: MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6750A4)),
      ),
      home: const Scaffold(
        body: QuickDecisionSheet(),
      ),
    ),
  );
}

void main() {
  testWidgets('shows Choose a model first when no model is available',
      (tester) async {
    await tester.pumpWidget(
      _wrapSheet(selectedModel: 'llama3', models: const []),
    );
    await tester.pumpAndSettle();

    expect(find.text('Choose a model first.'), findsOneWidget);
    expect(find.text('Decide'), findsNothing);
  });

  testWidgets('runs yesNo decision and displays verdict card with model name',
      (tester) async {
    final model = UnifiedModel(
      id: 'qwen3-1.7b',
      name: 'Qwen3 1.7B',
      isLocal: true,
      size: 1024,
      backend: 'local',
    );

    await tester.pumpWidget(
      _wrapSheet(
        selectedModel: model.id,
        models: [model],
        reply:
            '{"answer": true, "confidence": 0.82, "reason": "Matches your goals."}',
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('quick_decision_question_field')),
      'Should I refactor now?',
    );
    await tester.pump();

    await tester.tap(find.text('Decide'));
    await tester.pumpAndSettle();

    expect(
        find.byKey(const Key('quick_decision_verdict_card')), findsOneWidget);
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('82%'), findsOneWidget);
    expect(find.text('Matches your goals.'), findsOneWidget);
    expect(find.text('Qwen3 1.7B'), findsOneWidget);
  });

  testWidgets('supports pickOne options from 2 to 6 and renders score verdict',
      (tester) async {
    final model = UnifiedModel(
      id: 'qwen3-1.7b',
      name: 'Qwen3 1.7B',
      isLocal: true,
      size: 1024,
      backend: 'local',
    );

    await tester.pumpWidget(
      _wrapSheet(
        selectedModel: model.id,
        models: [model],
        reply: '{"score": 7, "confidence": 0.65, "reason": "Good balance."}',
      ),
    );
    await tester.pumpAndSettle();

    // Switch to Pick one and test adding/removing options (2..6).
    await tester.tap(find.text('Pick one'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('quick_decision_option_0')), findsOneWidget);
    expect(find.byKey(const Key('quick_decision_option_1')), findsOneWidget);
    expect(find.byKey(const Key('quick_decision_add_option')), findsOneWidget);

    for (var i = 0; i < 4; i++) {
      await tester.ensureVisible(
        find.byKey(const Key('quick_decision_add_option')),
      );
      await tester.tap(find.byKey(const Key('quick_decision_add_option')));
      await tester.pump();
    }
    expect(find.byKey(const Key('quick_decision_option_5')), findsOneWidget);
    expect(find.byKey(const Key('quick_decision_add_option')), findsNothing);

    await tester.tap(find.byKey(const Key('quick_decision_remove_option_5')));
    await tester.pump();
    expect(find.byKey(const Key('quick_decision_add_option')), findsOneWidget);

    // Switch to Score and run decision.
    await tester.ensureVisible(find.text('Score'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Score'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('quick_decision_question_field')),
      'How ready is this release?',
    );
    await tester.pump();

    await tester.tap(find.text('Decide'));
    await tester.pumpAndSettle();

    expect(find.text('7 / 10'), findsOneWidget);
    expect(find.text('65%'), findsOneWidget);
    expect(find.text('Good balance.'), findsOneWidget);
  });
}
