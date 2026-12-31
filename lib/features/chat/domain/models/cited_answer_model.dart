import 'dart:math' as math;

import 'message_citation.dart';
import 'tool_call_record.dart';

enum CitedSourceKind {
  web,
  wikipedia,
  arxiv,
  document,
}

/// Normalized source card backing bidirectional citations in an assistant reply.
class CitedSource {
  const CitedSource({
    required this.index,
    required this.title,
    required this.domain,
    required this.kind,
    this.url,
    this.snippet,
    this.publishedDate,
    this.ragCitation,
  });

  /// Zero-based index in the source strip (displayed to the user as `index + 1`).
  final int index;
  final String title;
  final String domain;
  final CitedSourceKind kind;
  final Uri? url;
  final String? snippet;
  final String? publishedDate;
  final MessageCitation? ragCitation;

  static final _letterOrDigit = RegExp('[A-Za-z0-9]');

  String get monogram {
    final source = domain.isNotEmpty ? domain : title;
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (_letterOrDigit.hasMatch(ch)) {
        return ch.toUpperCase();
      }
    }
    return '${index + 1}';
  }

  CitedSource copyWith({
    int? index,
    String? title,
    String? domain,
    CitedSourceKind? kind,
    Uri? url,
    String? snippet,
    String? publishedDate,
    MessageCitation? ragCitation,
  }) {
    return CitedSource(
      index: index ?? this.index,
      title: title ?? this.title,
      domain: domain ?? this.domain,
      kind: kind ?? this.kind,
      url: url ?? this.url,
      snippet: snippet ?? this.snippet,
      publishedDate: publishedDate ?? this.publishedDate,
      ragCitation: ragCitation ?? this.ragCitation,
    );
  }
}

enum CitedBlockKind {
  paragraph,
  heading,
  bulletItem,
  numberedItem,
  blockquote,
  rawMarkdown,
}

/// One sentence inside a prose block and the 0-based source indices it cites.
class CitedSentence {
  const CitedSentence({
    required this.text,
    required this.cites,
  });

  final String text;
  final List<int> cites;
}

/// Structural markdown block so headings, lists, blockquotes, code blocks, and
/// tables keep their layout while prose sentences get bidirectional citation UX.
class CitedBlock {
  const CitedBlock({
    required this.kind,
    this.headingLevel = 0,
    this.listMarker,
    this.rawMarkdown = '',
    this.sentences = const <CitedSentence>[],
  });

  final CitedBlockKind kind;
  final int headingLevel;
  final String? listMarker;
  final String rawMarkdown;
  final List<CitedSentence> sentences;
}

class CitedAnswerDocument {
  const CitedAnswerDocument({
    required this.sources,
    required this.blocks,
    required this.hasInlineCitations,
  });

  final List<CitedSource> sources;
  final List<CitedBlock> blocks;
  final bool hasInlineCitations;
}

/// Extracts unified web/RAG sources from a finished assistant turn and parses
/// the markdown answer into sentence-level bidirectional citations.
class CitedAnswerParser {
  const CitedAnswerParser._();

  static const Set<String> _searchToolNames = <String>{
    'web_search',
    'wikipedia_search',
    'arxiv_search',
    'fetch_url',
  };

  static const Set<String> _abbreviations = <String>{
    'mr',
    'mrs',
    'ms',
    'dr',
    'prof',
    'sr',
    'jr',
    'st',
    'vs',
    'etc',
    'eg',
    'ie',
    'fig',
    'no',
    'vol',
    'pp',
    'inc',
    'ltd',
    'corp',
    'approx',
    'dept',
    'est',
    'jan',
    'feb',
    'mar',
    'apr',
    'jun',
    'jul',
    'aug',
    'sep',
    'sept',
    'oct',
    'nov',
    'dec',
  };

  static const Set<String> _stopWords = <String>{
    'the',
    'and',
    'for',
    'with',
    'that',
    'this',
    'from',
    'are',
    'was',
    'were',
    'have',
    'has',
    'had',
    'not',
    'but',
    'you',
    'your',
    'they',
    'their',
    'them',
    'will',
    'would',
    'could',
    'should',
    'can',
    'into',
    'about',
    'more',
    'also',
    'than',
    'then',
    'when',
    'where',
    'what',
    'which',
    'while',
    'there',
    'these',
    'those',
    'some',
    'such',
    'only',
    'very',
    'just',
    'been',
    'being',
    'over',
    'after',
    'before',
    'between',
    'through',
    'during',
    'each',
    'most',
    'other',
    'many',
    'make',
    'made',
    'like',
    'does',
    'did',
    'its',
    'out',
    'use',
    'used',
    'using',
  };

