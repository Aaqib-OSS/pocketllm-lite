import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:flutter_highlight/themes/atom-one-light.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:highlight/highlight.dart' show Node, highlight;
import 'package:markdown/markdown.dart' as md;

import '../../design_system/components/app_icon_button.dart';
import '../../design_system/icons/app_icons.dart';
import 'html_preview.dart';

/// How model replies are typeset in Chat and Code: spaced paragraphs, clear
/// headings, tables that scroll sideways and code blocks with their language,
/// highlighting and a copy button. Pair it with [pocketMarkdownBuilders].
MarkdownStyleSheet pocketMarkdownStyle(
  ThemeData theme, {
  required double fontSize,
  required Color color,
}) {
  final body = theme.textTheme.bodyMedium!.copyWith(
    color: color,
    fontSize: fontSize,
    height: 1.55,
  );
  TextStyle heading(double scale) => body.copyWith(
        fontSize: fontSize * scale,
        fontWeight: FontWeight.w700,
        height: 1.3,
        letterSpacing: -0.2,
      );
  final line = BorderSide(color: color.withValues(alpha: 0.14));

  return MarkdownStyleSheet.fromTheme(theme).copyWith(
    p: body,
    h1: heading(1.45),
    h2: heading(1.28),
    h3: heading(1.13),
    h4: heading(1.0),
    h1Padding: const EdgeInsets.only(top: 8),
    h2Padding: const EdgeInsets.only(top: 8),
    h3Padding: const EdgeInsets.only(top: 4),
    strong: const TextStyle(fontWeight: FontWeight.w700),
    a: body.copyWith(decoration: TextDecoration.underline),
    code: body.copyWith(
      fontFamily: 'CascadiaMono',
      fontSize: fontSize * 0.88,
      backgroundColor: color.withValues(alpha: 0.08),
    ),
    blockSpacing: 12,
    listIndent: 22,
    listBullet: body,
    blockquote: body.copyWith(color: color.withValues(alpha: 0.78)),
    blockquotePadding: const EdgeInsets.only(left: 12),
    blockquoteDecoration: BoxDecoration(
      border: Border(
        left: BorderSide(color: color.withValues(alpha: 0.3), width: 3),
      ),
    ),
    horizontalRuleDecoration: BoxDecoration(border: Border(top: line)),
    tableColumnWidth: const _CappedColumnWidth(),
    tableHead: body.copyWith(fontWeight: FontWeight.w700),
    tableBody: body,
    tableHeadAlign: TextAlign.left,
    tableBorder: TableBorder(horizontalInside: line, bottom: line),
    tableCellsPadding: const EdgeInsets.fromLTRB(0, 8, 18, 8),
    // The code block draws itself (see [_CodeBlockBuilder]).
    codeblockPadding: EdgeInsets.zero,
    codeblockDecoration: const BoxDecoration(),
  );
}

final _codeBlockBuilder = _CodeBlockBuilder();

final Map<String, MarkdownElementBuilder> _builders = {
  'pre': _codeBlockBuilder,
};

Map<String, MarkdownElementBuilder> pocketMarkdownBuilders() => _builders;

/// Columns as wide as their text, up to a readable width, so words are never
/// split letter by letter; the table scrolls instead.
class _CappedColumnWidth extends IntrinsicColumnWidth {
  const _CappedColumnWidth();

  static const double _max = 240;

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      super.minIntrinsicWidth(cells, containerWidth).clamp(0, _max);

  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      super.maxIntrinsicWidth(cells, containerWidth).clamp(0, _max);
}

class _CodeBlockBuilder extends MarkdownElementBuilder {
  // The package needs a widget for the raw text, or it never closes the block;
  // the block built below replaces it.
  @override
  Widget visitText(md.Text text, TextStyle? preferredStyle) =>
      const SizedBox.shrink();

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final child = element.children?.firstOrNull;
    final language = child is md.Element
        ? (child.attributes['class'] ?? '').replaceFirst('language-', '')
        : '';
    return PocketCodeBlock(
      code: element.textContent.trimRight(),
      language: language.toLowerCase(),
    );
  }
}

class PocketCodeBlock extends StatefulWidget {
  const PocketCodeBlock({
    super.key,
    required this.code,
    this.language = '',
    this.previewable = true,
  });

  final String code;
  final String language;

  /// Whether an HTML block offers a live preview.
  final bool previewable;

  @override
  State<PocketCodeBlock> createState() => _PocketCodeBlockState();
}

class _PocketCodeBlockState extends State<PocketCodeBlock> {
  static const _names = {
    '': 'Text',
    'bash': 'Bash',
    'sh': 'Shell',
    'shell': 'Shell',
    'powershell': 'PowerShell',
    'js': 'JavaScript',
    'javascript': 'JavaScript',
    'ts': 'TypeScript',
    'typescript': 'TypeScript',
    'py': 'Python',
    'html': 'HTML',
    'xml': 'XML',
    'css': 'CSS',
    'json': 'JSON',
    'yaml': 'YAML',
    'yml': 'YAML',
    'sql': 'SQL',
    'md': 'Markdown',
    'cpp': 'C++',
    'csharp': 'C#',
    'php': 'PHP',
  };

