import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/model_picker_chip.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/presentation/widgets/agent_consent_sheet.dart';
import 'package:pocketllm_lite/features/code/presentation/widgets/permission_mode_sheet.dart';

void main() {
  group('Cloud Agents & Unified Model Picker UI', () {
    testWidgets(
      'PermissionModeSheet hides Bypass all and shows non-OS-sandbox disclosure for cloud agents',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showPermissionModeSheet(
                      context,
                      currentMode: CodePermissionMode.manual,
                      isCloudAgent: true,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('Manual'), findsOneWidget);
        expect(find.text('Plan'), findsOneWidget);
        expect(find.text('Build'), findsOneWidget);
        expect(find.text('Bypass all'), findsNothing);
        expect(
          find.textContaining('not an OS sandbox'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AgentConsentSheet displays Leaves this phone and vendor disclosure for Claude Agent',
      (tester) async {
        bool? result;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await showAgentConsentSheet(
                      context,
                      engine: CodeEngineKind.claude,
                    );
                  },
                  child: const Text('Consent'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Consent'));
        await tester.pumpAndSettle();

        expect(find.text('Enable Claude Agent?'), findsOneWidget);
        expect(find.textContaining('Leaves this phone'), findsOneWidget);
        expect(find.textContaining('ANTHROPIC_API_KEY'), findsOneWidget);
        // Never use "Claude Code" in user-facing UI
        expect(find.textContaining('Claude Code'), findsNothing);

        await tester.tap(find.text('I understand'));
        await tester.pumpAndSettle();
        expect(result, isTrue);
      },
    );

    testWidgets(
      'ModelPickerChip groups models by provider, shows Leaves this phone, reasoning chips, and ChatGPT plan disclosure',
      (tester) async {
        String? selectedReasoning;
        final models = [
          UnifiedModel(
            id: 'qwen3-1.7b',
            name: 'Qwen3 1.7B',
            isLocal: true,
            size: 1024 * 1024 * 1200,
            backend: 'llamacpp',
            providerId: 'local',
            providerLabel: 'On this device',
            engine: 'local',
            leavesDevice: false,
          ),
          UnifiedModel(
            id: 'chatgpt_plan::gpt-5.2',
            name: 'GPT-5.2',
            isLocal: false,
            size: 0,
            backend: 'chatgpt_plan',
            providerId: 'chatgpt_plan',
            providerLabel: 'ChatGPT plan',
            engine: 'chatgpt_plan',
            leavesDevice: true,
            reasoningLevels: const ['low', 'medium', 'high'],
            defaultReasoning: 'medium',
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ModelPickerChip(
                models: models,
                selectedId: 'chatgpt_plan::gpt-5.2',
                activeLoadedId: null,
                selectedReasoningLevel: 'medium',
                onSelected: (_) {},
                onGetModels: () {},
                onReasoningLevelSelected: (lvl) => selectedReasoning = lvl,
                onManageChatGptUsage: () {},
              ),
            ),
          ),
        );

        await tester.tap(find.text('GPT-5.2'));
        await tester.pumpAndSettle();

        expect(find.text('On this device'), findsOneWidget);
        expect(find.text('ChatGPT plan'), findsOneWidget);
        expect(find.text('Leaves this phone'), findsOneWidget);
        expect(find.text('Using ChatGPT plan'), findsOneWidget);
        expect(find.text('Manage usage'), findsOneWidget);

        await tester.tap(find.text('high'));
        await tester.pumpAndSettle();
        expect(selectedReasoning, 'high');
      },
    );
  });
}
