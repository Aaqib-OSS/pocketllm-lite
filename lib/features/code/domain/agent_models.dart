/// Domain models for cloud coding agents driven through the loopback bridge
/// (Antigravity via ACP, pi via JSONL RPC, Codex via app-server, and
/// Claude Agent via API key).
enum CodeEngineKind {
  local,
  agy,
  pi,
  codex,
  claude;

  String get wireId => switch (this) {
        CodeEngineKind.local => 'local',
        CodeEngineKind.agy => 'agy',
        CodeEngineKind.pi => 'pi',
        CodeEngineKind.codex => 'codex',
        CodeEngineKind.claude => 'claude',
      };

  /// Display name shown in the UI.
  ///
  /// Legal rule: always use "Claude Agent", never "Claude Code".
  String get displayName => switch (this) {
        CodeEngineKind.local => 'Local model',
        CodeEngineKind.agy => 'Antigravity',
        CodeEngineKind.pi => 'pi',
        CodeEngineKind.codex => 'Codex',
        CodeEngineKind.claude => 'Claude Agent',
      };

  String get shortLabel => switch (this) {
        CodeEngineKind.local => 'Local',
        CodeEngineKind.agy => 'Antigravity',
        CodeEngineKind.pi => 'pi',
        CodeEngineKind.codex => 'Codex',
        CodeEngineKind.claude => 'Claude Agent',
      };

  String get vendorName => switch (this) {
        CodeEngineKind.local => 'On this phone',
        CodeEngineKind.agy => 'Google Antigravity',
        CodeEngineKind.pi => 'pi (your chosen provider)',
        CodeEngineKind.codex => 'OpenAI',
        CodeEngineKind.claude => 'Anthropic (API key)',
      };

  bool get isCloudAgent => this != CodeEngineKind.local;

  bool get isCloud => isCloudAgent;

  bool get requires64Bit => switch (this) {
        CodeEngineKind.agy ||
        CodeEngineKind.codex ||
        CodeEngineKind.claude =>
          true,
        CodeEngineKind.local || CodeEngineKind.pi => false,
      };

  String get dataSettingsUrl => switch (this) {
        CodeEngineKind.local => '',
        CodeEngineKind.agy => 'https://antigravity.google/terms',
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
        CodeEngineKind.pi =>
          'Prompts, files pi reads, and tool outputs leave this phone to whichever provider you signed in to inside pi. Blorple sets PI_OFFLINE=1 and attaches a mandatory permission gate in Manual mode, but cannot block provider logging.',
        CodeEngineKind.codex =>
          'Prompts, workspace files Codex reads, and command outputs leave this phone to OpenAI under your OpenAI/ChatGPT data settings. Blorple never reads your Codex login files.',
        CodeEngineKind.claude =>
          'Claude Agent uses your own Anthropic API key (never a Claude.ai subscription login). Prompts, files, and tool outputs leave this phone to Anthropic under API terms. Non-essential traffic switches are set, but prompts still go to Anthropic.',
      };

  static CodeEngineKind fromWire(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'agy':
      case 'antigravity':
        return CodeEngineKind.agy;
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
  notInstalled,
  unsupportedArch,
  bridgeOffline,
  bridgeOutdated;

  String get badgeLabel => switch (this) {
        BridgeAgentAvailability.ready => 'Ready',
        BridgeAgentAvailability.signInRequired => 'Sign in',
        BridgeAgentAvailability.apiKeyRequired => 'API key',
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

  const AgentPlanEntry({
    required this.content,
    this.priority = 'medium',
    this.status = 'pending',
  });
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
