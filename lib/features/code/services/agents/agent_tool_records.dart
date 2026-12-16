import '../../../chat/domain/models/tool_call_record.dart';
import '../../domain/agent_models.dart';

/// Returns [records] with the step described by [event] added or updated.
List<ToolCallRecord> upsertAgentToolRecord(
  List<ToolCallRecord> records,
  AgentToolCallEvent event, {
  required String appName,
}) {
  final status = switch (event.status) {
    'completed' => ToolCallStatus.success,
    'failed' => ToolCallStatus.failed,
    'cancelled' => ToolCallStatus.cancelled,
    _ => ToolCallStatus.running,
  };
  final updated = List<ToolCallRecord>.of(records);
  final index = updated.indexWhere((r) => r.id == event.id);
  if (index < 0) {
    updated.add(
      ToolCallRecord(
        id: event.id,
        toolName: event.toolName,
        appName: appName,
        humanSummary: event.title.isNotEmpty ? event.title : event.toolName,
        status: status,
        arguments: event.input,
        rawOutput: event.output,
        outputSummary: event.output,
        error: event.error,
        diffPath: event.diffPath,
        diffOldText: event.diffOldText,
        diffNewText: event.diffNewText,
        startedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    return updated;
  }
  final prev = updated[index];
  final output = event.output == null
      ? prev.rawOutput
      : (event.appendOutput
          ? '${prev.rawOutput ?? ''}${event.output!}'
          : event.output);
  updated[index] = prev.copyWith(
    humanSummary: event.title.isNotEmpty ? event.title : prev.humanSummary,
    status: status,
    arguments: event.input.isNotEmpty ? event.input : prev.arguments,
    rawOutput: output,
    outputSummary: output,
    error: event.error ?? prev.error,
    diffPath: event.diffPath ?? prev.diffPath,
    diffOldText: event.diffOldText ?? prev.diffOldText,
    diffNewText: event.diffNewText ?? prev.diffNewText,
    clearPermissionOptions: true,
  );
  return updated;
}
