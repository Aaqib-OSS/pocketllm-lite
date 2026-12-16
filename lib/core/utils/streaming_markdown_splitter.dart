/// Result of splitting a streaming markdown string into completed top-level
/// blocks and one active tail.
///
/// Joining [completedBlocks] followed by [tail] reproduces the original input
/// verbatim.
class StreamingMarkdownSplit {
  const StreamingMarkdownSplit({
    required this.completedBlocks,
    required this.tail,
  });

  final List<String> completedBlocks;
  final String tail;
}

/// Splits streaming [input] markdown into conservative completed top-level
/// blocks plus one active tail.
///
/// When unsure whether a construct is finished, text stays in [tail]. Never
/// splits inside fenced code blocks (backtick or tilde, any length, indented or
/// unclosed), lists (including loose lists and indented continuations),
/// blockquotes, tables, indented code blocks, multi-line HTML blocks, or `$$`
/// math blocks. Supports both LF and CRLF line endings and always satisfies
/// `completedBlocks.join() + tail == input`.
StreamingMarkdownSplit splitStreamingMarkdown(String input) {
  if (input.isEmpty) {
    return const StreamingMarkdownSplit(completedBlocks: <String>[], tail: '');
  }

  final lines = _scanLines(input);
  final completed = <String>[];

  var blockStart = 0;
  var blockKind = _BlockKind.none;
  _FenceInfo? openFence;
  var inNestedMath = false;
  String? htmlCloseToken;
  var afterBlank = false;

  void commitAt(int offset) {
    if (offset > blockStart) {
      completed.add(input.substring(blockStart, offset));
      blockStart = offset;
    }
    blockKind = _BlockKind.none;
    openFence = null;
    inNestedMath = false;
    htmlCloseToken = null;
    afterBlank = false;
  }

  void processLine(_Line line) {
    if (openFence != null) {
      final bool allowAnyIndent;
      final String candidate;
      if (blockKind == _BlockKind.blockquote) {
        allowAnyIndent = true;
        candidate = _isBlockquoteLine(line.content)
            ? _stripBlockquotePrefixes(line.content)
            : line.content;
      } else if (blockKind == _BlockKind.list) {
        allowAnyIndent = true;
        candidate = line.content;
      } else {
        allowAnyIndent = false;
        candidate = line.content;
      }

      if (line.hasNewline &&
          _isClosingFence(
            candidate,
            openFence!,
            allowAnyIndent: allowAnyIndent,
          )) {
        if (blockKind == _BlockKind.fencedCode) {
          commitAt(line.end);
        } else {
          openFence = null;
        }
      }
      return;
    }

    if (blockKind == _BlockKind.mathBlock || inNestedMath) {
      final candidate =
          blockKind == _BlockKind.blockquote && _isBlockquoteLine(line.content)
              ? _stripBlockquotePrefixes(line.content)
              : line.content;
      if (line.hasNewline && _isMathFenceClose(candidate)) {
        if (blockKind == _BlockKind.mathBlock) {
          blockKind = _BlockKind.normal;
        } else {
          inNestedMath = false;
        }
      }
      return;
    }

    if (blockKind == _BlockKind.htmlBlock) {
      if (line.hasNewline &&
          _containsHtmlClose(line.content, htmlCloseToken!)) {
        blockKind = _BlockKind.normal;
        htmlCloseToken = null;
      }
      return;
    }

    switch (blockKind) {
      case _BlockKind.none:
        if (_isBlank(line.content)) {
          return;
        }
        final fence = _parseOpeningFence(line.content, allowAnyIndent: false);
        if (fence != null) {
          blockKind = _BlockKind.fencedCode;
          openFence = fence;
          return;
        }
        if (_isMathFenceOpen(line.content)) {
          blockKind = _BlockKind.mathBlock;
          return;
        }
        final htmlClose = _parseHtmlBlockOpen(line.content);
        if (htmlClose != null) {
          blockKind = _BlockKind.htmlBlock;
          htmlCloseToken = htmlClose;
          return;
        }
        if (_isIndentedCodeLine(line.content)) {
          blockKind = _BlockKind.indentedCode;
          return;
        }
        if (_isBlockquoteLine(line.content)) {
          blockKind = _BlockKind.blockquote;
          final inner = _stripBlockquotePrefixes(line.content);
          final innerFence = _parseOpeningFence(inner, allowAnyIndent: true);
          if (innerFence != null) {
            openFence = innerFence;
          } else if (_isMathFenceOpen(inner)) {
            inNestedMath = true;
          }
          return;
        }
        if (_isListMarker(line.content)) {
          blockKind = _BlockKind.list;
          final afterMarker = _stripListMarker(line.content);
          if (afterMarker != null) {
            final innerFence =
                _parseOpeningFence(afterMarker, allowAnyIndent: true);
            if (innerFence != null) {
              openFence = innerFence;
            } else if (_isMathFenceOpen(afterMarker)) {
              inNestedMath = true;
            }
          }
          return;
        }
        blockKind = _BlockKind.normal;
        return;

      case _BlockKind.normal:
        if (_isBlank(line.content)) {
          if (line.hasNewline) {
            commitAt(line.end);
          }
          return;
        }
        // Blocks that can interrupt a paragraph without a preceding blank line.
        final fence = _parseOpeningFence(line.content, allowAnyIndent: false);
        if (fence != null) {
          blockKind = _BlockKind.fencedCode;
          openFence = fence;
          return;
        }
        if (_isMathFenceOpen(line.content)) {
          blockKind = _BlockKind.mathBlock;
          return;
        }
        final htmlClose = _parseHtmlBlockOpen(line.content);
        if (htmlClose != null) {
          blockKind = _BlockKind.htmlBlock;
          htmlCloseToken = htmlClose;
          return;
        }
        if (_isBlockquoteLine(line.content)) {
          blockKind = _BlockKind.blockquote;
          final inner = _stripBlockquotePrefixes(line.content);
          final innerFence = _parseOpeningFence(inner, allowAnyIndent: true);
          if (innerFence != null) {
            openFence = innerFence;
          } else if (_isMathFenceOpen(inner)) {
            inNestedMath = true;
          }
          return;
        }
        if (_isListMarker(line.content)) {
          blockKind = _BlockKind.list;
          final afterMarker = _stripListMarker(line.content);
          if (afterMarker != null) {
            final innerFence =
                _parseOpeningFence(afterMarker, allowAnyIndent: true);
            if (innerFence != null) {
              openFence = innerFence;
            } else if (_isMathFenceOpen(afterMarker)) {
              inNestedMath = true;
            }
          }
          return;
        }
        return;

      case _BlockKind.list:
        if (_isBlank(line.content)) {
          if (line.hasNewline) {
            afterBlank = true;
          }
          return;
        }
        if (afterBlank) {
          if (!line.hasNewline) {
            if (_couldBecomeListContinuation(line.content)) {
              return;
            }
            commitAt(line.start);
            processLine(line);
            return;
          }
          if (_startsWithWhitespace(line.content) ||
              _isListMarker(line.content)) {
            afterBlank = false;
          } else {
            commitAt(line.start);
            processLine(line);
            return;
          }
        }
        var innerFence = _parseOpeningFence(line.content, allowAnyIndent: true);
        if (innerFence == null &&
            _isListMarker(line.content, allowAnyIndent: true)) {
          final afterMarker = _stripListMarker(line.content);
          if (afterMarker != null) {
            innerFence = _parseOpeningFence(afterMarker, allowAnyIndent: true);
          }
        }
        if (innerFence != null) {
          openFence = innerFence;
          return;
        }
        final trimmed = line.content.trimLeft();
        if (_isMathFenceOpen(trimmed)) {
          inNestedMath = true;
          return;
        }
        if (_isListMarker(line.content, allowAnyIndent: true)) {
          final afterMarker = _stripListMarker(line.content);
          if (afterMarker != null && _isMathFenceOpen(afterMarker)) {
            inNestedMath = true;
          }
        }
        return;

      case _BlockKind.blockquote:
        if (_isBlank(line.content)) {
          if (line.hasNewline) {
            afterBlank = true;
          }
          return;
        }
        if (afterBlank) {
          if (!line.hasNewline) {
            if (_couldBecomeBlockquoteLine(line.content)) {
              return;
            }
            commitAt(line.start);
            processLine(line);
            return;
          }
          if (_isBlockquoteLine(line.content)) {
            afterBlank = false;
          } else {
            commitAt(line.start);
            processLine(line);
            return;
          }
        }
        final inner = _isBlockquoteLine(line.content)
            ? _stripBlockquotePrefixes(line.content)
            : line.content;
        final innerFence = _parseOpeningFence(inner, allowAnyIndent: true);
        if (innerFence != null) {
          openFence = innerFence;
        } else if (_isMathFenceOpen(inner)) {
          inNestedMath = true;
        }
        return;

      case _BlockKind.indentedCode:
        if (_isBlank(line.content)) {
          if (line.hasNewline) {
            afterBlank = true;
          }
          return;
        }
        if (!line.hasNewline) {
          if (_couldBecomeIndentedCodeLine(line.content)) {
            return;
          }
          commitAt(line.start);
          processLine(line);
          return;
        }
        if (_isIndentedCodeLine(line.content)) {
          afterBlank = false;
          return;
        }
        commitAt(line.start);
        processLine(line);
        return;

      case _BlockKind.fencedCode:
      case _BlockKind.mathBlock:
      case _BlockKind.htmlBlock:
        return;
    }
  }

  for (final line in lines) {
    processLine(line);
  }

  return StreamingMarkdownSplit(
    completedBlocks: completed,
    tail: input.substring(blockStart),
  );
}

