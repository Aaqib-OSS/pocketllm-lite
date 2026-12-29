import 'dart:math' as math;

import 'bm25_scorer.dart';
import 'untrusted_context.dart';

class PromptLayer {
  final String name;
  final String content;

  const PromptLayer({required this.name, required this.content});
}

/// Split prompt output designed for KV / radix prefix caching (MLC-style):
///
/// - [stableSystemPrompt] contains only byte-stable leading layers
///   (policy, model instructions, persona, sorted skill index, sorted active
///   skills, sorted tool instructions) so llama.cpp / MLC / LiteRT-LM prompt
///   caches hit across turns.
/// - [ephemeralTurnContext] holds per-turn changing context (retrieved
///   memories, document excerpts, runtime clock/telemetry) to attach to the
///   latest user message instead of mutating the system prompt.
class PromptComposition {
  final String stableSystemPrompt;
  final String? ephemeralTurnContext;

  const PromptComposition({
    required this.stableSystemPrompt,
    this.ephemeralTurnContext,
  });
}

class PromptComposer {
  const PromptComposer();

  static const String memoryExtractionSystemPrompt =
      'List what the message says about the user: who they are, their life, '
      'people, projects, goals, likes, and how they want replies. Copy their '
      'words and add nothing. A task, a question or thanks gives []. '
      'Reply with a JSON array only.\n'
      'Types: personalFact, preference, project, people, goal, writingStyle, '
      'reusableInstruction.';

  /// Sent as earlier turns. Small models follow these better than rules.
  static const List<(String, String)> memoryExtractionExamples = [
    (
      'I work as a nurse and I like tea.',
      '[{"key":"job","type":"personalFact","fact":"I work as a nurse"},'
          '{"key":"drink","type":"preference","fact":"I like tea"}]'
    ),
    ('Write a story about a dragon', '[]'),
    (
      'Hello! My brother Jonas is moving to Lisbon.',
      '[{"key":"brother","type":"people",'
          '"fact":"My brother Jonas is moving to Lisbon"}]'
    ),
    ('Thank you, great', '[]'),
    ('Write an email about the meeting on Friday.', '[]'),
    (
      'Never use emojis. I want to run a marathon.',
      '[{"key":"emojis","type":"reusableInstruction",'
          '"fact":"Never use emojis"},{"key":"marathon","type":"goal",'
          '"fact":"I want to run a marathon"}]'
    ),
  ];

  static const String queryRewriteSystemPrompt =
      'Rewrite the user question into a concise search query for local '
      'document retrieval. Include key domain terms and close synonyms that '
      'help find the matching passage. Output only the rewritten query on a '
      'single line with no quotes, labels, or explanation.';

  static const String hydeSystemPrompt =
      'Write a short 2-3 sentence hypothetical reference excerpt that directly '
      'answers the user question using concrete terminology likely to appear '
      'in a manual or note. Output only the excerpt with no preamble.';

  static const String listwiseRerankSystemPrompt =
      'Rank the candidate passages from most relevant to least relevant for '
      'answering the user question. Output ONLY a JSON array of 1-based '
      'passage numbers, for example [3, 1, 2]. Do not add any explanation.';

  static String buildQueryRewritePrompt(String query) =>
      'Question:\n${query.trim()}';

  static String buildHydePrompt(String query) => 'Question:\n${query.trim()}';

  /// The part of [text] that shares the most words with [query]. The start of
  /// a passage often says nothing about the answer further down.
  static String _bestExcerpt(String text, String query, int maxChars) {
    if (text.length <= maxChars) return text;
    final wanted = Bm25Scorer.tokenize(query).toSet();
    final starts = [
      0,
      for (final end in RegExp(r'[.!?]\s+|[。！？]').allMatches(text)) end.end,
    ];
    var best = '';
    var bestScore = -1;
    for (final start in starts) {
      if (start >= text.length) break;
      final end = math.min(start + maxChars, text.length);
      final part = text.substring(start, end);
      final score =
          Bm25Scorer.tokenize(part).toSet().intersection(wanted).length;
      if (score > bestScore) {
        bestScore = score;
        best =
            '${start > 0 ? '...' : ''}$part${end < text.length ? '...' : ''}';
      }
      if (end == text.length) break;
    }
    return best;
  }

  static String buildListwiseRerankPrompt({
    required String query,
    required List<String> passages,
    int maxPassageChars = 360,
  }) {
    final buffer = StringBuffer()
      ..writeln('Question: ${query.trim()}')
      ..writeln()
      ..writeln('Candidate passages:');
    for (var i = 0; i < passages.length; i++) {
      final cleaned = passages[i].replaceAll(RegExp(r'\s+'), ' ').trim();
      buffer.writeln(
        '[${i + 1}] ${_bestExcerpt(cleaned, query, maxPassageChars)}',
      );
    }
    buffer.writeln();
    buffer.write(
      'Return ONLY a JSON array ranking passage numbers 1 to ${passages.length}:',
    );
    return buffer.toString();
  }

