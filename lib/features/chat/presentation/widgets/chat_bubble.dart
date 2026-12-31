import '../../../../core/widgets/pocket_markdown.dart';
import '../../../../core/widgets/streaming_markdown_body.dart';
import '../../../../core/avatar/avatar_identity_service.dart';
import '../../../../core/avatar/pixel_orb_avatar.dart';
import '../../../../core/avatar/pixel_orb_engine.dart';
import '../../../../core/avatar/pixel_orb_seed.dart';
import '../../../../core/widgets/attachment_tiles.dart';
import '../../../../core/widgets/glass_message_bubble.dart';
import '../../../../core/widgets/liquid_glass_chat/user_message_focus_overlay.dart';
import 'citation_chips.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/utils/image_decoder.dart';
import '../../../../core/utils/markdown_handlers.dart';
import '../../../../core/utils/url_validator.dart';
import '../../../../services/tool_calling_service.dart' show ToolDefinition;
import '../../../../services/remote_usage.dart';
import '../../../../services/storage_service.dart';
import '../../domain/models/chat_message.dart';
import '../../domain/models/reply_fallback.dart';
import '../../domain/models/cited_answer_model.dart';
import '../../domain/models/message_citation.dart';
import '../../domain/models/text_file_attachment.dart';
import '../../domain/models/tool_call_record.dart';
import '../../../settings/presentation/providers/appearance_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/editing_message_provider.dart';
import '../../../../core/providers.dart';
import '../dialogs/report_response_dialog.dart';
import 'activity_trace.dart';
import 'cited_answer_view.dart';
import 'thinking_trace.dart';
import 'tool_calls_timeline.dart';
import 'workspace_file_card.dart';
import '../providers/audio_provider.dart';

// Helper class for formatting timestamps
class TimestampFormatter {
  static String format(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inDays < 1) {
      final hour = timestamp.hour;
      final minute = timestamp.minute.toString().padLeft(2, '0');
      final period = hour >= 12 ? 'PM' : 'AM';
      final formattedHour = hour % 12 == 0 ? 12 : hour % 12;
      return '$formattedHour:$minute $period';
    } else if (difference.inDays < 2) {
      return 'Yesterday';
    } else {
      return '${timestamp.month}/${timestamp.day}/${timestamp.year}';
    }
  }
}

class ChatBubble extends ConsumerStatefulWidget {
  final ChatMessage message;
  final bool isStreaming;

  /// Off when this message is part of a longer reply: the author orb shows on
  /// the first part and the copy/share row under the last.
  final bool showAuthor;
  final bool showActions;

  /// Show reasoning as an activity-rail row instead of the calm headline.
  final bool detailedTrace;

  /// Live tool calls during streaming (committed calls live in `message.toolCalls`).
  final List<ToolCallRecord> streamingToolCalls;

  /// Handler for inline confirmation cards while a tool step awaits approval.
  final ToolStepConfirmCallback? onConfirmToolStep;

  /// Optional session ID used for starring/saving messages outside main Chat
  /// (for example, in Code Mode). Defaults to `chatProvider.currentSessionId`.
  final String? starSessionId;

  /// Optional edit handler for user messages outside main Chat.
  final void Function(ChatMessage message, String newContent)? onSaveEdit;

  /// Optional callback when the user taps Edit to open the composer edit bar.
  final void Function(ChatMessage message)? onRequestEdit;

  /// Optional model name override for the Report dialog.
  final String? reportModelName;

  /// Optional override for showing "Loading model…" next to the waiting orb.
  /// Defaults to `chatProvider.isModelLoading`.
  final bool? isModelLoading;

  /// True while a reply is being written; disables version switching and
  /// regeneration controls.
  final bool isBusy;

  /// True inside a temporary chat; hides persistent actions such as starring.
  final bool isTemporary;

  /// Regenerates this assistant message, keeping its current content as a
  /// version.
  final VoidCallback? onRegenerate;

  /// Switches the active reply version to the given zero-based index.
  final ValueChanged<int>? onSelectVersion;

  /// Deletes the currently active version of this reply.
  final VoidCallback? onDeleteVersion;

  const ChatBubble({
    super.key,
    required this.message,
    this.isStreaming = false,
    this.showAuthor = true,
    this.showActions = true,
    this.detailedTrace = false,
    this.streamingToolCalls = const [],
    this.onConfirmToolStep,
    this.starSessionId,
    this.onSaveEdit,
    this.onRequestEdit,
    this.reportModelName,
    this.isModelLoading,
    this.isBusy = false,
    this.isTemporary = false,
    this.onRegenerate,
    this.onSelectVersion,
    this.onDeleteVersion,
  });

