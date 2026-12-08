import '../domain/code_models.dart';

enum CommandRiskClass {
  readOnly,
  workspaceMutating,
  sensitiveTermuxApi,
  credentialAccess,
  catastrophicDestructive,
}

enum PermissionDecision {
  autoAllow,
  requireApproval,
  blockInPlanMode,
  hardBlocked,
}

class CommandSafetyAssessment {
  final CommandRiskClass riskClass;
  final PermissionDecision decision;
  final String reason;

  const CommandSafetyAssessment({
    required this.riskClass,
    required this.decision,
    required this.reason,
  });
}

/// Evaluates shell commands and file operations against the 5 Code Mode
/// permission policies and hard guardrails.
///
/// Pattern matching here is a user-facing safety guard, not an OS sandbox.
class CommandSafetyGuard {
  const CommandSafetyGuard();

  static final List<RegExp> _catastrophicPatterns = [
    // Root / home / Android sdcard recursive wipe
    RegExp(
        r'\brm\s+(-[a-zA-Z]*[rf][a-zA-Z]*\s+)+(/(\s|$|\*)|~(/|\s|$)|\$HOME|\$PREFIX|/data|/sdcard|/storage)',
        caseSensitive: false),
    RegExp(r'\brm\s+-[a-zA-Z]*r[a-zA-Z]*\s+-[a-zA-Z]*f\s+(/|~|\*)'),
    // Raw disk/partition writes & formatters
    RegExp(r'\b(mkfs(\.[a-z0-9]+)?|fdisk|parted|wipefs|shred)\b',
        caseSensitive: false),
    RegExp(r'\bdd\b.*\bof=/dev/', caseSensitive: false),
    // Fork bomb
    RegExp(r':\(\)\s*\{\s*:\s*\|\s*:\s*&\s*\}\s*;\s*:'),
    // Mass permission/ownership break on root or system
    RegExp(
        r'\b(chmod|chown)\s+(-R|--recursive)\s+\S+\s+(/(\s|$)|/data|/system|/sdcard)',
        caseSensitive: false),
    // Reboot / shutdown / factory reset
    RegExp(r'\b(reboot|shutdown|poweroff|halt|fastboot\s+erase)\b',
        caseSensitive: false),
    // Piping remote script straight to shell
    RegExp(r'\b(curl|wget)\b[^|]*\|\s*(sh|bash|zsh|python3?)\b',
        caseSensitive: false),
  ];

  static final List<RegExp> _sensitiveTermuxApiPatterns = [
    RegExp(
      r'\btermux-(sms-list|sms-send|contact-list|call-log|camera-photo|'
      r'microphone-record|clipboard-get|clipboard-set|location|telephony-|'
      r'fingerprint|keystore)\b',
      caseSensitive: false,
    ),
  ];

  /// Known credential & CLI auth directories that must NEVER be auto-allowed
  /// or silently accessed in any mode (Plan, Manual, Accept edits, Build, or
  /// Bypass all).
  static final List<RegExp> _sensitiveCredentialPatterns = [
    RegExp(
      r'(^|[\s/"\x27=:])\.(codex|claude|gemini|pi|ssh)($|[\s/"\x27:;])',
      caseSensitive: false,
    ),
    RegExp(
      r'(^|[\s/"\x27=:])\.config/blorple-bridge($|[\s/"\x27:;])',
      caseSensitive: false,
    ),
    RegExp(
      r'blorple-bridge[/\\]token($|[\s"\x27:;])',
      caseSensitive: false,
    ),
  ];

  static final List<RegExp> _readOnlyPrefixes = [
    RegExp(
      r'^\s*(ls|ll|pwd|whoami|id|uname|cat|head|tail|wc|grep|rg|find|stat|file|'
      r'du|df|free|ps|which|echo|date|git\s+(status|log|diff|branch|show)|'
      r'python3?\s+--version|node\s+-v|go\s+version|rustc\s+--version)\b',
      caseSensitive: false,
    ),
  ];

  /// Any shell operator that can chain, redirect, pipe, background, or perform
  /// command/process substitution disqualifies a command from being read-only.
  static final RegExp _unsafeReadOnlyShellOps = RegExp(
    r'(\||>|<<?|;|&&|&|\$\(|`|\r|\n|\x00)',
  );

  /// `find` actions that mutate files, execute commands, or write output files.
  static final RegExp _findMutatingActions = RegExp(
    r'(^|\s)-(delete|exec|execdir|ok|okdir|fprint0?|fprintf|fls)(\s|$)',
    caseSensitive: false,
  );

