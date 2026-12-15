import '../../../core/design_system/pocket_design_system.dart';
import '../../../design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers.dart';
import '../domain/error_entry.dart';

class ErrorLogScreen extends ConsumerStatefulWidget {
  const ErrorLogScreen({super.key});

  @override
  ConsumerState<ErrorLogScreen> createState() => _ErrorLogScreenState();
}

class _ErrorLogScreenState extends ConsumerState<ErrorLogScreen> {
  ErrorSeverity? _severityFilter;
  ErrorCategory? _categoryFilter;

  @override
  Widget build(BuildContext context) {
    final errorLog = ref.watch(errorLogServiceProvider);
    final listenable = errorLog.listenable;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'Error Log',
        actions: [
          AppIconButton(
            icon: AppIcons.iosShareRounded,
            tooltip: 'Export log',
            onPressed: _exportLog,
          ),
          AppIconButton(
            icon: AppIcons.deleteOutlineRounded,
            tooltip: 'Clear log',
            onPressed: _confirmClear,
          ),
        ],
      ),
      body: listenable == null
          ? const _ErrorLogList()
          : ValueListenableBuilder(
              valueListenable: listenable,
              builder: (context, _, __) => _ErrorLogList(
                severityFilter: _severityFilter,
                categoryFilter: _categoryFilter,
                onSeverityChanged: (value) {
                  setState(() => _severityFilter = value);
                },
                onCategoryChanged: (value) {
                  setState(() => _categoryFilter = value);
                },
              ),
            ),
    );
  }

  Future<void> _exportLog() async {
    final text = await ref.read(errorLogServiceProvider).exportLog();
    await SharePlus.instance.share(
      ShareParams(text: text, subject: 'Blorple Error Log'),
    );
  }

  Future<void> _confirmClear() async {
    HapticFeedback.lightImpact();
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => GlassDialog.alert(
        icon: AppIcon(
          AppIcons.deleteOutlineRounded,
          color: Theme.of(context).colorScheme.error,
        ),
        title: const Text('Clear Error Log?'),
        content: const Text('This removes all saved diagnostic entries.'),
        actions: [
          PocketActionButton(
            label: 'Cancel',
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(context, false),
          ),
          PocketActionButton(
            label: 'Clear',
            variant: PocketButtonVariant.danger,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(errorLogServiceProvider).clearEntries();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Error log cleared')));
    }
  }
}

class _ErrorLogList extends ConsumerWidget {
  final ErrorSeverity? severityFilter;
  final ErrorCategory? categoryFilter;
  final ValueChanged<ErrorSeverity?>? onSeverityChanged;
  final ValueChanged<ErrorCategory?>? onCategoryChanged;

  const _ErrorLogList({
    this.severityFilter,
    this.categoryFilter,
    this.onSeverityChanged,
    this.onCategoryChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return FutureBuilder<List<ErrorEntry>>(
      future: ref
          .read(errorLogServiceProvider)
          .getEntries(severity: severityFilter, category: categoryFilter),
      builder: (context, snapshot) {
        final entries = snapshot.data ?? [];
        final topInset = LiquidGlassDetachedAppBar.bodyInset(context);

        return ListView(
          padding: EdgeInsets.fromLTRB(16, topInset + 16, 16, 16),
          children: [
            Row(
              children: [
                Expanded(
                  child: PocketGlassSelectRow(
                    label: 'Severity',
                    value: severityFilter?.label ?? 'All Severities',
                    onTap: () => _showSeverityMenu(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PocketGlassSelectRow(
                    label: 'Category',
                    value: categoryFilter?.name ?? 'All Categories',
                    onTap: () => _showCategoryMenu(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (snapshot.connectionState == ConnectionState.waiting)
              const LinearProgressIndicator()
            else if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 96),
                child: Column(
                  children: [
                    AppIcon(
                      AppIcons.checkCircleOutlineRounded,
                      size: 56,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 16),
                    Text('No errors logged', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(
                      'Diagnostics will appear here if something needs attention.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              ...entries.map((entry) => _ErrorEntryTile(entry: entry)),
          ],
        );
      },
    );
  }

  Future<void> _showSeverityMenu(BuildContext context) async {
    const allSentinel = '__all__';
    final picked = await PocketGlassPickerSheet.show<String>(
      context: context,
      title: 'Severity',
      selectedValue: severityFilter?.name ?? allSentinel,
      items: [
        PocketPickerItem<String>(
          value: allSentinel,
          title: 'All',
          icon: AppIcons.filterList.material,
          iconTone: GlassIconTone.neutral,
        ),
        for (final value in ErrorSeverity.values)
          PocketPickerItem<String>(
            value: value.name,
            title: value.label,
            icon: AppIcons.errorOutlineRounded.material,
            iconTone: GlassIconTone.neutral,
          ),
      ],
    );
    if (picked == null) return;
    if (picked == allSentinel) {
      onSeverityChanged?.call(null);
    } else {
      ErrorSeverity? match;
      for (final v in ErrorSeverity.values) {
        if (v.name == picked) {
          match = v;
          break;
        }
      }
      onSeverityChanged?.call(match);
    }
  }

  Future<void> _showCategoryMenu(BuildContext context) async {
    const allSentinel = '__all__';
    final picked = await PocketGlassPickerSheet.show<String>(
      context: context,
      title: 'Category',
      selectedValue: categoryFilter?.name ?? allSentinel,
      items: [
        PocketPickerItem<String>(
          value: allSentinel,
          title: 'All',
          icon: AppIcons.filterList.material,
          iconTone: GlassIconTone.neutral,
        ),
        for (final value in ErrorCategory.values)
          PocketPickerItem<String>(
            value: value.name,
            title: value.name,
            icon: AppIcons.labelOutline.material,
            iconTone: GlassIconTone.neutral,
          ),
      ],
    );
    if (picked == null) return;
    if (picked == allSentinel) {
      onCategoryChanged?.call(null);
    } else {
      ErrorCategory? match;
      for (final v in ErrorCategory.values) {
        if (v.name == picked) {
          match = v;
          break;
        }
      }
      onCategoryChanged?.call(match);
    }
  }
}

class _ErrorEntryTile extends StatelessWidget {
  final ErrorEntry entry;

  const _ErrorEntryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _severityColor(theme.colorScheme, entry.severity);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassPanel(
        radius: 22,
        density: GlassDensity.regular,
        shadow: false,
        child: Material(
          type: MaterialType.transparency,
          child: ListTile(
            leading: Icon(_severityIcon(entry.severity), color: color),
            title: Text(
              entry.message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${entry.timestamp.toLocal()} - ${entry.category.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const AppIcon(AppIcons.chevronRightRounded),
            onTap: () => _showDetails(context),
          ),
        ),
      ),
    );
  }

  void _showDetails(BuildContext context) {
    final theme = Theme.of(context);
    showGlassDialog(
      context: context,
      builder: (context) => GlassDialog.alert(
        icon: Icon(
          _severityIcon(entry.severity),
          color: _severityColor(theme.colorScheme, entry.severity),
        ),
        title: Text(entry.message),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _DetailRow(label: 'Severity', value: entry.severity.label),
              _DetailRow(label: 'Category', value: entry.category.name),
              _DetailRow(
                label: 'Time',
                value: entry.timestamp.toLocal().toString(),
              ),
              if (entry.details?.isNotEmpty ?? false)
                _DetailRow(label: 'Details', value: entry.details!),
              if (entry.suggestedFix?.isNotEmpty ?? false)
                _DetailRow(label: 'Suggested Fix', value: entry.suggestedFix!),
              if (entry.stackTrace?.isNotEmpty ?? false)
                _DetailRow(label: 'Stack Trace', value: entry.stackTrace!),
            ],
          ),
        ),
        actions: [
          PocketActionButton(
            label: 'Close',
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Color _severityColor(ColorScheme colorScheme, ErrorSeverity severity) {
    return switch (severity) {
      ErrorSeverity.info => colorScheme.onSurfaceVariant,
      ErrorSeverity.warning => colorScheme.tertiary,
      ErrorSeverity.error => colorScheme.error,
      ErrorSeverity.critical => colorScheme.error,
    };
  }

  IconData _severityIcon(ErrorSeverity severity) {
    return switch (severity) {
      ErrorSeverity.info => Icons.info_outline_rounded,
      ErrorSeverity.warning => Icons.warning_amber_rounded,
      ErrorSeverity.error => Icons.error_outline_rounded,
      ErrorSeverity.critical => Icons.report_gmailerrorred_rounded,
    };
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          SelectableText(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
