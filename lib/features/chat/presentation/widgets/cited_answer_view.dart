import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/pocket_markdown.dart';
import '../../../../core/utils/markdown_handlers.dart';
import '../../../../design_system/design_system.dart';
import '../../domain/models/cited_answer_model.dart';
import 'citation_chips.dart';

/// Bidirectional cited answer view ported to Flutter Liquid Glass:
/// - Tap or hover an inline `[n]` citation badge to lift and scroll to Source `n`
///   in the Sources strip above.
/// - Tap or hover a Source card to underline and highlight every sentence in the
///   answer supported by that source.
/// - Tap an active source card (or its open button) to inspect the snippet /
///   open the webpage or document passage.
class CitedAnswerView extends StatefulWidget {
  const CitedAnswerView({
    super.key,
    required this.document,
    required this.textColor,
    required this.fontSize,
    required this.markdownStyleSheet,
    this.skillIds = const <String>[],
    this.retrievalNotice,
    this.onOpenUrl,
    this.onOpenSkill,
  });

  final CitedAnswerDocument document;
  final Color textColor;
  final double fontSize;
  final MarkdownStyleSheet markdownStyleSheet;
  final List<String> skillIds;
  final String? retrievalNotice;
  final Future<void> Function(Uri uri)? onOpenUrl;
  final ValueChanged<String>? onOpenSkill;

  @override
  State<CitedAnswerView> createState() => _CitedAnswerViewState();
}

