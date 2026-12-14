import 'dart:convert';
import 'dart:math' as math;

import '../../../../services/json_schema_validator.dart';

/// Editable sections of a [HandoffSnapshot].
enum HandoffField {
  goal('goal'),
  constraints('constraints'),
  decisions('decisions'),
  progress('progress'),
  openQuestions('openQuestions');

  const HandoffField(this.key);

  final String key;

  static HandoffField? fromKey(String key) {
    for (final field in values) {
      if (field.key == key) return field;
    }
    return null;
  }
}

/// Structured, user-editable hand-off snapshot that replaces free-text rolling
/// summaries during context compaction.
class HandoffSnapshot {
  static const String headerMarker = '### HANDOFF';
  static const int schemaVersion = 2;
  static const int defaultMaxPromptTokens = 400;
  static const int maxItemsPerList = 8;
  static const int maxGoalChars = 240;
  static const int maxItemChars = 180;

  final String goal;
  final List<String> constraints;
  final List<String> decisions;
  final List<String> progress;
  final List<String> openQuestions;
  final DateTime updatedAt;
  final Set<HandoffField> editedByUser;

  HandoffSnapshot({
    String goal = '',
    Iterable<String> constraints = const [],
    Iterable<String> decisions = const [],
    Iterable<String> progress = const [],
    Iterable<String> openQuestions = const [],
    required DateTime updatedAt,
    Iterable<HandoffField> editedByUser = const {},
  })  : goal = _cleanLine(goal),
        constraints = List.unmodifiable(_cleanList(constraints)),
        decisions = List.unmodifiable(_cleanList(decisions)),
        progress = List.unmodifiable(_cleanList(progress)),
        openQuestions = List.unmodifiable(_cleanList(openQuestions)),
        updatedAt = updatedAt.toUtc(),
        editedByUser = Set.unmodifiable(editedByUser);

  factory HandoffSnapshot.empty({DateTime? updatedAt}) => HandoffSnapshot(
        updatedAt: (updatedAt ?? DateTime.now()).toUtc(),
      );

  /// Computes a bounded token budget for the injected `### HANDOFF` block
  /// proportional to [maxContextTokens].
  static int tokenBudgetForWindow(int maxContextTokens) {
    if (maxContextTokens <= 0) return defaultMaxPromptTokens;
    final scaled = (maxContextTokens * 0.18).round().clamp(120, 480);
    return math.min(math.max(32, maxContextTokens ~/ 3), scaled);
  }

