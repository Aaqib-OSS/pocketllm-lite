import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/build_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/design_system/pocket_design_tokens.dart';
import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/network_audit_log.dart';
import '../../../../services/network_policy_service.dart';
import '../../../chat/presentation/providers/models_provider.dart';
import '../../../code/providers/code_providers.dart';

class PrivacyNetworkScreen extends ConsumerStatefulWidget {
  const PrivacyNetworkScreen({super.key});

  @override
  ConsumerState<PrivacyNetworkScreen> createState() =>
      _PrivacyNetworkScreenState();
}

class _PrivacyNetworkScreenState extends ConsumerState<PrivacyNetworkScreen> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final storage = ref.watch(storageServiceProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);
    final networkService = NetworkPolicyService();
    final toggleStyle = LiquidGlassToggleStyle.compact.copyWith(
      activeColor: colors.onSurface,
      thumbColor: colors.surface,
      glyphOnColor: colors.surface,
    );

    final strictOfflineVal = storage.getSetting(
      AppConstants.strictOfflineModeKey,
      defaultValue: false,
    );
    final strictOffline = strictOfflineVal is bool ? strictOfflineVal : false;

    final autoUpdateVal = storage.getSetting(
      AppConstants.autoUpdateCheckKey,
      defaultValue: true,
    );
    final autoUpdate = autoUpdateVal is bool ? autoUpdateVal : true;

    final onlineModelsVal = storage.getSetting(
      AppConstants.onlineModelBrowsingKey,
      defaultValue: true,
    );
    final onlineModels = onlineModelsVal is bool ? onlineModelsVal : true;

    final tavilyEnabledVal = storage.getSetting(
      AppConstants.tavilySearchEnabledKey,
      defaultValue: true,
    );
    final tavilyEnabled = tavilyEnabledVal is bool ? tavilyEnabledVal : true;

    final githubSkillsVal = storage.getSetting(
      AppConstants.githubSkillsEnabledKey,
      defaultValue: true,
    );
    final githubSkillsEnabled =
        githubSkillsVal is bool ? githubSkillsVal : true;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: l10n.settingsPrivacyTitle,
        onBack: () => Navigator.pop(context),
      ),
      body: AppBarFade(
          child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          LiquidGlassDetachedAppBar.bodyInset(context) + 12,
          16,
          32,
        ),
        children: [
          // ── Status Banner ──
          GlassPanel(
            radius: 26,
            density: GlassDensity.regular,
            shadow: true,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    strictOffline
                        ? LucideIcons.shieldCheck
                        : LucideIcons.shield,
                    size: 26,
                    color: strictOffline ? tokens.success : colors.onSurface,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      strictOffline
                          ? l10n.settingsPrivacyStrictOfflineActive
                          : l10n.settingsPrivacyLocalFirstActive,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // ── Strict Offline Mode ──
          GlassPanel(
            radius: 26,
            density: GlassDensity.regular,
            shadow: true,
            child: Material(
              type: MaterialType.transparency,
              child: LiquidGlassToggleListTile(
                style: toggleStyle,
                secondary: AppIcon(
                  AppIcons.cloudOffRounded,
                  color: colors.onSurface,
                ),
                title: Text(
                  l10n.settingsPrivacyStrictOffline,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                value: strictOffline,
                onChanged: (val) async {
                  await storage.saveSetting(
                    AppConstants.strictOfflineModeKey,
                    val,
                  );
                  if (val) {
                    await ref
                        .read(codeSessionsProvider.notifier)
                        .stopAllCloudAgents();
                  }
                  ref.invalidate(networkModelsProvider);
                  ref.invalidate(unifiedModelsProvider);
                  if (mounted) setState(() {});
                },
              ),
            ),
          ),
          const SizedBox(height: 20),

          // ── External Connections & Services ──
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 8),
            child: Text(
              l10n.settingsPrivacyExternalSection,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
          ),
          GlassPanel(
            radius: 26,
            density: GlassDensity.regular,
            shadow: true,
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    if (BuildConfig.updaterAvailable)
                      LiquidGlassToggleListTile(
                        style: toggleStyle,
                        secondary: AppIcon(
                          AppIcons.systemUpdateRounded,
                          color: colors.onSurface,
                        ),
                        title: Text(l10n.settingsPrivacyAutoGithubUpdate),
                        value: autoUpdate,
                        onChanged: strictOffline
                            ? null
                            : (val) async {
                                if (!val) {
                                  final confirmed =
                                      await showGlassConfirmDialog(
                                    context: context,
                                    title: l10n.settingsTurnOffAutoUpdatesTitle,
                                    message:
                                        l10n.settingsPrivacyTurnOffUpdatesBody,
                                    confirmLabel: l10n.settingsTurnOff,
                                    cancelLabel: l10n.settingsKeepOn,
                                    destructive: true,
                                  );
                                  if (!confirmed) return;
                                }
                                await storage.saveSetting(
                                  AppConstants.autoUpdateCheckKey,
                                  val,
                                );
                                if (mounted) setState(() {});
                              },
                      ),
                    LiquidGlassToggleListTile(
                      style: toggleStyle,
                      secondary: AppIcon(
                        AppIcons.exploreRounded,
                        color: colors.onSurface,
                      ),
                      title: Text(l10n.settingsPrivacyHfDiscovery),
                      value: onlineModels,
                      onChanged: strictOffline
                          ? null
                          : (val) async {
                              await storage.saveSetting(
                                AppConstants.onlineModelBrowsingKey,
                                val,
                              );
                              setState(() {});
                            },
                    ),
                    LiquidGlassToggleListTile(
                      style: toggleStyle,
                      secondary: AppIcon(
                        AppIcons.searchRounded,
                        color: colors.onSurface,
                      ),
                      title: Text(l10n.settingsPrivacyWebSearch),
                      value: tavilyEnabled,
                      onChanged: strictOffline
                          ? null
                          : (val) async {
                              await storage.saveSetting(
                                AppConstants.tavilySearchEnabledKey,
                                val,
                              );
                              setState(() {});
                            },
                    ),
                    if (!BuildConfig.isPlayBuild)
                      LiquidGlassToggleListTile(
                        style: toggleStyle,
                        secondary: AppIcon(
                          AppIcons.extensionRounded,
                          color: colors.onSurface,
                        ),
                        title: Text(l10n.settingsPrivacyGithubSkills),
                        value: githubSkillsEnabled,
                        onChanged: strictOffline
                            ? null
                            : (val) async {
                                await storage.saveSetting(
                                  AppConstants.githubSkillsEnabledKey,
                                  val,
                                );
                                setState(() {});
                              },
                      ),
                    LiquidGlassToggleListTile(
                      style: toggleStyle,
                      secondary: AppIcon(
                        AppIcons.extensionRounded,
                        color: colors.onSurface,
                      ),
                      title: const Text('Google ML Kit'),
                      value: networkService.isMlKitAllowed,
                      onChanged: (val) async {
                        await networkService.setMlKitAllowed(val);
                        if (mounted) setState(() {});
                      },
                    ),
                    ListTile(
                      leading: AppIcon(
                        AppIcons.fontDownloadOffRounded,
                        color: colors.onSurface,
                      ),
                      title: Text(l10n.settingsPrivacyBundledFonts),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.onSurface.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          l10n.settingsPrivacyOfflineOnly,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ── Separate Network Audit Log page link ──
          StreamBuilder<List<NetworkAuditEntry>>(
            stream: networkService.auditLogStream,
            initialData: networkService.auditLog,
            builder: (context, snapshot) {
              final count = snapshot.data?.length ?? 0;
              return GlassPanel(
                radius: 26,
                density: GlassDensity.regular,
                shadow: true,
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    leading: Icon(
                      LucideIcons.scrollText,
                      size: 20,
                      color: colors.onSurface,
                    ),
                    title: Text(
                      l10n.settingsNetworkAuditTitle,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (count > 0) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.onSurface.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '$count',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        AppIcon(
                          AppIcons.chevronRight,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      context.push('/settings/network-audit');
                    },
                  ),
                ),
              );
            },
          ),
        ],
      )),
    );
  }
}
