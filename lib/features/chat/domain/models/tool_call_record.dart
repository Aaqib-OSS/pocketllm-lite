import 'dart:convert';

import '../../../../services/local_app_connector_service.dart';

enum ToolCallStatus {
  running,
  awaitingConfirmation,
  success,
  failed,
  blocked,
  cancelled,
}

class ToolCallRecord {
  final String id;
  final String toolName;
  final String? connectorId;
  final String? packageName;
  final String? appName;
  final String humanSummary;
  final ToolCallStatus status;
  final Map<String, dynamic> arguments;
  final String? outputSummary;
  final String? rawOutput;
  final String? error;
  final int? durationMs;

  /// When the call started (epoch milliseconds), for calls that show a timer.
  final int? startedAtMs;
  final String? targetPersonaId;
  final String? targetAvatarSeed;
  final String? targetName;
  final String? targetModel;
  final String? subagentSeed;
  final String? diffPath;
  final String? diffOldText;
  final String? diffNewText;
  final List<Map<String, dynamic>>? permissionOptions;

  /// The service this call was meant to change something in.
  final String? writesTo;

  const ToolCallRecord({
    required this.id,
    required this.toolName,
    this.connectorId,
    this.packageName,
    this.appName,
    required this.humanSummary,
    required this.status,
    this.arguments = const {},
    this.outputSummary,
    this.rawOutput,
    this.error,
    this.durationMs,
    this.startedAtMs,
    this.targetPersonaId,
    this.targetAvatarSeed,
    this.targetName,
    this.targetModel,
    this.subagentSeed,
    this.diffPath,
    this.diffOldText,
    this.diffNewText,
    this.permissionOptions,
    this.writesTo,
  });

  /// Services where a change was tried in one reply and none went through.
  /// A small model can fill in a call wrongly and then answer as if it had
  /// worked, so the app says it. A call the person declined is not listed.
  static Set<String> unsavedIn(List<ToolCallRecord> calls) {
    final failed = <String>{};
    final saved = <String>{};
    for (final call in calls) {
      final service = call.writesTo;
      if (service == null) continue;
      if (call.status == ToolCallStatus.success) saved.add(service);
      if (call.status == ToolCallStatus.failed ||
          call.status == ToolCallStatus.blocked) {
        failed.add(service);
      }
    }
    return failed.difference(saved);
  }

  bool get isDone =>
      status == ToolCallStatus.success ||
      status == ToolCallStatus.failed ||
      status == ToolCallStatus.blocked ||
      status == ToolCallStatus.cancelled;

  bool get isError =>
      status == ToolCallStatus.failed ||
      status == ToolCallStatus.blocked ||
      status == ToolCallStatus.cancelled;

  bool get hasDiff =>
      (diffPath != null && diffPath!.isNotEmpty) ||
      diffNewText != null ||
      diffOldText != null;

  /// A sub-agent started by a coding agent (OpenCode's `task`, Claude's
  /// `Task`). ACP reports these as ordinary tool calls of kind `think`, so
  /// they are recognised by their arguments.
  bool get isSubagentRun {
    if (status == ToolCallStatus.awaitingConfirmation) return false;
    if (arguments['subagent_type'] is String) return true;
    final name = toolName.toLowerCase();
    return arguments['prompt'] is String &&
        arguments['description'] is String &&
        (name == 'task' || name == 'think' || name == 'agent');
  }

  static final _imageGeneration = RegExp(
    r'generat\w*[\s_-]+(an?[\s_-]+)?image|image[\s_-]*gen',
    caseSensitive: false,
  );

  /// A call that is drawing a picture right now.
  bool get isGeneratingImage =>
      status == ToolCallStatus.running &&
      !isSubagentRun &&
      (_imageGeneration.hasMatch(toolName) ||
          _imageGeneration.hasMatch(humanSummary));

  bool get hasSubagentIdentity =>
      (subagentSeed != null && subagentSeed!.trim().isNotEmpty) ||
      (targetName != null && targetName!.trim().isNotEmpty) ||
      (targetModel != null && targetModel!.trim().isNotEmpty) ||
      (toolName == 'handoff_persona' &&
          targetPersonaId != null &&
          targetPersonaId!.trim().isNotEmpty);

  String get subtitle {
    if (appName != null && appName!.trim().isNotEmpty) return appName!.trim();
    return defaultFamilyLabel(toolName);
  }