  /// Migrates an old plain-text (or legacy v1 JSON) rolling summary into a
  /// [HandoffSnapshot] without losing content.
  ///
  /// Plain-text summaries load into `progress: [summary]`.
  factory HandoffSnapshot.fromLegacySummary(
    String summary, {
    DateTime? updatedAt,
  }) {
    final ts =
        (updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true))
            .toUtc();
    final trimmed = summary.trim();
    if (trimmed.isEmpty) {
      return HandoffSnapshot.empty(updatedAt: ts);
    }

    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          // Already a HandoffSnapshot JSON payload.
          if (map.containsKey('goal') ||
              map.containsKey('constraints') ||
              map.containsKey('progress') ||
              map.containsKey('openQuestions')) {
            final parsed = HandoffSnapshot.fromJson(map);
            if (parsed != null && parsed.isNotEmpty) return parsed;
          }
          // Legacy v1 structured summary JSON: facts, unresolved_questions,
          // decisions, references, task_state.
          if (map.containsKey('facts') ||
              map.containsKey('unresolved_questions') ||
              map.containsKey('task_state') ||
              map.containsKey('references')) {
            // Nothing is capped here: a migrated summary keeps every item.
            // Only the injected block is trimmed to its token budget.
            final decisions = _extractStringList(map['decisions']);
            final openQuestions =
                _extractStringList(map['unresolved_questions']);
            final progress = _cleanList([
              ..._extractStringList(map['task_state']),
              ..._extractStringList(map['facts']),
              ..._extractStringList(map['references']),
            ]);
            final migrated = HandoffSnapshot(
              decisions: decisions,
              progress: progress,
              openQuestions: openQuestions,
              updatedAt: ts,
            );
            if (migrated.isNotEmpty) return migrated;
          }
        }
      } catch (_) {
        // Fall through and preserve raw plain text verbatim.
      }
    }

    return HandoffSnapshot(
      progress: [trimmed],
      updatedAt: ts,
    );
  }

  bool get isEmpty =>
      goal.isEmpty &&
      constraints.isEmpty &&
      decisions.isEmpty &&
      progress.isEmpty &&
      openQuestions.isEmpty;

  bool get isNotEmpty => !isEmpty;

  bool isEdited(HandoffField field) => editedByUser.contains(field);

  int get totalEntries =>
      (goal.isNotEmpty ? 1 : 0) +
      constraints.length +
      decisions.length +
      progress.length +
      openQuestions.length;

  HandoffSnapshot copyWith({
    String? goal,
    Iterable<String>? constraints,
    Iterable<String>? decisions,
    Iterable<String>? progress,
    Iterable<String>? openQuestions,
    DateTime? updatedAt,
    Iterable<HandoffField>? editedByUser,
  }) {
    return HandoffSnapshot(
      goal: goal ?? this.goal,
      constraints: constraints ?? this.constraints,
      decisions: decisions ?? this.decisions,
      progress: progress ?? this.progress,
      openQuestions: openQuestions ?? this.openQuestions,
      updatedAt: updatedAt ?? this.updatedAt,
      editedByUser: editedByUser ?? this.editedByUser,
    );
  }

  /// Applies a user edit to one or more fields and marks those fields in
  /// [editedByUser] so later compactions never overwrite them.
  HandoffSnapshot withUserEdit({
    String? goal,
    Iterable<String>? constraints,
    Iterable<String>? decisions,
    Iterable<String>? progress,
    Iterable<String>? openQuestions,
    DateTime? updatedAt,
  }) {
    final nextEdited = Set<HandoffField>.from(editedByUser);
    if (goal != null) nextEdited.add(HandoffField.goal);
    if (constraints != null) nextEdited.add(HandoffField.constraints);
    if (decisions != null) nextEdited.add(HandoffField.decisions);
    if (progress != null) nextEdited.add(HandoffField.progress);
    if (openQuestions != null) nextEdited.add(HandoffField.openQuestions);

    return HandoffSnapshot(
      goal: goal ?? this.goal,
      constraints: constraints ?? this.constraints,
      decisions: decisions ?? this.decisions,
      progress: progress ?? this.progress,
      openQuestions: openQuestions ?? this.openQuestions,
      updatedAt: (updatedAt ?? DateTime.now()).toUtc(),
      editedByUser: nextEdited,
    );
  }

  /// Replaces one section with [items] (the goal takes them joined on one
  /// line) and flags it as user-edited. An emptied section stays flagged, so
  /// later compactions do not refill it.
  HandoffSnapshot withUserField(
    HandoffField field,
    List<String> items, {
    DateTime? updatedAt,
  }) {
    return switch (field) {
      HandoffField.goal =>
        withUserEdit(goal: items.join(' '), updatedAt: updatedAt),
      HandoffField.constraints =>
        withUserEdit(constraints: items, updatedAt: updatedAt),
      HandoffField.decisions =>
        withUserEdit(decisions: items, updatedAt: updatedAt),
      HandoffField.progress =>
        withUserEdit(progress: items, updatedAt: updatedAt),
      HandoffField.openQuestions =>
        withUserEdit(openQuestions: items, updatedAt: updatedAt),
    };
  }

  /// The entries of one section as editable lines.
  List<String> itemsOf(HandoffField field) => switch (field) {
        HandoffField.goal => goal.isEmpty ? const [] : [goal],
        HandoffField.constraints => constraints,
        HandoffField.decisions => decisions,
        HandoffField.progress => progress,
        HandoffField.openQuestions => openQuestions,
      };

  /// Merges a newly compacted [incoming] snapshot into this one.
  ///
  /// - Never overwrites any field listed in [editedByUser].
  /// - Updates `progress` and `openQuestions`.
  /// - Appends new `decisions` (and `constraints`) without duplicates.
  /// - Keeps prior `goal` / `progress` when the model leaves them empty.
  HandoffSnapshot mergeFromCompaction(
    HandoffSnapshot incoming, {
    DateTime? updatedAt,
  }) {
    final mergedGoal = isEdited(HandoffField.goal)
        ? goal
        : (incoming.goal.isNotEmpty ? incoming.goal : goal);
    final mergedConstraints = isEdited(HandoffField.constraints)
        ? constraints
        : _appendUnique(
            constraints,
            incoming.constraints,
            maxItems: maxItemsPerList,
          );
    final mergedDecisions = isEdited(HandoffField.decisions)
        ? decisions
        : _appendUnique(
            decisions,
            incoming.decisions,
            maxItems: maxItemsPerList,
          );
    final mergedProgress = isEdited(HandoffField.progress)
        ? progress
        : (incoming.progress.isNotEmpty
            ? incoming.progress.take(maxItemsPerList).toList(growable: false)
            : progress);
    final mergedOpenQuestions = isEdited(HandoffField.openQuestions)
        ? openQuestions
        : incoming.openQuestions.take(maxItemsPerList).toList(growable: false);

    return HandoffSnapshot(
      goal: mergedGoal,
      constraints: mergedConstraints,
      decisions: mergedDecisions,
      progress: mergedProgress,
      openQuestions: mergedOpenQuestions,
      updatedAt: (updatedAt ?? incoming.updatedAt).toUtc(),
      editedByUser: editedByUser,
    );
  }

  /// Renders a short, fixed-structure `### HANDOFF` block guaranteed to stay
  /// within [maxTokens] according to [estimateTokens].
  String renderForPrompt({
    int maxTokens = defaultMaxPromptTokens,
    int Function(String text)? estimateTokens,
  }) {
    if (isEmpty || maxTokens <= 0) return '';
    final countTokens =
        estimateTokens ?? (String text) => (text.length / 3.5).ceil();

    var curGoal = goal;
    var curConstraints = List<String>.from(constraints);
    var curDecisions = List<String>.from(decisions);
    var curProgress = List<String>.from(progress);
    var curQuestions = List<String>.from(openQuestions);

    String format() {
      final buf = StringBuffer(headerMarker);
      if (curGoal.isNotEmpty) {
        buf.write('\nGoal: $curGoal');
      }
      if (curConstraints.isNotEmpty) {
        buf.write('\nConstraints:');
        for (final item in curConstraints) {
          buf.write('\n- $item');
        }
      }
      if (curDecisions.isNotEmpty) {
        buf.write('\nDecisions:');
        for (final item in curDecisions) {
          buf.write('\n- $item');
        }
      }
      if (curProgress.isNotEmpty) {
        buf.write('\nProgress:');
        for (final item in curProgress) {
          buf.write('\n- $item');
        }
      }
      if (curQuestions.isNotEmpty) {
        buf.write('\nOpen questions:');
        for (final item in curQuestions) {
          buf.write('\n- $item');
        }
      }
      return buf.toString();
    }

    var rendered = format();
    if (countTokens(rendered) <= maxTokens) return rendered;

    // 1. Trim lowest-priority list items first (openQuestions -> oldest
    // progress -> oldest decisions -> trailing constraints).
    while (countTokens(rendered) > maxTokens && curQuestions.isNotEmpty) {
      curQuestions.removeAt(0);
      rendered = format();
    }
    while (countTokens(rendered) > maxTokens && curProgress.length > 1) {
      curProgress.removeAt(0);
      rendered = format();
    }
    while (countTokens(rendered) > maxTokens && curDecisions.length > 1) {
      curDecisions.removeAt(0);
      rendered = format();
    }
    while (countTokens(rendered) > maxTokens && curConstraints.length > 1) {
      curConstraints.removeLast();
      rendered = format();
    }

    // 2. If still over budget, shorten the longest remaining item iteratively.
    var guard = 0;
    while (countTokens(rendered) > maxTokens && guard < 40) {
      guard++;
      final candidates = <(String kind, int index, int length)>[
        if (curGoal.length > 24) ('goal', 0, curGoal.length),
        for (var i = 0; i < curConstraints.length; i++)
          if (curConstraints[i].length > 24)
            ('constraints', i, curConstraints[i].length),
        for (var i = 0; i < curDecisions.length; i++)
          if (curDecisions[i].length > 24)
            ('decisions', i, curDecisions[i].length),
        for (var i = 0; i < curProgress.length; i++)
          if (curProgress[i].length > 24)
            ('progress', i, curProgress[i].length),
      ];
      if (candidates.isEmpty) break;
      candidates.sort((a, b) => b.$3.compareTo(a.$3));
      final top = candidates.first;
      final newLen = math.max(16, (top.$3 * 0.72).round());
      switch (top.$1) {
        case 'goal':
          curGoal = _truncateWithEllipsis(curGoal, newLen);
        case 'constraints':
          curConstraints[top.$2] =
              _truncateWithEllipsis(curConstraints[top.$2], newLen);
        case 'decisions':
          curDecisions[top.$2] =
              _truncateWithEllipsis(curDecisions[top.$2], newLen);
        case 'progress':
          curProgress[top.$2] =
              _truncateWithEllipsis(curProgress[top.$2], newLen);
      }
      rendered = format();
    }

    // 3. Drop remaining single-item sections if budget is extremely tight.
    if (countTokens(rendered) > maxTokens && curProgress.isNotEmpty) {
      curProgress.clear();
      rendered = format();
    }
    if (countTokens(rendered) > maxTokens && curDecisions.isNotEmpty) {
      curDecisions.clear();
      rendered = format();
    }
    if (countTokens(rendered) > maxTokens && curConstraints.isNotEmpty) {
      curConstraints.clear();
      rendered = format();
    }

    // 4. Final hard character clamp so token budget is never exceeded.
    while (countTokens(rendered) > maxTokens && rendered.length > 12) {
      final cut = math.min(
        rendered.length - 2,
        math.max(12, (rendered.length * 0.85).round()),
      );
      rendered = '${rendered.substring(0, cut).trimRight()}…';
    }
    // A budget too small for even the header means nothing is injected.
    return countTokens(rendered) <= maxTokens ? rendered : '';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': schemaVersion,
        'goal': goal,
        'constraints': constraints,
        'decisions': decisions,
        'progress': progress,
        'openQuestions': openQuestions,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'editedByUser': (editedByUser.map((f) => f.key).toList()..sort()),
      };

  static HandoffSnapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final goal = map['goal'] is String ? map['goal'] as String : '';
    final constraints = _extractStringList(map['constraints']);
    final decisions = _extractStringList(map['decisions']);
    final progress = _extractStringList(map['progress']);
    final openQuestions = _extractStringList(map['openQuestions']);
    final rawUpdatedAt = map['updatedAt'];
    final updatedAt =
        (rawUpdatedAt is String ? DateTime.tryParse(rawUpdatedAt) : null) ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    final edited = <HandoffField>{};
    final rawEdited = map['editedByUser'];
    if (rawEdited is List) {
      for (final item in rawEdited) {
        if (item is String) {
          final field = HandoffField.fromKey(item);
          if (field != null) edited.add(field);
        }
      }
    } else if (rawEdited is Map) {
      for (final entry in rawEdited.entries) {
        if (entry.key is String && entry.value == true) {
          final field = HandoffField.fromKey(entry.key as String);
          if (field != null) edited.add(field);
        }
      }
    }

    return HandoffSnapshot(
      goal: goal,
      constraints: constraints,
      decisions: decisions,
      progress: progress,
      openQuestions: openQuestions,
      updatedAt: updatedAt,
      editedByUser: edited,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HandoffSnapshot) return false;
    return goal == other.goal &&
        _listEquals(constraints, other.constraints) &&
        _listEquals(decisions, other.decisions) &&
        _listEquals(progress, other.progress) &&
        _listEquals(openQuestions, other.openQuestions) &&
        editedByUser.length == other.editedByUser.length &&
        editedByUser.containsAll(other.editedByUser);
  }

  @override
  int get hashCode => Object.hash(
        goal,
        Object.hashAll(constraints),
        Object.hashAll(decisions),
        Object.hashAll(progress),
        Object.hashAll(openQuestions),
        Object.hashAllUnordered(editedByUser),
      );

  static String _cleanLine(String value) =>
      value.replaceAll(RegExp(r'\s+'), ' ').trim();

  static List<String> _cleanList(Iterable<String> items) {
    final seen = <String>{};
    final out = <String>[];
    for (final item in items) {
      final cleaned = _cleanLine(item);
      if (cleaned.isEmpty) continue;
      if (seen.add(cleaned.toLowerCase())) {
        out.add(cleaned);
      }
    }
    return out;
  }

  static List<String> _extractStringList(Object? raw) {
    if (raw is! List) return const [];
    return _cleanList(raw.whereType<String>());
  }

  static List<String> _appendUnique(
    List<String> existing,
    List<String> incoming, {
    required int maxItems,
  }) {
    final merged = _cleanList([...existing, ...incoming]);
    if (merged.length <= maxItems) return merged;
    return merged.sublist(merged.length - maxItems);
  }

  static String _truncateWithEllipsis(String value, int maxChars) {
    if (value.length <= maxChars) return value;
    final cut = math.max(1, maxChars - 1);
    return '${value.substring(0, cut).trimRight()}…';
  }

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// JSON Schema and OpenAI-style `responseFormat` for [HandoffSnapshot],
/// compatible with `llamadart`'s JSON-schema-to-GBNF grammar converter and
/// [validateAgainstSchema].
class HandoffSnapshotSchema {
  const HandoffSnapshotSchema._();

