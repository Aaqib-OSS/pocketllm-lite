import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../design_system/design_system.dart';
import '../../domain/code_models.dart';

/// Glass sheet listing an agent model's reasoning levels; returns the pick.
/// Shared by the Code and Chat composers.
Future<String?> showReasoningLevelSheet(
  BuildContext context, {
  required List<String> levels,
  required String current,
}) {
  HapticFeedback.selectionClick();
  return showGlassSheet<String>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final colors = theme.colorScheme;
      final isDark = theme.brightness == Brightness.dark;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 0, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Reasoning',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  GlassCloseCircleButton(
                    tooltip: 'Close',
                    size: 38,
                    onTap: () => Navigator.pop(sheetCtx),
                  ),
                ],
              ),
            ),
            for (final level in levels) ...[
              Material(
                color: level == current
                    ? (isDark
                        ? colors.onSurface.withValues(alpha: 0.13)
                        : colors.surfaceBright.withValues(alpha: 0.92))
                    : colors.surfaceBright
                        .withValues(alpha: isDark ? 0.06 : 0.36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: level == current
                        ? colors.onSurface
                            .withValues(alpha: isDark ? 0.32 : 0.16)
                        : colors.outlineVariant.withValues(alpha: 0.28),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.pop(sheetCtx, level),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.brain,
                          size: 18,
                          color: colors.onSurface,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            formatReasoningLevel(level),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (level == current)
                          Icon(
                            Icons.check_rounded,
                            size: 20,
                            color: colors.onSurface,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (level != levels.last) const SizedBox(height: 8),
            ],
          ],
        ),
      );
    },
  );
}
