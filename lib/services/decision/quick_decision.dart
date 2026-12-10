import 'dart:convert';

/// The kind of structured verdict requested in Quick Decision.
enum DecisionKind {
  yesNo,
  pickOne,
  score,
}

/// Minimum options required for [DecisionKind.pickOne].
const int kMinDecisionOptions = 2;

/// Maximum options allowed for [DecisionKind.pickOne].
const int kMaxDecisionOptions = 6;

/// Maximum character length requested for a decision's short reason.
const int kMaxDecisionReasonLength = 200;

/// Default confidence threshold (matching Google Decision Maker's 0.5 cutoff).
const double kDefaultDecisionConfidenceThreshold = 0.5;

/// Parsed, validated verdict from a quick decision request.
class DecisionResult {
  final DecisionKind kind;

  /// Boolean verdict when [kind] is [DecisionKind.yesNo].
  final bool? yesNo;

  /// Chosen option string when [kind] is [DecisionKind.pickOne].
  final String? chosenOption;

  /// Integer score (0..10) when [kind] is [DecisionKind.score].
  final int? score;

  /// Model confidence in `[0.0, 1.0]`.
  final double confidence;

  /// One short sentence explaining the verdict.
  final String reason;

  const DecisionResult({
    required this.kind,
    this.yesNo,
    this.chosenOption,
    this.score,
    required this.confidence,
    required this.reason,
  });

  /// True when [confidence] is at least [kDefaultDecisionConfidenceThreshold].
  bool get isConfident => confidence >= kDefaultDecisionConfidenceThreshold;

  /// Typed answer value for the active [kind].
  Object? get answer => switch (kind) {
        DecisionKind.yesNo => yesNo,
        DecisionKind.pickOne => chosenOption,
        DecisionKind.score => score,
      };

  /// Display verdict string (`Yes`, `No`, the chosen option, or `7 / 10`).
  String get verdictLabel => switch (kind) {
        DecisionKind.yesNo => (yesNo ?? false) ? 'Yes' : 'No',
        DecisionKind.pickOne => chosenOption ?? '',
        DecisionKind.score => '${score ?? 0} / 10',
      };

  /// Confidence rounded to an integer percentage (`0`..`100`).
  int get confidencePercent => (confidence * 100).round().clamp(0, 100);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DecisionResult &&
          runtimeType == other.runtimeType &&
          kind == other.kind &&
          yesNo == other.yesNo &&
          chosenOption == other.chosenOption &&
          score == other.score &&
          confidence == other.confidence &&
          reason == other.reason;

  @override
  int get hashCode =>
      Object.hash(kind, yesNo, chosenOption, score, confidence, reason);

  @override
  String toString() =>
      'DecisionResult(kind: $kind, answer: $answer, confidence: $confidence, reason: $reason)';
}

/// Normalizes user-entered options for [DecisionKind.pickOne]: trims whitespace,
/// drops blanks, and deduplicates case-insensitively while preserving order.
List<String> normalizeDecisionOptions(Iterable<String> rawOptions) {
  final seen = <String>{};
  final normalized = <String>[];
  for (final raw in rawOptions) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    final key = trimmed.toLowerCase();
    if (seen.add(key)) {
      normalized.add(trimmed);
    }
  }
  return normalized;
}

/// Builds JSON Schemas and OpenAI-style `responseFormat` maps compatible with
/// `llamadart`'s JSON-schema-to-GBNF grammar converter.
class QuickDecisionSchema {
  const QuickDecisionSchema._();

