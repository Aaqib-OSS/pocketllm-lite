import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../design_system/design_system.dart';
import '../../services/external_navigation_service.dart';
import '../../services/network_policy_service.dart';
import '../design_system/pocket_design_system.dart';
import 'pocket_markdown.dart';

/// The page as it is rendered: the model's HTML behind a content policy that
/// is read before any of it. Frames are never loaded. Under Strict Offline the
/// page gets no network and no scripts, because a content policy cannot stop a
/// script from reaching out over WebRTC.
String htmlPreviewDocument(String html, {required bool offline}) {
  final policy = offline
      ? "default-src 'none'; style-src 'unsafe-inline'; img-src data: blob:; "
          "font-src data:; media-src data: blob:; form-action 'none'"
      : "default-src https: data: blob: 'unsafe-inline' 'unsafe-eval'; "
          "frame-src 'none'; object-src 'none'; form-action 'none'";
  var body = html.replaceFirst(
    RegExp(r'^\s*<!doctype[^>]*>', caseSensitive: false),
    '',
  );
  if (offline) {
    // Resource hints resolve names regardless of the content policy.
    body = body.replaceAll(
      RegExp(
        r'<link\b[^>]*(dns-prefetch|preconnect)[^>]*>',
        caseSensitive: false,
      ),
      '',
    );
  }
  return '<!DOCTYPE html><meta charset="utf-8">'
      '<meta http-equiv="Content-Security-Policy" content="$policy">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '$body';
}

/// Serves one page to the phone's browser over loopback, at an unguessable
/// path. It stays up until the next page or until the app stops.
class HtmlPreviewServer {
  HtmlPreviewServer._();

  static HttpServer? _server;

  static Future<Uri> serve(String document) async {
    await close();
    final random = Random.secure();
    final token = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    server.listen((request) async {
      final response = request.response;
      try {
        if (request.uri.path == '/$token') {
          response.headers.contentType = ContentType.html;
          response.add(utf8.encode(document));
        } else {
          response.statusCode = HttpStatus.notFound;
        }
        await response.close();
      } on IOException {
        // The browser gave up on this request; the next one is unaffected.
      }
    });
    return Uri.parse('http://127.0.0.1:${server.port}/$token');
  }

  static Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
  }
}

enum _PreviewAction { reload, browser, share, copy }

class HtmlPreviewPage extends StatefulWidget {
  const HtmlPreviewPage({super.key, required this.html});

  final String html;

  @override
  State<HtmlPreviewPage> createState() => _HtmlPreviewPageState();
}

class _HtmlPreviewPageState extends State<HtmlPreviewPage> {
  final bool _offline = NetworkPolicyService().isStrictOfflineMode;
  late final String _document =
      htmlPreviewDocument(widget.html, offline: _offline);

  // No JavaScript channel is ever added: the page cannot call into the app.
  late final WebViewController _web = WebViewController()
    ..setJavaScriptMode(
      _offline ? JavaScriptMode.disabled : JavaScriptMode.unrestricted,
    )
    ..setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) =>
            request.url.startsWith('about:') || request.url.startsWith('data:')
                ? NavigationDecision.navigate
                : NavigationDecision.prevent,
      ),
    )
    ..loadHtmlString(_document);

  bool _showCode = false;

  Future<void> _run(_PreviewAction action) async {
    try {
      switch (action) {
        case _PreviewAction.reload:
          setState(() => _showCode = false);
          await _web.loadHtmlString(_document);
        case _PreviewAction.browser:
          await ExternalNavigationService().openHttpUrl(
            await HtmlPreviewServer.serve(_document),
            trigger: 'html_preview',
            infoSent: 'The page may load files from the web in your browser',
          );
        case _PreviewAction.share:
          await SharePlus.instance.share(
            ShareParams(
              files: [
                XFile.fromData(
                  utf8.encode(widget.html),
                  mimeType: 'text/html',
                ),
              ],
              fileNameOverrides: const ['preview.html'],
            ),
          );
        case _PreviewAction.copy:
          await Clipboard.setData(ClipboardData(text: widget.html));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Preview',
      actions: [
        GlassMenuButton<_PreviewAction>(
          tooltip: 'More',
          icon: const AppIcon(AppIcons.moreVertRounded),
          onSelected: _run,
          itemBuilder: (_) => [
            const GlassMenuItem(
              value: _PreviewAction.reload,
              label: 'Reload',
              leading: AppIcon(AppIcons.refreshRounded),
            ),
            // A browser would let the page leave the device.
            if (!_offline)
              const GlassMenuItem(
                value: _PreviewAction.browser,
                label: 'Open in browser',
                leading: AppIcon(AppIcons.openInNew),
              ),
            const GlassMenuItem(
              value: _PreviewAction.share,
              label: 'Share file',
              leading: AppIcon(AppIcons.iosShareRounded),
            ),
            const GlassMenuItem(
              value: _PreviewAction.copy,
              label: 'Copy code',
              leading: AppIcon(AppIcons.copyRounded),
            ),
          ],
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: PocketGlassSegmentedControl<bool>(
              options: const [
                PocketSegmentOption(value: false, label: 'Preview'),
                PocketSegmentOption(value: true, label: 'Code'),
              ],
              selected: _showCode,
              onChanged: (value) => setState(() => _showCode = value),
            ),
          ),
          if (_offline)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Scripts are off in Strict Offline',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _showCode ? 1 : 0,
              sizing: StackFit.expand,
              children: [
                WebViewWidget(controller: _web),
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: PocketCodeBlock(
                    code: widget.html,
                    language: 'html',
                    previewable: false,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
