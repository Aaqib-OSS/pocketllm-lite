import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;

import '../utils/streaming_markdown_splitter.dart';

/// Renders streaming markdown by caching already-completed top-level blocks as
/// fixed [MarkdownBody] widget instances and only re-parsing the active tail.
///
/// Falls back to a single [MarkdownBody] when reference-style link definitions
/// are present so document-wide links resolve identically.
class StreamingMarkdownBody extends StatefulWidget {
  const StreamingMarkdownBody({
    super.key,
    required this.data,
    this.selectable = false,
    this.styleSheet,
    this.styleSheetTheme,
    this.syntaxHighlighter,
    this.onSelectionChanged,
    this.onTapLink,
    this.onTapText,
    this.imageDirectory,
    this.blockSyntaxes,
    this.inlineSyntaxes,
    this.extensionSet,
    @Deprecated('Use sizedImageBuilder instead.') this.imageBuilder,
    this.sizedImageBuilder,
    this.checkboxBuilder,
    this.bulletBuilder,
    this.builders = const <String, MarkdownElementBuilder>{},
    this.paddingBuilders = const <String, MarkdownPaddingBuilder>{},
    this.listItemCrossAxisAlignment =
        MarkdownListItemCrossAxisAlignment.baseline,
    this.shrinkWrap = true,
    this.fitContent = true,
    this.softLineBreak = false,
  });

  final String data;
  final bool selectable;
  final MarkdownStyleSheet? styleSheet;
  final MarkdownStyleSheetBaseTheme? styleSheetTheme;
  final SyntaxHighlighter? syntaxHighlighter;
  final MarkdownOnSelectionChangedCallback? onSelectionChanged;
  final MarkdownTapLinkCallback? onTapLink;
  final VoidCallback? onTapText;
  final String? imageDirectory;
  final List<md.BlockSyntax>? blockSyntaxes;
  final List<md.InlineSyntax>? inlineSyntaxes;
  final md.ExtensionSet? extensionSet;
  @Deprecated('Use sizedImageBuilder instead.')
  final MarkdownImageBuilder? imageBuilder;
  final MarkdownSizedImageBuilder? sizedImageBuilder;
  final MarkdownCheckboxBuilder? checkboxBuilder;
  final MarkdownBulletBuilder? bulletBuilder;
  final Map<String, MarkdownElementBuilder> builders;
  final Map<String, MarkdownPaddingBuilder> paddingBuilders;
  final MarkdownListItemCrossAxisAlignment listItemCrossAxisAlignment;
  final bool shrinkWrap;
  final bool fitContent;
  final bool softLineBreak;

  @override
  State<StreamingMarkdownBody> createState() => _StreamingMarkdownBodyState();
}

class _CachedMarkdownBlock {
  const _CachedMarkdownBlock({required this.text, required this.widget});

  final String text;
  final MarkdownBody widget;
}

class _StreamingMarkdownBodyState extends State<StreamingMarkdownBody> {
  final List<_CachedMarkdownBlock> _completedCache = <_CachedMarkdownBlock>[];
  bool _fallbackToSingle = false;
  String _tail = '';
  SizedBox? _cachedSpacer;
  double? _cachedBlockSpacing;

  @override
  void initState() {
    super.initState();
    _syncBlocks(invalidateCache: true);
  }

  @override
  void didUpdateWidget(StreamingMarkdownBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final configChanged = _configChanged(oldWidget, widget);
    if (configChanged || oldWidget.data != widget.data) {
      _syncBlocks(invalidateCache: configChanged);
    }
  }

  bool _configChanged(
    StreamingMarkdownBody oldWidget,
    StreamingMarkdownBody newWidget,
  ) {
    return oldWidget.selectable != newWidget.selectable ||
        oldWidget.styleSheet != newWidget.styleSheet ||
        oldWidget.styleSheetTheme != newWidget.styleSheetTheme ||
        oldWidget.syntaxHighlighter != newWidget.syntaxHighlighter ||
        (oldWidget.onSelectionChanged == null) !=
            (newWidget.onSelectionChanged == null) ||
        (oldWidget.onTapText == null) != (newWidget.onTapText == null) ||
        oldWidget.imageDirectory != newWidget.imageDirectory ||
        !listEquals(oldWidget.blockSyntaxes, newWidget.blockSyntaxes) ||
        !listEquals(oldWidget.inlineSyntaxes, newWidget.inlineSyntaxes) ||
        oldWidget.extensionSet != newWidget.extensionSet ||
        // ignore: deprecated_member_use_from_same_package
        oldWidget.imageBuilder != newWidget.imageBuilder ||
        oldWidget.sizedImageBuilder != newWidget.sizedImageBuilder ||
        oldWidget.checkboxBuilder != newWidget.checkboxBuilder ||
        oldWidget.bulletBuilder != newWidget.bulletBuilder ||
        !mapEquals(oldWidget.builders, newWidget.builders) ||
        !mapEquals(oldWidget.paddingBuilders, newWidget.paddingBuilders) ||
        oldWidget.listItemCrossAxisAlignment !=
            newWidget.listItemCrossAxisAlignment ||
        oldWidget.shrinkWrap != newWidget.shrinkWrap ||
        oldWidget.fitContent != newWidget.fitContent ||
        oldWidget.softLineBreak != newWidget.softLineBreak;
  }