class _CitedAnswerViewState extends State<CitedAnswerView>
    with SingleTickerProviderStateMixin {
  int? _selectedIndex;
  int? _hoveredIndex;
  final ScrollController _sourcesScrollController = ScrollController();
  late List<GlobalKey> _cardKeys;
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  late final AnimationController _enterController;
  late final Animation<double> _enterFade;
  late final Animation<Offset> _enterSlide;

  int? get _hot => _hoveredIndex ?? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _cardKeys = List<GlobalKey>.generate(
      widget.document.sources.length,
      (i) => GlobalKey(debugLabel: 'cited_source_$i'),
    );
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _enterFade = CurvedAnimation(
      parent: _enterController,
      curve: Curves.easeOutCubic,
    );
    _enterSlide = Tween<Offset>(
      begin: const Offset(0, 0.015),
      end: Offset.zero,
    ).animate(_enterFade);
    _enterController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      _enterController.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant CitedAnswerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document.sources.length != widget.document.sources.length) {
      _cardKeys = List<GlobalKey>.generate(
        widget.document.sources.length,
        (i) => GlobalKey(debugLabel: 'cited_source_$i'),
      );
      if (_selectedIndex != null &&
          _selectedIndex! >= widget.document.sources.length) {
        _selectedIndex = null;
      }
      if (_hoveredIndex != null &&
          _hoveredIndex! >= widget.document.sources.length) {
        _hoveredIndex = null;
      }
    }
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    _sourcesScrollController.dispose();
    _enterController.dispose();
    super.dispose();
  }

  void _scrollToSource(int index) {
    if (index < 0 || index >= _cardKeys.length) return;
    final ctx = _cardKeys[index].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: 0.25,
    );
  }

  void _handleSourceCardTap(int index) {
    HapticFeedback.selectionClick();
    if (_selectedIndex == index) {
      _openSourceDetail(widget.document.sources[index]);
      return;
    }
    setState(() => _selectedIndex = index);
  }

  void _handleCiteBadgeTap(int index) {
    HapticFeedback.selectionClick();
    if (_selectedIndex == index) {
      _openSourceDetail(widget.document.sources[index]);
      return;
    }
    setState(() => _selectedIndex = index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToSource(index);
    });
  }

  Future<void> _openSourceDetail(CitedSource source) async {
    if (source.ragCitation != null) {
      await showCitationSheet(context, source.ragCitation!);
      return;
    }

    await showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final colors = theme.colorScheme;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * 0.68,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 2, 22, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: colors.onSurface,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${source.index + 1}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.surface,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          source.domain,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (source.publishedDate != null)
                        Text(
                          source.publishedDate!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    source.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  if (source.snippet != null &&
                      source.snippet!.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Flexible(
                      child: SingleChildScrollView(
                        child: SelectableText(
                          source.snippet!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.5,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (source.url != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      source.url.toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'CascadiaMono',
                        fontSize: 11.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        GlassPanel(
                          radius: 999,
                          density: GlassDensity.regular,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () async {
                              final uri = source.url!;
                              Navigator.of(sheetCtx).pop();
                              await widget.onOpenUrl?.call(uri);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.externalLink,
                                    size: 15,
                                    color: colors.onSurface,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Open source',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: colors.onSurface,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final sources = widget.document.sources;
    final blocks = widget.document.blocks;
    final hot = _hot;

    return FadeTransition(
      opacity: _enterFade,
      child: SlideTransition(
        position: _enterSlide,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Sources header ──
            Row(
              children: [
                Icon(
                  LucideIcons.alignLeft,
                  size: 13.5,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  'Sources',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.onSurface.withValues(
                      alpha: isDark ? 0.12 : 0.08,
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${sources.length}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const Spacer(),
                if (_selectedIndex != null)
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedIndex = null);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      child: Text(
                        'Clear',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (widget.retrievalNotice != null &&
                widget.retrievalNotice!.trim().isNotEmpty) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 14,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.retrievalNotice!.trim(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],

            // ── Horizontal lifting Source cards row ──
            SingleChildScrollView(
              controller: _sourcesScrollController,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < sources.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    _CitedSourceCard(
                      key: _cardKeys[i],
                      source: sources[i],
                      isHot: hot == i,
                      dimmed: hot != null && hot != i,
                      onHover: (hovering) {
                        setState(() {
                          if (hovering) {
                            _hoveredIndex = i;
                          } else if (_hoveredIndex == i) {
                            _hoveredIndex = null;
                          }
                        });
                      },
                      onTap: () => _handleSourceCardTap(i),
                      onOpenDirect: () => _openSourceDetail(sources[i]),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ── Answer label ──
            Row(
              children: [
                Icon(
                  LucideIcons.sparkles,
                  size: 13.5,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  'Answer',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // ── Bidirectional highlighted answer blocks ──
            for (var b = 0; b < blocks.length; b++) ...[
              if (b > 0)
                SizedBox(
                  height: _spacingBefore(blocks[b - 1], blocks[b]),
                ),
              _buildBlock(
                context,
                blocks[b],
                hot: hot,
                isDark: isDark,
              ),
            ],
          ],
        ),
      ),
    );
  }

  double _spacingBefore(CitedBlock prev, CitedBlock next) {
    if (next.kind == CitedBlockKind.heading) return 14;
    if ((prev.kind == CitedBlockKind.bulletItem &&
            next.kind == CitedBlockKind.bulletItem) ||
        (prev.kind == CitedBlockKind.numberedItem &&
            next.kind == CitedBlockKind.numberedItem)) {
      return 6;
    }
    return 10;
  }

  Widget _buildBlock(
    BuildContext context,
    CitedBlock block, {
    required int? hot,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (block.kind == CitedBlockKind.rawMarkdown) {
      return MarkdownBody(
        builders: pocketMarkdownBuilders(),
        data: block.rawMarkdown,
        // ignore: deprecated_member_use
        imageBuilder: MarkdownHandlers.imageBuilder,
        onTapLink: (text, href, title) async {
          if (href == null) return;
          if (href.startsWith('skill://')) {
            widget.onOpenSkill?.call(href.replaceFirst('skill://', ''));
            return;
          }
          final uri = Uri.tryParse(href);
          if (uri != null) {
            await widget.onOpenUrl?.call(uri);
          }
        },
        styleSheet: widget.markdownStyleSheet,
      );
    }

    final TextStyle baseStyle;
    switch (block.kind) {
      case CitedBlockKind.heading:
        final headingBase = switch (block.headingLevel) {
          1 => theme.textTheme.titleLarge,
          2 => theme.textTheme.titleMedium,
          _ => theme.textTheme.titleSmall,
        };
        baseStyle = (headingBase ?? theme.textTheme.titleMedium!).copyWith(
          color: widget.textColor,
          fontWeight: FontWeight.w700,
          height: 1.35,
        );
      case CitedBlockKind.blockquote:
        baseStyle = (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
          color: widget.textColor.withValues(alpha: 0.84),
          fontSize: widget.fontSize,
          fontStyle: FontStyle.italic,
          height: 1.5,
        );
      case CitedBlockKind.paragraph:
      case CitedBlockKind.bulletItem:
      case CitedBlockKind.numberedItem:
      case CitedBlockKind.rawMarkdown:
        baseStyle = (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
          color: widget.textColor,
          fontSize: widget.fontSize,
          height: 1.55,
        );
    }

    final richText = Text.rich(
      TextSpan(
        style: baseStyle,
        children: _buildSentenceSpans(
          context,
          block.sentences,
          baseStyle: baseStyle,
          hot: hot,
          isDark: isDark,
        ),
      ),
    );

    if (block.kind == CitedBlockKind.blockquote) {
      return Container(
        padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: widget.textColor.withValues(alpha: 0.36),
              width: 3,
            ),
          ),
        ),
        child: richText,
      );
    }

    if (block.kind == CitedBlockKind.bulletItem ||
        block.kind == CitedBlockKind.numberedItem) {
      final marker = block.kind == CitedBlockKind.bulletItem
          ? '•'
          : (block.listMarker ?? '1.');
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: block.kind == CitedBlockKind.bulletItem ? 18 : 26,
            child: Text(
              marker,
              style: baseStyle.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(child: richText),
        ],
      );
    }

    return richText;
  }

  List<InlineSpan> _buildSentenceSpans(
    BuildContext context,
    List<CitedSentence> sentences, {
    required TextStyle baseStyle,
    required int? hot,
    required bool isDark,
  }) {
    final colors = Theme.of(context).colorScheme;
    final spans = <InlineSpan>[];

    for (var sIdx = 0; sIdx < sentences.length; sIdx++) {
      final sentence = sentences[sIdx];
      final isLit = hot != null && sentence.cites.contains(hot);
      final isMuted = hot != null && !isLit;

      final sentenceStyle = baseStyle.copyWith(
        color: isMuted
            ? (baseStyle.color ?? widget.textColor).withValues(alpha: 0.56)
            : baseStyle.color,
        decoration: isLit ? TextDecoration.underline : TextDecoration.none,
        decorationColor:
            isLit ? colors.onSurface.withValues(alpha: 0.78) : null,
        decorationThickness: isLit ? 1.8 : null,
        backgroundColor: isLit
            ? colors.onSurface.withValues(alpha: isDark ? 0.12 : 0.08)
            : null,
      );

      spans.addAll(
        _parseInlineMarkdown(
          sentence.text,
          style: sentenceStyle,
          colors: colors,
        ),
      );

      for (final citeIdx in sentence.cites) {
        if (citeIdx < 0 || citeIdx >= widget.document.sources.length) continue;
        final source = widget.document.sources[citeIdx];
        final badgeHot = hot == citeIdx;
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(left: 3.5, right: 1),
              child: _InlineCiteBadge(
                number: citeIdx + 1,
                sourceTitle: source.title,
                isHot: badgeHot,
                isDark: isDark,
                onHover: (hovering) {
                  setState(() {
                    if (hovering) {
                      _hoveredIndex = citeIdx;
                    } else if (_hoveredIndex == citeIdx) {
                      _hoveredIndex = null;
                    }
                  });
                },
                onTap: () => _handleCiteBadgeTap(citeIdx),
              ),
            ),
          ),
        );
      }

      if (sIdx < sentences.length - 1) {
        spans.add(TextSpan(text: ' ', style: baseStyle));
      }
    }

    return spans;
  }

  /// Lightweight inline markdown parser for prose sentences (`**bold**`,
  /// `*italic*`, `` `code` ``, `~~strike~~`, `[label](url)`, and `/skill`).
  List<InlineSpan> _parseInlineMarkdown(
    String input, {
    required TextStyle style,
    required ColorScheme colors,
  }) {
    if (input.isEmpty) return const <InlineSpan>[];

    final tokenRe = RegExp(
      r'`([^`\n]+)`'
      r'|\*\*(.+?)\*\*'
      r'|__(.+?)__'
      r'|~~(.+?)~~'
      r'|\*([^*\n]+)\*'
      r'|\[([^\[\]]+)\]\(([^)\s]+)\)'
      r'|!\[([^\[\]]*)\]\(([^)\s]+)\)',
    );

    final out = <InlineSpan>[];
    var cursor = 0;

    for (final m in tokenRe.allMatches(input)) {
      if (m.start > cursor) {
        out.addAll(
          _parsePlainWithSkills(input.substring(cursor, m.start), style),
        );
      }

      if (m.group(1) != null) {
        // Inline code
        out.add(
          TextSpan(
            text: m.group(1),
            style: style.copyWith(
              fontFamily: 'CascadiaMono',
              fontSize: (style.fontSize ?? widget.fontSize) * 0.9,
              backgroundColor: style.backgroundColor ??
                  widget.textColor.withValues(alpha: 0.08),
            ),
          ),
        );
      } else if (m.group(2) != null || m.group(3) != null) {
        // Bold
        out.add(
          TextSpan(
            text: m.group(2) ?? m.group(3),
            style: style.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (m.group(4) != null) {
        // Strikethrough
        out.add(
          TextSpan(
            text: m.group(4),
            style: style.copyWith(decoration: TextDecoration.lineThrough),
          ),
        );
      } else if (m.group(5) != null) {
        // Italic
        out.add(
          TextSpan(
            text: m.group(5),
            style: style.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (m.group(6) != null && m.group(7) != null) {
        // Non-citation markdown link
        final label = m.group(6)!;
        final href = m.group(7)!;
        final recognizer = TapGestureRecognizer()
          ..onTap = () {
            if (href.startsWith('skill://')) {
              widget.onOpenSkill?.call(href.replaceFirst('skill://', ''));
              return;
            }
            final uri = Uri.tryParse(href);
            if (uri != null) {
              widget.onOpenUrl?.call(uri);
            }
          };
        _recognizers.add(recognizer);
        out.add(
          TextSpan(
            text: label,
            recognizer: recognizer,
            style: style.copyWith(
              decoration: TextDecoration.underline,
              decorationColor: colors.onSurface.withValues(alpha: 0.45),
            ),
          ),
        );
      } else if (Uri.tryParse(m.group(9) ?? '') case final uri?) {
        // Blocked, as in any other answer.
        final alt = m.group(8)!;
        out.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: MarkdownHandlers.imageBuilder(
              uri,
              null,
              alt.isEmpty ? null : alt,
            ),
          ),
        );
      }

      cursor = m.end;
    }

    if (cursor < input.length) {
      out.addAll(_parsePlainWithSkills(input.substring(cursor), style));
    }
    return out;
  }

  List<InlineSpan> _parsePlainWithSkills(String text, TextStyle style) {
    if (widget.skillIds.isEmpty || !text.contains('/')) {
      return <InlineSpan>[TextSpan(text: text, style: style)];
    }

    final sorted = List<String>.from(widget.skillIds)
      ..sort((a, b) => b.length.compareTo(a.length));
    final pattern = RegExp(
      r'\/(' + sorted.map(RegExp.escape).join('|') + r')\b',
    );
    final matches = pattern.allMatches(text).toList(growable: false);
    if (matches.isEmpty) {
      return <InlineSpan>[TextSpan(text: text, style: style)];
    }

    final out = <InlineSpan>[];
    var cursor = 0;
    for (final m in matches) {
      if (m.start > cursor) {
        out.add(TextSpan(text: text.substring(cursor, m.start), style: style));
      }
      final skillId = m.group(1)!;
      final recognizer = TapGestureRecognizer()
        ..onTap = () => widget.onOpenSkill?.call(skillId);
      _recognizers.add(recognizer);
      out.add(
        TextSpan(
          text: '/$skillId',
          recognizer: recognizer,
          style: style.copyWith(
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
          ),
        ),
      );
      cursor = m.end;
    }
    if (cursor < text.length) {
      out.add(TextSpan(text: text.substring(cursor), style: style));
    }
    return out;
  }
}

class _CitedSourceCard extends StatelessWidget {
  const _CitedSourceCard({
    super.key,
    required this.source,
    required this.isHot,
    required this.dimmed,
    required this.onHover,
    required this.onTap,
    required this.onOpenDirect,
  });

  final CitedSource source;
  final bool isHot;
  final bool dimmed;
  final ValueChanged<bool> onHover;
  final VoidCallback onTap;
  final VoidCallback onOpenDirect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isDoc = source.kind == CitedSourceKind.document;

    return Semantics(
      button: true,
      selected: isHot,
      label: 'Source ${source.index + 1}: ${source.title}, ${source.domain}',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => onHover(true),
        onExit: (_) => onHover(false),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: dimmed ? 0.58 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(0, isHot ? -4.0 : 0.0, 0),
            width: 174,
            decoration: BoxDecoration(
              color: isHot
                  ? colors.surfaceContainerHighest.withValues(
                      alpha: isDark ? 0.82 : 0.96,
                    )
                  : colors.surfaceContainerHigh.withValues(
                      alpha: isDark ? 0.52 : 0.72,
                    ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isHot
                    ? colors.onSurface.withValues(alpha: 0.52)
                    : colors.outlineVariant.withValues(alpha: 0.36),
                width: isHot ? 1.3 : 1.0,
              ),
              boxShadow: isHot
                  ? [
                      BoxShadow(
                        color: colors.shadow.withValues(
                          alpha: isDark ? 0.32 : 0.10,
                        ),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(11, 10, 10, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              source.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w600,
                                height: 1.28,
                              ),
                            ),
                          ),
                          if (isHot)
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: GestureDetector(
                                onTap: onOpenDirect,
                                behavior: HitTestBehavior.opaque,
                                child: Icon(
                                  isDoc
                                      ? LucideIcons.bookOpen
                                      : LucideIcons.arrowUpRight,
                                  size: 13.5,
                                  color: colors.onSurface,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: colors.onSurface.withValues(
                                alpha: isDark ? 0.14 : 0.09,
                              ),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: isDoc
                                ? Icon(
                                    LucideIcons.fileText,
                                    size: 9.5,
                                    color: colors.onSurface,
                                  )
                                : Text(
                                    source.monogram,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: colors.onSurface,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              source.domain,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontSize: 10.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            constraints: const BoxConstraints(
                              minWidth: 18,
                              minHeight: 18,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: isHot
                                  ? colors.onSurface
                                  : colors.onSurface.withValues(
                                      alpha: isDark ? 0.14 : 0.09,
                                    ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${source.index + 1}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color:
                                    isHot ? colors.surface : colors.onSurface,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineCiteBadge extends StatelessWidget {
  const _InlineCiteBadge({
    required this.number,
    required this.sourceTitle,
    required this.isHot,
    required this.isDark,
    required this.onHover,
    required this.onTap,
  });

  final int number;
  final String sourceTitle;
  final bool isHot;
  final bool isDark;
  final ValueChanged<bool> onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Semantics(
      button: true,
      selected: isHot,
      label: 'Source $number: $sourceTitle',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => onHover(true),
        onExit: (_) => onHover(false),
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedScale(
            scale: isHot ? 1.08 : 1.0,
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isHot
                    ? colors.onSurface
                    : colors.onSurface.withValues(alpha: isDark ? 0.14 : 0.09),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isHot
                      ? colors.onSurface
                      : colors.outlineVariant.withValues(alpha: 0.45),
                  width: 0.9,
                ),
              ),
              child: Text(
                '$number',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10.5,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: isHot ? colors.surface : colors.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
