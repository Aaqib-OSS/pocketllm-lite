/// Domain models for cloud coding agents driven through the loopback bridge
/// (Antigravity, OpenCode, Gemini CLI, and Qwen Code via ACP; pi via JSONL RPC;
/// Codex via app-server; Claude Agent via API key).
enum CodeEngineKind {
  local,
  agy,
  opencode,
  gemini,
  qwen,
  pi,
  codex,
  claude;

  String get wireId => switch (this) {
        CodeEngineKind.local => 'local',
        CodeEngineKind.agy => 'agy',
        CodeEngineKind.opencode => 'opencode',
        CodeEngineKind.gemini => 'gemini',
        CodeEngineKind.qwen => 'qwen',
        CodeEngineKind.pi => 'pi',
        CodeEngineKind.codex => 'codex',
        CodeEngineKind.claude => 'claude',
      };

  /// Display name shown in the UI.
  ///
  /// Legal rule: always use "Claude Agent", never "Claude Code".
  String get displayName => switch (this) {
        CodeEngineKind.local => 'Local',
        CodeEngineKind.agy => 'Antigravity',
        CodeEngineKind.opencode => 'OpenCode',
        CodeEngineKind.gemini => 'Gemini CLI',
        CodeEngineKind.qwen => 'Qwen Code',
        CodeEngineKind.pi => 'pi',
        CodeEngineKind.codex => 'Codex',
        CodeEngineKind.claude => 'Claude Agent',
      };

  /// A model title without the agent's own name in front: OpenCode reports
  /// "OpenCode/Big Pickle", and the list is already grouped under OpenCode.
  /// Other providers' prefixes ("Anthropic/…") stay, since they say where the
  /// model runs.
  String modelTitle(String name) {
    for (final prefix in {displayName, shortLabel}) {
      final head = '$prefix/';
      if (name.length > head.length &&
          name.toLowerCase().startsWith(head.toLowerCase())) {
        return name.substring(head.length).trim();
      }
    }
    return name;
  }

  String get shortLabel => switch (this) {
        CodeEngineKind.local => 'Local',
        CodeEngineKind.agy => 'Antigravity',
        CodeEngineKind.opencode => 'OpenCode',
        CodeEngineKind.gemini => 'Gemini',
        CodeEngineKind.qwen => 'Qwen',
        CodeEngineKind.pi => 'pi',
        CodeEngineKind.codex => 'Codex',
        CodeEngineKind.claude => 'Claude Agent',
      };

  String get vendorName => switch (this) {
        CodeEngineKind.local => 'On this phone',
        CodeEngineKind.agy => 'Google Antigravity',
        CodeEngineKind.opencode => 'OpenCode (your chosen provider)',
        CodeEngineKind.gemini => 'Google Gemini CLI',
        CodeEngineKind.qwen => 'Qwen Code',
        CodeEngineKind.pi => 'pi (your chosen provider)',
        CodeEngineKind.codex => 'OpenAI',
        CodeEngineKind.claude => 'Anthropic (API key)',
      };

  /// Official downloaded logo asset path for each cloud coding engine.
  String? get logoAsset => switch (this) {
        CodeEngineKind.local => null,
        CodeEngineKind.agy => 'assets/agent_logos/antigravity.png',
        CodeEngineKind.opencode => 'assets/agent_logos/opencode.png',
        CodeEngineKind.gemini => 'assets/agent_logos/gemini.png',
        CodeEngineKind.qwen => 'assets/agent_logos/qwen.png',
        CodeEngineKind.pi => 'assets/agent_logos/pi.png',
        CodeEngineKind.codex => 'assets/agent_logos/openai.png',
        CodeEngineKind.claude => 'assets/agent_logos/claude.png',
      };

  /// Anchor link into the Blorple setup guide for this engine.
  String get guideUrl =>
      'https://www.blorple.app/blog/mobile-coding-agents-setup#$wireId';

  bool get isCloudAgent => this != CodeEngineKind.local;

  bool get isCloud => isCloudAgent;

  bool get requires64Bit => switch (this) {
        CodeEngineKind.agy ||
        CodeEngineKind.opencode ||
        CodeEngineKind.codex ||
        CodeEngineKind.claude =>
          true,
        CodeEngineKind.local ||
        CodeEngineKind.gemini ||
        CodeEngineKind.qwen ||
        CodeEngineKind.pi =>
          false,
      };

  String get dataSettingsUrl => switch (this) {
        CodeEngineKind.local => '',
        CodeEngineKind.agy => 'https://antigravity.google/terms',
        CodeEngineKind.opencode => 'https://opencode.ai/docs',
        CodeEngineKind.gemini =>
          'https://github.com/google-gemini/gemini-cli/blob/main/docs/tos-privacy.md',
        CodeEngineKind.qwen => 'https://github.com/QwenLM/qwen-code',
        CodeEngineKind.pi => 'https://docs.pi.dev/latest/rpc',
        CodeEngineKind.codex => 'https://chatgpt.com/#settings/DataControls',
        CodeEngineKind.claude =>
          'https://console.anthropic.com/settings/privacy',
      };

