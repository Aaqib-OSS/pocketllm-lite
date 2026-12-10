import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/code/domain/agent_models.dart';

void main() {
  test('drops only the agent\'s own name in front of a model title', () {
    const k = CodeEngineKind.opencode;
    expect(k.modelTitle('OpenCode/Big Pickle'), 'Big Pickle');
    expect(k.modelTitle('opencode/DeepSeek V4.1 Flash Free'),
        'DeepSeek V4.1 Flash Free');
    expect(k.modelTitle('Anthropic/Claude Sonnet 5.5'),
        'Anthropic/Claude Sonnet 5.5');
    expect(k.modelTitle('OpenCode/'), 'OpenCode/');
    expect(CodeEngineKind.claude.modelTitle('Sonnet 5.5'), 'Sonnet 5.5');
  });
}