  static const int _maxSources = 12;

  /// Builds a complete bidirectional cited answer model if the message has
  /// search or document sources; returns `null` for plain non-cited replies.
  static CitedAnswerDocument? build({
    required String content,
    required List<ToolCallRecord> toolCalls,
    required List<MessageCitation> ragCitations,
  }) {
    if (content.trim().isEmpty) return null;

    final sources = extractSources(
      toolCalls: toolCalls,
      ragCitations: ragCitations,
      content: content,
    );
    if (sources.isEmpty) return null;

    final blocks = parseBlocks(content: content, sources: sources);
    final hasAnyExplicit = blocks.any(
      (b) => b.sentences.any((s) => s.cites.isNotEmpty),
    );

    final finalBlocks = hasAnyExplicit
        ? blocks
        : _applyLexicalGroundingFallback(blocks, sources);

    final hasAnyCite = finalBlocks.any(
      (b) => b.sentences.any((s) => s.cites.isNotEmpty),
    );

    return CitedAnswerDocument(
      sources: sources,
      blocks: finalBlocks,
      hasInlineCitations: hasAnyCite,
    );
  }

  /// Extracts unified, deduplicated sources from search tools, page reads,
  /// RAG passages, and (when grounded) inline markdown links.
  static List<CitedSource> extractSources({
    required List<ToolCallRecord> toolCalls,
    required List<MessageCitation> ragCitations,
    required String content,
  }) {
    final sources = <CitedSource>[];
    final urlToIndex = <String, int>{};
    final ragKeys = <String>{};

    void upsertWebSource({
      required String title,
      required Uri uri,
      required CitedSourceKind kind,
      String? snippet,
      String? publishedDate,
    }) {
      if (sources.length >= _maxSources) return;
      final canonical = _canonicalUrl(uri);
      final domain = _cleanDomain(uri.host);
      if (domain.isEmpty) return;

      final cleanTitle = _cleanTitle(title, fallback: domain);
      final cleanSnippet = _cleanSnippet(snippet);

      final existingIdx = urlToIndex[canonical];
      if (existingIdx != null) {
        final existing = sources[existingIdx];
        final betterTitle =
            existing.title == existing.domain && cleanTitle != domain
                ? cleanTitle
                : existing.title;
        final betterSnippet =
            (existing.snippet == null || existing.snippet!.isEmpty)
                ? cleanSnippet
                : existing.snippet;
        sources[existingIdx] = existing.copyWith(
          title: betterTitle,
          snippet: betterSnippet,
          publishedDate: existing.publishedDate ?? publishedDate,
        );
        return;
      }

      urlToIndex[canonical] = sources.length;
      sources.add(
        CitedSource(
          index: sources.length,
          title: cleanTitle,
          domain: domain,
          kind: kind,
          url: uri,
          snippet: cleanSnippet,
          publishedDate: publishedDate,
        ),
      );
    }

    var hadSearchTool = false;

    for (final record in toolCalls) {
      if (!_searchToolNames.contains(record.toolName)) continue;
      if (record.status == ToolCallStatus.failed ||
          record.status == ToolCallStatus.blocked ||
          record.status == ToolCallStatus.cancelled) {
        continue;
      }
      final raw = record.rawOutput;
      if (raw == null || raw.trim().isEmpty) continue;
      hadSearchTool = true;

      final kind = switch (record.toolName) {
        'wikipedia_search' => CitedSourceKind.wikipedia,
        'arxiv_search' => CitedSourceKind.arxiv,
        _ => CitedSourceKind.web,
      };

      if (record.toolName == 'fetch_url') {
        _extractFromFetchUrlOutput(raw, upsertWebSource);
      } else {
        final foundStructured = _extractFromFormattedSearchOutput(
          raw,
          kind,
          upsertWebSource,
        );
        if (!foundStructured) {
          _extractFallbackUrls(raw, kind, upsertWebSource);
        }
      }
    }

    // Add RAG document passages
    for (final c in ragCitations) {
      if (sources.length >= _maxSources) break;
      final key =
          '${c.documentId ?? ''}|${c.chunkId ?? ''}|${c.filename}|${c.page ?? -1}|${c.section ?? -1}';
      if (!ragKeys.add(key)) continue;
      // The card is narrow: the innermost heading says the most.
      final heading = c.headingPath?.split(' > ').last ?? '';
      final domain = c.page == null && heading.isNotEmpty
          ? heading
          : c.locationDetail ?? 'Document';
      sources.add(
        CitedSource(
          index: sources.length,
          title: c.filename,
          domain: domain,
          kind: CitedSourceKind.document,
          snippet: c.excerpt.trim(),
          ragCitation: c,
        ),
      );
    }

    // Native grounding / inline markdown links in content:
    // - If a search tool already ran, merge any additional cited http(s) URLs.
    // - If NO search tool ran and NO RAG citations exist, only activate if the
    //   reply contains explicit citation-style web links (parenthesized links,
    //   numbered links like [1](url), or >= 2 distinct web domains).
    final inlineLinks = _extractInlineMarkdownLinks(content);
    if (inlineLinks.isNotEmpty) {
      final distinctHosts = <String>{
        for (final link in inlineLinks) _cleanDomain(link.uri.host),
      }..remove('');
      final looksLikeNativeGrounded = hadSearchTool ||
          inlineLinks.any((l) => l.parenthesized || l.isNumericLabel) ||
          distinctHosts.length >= 2;
      if (looksLikeNativeGrounded) {
        for (final link in inlineLinks) {
          final host = _cleanDomain(link.uri.host);
          final kind = host.contains('wikipedia.org')
              ? CitedSourceKind.wikipedia
              : host.contains('arxiv.org')
                  ? CitedSourceKind.arxiv
                  : CitedSourceKind.web;
          upsertWebSource(
            title: link.label,
            uri: link.uri,
            kind: kind,
          );
        }
      }
    }

    return sources;
  }

