import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../core/widgets/html_preview.dart';
import '../../../../core/widgets/pocket_markdown.dart';
import '../../../../design_system/design_system.dart';
import '../../../code/providers/code_providers.dart';
import '../../../code/services/bridge_client.dart';

// A link with no scheme is only a file when it looks like one, so that
// `example.com` stays a web address.
final _fileName = RegExp(
  r'\.(html?|md|txt|css|scss|js|mjs|jsx|ts|tsx|json|ya?ml|toml|xml|csv|py|'
  r'dart|go|rs|java|kt|c|h|cpp|sh|sql|log|svg|png|jpe?g|gif|webp|pdf)$',
  caseSensitive: false,
);

/// The file a reply's link points at on the paired device, or null when the
/// link is anything else. Agents write these as `file:///…` or as bare paths.
String? workspaceFilePath(String? href) {
  if (href == null) return null;
  final uri = Uri.tryParse(href.replaceFirst(RegExp(r'(:\d+)+$'), ''));
  if (uri == null || uri.hasAuthority && uri.host.isNotEmpty) return null;
  if (uri.scheme.isNotEmpty && uri.scheme != 'file') return null;
  final String path;
  try {
    path = Uri.decodeComponent(uri.path);
  } on ArgumentError {
    return null;
  }
  return _fileName.hasMatch(path) ? path : null;
}

final _markdownLink = RegExp(r'(?<!!)\[[^\]]*\]\(<?([^)>\s]+)>?\)');

/// Every file [markdown] links to, once each, in order.
List<String> workspaceFileLinks(String markdown) => !markdown.contains('](')
    ? const []
    : {
        for (final match in _markdownLink.allMatches(markdown))
          if (workspaceFilePath(match.group(1)) case final path?) path,
      }.toList();

/// The bridge only takes paths relative to its workspace folder unless it was
/// started with broad access.
String bridgePathFor(String path, String? workspaceRoot) {
  final root = (workspaceRoot ?? '').replaceFirst(RegExp(r'/+$'), '');
  return root.isNotEmpty && path.startsWith('$root/')
      ? path.substring(root.length + 1)
      : path;
}

bool _isHtml(String path) {
  final lower = path.toLowerCase();
  return lower.endsWith('.html') || lower.endsWith('.htm');
}

/// Fetches [path] from the paired device and shows it: a web page in the
/// preview, text as code, anything else in the share sheet.
Future<void> openWorkspaceFile(
  BuildContext context,
  WidgetRef ref,
  String path,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  void say(String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));

  final name = path.split('/').last;
  final device = ref.read(codeDevicesProvider).activeDevice;
  if (device == null) return say('Pair Termux in Code mode to open $name');
  final client = ref.read(localBridgeClientProvider);
  try {
    final token =
        await ref.read(codeDevicesProvider.notifier).tokenForDevice(device.id);
    if (token == null || token.isEmpty) {
      return say('Pair ${device.name} again to open $name');
    }
    final file = await client.fetchArtifact(
      device: device,
      token: token,
      path: bridgePathFor(path, device.workspaceRoot),
    );
    if (!context.mounted) return;
    if (_isHtml(path)) {
      unawaited(navigator.push(MaterialPageRoute<void>(
        builder: (_) => HtmlPreviewPage(
          html: utf8.decode(file.bytes, allowMalformed: true),
        ),
      )));
    } else if (file.isTextLike) {
      unawaited(navigator.push(MaterialPageRoute<void>(
        builder: (_) => AppPage(
          title: name,
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: PocketCodeBlock(
              code: utf8.decode(file.bytes, allowMalformed: true),
              language: name.split('.').last.toLowerCase(),
              previewable: false,
            ),
          ),
        ),
      )));
    } else {
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(file.bytes, mimeType: file.mimeType)],
        fileNameOverrides: [name],
      ));
    }
  } on BridgeException catch (error) {
    say(switch (error.statusCode) {
      403 => "$name is outside the bridge's workspace folder",
      404 => '$name is no longer on ${device.name}',
      _ => error.message,
    });
  } on TimeoutException {
    say('Open Termux and try again');
  } on SocketException {
    say('Open Termux and try again');
  } on http.ClientException {
    say('Open Termux and try again');
  }
}

/// A file the reply made or changed, one tap from its preview.
class WorkspaceFileCard extends ConsumerStatefulWidget {
  const WorkspaceFileCard({super.key, required this.path});

  final String path;

  @override
  ConsumerState<WorkspaceFileCard> createState() => _WorkspaceFileCardState();
}

class _WorkspaceFileCardState extends ConsumerState<WorkspaceFileCard> {
  bool _opening = false;

  Future<void> _open() async {
    HapticFeedback.lightImpact();
    setState(() => _opening = true);
    try {
      await openWorkspaceFile(context, ref, widget.path);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final html = _isHtml(widget.path);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: GlassPanel(
          radius: 22,
          density: GlassDensity.regular,
          shadow: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
            child: Row(
              children: [
                AppIcon(
                  html
                      ? AppIcons.languageRounded
                      : AppIcons.descriptionOutlined,
                  size: 22,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.path.split('/').last,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PocketActionButton(
                  label: html ? 'Preview' : 'Open',
                  variant: PocketButtonVariant.secondary,
                  onPressed: _opening ? null : _open,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