  /// Builds the JSON Schema for [kind].
  ///
  /// For [DecisionKind.pickOne], [options] must normalize to between
  /// [kMinDecisionOptions] and [kMaxDecisionOptions] distinct non-empty values.
  ///
  /// Note: `confidence` uses `{'type': 'number'}` without `minimum`/`maximum`
  /// because `llamadart`'s GBNF validator only allows numeric bounds on
  /// `type: 'integer'`; the `[0, 1]` range is enforced by [QuickDecisionParser].
  static Map<String, dynamic> build(
    DecisionKind kind, {
    List<String> options = const [],
  }) {
    final properties = <String, dynamic>{};
    final required = <String>[];

    switch (kind) {
      case DecisionKind.yesNo:
        properties['answer'] = <String, dynamic>{'type': 'boolean'};
        required.add('answer');
      case DecisionKind.pickOne:
        final normalized = normalizeDecisionOptions(options);
        if (normalized.length < kMinDecisionOptions ||
            normalized.length > kMaxDecisionOptions) {
          throw ArgumentError(
            'pickOne requires between $kMinDecisionOptions and '
            '$kMaxDecisionOptions distinct non-empty options '
            '(got ${normalized.length}).',
          );
        }
        properties['choice'] = <String, dynamic>{
          'type': 'string',
          'enum': normalized,
        };
        required.add('choice');
      case DecisionKind.score:
        properties['score'] = <String, dynamic>{
          'type': 'integer',
          'minimum': 0,
          'maximum': 10,
        };
        required.add('score');
    }

    properties['confidence'] = <String, dynamic>{
      'type': 'number',
      'description': 'Confidence score from 0.0 to 1.0.',
    };
    properties['reason'] = <String, dynamic>{
      'type': 'string',
      'maxLength': kMaxDecisionReasonLength,
    };
    required.addAll(const ['confidence', 'reason']);

    return <String, dynamic>{
      'type': 'object',
      'properties': properties,
      'required': required,
      'additionalProperties': false,
    };
  }

  /// Wraps [build] in the OpenAI-style `response_format` payload accepted by
  /// `LlamaEngine.create(..., responseFormat: ...)`.
  static Map<String, dynamic> responseFormat(
    DecisionKind kind, {
    List<String> options = const [],
  }) {
    return <String, dynamic>{
      'type': 'json_schema',
      'json_schema': <String, dynamic>{
        'name': 'quick_decision_${kind.name}',
        'strict': true,
        'schema': build(kind, options: options),
      },
    };
  }
}

/// Builds concise system and user prompts for structured quick decisions.
class QuickDecisionPrompt {
  const QuickDecisionPrompt._();

  static String systemPrompt(
    DecisionKind kind, {
    List<String> options = const [],
    bool strictRetry = false,
  }) {
    final normalized = kind == DecisionKind.pickOne
        ? normalizeDecisionOptions(options)
        : const <String>[];

    final shapeInstruction = switch (kind) {
      DecisionKind.yesNo =>
        '{"answer": true or false, "confidence": 0.0 to 1.0, "reason": "one short sentence"}',
      DecisionKind.pickOne =>
        '{"choice": one of ${jsonEncode(normalized)}, "confidence": 0.0 to 1.0, "reason": "one short sentence"}',
      DecisionKind.score =>
        '{"score": integer 0 to 10, "confidence": 0.0 to 1.0, "reason": "one short sentence"}',
    };

    final retryLine = strictRetry
        ? ' Your previous response was invalid. Output ONLY the raw JSON object with no markdown, no code fences, and no extra words.'
        : '';

    return 'You are a decisive assistant. Make a clear decision and reply ONLY '
        'with a single valid JSON object matching: $shapeInstruction. '
        'Keep "reason" to one short sentence under $kMaxDecisionReasonLength '
        'characters. "confidence" must be a decimal number between 0 and 1. '
        'Do not add any text outside the JSON object.$retryLine';
  }

  static String userPrompt(
    String question,
    DecisionKind kind, {
    List<String> options = const [],
  }) {
    final cleanQuestion = question.trim();
    return switch (kind) {
      DecisionKind.yesNo => 'Question (Yes or No): $cleanQuestion',
      DecisionKind.pickOne => () {
          final normalized = normalizeDecisionOptions(options);
          final buffer = StringBuffer('Question: $cleanQuestion\nOptions:\n');
          for (var i = 0; i < normalized.length; i++) {
            buffer.writeln('${i + 1}. ${normalized[i]}');
          }
          buffer.write('Pick exactly one option from the list above.');
          return buffer.toString();
        }(),
      DecisionKind.score =>
        'Rate on an integer scale from 0 (lowest) to 10 (highest): $cleanQuestion',
    };
  }
}

