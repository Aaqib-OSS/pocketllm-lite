import 'package:pocketllm_lite/design_system/design_system.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/utils/chat_images.dart';
import '../../core/build_config.dart';
import '../../core/constants/legal_constants.dart';
import '../../core/localization/language_picker.dart';
import '../../core/presets/performance_preset.dart';
import '../../core/providers.dart';
import '../../core/utils/url_validator.dart';
import '../../l10n/app_localizations.dart';
import '../cloud_backup/cloud_backup_controller.dart';
import '../../models/local_model.dart';
import '../../providers/model_manager_provider.dart';
import '../chat/presentation/widgets/trace_style_sheet.dart';
import '../connected_apps/phone_control_app.dart';
import '../error_log/presentation/report_bug_sheet.dart';
import '../profile/presentation/providers/profile_provider.dart';
import 'presentation/screens/settings_category_screens.dart';
import '../../core/widgets/beta_badge.dart';

final Uri _buyMeACoffeeUri = Uri.parse('https://buymeacoffee.com/mrdarkdebug');

/// Opens the repository's Sponsor dialog, which lists `.github/FUNDING.yml`.
final Uri _sponsorUri =
    Uri.parse('https://github.com/blorpleapp/blorple?sponsor=1');

/// Shows the Design system page in Settings. Off for now.
const bool _showDesignSystemPage = false;

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _version = 'Loading...';

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(() => _version = '${info.version} (${info.buildNumber})');
    }
  }

  void _goBack() {
    if (GoRouter.of(context).canPop()) {
      context.pop();
    } else {
      context.go('/chat');
    }
  }

  void _open(String route) {
    HapticFeedback.lightImpact();
    context.push(route);
  }

  Future<void> _openSupportLink(Uri uri) async {
    HapticFeedback.lightImpact();
    try {
      await ref
          .read(externalNavigationServiceProvider)
          .openHttpUrl(uri, trigger: 'settings_support_link');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  void _openScreen(Widget screen) {
    HapticFeedback.lightImpact();
    Navigator.push(context, MaterialPageRoute(builder: (context) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final profile = ref.watch(profileProvider);
    final preset = ref.watch(performancePresetProvider);
    final l10n = AppLocalizations.of(context);
    final monochromeToggleStyle = LiquidGlassToggleStyle.compact.copyWith(
      activeColor: colors.onSurface,
      thumbColor: colors.surface,
      glyphOnColor: colors.surface,
    );

    final displayName = profile.name.trim().isNotEmpty
        ? profile.name.trim()
        : l10n.settingsDefaultUserName;
    final bioLine = profile.bio.trim();

    final router = GoRouter.maybeOf(context);
    final canPop =
        (router?.canPop() ?? false) || Navigator.of(context).canPop();

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        router?.go('/chat');
      },
      child: Scaffold(
        backgroundColor: colors.surface,
        extendBodyBehindAppBar: true,
        appBar: LiquidGlassDetachedAppBar(
          title: l10n.settings,
          onBack: _goBack,
        ),
        body: AppBarFade(
            child: SafeArea(
          top: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              0,
              LiquidGlassDetachedAppBar.bodyInset(context),
              0,
              48,
            ),
            children: [
              // ── Frameless Horizontal Profile Row (Avatar Left + Name/Version Right) ──
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _open('/settings/profile'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        _ProfileAvatarBadge(profile: profile),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (bioLine.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  bioLine,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              const SizedBox(height: 2),
                              Text(
                                l10n.settingsVersion(_version),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant.withValues(
                                    alpha: 0.72,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Group 1: Profile & Experience ──
              _SettingsGroupCard(
                children: [
                  _SettingsArrowTile(
                    icon: LucideIcons.settings2,
                    title: l10n.settingsManageProfile,
                    onTap: () => _open('/settings/profile'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.slidersHorizontal,
                    title: l10n.settingsCustomizeExperience,
                    onTap: () =>
                        _openScreen(const AppearanceThemesSettingsScreen()),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.brain,
                    title: l10n.settingsThinkingToolsDisplay,
                    onTap: () => showTraceStyleSheet(context),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.volume2,
                    title: l10n.voiceTitle,
                    onTap: () => _open('/settings/voice'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.languages,
                    title: AppLocalizations.of(context).language,
                    onTap: () => showLanguageSheet(context, ref),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.stickyNote,
                    title: l10n.settingsNotesTitle,
                    onTap: () => _open('/settings/notes'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.bellRing,
                    title: l10n.remindersTitle,
                    onTap: () => _open('/settings/reminders'),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // ── Group 2: Models, Knowledge & Voice ──
              _SettingsGroupCard(
                children: [
                  _SettingsArrowTile(
                    icon: LucideIcons.store,
                    title: l10n.settingsProvidersModelStore,
                    onTap: () => _open('/settings/model-catalog'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.hardDrive,
                    title: l10n.storageTitle,
                    onTap: () => _open('/settings/storage'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.cpu,
                    title: l10n.settingsProvidersTitle,
                    onTap: () => _openScreen(const ProvidersSettingsScreen()),
                  ),
                  // Same gap between icon and title as the rows around it.
                  ListTileTheme.merge(
                    minLeadingWidth: 20,
                    horizontalTitleGap: 14,
                    child: LiquidGlassToggleListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      secondary: Icon(
                        LucideIcons.feather,
                        size: 20,
                        color: colors.onSurface,
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              l10n.liteModeTitle,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w500,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const BetaBadge(),
                        ],
                      ),
                      style: monochromeToggleStyle,
                      value: preset.isLite,
                      onChanged: (enabled) async {
                        HapticFeedback.selectionClick();
                        await ref
                            .read(performancePresetProvider.notifier)
                            .toggleLite(enabled);
                        if (!enabled || !context.mounted) return;
                        final installedIds = ref
                            .read(modelManagerProvider)
                            .models
                            .values
                            .where((m) => m.status == DownloadStatus.downloaded)
                            .map((m) => m.id);
                        final smallest = suggestedLiteModelWhenNoneInstalled(
                          preset: PerformancePreset.lite,
                          installedModelIds: installedIds,
                        );
                        if (smallest == null) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n.liteOfferSmallestModel(smallest.name),
                            ),
                            behavior: SnackBarBehavior.floating,
                            action: SnackBarAction(
                              label: l10n.liteOfferDownloadAction,
                              onPressed: () {
                                if (mounted) _open('/settings/model-catalog');
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.bookOpen,
                    title: l10n.settingsKnowledgeBase,
                    onTap: () => _open('/document-manager'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.brain,
                    title: l10n.memoriesTitle,
                    onTap: () => _open('/settings/memory-inspector'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.sparkles,
                    title: l10n.settingsPromptsTemplatesTitle,
                    onTap: () =>
                        _openScreen(const PromptsTemplatesSettingsScreen()),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.flaskConical,
                    title: l10n.settingsPromptLabTitle,
                    onTap: () => _open('/settings/prompt-lab'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.audioLines,
                    title: l10n.settingsAudioSpeech,
                    onTap: () => _open('/settings/audio-transcription'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.mic,
                    title: l10n.settingsAllRecordings,
                    badge: l10n.settingsSoonBadge,
                    onTap: () => _open('/settings/voice-cloning'),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // ── Group 3: Privacy, Data & System ──
              _SettingsGroupCard(
                children: [
                  _SettingsArrowTile(
                    icon: LucideIcons.shieldCheck,
                    title: l10n.settingsPrivacyTitle,
                    onTap: () => _open('/settings/privacy-network'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.database,
                    title: l10n.settingsChatsLocalData,
                    onTap: () => _openScreen(const ChatsDataSettingsScreen()),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.cloudUpload,
                    logo: BrandLogo.supabase,
                    title: AppLocalizations.of(context).cloudTitle,
                    badge: ref.watch(
                      cloudBackupProvider.select((state) => state.isStopped()),
                    )
                        ? l10n.cloudStopped
                        : null,
                    onTap: () => _open('/cloud-backup'),
                  ),
                  if (!BuildConfig.isPlayBuild)
                    _SettingsArrowTile(
                      icon: LucideIcons.smartphone,
                      title: l10n.phoneControlTitle,
                      onTap: () => PhoneControlPage.open(context),
                    ),
                  _SettingsArrowTile(
                    icon: LucideIcons.plug,
                    title: l10n.connectorsSheetTitle,
                    onTap: () => _open('/settings/tool-permissions'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.gauge,
                    title: BuildConfig.updaterAvailable
                        ? l10n.settingsSystemTitle
                        : l10n.settingsSystemPlayTitle,
                    onTap: () => _openScreen(const SystemToolsSettingsScreen()),
                  ),
                  // Hidden for now; the page and its route still exist.
                  if (_showDesignSystemPage)
                    _SettingsArrowTile(
                      icon: LucideIcons.component,
                      title: 'Design system',
                      onTap: () => _open('/settings/design-system'),
                    ),
                ],
              ),

              const SizedBox(height: 14),

              // Play's payments policy does not allow links to outside
              // payment pages, so these are left out of the Play build.
              if (!BuildConfig.isPlayBuild) ...[
                _SettingsGroupCard(
                  children: [
                    _SettingsArrowTile(
                      icon: LucideIcons.coffee,
                      title: l10n.settingsBuyCoffee,
                      onTap: () => _openSupportLink(_buyMeACoffeeUri),
                    ),
                    _SettingsArrowTile(
                      icon: LucideIcons.heart,
                      title: l10n.settingsSponsor,
                      onTap: () => _openSupportLink(_sponsorUri),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              // ── Group 4: Support & Legal (Reference Image 2 bottom group) ──
              _SettingsGroupCard(
                children: [
                  _SettingsArrowTile(
                    icon: LucideIcons.lightbulb,
                    title: l10n.settingsFaqGuide,
                    onTap: () => _open('/settings/docs'),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.play,
                    title: l10n.settingsReplayOnboarding,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      context.go('/onboarding');
                    },
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.fileCheck,
                    title: l10n.settingsPrivacyPolicy,
                    onTap: () => _showMarkdownDialog(
                      context,
                      l10n.settingsPrivacyPolicy,
                      LegalConstants.privacyPolicy,
                    ),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.scrollText,
                    title: l10n.settingsTerms,
                    onTap: () => _showMarkdownDialog(
                      context,
                      l10n.settingsTerms,
                      LegalConstants.termsOfService,
                    ),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.info,
                    title: l10n.settingsAbout,
                    onTap: () => _showMarkdownDialog(
                      context,
                      l10n.settingsAbout,
                      LegalConstants.aboutApp,
                    ),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.scale,
                    title: l10n.settingsLicenses,
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'Blorple',
                      applicationVersion: _version,
                    ),
                  ),
                  _SettingsArrowTile(
                    icon: LucideIcons.bug,
                    title: l10n.reportBugTitle,
                    onTap: () => showReportBugSheet(context),
                  ),
                ],
              ),
            ],
          ),
        )),
      ),
    );
  }

  void _showMarkdownDialog(BuildContext context, String title, String content) {
    HapticFeedback.lightImpact();
    showGlassDialog<void>(
      context: context,
      builder: (context) => GlassDialog(
        title: title,
        showCloseButton: true,
        maxWidth: 480,
        content: MarkdownBody(
          data: content,
          sizedImageBuilder: (_) => const SizedBox.shrink(),
          onTapLink: (text, href, title) async {
            if (href != null) {
              final uri = Uri.tryParse(href);
              if (uri == null || !UrlValidator.isSecureUrl(uri)) return;
              try {
                await ref.read(externalNavigationServiceProvider).openHttpUrl(
                      uri,
                      trigger: 'legal_document_link',
                    );
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(error.toString())),
                );
              }
            }
          },
          styleSheet: MarkdownStyleSheet.fromTheme(
            Theme.of(context),
          ).copyWith(p: Theme.of(context).textTheme.bodyMedium),
        ),
      ),
    );
  }
}

class _ProfileAvatarBadge extends StatelessWidget {
  const _ProfileAvatarBadge({required this.profile});

  final ProfileState profile;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Decoded once and kept, so the image cache knows the picture again.
    if (profile.avatarImageBase64 case final image?
        when ChatImages.bytes(image) != null) {
      return CircleAvatar(
        radius: 34,
        backgroundColor: colors.surfaceContainerHigh,
        backgroundImage: MemoryImage(ChatImages.bytes(image)!),
      );
    }
    final svg = profile.resolvedInkfolkSvg;
    return RepaintBoundary(
      child: ClipOval(
        child: SvgPicture.string(
          svg,
          key: ValueKey(svg.hashCode),
          width: 68,
          height: 68,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

/// Soft rounded container group matching Reference Image 2.
class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final cardBg = theme.brightness == Brightness.dark
        ? colors.surfaceContainerLow
        : colors.surfaceContainerLow.withValues(alpha: 0.72);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                indent: 52,
                endIndent: 16,
                color: colors.surface.withValues(
                  alpha: theme.brightness == Brightness.dark ? 0.55 : 0.85,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Clean single-line Settings row with a circular right-arrow pill, matching
/// Reference Image 2 (`Manage profile`, `Customize my experience`, etc.).
class _SettingsArrowTile extends StatelessWidget {
  const _SettingsArrowTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.badge,
    this.logo,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? badge;

  /// A brand's own logo, shown instead of [icon].
  final String? logo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            if (logo case final asset?)
              SizedBox.square(
                dimension: 20,
                child: ExcludeSemantics(child: SvgPicture.asset(asset)),
              )
            else
              Icon(icon, size: 20, color: colors.onSurface),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                  fontSize: 15.5,
                ),
              ),
            ),
            if (badge != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: colors.surface,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                LucideIcons.arrowRight,
                size: 15,
                color: colors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
