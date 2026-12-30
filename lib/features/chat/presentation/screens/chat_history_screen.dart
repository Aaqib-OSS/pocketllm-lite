import 'dart:async';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import '../../../../core/providers.dart';
import '../../domain/models/chat_session.dart';
import '../providers/chat_provider.dart';
import '../../../settings/presentation/widgets/export_dialog.dart';
import '../dialogs/tag_editor_dialog.dart';
import '../dialogs/temporary_chat_dialog.dart';
import 'archived_chats_screen.dart';

class ChatHistoryScreen extends ConsumerStatefulWidget {
  const ChatHistoryScreen({super.key});

  @override
  ConsumerState<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends ConsumerState<ChatHistoryScreen> {
  bool _isSelectionMode = false;
  final Set<String> _selectedIds = {};

  // Search & Filter State
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  // Cache the RegExp to prevent recompilation on every list item build
  RegExp? _cachedSearchRegex;
  Timer? _typing;

  /// The text shown for each hit of the current search.
  final Map<ChatSession, String?> _snippets = Map.identity();

  String? _selectedModelFilter;
  DateTime? _selectedDateFilter;
  String? _selectedTagFilter;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    // Only update state if the query actually changed
    _typing?.cancel();
    final newQuery = _searchController.text;
    if (newQuery == _searchQuery) return;
    // The search starts when the typing pauses; clearing it does not wait.
    if (newQuery.isEmpty) return _search(newQuery);
    _typing = Timer(
      const Duration(milliseconds: 150),
      () => _search(newQuery),
    );
  }

  void _search(String newQuery) {
    setState(() {
      _snippets.clear();
      _searchQuery = newQuery;
      // Update cached RegExp
      if (_searchQuery.isNotEmpty) {
        _cachedSearchRegex = RegExp(
          RegExp.escape(_searchQuery),
          caseSensitive: false,
        );
      } else {
        _cachedSearchRegex = null;
      }
    });
  }

