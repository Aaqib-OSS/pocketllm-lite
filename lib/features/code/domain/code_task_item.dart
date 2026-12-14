import 'dart:convert';

import 'code_models.dart';

/// Maximum UTF-8 bytes kept in memory per mirrored agent command output buffer.
const int kCodeTaskOutputCapBytes = 512 * 1024;

/// Maximum mirrored agent commands retained per paired device.
const int kMaxAgentTasksPerDevice = 100;

/// Origin of a task listed in Background Tasks.
enum CodeTaskSource {
  bridgeJob,
  acp,
  codex,
  claude,
  pi;

  static CodeTaskSource fromEngine(CodeEngineKind engine) => switch (engine) {
        CodeEngineKind.local => CodeTaskSource.bridgeJob,
        CodeEngineKind.agy ||
        CodeEngineKind.opencode ||
        CodeEngineKind.gemini ||
        CodeEngineKind.qwen =>
          CodeTaskSource.acp,
        CodeEngineKind.codex => CodeTaskSource.codex,
        CodeEngineKind.claude => CodeTaskSource.claude,
        CodeEngineKind.pi => CodeTaskSource.pi,
      };
}

/// Execution lifecycle state of a Background Tasks entry.
enum CodeTaskStatus {
  running,
  completed,
  failed,
  stopped,
  interrupted,
  unknown;

  bool get isRunning => this == CodeTaskStatus.running;

  static CodeTaskStatus fromBridgeStatus(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'running':
        return CodeTaskStatus.running;
      case 'stopped':
      case 'cancelled':
      case 'canceled':
        return CodeTaskStatus.stopped;
      case 'failed':
      case 'error':
        return CodeTaskStatus.failed;
      case 'interrupted':
        return CodeTaskStatus.interrupted;
      case 'unknown':
        return CodeTaskStatus.unknown;
      default:
        return CodeTaskStatus.completed;
    }
  }

  static CodeTaskStatus fromAgentToolStatus(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'pending':
      case 'in_progress':
      case 'running':
        return CodeTaskStatus.running;
      case 'failed':
      case 'error':
        return CodeTaskStatus.failed;
      case 'cancelled':
      case 'canceled':
      case 'stopped':
      case 'declined':
        return CodeTaskStatus.stopped;
      case 'interrupted':
        return CodeTaskStatus.interrupted;
      case 'unknown':
        return CodeTaskStatus.unknown;
      default:
        return CodeTaskStatus.completed;
    }
  }
}

/// Honest stop capability for a running task.
///
/// - [exact]: stops only this command (bridge `/v1/jobs/{id}/stop`, Codex
///   `thread/backgroundTerminals/terminate`, or ACP v2 `terminal/cancel`).
/// - [turn]: stops the agent's active turn (`engine.cancel()`), shown as
///   "Stop turn" with confirmation.
/// - [none]: cannot be stopped (already finished, or detached/managed).
enum CodeTaskStopMode {
  exact,
  turn,
  none,
}

/// Trims [text] from the start so its UTF-8 encoding stays within [maxBytes]
/// without splitting a multi-byte UTF-8 sequence.
({String text, bool truncated}) capTaskOutput(
  String text, {
  int maxBytes = kCodeTaskOutputCapBytes,
}) {
  if (maxBytes <= 0) {
    return (text: '', truncated: text.isNotEmpty);
  }
  // Each UTF-16 code unit encodes to at most 3 UTF-8 bytes (a surrogate pair
  // of 2 code units encodes to 4 bytes <= 6), so this fast-path avoids
  // allocating a UTF-8 buffer for normal outputs.
  if (text.length * 3 <= maxBytes) {
    return (text: text, truncated: false);
  }
  final bytes = utf8.encode(text);
  if (bytes.length <= maxBytes) {
    return (text: text, truncated: false);
  }
  var start = bytes.length - maxBytes;
  // Skip UTF-8 continuation bytes (10xxxxxx) so we begin on a valid code point.
  while (start < bytes.length && (bytes[start] & 0xC0) == 0x80) {
    start++;
  }
  return (
    text: utf8.decode(bytes.sublist(start), allowMalformed: true),
    truncated: true,
  );
}

/// Unified model for both bridge `/v1/exec` jobs and mirrored cloud-agent
/// command executions displayed in Background Tasks.
class CodeTaskItem {
  final String id;
  final String deviceId;
  final String? deviceName;
  final ShellBackendType? backend;
  final CodeTaskSource source;
  final CodeEngineKind? agentKind;
  final String? agentId;
  final String sessionId;
  final String? toolCallId;
  final String? externalProcessId;
  final String title;
  final String command;
  final String cwd;
  final CodeTaskStatus status;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final int? durationMs;
  final int? exitCode;
  final String output;
  final bool outputTruncated;
  final CodeTaskStopMode stopMode;
  final bool isBackgroundManaged;
  final BridgeJobInfo? bridgeJob;
  final String? model;
  final String? subagentName;
  final String? subagentSeed;