  static bool _extractFromFormattedSearchOutput(
    String raw,
    CitedSourceKind kind,
    void Function({
      required String title,
      required Uri uri,
      required CitedSourceKind kind,
      String? snippet,
      String? publishedDate,
    }) onSource,
  ) {
    final blockRe = RegExp(
      r'\[Source\s+\d+\]\s*Title:\s*(.+?)\r?\nURL:\s*(https?://\S+)',
      caseSensitive: false,
    );
    final matches = blockRe.allMatches(raw).toList(growable: false);
    if (matches.isEmpty) return false;

    for (var i = 0; i < matches.length; i++) {
      final m = matches[i];
      final title = (m.group(1) ?? '').trim();
      final rawUrl =
          (m.group(2) ?? '').trim().replaceAll(RegExp(r'[.,;)\]]+$'), '');
      final uri = Uri.tryParse(rawUrl);
      if (uri == null || uri.host.isEmpty) continue;

      final blockEnd =
          i + 1 < matches.length ? matches[i + 1].start : raw.length;
      final rest = raw.substring(m.end, blockEnd);

      String? published;
      final pubMatch =
          RegExp(r'Published:\s*(.+)', caseSensitive: false).firstMatch(rest);
      if (pubMatch != null) {
        published = pubMatch.group(1)?.trim();
      }

      String? snippet;
      final snipMatch = RegExp(
        r'Snippet:\s*([\s\S]*?)(?:\r?\n(?:Content:|Fallback note:|$))',
        caseSensitive: false,
      ).firstMatch(rest);
      if (snipMatch != null) {
        snippet = snipMatch.group(1)?.trim();
      } else {
        final contentMatch = RegExp(
          r'Content:\s*\r?\n([\s\S]+)',
          caseSensitive: false,
        ).firstMatch(rest);
        if (contentMatch != null) {
          snippet = contentMatch.group(1)?.trim();
        }
      }

      onSource(
        title: title,
        uri: uri,
        kind: kind,
        snippet: snippet,
        publishedDate: published,
      );
    }
    return true;
  }

