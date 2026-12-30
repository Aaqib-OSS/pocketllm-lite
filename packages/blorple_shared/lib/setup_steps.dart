import 'package:flutter/material.dart';

import 'app_icon.dart';
import 'app_icons.dart';
import 'glass.dart';
import 'pocket_design_tokens.dart';

/// The steps of a setup: done ones get a tick, and the first one that is not
/// done yet says what to do.
class SetupSteps extends StatelessWidget {
  const SetupSteps({super.key, required this.steps, required this.help});

  final List<({String title, bool done})> steps;

  /// What to do in the current step.
  final String help;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final current = steps.indexWhere((step) => !step.done);
    return GlassPanel(
      radius: 22,
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (final (index, step) in steps.indexed)
              Padding(
                padding: EdgeInsets.only(top: index == 0 ? 0 : 16),
                child: MergeSemantics(
                  child: Semantics(
                    checked: step.done,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.onSurface.withValues(alpha: 0.07),
                          ),
                          child: step.done
                              ? AppIcon(
                                  AppIcons.check,
                                  size: 20,
                                  color: PocketDesignTokens.of(context).success,
                                )
                              : Text(
                                  '${index + 1}',
                                  textScaler: TextScaler.noScaling,
                                  style: text.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  step.title,
                                  style: text.bodyLarge?.copyWith(
                                    fontWeight: index == current
                                        ? FontWeight.w700
                                        : null,
                                    color: index == current
                                        ? null
                                        : colors.onSurfaceVariant,
                                  ),
                                ),
                                if (index == current)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(help, style: text.bodyMedium),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