/// Returns true when [input] contains a reference-style link or footnote
/// definition (`[label]: ...`) outside fenced or indented code blocks.
///
/// Link definitions apply document-wide in CommonMark, so callers should fall
/// back to rendering a single `MarkdownBody` when this returns true.
bool containsMarkdownLinkDefinitions(String input) {
  if (input.isEmpty || !input.contains(']:')) return false;

  final lines = _scanLines(input);
  _FenceInfo? openFence;
  var inIndentedCode = false;
  var atBlockStart = true;

  for (final line in lines) {
    final content = line.content;
    if (openFence != null) {
      if (line.hasNewline &&
          _isClosingFence(content, openFence, allowAnyIndent: false)) {
        openFence = null;
        atBlockStart = true;
      }
      continue;
    }

    if (_isBlank(content)) {
      if (line.hasNewline) {
        atBlockStart = true;
      }
      continue;
    }

    if (inIndentedCode) {
      if (_isIndentedCodeLine(content)) {
        continue;
      }
      inIndentedCode = false;
    }

    if (atBlockStart && _isIndentedCodeLine(content)) {
      inIndentedCode = true;
      atBlockStart = false;
      continue;
    }

    final fence = _parseOpeningFence(content, allowAnyIndent: false);
    if (fence != null) {
      openFence = fence;
      atBlockStart = false;
      continue;
    }

    atBlockStart = false;
    if (_linkRefDefPattern.hasMatch(content)) {
      return true;
    }
  }

  return false;
}

