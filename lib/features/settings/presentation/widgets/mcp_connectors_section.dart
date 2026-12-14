import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/mcp_client_service.dart';
import '../../../../services/network_policy_service.dart';
import '../../../../services/tool_calling_service.dart';
import '../../../../services/tool_permission_store.dart';
import 'web_search_connectors.dart' show glassFieldDecoration;

ToolCallingService? tryReadToolCallingService(WidgetRef ref) {
  try {
    return ref.read(toolCallingServiceProvider);
  } catch (_) {
    return null;
  }
}

/// Validates an MCP server URL with [McpToolServerConfig.validateUrl] and,
/// when [checkStrictOffline] is true, blocks non-loopback addresses whenever
/// Strict Offline Mode is enabled.
String? validateMcpServerUrl(
  String rawUrl, {
  bool checkStrictOffline = false,
  NetworkPolicyService? policy,
}) {
  final urlError = McpToolServerConfig.validateUrl(rawUrl);
  if (urlError != null) return urlError;
  if (checkStrictOffline) {
    final effectivePolicy = policy ?? NetworkPolicyService();
    final uri = Uri.parse(rawUrl.trim());
    if (effectivePolicy.isStrictOfflineMode &&
        !effectivePolicy.isLoopback(uri)) {
      return 'Strict Offline is on.';
    }
  }
  return null;
}

/// Builds a [McpToolServerConfig] from form values, falling back to the URL
/// host (or [fallbackName]) when [rawName] is empty.
McpToolServerConfig buildMcpServerDraftConfig({
  required String rawUrl,
  required String rawName,
  McpToolServerConfig? existing,
  String? fallbackName,
  McpTransportMode? transport,
  String? rawAuthHeader,
  bool? enabled,
  List<McpToolDescriptor>? cachedTools,
  List<String>? pinnedTools,
}) {
  final url = rawUrl.trim();
  final trimmedName = rawName.trim();
  final parsedHost = Uri.tryParse(url)?.host ?? '';
  final defaultName = (fallbackName != null && fallbackName.trim().isNotEmpty)
      ? fallbackName.trim()
      : (parsedHost.isEmpty ? 'MCP Server' : parsedHost);
  final trimmedHeader = rawAuthHeader?.trim() ?? '';
  return McpToolServerConfig(
    id: existing?.id ?? const Uuid().v4().substring(0, 8),
    name: trimmedName.isEmpty ? defaultName : trimmedName,
    url: url,
    transport: transport ?? existing?.transport ?? McpTransportMode.auto,
    authHeader: trimmedHeader.isEmpty
        ? (existing?.authHeader ?? 'Authorization')
        : trimmedHeader,
    enabled: enabled ?? existing?.enabled ?? true,
    cachedTools: cachedTools ?? existing?.cachedTools ?? const [],
    pinnedTools: pinnedTools ?? existing?.pinnedTools ?? const [],
  );
}

/// Shared MCP connection inputs (URL, optional name, obscured bearer token)
/// reused by both Settings and the in-chat quick-connect sheet.
class McpServerConnectionFields extends StatelessWidget {
  const McpServerConnectionFields({
    super.key,
    required this.urlController,
    required this.nameController,
    required this.tokenController,
    this.urlFirst = true,
    this.enabled = true,
    this.urlLabel = 'Server URL',
    this.urlHint = 'https://mcp.example.com/mcp',
    this.nameLabel = 'Name (optional)',
    this.nameHint = 'GitHub MCP',
    this.tokenLabel = 'Bearer token (optional)',
    this.tokenHint = 'Bearer token',
    this.betweenPrimaryAndToken,
    this.afterToken,
    this.onSubmitted,
  });