  @override
  ConsumerState<ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends ConsumerState<ChatBubble> {
  static const int _collapsedUserMaxLines = 10;

  final GlobalKey _bubbleKey = GlobalKey();
  List<Uint8List>? _decodedImages;
  bool _userExpanded = false;
  bool _restoredExpandedState = false;
  double _horizontalDragDelta = 0;

  // Cached line-overflow check for collapsible user messages (avoids per-frame
  // TextPainter layout during scroll).
  String? _measuredUserText;
  double? _measuredUserMaxWidth;
  double? _measuredUserFontSize;
  TextScaler? _measuredUserTextScaler;
  TextDirection? _measuredUserDirection;
  bool _measuredUserExceedsLimit = false;

  String get _expandedStorageKey =>
      'user_msg_expanded_${widget.message.timestamp.microsecondsSinceEpoch}_${widget.message.content.hashCode}';

  bool _userTextExceedsLimit({
    required String text,
    required TextStyle style,
    required double maxWidth,
    required TextDirection textDirection,
    required TextScaler textScaler,
  }) {
    if (!maxWidth.isFinite || maxWidth <= 0) return false;
    if (_measuredUserText == text &&
        _measuredUserMaxWidth != null &&
        (_measuredUserMaxWidth! - maxWidth).abs() < 0.5 &&
        _measuredUserFontSize == style.fontSize &&
        _measuredUserTextScaler == textScaler &&
        _measuredUserDirection == textDirection) {
      return _measuredUserExceedsLimit;
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: _collapsedUserMaxLines,
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout(maxWidth: maxWidth);
    final exceeds = painter.didExceedMaxLines;
    painter.dispose();

    _measuredUserText = text;
    _measuredUserMaxWidth = maxWidth;
    _measuredUserFontSize = style.fontSize;
    _measuredUserTextScaler = textScaler;
    _measuredUserDirection = textDirection;
    _measuredUserExceedsLimit = exceeds;
    return exceeds;
  }

  void _toggleUserExpanded() {
    HapticFeedback.selectionClick();
    final next = !_userExpanded;
    PageStorage.maybeOf(context)?.writeState(
      context,
      next,
      identifier: _expandedStorageKey,
    );
    setState(() => _userExpanded = next);
  }

  // Cache for MarkdownStyleSheet to prevent expensive reconstruction on every frame during streaming
  final Map<String, MarkdownElementBuilder> _markdownBuilders =
      pocketMarkdownBuilders();
  MarkdownStyleSheet? _cachedStyleSheet;
  ThemeData? _cachedTheme;
  double? _cachedFontSize;
  Color? _cachedTextColor;

  // Cache for parsed bidirectional CitedAnswerDocument once streaming settles
  CitedAnswerDocument? _cachedCitedDoc;
  String? _cachedCitedContent;
  List<String>? _cachedCitedRawCitations;
  List<String>? _cachedCitedRawTools;

  CitedAnswerDocument? _resolveCitedDoc({
    required bool isStreaming,
    required ChatMessage message,
    required List<ToolCallRecord> toolCalls,
    required List<MessageCitation> citations,
  }) {
    if (isStreaming || message.content.trim().isEmpty) return null;
    if (_cachedCitedContent == message.content &&
        listEquals(_cachedCitedRawCitations, message.citations) &&
        listEquals(_cachedCitedRawTools, message.toolCalls)) {
      return _cachedCitedDoc;
    }
    _cachedCitedContent = message.content;
    _cachedCitedRawCitations = message.citations;
    _cachedCitedRawTools = message.toolCalls;
    _cachedCitedDoc = CitedAnswerParser.build(
      content: message.content,
      toolCalls: toolCalls,
      ragCitations: citations,
    );
    return _cachedCitedDoc;
  }

  @override
  void initState() {
    super.initState();
    _decodeImages();
  }

  MarkdownStyleSheet _getStyleSheet(
    ThemeData theme,
    double fontSize,
    Color textColor,
  ) {
    if (_cachedStyleSheet != null &&
        identical(_cachedTheme, theme) &&
        _cachedFontSize == fontSize &&
        _cachedTextColor == textColor) {
      return _cachedStyleSheet!;
    }

    _cachedTheme = theme;
    _cachedFontSize = fontSize;
    _cachedTextColor = textColor;
    _cachedStyleSheet = pocketMarkdownStyle(
      theme,
      fontSize: fontSize,
      color: textColor,
    );
    return _cachedStyleSheet!;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_restoredExpandedState && widget.message.role == 'user') {
      _restoredExpandedState = true;
      final saved = PageStorage.maybeOf(context)?.readState(
        context,
        identifier: _expandedStorageKey,
      );
      if (saved is bool) {
        _userExpanded = saved;
      }
    }
  }

  @override
  void didUpdateWidget(ChatBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldImages = oldWidget.message.images;
    final newImages = widget.message.images;
    if (oldImages != newImages && !listEquals(oldImages, newImages)) {
      _decodeImages();
    }
    if (oldWidget.message.content != widget.message.content ||
        oldWidget.message.timestamp != widget.message.timestamp) {
      _measuredUserText = null;
      final saved = PageStorage.maybeOf(context)?.readState(
        context,
        identifier: _expandedStorageKey,
      );
      _userExpanded = saved is bool ? saved : false;
    }
  }

  static List<String>? _skillPatternIds;
  static RegExp? _skillPattern;

  /// Turns `/skill` into a link, for the skills in [storage].
  static String _linkSkills(String content, StorageService storage) {
    if (!content.contains('/')) return content;
    final ids = [for (final skill in storage.getSkills()) skill.id];
    if (ids.isEmpty) return content;
    if (!listEquals(ids, _skillPatternIds)) {
      _skillPatternIds = ids;
      // Longest first, so a skill whose name starts with another one's wins.
      final names = [...ids]..sort((a, b) => b.length.compareTo(a.length));
      _skillPattern = RegExp('/(${names.map(RegExp.escape).join('|')})\\b');
    }
    return content.replaceAllMapped(
      _skillPattern!,
      (match) => '[/${match[1]}](skill://${match[1]})',
    );
  }

  Future<void> _decodeImages() async {
    if (widget.message.images != null && widget.message.images!.isNotEmpty) {
      final images = await IsolateImageDecoder.decodeImages(
        widget.message.images!,
      );
      if (mounted) {
        setState(() {
          _decodedImages = images;
        });
      }
    } else {
      if (_decodedImages != null) {
        setState(() {
          _decodedImages = null;
        });
      }
    }
  }

  void _showImageViewer(Uint8List bytes) {
    showAttachmentImageViewer(context, bytes);
  }

  void _showAttachmentViewer(String title, String content) {
    showAttachmentTextViewer(context, title: title, content: content);
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (message.content.startsWith('🔧 [TOOL_CALL]')) {
      return _buildToolCard(context, true, message.content, theme, colorScheme);
    }
    if (message.content.startsWith('🔧 [TOOL_RESPONSE]')) {
      return _buildToolCard(
        context,
        false,
        message.content,
        theme,
        colorScheme,
      );
    }

    final isUser = message.role == 'user';

    final appearance = ref.watch(
      appearanceProvider.select(
        (state) => (
          userMsgColor: state.userMsgColor,
          msgOpacity: state.msgOpacity,
          bubbleRadius: state.bubbleRadius,
          fontSize: state.fontSize,
          chatPadding: state.chatPadding,
          bubbleElevation: state.bubbleElevation,
          showAvatars: state.showAvatars,
        ),
      ),
    );

    final scheme = Theme.of(context).colorScheme;
    // Neutral glass by default; a colour picked in Appearance tints the glass.
    final userBubbleTint = resolveBubbleColor(
      appearance.userMsgColor,
      scheme.surfaceContainerHigh,
    );
    final userBubbleColor =
        userBubbleTint.withValues(alpha: appearance.msgOpacity);
    final fontSize = appearance.fontSize;
    final bubblePad = EdgeInsets.symmetric(
      horizontal: appearance.chatPadding,
      vertical: appearance.chatPadding * 0.72,
    );
    final bubbleRadius = BorderRadius.circular(appearance.bubbleRadius);
    final textColor =
        isUser ? readableOn(userBubbleColor, scheme) : scheme.onSurface;

    final storage = ref.watch(storageServiceProvider);
    final hasThinking =
        message.thinkingContent != null && message.thinkingContent!.isNotEmpty;
    final toolCalls = widget.streamingToolCalls.isNotEmpty
        ? widget.streamingToolCalls
        : message.decodedToolCalls;
    final hasToolCalls = toolCalls.isNotEmpty;

    // Show loading indicator only when content, thinking, and tool calls are all empty.
    if (!isUser && message.content.isEmpty && !hasThinking && !hasToolCalls) {
      final isSearchingWeb =
          ref.watch(chatProvider.select((s) => s.isSearchingWeb));
      final bool loadingModel = widget.isModelLoading ??
          ref.watch(chatProvider.select((s) => s.isModelLoading));

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
        child: Align(
          alignment: Alignment.centerLeft,
          child: isSearchingWeb
              ? ThinkingHeadline(
                  title: 'Searching the web',
                  orbState: AgentOrbState.searching,
                  fontSize: fontSize,
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AgentOrb(
                      state: AgentOrbState.waiting,
                      size: ThinkingHeadline.orbSize,
                    ),
                    if (loadingModel) ...[
                      const SizedBox(width: 10),
                      Text(
                        'Loading model…',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: fontSize * 0.92,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      );
    }

    return ValueListenableBuilder(
      valueListenable: storage.starredMessagesListenable,
      builder: (context, _, __) {
        final isStarred = storage.isMessageStarred(message);

        // ── USER MESSAGE: images and files stand on their own above a
        // right-aligned liquid-glass text bubble ──
        if (isUser) {
          final isEdited = message.isEdited == true;
          final images = _decodedImages ?? const <Uint8List>[];
          final files = message.attachments ?? const <TextFileAttachment>[];
          final hasText = message.content.trim().isNotEmpty;
          return Padding(
            padding: const EdgeInsets.fromLTRB(48, 6, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (images.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: files.isNotEmpty || hasText ? 6 : 0,
                    ),
                    child: _SentImages(
                      images: images,
                      onOpen: _showImageViewer,
                    ),
                  ),
                if (files.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(bottom: hasText ? 6 : 0),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final file in files)
                          Semantics(
                            button: true,
                            label: file.name,
                            child: AttachmentFileTile(
                              name: file.name,
                              sizeBytes: file.sizeBytes,
                              width: 204,
                              height: 64,
                              glass: true,
                              onTap: () => _showAttachmentViewer(
                                file.name,
                                file.content,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (hasText)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TapTarget(
                        alignment: Alignment.centerRight,
                        child: Semantics(
                          hint: 'Tap for quick actions',
                          child: GestureDetector(
                            onTap: () => _showUserFocusOverlay(
                              context,
                              isStarred,
                              userBubbleTint,
                              textColor,
                              appearance.bubbleRadius,
                            ),
                            child: GlassMessageBubble(
                              key: _bubbleKey,
                              tint: userBubbleTint,
                              opacity: appearance.msgOpacity,
                              borderRadius: bubbleRadius,
                              padding: bubblePad,
                              elevated: appearance.bubbleElevation,
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final processed =
                                      _linkSkills(message.content, storage);
                                  final isMarkdown =
                                      processed != message.content;
                                  final bodyStyle =
                                      (theme.textTheme.bodyLarge ??
                                              const TextStyle())
                                          .copyWith(
                                    color: textColor,
                                    fontSize: fontSize,
                                    height: 1.45,
                                  );
                                  final textScaler = MediaQuery.textScalerOf(
                                    context,
                                  );
                                  final textDirection =
                                      Directionality.of(context);
                                  final exceeds = _userTextExceedsLimit(
                                    text: message.content,
                                    style: bodyStyle,
                                    maxWidth: constraints.maxWidth,
                                    textDirection: textDirection,
                                    textScaler: textScaler,
                                  );

                                  Widget buildMarkdown() => MarkdownBody(
                                        data: processed,
                                        builders: _markdownBuilders,
                                        // ignore: deprecated_member_use
                                        imageBuilder:
                                            MarkdownHandlers.imageBuilder,
                                        onTapLink: (text, href, title) {
                                          if (href != null &&
                                              href.startsWith('skill://')) {
                                            final skillId = href.replaceFirst(
                                                'skill://', '');
                                            context.push(
                                              '/settings/skills/details/$skillId',
                                            );
                                          }
                                        },
                                        styleSheet: _getStyleSheet(
                                          theme,
                                          fontSize,
                                          textColor,
                                        ),
                                      );

                                  if (!exceeds) {
                                    return isMarkdown
                                        ? buildMarkdown()
                                        : Text(
                                            message.content,
                                            style: bodyStyle,
                                          );
                                  }

                                  final isCollapsed = !_userExpanded;
                                  final lineHeight =
                                      textScaler.scale(fontSize) *
                                          (bodyStyle.height ?? 1.45);
                                  final collapsedMaxHeight =
                                      lineHeight * _collapsedUserMaxLines;
                                  final Widget body;
                                  if (isCollapsed) {
                                    final Widget clipped = isMarkdown
                                        ? ConstrainedBox(
                                            constraints: BoxConstraints(
                                              maxHeight: collapsedMaxHeight,
                                            ),
                                            child: ClipRect(
                                              child: SingleChildScrollView(
                                                physics:
                                                    const NeverScrollableScrollPhysics(),
                                                child: buildMarkdown(),
                                              ),
                                            ),
                                          )
                                        : Text(
                                            message.content,
                                            maxLines:
                                                _collapsedUserMaxLines + 1,
                                            overflow: TextOverflow.clip,
                                            style: bodyStyle,
                                          );
                                    body = ShaderMask(
                                      shaderCallback: (bounds) =>
                                          LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          textColor,
                                          textColor,
                                          textColor.withValues(alpha: 0),
                                        ],
                                        stops: const [0.0, 0.72, 1.0],
                                      ).createShader(bounds),
                                      blendMode: BlendMode.dstIn,
                                      child: clipped,
                                    );
                                  } else {
                                    body = isMarkdown
                                        ? buildMarkdown()
                                        : Text(
                                            message.content,
                                            style: bodyStyle,
                                          );
                                  }

                                  final toggleLabel =
                                      _userExpanded ? 'Show less' : 'Show more';
                                  final reduceMotion =
                                      MediaQuery.disableAnimationsOf(context);

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      body,
                                      Material(
                                        type: MaterialType.transparency,
                                        child: Semantics(
                                          button: true,
                                          label: toggleLabel,
                                          child: InkWell(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            onTap: _toggleUserExpanded,
                                            child: ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                minHeight: 48,
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      toggleLabel,
                                                      style: theme
                                                          .textTheme.labelMedium
                                                          ?.copyWith(
                                                        color: textColor
                                                            .withValues(
                                                          alpha: 0.82,
                                                        ),
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 2),
                                                    AnimatedRotation(
                                                      turns: _userExpanded
                                                          ? 0.5
                                                          : 0.0,
                                                      duration: reduceMotion
                                                          ? Duration.zero
                                                          : const Duration(
                                                              milliseconds: 180,
                                                            ),
                                                      child: AppIcon(
                                                        AppIcons
                                                            .expandMoreRounded,
                                                        size: 16,
                                                        color: textColor
                                                            .withValues(
                                                          alpha: 0.82,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),
                        )),
                  ),
                if (isStarred || isEdited)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isStarred) ...[
                          Icon(
                            Icons.star_rounded,
                            size: 12,
                            color: scheme.tertiary,
                          ),
                          const SizedBox(width: 4),
                        ],
                        if (isEdited)
                          Text(
                            'Edited',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant.withValues(
                                alpha: 0.72,
                              ),
                              fontSize: 10.5,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        }

        // ── ASSISTANT MESSAGE: Open, bubble-less editorial layout ──
        final citations = message.decodedCitations;
        final rawBody = message.content;
        final citedDoc = _resolveCitedDoc(
          isStreaming: widget.isStreaming,
          message: message,
          toolCalls: toolCalls,
          citations: citations,
        );
        final showHeaderSourceBadge = citations.isNotEmpty && citedDoc == null;
        final versionCount = message.versionCount;
        final activeVersionIdx = message.activeVersionIndex;
        final hasMultipleVersions = versionCount > 1;
        final canSwipeVersions = !widget.isStreaming &&
            hasMultipleVersions &&
            !widget.isBusy &&
            widget.onSelectVersion != null;

        void handleHorizontalDragEnd(DragEndDetails details) {
          final velocity = details.primaryVelocity ?? 0;
          final delta = _horizontalDragDelta;
          _horizontalDragDelta = 0;
          if (velocity.abs() < 250 && delta.abs() < 56) return;
          final isRtl = Directionality.of(context) == TextDirection.rtl;
          final negative = velocity.abs() >= 250 ? velocity < 0 : delta < 0;
          final goNext = isRtl ? !negative : negative;
          if (goNext && activeVersionIdx < versionCount - 1) {
            HapticFeedback.selectionClick();
            widget.onSelectVersion?.call(activeVersionIdx + 1);
          } else if (!goNext && activeVersionIdx > 0) {
            HapticFeedback.selectionClick();
            widget.onSelectVersion?.call(activeVersionIdx - 1);
          }
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: Semantics(
            container: true,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart:
                  canSwipeVersions ? (_) => _horizontalDragDelta = 0 : null,
              onHorizontalDragUpdate: canSwipeVersions
                  ? (details) =>
                      _horizontalDragDelta += details.primaryDelta ?? 0
                  : null,
              onHorizontalDragEnd:
                  canSwipeVersions ? handleHorizontalDragEnd : null,
              child: Container(
                key: _bubbleKey,
                width: double.infinity,
                color: Colors.transparent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Optional author orb (Settings › Appearance & Themes).
                    // Off by default; when enabled, always matches the active
                    // persona's orb shown in the chat app bar.
                    if (appearance.showAvatars && widget.showAuthor)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Builder(
                          builder: (context) {
                            final personaId = ref.watch(
                                  chatProvider.select((s) => s.activePersonaId),
                                ) ??
                                'general_assistant';

                            Widget buildOrb() {
                              String? resolvedSeed;
                              final persona = storage
                                  .getPersonas()
                                  .where((p) => p.id == personaId)
                                  .firstOrNull;
                              if (persona != null) {
                                resolvedSeed = const AvatarIdentityService()
                                    .ensureSeed(persona)
                                    .avatarSeed;
                              } else if (PixelOrbSeedGenerator.isValidSeed(
                                message.avatarSeed,
                              )) {
                                resolvedSeed = message.avatarSeed;
                              }
                              return PixelOrbAvatar(
                                seed: resolvedSeed,
                                fallbackKey: personaId,
                                size: 24,
                                ringWidth: 0,
                                pulseOnTap: false,
                                motion: !widget.isStreaming
                                    ? PixelOrbMotion.staticFrame
                                    : (message.content.isEmpty
                                        ? PixelOrbMotion.thinking
                                        : PixelOrbMotion.streaming),
                              );
                            }

                            try {
                              return ValueListenableBuilder(
                                valueListenable: storage.personaBoxListenable,
                                builder: (_, __, ___) => buildOrb(),
                              );
                            } catch (_) {
                              return buildOrb();
                            }
                          },
                        ),
                      ),
                    if (hasToolCalls)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: ToolCallsTimeline(
                                records: toolCalls,
                                thinking: message.thinkingContent ?? '',
                                live: widget.isStreaming &&
                                    message.content.isEmpty,
                                onConfirmStep: widget.onConfirmToolStep,
                                onOpenUrl: (uri) async {
                                  try {
                                    await ref
                                        .read(externalNavigationServiceProvider)
                                        .openHttpUrl(
                                          uri,
                                          trigger: 'tool_source',
                                        );
                                  } catch (error) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(error.toString())),
                                    );
                                  }
                                },
                              ),
                            ),
                            if (showHeaderSourceBadge) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.bookOpen,
                                      size: 13,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '${citations.length} ${citations.length == 1 ? 'source' : 'sources'}',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      )
                    else if (hasThinking || showHeaderSourceBadge)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (hasThinking)
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: AnimatedSwitcher(
                                    duration: const Duration(
                                      milliseconds: 260,
                                    ),
                                    layoutBuilder: (current, previous) => Stack(
                                      alignment: Alignment.topLeft,
                                      children: [
                                        ...previous,
                                        if (current != null) current,
                                      ],
                                    ),
                                    child: widget.detailedTrace
                                        ? ActivityTrace(
                                            key: const ValueKey('rail'),
                                            nodes: [
                                              ThoughtNode(
                                                message.thinkingContent!,
                                              ),
                                            ],
                                            live: widget.isStreaming &&
                                                message.content.isEmpty,
                                          )
                                        : widget.isStreaming &&
                                                message.content.isEmpty
                                            ? LiveThinking(
                                                key: const ValueKey('live'),
                                                thinking:
                                                    message.thinkingContent!,
                                                fontSize: fontSize,
                                              )
                                            : ShowThinkingButton(
                                                key: const ValueKey('settled'),
                                                thinking:
                                                    message.thinkingContent!,
                                                fontSize: fontSize,
                                              ),
                                  ),
                                ),
                              )
                            else
                              const Spacer(),
                            if (showHeaderSourceBadge)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.bookOpen,
                                      size: 13,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '${citations.length} ${citations.length == 1 ? 'source' : 'sources'}',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (!widget.isStreaming &&
                        hasThinking &&
                        message.content.trim().isEmpty)
                      _NoAnswerNote(color: textColor, fontSize: fontSize),
                    if (rawBody.isNotEmpty)
                      Builder(
                        builder: (context) {
                          if (citedDoc != null) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: CitedAnswerView(
                                document: citedDoc,
                                textColor: textColor,
                                fontSize: fontSize,
                                markdownStyleSheet: _getStyleSheet(
                                  theme,
                                  fontSize,
                                  textColor,
                                ),
                                skillIds: [
                                  for (final s in storage.getSkills()) s.id,
                                ],
                                retrievalNotice: message.retrievalNotice,
                                onOpenSkill: (skillId) {
                                  context.push(
                                    '/settings/skills/details/$skillId',
                                  );
                                },
                                onOpenUrl: (uri) async {
                                  if (!UrlValidator.isSecureUrl(uri)) return;
                                  try {
                                    await ref
                                        .read(externalNavigationServiceProvider)
                                        .openHttpUrl(
                                          uri,
                                          trigger: 'cited_answer_source',
                                        );
                                  } catch (error) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(error.toString())),
                                    );
                                  }
                                },
                              ),
                            );
                          }
                          final processed = linkInlineCitations(
                            _linkSkills(rawBody, storage),
                            citations,
                          );
                          final styleSheet = _getStyleSheet(
                            theme,
                            fontSize,
                            textColor,
                          );
                          Future<void> handleTapLink(
                            String text,
                            String? href,
                            String title,
                          ) async {
                            if (href != null) {
                              if (href.startsWith('citation://')) {
                                final index = int.tryParse(
                                  href.replaceFirst('citation://', ''),
                                );
                                if (index != null &&
                                    index >= 0 &&
                                    index < citations.length) {
                                  await showCitationSheet(
                                    context,
                                    citations[index],
                                  );
                                }
                                return;
                              }
                              if (href.startsWith('skill://')) {
                                final skillId =
                                    href.replaceFirst('skill://', '');
                                context.push(
                                  '/settings/skills/details/$skillId',
                                );
                                return;
                              }
                              final path = workspaceFilePath(href);
                              if (path != null) {
                                await openWorkspaceFile(context, ref, path);
                                return;
                              }
                              final uri = Uri.tryParse(href);
                              if (uri != null &&
                                  UrlValidator.isSecureUrl(uri)) {
                                try {
                                  await ref
                                      .read(externalNavigationServiceProvider)
                                      .openHttpUrl(
                                        uri,
                                        trigger: 'chat_message_link',
                                      );
                                } catch (error) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(error.toString())),
                                  );
                                }
                              }
                            }
                          }

                          if (widget.isStreaming) {
                            return StreamingMarkdownBody(
                              data: processed,
                              builders: _markdownBuilders,
                              // ignore: deprecated_member_use
                              imageBuilder: MarkdownHandlers.imageBuilder,
                              onTapLink: handleTapLink,
                              styleSheet: styleSheet,
                            );
                          }
                          return MarkdownBody(
                            data: processed,
                            builders: pocketMarkdownBuilders(),
                            // ignore: deprecated_member_use
                            imageBuilder: MarkdownHandlers.imageBuilder,
                            onTapLink: handleTapLink,
                            styleSheet: styleSheet,
                          );
                        },
                      ),
                    if (!widget.isStreaming)
                      for (final path in workspaceFileLinks(rawBody).take(4))
                        WorkspaceFileCard(key: ValueKey(path), path: path),
                    if (ReplyFallback.tryDecode(message.fallback)
                        case final fallback?)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: ReplyNoticePill(
                          AppLocalizations.of(context).computersAnsweredHere(
                            fallback.computer,
                            fallback.model,
                          ),
                        ),
                      ),
                    if (!widget.isStreaming)
                      for (final service in ToolCallRecord.unsavedIn(toolCalls))
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: ReplyNoticePill(
                            service == ToolDefinition.folderService
                                ? AppLocalizations.of(context)
                                    .replyNothingSavedFolder
                                : AppLocalizations.of(context)
                                    .replyNothingSaved(service),
                          ),
                        ),
                    if (citedDoc == null &&
                        (citations.isNotEmpty ||
                            message.hasNoRetrievedSources ||
                            message.retrievalNotice != null))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: CitationChips(
                          citations: citations,
                          textColor: textColor,
                          fontSize: fontSize,
                          ragAttempted: message.ragWasAttempted,
                          retrievalNotice: message.retrievalNotice,
                        ),
                      ),
                    if (widget.showActions &&
                        !widget.isStreaming &&
                        message.content.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.zero,
                        child: Builder(
                          builder: (context) {
                            final l10n = Localizations.of<AppLocalizations>(
                              context,
                              AppLocalizations,
                            );
                            final regenLabel =
                                l10n?.replyRegenerate ?? 'Regenerate';
                            final moreLabel =
                                l10n?.replyMoreActions ?? 'More reply actions';
                            final deleteVersionLabel =
                                l10n?.replyDeleteVersion ??
                                    'Delete this version';
                            final speechId =
                                '${message.timestamp.millisecondsSinceEpoch}';
                            final isSpeakingThis = ref.watch(
                              ttsProvider.select((id) => id == speechId),
                            );
                            final remoteUsage = message.decodedRemoteUsage;
                            final speedText = (message.tokensPerSecond !=
                                        null &&
                                    message.tokensPerSecond! > 0)
                                ? '${message.tokensPerSecond!.toStringAsFixed(1)} tok/s'
                                : null;
                            String? usageSummary;
                            if (remoteUsage != null &&
                                (remoteUsage.hasTokenCounts ||
                                    remoteUsage.hasReportedCost)) {
                              final parts = <String>[];
                              if (remoteUsage.hasTokenCounts) {
                                final inTok =
                                    RemoteUsageCalculator.formatTokens(
                                  remoteUsage.promptTokens ?? 0,
                                );
                                final outTok =
                                    RemoteUsageCalculator.formatTokens(
                                  remoteUsage.completionTokens ?? 0,
                                );
                                parts.add(
                                  l10n?.usageTokensInOut(inTok, outTok) ??
                                      '$inTok in · $outTok out',
                                );
                              }
                              if (remoteUsage.reportedCostUsd != null) {
                                parts.add(
                                  RemoteUsageCalculator.formatUsd(
                                    remoteUsage.reportedCostUsd!,
                                  ),
                                );
                              }
                              usageSummary = parts.join(' · ');
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    _AssistantInlineAction(
                                      icon: LucideIcons.copy,
                                      tooltip: 'Copy',
                                      color: textColor,
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        Clipboard.setData(
                                          ClipboardData(text: message.content),
                                        );
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content:
                                                Text('Copied to clipboard'),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      },
                                    ),
                                    _AssistantInlineAction(
                                      icon: isSpeakingThis
                                          ? LucideIcons.square
                                          : LucideIcons.volume2,
                                      tooltip: isSpeakingThis
                                          ? (l10n?.voiceStopReadingTooltip ??
                                              'Stop reading')
                                          : (l10n?.voiceReadAloudTooltip ??
                                              'Read aloud'),
                                      color: textColor,
                                      active: isSpeakingThis,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        ref.read(ttsProvider.notifier).speak(
                                              message.content,
                                              speechId,
                                            );
                                      },
                                    ),
                                    _AssistantInlineAction(
                                      icon: LucideIcons.share2,
                                      tooltip: 'Share',
                                      color: textColor,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        SharePlus.instance.share(
                                          ShareParams(text: message.content),
                                        );
                                      },
                                    ),
                                    if (widget.onRegenerate != null)
                                      _AssistantInlineAction(
                                        icon: LucideIcons.refreshCw,
                                        tooltip: regenLabel,
                                        color: textColor,
                                        enabled: !widget.isBusy,
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          widget.onRegenerate?.call();
                                        },
                                      ),
                                    TapTarget.inRow(context,
                                        child: GlassMenuButton<
                                            _ReplyOverflowAction>(
                                          tooltip: moreLabel,
                                          itemBuilder: (_) => [
                                            const GlassMenuItem(
                                              value:
                                                  _ReplyOverflowAction.report,
                                              label: 'Report response',
                                              icon: LucideIcons.flag,
                                            ),
                                            if (hasMultipleVersions &&
                                                widget.onDeleteVersion !=
                                                    null) ...[
                                              const GlassMenuItem.divider(),
                                              GlassMenuItem(
                                                value: _ReplyOverflowAction
                                                    .deleteVersion,
                                                label: deleteVersionLabel,
                                                icon: LucideIcons.trash2,
                                                destructive: true,
                                                enabled: !widget.isBusy,
                                              ),
                                            ],
                                          ],
                                          onSelected: (action) {
                                            HapticFeedback.selectionClick();
                                            switch (action) {
                                              case _ReplyOverflowAction.report:
                                                showReportResponseDialog(
                                                  context,
                                                  ref,
                                                  response: message.content,
                                                  modelName: widget
                                                          .reportModelName ??
                                                      ref
                                                          .read(chatProvider)
                                                          .selectedModel,
                                                  disableLocalSave:
                                                      widget.isTemporary,
                                                );
                                              case _ReplyOverflowAction
                                                    .deleteVersion:
                                                widget.onDeleteVersion?.call();
                                            }
                                          },
                                          child: Tooltip(
                                            message: moreLabel,
                                            child: Padding(
                                              padding: const EdgeInsets.all(6),
                                              child: Icon(
                                                LucideIcons.ellipsis,
                                                size: 16,
                                                color: textColor.withValues(
                                                  alpha: 0.55,
                                                ),
                                              ),
                                            ),
                                          ),
                                        )),
                                    if (!widget.isTemporary)
                                      _AssistantInlineAction(
                                        icon: isStarred
                                            ? Icons.star_rounded
                                            : LucideIcons.star,
                                        tooltip: isStarred ? 'Saved' : 'Save',
                                        color: isStarred
                                            ? scheme.tertiary
                                            : textColor,
                                        active: isStarred,
                                        onTap: () async {
                                          HapticFeedback.selectionClick();
                                          final chatId = widget.starSessionId ??
                                              ref
                                                  .read(chatProvider)
                                                  .currentSessionId;
                                          if (chatId != null) {
                                            await storage.toggleStarMessage(
                                              chatId,
                                              message,
                                            );
                                          }
                                        },
                                      ),
                                  ],
                                ),
                                if (usageSummary != null || speedText != null)
                                  Text(
                                    [usageSummary, speedText]
                                        .nonNulls
                                        .join(' · '),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: textColor.withValues(alpha: 0.72),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    if (!widget.isStreaming &&
                        hasMultipleVersions &&
                        widget.onSelectVersion != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: _ReplyVersionBar(
                          activeIndex: activeVersionIdx,
                          totalVersions: versionCount,
                          disabled: widget.isBusy,
                          color: textColor,
                          onSelect: widget.onSelectVersion!,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showUserFocusOverlay(
    BuildContext context,
    bool isStarred,
    Color bubbleColor,
    Color textColor,
    double bubbleRadius,
  ) {
    final renderObj = _bubbleKey.currentContext?.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return;
    final size = renderObj.size;
    final offset = renderObj.localToGlobal(Offset.zero);
    final storage = ref.read(storageServiceProvider);
    final chatId =
        widget.starSessionId ?? ref.read(chatProvider).currentSessionId;

    HapticFeedback.selectionClick();
    UserMessageFocusOverlay.show(
      context: context,
      sourceRect: offset & size,
      messageText: widget.message.content,
      formattedTime: TimestampFormatter.format(widget.message.timestamp),
      bubbleColor: bubbleColor,
      bubbleTextColor: textColor,
      bubbleRadius: bubbleRadius,
      isStarred: isStarred,
      showStar: !widget.isTemporary,
      isEdited: widget.message.isEdited == true,
      onToggleStar: (_) async {
        if (!widget.isTemporary && chatId != null) {
          await storage.toggleStarMessage(chatId, widget.message);
        }
      },
      onCopy: () {
        Clipboard.setData(ClipboardData(text: widget.message.content));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Copied to clipboard'),
              duration: Duration(seconds: 1),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      },
      onSaveEdit: (newContent) {
        if (widget.onSaveEdit != null) {
          widget.onSaveEdit!(widget.message, newContent);
        } else {
          ref.read(chatProvider.notifier).editMessage(
                widget.message,
                newContent,
              );
        }
      },
      onRequestEdit: () {
        if (widget.onRequestEdit != null) {
          widget.onRequestEdit!(widget.message);
        } else {
          ref
              .read(editingMessageProvider.notifier)
              .setEditingMessage(widget.message);
        }
      },
    );
  }

  Widget _buildToolCard(
    BuildContext context,
    bool isCall,
    String content,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final title = isCall ? 'NATIVE TOOL INVOCATION' : 'TOOL RESPONSE RETURN';
    final icon = isCall
        ? Icons.construction_rounded
        : Icons.check_circle_outline_rounded;
    final accentColor = isCall ? colorScheme.tertiary : colorScheme.primary;
    final containerColor = isCall
        ? colorScheme.tertiaryContainer.withValues(alpha: 0.15)
        : colorScheme.primaryContainer.withValues(alpha: 0.15);

    // Parse the details
    final detail = content.replaceFirst(
      isCall ? '🔧 [TOOL_CALL] ' : '🔧 [TOOL_RESPONSE] ',
      '',
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          decoration: BoxDecoration(
            color: containerColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.3),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.03),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  color: accentColor.withValues(alpha: 0.08),
                  child: Row(
                    children: [
                      Icon(icon, size: 18, color: accentColor),
                      const SizedBox(width: 8),
                      Text(
                        title,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: accentColor,
                          letterSpacing: 0.8,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Text(
                    detail,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontFamily: 'CascadiaMono',
                      fontSize: 12,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Images of a sent message, outside the text bubble: one image stays compact
/// (up to 156 × 156) while keeping its aspect ratio; several sit as 92 × 92
/// square thumbnails. Tap any image to view full screen.
class _SentImages extends StatelessWidget {
  const _SentImages({required this.images, required this.onOpen});

  final List<Uint8List> images;
  final void Function(Uint8List bytes) onOpen;

  @override
  Widget build(BuildContext context) {
    if (images.length > 1) {
      return Wrap(
        alignment: WrapAlignment.end,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final bytes in images)
            AttachmentImageTile(
              bytes: bytes,
              size: 92,
              showMenu: true,
              onTap: () => onOpen(bytes),
            ),
        ],
      );
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(14);
    final bytes = images.first;
    final cacheWidth = (156 * MediaQuery.devicePixelRatioOf(context)).round();
    return Semantics(
      image: true,
      button: true,
      label: 'Attached image',
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: 72,
          minHeight: 56,
          maxWidth: 156,
          maxHeight: 156,
        ),
        child: Stack(
          children: [
            DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: colors.outlineVariant.withValues(
                    alpha: isDark ? 0.45 : 0.55,
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: Stack(
                  children: [
                    Image(
                      image: ResizeImage(
                        MemoryImage(bytes),
                        width: cacheWidth,
                        policy: ResizeImagePolicy.fit,
                        allowUpscaling: false,
                      ),
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                    ),
                    Positioned.fill(
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(onTap: () => onOpen(bytes)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 6,
              bottom: 6,
              child: ImageOverflowMenuButton(bytes: bytes),
            ),
          ],
        ),
      ),
    );
  }
}

enum _ReplyOverflowAction { report, deleteVersion }

class _ReplyVersionBar extends StatelessWidget {
  const _ReplyVersionBar({
    required this.activeIndex,
    required this.totalVersions,
    required this.disabled,
    required this.color,
    required this.onSelect,
  });

  final int activeIndex;
  final int totalVersions;
  final bool disabled;
  final Color color;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final prevLabel = l10n?.replyVersionPrevious ?? 'Previous version';
    final nextLabel = l10n?.replyVersionNext ?? 'Next version';
    final counterLabel = l10n?.replyVersionCounter(
          activeIndex + 1,
          totalVersions,
        ) ??
        'Version ${activeIndex + 1} of $totalVersions';
    final canGoPrev = !disabled && activeIndex > 0;
    final canGoNext = !disabled && activeIndex < totalVersions - 1;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const ValueKey('reply_version_prev'),
          tooltip: prevLabel,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: EdgeInsets.zero,
          icon: Icon(
            LucideIcons.chevronLeft,
            size: 18,
            color: color.withValues(alpha: canGoPrev ? 0.78 : 0.25),
          ),
          onPressed: canGoPrev
              ? () {
                  HapticFeedback.selectionClick();
                  onSelect(activeIndex - 1);
                }
              : null,
        ),
        Semantics(
          label: counterLabel,
          excludeSemantics: true,
          child: Text(
            '${activeIndex + 1}/$totalVersions',
            key: const ValueKey('reply_version_counter'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: color.withValues(alpha: disabled ? 0.35 : 0.76),
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('reply_version_next'),
          tooltip: nextLabel,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: EdgeInsets.zero,
          icon: Icon(
            LucideIcons.chevronRight,
            size: 18,
            color: color.withValues(alpha: canGoNext ? 0.78 : 0.25),
          ),
          onPressed: canGoNext
              ? () {
                  HapticFeedback.selectionClick();
                  onSelect(activeIndex + 1);
                }
              : null,
        ),
      ],
    );
  }
}

class _AssistantInlineAction extends StatelessWidget {
  const _AssistantInlineAction({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
    this.enabled = true,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;
  final bool enabled;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return TapTarget.inRow(context,
        child: Semantics(
          button: true,
          enabled: enabled,
          label: tooltip,
          child: Tooltip(
            message: tooltip,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: enabled ? onTap : null,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  icon,
                  size: 16,
                  color: color.withValues(
                    alpha: !enabled ? 0.24 : (active ? 0.92 : 0.55),
                  ),
                ),
              ),
            ),
          ),
        ));
  }
}

/// Shown when a reply ended while the model was still thinking, so the person
/// knows why there is no answer instead of seeing nothing.
class _NoAnswerNote extends StatelessWidget {
  const _NoAnswerNote({required this.color, required this.fontSize});

  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'The model used its whole reply on thinking, so it did not get '
              'to an answer. Try asking again, or ask a shorter question.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: fontSize * 0.9,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