  static Map<String, dynamic> build() => <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'goal': <String, dynamic>{
            'type': 'string',
            'maxLength': HandoffSnapshot.maxGoalChars,
          },
          'constraints': <String, dynamic>{
            'type': 'array',
            'maxItems': HandoffSnapshot.maxItemsPerList,
            'items': <String, dynamic>{
              'type': 'string',
              'maxLength': HandoffSnapshot.maxItemChars,
            },
          },
          'decisions': <String, dynamic>{
            'type': 'array',
            'maxItems': HandoffSnapshot.maxItemsPerList,
            'items': <String, dynamic>{
              'type': 'string',
              'maxLength': HandoffSnapshot.maxItemChars,
            },
          },
          'progress': <String, dynamic>{
            'type': 'array',
            'maxItems': HandoffSnapshot.maxItemsPerList,
            'items': <String, dynamic>{
              'type': 'string',
              'maxLength': HandoffSnapshot.maxItemChars,
            },
          },
          'openQuestions': <String, dynamic>{
            'type': 'array',
            'maxItems': HandoffSnapshot.maxItemsPerList,
            'items': <String, dynamic>{
              'type': 'string',
              'maxLength': HandoffSnapshot.maxItemChars,
            },
          },
        },
        'required': const <String>[
          'goal',
          'constraints',
          'decisions',
          'progress',
          'openQuestions',
        ],
        'additionalProperties': false,
      };

  /// Structural schema used when validating output from non-grammar runtimes
  /// via [validateAgainstSchema] (exact types, required keys, no extra keys).
  static Map<String, dynamic> validationSchema() => <String, dynamic>{
        'type': 'object',
        'properties': <String, dynamic>{
          'goal': <String, dynamic>{'type': 'string'},
          'constraints': <String, dynamic>{
            'type': 'array',
            'items': <String, dynamic>{'type': 'string'},
          },
          'decisions': <String, dynamic>{
            'type': 'array',
            'items': <String, dynamic>{'type': 'string'},
          },
          'progress': <String, dynamic>{
            'type': 'array',
            'items': <String, dynamic>{'type': 'string'},
          },
          'openQuestions': <String, dynamic>{
            'type': 'array',
            'items': <String, dynamic>{'type': 'string'},
          },
        },
        'required': const <String>[
          'goal',
          'constraints',
          'decisions',
          'progress',
          'openQuestions',
        ],
        'additionalProperties': false,
      };

  static Map<String, dynamic> responseFormat() => <String, dynamic>{
        'type': 'json_schema',
        'json_schema': <String, dynamic>{
          'name': 'handoff_snapshot',
          'strict': true,
          'schema': build(),
        },
      };
}