enum _BlockKind {
  none,
  normal,
  fencedCode,
  list,
  blockquote,
  indentedCode,
  mathBlock,
  htmlBlock,
}

class _Line {
  const _Line({
    required this.start,
    required this.end,
    required this.content,
    required this.hasNewline,
  });

  final int start;
  final int end;
  final String content;
  final bool hasNewline;
}

class _FenceInfo {
  const _FenceInfo({required this.char, required this.length});

  final int char;
  final int length;
}

final RegExp _linkRefDefPattern = RegExp(r'^ {0,3}\[[^\]\n]+\]:');
final RegExp _partialOrderedMarker = RegExp(r'^\d{1,9}[.)]?$');
final RegExp _listMarkerPrefix =
    RegExp(r'^[ \t]*(?:[-*+]|\d{1,9}[.)])(?:[ \t]+|$)');
final RegExp _blockquotePrefix = RegExp(r'^ {0,3}>[ \t]?');
final RegExp _htmlType1Open = RegExp(
  r'^ {0,3}<(pre|script|style|textarea)(?:[\s>]|$)',
  caseSensitive: false,
);

List<_Line> _scanLines(String input) {
  final lines = <_Line>[];
  final length = input.length;
  var start = 0;
  var i = 0;

  while (i < length) {
    final code = input.codeUnitAt(i);
    if (code == 0x0A) {
      lines.add(
        _Line(
          start: start,
          end: i + 1,
          content: input.substring(start, i),
          hasNewline: true,
        ),
      );
      i++;
      start = i;
    } else if (code == 0x0D) {
      if (i + 1 < length && input.codeUnitAt(i + 1) == 0x0A) {
        lines.add(
          _Line(
            start: start,
            end: i + 2,
            content: input.substring(start, i),
            hasNewline: true,
          ),
        );
        i += 2;
        start = i;
      } else if (i + 1 == length) {
        // Trailing bare CR may be the first byte of an incoming CRLF pair.
        i++;
      } else {
        lines.add(
          _Line(
            start: start,
            end: i + 1,
            content: input.substring(start, i),
            hasNewline: true,
          ),
        );
        i++;
        start = i;
      }
    } else {
      i++;
    }
  }

  if (start < length) {
    final contentEnd =
        input.codeUnitAt(length - 1) == 0x0D ? length - 1 : length;
    lines.add(
      _Line(
        start: start,
        end: length,
        content: input.substring(start, contentEnd),
        hasNewline: false,
      ),
    );
  }

  return lines;
}