  /// Above this, highlighting costs more frames than it is worth.
  static const _highlightLimit = 20000;

  /// While code is being written it is coloured twice a second; what came
  /// after that is plain until the next time.
  static const _highlightInterval = Duration(milliseconds: 500);

  bool _copied = false;
  bool _inline = false;

  String? _colouredCode;
  String? _colouredLanguage;
  Map<String, TextStyle>? _colouredTheme;
  List<TextSpan>? _coloured;
  final _sinceColoured = Stopwatch();
  Timer? _nextColouring;

  @override
  void dispose() {
    _nextColouring?.cancel();
    super.dispose();
  }

  List<TextSpan>? _spans(Map<String, TextStyle> theme) {
    final code = widget.code;
    final before = _colouredCode;
    if (before != null &&
        widget.language == _colouredLanguage &&
        identical(theme, _colouredTheme)) {
      if (code == before) return _coloured;
      final wait = _highlightInterval - _sinceColoured.elapsed;
      if (wait > Duration.zero && code.startsWith(before)) {
        _nextColouring ??= Timer(wait, () {
          _nextColouring = null;
          if (mounted) setState(() {});
        });
        final coloured = _coloured;
        return coloured == null
            ? null
            : [...coloured, TextSpan(text: code.substring(before.length))];
      }
    }
    _nextColouring?.cancel();
    _nextColouring = null;
    _colouredCode = code;
    _colouredLanguage = widget.language;
    _colouredTheme = theme;
    _sinceColoured
      ..reset()
      ..start();
    return _coloured = _highlighted(theme);
  }

  String get _label {
    final name = _names[widget.language];
    if (name != null) return name;
    return widget.language[0].toUpperCase() + widget.language.substring(1);
  }

  static final _htmlStart = RegExp(
    r'^\s*<(!doctype html|html)[\s>]',
    caseSensitive: false,
  );

  /// The web view ships on phones only.
  bool get _canPreview =>
      widget.previewable &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS) &&
      (widget.language == 'html' ||
          (widget.language.isEmpty && _htmlStart.hasMatch(widget.code)));

  Future<void> _copy() async {
    HapticFeedback.lightImpact();
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  /// The code as coloured spans, or null for a language we cannot highlight.
  List<TextSpan>? _highlighted(Map<String, TextStyle> theme) {
    if (widget.language.isEmpty || widget.code.length > _highlightLimit) {
      return null;
    }
    final language = switch (widget.language) {
      'html' => 'xml',
      'sh' => 'bash',
      final other => other,
    };
    TextSpan span(Node node) => TextSpan(
          text: node.value,
          style: theme[node.className],
          children: node.children?.map(span).toList(),
        );
    try {
      return highlight
          .parse(widget.code, language: language)
          .nodes
          ?.map(span)
          .toList();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spans = _spans(
      theme.brightness == Brightness.dark
          ? atomOneDarkTheme
          : atomOneLightTheme,
    );
    final muted = theme.textTheme.labelMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final mono = theme.textTheme.bodySmall?.copyWith(
      fontFamily: 'CascadiaMono',
      fontSize: 12.5,
      height: 1.55,
      color: colors.onSurface,
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        // Solid, so the shark behind the chat does not show through the code.
        color: Color.alphaBlend(
          colors.onSurface.withValues(alpha: 0.05),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 14, right: 4),
            child: Row(
              children: [
                Expanded(child: Text(_label, style: muted)),
                if (_canPreview)
                  AppIconButton(
                    icon: _inline ? AppIcons.code : AppIcons.playArrowRounded,
                    tooltip: _inline ? 'Show code' : 'Preview',
                    size: 20,
                    color: colors.onSurfaceVariant,
                    onPressed: () => setState(() => _inline = !_inline),
                  ),
                if (_inline)
                  AppIconButton(
                    icon: AppIcons.openInFull,
                    tooltip: 'Full screen',
                    size: 18,
                    color: colors.onSurfaceVariant,
                    onPressed: () =>
                        Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute<void>(
                        builder: (_) => HtmlPreviewPage(html: widget.code),
                      ),
                    ),
                  ),
                AppIconButton(
                  icon: _copied ? AppIcons.checkRounded : AppIcons.copyRounded,
                  tooltip: _copied ? 'Copied' : 'Copy',
                  size: 18,
                  color: colors.onSurfaceVariant,
                  onPressed: _copy,
                ),
              ],
            ),
          ),
          if (_inline)
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(14)),
              child: HtmlInlinePreview(html: widget.code),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: SelectableText.rich(
                TextSpan(
                  style: mono,
                  text: spans == null ? widget.code : null,
                  children: spans,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
