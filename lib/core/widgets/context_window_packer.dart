import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/chat/domain/models/chat_message.dart';
import '../../l10n/app_localizations.dart';
import '../design_system/pocket_design_tokens.dart';

/// Segment kind packed inside [ContextWindowPacker].
enum ContextBlockKind {
  system,
  history,
  chunk,
  user;

  String get label => switch (this) {
        ContextBlockKind.system => 'System',
        ContextBlockKind.history => 'History',
        ContextBlockKind.chunk => 'Chunk',
        ContextBlockKind.user => 'Question',
      };
}

/// One token-budget block shown on the [ContextWindowPacker] track.
@immutable
class ContextBlockItem {
  const ContextBlockItem({
    required this.id,
    required this.kind,
    required this.tokens,
    this.label,
  });

  final int id;
  final ContextBlockKind kind;
  final int tokens;
  final String? label;

  String get displayLabel => label ?? kind.label;
}

/// Estimates live context blocks for any Chat or Code conversation so
/// [ContextWindowPacker] reflects actual session usage.
List<ContextBlockItem> buildLiveContextBlocks({
  String? systemPrompt,
  required List<ChatMessage> messages,
  int toolSchemaTokens = 0,
}) {
  int est(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    return math.max(1, (trimmed.length / 3.5).ceil());
  }

  final items = <ContextBlockItem>[];
  var nextId = 1;

  final sysTokens = math.max(120, est(systemPrompt ?? '') + toolSchemaTokens);
  items.add(
    ContextBlockItem(
      id: nextId++,
      kind: ContextBlockKind.system,
      tokens: sysTokens,
      label: toolSchemaTokens > 0 ? 'System & tools' : 'System',
    ),
  );

  if (messages.isEmpty) {
    items.add(
      ContextBlockItem(
        id: nextId++,
        kind: ContextBlockKind.user,
        tokens: 64,
        label: 'Question',
      ),
    );
    return items;
  }

  // Separate older history turns, tool/attachment chunks, and the latest question.
  final lastUserIdx = messages.lastIndexWhere((m) => m.role == 'user');
  var historyTokens = 0;
  var chunkTokens = 0;

  for (var i = 0; i < messages.length; i++) {
    final m = messages[i];
    if (i == lastUserIdx) continue;
    historyTokens += est(m.content) + est(m.thinkingContent ?? '');
    if (m.attachments != null) {
      for (final a in m.attachments!) {
        chunkTokens += est(a.content);
      }
    }
    if (m.toolCalls != null && m.toolCalls!.isNotEmpty) {
      for (final raw in m.toolCalls!) {
        chunkTokens += est(raw);
      }
    }
  }

  if (historyTokens > 0) {
    items.add(
      ContextBlockItem(
        id: nextId++,
        kind: ContextBlockKind.history,
        tokens: historyTokens,
      ),
    );
  }
  if (chunkTokens > 0) {
    items.add(
      ContextBlockItem(
        id: nextId++,
        kind: ContextBlockKind.chunk,
        tokens: chunkTokens,
        label: 'Tools / RAG',
      ),
    );
  }

  final latestTokens =
      lastUserIdx >= 0 ? math.max(32, est(messages[lastUserIdx].content)) : 64;
  items.add(
    ContextBlockItem(
      id: nextId++,
      kind: ContextBlockKind.user,
      tokens: latestTokens,
    ),
  );
  return items;
}

/// What fills the context window, shared by Chat, Code and the context sheet:
/// one bar, a legend with token counts, and the window sizes to choose from.
class ContextWindowPacker extends StatelessWidget {
  const ContextWindowPacker({
    super.key,
    required this.items,
    required this.window,
    this.windows = const [],
    this.onWindowChanged,
    this.toolTokensSaved = 0,
    this.measured = false,
  });

  final List<ContextBlockItem> items;

  /// Window size in tokens.
  final int window;

  /// Sizes the running model can be loaded with; empty when it is not ours to
  /// pick.
  final List<int> windows;
  final ValueChanged<int>? onWindowChanged;

  /// Tool schema tokens saved by on-demand MCP tool discovery in the current
  /// turn (0 hides the savings row).
  final int toolTokensSaved;

  /// True when [items] are numbers a provider reported, not estimates.
  final bool measured;

  static String formatNumber(int value) => value.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => ',',
      );

  static String formatK(int tokens) {
    if (tokens < 1000) return '$tokens';
    if (tokens % 1024 == 0) return '${tokens ~/ 1024}K';
    if (tokens % 1000 == 0) return '${tokens ~/ 1000}K';
    return '${(tokens / 1000).toStringAsFixed(1)}K';
  }

  static Color _color(
    ContextBlockKind kind,
    ColorScheme colors,
    PocketDesignTokens tokens,
  ) =>
      switch (kind) {
        ContextBlockKind.system => colors.onSurface.withValues(alpha: 0.38),
        ContextBlockKind.history => colors.onSurface.withValues(alpha: 0.82),
        ContextBlockKind.chunk => tokens.warning,
        ContextBlockKind.user => tokens.success,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);
    final used = items.fold<int>(0, (sum, item) => sum + item.tokens);
    final free = math.max(0, window - used);
    final over = math.max(0, used - window);
    final percent = window > 0 ? (used * 100 / window).round() : 0;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    const figures = [FontFeature.tabularFigures()];

    Widget legend(Color color, String label, int value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              Text(
                formatNumber(value),
                style: muted?.copyWith(fontFeatures: figures),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${measured ? '' : '≈ '}${formatNumber(used)}',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: over > 0 ? colors.error : colors.onSurface,
                  fontFeatures: figures,
                ),
              ),
              TextSpan(
                text: ' of ${formatNumber(window)} tokens',
                style: muted?.copyWith(fontFeatures: figures),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
            height: 10,
            child: ColoredBox(
              color: colors.onSurface.withValues(alpha: 0.10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in items)
                    Expanded(
                      flex: math.max(1, item.tokens),
                      child: ColoredBox(
                        color: over > 0
                            ? colors.error
                            : _color(item.kind, colors, tokens),
                      ),
                    ),
                  if (free > 0) Spacer(flex: free),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          over > 0
              ? '${formatNumber(over)} tokens do not fit. Older messages get trimmed.'
              : '$percent% used · ${formatNumber(free)} free',
          style: muted?.copyWith(
            color: over > 0 ? colors.error : colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        for (final item in items)
          legend(
            _color(item.kind, colors, tokens),
            item.displayLabel,
            item.tokens,
          ),
        if (toolTokensSaved > 0) ...[
          const SizedBox(height: 4),
          Text(
            Localizations.of<AppLocalizations>(context, AppLocalizations)
                    ?.contextToolTokensSaved(formatNumber(toolTokensSaved)) ??
                'Saved ${formatNumber(toolTokensSaved)} tool tokens',
            key: const ValueKey('context-tool-tokens-saved'),
            style: muted?.copyWith(fontFeatures: figures),
          ),
        ],
        if (windows.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Window size', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final size in windows)
                ChoiceChip(
                  label: Text(formatK(size)),
                  selected: size == window,
                  showCheckmark: false,
                  side: BorderSide(color: colors.outlineVariant),
                  selectedColor: colors.onSurface,
                  labelStyle: theme.textTheme.labelLarge?.copyWith(
                    color: size == window ? colors.surface : colors.onSurface,
                  ),
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    onWindowChanged?.call(size);
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}