  String get consentSummary => switch (this) {
        CodeEngineKind.local =>
          'Runs locally on your device or configured server.',
        CodeEngineKind.agy =>
          'Prompts, code files Antigravity reads, and tool outputs leave this phone and are sent to Google under Antigravity terms. Blorple never reads your Google credentials and cannot disable server-side logging.',
        CodeEngineKind.opencode =>
          'Prompts, files OpenCode reads, and tool outputs leave this phone to whichever provider you configured in OpenCode (Anthropic, OpenAI, Gemini, Groq, OpenRouter, or custom). Blorple never reads your OpenCode credentials.',
        CodeEngineKind.gemini =>
          'Prompts, files Gemini CLI reads, and tool outputs leave this phone and are sent to Google under Gemini CLI terms. Blorple never reads your Google sign-in tokens.',
        CodeEngineKind.qwen =>
          'Prompts, files Qwen Code reads, and tool outputs leave this phone to Qwen or your configured OpenAI-compatible provider. Blorple never reads your Qwen credentials.',
        CodeEngineKind.pi =>
          'Prompts, files pi reads, and tool outputs leave this phone to whichever provider you signed in to inside pi. Blorple sets PI_OFFLINE=1 and attaches a mandatory permission gate in Manual mode, but cannot block provider logging.',
        CodeEngineKind.codex =>
          'Prompts, workspace files Codex reads, and command outputs leave this phone to OpenAI under your OpenAI/ChatGPT data settings. Blorple never reads your Codex login files.',
        CodeEngineKind.claude =>
          'Claude Agent uses your own Claude sign-in or Anthropic API key. Prompts, files, and tool outputs leave this phone to Anthropic. Non-essential traffic switches are set, but prompts still go to Anthropic.',
      };

  static CodeEngineKind fromWire(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'agy':
      case 'antigravity':
        return CodeEngineKind.agy;
      case 'opencode':
        return CodeEngineKind.opencode;
      case 'gemini':
      case 'gemini_cli':
        return CodeEngineKind.gemini;
      case 'qwen':
      case 'qwen_code':
        return CodeEngineKind.qwen;
      case 'pi':
        return CodeEngineKind.pi;
      case 'codex':
        return CodeEngineKind.codex;
      case 'claude':
      case 'claude_agent':
        return CodeEngineKind.claude;
      default:
        return CodeEngineKind.local;
    }
  }
}

enum BridgeAgentAvailability {
  ready,
  signInRequired,
  apiKeyRequired,
  runtimeError,
  notInstalled,
  unsupportedArch,
  bridgeOffline,
  bridgeOutdated;

  String get badgeLabel => switch (this) {
        BridgeAgentAvailability.ready => 'Ready',
        BridgeAgentAvailability.signInRequired => 'Sign in',
        BridgeAgentAvailability.apiKeyRequired => 'API key',
        BridgeAgentAvailability.runtimeError => 'Fix runtime',
        BridgeAgentAvailability.notInstalled => 'Not installed',
        BridgeAgentAvailability.unsupportedArch => '64-bit only',
        BridgeAgentAvailability.bridgeOffline => 'Bridge offline',
        BridgeAgentAvailability.bridgeOutdated => 'Update bridge',
      };

  static BridgeAgentAvailability fromWire(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'ready':
        return BridgeAgentAvailability.ready;
      case 'sign_in_required':
        return BridgeAgentAvailability.signInRequired;
      case 'api_key_required':
        return BridgeAgentAvailability.apiKeyRequired;
      case 'runtime_error':
        return BridgeAgentAvailability.runtimeError;
      case 'unsupported_arch':
        return BridgeAgentAvailability.unsupportedArch;
      default:
        return BridgeAgentAvailability.notInstalled;
    }
  }
}

class BridgeAgentDescriptor {
  final CodeEngineKind engine;
  final String name;
  final String protocol;
  final bool installed;
  final String? version;
  final String? installPath;
  final String? diagnostic;
  final BridgeAgentAvailability availability;
  final String runtime;
  final String arch;
  final bool supportedOnArch;
  final String installCommand;
  final String signInCommand;
  final String telemetryNote;
  final String docsUrl;
  final String privacyUrl;
  final List<String> allowedHosts;

  const BridgeAgentDescriptor({
    required this.engine,
    required this.name,
    required this.protocol,
    required this.installed,
    this.version,
    this.installPath,
    this.diagnostic,
    required this.availability,
    required this.runtime,
    required this.arch,
    required this.supportedOnArch,
    required this.installCommand,
    required this.signInCommand,
    required this.telemetryNote,
    required this.docsUrl,
    required this.privacyUrl,
    this.allowedHosts = const [],
  });

