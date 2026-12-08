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
  static const List<String> _protectedDotDirs = [
    '.codex',
    '.claude',
    '.gemini',
    '.qwen',
    '.pi',
    '.ssh',
  ];

  static final List<RegExp> _sensitiveCredentialPatterns = [
    RegExp(
      r'(^|[\s/"\x27=:])\.(codex|claude|gemini|qwen|pi|ssh)($|[\s/"\x27:;])',
      caseSensitive: false,
    ),
    RegExp(
      r'(^|[\s/"\x27=:])\.local/share/opencode($|[\s/"\x27:;])',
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
  /// or absolute paths other than `/dev/null`).
  static final RegExp _outsideWorkspacePathArg = RegExp(
    r'(^|[\s=])["\x27]?((~|\$HOME|\$\{HOME\}|\$PREFIX|\$\{PREFIX\})(/|\s|["\x27]|$)|/(?!dev/null(\s|["\x27]|$)))',
  );

  /// Matches any `..` path segment regardless of position in an argument
  /// (e.g. `../secret.txt`, `lib/../../secret.txt`, `lib/..`, `--file=../x`).
  static final RegExp _parentTraversalSegment = RegExp(
    r'(^|[\s/"\x27=:])\.\.($|[\s/"\x27:])',
  );

  static final RegExp _globMetaChars = RegExp(r'[*?\[]');

  /// Returns true if [input] (a command or file path) references a protected
  /// credential directory such as `~/.codex`, `~/.claude`, `~/.gemini`,
  /// `~/.pi`, `~/.ssh`, or `~/.config/blorple-bridge` — directly or via shell
  /// glob / brace expansion.
  bool referencesSensitiveCredentialPath(String input) {
    if (input.trim().isEmpty) return false;
    final slashNormalized = input
        .replaceAll('\\', '/')
        .replaceAll(RegExp(r'/+'), '/')
        // Defeat simple quote-splitting like ~/.co"d"ex or ~/.ssh''
        .replaceAll('"', '')
        .replaceAll("'", '');
    // Also check Unix backslash-escape stripping (e.g. ~/.s\sh/id_ed25519).
    final escapeStripped = input
        .replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!)
        .replaceAll(RegExp(r'/+'), '/')
        .replaceAll('"', '')
        .replaceAll("'", '');

    for (final candidate in [slashNormalized, escapeStripped]) {
      for (final p in _sensitiveCredentialPatterns) {
        if (p.hasMatch(candidate)) {
          return true;
        }
      }
    }

    return _referencesGlobbedCredentialPath(input);
  }

  /// Detects shell glob / brace / extglob expressions that can expand to a
  /// protected credential directory (e.g. `cat ~/.s*/id_ed25519`,
  /// `cat ~/.??/agent/auth.json`, `cat ~/.[s]sh/id_rsa`,
  /// `cat ~/{.ssh,.codex}/id_ed25519`, `cat ~/.config/blorple-*/token`).
  bool _referencesGlobbedCredentialPath(String input) {
    // Simplify bash extglobs (`@(...)`, `+(...)`, `*(...)`, `?(...)`, `!(...)`)
    // before splitting on `(` / `)` / `|` shell separators.
    final extNormalized = _normalizeExtglob(input);
    final rawTokens = extNormalized.split(RegExp(r'[\s;|&<>()]+'));
    for (final rawToken in rawTokens) {
      if (rawToken.isEmpty) continue;
      // Split flag=value assignments so `--file=~/.s*/id_ed25519` is inspected.
      final eqIdx = rawToken.indexOf('=');
      final tokenVariants = eqIdx >= 0 && eqIdx + 1 < rawToken.length
          ? [rawToken, rawToken.substring(eqIdx + 1)]
          : [rawToken];

      for (final token in tokenVariants) {
        if (token.isEmpty) continue;
        final isFullyQuoted = token.length >= 2 &&
            ((token.startsWith('"') && token.endsWith('"')) ||
                (token.startsWith("'") && token.endsWith("'")));
        final unquoted = token
            .replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!)
            .replaceAll('\\', '/')
            .replaceAll('"', '')
            .replaceAll("'", '')
            .replaceAll(RegExp(r'/+'), '/');
        if (unquoted.isEmpty) continue;

        final expanded = _expandBraces(unquoted);
        for (final variant in expanded) {
          final lower = variant.toLowerCase();
          if (_matchesSensitiveSegmentChain(
            lower,
            isFullyQuotedStandalone: isFullyQuoted && !lower.contains('/'),
          )) {
            return true;
          }
        }
      }
    }
    return false;
  }

  /// Expands shell brace expressions like `{.ssh,.codex}` or `.{s,c}*` up to a
  /// bounded fan-out, ignoring `${VAR}` parameter expansions.
  static List<String> _expandBraces(String token, {int depth = 0}) {
    if (depth >= 3 || !token.contains('{')) return [token];
    final openIdx = _findBraceOpen(token);
    if (openIdx < 0) return [token];
    final closeIdx = _findMatchingBraceClose(token, openIdx);
    if (closeIdx < 0) return [token];

    final inner = token.substring(openIdx + 1, closeIdx);
    final options = _splitTopLevelCommas(inner);
    if (options.length < 2) return [token];

    final prefix = token.substring(0, openIdx);
    final suffix = token.substring(closeIdx + 1);
    final out = <String>[];
    for (final opt in options) {
      for (final next
          in _expandBraces('$prefix$opt$suffix', depth: depth + 1)) {
        out.add(next);
        if (out.length >= 64) return out;
      }
    }
    return out;
  }

  static int _findBraceOpen(String s) {
    for (var i = 0; i < s.length; i++) {
      if (s[i] == '{' && (i == 0 || s[i - 1] != r'$')) {
        return i;
      }
    }
    return -1;
  }

  static int _findMatchingBraceClose(String s, int openIdx) {
    var depth = 0;
    for (var i = openIdx; i < s.length; i++) {
      if (s[i] == '{') {
        depth++;
      } else if (s[i] == '}') {
        depth--;
        if (depth == 0) return i;
      }
    }
    return -1;
  }

  static List<String> _splitTopLevelCommas(String s) {
    final parts = <String>[];
    var depth = 0;
    var start = 0;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '{') {
        depth++;
      } else if (ch == '}') {
        depth--;
      } else if (ch == ',' && depth == 0) {
        parts.add(s.substring(start, i));
        start = i + 1;
      }
    }
    parts.add(s.substring(start));
    return parts;
  }

  static bool _matchesSensitiveSegmentChain(
    String lowerToken, {
    required bool isFullyQuotedStandalone,
  }) {
    final segments = lowerToken
        .split('/')
        .map((s) => s.replaceAll(RegExp(r'[:;]+$'), ''))
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    if (segments.isEmpty) return false;

    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      // Do not treat a standalone quoted regex like `grep ".*" file.txt` as a
      // filesystem dotfile glob.
      if (isFullyQuotedStandalone && seg == '.*') {
        continue;
      }

      for (final dotDir in _protectedDotDirs) {
        if (_dotDirGlobMatches(seg, dotDir)) {
          return true;
        }
      }

      if (i + 1 < segments.length && _dotDirGlobMatches(seg, '.config')) {
        final next = segments[i + 1];
        if (next != '*' && _globMatches(next, 'blorple-bridge')) {
          return true;
        }
        if (i + 2 < segments.length &&
            _globMatches(next, 'blorple-bridge') &&
            _globMatches(segments[i + 2], 'token')) {
          return true;
        }
      }

      if (i + 1 < segments.length &&
          seg != '*' &&
          _globMatches(seg, 'blorple-bridge') &&
          _globMatches(segments[i + 1], 'token')) {
        return true;
      }
    }
    return false;
  }

  /// Matches [pattern] against a protected dot-directory [target] (which starts
  /// with `.`). Enforces the POSIX leading-dot rule so ordinary globs such as
  /// `*` or `*.dart` do not match dotfiles, while `.s*`, `.??`, `.[s]sh`,
  /// `.*`, and `[.]ssh` do.
  static bool _dotDirGlobMatches(String pattern, String target) {
    if (pattern == target) return true;
    final normalized = _normalizeExtglob(pattern);
    if (!_globMetaChars.hasMatch(normalized)) {
      return normalized == target;
    }
    if (normalized.startsWith('.')) {
      return _globMatches(normalized, target);
    }
    // Also catch bracket class explicitly including '.' at index 0 (e.g. `[.]ssh`).
    if (normalized.startsWith('[')) {
      final close = normalized.indexOf(']', 1);
      if (close > 1) {
        final cls = normalized.substring(1, close);
        final negated = cls.startsWith('!') || cls.startsWith('^');
        if (!negated && cls.contains('.')) {
          return _globMatches(normalized, target);
        }
      }
    }
    return false;
  }

  /// Conservatively simplifies bash extglob operators (`@(...)`, `+(...)`,
  /// `*(...)`, `?(...)`, `!(...)`) into standard `*` globs.
  static String _normalizeExtglob(String pattern) {
    if (!pattern.contains('(')) return pattern;
    return pattern.replaceAll(RegExp(r'[@+*?!]\([^)]*\)'), '*');
  }

  /// Iterative glob matcher supporting `*`, `?`, and `[...]` character classes
  /// (including `[!...]`, `[^...]`, and ranges like `[a-z]`).
  static bool _globMatches(String rawPattern, String target) {
    final pattern = _normalizeExtglob(rawPattern);
    if (pattern == target) return true;
    final pLen = pattern.length;
    final tLen = target.length;
    final memo = List<int>.filled((pLen + 1) * (tLen + 1), 0);

    bool match(int pi, int ti) {
      final key = pi * (tLen + 1) + ti;
      if (memo[key] != 0) return memo[key] == 1;

      bool ok = false;
      if (pi == pLen) {
        ok = ti == tLen;
      } else {
        final ch = pattern[pi];
        if (ch == '*') {
          ok = match(pi + 1, ti) || (ti < tLen && match(pi, ti + 1));
        } else if (ch == '?') {
          ok = ti < tLen && match(pi + 1, ti + 1);
        } else if (ch == '[') {
          final close = _findBracketClose(pattern, pi);
          if (close > pi + 1 && ti < tLen) {
            if (_charMatchesClass(
                pattern.substring(pi + 1, close), target[ti])) {
              ok = match(close + 1, ti + 1);
            }
          } else {
            ok = ti < tLen && target[ti] == '[' && match(pi + 1, ti + 1);
          }
        } else {
          ok = ti < tLen && ch == target[ti] && match(pi + 1, ti + 1);
        }
      }

      memo[key] = ok ? 1 : -1;
      return ok;
    }

    return match(0, 0);
  }

  static int _findBracketClose(String pattern, int openIdx) {
    var i = openIdx + 1;
    if (i < pattern.length && (pattern[i] == '!' || pattern[i] == '^')) {
      i++;
    }
    if (i < pattern.length && pattern[i] == ']') {
      i++;
    }
    for (; i < pattern.length; i++) {
      if (pattern[i] == ']') return i;
    }
    return -1;
  }

  static bool _charMatchesClass(String cls, String ch) {
    var negated = false;
    var i = 0;
    if (cls.isNotEmpty && (cls[0] == '!' || cls[0] == '^')) {
      negated = true;
      i = 1;
    }
    final code = ch.codeUnitAt(0);
    var matched = false;
    while (i < cls.length) {
      if (i + 2 < cls.length && cls[i + 1] == '-') {
        final lo = cls.codeUnitAt(i);
        final hi = cls.codeUnitAt(i + 2);
        if (code >= lo && code <= hi) {
          matched = true;
          break;
        }
        i += 3;
      } else {
        if (cls.codeUnitAt(i) == code) {
          matched = true;
          break;
        }
        i++;
      }
    }
    return negated ? !matched : matched;
  }

  /// Returns true if [command] contains any `..` path traversal segment at any
  /// position (e.g. `cat lib/../../secret.txt`, `cat lib/..`, `cat ../a`).
  bool _hasParentTraversalSegment(String command) {
    final slashNorm =
        command.replaceAll('\\', '/').replaceAll('"', '').replaceAll("'", '');
    if (_parentTraversalSegment.hasMatch(slashNorm)) {
      return true;
    }
    final escapeNorm = command
        .replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!)
        .replaceAll('"', '')
        .replaceAll("'", '');
    return _parentTraversalSegment.hasMatch(escapeNorm);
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
    if (_hasParentTraversalSegment(trimmed)) return false;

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
