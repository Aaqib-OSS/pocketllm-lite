import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../widgets/device_setup_sheet.dart';

/// In-app documentation explaining Blorple Code Mode, Termux & Android Linux
/// (AVF) loopback bridge architecture, multi-terminal sessions, permissions,
/// and troubleshooting.
class CodeDocsScreen extends ConsumerWidget {
  const CodeDocsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'Code Mode Guide',
        onBack: () {
          HapticFeedback.selectionClick();
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/code');
          }
        },
        actions: [
          IconButton(
            tooltip: 'Open web guide',
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(externalNavigationServiceProvider).openHttpUrl(
                    Uri.parse('https://www.blorple.app/code'),
                    trigger: 'code_docs_web',
                  );
            },
            icon: const Icon(LucideIcons.externalLink, size: 19),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          LiquidGlassDetachedAppBar.bodyInset(context) + 10,
          16,
          36,
        ),
        children: [
          _DocCard(
            icon: LucideIcons.codeXml,
            title: 'What is Blorple Code?',
            bullets: const [
              'Blorple Code connects your local or remote AI model to a real Linux shell on your phone (Termux or Android Linux Terminal / AVF) over 127.0.0.1.',
              'Zero binaries are bundled inside the Blorple APK — Blorple stays 100% compliant with Android & Google Play security rules.',
              'Works offline in Airplane Mode and Strict Offline Mode because loopback traffic never leaves your phone.',
            ],
          ),
          const SizedBox(height: 12),
          _DocCard(
            icon: LucideIcons.smartphone,
            title: 'Connect Termux (Android)',
            bullets: const [
              'Install Termux from F-Droid or GitHub Releases (do NOT use the deprecated Google Play Store build).',
              'Open Connect shell in Code Mode, tap Copy, paste the command into Termux, and press Enter.',
              'The script downloads the SHA-256 verified bridge (~6 MB), generates a 256-bit Bearer token, acquires termux-wake-lock, starts on 127.0.0.1:8765, and automatically opens Blorple via blorple://pair.',
              'Android 12+ tip: tap Unrestricted Battery in Connect shell so Android Doze does not sleep Termux.',
            ],
            codeSnippet: blorpleSetupCommand,
          ),
          const SizedBox(height: 12),
          _CommandTableCard(
            icon: LucideIcons.terminal,
            title: Localizations.of<AppLocalizations>(
                  context,
                  AppLocalizations,
                )?.bridgeCommandsDocTitle ??
                'Bridge commands (blorple)',
            rows: const [
              ('blorple start', 'Start the bridge'),
              ('blorple stop', 'Stop the bridge'),
              ('blorple restart', 'Stop, then start'),
              ('blorple status', 'Is it running? Version, port, jobs'),
              ('blorple logs [-f]', 'Show the log (-f to follow)'),
              ('blorple pair', 'Open Blorple and pair again'),
              ('blorple agents', 'Add or change coding agents'),
              ('blorple update', 'Install the newest bridge'),
              ('blorple autostart on|off', 'Start after reboot (Termux:Boot)'),
              ('blorple doctor', 'Check setup and fix common problems'),
              ('blorple token rotate', 'New access key (pair again after)'),
              ('blorple uninstall', 'Remove the bridge (keeps workspace)'),
              ('blorple help [command]', 'Command list or help for one'),
              ('blorple version', 'Show the version'),
            ],
          ),
          const SizedBox(height: 12),
          _DocCard(
            icon: LucideIcons.cpu,
            title: 'Connect Android Linux Terminal (AVF)',
            bullets: const [
              'On Android 15+ devices with AVF support, enable Linux development environment in Developer Options.',
              'Run the exact same one-line setup command inside the Debian terminal.',
              'If automatic deep-link handoff is unavailable inside the VM, copy the printed Host (127.0.0.1), Port (8765), and Bearer token into Manual pairing.',
            ],
          ),
          const SizedBox(height: 12),
          _DocCard(
            icon: LucideIcons.terminal,
            title: 'Multi-Terminal & Background Tasks',
            bullets: const [
              'Every Code session runs its agent in its own isolated terminal session and workspace directory (~/blorple_workspace/sessions/...).',
              'Tap the Shell pill above the composer and press + New terminal anytime to open your own independent shell without interrupting the agent.',
              'Background Tasks (available in the top bar and menu) shows both Blorple\'s own shell commands and commands run by cloud coding agents, with output logs and navigation back to the terminal or chat. Bridge jobs, Codex background terminals, and cancellable ACP terminals support direct Stop; other agent commands show Stop turn, which stops the agent\'s current turn.',
            ],
          ),
          const SizedBox(height: 12),
          _DocCard(
            icon: LucideIcons.shieldCheck,
            title: 'Permission Modes & Credential Protection',
            bullets: const [
              'Manual (default): asks for inline Approve / Edit / Deny before every command and file write.',
              'Accept edits: auto-saves workspace files, still asks before shell commands.',
              'Plan: strict read-only mode — pipes, redirections, command substitutions, mutating find flags, and outside-workspace reads are blocked.',
              'Build: auto-runs non-destructive workspace commands and file edits.',
              'Bypass all (red, local models only): disabled for cloud coding agents. Sensitive credential directories (~/.codex, ~/.claude, ~/.gemini, ~/.pi, ~/.ssh, ~/.config/blorple-bridge) are hard-blocked across every mode.',
            ],
          ),
          const SizedBox(height: 12),
          _DocCard(
            icon: LucideIcons.cloud,
            title: 'Cloud Coding Agents (Bridge v1.1.0+)',
            bullets: const [
              'Optionally drive unmodified vendor CLIs over official protocols: Google Antigravity (ACP), pi (RPC + mandatory permission gate extension), OpenAI Codex (app-server), and Claude Agent (your Claude sign-in or an Anthropic API key).',
              'Blorple never reads, copies, or stores any CLI login credentials — you sign in directly in Termux or Android Linux Terminal.',
              'Every cloud agent is opt-in per vendor, labeled "Leaves this phone", and immediately blocked/stopped whenever Strict Offline Mode is enabled.',
              'Models, reasoning levels, diffs, and approval options are discovered dynamically from each agent protocol with zero hardcoded model lists.',
            ],
          ),
        ],
      ),
    );
  }
}

class _DocCard extends StatelessWidget {
  const _DocCard({
    required this.icon,
    required this.title,
    required this.bullets,
    this.codeSnippet,
  });

  final IconData icon;
  final String title;
  final List<String> bullets;
  final String? codeSnippet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return GlassPanel(
      radius: 24,
      density: GlassDensity.thin,
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: colors.onSurface),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < bullets.length; i++) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '•  ',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      bullets[i],
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurface.withValues(alpha: 0.88),
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
              if (i != bullets.length - 1) const SizedBox(height: 7),
            ],
            if (codeSnippet != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        codeSnippet!,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: colors.onSurface,
                          height: 1.4,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy command',
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        Clipboard.setData(ClipboardData(text: codeSnippet!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Setup command copied'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      icon: const Icon(LucideIcons.copy, size: 16),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CommandTableCard extends StatelessWidget {
  const _CommandTableCard({
    required this.icon,
    required this.title,
    required this.rows,
  });

  final IconData icon;
  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return GlassPanel(
      radius: 24,
      density: GlassDensity.thin,
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: colors.onSurface),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < rows.length; i++) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  SizedBox(
                    width: 158,
                    child: Text(
                      rows[i].$1,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      rows[i].$2,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface.withValues(alpha: 0.85),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
              if (i != rows.length - 1) const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }
}