  factory BridgeAgentDescriptor.fromJson(Map<String, dynamic> json) {
    final engine = CodeEngineKind.fromWire(json['id'] as String?);
    final rawPath = (json['installPath'] as String?)?.trim();
    final rawDiag = (json['diagnostic'] as String?)?.trim();
    return BridgeAgentDescriptor(
      engine: engine,
      // Always normalize Claude UI naming to "Claude Agent".
      name: engine == CodeEngineKind.claude
          ? 'Claude Agent'
          : (json['name'] as String? ?? engine.displayName),
      protocol: json['protocol'] as String? ?? 'acp',
      installed: json['installed'] == true,
      version: (json['version'] as String?)?.trim().isNotEmpty == true
          ? (json['version'] as String).trim()
          : null,
      installPath: rawPath != null && rawPath.isNotEmpty ? rawPath : null,
      diagnostic: rawDiag != null && rawDiag.isNotEmpty ? rawDiag : null,
      availability: BridgeAgentAvailability.fromWire(json['state'] as String?),
      runtime: json['runtime'] as String? ?? 'native',
      arch: json['arch'] as String? ?? '',
      supportedOnArch: json['supportedOnArch'] != false,
      installCommand: json['installCommand'] as String? ?? '',
      signInCommand: json['signInCommand'] as String? ?? '',
      telemetryNote: json['telemetryNote'] as String? ?? '',
      docsUrl: json['docsUrl'] as String? ?? '',
      privacyUrl: json['privacyUrl'] as String? ?? engine.dataSettingsUrl,
      allowedHosts: (json['allowedHosts'] as List?)
              ?.whereType<String>()
              .toList(growable: false) ??
          const [],
    );
  }
}

class AgentModelOption {
  final String id;
  final String name;
  final String providerId;
  final String providerLabel;
  final CodeEngineKind engine;
  final String? description;
  final List<String> reasoningLevels;
  final String? defaultReasoning;
  final int? contextWindow;
  final bool supportsVision;

  const AgentModelOption({
    required this.id,
    required this.name,
    required this.providerId,
    required this.providerLabel,
    required this.engine,
    this.description,
    this.reasoningLevels = const [],
    this.defaultReasoning,
    this.contextWindow,
    this.supportsVision = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'providerId': providerId,
        'providerLabel': providerLabel,
        'engine': engine.wireId,
        if (description != null) 'description': description,
        'reasoningLevels': reasoningLevels,
        if (defaultReasoning != null) 'defaultReasoning': defaultReasoning,
        if (contextWindow != null) 'contextWindow': contextWindow,
        'supportsVision': supportsVision,
      };

  factory AgentModelOption.fromJson(Map<String, dynamic> json) {
    return AgentModelOption(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? (json['id'] as String? ?? ''),
      providerId: json['providerId'] as String? ?? 'agent',
      providerLabel: json['providerLabel'] as String? ?? 'Cloud Agent',
      engine: CodeEngineKind.fromWire(json['engine'] as String?),
      description: json['description'] as String?,
      reasoningLevels: (json['reasoningLevels'] as List?)
              ?.whereType<String>()
              .toList(growable: false) ??
          const [],
      defaultReasoning: json['defaultReasoning'] as String?,
      contextWindow: (json['contextWindow'] as num?)?.toInt(),
      supportsVision: json['supportsVision'] == true,
    );
  }
}

class AgentPermissionOption {
  final String optionId;
  final String label;
  final String kind; // allow_once | allow_always | reject_once | reject_always

  const AgentPermissionOption({
    required this.optionId,
    required this.label,
    required this.kind,
  });

  bool get isAllow => kind.startsWith('allow');
  bool get isReject => kind.startsWith('reject');
}

class AgentPermissionRequest {
  final String requestId;
  final String toolCallId;
  final String title;
  final String toolName;
  final String kind;
  final String? command;
  final String? path;
  final String? diffOldText;
  final String? diffNewText;
  final List<AgentPermissionOption> options;
  final Duration? timeout;

  const AgentPermissionRequest({
    required this.requestId,
    required this.toolCallId,
    required this.title,
    required this.toolName,
    this.kind = 'other',
    this.command,
    this.path,
    this.diffOldText,
    this.diffNewText,
    required this.options,
    this.timeout,
  });
}

class AgentUsageSnapshot {
  final int usedTokens;
  final int? contextWindow;
  final double? costAmount;
  final String? costCurrency;
  final String? rateLimitSummary;

  const AgentUsageSnapshot({
    required this.usedTokens,
    this.contextWindow,
    this.costAmount,
    this.costCurrency,
    this.rateLimitSummary,
  });