  static void _extractFromFetchUrlOutput(
    String raw,
    void Function({
      required String title,
      required Uri uri,
      required CitedSourceKind kind,
      String? snippet,
      String? publishedDate,
    }) onSource,
  ) {
    final pageMatch =
        RegExp(r'^Page:\s*(https?://\S+)', multiLine: true).firstMatch(raw);
    if (pageMatch == null) return;
    final uri = Uri.tryParse(pageMatch.group(1)!.trim());
    if (uri == null || uri.host.isEmpty) return;

    final bodyStart = raw.indexOf('\n\n');
    final body = bodyStart >= 0 ? raw.substring(bodyStart + 2).trim() : '';
    var title = _cleanDomain(uri.host);
    final headingMatch =
        RegExp(r'^#{1,3}\s+(.+)$', multiLine: true).firstMatch(body);
    if (headingMatch != null) {
      title = headingMatch.group(1)!.trim();
    }
    final kind = uri.host.contains('wikipedia.org')
        ? CitedSourceKind.wikipedia
        : uri.host.contains('arxiv.org')
            ? CitedSourceKind.arxiv
            : CitedSourceKind.web;

    onSource(
      title: title,
      uri: uri,
      kind: kind,
      snippet: body,
    );
  }

  static void _extractFallbackUrls(
    String raw,
    CitedSourceKind kind,
    void Function({
      required String title,
      required Uri uri,
      required CitedSourceKind kind,
      String? snippet,
      String? publishedDate,
    }) onSource,
  ) {
    for (final match in RegExp(r'https?://[^\s)\]"<>]+').allMatches(raw)) {
      final cleaned = match.group(0)!.replaceAll(RegExp(r'[.,;]+$'), '');
      final uri = Uri.tryParse(cleaned);
      if (uri == null || uri.host.isEmpty) continue;
      onSource(
        title: _cleanDomain(uri.host),
        uri: uri,
        kind: kind,
      );
    }
  }

  static List<
          ({String label, Uri uri, bool parenthesized, bool isNumericLabel})>
      _extractInlineMarkdownLinks(String content) {
    final stripped =
        content.replaceAll(RegExp(r'```[\s\S]*?```|`[^`\n]+`'), '');
    final re = RegExp(r'(\()?(?<!!)\[([^\[\]]+)\]\((https?://[^)\s]+)\)(\))?');
    final out =
        <({String label, Uri uri, bool parenthesized, bool isNumericLabel})>[];
    for (final m in re.allMatches(stripped)) {
      final label = (m.group(2) ?? '').trim();
      final rawUrl = (m.group(3) ?? '').trim();
      final uri = Uri.tryParse(rawUrl);
      if (uri == null || uri.host.isEmpty) continue;
      final parenthesized = m.group(1) != null && m.group(4) != null;
      final isNumeric =
          RegExp(r'^(?:Source\s+)?\d+$', caseSensitive: false).hasMatch(label);
      out.add((
        label: label,
        uri: uri,
        parenthesized: parenthesized,
        isNumericLabel: isNumeric,
      ));
    }
    return out;
  }

  /// Parses markdown content into structural blocks and sentence-level cites.
  static List<CitedBlock> parseBlocks({
    required String content,
    required List<CitedSource> sources,
  }) {
    final lines = content.replaceAll('\r\n', '\n').split('\n');
    final blocks = <CitedBlock>[];
    var i = 0;

    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      // 1. Fenced code block
      if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
        final fence = trimmed.startsWith('```') ? '```' : '~~~';
        final buf = StringBuffer()..writeln(line);
        i++;
        while (i < lines.length) {
          buf.writeln(lines[i]);
          if (lines[i].trim().startsWith(fence)) {
            i++;
            break;
          }
          i++;
        }
        blocks.add(
          CitedBlock(
            kind: CitedBlockKind.rawMarkdown,
            rawMarkdown: buf.toString().trimRight(),
          ),
        );
        continue;
      }

      // 2. Markdown table (header + separator row)
      if (trimmed.contains('|') &&
          i + 1 < lines.length &&
          RegExp(r'^\s*\|?[\s:-]+\|[\s|:-]*$').hasMatch(lines[i + 1])) {
        final buf = StringBuffer();
        while (i < lines.length && lines[i].trim().contains('|')) {
          buf.writeln(lines[i]);
          i++;
        }
        blocks.add(
          CitedBlock(
            kind: CitedBlockKind.rawMarkdown,
            rawMarkdown: buf.toString().trimRight(),
          ),
        );
        continue;
      }

      // 3. Standalone image or horizontal rule
      if (RegExp(r'^!\[.*\]\(.*\)$').hasMatch(trimmed) ||
          RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
        blocks.add(
          CitedBlock(
            kind: CitedBlockKind.rawMarkdown,
            rawMarkdown: trimmed,
          ),
        );
        i++;
        continue;
      }

