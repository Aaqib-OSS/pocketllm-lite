import 'code_models.dart';

/// Context Blorple gives a coding agent at the start of each session, so it
/// knows it runs on the user's phone, in which shell, in which folder, and
/// with which tools.
String agentEnvironmentBrief({
  required CodeEngineKind kind,
  required BridgeDevice device,
  required String cwd,
  required CodePermissionMode mode,
  bool fromChat = false,
}) {
  final shell = switch (device.backend) {
    ShellBackendType.termux =>
      'Termux, a Linux userland on Android (no root; prefix '
          '/data/data/com.termux/files/usr; install packages with `pkg install`; '
          'Termux:API `termux-*` commands reach device features when installed)',
    ShellBackendType.avfLinux =>
      'the Android Linux Terminal (a Debian virtual machine on the phone)',
    ShellBackendType.custom => 'a custom Blorple bridge shell',
  };
  final where = [
    if (device.name.isNotEmpty) device.name,
    if ((device.os ?? '').isNotEmpty) device.os!,
    if ((device.arch ?? '').isNotEmpty) device.arch!,
  ].join(', ');
  final approvals = mode == CodePermissionMode.bypassAll
      ? 'All your tool requests are approved automatically; the user is not '
          'asked, so take extra care with destructive actions.'
      : fromChat
          ? 'Safe tool requests are approved automatically; data-wiping '
              'commands, credential files and sensitive device APIs are refused.'
          : 'Permission mode: ${mode.title}. The user approves tool requests '
              'in the app when the mode asks for it.';
  return [
    '[Blorple context, not written by the user]',
    'You are ${kind.displayName}, started by Blorple, an Android app, '
        'through its bridge on the user\'s phone${where.isEmpty ? '' : ' ($where)'}.',
    'You run inside $shell.',
    'Working folder: $cwd. Use your own tools (shell, read, write, edit, '
        'search, web fetch) there for files, commands and checks.',
    if (fromChat)
      'The user is talking to you from Blorple\'s chat screen, not a code '
          'editor: answer conversationally and use tools when the request '
          'needs them. A TOOLS list below holds extra tools of the app, such as '
          'reminders and connectors: use its JSON format only for those, and '
          'your own tools as usual for everything else.',
    approvals,
    'Reply in the user\'s language.',
  ].join('\n');
}
