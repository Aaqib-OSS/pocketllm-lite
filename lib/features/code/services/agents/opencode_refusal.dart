/// OpenCode says nothing over ACP when a model provider refuses it for a usage
/// limit: it schedules a retry, often an hour or more out, and the turn looks
/// like it is loading forever. The refusal is only in OpenCode's log.
library;

/// The command that prints the last failed model call of [sessionId], or null
/// when the id is not safe to put in a command.
String? opencodeRefusalCommand(String sessionId) {
  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(sessionId)) return null;
  // The id is followed by a space in the log, so one id never matches another
  // that starts the same way. `grep .` fails on no output, which moves the
  // loop on to the next container.
  const script =
      r'''grep -h "stream error" "${XDG_DATA_HOME:-$HOME/.local/share}"/opencode/log/*.log 2>/dev/null | grep -F "session.id=$1 " | tail -n 1 | grep .''';
  return "s='$script'; "
      'if command -v opencode >/dev/null 2>&1; '
      'then sh -c "\$s" _ $sessionId; '
      'else for d in debian ubuntu; do '
      'proot-distro login \$d -- bash -lc "\$s" _ $sessionId 2>/dev/null '
      '&& break; done; fi';
}

final _usageLimit = RegExp(
  r'usage limit|free usage|quota|insufficient|credit balance|payment required',
  caseSensitive: false,
);

/// What to tell the user if [logLine] is a usage-limit refusal logged after
/// [since]. Null for anything else, including errors OpenCode gets past on its
/// own by retrying.
String? opencodeRefusalMessage(String logLine, {required DateTime since}) {
  final stamp = RegExp(r'timestamp=(\S+)').firstMatch(logLine)?.group(1);
  final at = stamp == null ? null : DateTime.tryParse(stamp);
  if (at == null || at.isBefore(since)) return null;
  final error = RegExp(r'error\.error="([^"]*)"').firstMatch(logLine)?.group(1);
  if (error == null || !_usageLimit.hasMatch(error)) return null;
  if (error.toLowerCase().contains('free usage')) {
    return "OpenCode's free usage limit is reached. Pick another model or "
        'provider, try again later, or subscribe at https://opencode.ai/go';
  }
  final reason = error.replaceFirst(RegExp(r'^\w+Error:\s*'), '');
  return 'The model provider refused OpenCode: $reason';
}