      // 4. Heading (#..###)
      final headingMatch = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(trimmed);
      if (headingMatch != null) {
        final level = headingMatch.group(1)!.length.clamp(1, 3);
        final body = headingMatch.group(2)!.trim();
        blocks.add(
          CitedBlock(
            kind: CitedBlockKind.heading,
            headingLevel: level,
            sentences: _parseSentences(body, sources),
          ),
        );
        i++;
        continue;
      }

      // 5. Blockquote
      if (trimmed.startsWith('>')) {
        final quoteLines = <String>[];
        while (i < lines.length && lines[i].trim().startsWith('>')) {
          quoteLines.add(lines[i].trim().replaceFirst(RegExp(r'^>\s?'), ''));
          i++;
        }
        blocks.add(
          CitedBlock(
            kind: CitedBlockKind.blockquote,
            sentences: _parseSentences(quoteLines.join(' '), sources),
          ),
        );
        continue;
      }

      // 6. Bullet list item
      final bulletMatch = RegExp(r'^[-*•]\s+(.+)$').firstMatch(trimmed);
      if (bulletMatch != null) {
        final buf = StringBuffer(bulletMatch.group(1)!.trim());
        i++;
        // Absorb indented continuation lines
        while (i < lines.length &&
            lines[i].startsWith('  ') &&
            lines[i].trim().isNotEmpty &&
            !RegExp(r'^[-*•]\s+|^\d+[.)]\s+').hasMatch(lines[i].trim())) {
          buf.write(' ');
          buf.write(lines[i].trim());
          i++;
        }
        blocks.add(
          CitedBlock(
            kind: CitedBlockKind.bulletItem,
            sentences: _parseSentences(buf.toString(), sources),
          ),
        );
        continue;
      }

      // 7. Numbered list item
      final numMatch = RegExp(r'^(\d+[.)])\s+(.+)$').firstMatch(trimmed);
      if (numMatch != null) {
        final marker = numMatch.group(1)!;
        final buf = StringBuffer(numMatch.group(2)!.trim());
        i++;
        while (i < lines.length &&
            lines[i].startsWith('  ') &&
            lines[i].trim().isNotEmpty &&
            !RegExp(r'^[-*•]\s+|^\d+[.)]\s+').hasMatch(lines[i].trim())) {
          buf.write(' ');
          buf.write(lines[i].trim());
          i++;
        }
        blocks.add(
          CitedBlock(
            kind: CitedBlockKind.numberedItem,
            listMarker: marker,
            sentences: _parseSentences(buf.toString(), sources),
          ),
        );
        continue;
      }

