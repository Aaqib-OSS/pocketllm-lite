import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/domain/models/tool_call_record.dart';

void main() {
  test('MCP tools show their own name, not the internal registered name', () {
    const id = 'mcp__ed349989__ask_wiki_question';
    expect(ToolCallRecord.readableToolName(id), 'ask_wiki_question');
    expect(ToolCallRecord.defaultFamilyLabel(id), 'MCP server');
    expect(
      ToolCallRecord.buildHumanSummary(id, const {},
          status: ToolCallStatus.success),
      'Used ask_wiki_question',
    );
    expect(ToolCallRecord.readableToolName('calculator'), 'calculator');
  });
}
