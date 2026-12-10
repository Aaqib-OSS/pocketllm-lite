import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/providers.dart';
import '../../../../design_system/design_system.dart';
import '../../../../services/mcp_client_service.dart';
import '../../../../services/network_policy_service.dart';
import '../../../settings/presentation/widgets/mcp_connectors_section.dart';

/// Returns true when [text] (trimmed) is a single HTTPS URL (or loopback HTTP
/// URL) whose path ends in `/mcp` or `/sse` (optionally with a trailing slash
/// or query string).
bool looksLikeMcpServerUrl(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty || RegExp(r'\s').hasMatch(trimmed)) return false;

  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty || uri.hasFragment) {
    return false;
  }

  final isHttps = uri.scheme == 'https';
  final isLoopbackHttp =
      uri.scheme == 'http' && NetworkPolicyService().isLoopback(uri);
  if (!isHttps && !isLoopbackHttp) return false;

  var path = uri.path.toLowerCase();
  if (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  return path.endsWith('/mcp') || path.endsWith('/sse');
}

/// Opens a Liquid Glass bottom sheet to connect a remote MCP tool server
/// directly from chat and register its tools immediately. Completes with
/// true when a server was connected.
Future<bool> showConnectMcpServerSheet(
  BuildContext context, {
  String? initialUrl,
}) async {
  final connected = await showGlassSheet<bool>(
    context: context,
    isScrollControlled: true,
    density: GlassDensity.regular,
    builder: (_) => _ConnectMcpServerSheet(initialUrl: initialUrl),
  );
  return connected == true;
}

class _ConnectMcpServerSheet extends ConsumerStatefulWidget {
  const _ConnectMcpServerSheet({this.initialUrl});

  final String? initialUrl;

  @override
  ConsumerState<_ConnectMcpServerSheet> createState() =>
      _ConnectMcpServerSheetState();
}

class _ConnectMcpServerSheetState
    extends ConsumerState<_ConnectMcpServerSheet> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _tokenCtrl;

  bool _connecting = false;
  String? _errorMessage;
  McpToolServerConfig? _connectedServer;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.initialUrl ?? '');
    _nameCtrl = TextEditingController();
    _tokenCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _nameCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final validationError = validateMcpServerUrl(
      _urlCtrl.text,
      checkStrictOffline: true,
    );
    if (validationError != null) {
      setState(() => _errorMessage = validationError);
      return;
    }

    final trimmedUrl = _urlCtrl.text.trim();
    final trimmedToken = _tokenCtrl.text.trim();
    final registry = ref.read(mcpToolRegistryProvider);
    final existing = registry
        .listServers()
        .where((s) => s.url.trim() == trimmedUrl)
        .firstOrNull;
    final draft = buildMcpServerDraftConfig(
      rawUrl: trimmedUrl,
      rawName: _nameCtrl.text,
      existing: existing,
      fallbackName: existing?.name,
      enabled: true,
    );

    setState(() {
      _connecting = true;
      _errorMessage = null;
    });

    try {
      final synced = await registry.discoverAndSync(
        draft,
        authToken: trimmedToken.isEmpty ? null : trimmedToken,
        toolService: tryReadToolCallingService(ref),
      );
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _connectedServer = synced;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _errorMessage = _shortConnectError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final connected = _connectedServer;

    if (connected != null) {
      final count = connected.cachedTools.length;
      final toolCountLabel = count == 1 ? '1 tool' : '$count tools';
      return LiquidGlassSheetBody(
        title: 'Connected',
        footer: LiquidGlassPrimaryButton(
          label: 'Done',
          icon: LucideIcons.check,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        children: [
          LiquidGlassSheetTile(
            title: connected.name,
            icon: LucideIcons.plugZap,
            iconTone: GlassIconTone.neutral,
            badge: toolCountLabel,
            badgeTone: GlassIconTone.neutral,
            showChevron: false,
          ),
        ],
      );
    }

    return LiquidGlassSheetBody(
      title: 'Connect MCP server',
      footer: LiquidGlassPrimaryButton(
        label: _connecting ? 'Connecting…' : 'Connect',
        icon: _connecting ? null : LucideIcons.plugZap,
        onPressed: _connecting ? null : _connect,
      ),
      children: [
        McpServerConnectionFields(
          urlController: _urlCtrl,
          nameController: _nameCtrl,
          tokenController: _tokenCtrl,
          enabled: !_connecting,
          onSubmitted: (_) {
            if (!_connecting) _connect();
          },
        ),
        if (_connecting) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 3,
              color: colors.onSurface,
              backgroundColor: colors.outlineVariant.withValues(alpha: 0.25),
            ),
          ),
        ],
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          AppBanner(
            kind: AppBannerKind.error,
            message: _errorMessage!,
            liveRegion: true,
          ),
        ],
      ],
    );
  }
}

String _shortConnectError(Object error) {
  if (error is TimeoutException) return 'Connection timed out.';
  if (error is McpClientException) return _clipError(error.message);
  var text = error.toString().trim();
  for (final prefix in const [
    'Exception: ',
    'ClientException: ',
    'SocketException: ',
  ]) {
    if (text.startsWith(prefix)) {
      text = text.substring(prefix.length).trim();
    }
  }
  if (text.isEmpty) return 'Could not connect to server.';
  return _clipError(text);
}

String _clipError(String text) {
  final singleLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (singleLine.length <= 140) return singleLine;
  return '${singleLine.substring(0, 137)}…';
}
