import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/services/agents/claude_agent_engine.dart';

void main() {
  test('the title carries the full model name', () {
    final fable = claudeModelLabel(
      'Fable',
      'Fable 5.2 · Most capable for your hardest tasks',
    );
    expect(fable.name, 'Fable 5.2');
    expect(fable.description, 'Most capable for your hardest tasks');
  });

  test('Default names the model it resolves to', () {
    final d = claudeModelLabel(
      'Default (recommended)',
      'Opus 5.5 · Best for everyday, complex tasks',
    );
    expect(d.name, 'Default (Opus 5.5)');
    expect(d.description, 'Best for everyday, complex tasks');
  });

  test('plain descriptions are left alone', () {
    final m = claudeModelLabel('Sonnet', 'Use the default model');
    expect(m.name, 'Sonnet');
    expect(m.description, 'Use the default model');
  });

  test('reasoning labels', () {
    expect(formatReasoningLevel('xhigh'), 'X-High');
    expect(formatReasoningLevel('medium'), 'Medium');
  });

  test('models cached by an older build get full names, once', () {
    const old = [
      AgentModelOption(
        id: 'default',
        name: 'Default (recommended)',
        providerId: 'agent:claude',
        providerLabel: 'Claude Agent',
        engine: CodeEngineKind.claude,
        description: 'Opus 5.5 · Best for everyday, complex tasks',
      ),
      AgentModelOption(
        id: 'haiku',
        name: 'Haiku',
        providerId: 'agent:claude',
        providerLabel: 'Claude Agent',
        engine: CodeEngineKind.claude,
        description: 'Haiku 5.5 · Fastest for quick answers',
      ),
    ];
    final once = relabelClaudeModels(old);
    expect(once.map((m) => m.name), ['Default (Opus 5.5)', 'Haiku 5.5']);
    expect(once.last.description, 'Fastest for quick answers');
    final twice = relabelClaudeModels(once);
    expect(twice.map((m) => m.name), ['Default (Opus 5.5)', 'Haiku 5.5']);
  });
}