  double? get usageFraction {
    if (contextWindow == null || contextWindow! <= 0) return null;
    return (usedTokens / contextWindow!).clamp(0.0, 1.0);
  }
}

class AgentPlanEntry {
  final String content;
  final String priority;
  final String status; // pending | in_progress | completed
  final String? ownerSubagentId;
  final String? ownerSubagentName;
  final String? ownerSubagentModel;
  final String? ownerAvatarSeed;

  const AgentPlanEntry({
    required this.content,
    this.priority = 'medium',
    this.status = 'pending',
    this.ownerSubagentId,
    this.ownerSubagentName,
    this.ownerSubagentModel,
    this.ownerAvatarSeed,
  });

  bool get hasSubagentOwner =>
      (ownerAvatarSeed != null && ownerAvatarSeed!.trim().isNotEmpty) ||
      (ownerSubagentId != null && ownerSubagentId!.trim().isNotEmpty);
}

class AgentSlashCommand {
  final String name;
  final String? description;

  const AgentSlashCommand({required this.name, this.description});
}

sealed class AgentTurnEvent {
  const AgentTurnEvent();
}

class AgentTextDelta extends AgentTurnEvent {
  final String text;
  final String? messageId;
  const AgentTextDelta(this.text, {this.messageId});
}

class AgentThoughtDelta extends AgentTurnEvent {
  final String text;
  const AgentThoughtDelta(this.text);
}

class AgentToolCallEvent extends AgentTurnEvent {
  final String id;
  final String toolName;
  final String title;
  final String kind;
  final String status; // pending | in_progress | completed | failed | cancelled
  final Map<String, dynamic> input;
  final String? output;
  final bool appendOutput;
  final String? command;
  final String? cwd;
  final String? processId;
  final int? exitCode;
  final int? durationMs;
  final bool isBackground;
  final bool canCancelIndividually;
  final String? diffPath;
  final String? diffOldText;
  final String? diffNewText;
  final List<String> locations;
  final String? error;

  const AgentToolCallEvent({
    required this.id,
    required this.toolName,
    required this.title,
    this.kind = 'other',
    required this.status,
    this.input = const {},
    this.output,
    this.appendOutput = false,
    this.command,
    this.cwd,
    this.processId,
    this.exitCode,
    this.durationMs,
    this.isBackground = false,
    this.canCancelIndividually = false,
    this.diffPath,
    this.diffOldText,
    this.diffNewText,
    this.locations = const [],
    this.error,
  });
}

class AgentPermissionRequested extends AgentTurnEvent {
  final AgentPermissionRequest request;
  const AgentPermissionRequested(this.request);
}

class AgentPlanUpdated extends AgentTurnEvent {
  final List<AgentPlanEntry> entries;
  const AgentPlanUpdated(this.entries);
}

class AgentUsageUpdated extends AgentTurnEvent {
  final AgentUsageSnapshot usage;
  const AgentUsageUpdated(this.usage);
}

class AgentConfigUpdated extends AgentTurnEvent {
  final List<AgentModelOption> models;
  final String? currentModelId;
  final List<String> reasoningLevels;
  final String? currentReasoningLevel;
  final List<String> availableModes;
  final String? currentMode;

  const AgentConfigUpdated({
    this.models = const [],
    this.currentModelId,
    this.reasoningLevels = const [],
    this.currentReasoningLevel,
    this.availableModes = const [],
    this.currentMode,
  });
}

class AgentCommandsUpdated extends AgentTurnEvent {
  final List<AgentSlashCommand> commands;
  const AgentCommandsUpdated(this.commands);
}

class AgentHistoryGap extends AgentTurnEvent {
  final int missedBefore;
  final int lastSeq;
  const AgentHistoryGap({required this.missedBefore, required this.lastSeq});
}

/// The agent summarised its earlier context to make room.
class AgentContextCompacted extends AgentTurnEvent {
  /// Tokens in context before compacting, when the agent says.
  final int? tokensBefore;
  const AgentContextCompacted({this.tokensBefore});
}

class AgentEgressBlocked extends AgentTurnEvent {
  final String host;
  const AgentEgressBlocked(this.host);
}

class AgentNotice extends AgentTurnEvent {
  final String severity;
  final String title;
  final String? description;
  const AgentNotice({
    required this.severity,
    required this.title,
    this.description,
  });
}

class AgentTurnCompleted extends AgentTurnEvent {
  final String stopReason;
  const AgentTurnCompleted(this.stopReason);
}

class AgentProcessExited extends AgentTurnEvent {
  final int? exitCode;
  final String? message;
  const AgentProcessExited({this.exitCode, this.message});
}

class AgentErrorEvent extends AgentTurnEvent {
  final String message;
  final bool authRequired;
  const AgentErrorEvent(this.message, {this.authRequired = false});
}