      // 8. Normal paragraph (merge contiguous non-special lines)
      final paraLines = <String>[];
      while (i < lines.length) {
        final cur = lines[i].trim();
        if (cur.isEmpty ||
            cur.startsWith('```') ||
            cur.startsWith('~~~') ||
            cur.startsWith('#') ||
            cur.startsWith('>') ||
            RegExp(r'^[-*•]\s+|^\d+[.)]\s+|^!\[.*\]\(.*\)$|^(-{3,}|\*{3,}|_{3,})$')
                .hasMatch(cur)) {
          break;
        }
        if (cur.contains('|') &&
            i + 1 < lines.length &&
            RegExp(r'^\s*\|?[\s:-]+\|[\s|:-]*$').hasMatch(lines[i + 1])) {
          break;
        }
        paraLines.add(cur);
        i++;
      }
      if (paraLines.isNotEmpty) {
        blocks.add(
          CitedBlock(
            kind: CitedBlockKind.paragraph,
            sentences: _parseSentences(paraLines.join(' '), sources),
          ),
        );
      }
    }

    return blocks;
  }

  static List<CitedSentence> _parseSentences(
    String text,
    List<CitedSource> sources,
  ) {
    final rawSentences = _splitIntoSentences(text);
    final out = <CitedSentence>[];
    for (final raw in rawSentences) {
      final extracted = _extractSentenceCitations(raw, sources);
      if (extracted.text.trim().isNotEmpty || extracted.cites.isNotEmpty) {
        out.add(extracted);
      }
    }
    return out;
  }

  /// Splits prose into sentences while ignoring dots inside URLs, inline code,
  /// abbreviations (`Dr.`, `e.g.`), and decimal numbers (`3.14`), and keeping
  /// trailing `[1]` / `([Site](url))` markers attached to the sentence they follow.
  static List<String> _splitIntoSentences(String text) {
    if (text.trim().isEmpty) return const <String>[];

    final out = <String>[];
    var start = 0;
    var inBackticks = false;
    var parenDepth = 0;
    var bracketDepth = 0;

    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (ch == '`') {
        inBackticks = !inBackticks;
        continue;
      }
      if (inBackticks) continue;

      if (ch == '[') {
        bracketDepth++;
        continue;
      }
      if (ch == ']' && bracketDepth > 0) {
        bracketDepth--;
        continue;
      }
      if (ch == '(') {
        parenDepth++;
        continue;
      }
      if (ch == ')' && parenDepth > 0) {
        parenDepth--;
        continue;
      }

      if (bracketDepth > 0 || parenDepth > 0) continue;

      final isSentenceEnd = ch == '.' || ch == '!' || ch == '?' || ch == '。';
      if (!isSentenceEnd) continue;

      // Skip decimals (e.g. 3.14) and ellipses (...)
      if (ch == '.') {
        final prevIsDigit = i > 0 && _isDigit(text.codeUnitAt(i - 1));
        final nextIsDigit =
            i + 1 < text.length && _isDigit(text.codeUnitAt(i + 1));
        if (prevIsDigit && nextIsDigit) continue;
        if (i + 1 < text.length && text[i + 1] == '.') continue;
        if (i > 0 && text[i - 1] == '.') continue;
        if (_endsWithAbbreviation(text, i)) continue;
      }

      // Absorb closing quotes/parens immediately after punctuation
      var end = i + 1;
      while (end < text.length &&
          (text[end] == '"' ||
              text[end] == '\'' ||
              text[end] == '”' ||
              text[end] == ')' ||
              text[end] == '*')) {
        end++;
      }

      // Absorb immediately following trailing citation tokens like ` [1][2]`
      // or ` ([Source](https://...))` before starting the next sentence.
      while (end < text.length) {
        final rem = text.substring(end);
        final citeTail = RegExp(
          r'^(?:\s*(?:\[(?:Source\s+)?\d+(?:\s*,\s*(?:Source\s+)?\d+)*\](?!\()|\(\[[^\[\]]+\]\(https?://[^)\s]+\)\)))',
          caseSensitive: false,
        ).firstMatch(rem);
        if (citeTail != null) {
          end += citeTail.end;
        } else {
          break;
        }
      }

      // Must be followed by whitespace or end-of-string to split
      if (end < text.length && !RegExp(r'\s').hasMatch(text[end])) {
        continue;
      }

      final piece = text.substring(start, end).trim();
      if (piece.isNotEmpty) {
        out.add(piece);
      }
      i = end - 1;
      start = end;
    }

    if (start < text.length) {
      final tail = text.substring(start).trim();
      if (tail.isNotEmpty) {
        out.add(tail);
      }
    }

    return out;
  }

  static bool _isDigit(int codeUnit) => codeUnit >= 48 && codeUnit <= 57;

  static bool _endsWithAbbreviation(String text, int dotIndex) {
    var j = dotIndex - 1;
    while (j >= 0 && RegExp(r'[A-Za-z]').hasMatch(text[j])) {
      j--;
    }
    final word = text.substring(j + 1, dotIndex).toLowerCase();
    if (word.isEmpty) return false;
    if (_abbreviations.contains(word)) return true;
    // Single-letter initials like "U.S." or "J. K."
    if (word.length == 1 && j >= 0 && text[j] == '.') return true;
    return false;
  }

  static CitedSentence _extractSentenceCitations(
    String sentence,
    List<CitedSource> sources,
  ) {
    final cited = <int>{};
    final codeSpanRe = RegExp(r'`[^`\n]+`');

    // Protect inline code spans from citation matching
    final codeSpans = <String>[];
    var work = sentence.replaceAllMapped(codeSpanRe, (m) {
      final token = '\u0000CODE${codeSpans.length}\u0000';
      codeSpans.add(m.group(0)!);
      return token;
    });

    // 1. Match markdown links `[Label](https://...)` (with optional enclosing parens)
    work = work.replaceAllMapped(
      RegExp(r'(\s*\()?\s*(?<!!)\[([^\[\]]+)\]\((https?://[^)\s]+)\)(\))?'),
      (m) {
        final hasOpenParen = m.group(1) != null;
        final label = (m.group(2) ?? '').trim();
        final rawUrl = (m.group(3) ?? '').trim();
        final hasCloseParen = m.group(4) != null;
        final uri = Uri.tryParse(rawUrl);
        final matchedIdx = uri != null ? _matchSourceByUri(uri, sources) : null;
        if (matchedIdx == null) return m.group(0)!;

        cited.add(matchedIdx);
        final isParenthesizedCitation = hasOpenParen && hasCloseParen;
        final isMetaLabel = _isMetaCitationLabel(label, sources[matchedIdx]);
        if (isParenthesizedCitation || isMetaLabel) {
          return '';
        }
        // Label is part of the grammatical sentence: keep the words, drop the raw link
        return '${hasOpenParen ? m.group(1)! : ' '}$label${hasCloseParen ? ')' : ''}';
      },
    );

    // 2. Match `[Source 1]`, `[Source 1, 2]`, `[Source 1, Source 2]`
    work = work.replaceAllMapped(
      RegExp(
        r'\s*\[Source\s+(\d+(?:\s*,\s*(?:Source\s+)?\d+)*)\](?!\()',
        caseSensitive: false,
      ),
      (m) {
        final nums = RegExp(r'\d+')
            .allMatches(m.group(1)!)
            .map((nm) => int.tryParse(nm.group(0)!))
            .whereType<int>()
            .where((n) => n >= 1 && n <= sources.length)
            .toList();
        if (nums.isEmpty) return m.group(0)!;
        for (final n in nums) {
          cited.add(n - 1);
        }
        return '';
      },
    );

    // 3. Match exact RAG document labels like `[report.pdf, page 3]`
    for (var idx = 0; idx < sources.length; idx++) {
      final rag = sources[idx].ragCitation;
      if (rag == null) continue;
      final candidates = <String>[
        if (rag.page != null) '[${rag.filename}, page ${rag.page}]',
        if (rag.page != null) '[${rag.filename}, p. ${rag.page}]',
        if (rag.section != null) '[${rag.filename}, section ${rag.section}]',
        '[${rag.filename}]',
      ];
      for (final label in candidates) {
        final re = RegExp(r'\s*' + RegExp.escape(label) + r'(?!\()');
        if (re.hasMatch(work)) {
          cited.add(idx);
          work = work.replaceAll(re, '');
        }
      }
    }

    // 4. Match bare numeric brackets `[1]`, `[2]`, `[1, 2]`, `[[1]]`
    work = work.replaceAllMapped(
      RegExp(r'\s*\[{1,2}(\d+(?:\s*,\s*\d+)*)\]{1,2}(?!\()'),
      (m) {
        final nums = RegExp(r'\d+')
            .allMatches(m.group(1)!)
            .map((nm) => int.tryParse(nm.group(0)!))
            .whereType<int>()
            .where((n) => n >= 1 && n <= sources.length)
            .toList();
        if (nums.isEmpty) return m.group(0)!;
        for (final n in nums) {
          cited.add(n - 1);
        }
        return '';
      },
    );

    // Restore protected inline code spans
    for (var i = 0; i < codeSpans.length; i++) {
      work = work.replaceFirst('\u0000CODE$i\u0000', codeSpans[i]);
    }

    // Tidy any punctuation/spacing artifacts left by stripped citation tags
    work = work
        .replaceAll(RegExp(r'\(\s*\)'), '')
        .replaceAllMapped(
          // Only after a removed citation: French puts a space before "?".
          RegExp(cited.isEmpty ? r'(?!)' : r'[ \t]+([.,;:!?])(?!\[)'),
          (m) => m.group(1)!,
        )
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .trim();

    final sortedCites = cited.toList()..sort();
    return CitedSentence(text: work, cites: sortedCites);
  }

  static int? _matchSourceByUri(Uri uri, List<CitedSource> sources) {
    final canonical = _canonicalUrl(uri);
    for (final s in sources) {
      if (s.url != null && _canonicalUrl(s.url!) == canonical) {
        return s.index;
      }
    }
    final host = _cleanDomain(uri.host);
    final hostMatches = [
      for (final s in sources)
        if (s.url != null && _cleanDomain(s.url!.host) == host) s.index,
    ];
    if (hostMatches.length == 1) return hostMatches.first;
    return null;
  }

  static bool _isMetaCitationLabel(String label, CitedSource source) {
    final lower = label.toLowerCase().trim();
    if (lower.isEmpty) return true;
    if (RegExp(r'^(?:source\s+)?\d+$').hasMatch(lower)) return true;
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return true;
    }
    final cleanLabel = lower.replaceFirst(RegExp(r'^www\.'), '');
    if (cleanLabel == source.domain.toLowerCase()) return true;
    if (cleanLabel == source.title.toLowerCase()) return true;
    // Domain-like bare label e.g. "lonelyplanet.com"
    if (RegExp(r'^[a-z0-9.-]+\.[a-z]{2,}$').hasMatch(cleanLabel)) return true;
    return false;
  }

  /// Deterministic lexical overlap fallback when a small model summarized
  /// retrieved search/RAG sources without writing inline `[1]` markers.
  static List<CitedBlock> _applyLexicalGroundingFallback(
    List<CitedBlock> blocks,
    List<CitedSource> sources,
  ) {
    final sourceTokens = <Set<String>>[
      for (final s in sources)
        _significantTokens('${s.title} ${s.snippet ?? ''} ${s.domain}'),
    ];

    return [
      for (final block in blocks)
        if (block.kind == CitedBlockKind.rawMarkdown ||
            block.kind == CitedBlockKind.heading)
          block
        else
          CitedBlock(
            kind: block.kind,
            headingLevel: block.headingLevel,
            listMarker: block.listMarker,
            rawMarkdown: block.rawMarkdown,
            sentences: [
              for (final s in block.sentences)
                _groundSentenceLexically(s, sourceTokens),
            ],
          ),
    ];
  }

  static CitedSentence _groundSentenceLexically(
    CitedSentence sentence,
    List<Set<String>> sourceTokens,
  ) {
    if (sentence.text.length < 24) return sentence;
    final sTokens = _significantTokens(sentence.text);
    if (sTokens.length < 3) return sentence;

    final scored = <({int index, double score, int overlap})>[];
    for (var i = 0; i < sourceTokens.length; i++) {
      final ref = sourceTokens[i];
      if (ref.isEmpty) continue;
      var overlap = 0;
      var weighted = 0.0;
      for (final tok in sTokens) {
        if (ref.contains(tok)) {
          overlap++;
          final isNumOrLong = RegExp(r'\d').hasMatch(tok) || tok.length >= 7;
          weighted += isNumOrLong ? 1.5 : 1.0;
        }
      }
      final ratio = weighted / math.max(3, sTokens.length);
      if ((overlap >= 2 && ratio >= 0.16) || overlap >= 3) {
        scored.add((index: i, score: weighted * ratio, overlap: overlap));
      }
    }

    if (scored.isEmpty) return sentence;
    scored.sort((a, b) => b.score.compareTo(a.score));
    final topScore = scored.first.score;
    final picked = <int>[scored.first.index];
    if (scored.length > 1 && scored[1].score >= topScore * 0.65) {
      picked.add(scored[1].index);
    }
    picked.sort();
    return CitedSentence(text: sentence.text, cites: picked);
  }

  static Set<String> _significantTokens(String text) {
    final cleaned = text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    final out = <String>{};
    for (final word in cleaned.split(RegExp(r'\s+'))) {
      if (word.length < 3) continue;
      if (_stopWords.contains(word)) continue;
      out.add(word);
    }
    return out;
  }

  static String _canonicalUrl(Uri uri) {
    final host = _cleanDomain(uri.host);
    var path = uri.path;
    if (path.endsWith('/') && path.length > 1) {
      path = path.substring(0, path.length - 1);
    }
    final query = uri.hasQuery ? '?${uri.query}' : '';
    return '$host$path$query';
  }

  static String _cleanDomain(String host) {
    var h = host.trim().toLowerCase();
    if (h.startsWith('www.')) h = h.substring(4);
    if (h.startsWith('m.')) h = h.substring(2);
    return h;
  }

  static String _cleanTitle(String raw, {required String fallback}) {
    final cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return fallback;
    return cleaned;
  }

  static String? _cleanSnippet(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return null;
    return cleaned.length > 600 ? '${cleaned.substring(0, 597)}…' : cleaned;
  }
}
