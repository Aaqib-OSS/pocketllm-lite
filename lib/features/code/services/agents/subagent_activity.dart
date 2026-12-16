import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/code_providers.dart';
import '../bridge_client.dart';

/// One thing a sub-agent did: a tool it called, or a message it wrote.
class SubagentStep {
  const SubagentStep({
    required this.kind,
    required this.status,
    required this.label,
  });

  /// The tool's name (`read`, `bash`, `task`, ...), or `text` for a message.
  final String kind;

  /// `pending`, `running`, `completed` or `error`. Empty for a message.
  final String status;

  /// What the tool was called on, or the message itself.
  final String label;

  bool get isMessage => kind == 'text';

  /// This step started a sub-agent of its own; [label] is that agent's name.
  bool get isSubagent => kind == 'task';

  bool get isRunning => status == 'running' || status == 'pending';
}

/// The command that reads what the sub-agent named [description] has done.
///
/// OpenCode keeps each sub-agent as a child session titled
/// `<description> (@<type> subagent)`. The description is written by a model,
/// so it only reaches the shell and the query as hex.
String subagentActivityCommand(String description) {
  final hex = utf8
      .encode(description)
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  // The bridge caps command output at 12,000 characters: newest 45 parts,
  // labels cut short.
  final query = 'select json_group_array(json_array(k, s, l)) from ('
      "select * from (select coalesce(data->>'tool', data->>'type') k, "
      "coalesce(data->'state'->>'status', '') s, "
      'substr(coalesce('
      "case when data->>'tool' = 'task' "
      "then data->'state'->'input'->>'description' end, "
      "nullif(data->'state'->>'title', ''), "
      "data->'state'->'input'->>'description', "
      "data->'state'->'input'->>'command', "
      "data->'state'->'input'->>'filePath', "
      "data->'state'->'input'->>'pattern', "
      "data->>'text', ''), 1, 140) l, "
      'time_created c from part where session_id = ('
      'select id from session where parent_id is not null and title like '
      "cast(x'$hex' as text) || ' (@%' order by time_created desc limit 1) "
      "and data->>'type' in ('tool', 'text') "
      'order by c desc limit 45) order by c)';
  // On Termux, OpenCode usually lives inside a proot-distro container, where
  // the bridge launches it too. The query travels as an argument, so it is
  // never re-parsed by the inner shell.
  const inside =
      r'''PATH="$HOME/.opencode/bin:$HOME/.local/bin:$PATH" opencode db "$1" --format tsv''';
  return 'q="$query"; '
      'if command -v opencode >/dev/null 2>&1; '
      r'''then opencode db "$q" --format tsv; '''
      'else for d in debian ubuntu; do '
      "proot-distro login \$d -- bash -lc '$inside' _ "
      r'''"$q" 2>/dev/null && break; done; fi''';
}

/// Reads the output of [subagentActivityCommand], or returns null when it is
/// not a list of steps.
List<SubagentStep>? parseSubagentSteps(String output) {
  final start = output.indexOf('[');
  final end = output.lastIndexOf(']');
  if (start < 0 || end < start) return null;
  try {
    final rows = jsonDecode(output.substring(start, end + 1));
    if (rows is! List) return null;
    return [
      for (final row in rows)
        if (row is List && row.length == 3 && row[0] is String)
          SubagentStep(
            kind: row[0] as String,
            status: '${row[1] ?? ''}',
            label: '${row[2] ?? ''}'.trim(),
          ),
    ];
  } on FormatException {
    return null;
  }
}

typedef SubagentStepsLoader = Future<List<SubagentStep>?> Function(
  String description,
);

/// Loads a sub-agent's steps from the paired device. Null means they could
/// not be read (no device, not OpenCode, or an older OpenCode).
final subagentStepsLoaderProvider = Provider<SubagentStepsLoader>((ref) {
  return (description) async {
    final device = ref.read(codeDevicesProvider).activeDevice;
    if (device == null || description.isEmpty) return null;
    try {
      final token = await ref
          .read(codeDevicesProvider.notifier)
          .tokenForDevice(device.id);
      if (token == null || token.isEmpty) return null;
      final result = await ref.read(localBridgeClientProvider).execCommand(
            device: device,
            token: token,
            command: subagentActivityCommand(description),
            title: subagentActivityJobTitle,
            timeoutSeconds: 30,
          );
      return parseSubagentSteps(result.output);
    } catch (_) {
      return null;
    }
  };
});