  ToolCallRecord copyWith({
    String? connectorId,
    String? packageName,
    String? appName,
    String? humanSummary,
    ToolCallStatus? status,
    Map<String, dynamic>? arguments,
    String? outputSummary,
    String? rawOutput,
    String? error,
    int? durationMs,
    String? targetPersonaId,
    String? targetAvatarSeed,
    String? targetName,
    String? targetModel,
    String? subagentSeed,
    String? diffPath,
    String? diffOldText,
    String? diffNewText,
    List<Map<String, dynamic>>? permissionOptions,
    bool clearPermissionOptions = false,
  }) {
    return ToolCallRecord(
      id: id,
      toolName: toolName,
      connectorId: connectorId ?? this.connectorId,
      packageName: packageName ?? this.packageName,
      appName: appName ?? this.appName,
      humanSummary: humanSummary ?? this.humanSummary,
      status: status ?? this.status,
      arguments: arguments ?? this.arguments,
      outputSummary: outputSummary ?? this.outputSummary,
      rawOutput: rawOutput ?? this.rawOutput,
      error: error ?? this.error,
      durationMs: durationMs ?? this.durationMs,
      startedAtMs: startedAtMs,
      targetPersonaId: targetPersonaId ?? this.targetPersonaId,
      targetAvatarSeed: targetAvatarSeed ?? this.targetAvatarSeed,
      targetName: targetName ?? this.targetName,
      targetModel: targetModel ?? this.targetModel,
      subagentSeed: subagentSeed ?? this.subagentSeed,
      diffPath: diffPath ?? this.diffPath,
      diffOldText: diffOldText ?? this.diffOldText,
      diffNewText: diffNewText ?? this.diffNewText,
      permissionOptions: clearPermissionOptions
          ? null
          : (permissionOptions ?? this.permissionOptions),
      writesTo: writesTo,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'toolName': toolName,
        if (connectorId != null) 'connectorId': connectorId,
        if (packageName != null) 'packageName': packageName,
        if (appName != null) 'appName': appName,
        'humanSummary': humanSummary,
        'status': status.name,
        'arguments': arguments,
        if (outputSummary != null) 'outputSummary': outputSummary,
        if (rawOutput != null) 'rawOutput': rawOutput,
        if (error != null) 'error': error,
        if (durationMs != null) 'durationMs': durationMs,
        if (startedAtMs != null) 'startedAtMs': startedAtMs,
        if (targetPersonaId != null) 'targetPersonaId': targetPersonaId,
        if (targetAvatarSeed != null) 'targetAvatarSeed': targetAvatarSeed,
        if (targetName != null) 'targetName': targetName,
        if (targetModel != null) 'targetModel': targetModel,
        if (subagentSeed != null) 'subagentSeed': subagentSeed,
        if (diffPath != null) 'diffPath': diffPath,
        if (diffOldText != null) 'diffOldText': diffOldText,
        if (diffNewText != null) 'diffNewText': diffNewText,
        if (permissionOptions != null && permissionOptions!.isNotEmpty)
          'permissionOptions': permissionOptions,
        if (writesTo != null) 'writesTo': writesTo,
      };

  String encode() => jsonEncode(toJson());

  static ToolCallRecord? tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      final id = map['id'] as String?;
      final toolName = map['toolName'] as String?;
      final humanSummary = map['humanSummary'] as String?;
      if (id == null || toolName == null || humanSummary == null) return null;
      final rawStatus = map['status'] as String?;
      final status = ToolCallStatus.values.firstWhere(
        (s) => s.name == rawStatus,
        orElse: () => ToolCallStatus.success,
      );
      final rawArgs = map['arguments'];
      final rawPermOpts = map['permissionOptions'];
      return ToolCallRecord(
        id: id,
        toolName: toolName,
        connectorId: map['connectorId'] as String?,
        writesTo: map['writesTo'] as String?,
        packageName: map['packageName'] as String?,
        appName: map['appName'] as String?,
        humanSummary: humanSummary,
        status: status,
        arguments:
            rawArgs is Map ? Map<String, dynamic>.from(rawArgs) : const {},
        outputSummary: map['outputSummary'] as String?,
        rawOutput: map['rawOutput'] as String?,
        error: map['error'] as String?,
        durationMs: (map['durationMs'] as num?)?.toInt(),
        startedAtMs: (map['startedAtMs'] as num?)?.toInt(),
        targetPersonaId: map['targetPersonaId'] as String?,
        targetAvatarSeed: map['targetAvatarSeed'] as String?,
        targetName: map['targetName'] as String?,
        targetModel: map['targetModel'] as String?,
        subagentSeed: map['subagentSeed'] as String?,
        diffPath: map['diffPath'] as String?,
        diffOldText: map['diffOldText'] as String?,
        diffNewText: map['diffNewText'] as String?,
        permissionOptions: rawPermOpts is List
            ? [
                for (final item in rawPermOpts)
                  if (item is Map) Map<String, dynamic>.from(item),
              ]
            : null,
      );
    } catch (_) {
      return null;
    }
  }

  /// The name to show for a tool: an MCP tool's own name, without the
  /// internal `mcp__<server>__` prefix it is registered under.
  static String readableToolName(String toolName) {
    final mcp = RegExp(r'^mcp__[^_]+__(.+)$').firstMatch(toolName);
    return mcp?.group(1) ?? toolName;
  }

  static String defaultFamilyLabel(String toolName) {
    if (toolName.startsWith('mcp__')) return 'MCP server';
    switch (toolName) {
      case 'device_telemetry':
      case 'system_info':
        return 'Device Info';
      case 'calculator':
        return 'Calculator';
      case 'clipboard':
      case 'read_clipboard':
        return 'Clipboard';
      case 'notes':
        return 'Notes';
      case 'reminders':
        return 'Reminders';
      case 'local_rag_search':
        return 'Knowledge Base';
      case 'handoff_persona':
        return 'Handoff';
      case 'list_calendar_events':
      case 'create_calendar_event':
        return 'Calendar';
      case 'draft_sms':
      case 'read_sms':
      case 'send_sms':
        return 'Messages';
      case 'set_alarm':
      case 'set_timer':
        return 'Clock';
      case 'search_contacts':
        return 'Contacts';
      case 'project_chat_search':
      case 'project_chat_read':
        return 'Project';
      case 'folder_search':
      case 'folder_read':
      case 'folder_write':
        return 'Files';
      case 'draft_email':
        return 'Email';
      case 'search_maps':
        return 'Maps';
      case 'dial_number':
        return 'Phone';
      case 'open_app':
        return 'Apps';
      case 'web_search':
        return 'Web Search';
      case 'fetch_url':
        return 'Web Page';
      case 'wikipedia_search':
        return 'Wikipedia';
      case 'arxiv_search':
        return 'arXiv';
      case 'open_url':
        return 'Browser';
      case 'shell_exec':
        return 'Shell';
      case 'workspace_write':
        return 'Write File';
      case 'workspace_read':
        return 'Read File';
      case 'surface_artifact':
        return 'Artifact';
      case 'load_skill':
        return 'Skills';
      case 'find_tools':
        return 'Tool Discovery';
      default:
        return toolName;
    }
  }

  static String buildHumanSummary(
    String toolName,
    Map<String, dynamic> args, {
    required ToolCallStatus status,
    String? appName,
  }) {
    final running = status == ToolCallStatus.running;
    final waiting = status == ToolCallStatus.awaitingConfirmation;
    final failed = status == ToolCallStatus.failed ||
        status == ToolCallStatus.blocked ||
        status == ToolCallStatus.cancelled;

    String? str(String key) {
      final v = args[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
      return null;
    }

    final resolvedApp = appName ?? defaultFamilyLabel(toolName);
    switch (toolName) {
      case 'list_calendar_events':
        if (running) return 'Checking $resolvedApp...';
        if (failed) return 'Could not read $resolvedApp';
        return 'Checked $resolvedApp events';
      case 'create_calendar_event':
        final title = str('title') ?? 'meeting';
        final start = str('start');
        final when = start != null ? ' for $start' : '';
        if (running) return 'Creating $title$when...';
        if (waiting) return 'Create $title$when?';
        if (failed) return 'Failed to create $title';
        return 'Created $title$when';
      case 'set_alarm':
        final h = args['hour'];
        final m = args['minute'];
        final time = (h is num && m is num)
            ? '${h.toInt().toString().padLeft(2, '0')}:${m.toInt().toString().padLeft(2, '0')}'
            : 'alarm';
        if (running) return 'Opening alarm for $time...';
        if (waiting) return 'Set alarm for $time?';
        if (failed) return 'Could not set alarm';
        return 'Set alarm for $time';
      case 'set_timer':
        final secs = (args['seconds'] as num?)?.toInt();
        final label = secs != null
            ? (secs >= 60 ? '${(secs / 60).round()}m timer' : '${secs}s timer')
            : 'timer';
        if (running) return 'Starting $label...';
        if (waiting) return 'Start $label?';
        if (failed) return 'Could not set timer';
        return 'Started $label';
      case 'draft_sms':
      case 'send_sms':
        final num = str('number') ?? 'contact';
        if (toolName == 'send_sms') {
          if (running) return 'Sending SMS to $num...';
          if (waiting) return 'Send SMS to $num?';
          if (failed) return 'SMS to $num failed';
          return 'Sent SMS to $num';
        }
        if (running) return 'Preparing SMS to $num...';
        if (waiting) return 'Open SMS draft to $num?';
        if (failed) return 'Could not draft SMS';
        return 'Opened SMS draft to $num';
      case 'read_sms':
        if (running) return 'Reading recent messages...';
        if (waiting) return 'Read recent SMS messages?';
        if (failed) return 'Could not read SMS';
        return 'Read recent messages';
      case 'draft_email':
        final to = str('recipient') ?? 'recipient';
        if (running) return 'Drafting email to $to...';
        if (waiting) return 'Draft email to $to?';
        if (failed) return 'Could not draft email';
        return 'Prepared email to $to';
      case 'project_chat_search':
        final q = str('query');
        final what = q == null ? 'project chats' : 'project chats for "$q"';
        if (running) return 'Searching $what...';
        if (failed) return 'Project chat search failed';
        return 'Searched $what';
      case 'project_chat_read':
        // The model may pass an id, which says nothing to a reader.
        if (running) return 'Reading a project chat...';
        if (failed) return 'Could not read the chat';
        return 'Read a project chat';
      case 'folder_search':
        final q = str('query');
        final what = q == null ? 'your folders' : 'your folders for "$q"';
        if (running) return 'Searching $what...';
        if (failed) return 'Folder search failed';
        return 'Searched $what';
      case 'folder_read':
        final file = (str('path') ?? 'file').split('/').last;
        if (running) return 'Reading $file...';
        if (failed) return 'Could not read $file';
        return 'Read $file';
      case 'folder_write':
        final path = str('path') ?? 'file';
        if (running) return 'Saving $path...';
        if (waiting) {
          return switch (str('mode')) {
            'replace' => 'Rewrite $path?',
            'append' => 'Add to $path?',
            _ => 'Save $path?',
          };
        }
        if (failed) return 'Could not save $path';
        return 'Saved $path';
      case 'search_contacts':
        final q = str('query') ?? 'contacts';
        if (running) return 'Searching contacts for "$q"...';
        if (failed) return 'Contacts lookup failed';
        return 'Searched contacts for "$q"';
      case 'device_telemetry':
      case 'system_info':
        if (running) return 'Reading device status...';
        if (failed) return 'Could not read device status';
        return 'Read device status';
      case 'calculator':
        final expr = str('expression') ?? 'expression';
        if (running) return 'Calculating $expr...';
        if (failed) return 'Calculation failed';
        return 'Calculated $expr';
      case 'notes':
        final title = str('title') ?? 'note';
        if (running) return 'Saving note "$title"...';
        if (waiting) return 'Save note "$title"?';
        if (failed) return 'Could not save note';
        return 'Saved note "$title"';
      case 'reminders':
        final title = str('title') ?? 'reminder';
        if (running) return 'Scheduling "$title"...';
        if (waiting) return 'Schedule reminder "$title"?';
        if (failed) return 'Could not schedule reminder';
        return 'Scheduled reminder "$title"';
      case 'clipboard':
        if (running) return 'Copying to clipboard...';
        if (waiting) return 'Copy text to clipboard?';
        if (failed) return 'Could not copy to clipboard';
        return 'Copied to clipboard';
      case 'read_clipboard':
        if (running) return 'Reading clipboard...';
        if (waiting) return 'Read system clipboard?';
        if (failed) return 'Could not read clipboard';
        return 'Read clipboard';
      case 'local_rag_search':
        final q = str('query') ?? 'documents';
        if (running) return 'Searching documents for "$q"...';
        if (failed) return 'Document search failed';
        return 'Searched documents for "$q"';
      case 'handoff_persona':
        final target = str('persona_id') ?? 'assistant';
        if (running) return 'Delegating to $target...';
        if (failed) return 'Handoff to $target failed';
        return 'Delegated to $target';
      case 'web_search':
        final q = str('query') ?? 'query';
        if (running) return 'Searching the web for "$q"...';
        if (waiting) return 'Search the web for "$q"?';
        if (failed) return 'Web search failed';
        return 'Searched the web for "$q"';
      case 'wikipedia_search':
        final q = str('query') ?? 'query';
        if (running) return 'Searching Wikipedia for "$q"...';
        if (waiting) return 'Search Wikipedia for "$q"?';
        if (failed) return 'Wikipedia search failed';
        return 'Searched Wikipedia for "$q"';
      case 'arxiv_search':
        final q = str('query') ?? 'query';
        if (running) return 'Searching arXiv for "$q"...';
        if (waiting) return 'Search arXiv for "$q"?';
        if (failed) return 'arXiv search failed';
        return 'Searched arXiv for "$q"';
      case 'fetch_url':
        final url = str('url') ?? 'page';
        if (running) return 'Reading $url...';
        if (waiting) return 'Read $url?';
        if (failed) return 'Could not read the page';
        return 'Read $url';
      case 'open_url':
        final url = str('url') ?? 'link';
        if (running) return 'Opening $url...';
        if (waiting) return 'Open $url?';
        if (failed) return 'Blocked opening link';
        return 'Opened $url';
      case 'search_maps':
        final q = str('query') ?? 'place';
        if (running) return 'Searching maps for "$q"...';
        if (waiting) return 'Open maps for "$q"?';
        if (failed) return 'Could not open maps';
        return 'Searched maps for "$q"';
      case 'dial_number':
        final num = str('number') ?? 'number';
        if (running) return 'Opening dialer for $num...';
        if (waiting) return 'Open dialer for $num?';
        if (failed) return 'Could not open dialer';
        return 'Opened dialer for $num';
      case 'open_app':
        final app = str('app') ?? 'app';
        final search = str('search');
        final what = search == null || search.isEmpty
            ? app
            : '$app and search "$search"';
        if (running) return 'Opening $app...';
        if (waiting) return 'Open $what?';
        if (failed) return 'Could not open $app';
        return 'Opened $app';
      case 'shell_exec':
        final title = str('title');
        final cmd = title ?? str('command') ?? 'command';
        final shortCmd = cmd.length > 48 ? '${cmd.substring(0, 48)}…' : cmd;
        final bg = args['background'] == true;
        // A model's title already says what happens ("Run tests"), so it takes
        // no verb of ours; a bare command does.
        String named(String verb) =>
            title == null ? '$verb $shortCmd' : '$verb: $shortCmd';
        if (waiting) return title == null ? 'Run $shortCmd?' : '$shortCmd?';
        if (bg && running) return 'Started background: $shortCmd';
        if (running) return title == null ? 'Running $shortCmd' : shortCmd;
        if (status == ToolCallStatus.cancelled) return named('Declined');
        if (status == ToolCallStatus.blocked) return named('Blocked');
        if (failed) return 'Command failed: $shortCmd';
        if (bg) return 'Watching background: $shortCmd';
        return title == null ? 'Ran $shortCmd' : shortCmd;
      case 'workspace_write':
        final p = str('path') ?? 'file';
        if (waiting) return 'Write $p?';
        if (running) return 'Writing $p...';
        if (failed) return 'Could not write $p';
        return 'Wrote $p';
      case 'workspace_read':
        final p = str('path') ?? 'file';
        if (running) return 'Reading $p...';
        if (failed) return 'Could not read $p';
        return 'Read $p';
      case 'surface_artifact':
        final p = str('path') ?? 'artifact';
        if (running) return 'Loading $p...';
        if (failed) return 'Could not load $p';
        return 'Attached $p';
      case 'load_skill':
        final skill = str('skill_id') ?? '';
        if (running) return 'Opening the skill $skill...';
        if (failed) return 'Could not open the skill $skill';
        return 'Opened the skill $skill';
      case 'find_tools':
        final q = str('query') ?? 'tools';
        if (running) return 'Finding tools for "$q"...';
        if (failed) return 'Could not search tools';
        return 'Found tools for "$q"';
      default:
        final name = readableToolName(toolName);
        if (waiting) return 'Use $name?';
        if (status == ToolCallStatus.cancelled) return '$name cancelled';
        return running ? 'Running $name...' : 'Used $name';
    }
  }

  static String? connectorFor(String toolName) =>
      LocalAppConnectorService.connectorForTool(toolName);
}
