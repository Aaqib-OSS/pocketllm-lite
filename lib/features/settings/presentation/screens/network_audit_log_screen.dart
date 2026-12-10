import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/design_system/pocket_design_tokens.dart';
import '../../../../design_system/design_system.dart';
import '../../../../models/network_audit_log.dart';
import '../../../../services/network_policy_service.dart';

/// Dedicated screen displaying all allowed and blocked outbound network
/// connection attempts recorded during the current session.
class NetworkAuditLogScreen extends StatefulWidget {
  const NetworkAuditLogScreen({super.key});

  @override
  State<NetworkAuditLogScreen> createState() => _NetworkAuditLogScreenState();
}

class _NetworkAuditLogScreenState extends State<NetworkAuditLogScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);
    final networkService = NetworkPolicyService();

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'Network Audit Log',
        onBack: () => Navigator.pop(context),
        actions: [
          Tooltip(
            message: 'Refresh',
            child: SizedBox(
              width: 40,
              height: 40,
              child: GlassPanel(
                radius: 14,
                density: GlassDensity.thin,
                shadow: true,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {});
                    },
                    child: Center(
                      child: AppIcon(
                        AppIcons.refreshRounded,
                        size: 18,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<NetworkAuditEntry>>(
        stream: networkService.auditLogStream,
        initialData: networkService.auditLog,
        builder: (context, snapshot) {
          final logs = snapshot.data ?? const <NetworkAuditEntry>[];
          final topInset = LiquidGlassDetachedAppBar.bodyInset(context) + 12;

          if (logs.isEmpty) {
            return Padding(
              padding: EdgeInsets.fromLTRB(16, topInset, 16, 24),
              child: Align(
                alignment: Alignment.topCenter,
                child: GlassPanel(
                  radius: 26,
                  density: GlassDensity.regular,
                  shadow: true,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.shieldCheck,
                          size: 22,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'No external connections recorded in this session.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          return ListView(
            padding: EdgeInsets.fromLTRB(16, topInset, 16, 32),
            children: [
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
                        for (final log in logs)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              log.allowed
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.block_rounded,
                              color:
                                  log.allowed ? tokens.success : colors.error,
                              size: 20,
                            ),
                            title: Text(
                              '${log.domain} (${log.purpose})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${log.trigger} · ${log.infoSent}'
                              '${log.blockReason != null ? " · ${log.blockReason}" : ""}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            trailing: Text(
                              '${log.timestamp.hour.toString().padLeft(2, '0')}:'
                              '${log.timestamp.minute.toString().padLeft(2, '0')}:'
                              '${log.timestamp.second.toString().padLeft(2, '0')}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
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
          );
        },
      ),
    );
  }
}
