import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import '../../domain/models/message_citation.dart';

/// Turns inline `[Source N]` and exact bracketed source labels (such as
/// `[report.pdf, page 3]`) into tappable `citation://<index>` markdown links,
/// skipping fenced code blocks, inline code spans, and existing markdown links.
String linkInlineCitations(
  String content,
  List<MessageCitation> citations,
) {
  if (content.isEmpty || citations.isEmpty) return content;

  final codeSegmentPattern = RegExp(r'```[\s\S]*?```|`[^`\n]+`');
  final buffer = StringBuffer();
  var cursor = 0;

  for (final match in codeSegmentPattern.allMatches(content)) {
    if (match.start > cursor) {
      buffer.write(
        _linkCitationsInText(content.substring(cursor, match.start), citations),
      );
    }
    buffer.write(match.group(0));
    cursor = match.end;
  }
  if (cursor < content.length) {
    buffer.write(_linkCitationsInText(content.substring(cursor), citations));
  }
  return buffer.toString();
}

String _linkCitationsInText(String text, List<MessageCitation> citations) {
  var result = text;
  // Link numbered anchors (`[Source 1]`, `[Source 2]`, ...) without matching
  // labels that are already markdown links (`[Source 1](...)`).
  result = result.replaceAllMapped(
    RegExp(r'\[Source\s+(\d+)\](?!\()'),
    (match) {
      final number = int.tryParse(match.group(1)!);
      if (number == null || number < 1 || number > citations.length) {
        return match.group(0)!;
      }
      return '[Source $number](citation://${number - 1})';
    },
  );

  // Also link exact bracketed filename/page/section labels if the model cited
  // the file label directly instead of `[Source N]`.
  for (var index = 0; index < citations.length; index++) {
    final citation = citations[index];
    final promptLabel = citation.page != null
        ? '[${citation.filename}, page ${citation.page}]'
        : citation.section != null
            ? '[${citation.filename}, section ${citation.section}]'
            : '[${citation.filename}]';
    final pattern = RegExp('${RegExp.escape(promptLabel)}(?!\\()');
    result = result.replaceAll(pattern, '$promptLabel(citation://$index)');
  }
  return result;
}

/// Chips under a reply that list the document passages the model was given,
/// or an honest ungrounded notice when retrieval ran and found nothing.
/// Tapping a chip opens the exact passage in a Liquid Glass sheet.
class CitationChips extends StatelessWidget {
  const CitationChips({
    super.key,
    required this.citations,
    required this.textColor,
    this.fontSize = 14,
    this.ragAttempted = false,
  });

  final List<MessageCitation> citations;
  final Color textColor;
  final double fontSize;
  final bool ragAttempted;

  @override
  Widget build(BuildContext context) {
    if (citations.isEmpty) {
      if (!ragAttempted) return const SizedBox.shrink();
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Semantics(
          label: 'No supporting sources retrieved from your documents.',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.info_outline,
                  size: 14,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'No supporting sources retrieved',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            citations.length == 1
                ? 'Source passage'
                : '${citations.length} source passages',
            style: theme.textTheme.labelSmall?.copyWith(
              color: textColor.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < citations.length; i++)
                Semantics(
                  button: true,
                  label: 'Source ${i + 1}: ${citations[i].label}. '
                      'Opens the passage.',
                  excludeSemantics: true,
                  child: ActionChip(
                    avatar: CircleAvatar(
                      radius: 9,
                      backgroundColor:
                          scheme.surfaceContainerHighest.withValues(alpha: 0.9),
                      child: Text(
                        '${i + 1}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurface,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 220),
                      child: Text(
                        citations[i].label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontSize: fontSize * 0.85,
                        ),
                      ),
                    ),
                    backgroundColor: textColor.withValues(alpha: 0.1),
                    side: BorderSide(color: textColor.withValues(alpha: 0.2)),
                    onPressed: () => showCitationSheet(context, citations[i]),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shows one cited passage in a bottom sheet.
Future<void> showCitationSheet(BuildContext context, MessageCitation citation) {
  return showGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(citation.filename, style: theme.textTheme.titleMedium),
                if (citation.page != null || citation.section != null)
                  Text(
                    citation.page != null
                        ? 'Page ${citation.page}'
                        : 'Section ${citation.section}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      citation.excerpt,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'This is the passage the app gave the model. The model may '
                  'not have used it, so check the reply against it.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