  final TextEditingController urlController;
  final TextEditingController nameController;
  final TextEditingController tokenController;
  final bool urlFirst;
  final bool enabled;
  final String urlLabel;
  final String urlHint;
  final String nameLabel;
  final String nameHint;
  final String tokenLabel;
  final String tokenHint;
  final Widget? betweenPrimaryAndToken;
  final Widget? afterToken;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final nameField = TextField(
      controller: nameController,
      enabled: enabled,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      decoration: glassFieldDecoration(
        context,
        label: nameLabel,
        hint: nameHint,
      ),
    );
    final urlField = TextField(
      controller: urlController,
      enabled: enabled,
      keyboardType: TextInputType.url,
      autocorrect: false,
      textInputAction: TextInputAction.next,
      decoration: glassFieldDecoration(
        context,
        label: urlLabel,
        hint: urlHint,
      ),
    );
    final tokenField = TextField(
      controller: tokenController,
      enabled: enabled,
      obscureText: true,
      autocorrect: false,
      textInputAction:
          onSubmitted != null ? TextInputAction.done : TextInputAction.next,
      onSubmitted: onSubmitted,
      decoration: glassFieldDecoration(
        context,
        label: tokenLabel,
        hint: tokenHint,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (urlFirst) ...[
          urlField,
          const SizedBox(height: 12),
          nameField,
        ] else ...[
          nameField,
          const SizedBox(height: 12),
          urlField,
        ],
        if (betweenPrimaryAndToken != null)
          betweenPrimaryAndToken!
        else
          const SizedBox(height: 12),
        tokenField,
        if (afterToken != null) afterToken!,
      ],
    );
  }
}

/// Connectors section listing general-purpose remote MCP servers (Streamable
/// HTTP & SSE) whose discovered tools feed the main tool registry.
class McpToolServersSection extends ConsumerStatefulWidget {
  const McpToolServersSection({super.key, required this.onChanged});

  final VoidCallback onChanged;

  @override
  ConsumerState<McpToolServersSection> createState() =>
      _McpToolServersSectionState();
}

