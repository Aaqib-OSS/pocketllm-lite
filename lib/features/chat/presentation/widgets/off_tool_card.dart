import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/tool_permission_store.dart';
import '../providers/chat_provider.dart';

/// Shown when the last request needed a tool this chat has switched off, so the
/// person can turn it on instead of reading an answer that could not use it.
class OffToolCard extends ConsumerWidget {
  const OffToolCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(chatProvider.select((s) => s.offToolId));
    final busy = ref.watch(chatProvider.select((s) => s.isGenerating));
    final entry = id == null ? null : ToolCatalog.byId[id];
    if (entry == null || busy) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final chat = ref.read(chatProvider.notifier);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: GlassPanel(
          radius: 22,
          density: GlassDensity.regular,
          shadow: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${entry.title} is off',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PocketActionButton(
                  label: 'Turn on',
                  height: 36,
                  onPressed: chat.turnOnOffTool,
                ),
                AppIconButton(
                  icon: AppIcons.closeRounded,
                  tooltip: AppLocalizations.of(context).cancel,
                  size: 18,
                  color: colors.onSurfaceVariant,
                  onPressed: chat.dismissOffTool,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