/// Prompts used to compact conversation history into a [HandoffSnapshot].
class HandoffSnapshotPrompt {
  const HandoffSnapshotPrompt._();

  static String systemPrompt() =>
      'Compress the conversation state into a concise hand-off snapshot. '
      'Return ONLY a single valid JSON object with exactly these keys: '
      'goal (string), constraints (string[]), decisions (string[]), '
      'progress (string[]), openQuestions (string[]). '
      'Keep each item brief (at most ${HandoffSnapshot.maxItemsPerList} items '
      'per list). Never invent facts and never copy secrets, tokens, or '
      'passwords. Output no text outside the JSON object.';

  /// Token allowance for the previous snapshot shown to the model. Larger
  /// than the injected block so nothing durable is dropped while merging.
  static const int previousPromptTokens = 1500;

  static String userPrompt({
    required String transcript,
    HandoffSnapshot? previousSnapshot,
    String? previousSummary,
  }) {
    final prevBlock = (previousSnapshot != null && previousSnapshot.isNotEmpty)
        ? previousSnapshot.renderForPrompt(maxTokens: previousPromptTokens)
        : (previousSummary?.trim() ?? '');
    if (prevBlock.isNotEmpty) {
      return 'Update the hand-off snapshot using the new turns below. '
          'Keep durable constraints and decisions, update progress and open '
          'questions, and stay concise.\n\n'
          'Current snapshot:\n$prevBlock\n\n'
          'New turns to fold in:\n$transcript';
    }
    return 'Create a hand-off snapshot from the conversation turns below:\n\n'
        '$transcript';
  }
}