  @override
  void dispose() {
    _typing?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  String? _getMatchingSnippet(
    ChatSession session,
    RegExp? queryRegex,
    String query,
  ) {
    if (query.isEmpty || queryRegex == null) return null;

    // Search in messages using cached regex
    for (final message in session.messages) {
      final content = message.content;
      final match = queryRegex.firstMatch(content);
      if (match != null) {
        final index = match.start;
        // Found match. Extract snippet.
        int start = (index - 20).clamp(0, content.length);
        int end = (index + query.length + 50).clamp(0, content.length);
        String snippet = content.substring(start, end);
        if (start > 0) snippet = '...$snippet';
        if (end < content.length) snippet = '$snippet...';
        return snippet.replaceAll('\n', ' ');
      }
    }
    return null;
  }

  Widget _buildHighlightedText(
    String text,
    String query,
    TextStyle style,
    Color highlightColor,
  ) {
    // Basic optimization: if query not in text, return plain text
    // (Though snippet logic ensures it usually is)
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();

    final children = <TextSpan>[];
    int start = 0;
    int index = lowerText.indexOf(lowerQuery, start);

    if (index == -1) {
      return Text(
        text,
        style: style,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    while (index != -1) {
      if (index > start) {
        children.add(TextSpan(text: text.substring(start, index)));
      }
      children.add(
        TextSpan(
          text: text.substring(index, index + query.length),
          style: style.copyWith(
            fontWeight: FontWeight.bold,
            color: highlightColor,
          ),
        ),
      );
      start = index + query.length;
      index = lowerText.indexOf(lowerQuery, start);
    }

    if (start < text.length) {
      children.add(TextSpan(text: text.substring(start)));
    }

    return RichText(
      text: TextSpan(style: style, children: children),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildSubtitle(
    ChatSession session,
    String query,
    RegExp? queryRegex,
    BuildContext context,
  ) {
    final theme = Theme.of(context);
    final defaultStyle = TextStyle(
      fontSize: 12,
      color: theme.colorScheme.onSurfaceVariant,
    );

    if (query.isEmpty || queryRegex == null) {
      // Show date and last message preview
      DateTime dateToShow = session.createdAt;
      String preview = '';

      if (session.messages.isNotEmpty) {
        final lastMsg = session.messages.last;
        dateToShow = lastMsg.timestamp;
        preview = lastMsg.content.replaceAll('\n', ' ').trim();
        if (preview.length > 60) {
          preview = '${preview.substring(0, 60)}...';
        }
      }

      final dateStr = _formatDate(dateToShow);
      final text = preview.isNotEmpty ? '$dateStr  •  $preview' : dateStr;

      return Text(
        text,
        style: defaultStyle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    final snippet = _snippets.putIfAbsent(
      session,
      () => _getMatchingSnippet(session, queryRegex, query),
    );
    if (snippet == null) {
      // Matched in title
      return Text(_formatDate(session.createdAt), style: defaultStyle);
    }

    // Matched in content - highlight
    return _buildHighlightedText(
      snippet,
      query,
      defaultStyle,
      theme.colorScheme.onSurface,
    );
  }

  Future<void> _handleViewArchived() async {
    HapticFeedback.lightImpact();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const ArchivedChatsScreen()),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final storage = ref.watch(storageServiceProvider);
    final theme = Theme.of(context);
    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: _isSearching
          ? LiquidGlassDetachedAppBar(
              expandTitle: true,
              titleWidget: TextField(
                controller: _searchController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: AppLocalizations.of(context).historySearchHint,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  hintStyle: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
              leading: AppIconButton(
                icon: AppIcons.arrowBack,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                size: 19,
                onPressed: () {
                  setState(() {
                    _isSearching = false;
                    _searchController.clear();
                    // Listener will handle query update
                  });
                },
              ),
              actions: [
                if (_searchQuery.isNotEmpty)
                  AppIconButton(
                    icon: AppIcons.clear,
                    tooltip: 'Clear search',
                    size: 19,
                    onPressed: () {
                      _searchController.clear();
                    },
                  ),
              ],
            )
          : LiquidGlassDetachedAppBar(
              title: _isSelectionMode
                  ? AppLocalizations.of(context)
                      .historySelectedCount(_selectedIds.length)
                  : AppLocalizations.of(context).historyTitle,
              leading: _isSelectionMode
                  ? AppIconButton(
                      icon: AppIcons.close,
                      tooltip:
                          AppLocalizations.of(context).historyCancelSelection,
                      size: 19,
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        setState(() {
                          _isSelectionMode = false;
                          _selectedIds.clear();
                        });
                      },
                    )
                  : null,
              showBack: !_isSelectionMode,
              actions: [
                if (_isSelectionMode) ...[
                  AppIconButton(
                    icon: AppIcons.label,
                    tooltip: AppLocalizations.of(context).historyTagSelected,
                    size: 19,
                    onPressed: _selectedIds.isEmpty ? null : _showBulkTagDialog,
                  ),
                  AppIconButton(
                    icon: AppIcons.archiveOutlined,
                    tooltip:
                        AppLocalizations.of(context).historyArchiveSelected,
                    size: 19,
                    onPressed:
                        _selectedIds.isEmpty ? null : _archiveSelectedChats,
                  ),
                  AppIconButton(
                    icon: AppIcons.download,
                    tooltip: AppLocalizations.of(context).historyExportSelected,
                    size: 19,
                    onPressed: _selectedIds.isEmpty ? null : _exportSelected,
                  ),
                  AppIconButton(
                    icon: AppIcons.deleteOutline,
                    color: theme.colorScheme.error,
                    tooltip: AppLocalizations.of(context).historyDeleteSelected,
                    size: 19,
                    onPressed: _selectedIds.isEmpty ? null : _deleteSelected,
                  ),
                ] else ...[
                  AppIconButton(
                    icon: AppIcons.search,
                    tooltip: AppLocalizations.of(context).historySearchChats,
                    size: 19,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _isSearching = true;
                      });
                    },
                  ),
                  AppIconButton(
                    icon: AppIcons.filterList,
                    color: (_selectedModelFilter != null ||
                            _selectedDateFilter != null ||
                            _selectedTagFilter != null)
                        ? theme.colorScheme.onSurface
                        : theme.colorScheme.onSurfaceVariant,
                    tooltip: AppLocalizations.of(context).historyFilterChats,
                    size: 19,
                    onPressed: () => _showFilterDialog(storage),
                  ),
                  AppIconButton(
                    icon: AppIcons.archiveOutlined,
                    tooltip: AppLocalizations.of(context).historyArchivedChats,
                    size: 19,
                    onPressed: _handleViewArchived,
                  ),
                  AppIconButton(
                    icon: AppIcons.checklist,
                    tooltip: AppLocalizations.of(context).historyManageChats,
                    size: 19,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _isSelectionMode = true;
                      });
                    },
                  ),
                ],
              ],
            ),
      body: Padding(
        padding: EdgeInsets.only(top: topInset),
        child: Column(
          children: [
            if (_isSelectionMode)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: theme.colorScheme.surfaceContainer,
                child: Row(
                  children: [
                    PocketActionButton(
                      label: _selectedIds.isNotEmpty
                          ? AppLocalizations.of(context).historyDeselectAll
                          : AppLocalizations.of(context).historySelectAll,
                      icon: _selectedIds.isNotEmpty
                          ? Icons.deselect
                          : Icons.select_all,
                      variant: PocketButtonVariant.secondary,
                      height: 36,
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        final box = storage.chatBoxListenable.value;
                        setState(() {
                          if (_selectedIds.length == box.length) {
                            _selectedIds.clear();
                          } else {
                            _selectedIds.addAll(box.keys.cast<String>());
                          }
                        });
                      },
                    ),
                  ],
                ),
              ),
            if (_selectedModelFilter != null ||
                _selectedDateFilter != null ||
                _selectedTagFilter != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (_selectedModelFilter != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _buildActiveFilterPill(
                            theme,
                            AppLocalizations.of(context)
                                .historyModelFilter(_selectedModelFilter!),
                            () => setState(() => _selectedModelFilter = null),
                          ),
                        ),
                      if (_selectedTagFilter != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _buildActiveFilterPill(
                            theme,
                            AppLocalizations.of(context)
                                .historyTagFilter(_selectedTagFilter!),
                            () => setState(() => _selectedTagFilter = null),
                          ),
                        ),
                      if (_selectedDateFilter != null)
                        _buildActiveFilterPill(
                          theme,
                          AppLocalizations.of(context).historyAfterFilter(
                            _formatDate(_selectedDateFilter!).split(' ')[0],
                          ),
                          () => setState(() => _selectedDateFilter = null),
                        ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: ValueListenableBuilder<Box<ChatSession>>(
                valueListenable: storage.chatBoxListenable,
                builder: (context, box, _) {
                  final sessions = storage.searchSessions(
                    query: _searchQuery,
                    model: _selectedModelFilter,
                    fromDate: _selectedDateFilter,
                    tag: _selectedTagFilter,
                  );

                  if (sessions.isEmpty) {
                    if (_searchQuery.isNotEmpty ||
                        _selectedModelFilter != null ||
                        _selectedDateFilter != null ||
                        _selectedTagFilter != null) {
                      return _EmptyHistoryState(
                        icon: Icons.search_off,
                        title:
                            AppLocalizations.of(context).historyNoResultsTitle,
                      );
                    }

                    return _EmptyHistoryState(
                      icon: Icons.chat_bubble_outline,
                      title: AppLocalizations.of(context).historyNoChatTitle,
                      action: PocketActionButton(
                        onPressed: _handleNewChat,
                        icon: Icons.add,
                        label: AppLocalizations.of(context).historyStartNewChat,
                      ),
                    );
                  }

                  // Split into Pinned and Recent if not searching
                  List<ChatSession> pinnedSessions = [];
                  List<ChatSession> recentSessions = [];

                  final isFiltering = _searchQuery.isNotEmpty ||
                      _selectedModelFilter != null ||
                      _selectedDateFilter != null ||
                      _selectedTagFilter != null;

                  if (!isFiltering) {
                    for (var session in sessions) {
                      if (storage.isArchived(session.id)) {
                        continue; // Skip archived chats in main history
                      }
                      if (storage.isPinned(session.id)) {
                        pinnedSessions.add(session);
                      } else {
                        recentSessions.add(session);
                      }
                    }
                    // Sort recent sessions by date just in case
                    // (Assuming sessions are already sorted by date from storageService)
                  } else {
                    // If filtering, still exclude archived?
                    // Usually search searches everything, but Archive is meant to be hidden.
                    // Let's hide archived unless explicitly searching in Archive screen.
                    // Or should search find archived items?
                    // Standard behavior: Archive hides from main list. Search might find them.
                    // For now, let's exclude them to keep "Archive" meaning "Hidden".
                    // OR include them but mark as archived?
                    // Let's exclude for consistency.
                    recentSessions = sessions
                        .where((s) => !storage.isArchived(s.id))
                        .toList();
                  }

                  if (!isFiltering &&
                      pinnedSessions.isEmpty &&
                      recentSessions.isEmpty) {
                    return _EmptyHistoryState(
                      icon: Icons.inventory_2_outlined,
                      title: AppLocalizations.of(context).historyNoActiveTitle,
                      action: PocketActionButton(
                        onPressed: _handleViewArchived,
                        icon: Icons.archive_outlined,
                        variant: PocketButtonVariant.secondary,
                        label: AppLocalizations.of(context).historyViewArchived,
                      ),
                    );
                  }

                  // Optimization: Use CustomScrollView with Slivers to lazily build list items.
                  // This prevents constructing all list tiles at once for large histories.
                  return ScrollFade(
                      child: CustomScrollView(
                    slivers: [
                      const SliverPadding(padding: EdgeInsets.only(top: 8)),
                      if (!isFiltering && pinnedSessions.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                            child: Text(
                              AppLocalizations.of(context).historyPinned,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onSurfaceVariant,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                        SliverList(
                          delegate:
                              SliverChildBuilderDelegate((context, index) {
                            return _buildChatListTile(
                              session: pinnedSessions[index],
                              storage: storage,
                              theme: theme,
                              isPinned: true,
                            );
                          }, childCount: pinnedSessions.length),
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                            child: Text(
                              AppLocalizations.of(context).historyRecent,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onSurfaceVariant,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                      SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final session = recentSessions[index];
                          return _buildChatListTile(
                            session: session,
                            storage: storage,
                            theme: theme,
                            isPinned:
                                !isFiltering && storage.isPinned(session.id),
                          );
                        }, childCount: recentSessions.length),
                      ),
                      const SliverPadding(padding: EdgeInsets.only(bottom: 8)),
                    ],
                  ));
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _isSelectionMode
          ? null
          : ValueListenableBuilder<Box<ChatSession>>(
              valueListenable: storage.chatBoxListenable,
              builder: (context, box, _) {
                final sessions = storage
                    .searchSessions(
                      query: _searchQuery,
                      model: _selectedModelFilter,
                      fromDate: _selectedDateFilter,
                      tag: _selectedTagFilter,
                    )
                    .where((s) => !storage.isArchived(s.id));

                if (sessions.isEmpty) {
                  return const SizedBox.shrink();
                }

                return PocketActionButton(
                  onPressed: _handleNewChat,
                  label: AppLocalizations.of(context).historyNewChat,
                  icon: Icons.add,
                  height: 48,
                );
              },
            ),
    );
  }

  Widget _buildActiveFilterPill(
    ThemeData theme,
    String label,
    VoidCallback onDeleted,
  ) {
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
          AppIconButton(
            icon: AppIcons.closeRounded,
            tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
            size: 16,
            color: colors.onSurfaceVariant,
            onPressed: onDeleted,
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  void _showFilterDialog(dynamic storage) {
    const allSentinel = '__all__';
    showGlassDialog(
      context: context,
      builder: (context) {
        // Temp state for dialog
        String? tempModel = _selectedModelFilter;
        DateTime? tempDate = _selectedDateFilter;
        String? tempTag = _selectedTagFilter;
        final models =
            List<String>.from(storage.getAvailableModels() as Iterable);
        final tags = List<String>.from(storage.getAllTags() as Iterable);

        return StatefulBuilder(
          builder: (context, setState) {
            final l10n = AppLocalizations.of(context);
            final selectedDateRange = tempDate == null
                ? 0
                : (tempDate!.difference(DateTime.now()).inDays.abs() < 8
                    ? 7
                    : 30);

            return GlassDialog.alert(
              title: Text(l10n.historyFilterTitle),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.historyDateRange,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  PocketGlassSegmentedControl<int>(
                    height: 40,
                    selected: selectedDateRange,
                    options: [
                      PocketSegmentOption(
                        value: 0,
                        label: l10n.historyAnytime,
                      ),
                      PocketSegmentOption(
                        value: 7,
                        label: l10n.historyLast7Days,
                      ),
                      PocketSegmentOption(
                        value: 30,
                        label: l10n.historyLast30Days,
                      ),
                    ],
                    onChanged: (days) {
                      setState(() {
                        tempDate = days == 0
                            ? null
                            : DateTime.now().subtract(Duration(days: days));
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  PocketGlassSelectRow(
                    label: l10n.historyModelLabel,
                    value: tempModel ?? l10n.historyAllModels,
                    onTap: () async {
                      final picked = await PocketGlassPickerSheet.show<String>(
                        context: context,
                        title: l10n.historyModelLabel,
                        selectedValue: tempModel ?? allSentinel,
                        items: [
                          PocketPickerItem<String>(
                            value: allSentinel,
                            title: l10n.historyAllModels,
                            icon: Icons.layers_outlined,
                          ),
                          ...models.map(
                            (m) => PocketPickerItem<String>(
                              value: m,
                              title: m,
                              icon: Icons.memory_rounded,
                            ),
                          ),
                        ],
                      );
                      if (picked != null) {
                        setState(
                          () =>
                              tempModel = picked == allSentinel ? null : picked,
                        );
                      }
                    },
                  ),
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    PocketGlassSelectRow(
                      label: l10n.historyTagLabel,
                      value: tempTag ?? l10n.historyAllTags,
                      onTap: () async {
                        final picked =
                            await PocketGlassPickerSheet.show<String>(
                          context: context,
                          title: l10n.historyTagLabel,
                          selectedValue: tempTag ?? allSentinel,
                          items: [
                            PocketPickerItem<String>(
                              value: allSentinel,
                              title: l10n.historyAllTags,
                              icon: Icons.label_outline,
                            ),
                            ...tags.map(
                              (t) => PocketPickerItem<String>(
                                value: t,
                                title: t,
                                icon: Icons.label_outline,
                              ),
                            ),
                          ],
                        );
                        if (picked != null) {
                          setState(
                            () =>
                                tempTag = picked == allSentinel ? null : picked,
                          );
                        }
                      },
                    ),
                  ],
                ],
              ),
              actions: [
                PocketActionButton(
                  label: l10n.cancel,
                  variant: PocketButtonVariant.secondary,
                  onPressed: () => Navigator.pop(context),
                ),
                PocketActionButton(
                  label: l10n.historyApply,
                  onPressed: () {
                    this.setState(() {
                      _selectedModelFilter = tempModel;
                      _selectedDateFilter = tempDate;
                      _selectedTagFilter = tempTag;
                    });
                    Navigator.pop(context);
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _loadSession(ChatSession session) async {
    if (!await confirmLeaveTemporaryChat(context, ref)) return;
    if (!mounted) return;
    ref.read(chatProvider.notifier).loadSession(session);
    Navigator.pop(context);
  }

  void _showSessionOptions(ChatSession session) {
    final storage = ref.read(storageServiceProvider);
    final isPinned = storage.isPinned(session.id);
    final theme = Theme.of(context);

    showGlassSheet(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context).historyChatOptions,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(
                isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              ),
              title: Text(
                isPinned
                    ? AppLocalizations.of(context).historyUnpinChat
                    : AppLocalizations.of(context).historyPinChat,
              ),
              onTap: () async {
                Navigator.pop(sheetContext);
                await storage.togglePin(session.id);
                // Force rebuild to show changes
                if (!mounted) return;
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isPinned
                          ? AppLocalizations.of(context).historyChatUnpinned
                          : AppLocalizations.of(context).historyChatPinned,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const AppIcon(AppIcons.archiveOutlined),
              title: Text(AppLocalizations.of(context).historyArchiveChat),
              onTap: () async {
                Navigator.pop(context);
                await storage.toggleArchive(session.id);
                if (!mounted) return;
                setState(() {});
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(
                  content:
                      Text(AppLocalizations.of(context).historyChatArchived),
                ));
              },
            ),
            ListTile(
              leading: const AppIcon(AppIcons.labelOutline),
              title: Text(AppLocalizations.of(context).historyManageTags),
              onTap: () {
                Navigator.pop(sheetContext);
                showGlassDialog(
                  context: context,
                  builder: (context) =>
                      TagEditorDialog(chatId: session.id, storage: storage),
                ).then((_) {
                  if (mounted) setState(() {});
                });
              },
            ),
            ListTile(
              leading: const AppIcon(AppIcons.edit),
              title: Text(AppLocalizations.of(context).historyRenameChat),
              onTap: () {
                Navigator.pop(sheetContext);
                _showRenameDialog(session);
              },
            ),
            ListTile(
              leading: AppIcon(AppIcons.delete, color: theme.colorScheme.error),
              title: Text(
                AppLocalizations.of(context).historyDeleteChat,
                style: TextStyle(color: theme.colorScheme.error),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _deleteSession(session.id);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatListTile({
    required ChatSession session,
    required dynamic storage,
    required ThemeData theme,
    required bool isPinned,
  }) {
    final isSelected = _selectedIds.contains(session.id);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: _isSelectionMode
          ? Checkbox(
              value: isSelected,
              onChanged: (val) {
                HapticFeedback.selectionClick();
                setState(() {
                  if (val == true) {
                    _selectedIds.add(session.id);
                  } else {
                    _selectedIds.remove(session.id);
                  }
                });
              },
            )
          : LiquidGlassIconBadge(
              icon:
                  isPinned ? Icons.push_pin_rounded : Icons.chat_bubble_outline,
              tone: GlassIconTone.neutral,
              size: 40,
            ),
      title: Text(
        session.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSubtitle(session, _searchQuery, _cachedSearchRegex, context),
          Builder(
            builder: (context) {
              final tags = storage.getTagsForChat(session.id);
              if (tags.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  spacing: 4,
                  children: tags
                      .map(
                        (tag) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            tag,
                            style: TextStyle(
                              fontSize: 10,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              );
            },
          ),
        ],
      ),
      trailing: !_isSelectionMode
          ? AppIconButton(
              icon: AppIcons.chevronRight,
              tooltip: AppLocalizations.of(context).historyOpenChat,
              onPressed: () => _loadSession(session),
            )
          : null,
      onTap: () {
        if (_isSelectionMode) {
          HapticFeedback.selectionClick();
          setState(() {
            if (isSelected) {
              _selectedIds.remove(session.id);
            } else {
              _selectedIds.add(session.id);
            }
          });
        } else {
          HapticFeedback.lightImpact();
          _loadSession(session);
        }
      },
      onLongPress: _isSelectionMode
          ? null
          : () {
              HapticFeedback.mediumImpact();
              _showSessionOptions(session);
            },
    );
  }

  void _showRenameDialog(ChatSession session) {
    final controller = TextEditingController(text: session.title);
    showGlassDialog(
      context: context,
      builder: (context) => GlassDialog.alert(
        title: Text(AppLocalizations.of(context).historyRenameChat),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context).historyChatTitleLabel,
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          PocketActionButton(
            label: AppLocalizations.of(context).cancel,
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(context),
          ),
          PocketActionButton(
            label: AppLocalizations.of(context).historySave,
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                final storage = ref.read(storageServiceProvider);
                final updated = session.copyWith(title: controller.text.trim());
                storage.saveChatSession(updated);
                HapticFeedback.mediumImpact();
              }
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _deleteSession(String id) async {
    final confirm = await showGlassDialog<bool>(
      context: context,
      builder: (context) => GlassDialog.alert(
        title: Text(AppLocalizations.of(context).historyDeleteChatTitle),
        content: Text(AppLocalizations.of(context).historyDeleteChatBody),
        actions: [
          PocketActionButton(
            label: AppLocalizations.of(context).cancel,
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(context, false),
          ),
          PocketActionButton(
            label: AppLocalizations.of(context).historyDelete,
            variant: PocketButtonVariant.danger,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final storage = ref.read(storageServiceProvider);
      await storage.deleteChatSession(id);
      if (mounted) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(
          content: Text(AppLocalizations.of(context).historyChatDeleted),
        ));
      }
    }
  }

  Future<void> _exportSelected() async {
    if (_selectedIds.isEmpty) return;

    await showGlassDialog(
      context: context,
      builder: (context) => ExportDialog(selectedChatIds: _selectedIds),
    );
  }

  Future<void> _handleNewChat() async {
    HapticFeedback.mediumImpact();
    if (!await confirmLeaveTemporaryChat(context, ref)) return;
    if (!mounted) return;
    ref.read(chatProvider.notifier).newChat();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty) return;

    final confirm = await showGlassDialog<bool>(
      context: context,
      builder: (context) => GlassDialog.alert(
        title: Text(AppLocalizations.of(context).historyDeleteSelectedTitle),
        content: Text(
          AppLocalizations.of(context)
              .historyDeleteSelectedBody(_selectedIds.length),
        ),
        actions: [
          PocketActionButton(
            label: AppLocalizations.of(context).cancel,
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(context, false),
          ),
          PocketActionButton(
            label: AppLocalizations.of(context).historyDeleteAll,
            variant: PocketButtonVariant.danger,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final storage = ref.read(storageServiceProvider);
      for (final id in _selectedIds) {
        await storage.deleteChatSession(id);
      }
      if (mounted) {
        setState(() {
          _selectedIds.clear();
          _isSelectionMode = false;
        });
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).historyChatsDeleted),
          ),
        );
      }
    }
  }

  Future<void> _archiveSelectedChats() async {
    if (_selectedIds.isEmpty) return;
    final storage = ref.read(storageServiceProvider);
    await storage.setArchiveStatusForChats(_selectedIds, true);
    if (!mounted) return;
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(
      content: Text(AppLocalizations.of(context).historySelectedChatsArchived),
    ));
  }

  Future<void> _showBulkTagDialog() async {
    if (_selectedIds.isEmpty) return;
    final storage = ref.read(storageServiceProvider);
    final tags = storage.getAllTags().toList()..sort();
    final controller = TextEditingController();

    final action = await showGlassDialog<String>(
      context: context,
      builder: (context) => GlassDialog.alert(
        title: Text(AppLocalizations.of(context).historyTagSelectedTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context).historyTagNameLabel,
                border: OutlineInputBorder(),
              ),
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  AppLocalizations.of(context).historySuggestions,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: tags
                    .map(
                      (tag) => PocketActionButton(
                        label: tag,
                        variant: PocketButtonVariant.secondary,
                        height: 32,
                        onPressed: () => controller.text = tag,
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
        actions: [
          PocketActionButton(
            label: AppLocalizations.of(context).cancel,
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(context),
          ),
          PocketActionButton(
            label: AppLocalizations.of(context).historyRemoveTag,
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(context, 'remove'),
          ),
          PocketActionButton(
            label: AppLocalizations.of(context).historyAddTag,
            onPressed: () => Navigator.pop(context, 'add'),
          ),
        ],
      ),
    );

    final tagValue = controller.text.trim();
    if (action == null || tagValue.isEmpty) return;

    if (action == 'add') {
      await storage.addTagToChats(_selectedIds, tagValue);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).historyTagAdded(tagValue),
          ),
        ),
      );
    } else if (action == 'remove') {
      await storage.removeTagFromChats(_selectedIds, tagValue);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).historyTagRemoved(tagValue),
          ),
        ),
      );
    }
  }
}

class _EmptyHistoryState extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? action;

  const _EmptyHistoryState({
    required this.icon,
    required this.title,
    this.action,
  });

  List<Widget> _buildChildren(ThemeData theme) {
    final List<Widget> children = [
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 48, color: theme.colorScheme.onSurface),
      ),
      const SizedBox(height: 24),
      Text(
        title,
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.onSurface,
        ),
        textAlign: TextAlign.center,
      ),
    ];

    if (action != null) {
      children.add(const SizedBox(height: 32));
      children.add(action!);
    }

    return children;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: _buildChildren(theme),
        ),
      ),
    );
  }
}