  /// Arguments that leave the session workspace (home expansion, env home/prefix,
  /// parent traversal, or absolute paths other than `/dev/null`).
  static final RegExp _outsideWorkspacePathArg = RegExp(
    r'(^|\s)["\x27]?((~|\$HOME|\$\{HOME\}|\$PREFIX|\$\{PREFIX\})(/|\s|["\x27]|$)|\.\.(/|$|\s|["\x27])|/(?!dev/null(\s|["\x27]|$)))',
  );

  /// Returns true if [input] (a command or file path) references a protected
  /// credential directory such as `~/.codex`, `~/.claude`, `~/.gemini`,
  /// `~/.pi`, `~/.ssh`, or `~/.config/blorple-bridge`.
  bool referencesSensitiveCredentialPath(String input) {
    if (input.trim().isEmpty) return false;
    final normalized = input
        .replaceAll('\\', '/')
        .replaceAll(RegExp(r'/+'), '/')
        // Defeat simple quote-splitting like ~/.co"d"ex or ~/.ssh''
        .replaceAll('"', '')
        .replaceAll("'", '');
    for (final p in _sensitiveCredentialPatterns) {
      if (p.hasMatch(normalized)) {
        return true;
      }
    }
    return false;
  }

  /// Returns true if a file [path] attempts to escape the session workspace.
  bool _isOutsideWorkspacePath(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return false;
    final normalized = trimmed.replaceAll('\\', '/');
    if (normalized.contains('\x00')) return true;
    if (normalized.startsWith('/') ||
        normalized.startsWith('~') ||
        normalized.startsWith(r'$HOME') ||
        normalized.startsWith(r'${HOME}') ||
        normalized.startsWith(r'$PREFIX') ||
        normalized.startsWith(r'${PREFIX}')) {
      return true;
    }
    final segments = normalized.split('/');
    return segments.contains('..');
  }

  bool _isSafeReadOnlyCommand(String trimmed) {
    if (trimmed.isEmpty) return false;
    if (_unsafeReadOnlyShellOps.hasMatch(trimmed)) return false;
    if (referencesSensitiveCredentialPath(trimmed)) return false;
    if (_outsideWorkspacePathArg.hasMatch(trimmed)) return false;

    final matchesPrefix = _readOnlyPrefixes.any((p) => p.hasMatch(trimmed));
    if (!matchesPrefix) return false;

    if (RegExp(r'^\s*find\b', caseSensitive: false).hasMatch(trimmed) &&
        _findMutatingActions.hasMatch(trimmed)) {
      return false;
    }

    return true;
  }

  CommandRiskClass classifyCommand(String command) {
    final trimmed = command.trim();
    if (referencesSensitiveCredentialPath(trimmed)) {
      return CommandRiskClass.credentialAccess;
    }
    for (final p in _catastrophicPatterns) {
      if (p.hasMatch(trimmed)) {
        return CommandRiskClass.catastrophicDestructive;
      }
    }
    for (final p in _sensitiveTermuxApiPatterns) {
      if (p.hasMatch(trimmed)) {
        return CommandRiskClass.sensitiveTermuxApi;
      }
    }
    if (_isSafeReadOnlyCommand(trimmed)) {
      return CommandRiskClass.readOnly;
    }
    return CommandRiskClass.workspaceMutating;
  }