/// Parses and validates model output against [HandoffSnapshotSchema] using
/// [validateAgainstSchema].
class HandoffSnapshotParser {
  const HandoffSnapshotParser._();

  static final RegExp _thinkTagPattern = RegExp(
    r'<(think|thought|thinking)>[\s\S]*?</\1>',
    caseSensitive: false,
  );
  static final RegExp _unclosedThinkPattern = RegExp(
    r'<(think|thought|thinking)>[\s\S]*$',
    caseSensitive: false,
  );
  static final RegExp _codeFencePattern = RegExp(
    r'```(?:json)?\s*([\s\S]*?)```',
    caseSensitive: false,
  );

  /// Strips reasoning tags so fallback text handling never leaks `<think>`.
  static String stripThinking(String raw) {
    final withoutClosed = raw.replaceAll(_thinkTagPattern, '');
    return withoutClosed.replaceAll(_unclosedThinkPattern, '').trim();
  }

  /// Parses [rawOutput] as a [HandoffSnapshot] validated with
  /// [validateAgainstSchema]. Returns `null` if invalid or empty.
  static HandoffSnapshot? parseModelOutput(
    String rawOutput, {
    bool Function(String text)? isSensitive,
    DateTime? updatedAt,
  }) {
    final stripped = stripThinking(rawOutput);
    if (stripped.isEmpty) return null;

    final schema = HandoffSnapshotSchema.validationSchema();
    final ts = (updatedAt ?? DateTime.now()).toUtc();

    for (final candidate in _extractJsonObjects(stripped)) {
      final problem = validateAgainstSchema(
        candidate,
        schema,
        path: 'snapshot',
      );
      if (problem != null) continue;

      bool safe(String s) => isSensitive == null || !isSensitive(s);

      final rawGoal = HandoffSnapshot._cleanLine(candidate['goal'] as String);
      final goal = safe(rawGoal)
          ? HandoffSnapshot._truncateWithEllipsis(
              rawGoal,
              HandoffSnapshot.maxGoalChars,
            )
          : '';

      List<String> cleanField(String key) => (candidate[key] as List)
          .cast<String>()
          .map((item) {
            final trimmed = HandoffSnapshot._cleanLine(item);
            return HandoffSnapshot._truncateWithEllipsis(
              trimmed,
              HandoffSnapshot.maxItemChars,
            );
          })
          .where((item) => item.isNotEmpty && safe(item))
          .take(
            HandoffSnapshot.maxItemsPerList,
          )
          .toList(growable: false);

      final snapshot = HandoffSnapshot(
        goal: goal,
        constraints: cleanField('constraints'),
        decisions: cleanField('decisions'),
        progress: cleanField('progress'),
        openQuestions: cleanField('openQuestions'),
        updatedAt: ts,
      );
      if (snapshot.isNotEmpty) return snapshot;
    }
    return null;
  }