  const CodeTaskItem({
    required this.id,
    required this.deviceId,
    this.deviceName,
    this.backend,
    required this.source,
    this.agentKind,
    this.agentId,
    required this.sessionId,
    this.toolCallId,
    this.externalProcessId,
    required this.title,
    required this.command,
    this.cwd = '',
    required this.status,
    required this.startedAt,
    this.finishedAt,
    this.durationMs,
    this.exitCode,
    this.output = '',
    this.outputTruncated = false,
    required this.stopMode,
    this.isBackgroundManaged = false,
    this.bridgeJob,
    this.model,
    this.subagentName,
    this.subagentSeed,
  });

  bool get hasSubagentIdentity =>
      (subagentSeed != null && subagentSeed!.trim().isNotEmpty) ||
      (subagentName != null && subagentName!.trim().isNotEmpty);

  bool get isRunning => status.isRunning;

  bool get isBridgeJob => source == CodeTaskSource.bridgeJob;

  bool get isAgentCommand => source != CodeTaskSource.bridgeJob;

  String get displayTitle {
    final cmd = command.trim();
    if (cmd.isNotEmpty) return cmd;
    final t = title.trim();
    if (t.isNotEmpty) return t;
    return 'Shell command';
  }

  String get elapsedLabel {
    final int totalSec;
    if (isRunning) {
      totalSec = DateTime.now()
          .toUtc()
          .difference(startedAt.toUtc())
          .inSeconds
          .clamp(0, 86400 * 7);
    } else if (durationMs != null && durationMs! >= 0) {
      totalSec = (durationMs! / 1000).round().clamp(0, 86400 * 7);
    } else if (finishedAt != null) {
      totalSec = finishedAt!
          .toUtc()
          .difference(startedAt.toUtc())
          .inSeconds
          .clamp(0, 86400 * 7);
    } else {
      totalSec = 0;
    }
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return mins > 0 ? '${mins}m ${secs}s' : '${secs}s';
  }

  static String agentTaskId({
    required String deviceId,
    required String sessionId,
    required String toolCallId,
  }) =>
      'agent:$deviceId:$sessionId:$toolCallId';

  static String bridgeTaskId(BridgeJobInfo job) =>
      'bridge:${job.deviceId}:${job.id}';

  factory CodeTaskItem.fromBridgeJob(BridgeJobInfo job) {
    final status = CodeTaskStatus.fromBridgeStatus(job.status);
    return CodeTaskItem(
      id: bridgeTaskId(job),
      deviceId: job.deviceId,
      deviceName: job.deviceName,
      backend: job.backend,
      source: CodeTaskSource.bridgeJob,
      sessionId: job.sessionId,
      title: job.title,
      command: job.command,
      cwd: job.cwd,
      status: status,
      startedAt: job.startedAt,
      finishedAt: job.finishedAt,
      durationMs: job.durationMs,
      exitCode: job.exitCode,
      stopMode:
          status.isRunning ? CodeTaskStopMode.exact : CodeTaskStopMode.none,
      bridgeJob: job,
      model: job.model,
      subagentName: job.subagentName,
      subagentSeed: job.seed,
    );
  }

  CodeTaskItem withAppendedOutput(
    String chunk, {
    int maxBytes = kCodeTaskOutputCapBytes,
  }) {
    if (chunk.isEmpty) return this;
    final capped = capTaskOutput('$output$chunk', maxBytes: maxBytes);
    return copyWith(
      output: capped.text,
      outputTruncated: outputTruncated || capped.truncated,
    );
  }

  CodeTaskItem withReplacedOutput(
    String fullOutput, {
    int maxBytes = kCodeTaskOutputCapBytes,
  }) {
    final capped = capTaskOutput(fullOutput, maxBytes: maxBytes);
    return copyWith(
      output: capped.text,
      outputTruncated: capped.truncated,
    );
  }

  CodeTaskItem copyWith({
    String? deviceName,
    ShellBackendType? backend,
    String? externalProcessId,
    String? title,
    String? command,
    String? cwd,
    CodeTaskStatus? status,
    DateTime? finishedAt,
    bool clearFinishedAt = false,
    int? durationMs,
    int? exitCode,
    String? output,
    bool? outputTruncated,
    CodeTaskStopMode? stopMode,
    bool? isBackgroundManaged,
    String? model,
    String? subagentName,
    String? subagentSeed,
  }) {
    return CodeTaskItem(
      id: id,
      deviceId: deviceId,
      deviceName: deviceName ?? this.deviceName,
      backend: backend ?? this.backend,
      source: source,
      agentKind: agentKind,
      agentId: agentId,
      sessionId: sessionId,
      toolCallId: toolCallId,
      externalProcessId: externalProcessId ?? this.externalProcessId,
      title: title ?? this.title,
      command: command ?? this.command,
      cwd: cwd ?? this.cwd,
      status: status ?? this.status,
      startedAt: startedAt,
      finishedAt: clearFinishedAt ? null : (finishedAt ?? this.finishedAt),
      durationMs: durationMs ?? this.durationMs,
      exitCode: exitCode ?? this.exitCode,
      output: output ?? this.output,
      outputTruncated: outputTruncated ?? this.outputTruncated,
      stopMode: stopMode ?? this.stopMode,
      isBackgroundManaged: isBackgroundManaged ?? this.isBackgroundManaged,
      bridgeJob: bridgeJob,
      model: model ?? this.model,
      subagentName: subagentName ?? this.subagentName,
      subagentSeed: subagentSeed ?? this.subagentSeed,
    );
  }
}