bool _isBlank(String s) {
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (c != 0x20 && c != 0x09) return false;
  }
  return true;
}

bool _startsWithWhitespace(String s) {
  if (s.isEmpty) return false;
  final c = s.codeUnitAt(0);
  return c == 0x20 || c == 0x09;
}

int _indentColumns(String s) {
  var cols = 0;
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (c == 0x20) {
      cols++;
    } else if (c == 0x09) {
      cols += 4 - (cols % 4);
    } else {
      break;
    }
  }
  return cols;
}

int _skipIndent(String s) {
  var i = 0;
  while (i < s.length) {
    final c = s.codeUnitAt(i);
    if (c != 0x20 && c != 0x09) break;
    i++;
  }
  return i;
}

bool _isIndentedCodeLine(String s) => !_isBlank(s) && _indentColumns(s) >= 4;

bool _couldBecomeIndentedCodeLine(String incomplete) {
  if (_isBlank(incomplete)) return true;
  return _indentColumns(incomplete) >= 4;
}

_FenceInfo? _parseOpeningFence(String s, {required bool allowAnyIndent}) {
  if (!allowAnyIndent && _indentColumns(s) > 3) return null;
  final start = _skipIndent(s);
  if (start >= s.length) return null;

  final ch = s.codeUnitAt(start);
  if (ch != 0x60 && ch != 0x7E) return null; // ` or ~

  var end = start;
  while (end < s.length && s.codeUnitAt(end) == ch) {
    end++;
  }
  final len = end - start;
  if (len < 3) return null;

  // CommonMark §4.5: backtick fence info strings may not contain backticks.
  if (ch == 0x60 && s.indexOf('`', end) != -1) return null;

  return _FenceInfo(char: ch, length: len);
}

bool _isClosingFence(
  String s,
  _FenceInfo open, {
  required bool allowAnyIndent,
}) {
  if (!allowAnyIndent && _indentColumns(s) > 3) return false;
  final start = _skipIndent(s);
  if (start >= s.length || s.codeUnitAt(start) != open.char) return false;

  var end = start;
  while (end < s.length && s.codeUnitAt(end) == open.char) {
    end++;
  }
  if (end - start < open.length) return false;

  for (var i = end; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (c != 0x20 && c != 0x09) return false;
  }
  return true;
}

bool _isThematicBreak(String s) {
  if (_indentColumns(s) > 3) return false;
  final start = _skipIndent(s);
  if (start >= s.length) return false;

  final ch = s.codeUnitAt(start);
  if (ch != 0x2D && ch != 0x2A && ch != 0x5F) return false; // -, *, _

  var count = 0;
  for (var i = start; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (c == ch) {
      count++;
    } else if (c != 0x20 && c != 0x09) {
      return false;
    }
  }
  return count >= 3;
}