  static Iterable<Map<String, dynamic>> _extractJsonObjects(
    String text,
  ) sync* {
    final direct = _tryDecodeObject(text);
    if (direct != null) {
      yield direct;
      return;
    }

    for (final match in _codeFencePattern.allMatches(text)) {
      final inner = match.group(1)?.trim();
      if (inner == null || inner.isEmpty) continue;
      final decoded = _tryDecodeObject(inner);
      if (decoded != null) yield decoded;
    }

    var inString = false;
    var escaped = false;
    var depth = 0;
    var start = -1;

    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }
      if (ch == '"') {
        inString = true;
        continue;
      }
      if (ch == '{') {
        if (depth == 0) start = i;
        depth++;
      } else if (ch == '}') {
        if (depth > 0) {
          depth--;
          if (depth == 0 && start >= 0) {
            final slice = text.substring(start, i + 1);
            final decoded = _tryDecodeObject(slice);
            if (decoded != null) yield decoded;
            start = -1;
          }
        }
      }
    }
  }

  static Map<String, dynamic>? _tryDecodeObject(String source) {
    try {
      final decoded = jsonDecode(source);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        final mapped = <String, dynamic>{};
        for (final entry in decoded.entries) {
          if (entry.key is! String) return null;
          mapped[entry.key as String] = entry.value;
        }
        return mapped;
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