class _McpToolServersSectionState extends ConsumerState<McpToolServersSection> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final registry = ref.watch(mcpToolRegistryProvider);
    final storage = ref.watch(storageServiceProvider);
    final permissionStore = ToolPermissionStore(storage);
    final onDemandTools = permissionStore.isOnDemandToolsEnabled;
    final strictOffline = NetworkPolicyService().isStrictOfflineMode;
    final servers = registry.listServers();
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final monochromeToggleStyle = LiquidGlassToggleStyle.compact.copyWith(
      activeColor: colors.onSurface,
      thumbColor: colors.surface,
      glyphOnColor: colors.surface,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const M3SectionHeader(
          title: 'MCP Tool Servers',
          icon: LucideIcons.plugZap,
        ),
        AppGroup(
          children: [
            LiquidGlassToggleListTile(
              key: const ValueKey('on-demand-tools-toggle'),
              secondary: const LiquidGlassIconBadge(
                icon: LucideIcons.layers,
                size: 36,
              ),
              title: Text(
                l10n?.loadToolsWhenNeededTitle ?? 'Load tools when needed',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              style: monochromeToggleStyle,
              value: onDemandTools,
              onChanged: (val) async {
                HapticFeedback.selectionClick();
                await permissionStore.setOnDemandToolsEnabled(val);
                if (mounted) {
                  setState(() {});
                  widget.onChanged();
                }
              },
            ),
            for (final server in servers)
              ListTile(
                onTap: () async {
                  final changed = await showMcpToolServerSheet(
                    context,
                    existing: server,
                  );
                  if (changed == true && mounted) {
                    setState(() {});
                    widget.onChanged();
                  }
                },
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colors.tertiaryContainer.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    LucideIcons.plug,
                    size: 18,
                    color: strictOffline ? colors.error : colors.tertiary,
                  ),
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        server.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: strictOffline
                            ? colors.errorContainer
                            : colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        strictOffline
                            ? 'Blocked'
                            : '${server.cachedTools.length} tools',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: strictOffline
                              ? colors.onErrorContainer
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                subtitle: Text(
                  '${server.host} · ${server.transport.label}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                trailing: LiquidGlassToggle(
                  value: server.enabled && !strictOffline,
                  preset: LiquidGlassTogglePreset.snappy,
                  style: LiquidGlassToggleStyle.compact,
                  enabled: !strictOffline,
                  onChanged: strictOffline
                      ? null
                      : (val) async {
                          HapticFeedback.selectionClick();
                          await registry.upsertServer(
                            server.copyWith(enabled: val),
                            toolService: tryReadToolCallingService(ref),
                          );
                          if (mounted) {
                            setState(() {});
                            widget.onChanged();
                          }
                        },
                ),
              ),
            ListTile(
              leading: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(LucideIcons.plus, size: 18, color: colors.primary),
              ),
              title: const Text(
                'Connect MCP server',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
              onTap: () async {
                final changed = await showMcpToolServerSheet(context);
                if (changed == true && mounted) {
                  setState(() {});
                  widget.onChanged();
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// Floating Liquid Glass bottom sheet to add, edit, test, and discover tools
/// from a remote MCP server (Streamable HTTP + SSE).
Future<bool?> showMcpToolServerSheet(
  BuildContext context, {
  McpToolServerConfig? existing,
}) {
  return showGlassSheet<bool>(
    context: context,
    isScrollControlled: true,
    density: GlassDensity.regular,
    builder: (_) => _McpToolServerSheet(existing: existing),
  );
}

class _McpToolServerSheet extends ConsumerStatefulWidget {
  const _McpToolServerSheet({this.existing});

  final McpToolServerConfig? existing;

  @override
  ConsumerState<_McpToolServerSheet> createState() =>
      _McpToolServerSheetState();
}

class _McpToolServerSheetState extends ConsumerState<_McpToolServerSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _headerCtrl;
  late final TextEditingController _tokenCtrl;
  late McpTransportMode _transport;
  late List<McpToolDescriptor> _tools;
  late Set<String> _pinnedTools;
  bool _discovering = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _urlCtrl = TextEditingController(text: e?.url ?? '');
    _headerCtrl = TextEditingController(text: e?.authHeader ?? 'Authorization');
    _tokenCtrl = TextEditingController();
    _transport = e?.transport ?? McpTransportMode.auto;
    _tools = List.of(e?.cachedTools ?? const []);
    _pinnedTools = Set<String>.from(e?.pinnedTools ?? const []);
    if (e != null) {
      ref.read(mcpToolRegistryProvider).readAuthToken(e.id).then((token) {
        if (mounted && token != null && token.isNotEmpty) {
          _tokenCtrl.text = token;
        }
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _headerCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  McpToolServerConfig _draftConfig() => buildMcpServerDraftConfig(
        rawUrl: _urlCtrl.text,
        rawName: _nameCtrl.text,
        existing: widget.existing,
        transport: _transport,
        rawAuthHeader: _headerCtrl.text,
        enabled: widget.existing?.enabled ?? true,
        cachedTools: _tools,
        pinnedTools: _pinnedTools.toList()..sort(),
      );

  Future<void> _discoverTools() async {
    final urlError = validateMcpServerUrl(_urlCtrl.text);
    if (urlError != null) {
      setState(() {
        _statusMessage = urlError;
        _statusIsError = true;
      });
      return;
    }
    setState(() {
      _discovering = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    try {
      final client = McpToolClient(
        config: _draftConfig(),
        authToken:
            _tokenCtrl.text.trim().isEmpty ? null : _tokenCtrl.text.trim(),
      );
      final discovered = await client.listTools();
      if (!mounted) return;
      setState(() {
        _tools = discovered;
        _discovering = false;
        _statusMessage = discovered.isEmpty
            ? 'Connected, but this server exposed 0 tools.'
            : 'Discovered ${discovered.length} tool${discovered.length == 1 ? '' : 's'} ready to use.';
        _statusIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _discovering = false;
        _statusMessage = error.toString();
        _statusIsError = true;
      });
    }
  }

  Future<void> _save() async {
    final urlError = validateMcpServerUrl(_urlCtrl.text);
    if (urlError != null) {
      setState(() {
        _statusMessage = urlError;
        _statusIsError = true;
      });
      return;
    }
    final registry = ref.read(mcpToolRegistryProvider);
    await registry.upsertServer(
      _draftConfig(),
      authToken: _tokenCtrl.text.trim(),
      toolService: tryReadToolCallingService(ref),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final registry = ref.read(mcpToolRegistryProvider);
    await registry.deleteServer(
      existing.id,
      toolService: tryReadToolCallingService(ref),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);

    return LiquidGlassSheetBody(
      title: widget.existing == null ? 'Connect MCP server' : 'Edit MCP server',
      footer: Row(
        children: [
          if (widget.existing != null) ...[
            Expanded(
              child: LiquidGlassPrimaryButton(
                label: 'Remove',
                secondary: true,
                onPressed: _discovering ? null : _delete,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 2,
            child: LiquidGlassPrimaryButton(
              label: 'Save server',
              icon: LucideIcons.check,
              onPressed: _discovering ? null : _save,
            ),
          ),
        ],
      ),
      children: [
        McpServerConnectionFields(
          urlController: _urlCtrl,
          nameController: _nameCtrl,
          tokenController: _tokenCtrl,
          urlFirst: false,
          nameLabel: 'Server name',
          nameHint: 'Home Assistant, GitHub MCP…',
          urlLabel: 'Server URL (HTTPS or LAN)',
          urlHint: 'https://mcp.example.com/mcp',
          tokenLabel: 'Auth token (optional, stored securely)',
          tokenHint: 'Bearer token or API key',
          betweenPrimaryAndToken: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'TRANSPORT',
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w700,
                    color: tokens.textMuted,
                  ),
                ),
              ),
              PocketGlassSegmentedControl<McpTransportMode>(
                selected: _transport,
                height: 42,
                options: const [
                  PocketSegmentOption(
                    value: McpTransportMode.auto,
                    label: 'Auto',
                  ),
                  PocketSegmentOption(
                    value: McpTransportMode.streamableHttp,
                    label: 'HTTP',
                  ),
                  PocketSegmentOption(
                    value: McpTransportMode.sse,
                    label: 'SSE',
                  ),
                ],
                onChanged: (mode) {
                  HapticFeedback.selectionClick();
                  setState(() => _transport = mode);
                },
              ),
              const SizedBox(height: 14),
            ],
          ),
          afterToken: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              TextField(
                controller: _headerCtrl,
                autocorrect: false,
                decoration: glassFieldDecoration(
                  context,
                  label: 'Auth header',
                  hint: 'Authorization',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LiquidGlassPrimaryButton(
          label: _discovering ? 'Discovering tools…' : 'Test & discover tools',
          icon: _discovering ? null : LucideIcons.radar,
          secondary: true,
          onPressed: _discovering ? null : _discoverTools,
        ),
        if (_statusMessage != null) ...[
          const SizedBox(height: 10),
          AppBanner(
            kind: _statusIsError ? AppBannerKind.error : AppBannerKind.success,
            message: _statusMessage!,
          ),
        ],
        if (_tools.isNotEmpty) ...[
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'DISCOVERED TOOLS (${_tools.length})',
              style: theme.textTheme.labelSmall?.copyWith(
                letterSpacing: 0.6,
                fontWeight: FontWeight.w700,
                color: tokens.textMuted,
              ),
            ),
          ),
          for (final tool in _tools)
            LiquidGlassSheetTile(
              key: ValueKey('mcp-tool-pin-${tool.toolName}'),
              title: tool.toolName,
              icon: _pinnedTools.contains(tool.toolName)
                  ? LucideIcons.pin
                  : LucideIcons.wrench,
              iconTone: GlassIconTone.neutral,
              showChevron: false,
              selected: _pinnedTools.contains(tool.toolName),
              badge: _pinnedTools.contains(tool.toolName)
                  ? (Localizations.of<AppLocalizations>(
                        context,
                        AppLocalizations,
                      )?.mcpToolPinnedBadge ??
                      'Pinned')
                  : null,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  if (_pinnedTools.contains(tool.toolName)) {
                    _pinnedTools.remove(tool.toolName);
                  } else {
                    _pinnedTools.add(tool.toolName);
                  }
                });
              },
            ),
        ],
        const SizedBox(height: 4),
        Text(
          'Tokens are encrypted in device secure storage and never leave this '
          'device except to the URL above.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