  CommandSafetyAssessment evaluateTool({
    required String toolName,
    required Map<String, dynamic> arguments,
    required CodePermissionMode mode,
  }) {
    if (toolName == 'workspace_read' || toolName == 'surface_artifact') {
      final path = (arguments['path'] as String? ?? '').trim();
      if (referencesSensitiveCredentialPath(path)) {
        return const CommandSafetyAssessment(
          riskClass: CommandRiskClass.credentialAccess,
          decision: PermissionDecision.hardBlocked,
          reason:
              'Access to CLI credential and bridge token directories is blocked in all modes.',
        );
      }
      if (_isOutsideWorkspacePath(path)) {
        return CommandSafetyAssessment(
          riskClass: CommandRiskClass.workspaceMutating,
          decision: mode == CodePermissionMode.plan
              ? PermissionDecision.blockInPlanMode
              : PermissionDecision.requireApproval,
          reason: 'Paths outside the session workspace cannot be auto-allowed.',
        );
      }
      return const CommandSafetyAssessment(
        riskClass: CommandRiskClass.readOnly,
        decision: PermissionDecision.autoAllow,
        reason: 'Read-only workspace inspection.',
      );
    }

    if (toolName == 'workspace_write') {
      final path = (arguments['path'] as String? ?? '').trim();
      if (referencesSensitiveCredentialPath(path)) {
        return const CommandSafetyAssessment(
          riskClass: CommandRiskClass.credentialAccess,
          decision: PermissionDecision.hardBlocked,
          reason:
              'Writing to CLI credential or bridge token directories is blocked in all modes.',
        );
      }
      return switch (mode) {
        CodePermissionMode.plan => const CommandSafetyAssessment(
            riskClass: CommandRiskClass.workspaceMutating,
            decision: PermissionDecision.blockInPlanMode,
            reason:
                'Plan mode is read-only. Switch to Accept edits, Build, or Manual to write files.',
          ),
        CodePermissionMode.manual => const CommandSafetyAssessment(
            riskClass: CommandRiskClass.workspaceMutating,
            decision: PermissionDecision.requireApproval,
            reason: 'Manual mode requires approval before writing files.',
          ),
        CodePermissionMode.acceptEdits ||
        CodePermissionMode.build ||
        CodePermissionMode.bypassAll =>
          const CommandSafetyAssessment(
            riskClass: CommandRiskClass.workspaceMutating,
            decision: PermissionDecision.autoAllow,
            reason: 'Workspace file write allowed by current mode.',
          ),
      };
    }

    if (toolName == 'shell_exec') {
      final cmd = (arguments['command'] as String? ?? '').trim();
      final risk = classifyCommand(cmd);

      if (risk == CommandRiskClass.credentialAccess) {
        return const CommandSafetyAssessment(
          riskClass: CommandRiskClass.credentialAccess,
          decision: PermissionDecision.hardBlocked,
          reason:
              'Commands referencing CLI credentials or bridge tokens (~/.codex, ~/.claude, ~/.gemini, ~/.pi, ~/.ssh, ~/.config/blorple-bridge) are blocked in all modes.',
        );
      }

      // Even in Bypass all, catastrophic device/data destruction is ALWAYS held.
      if (risk == CommandRiskClass.catastrophicDestructive) {
        return const CommandSafetyAssessment(
          riskClass: CommandRiskClass.catastrophicDestructive,
          decision: PermissionDecision.requireApproval,
          reason:
              'Potentially destructive command held for explicit confirmation even in Bypass all mode.',
        );
      }

      if (mode == CodePermissionMode.plan) {
        if (risk == CommandRiskClass.readOnly) {
          return const CommandSafetyAssessment(
            riskClass: CommandRiskClass.readOnly,
            decision: PermissionDecision.autoAllow,
            reason: 'Read-only inspection allowed in Plan mode.',
          );
        }
        return CommandSafetyAssessment(
          riskClass: risk,
          decision: PermissionDecision.blockInPlanMode,
          reason:
              'Plan mode only permits simple, workspace-local read-only commands without pipes, redirections, or subshells.',
        );
      }

      if (risk == CommandRiskClass.sensitiveTermuxApi) {
        if (mode == CodePermissionMode.bypassAll) {
          return const CommandSafetyAssessment(
            riskClass: CommandRiskClass.sensitiveTermuxApi,
            decision: PermissionDecision.requireApproval,
            reason:
                'Device-level Termux API access (SMS/contacts/camera/clipboard/location) requires explicit confirmation.',
          );
        }
        return const CommandSafetyAssessment(
          riskClass: CommandRiskClass.sensitiveTermuxApi,
          decision: PermissionDecision.requireApproval,
          reason:
              'Sensitive Termux device API blocked by default until explicitly approved.',
        );
      }

      return switch (mode) {
        CodePermissionMode.manual => const CommandSafetyAssessment(
            riskClass: CommandRiskClass.workspaceMutating,
            decision: PermissionDecision.requireApproval,
            reason:
                'Manual mode requires approval before running shell commands.',
          ),
        CodePermissionMode.acceptEdits => const CommandSafetyAssessment(
            riskClass: CommandRiskClass.workspaceMutating,
            decision: PermissionDecision.requireApproval,
            reason:
                'Accept edits mode still asks before running shell commands.',
          ),
        CodePermissionMode.build => const CommandSafetyAssessment(
            riskClass: CommandRiskClass.workspaceMutating,
            decision: PermissionDecision.autoAllow,
            reason: 'Build mode auto-runs non-destructive workspace commands.',
          ),
        CodePermissionMode.bypassAll => const CommandSafetyAssessment(
            riskClass: CommandRiskClass.workspaceMutating,
            decision: PermissionDecision.autoAllow,
            reason: 'Bypass all mode auto-runs non-catastrophic commands.',
          ),
        CodePermissionMode.plan => const CommandSafetyAssessment(
            riskClass: CommandRiskClass.readOnly,
            decision: PermissionDecision.autoAllow,
            reason: 'Read-only command.',
          ),
      };
    }

    return const CommandSafetyAssessment(
      riskClass: CommandRiskClass.workspaceMutating,
      decision: PermissionDecision.requireApproval,
      reason: 'Tool confirmation required.',
    );
  }
}