bool _isListMarker(String s, {bool allowAnyIndent = false}) {
  if (!allowAnyIndent && _isThematicBreak(s)) return false;
  if (!allowAnyIndent && _indentColumns(s) > 3) return false;

  final start = _skipIndent(s);
  if (start >= s.length) return false;

  final c = s.codeUnitAt(start);
  if (c == 0x2D || c == 0x2A || c == 0x2B) {
    // -, *, +
    if (start + 1 == s.length) return true;
    final next = s.codeUnitAt(start + 1);
    return next == 0x20 || next == 0x09;
  }

  // Ordered list: 1..9 digits followed by '.' or ')' and space/tab/EOL.
  var i = start;
  while (i < s.length) {
    final d = s.codeUnitAt(i);
    if (d < 0x30 || d > 0x39) break;
    i++;
  }
  final digits = i - start;
  if (digits == 0 || digits > 9 || i >= s.length) return false;
  final delim = s.codeUnitAt(i);
  if (delim != 0x2E && delim != 0x29) return false; // . or )
  if (i + 1 == s.length) return true;
  final next = s.codeUnitAt(i + 1);
  return next == 0x20 || next == 0x09;
}

String? _stripListMarker(String s) {
  final match = _listMarkerPrefix.firstMatch(s);
  if (match == null) return null;
  return s.substring(match.end);
}

bool _couldBecomeListContinuation(String incomplete) {
  if (incomplete.isEmpty || _startsWithWhitespace(incomplete)) return true;
  final first = incomplete.codeUnitAt(0);
  if (first == 0x2D || first == 0x2A || first == 0x2B) {
    // Wait on `-`, `*`, `+` and `- ...` (even `- - -` could gain text and
    // stay a list item instead of becoming a thematic break).
    if (incomplete.length == 1) return true;
    final second = incomplete.codeUnitAt(1);
    return second == 0x20 || second == 0x09;
  }
  if (_isListMarker(incomplete)) return true;
  return _partialOrderedMarker.hasMatch(incomplete);
}

bool _isBlockquoteLine(String s) {
  if (_indentColumns(s) > 3) return false;
  final start = _skipIndent(s);
  return start < s.length && s.codeUnitAt(start) == 0x3E; // >
}

bool _couldBecomeBlockquoteLine(String incomplete) {
  if (_isBlank(incomplete) && _indentColumns(incomplete) <= 3) return true;
  return _isBlockquoteLine(incomplete);
}

String _stripBlockquotePrefixes(String s) {
  var current = s;
  while (true) {
    final match = _blockquotePrefix.firstMatch(current);
    if (match == null) break;
    current = current.substring(match.end);
  }
  return current;
}

bool _isMathFenceOpen(String s) {
  if (_indentColumns(s) > 3) return false;
  final start = _skipIndent(s);
  if (start + 2 > s.length) return false;
  if (s.codeUnitAt(start) != 0x24 || s.codeUnitAt(start + 1) != 0x24) {
    return false;
  }
  // Single-line `$$ ... $$` closes on the same line.
  return !s.substring(start + 2).contains(r'$$');
}

bool _isMathFenceClose(String s) => s.trimRight().endsWith(r'$$');

String? _parseHtmlBlockOpen(String s) {
  if (_indentColumns(s) > 3) return null;
  final trimmed = s.substring(_skipIndent(s));
  if (trimmed.startsWith('<!--')) {
    return trimmed.contains('-->') ? null : '-->';
  }
  final match = _htmlType1Open.firstMatch(s);
  if (match != null) {
    final closeTag = '</${match.group(1)!.toLowerCase()}>';
    return s.toLowerCase().contains(closeTag) ? null : closeTag;
  }
  return null;
}

bool _containsHtmlClose(String s, String closeToken) {
  if (closeToken == '-->') return s.contains('-->');
  return s.toLowerCase().contains(closeToken);
}