/// Tolerant parser for decision JSON output.
///
/// Accepts raw JSON as well as responses wrapped in markdown fences, `<think>`
/// tags, or surrounding prose (useful on LiteRT-LM and remote backends that do
/// not enforce grammar constraints), then strictly validates every field.
class QuickDecisionParser {
  const QuickDecisionParser._();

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

  /// Parses [rawOutput] for [kind] (and [options] when [kind] is
  /// [DecisionKind.pickOne]). Returns `null` if no valid decision JSON is found
  /// or if any field fails validation.
  static DecisionResult? parse(
    String rawOutput, {
    required DecisionKind kind,
    List<String> options = const [],
  }) {
    if (rawOutput.trim().isEmpty) return null;

    final normalizedOptions = kind == DecisionKind.pickOne
        ? normalizeDecisionOptions(options)
        : const <String>[];
    if (kind == DecisionKind.pickOne &&
        (normalizedOptions.length < kMinDecisionOptions ||
            normalizedOptions.length > kMaxDecisionOptions)) {
      return null;
    }

    final stripped = _stripThinking(rawOutput).trim();
    if (stripped.isEmpty) return null;

    for (final candidate in _extractJsonObjects(stripped)) {
      final result = _validateObject(
        candidate,
        kind: kind,
        normalizedOptions: normalizedOptions,
      );
      if (result != null) return result;
    }
    return null;
  }

  static String _stripThinking(String raw) {
    final withoutClosed = raw.replaceAll(_thinkTagPattern, '');
    return withoutClosed.replaceAll(_unclosedThinkPattern, '');
  }

  static Iterable<Map<String, dynamic>> _extractJsonObjects(
    String text,
  ) sync* {
    // 1. Direct parse if the entire trimmed string is a JSON object.
    final direct = _tryDecodeObject(text);
    if (direct != null) {
      yield direct;
      return;
    }

    // 2. Markdown ```json ... ``` fenced blocks.
    for (final match in _codeFencePattern.allMatches(text)) {
      final inner = match.group(1)?.trim();
      if (inner == null || inner.isEmpty) continue;
      final decoded = _tryDecodeObject(inner);
      if (decoded != null) yield decoded;
    }

    // 3. Scan for balanced `{ ... }` substrings embedded in prose.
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

  static DecisionResult? _validateObject(
    Map<String, dynamic> map, {
    required DecisionKind kind,
    required List<String> normalizedOptions,
  }) {
    final rawConfidence = map['confidence'];
    if (rawConfidence is! num || !rawConfidence.isFinite) return null;
    final confidence = rawConfidence.toDouble();
    if (confidence < 0.0 || confidence > 1.0) return null;

    final rawReason = map['reason'];
    if (rawReason is! String) return null;
    final reason = rawReason.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (reason.isEmpty) return null;

    switch (kind) {
      case DecisionKind.yesNo:
        final rawAnswer = map['answer'];
        if (rawAnswer is! bool) return null;
        return DecisionResult(
          kind: kind,
          yesNo: rawAnswer,
          confidence: confidence,
          reason: reason,
        );

      case DecisionKind.pickOne:
        final rawChoice = map['choice'] ?? map['answer'] ?? map['option'];
        if (rawChoice is! String) return null;
        final trimmedChoice = rawChoice.trim();
        final matched = _matchOption(trimmedChoice, normalizedOptions);
        if (matched == null) return null;
        return DecisionResult(
          kind: kind,
          chosenOption: matched,
          confidence: confidence,
          reason: reason,
        );

      case DecisionKind.score:
        final rawScore = map['score'] ?? map['answer'];
        if (rawScore is! num || !rawScore.isFinite || rawScore % 1 != 0) {
          return null;
        }
        final score = rawScore.toInt();
        if (score < 0 || score > 10) return null;
        return DecisionResult(
          kind: kind,
          score: score,
          confidence: confidence,
          reason: reason,
        );
    }
  }

  static String? _matchOption(String candidate, List<String> options) {
    for (final option in options) {
      if (option == candidate) return option;
    }
    final lower = candidate.toLowerCase();
    for (final option in options) {
      if (option.toLowerCase() == lower) return option;
    }
    return null;
  }
}
