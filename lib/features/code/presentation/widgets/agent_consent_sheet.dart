import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/design_system/pocket_design_tokens.dart';
import '../../../../design_system/design_system.dart';
import '../../../../services/external_navigation_service.dart';
import '../../domain/code_models.dart';

/// Displays the one-time per-vendor consent sheet before enabling a cloud
/// coding agent in Code Mode. Consent is off by default for every vendor.
Future<bool> showAgentConsentSheet(
  BuildContext context, {
  required CodeEngineKind engine,
}) async {
  if (!engine.isCloud) return true;
  final result = await showGlassSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => _AgentConsentSheet(engine: engine),
  );
  return result == true;
}

class _AgentConsentSheet extends StatelessWidget {
  const _AgentConsentSheet({required this.engine});

  final CodeEngineKind engine;

  String get _vendorRecipient => switch (engine) {
        CodeEngineKind.agy => 'Google (Antigravity)',
        CodeEngineKind.pi => 'the model provider you configured in pi',
        CodeEngineKind.codex => 'OpenAI (Codex)',
        CodeEngineKind.claude => 'Anthropic (via your ANTHROPIC_API_KEY)',
        CodeEngineKind.local => 'this phone only',
      };

  String get _vendorPolicyUrl => switch (engine) {
        CodeEngineKind.agy => 'https://antigravity.google/terms',
        CodeEngineKind.pi => 'https://docs.pi.dev',
        CodeEngineKind.codex => 'https://chatgpt.com/#settings/DataControls',
        CodeEngineKind.claude =>
          'https://console.anthropic.com/settings/privacy',
        CodeEngineKind.local => '',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tokens.warning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: tokens.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: Icon(
                  LucideIcons.cloudUpload,
                  size: 20,
                  color: tokens.warning,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Enable ${engine.displayName}?',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Leaves this phone · Cloud coding agent',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tokens.warning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              GlassCloseCircleButton(
                size: 36,
                onTap: () => Navigator.pop(context, false),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your prompts, referenced project files, diffs, and command '
                  'outputs in ${engine.displayName} sessions will be sent '
                  'directly by the CLI to $_vendorRecipient.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurface,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Blorple itself collects zero telemetry and never reads or '
                  'stores this CLI\'s login tokens. However, third-party CLIs '
                  'and their vendor APIs may log requests or telemetry under '
                  'their own account and privacy settings.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'You can block all cloud agents at any time by turning on '
                  'Strict Offline Mode in Privacy & Network.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          if (_vendorPolicyUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  final uri = Uri.tryParse(_vendorPolicyUrl);
                  if (uri != null) {
                    ExternalNavigationService().openHttpUrl(
                      uri,
                      trigger: 'agent_consent_vendor_terms',
                    );
                  }
                },
                icon: const Icon(LucideIcons.externalLink, size: 15),
                label:
                    Text('Review ${engine.displayName} data & privacy terms'),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.pop(context, false);
                  },
                  style: OutlinedButton.styleFrom(
                    shape: const StadiumBorder(),
                    minimumSize: const Size(0, 44),
                  ),
                  child: const Text('Keep local only'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    Navigator.pop(context, true);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.onSurface,
                    foregroundColor: colors.surface,
                    shape: const StadiumBorder(),
                    minimumSize: const Size(0, 44),
                  ),
                  child: const Text('I understand'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