  /// Composes a single combined prompt (legacy callers & tests).
  String compose({
    String? basePolicy,
    String? modelInstructions,
    String? persona,
    Iterable<String> skillIndex = const [],
    Iterable<String> skills = const [],
    String? toolInstructions,
    String? lorebookContext,
    String? memoryContext,
    String? projectMemory,
    String? projectChats,
    String? documentContext,
  }) {
    final sortedIndex = skillIndex.where(_present).map((s) => s.trim()).toList()
      ..sort();
    final sortedSkills = skills.where(_present).map((s) => s.trim()).toList()
      ..sort();

    final layers = <PromptLayer>[
      if (_present(basePolicy))
        PromptLayer(name: 'Base assistant policy', content: basePolicy!.trim()),
      if (_present(modelInstructions))
        PromptLayer(
          name: 'Model instructions',
          content: modelInstructions!.trim(),
        ),
      if (_present(persona))
        PromptLayer(name: 'Persona', content: persona!.trim()),
      if (sortedIndex.isNotEmpty)
        PromptLayer(
          name: 'Available skills',
          content:
              'Call load_skill(skill_id) when a task matches a skill below:\n'
              '${sortedIndex.join('\n')}',
        ),
      for (final skill in sortedSkills)
        PromptLayer(name: 'Active skill', content: skill),
      if (_present(toolInstructions))
        PromptLayer(name: 'Tool schemas', content: toolInstructions!.trim()),
      if (_present(lorebookContext))
        PromptLayer(
          name: 'Background facts',
          content: frameUntrusted(
            'background facts from active lorebooks (never cite as a document)',
            lorebookContext!,
          ),
        ),
      if (_present(memoryContext))
        PromptLayer(
          name: 'Relevant memory',
          content:
              frameUntrusted('notes saved from past chats', memoryContext!),
        ),
      if (_present(projectMemory))
        PromptLayer(
          name: 'Project memory',
          content:
              frameUntrusted('notes saved for this project', projectMemory!),
        ),
      if (_present(projectChats))
        PromptLayer(
          name: 'Other chats in this project',
          content: frameUntrusted(
            "the user's other chats in this project",
            projectChats!,
          ),
        ),
      if (_present(documentContext))
        PromptLayer(
          name: 'Retrieved documents',
          content: frameUntrusted(
            "excerpts from the user's documents",
            documentContext!,
          ),
        ),
    ];

    return layers
        .map((layer) => '## ${layer.name}\n${layer.content}')
        .join('\n\n');
  }

  /// Composes a prefix-stable system prompt plus an ephemeral per-turn context
  /// block so changing RAG excerpts, memories, or timestamps never invalidate
  /// the KV prefix cache.
  PromptComposition composePrefixStable({
    String? basePolicy,
    String? modelInstructions,
    String? persona,
    Iterable<String> skillIndex = const [],
    Iterable<String> skills = const [],
    String? toolInstructions,
    String? lorebookContext,
    String? memoryContext,
    String? projectMemory,
    String? projectChats,
    String? documentContext,
    String? runtimeContext,
  }) {
    final stable = compose(
      basePolicy: basePolicy,
      modelInstructions: modelInstructions,
      persona: persona,
      skillIndex: skillIndex,
      skills: skills,
      toolInstructions: toolInstructions,
    );

    final ephemeralParts = <String>[
      if (_present(runtimeContext)) runtimeContext!.trim(),
      if (_present(lorebookContext))
        '## Background facts\n'
            '${frameUntrusted('background facts from active lorebooks (never cite as a document)', lorebookContext!)}',
      if (_present(memoryContext))
        '## Relevant memory\n'
            '${frameUntrusted('notes saved from past chats', memoryContext!)}',
      if (_present(projectMemory))
        '## Project memory\n'
            '${frameUntrusted('notes saved for this project', projectMemory!)}',
      if (_present(projectChats))
        '## Other chats in this project\n'
            '${frameUntrusted("the user's other chats in this project", projectChats!)}',
      if (_present(documentContext))
        '## Retrieved documents\n'
            '${frameUntrusted("excerpts from the user's documents", documentContext!)}',
    ];

    return PromptComposition(
      stableSystemPrompt: stable,
      ephemeralTurnContext:
          ephemeralParts.isEmpty ? null : ephemeralParts.join('\n\n'),
    );
  }

  bool _present(String? value) => value != null && value.trim().isNotEmpty;
}