  // Stable trampolines keep cached block widget instances unchanged even when
  // callers pass fresh closures each frame.
  void _handleTapLink(String text, String? href, String title) {
    widget.onTapLink?.call(text, href, title);
  }

  void _handleTapText() {
    widget.onTapText?.call();
  }

  void _handleSelectionChanged(
    String? text,
    TextSelection selection,
    SelectionChangedCause? cause,
  ) {
    widget.onSelectionChanged?.call(text, selection, cause);
  }

  void _syncBlocks({required bool invalidateCache}) {
    if (invalidateCache) {
      _completedCache.clear();
    }

    if (containsMarkdownLinkDefinitions(widget.data)) {
      _fallbackToSingle = true;
      _completedCache.clear();
      _tail = widget.data;
      return;
    }

    _fallbackToSingle = false;
    final split = splitStreamingMarkdown(widget.data);
    final blocks = split.completedBlocks;
    _tail = split.tail;

    var matchingPrefix = 0;
    final minLen = blocks.length < _completedCache.length
        ? blocks.length
        : _completedCache.length;
    while (matchingPrefix < minLen &&
        _completedCache[matchingPrefix].text == blocks[matchingPrefix]) {
      matchingPrefix++;
    }

    if (matchingPrefix < _completedCache.length) {
      _completedCache.removeRange(matchingPrefix, _completedCache.length);
    }

    for (var i = matchingPrefix; i < blocks.length; i++) {
      final text = blocks[i];
      _completedCache.add(
        _CachedMarkdownBlock(
          text: text,
          widget: _buildMarkdownBody(
            key: ValueKey<String>('completed_$i'),
            data: text,
          ),
        ),
      );
    }
  }

  MarkdownBody _buildMarkdownBody({
    required Key key,
    required String data,
  }) {
    return MarkdownBody(
      key: key,
      data: data,
      selectable: widget.selectable,
      styleSheet: widget.styleSheet,
      styleSheetTheme: widget.styleSheetTheme,
      syntaxHighlighter: widget.syntaxHighlighter,
      onSelectionChanged:
          widget.onSelectionChanged != null ? _handleSelectionChanged : null,
      onTapLink: _handleTapLink,
      onTapText: widget.onTapText != null ? _handleTapText : null,
      imageDirectory: widget.imageDirectory,
      blockSyntaxes: widget.blockSyntaxes,
      inlineSyntaxes: widget.inlineSyntaxes,
      extensionSet: widget.extensionSet,
      // ignore: deprecated_member_use, deprecated_member_use_from_same_package
      imageBuilder: widget.imageBuilder,
      sizedImageBuilder: widget.sizedImageBuilder,
      checkboxBuilder: widget.checkboxBuilder,
      bulletBuilder: widget.bulletBuilder,
      builders: widget.builders,
      paddingBuilders: widget.paddingBuilders,
      listItemCrossAxisAlignment: widget.listItemCrossAxisAlignment,
      shrinkWrap: widget.shrinkWrap,
      fitContent: widget.fitContent,
      softLineBreak: widget.softLineBreak,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_fallbackToSingle) {
      return _buildMarkdownBody(
        key: const ValueKey<String>('single_fallback'),
        data: widget.data,
      );
    }

    final hasTail = _tail.trim().isNotEmpty;
    if (_completedCache.isEmpty && !hasTail) {
      return Column(
        mainAxisSize: widget.shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: widget.fitContent
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildMarkdownBody(
            key: const ValueKey<String>('tail'),
            data: widget.data,
          ),
        ],
      );
    }

    final blockSpacing = widget.styleSheet?.blockSpacing ?? 8.0;
    if (_cachedSpacer == null || _cachedBlockSpacing != blockSpacing) {
      _cachedBlockSpacing = blockSpacing;
      _cachedSpacer = SizedBox(height: blockSpacing);
    }
    final spacer = _cachedSpacer!;

    final children = <Widget>[];
    for (var i = 0; i < _completedCache.length; i++) {
      if (children.isNotEmpty) {
        children.add(spacer);
      }
      children.add(_completedCache[i].widget);
    }
    if (hasTail) {
      if (children.isNotEmpty) {
        children.add(spacer);
      }
      children.add(
        _buildMarkdownBody(
          key: const ValueKey<String>('tail'),
          data: _tail,
        ),
      );
    }

    return Column(
      mainAxisSize: widget.shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: widget.fitContent
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.stretch,
      children: children,
    );
  }
}
