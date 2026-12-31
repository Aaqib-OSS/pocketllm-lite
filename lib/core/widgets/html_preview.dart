import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../design_system/design_system.dart';
import '../../services/external_navigation_service.dart';
import '../../services/network_policy_service.dart';
import '../design_system/pocket_design_system.dart';
import 'pocket_markdown.dart';

/// The only places a preview may load from: the public libraries and fonts
/// that generated pages are built with. A page can hold words from the chat,
/// and any other address could collect them.
const htmlPreviewHosts = [
  'https://cdn.jsdelivr.net',
  'https://cdnjs.cloudflare.com',
  'https://unpkg.com',
  'https://code.jquery.com',
  'https://cdn.tailwindcss.com',
  'https://fonts.googleapis.com',
  'https://fonts.gstatic.com',
];

/// Takes WebRTC away, because no content policy can stop it from sending data
/// out.
///
/// It does not run in a frame filled from a `javascript:` address, so
/// [htmlPreviewPolicy] asks the policy made here about every such address, and
/// the answer is no. Everything else a page does with text stays allowed.
const htmlPreviewLock = '''
(() => {
  for (const name of ['RTCPeerConnection', 'webkitRTCPeerConnection']) {
    delete window[name];
  }
  // The page's own document gets this script twice.
  if (trustedTypes.defaultPolicy) return;
  trustedTypes.createPolicy('default', {
    createHTML: (text) => text,
    createScriptURL: (text) => text,
    createScript: (text, _, sink) => sink === 'Location href' ? null : text,
  });
})();
''';

/// The rules a page runs under. They are sent as a header, which the page can't
/// change. Online it reaches [htmlPreviewHosts] only. Under Strict Offline it
/// gets no network and no scripts, because no policy can stop a script from
/// reaching out over WebRTC.
///
/// The sandbox makes every frame the page creates a stranger to it. Without
/// that, the page could take WebRTC back from an empty frame, where
/// [htmlPreviewLock] does not run. It also stops new windows.
String htmlPreviewPolicy({required bool offline}) => offline
    ? "sandbox; default-src 'none'; style-src 'unsafe-inline'; "
        "img-src data: blob:; font-src data:; media-src data: blob:; "
        "form-action 'none'"
    : 'sandbox allow-scripts allow-forms allow-modals; '
        "default-src ${htmlPreviewHosts.join(' ')} data: blob: "
        "'unsafe-inline' 'unsafe-eval'; "
        "frame-src 'none'; object-src 'none'; form-action 'none'; "
        "require-trusted-types-for 'script'";

/// The page as it is rendered. Hints that open a connection early don't follow
/// the policy, so they are taken out. Without scripts nothing can add them
/// again; a script still can, which gives away the host name it chose.
String htmlPreviewDocument(String html, {required bool offline}) {
  final page = html.replaceFirst(
      RegExp(r'^\s*<!doctype[^>]*>', caseSensitive: false), '');
  final body = offline
      // Neither has a use offline, and a frame could carry a hint inside.
      ? page.replaceAllMapped(
          RegExp('<(link|iframe)', caseSensitive: false),
          (match) => '<x-${match[1]}',
        )
      : page.replaceAll(
          RegExp(
            r'<link\b[^>]*(dns-prefetch|preconnect|prerender)[^>]*>',
            caseSensitive: false,
          ),
          '',
        );
  return '<!DOCTYPE html><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '${offline ? '' : '<script>$htmlPreviewLock</script>'}'
      '$body';
}

/// Serves pages over loopback, each at an unguessable path, because only a
/// server can send [htmlPreviewPolicy] as a header.
class HtmlPreviewServer {
  HtmlPreviewServer._();

  static Future<HttpServer>? _server;
  static final _pages = <String, ({String html, bool offline})>{};

  /// Puts [html] at a new address, until [remove] or until the app stops.
  static Future<Uri> serve(String html, {required bool offline}) async {
    final HttpServer server;
    try {
      server = await (_server ??= _start());
    } on IOException {
      _server = null;
      rethrow;
    }
    final random = Random.secure();
    final token = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    _pages['/$token'] = (html: html, offline: offline);
    return Uri.parse('http://127.0.0.1:${server.port}/$token');
  }

  static void remove(Uri page) => _pages.remove(page.path);

  static Future<HttpServer> _start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      final page = _pages[request.uri.path];
      try {
        if (page != null) {
          response.headers
            ..contentType = ContentType.html
            ..set('Cache-Control', 'no-store')
            ..set('Referrer-Policy', 'no-referrer')
            ..set('X-DNS-Prefetch-Control', 'off')
            ..set(
              'Content-Security-Policy',
              htmlPreviewPolicy(offline: page.offline),
            );
          response.add(
            utf8.encode(htmlPreviewDocument(page.html, offline: page.offline)),
          );
        } else {
          response.statusCode = HttpStatus.notFound;
        }
        await response.close();
      } on IOException {
        // The browser gave up on this request; the next one is unaffected.
      }
    });
    return server;
  }

  @visibleForTesting
  static Future<void> close() async {
    _pages.clear();
    await (await _server)?.close(force: true);
    _server = null;
  }
}

const _previewChannel = MethodChannel('pocketllm_lite/preview');

/// One page in a web view, with no way back into the app: no JavaScript channel
/// is ever added, and links do not leave the page.
class _Preview {
  _Preview(this._html, {required this.offline}) {
    web.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) =>
            request.url.split('#').first == '$_page' ||
                    request.url.startsWith('about:')
                ? NavigationDecision.navigate
                : NavigationDecision.prevent,
      ),
    );
    unawaited(_open());
  }

  final String _html;
  final bool offline;
  final web = WebViewController();
  Uri? _page;
  bool _closed = false;

  /// Scripts run only when [htmlPreviewLock] is in place for every frame the
  /// page makes. The copy inside the document covers the page alone.
  Future<void> _open() async {
    var locked = false;
    if (web.platform case final AndroidWebViewController android
        when !offline) {
      try {
        locked = await _previewChannel.invokeMethod<bool>('lock', {
              'webView': android.webViewIdentifier,
              'script': htmlPreviewLock,
            }) ??
            false;
      } on PlatformException catch (error) {
        debugPrint('Preview runs without scripts: $error');
      } on MissingPluginException {
        // Tests have no Android side.
      }
    }
    await web.setJavaScriptMode(
      locked ? JavaScriptMode.unrestricted : JavaScriptMode.disabled,
    );
    await load();
  }

  Future<void> load() async {
    try {
      final page =
          _page ??= await HtmlPreviewServer.serve(_html, offline: offline);
      if (_closed) return HtmlPreviewServer.remove(page);
      await web.loadRequest(page);
    } on IOException catch (error) {
      debugPrint('Preview could not be served: $error');
    }
  }

  void close() {
    _closed = true;
    if (_page case final page?) HtmlPreviewServer.remove(page);
  }
}

/// The page in place, inside a message.
class HtmlInlinePreview extends StatefulWidget {
  const HtmlInlinePreview({super.key, required this.html});

  final String html;

  @override
  State<HtmlInlinePreview> createState() => _HtmlInlinePreviewState();
}

class _HtmlInlinePreviewState extends State<HtmlInlinePreview> {
  late final _preview = _Preview(
    widget.html,
    offline: NetworkPolicyService().isStrictOfflineMode,
  );

  @override
  void dispose() {
    _preview.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 320,
        child: WebViewWidget(controller: _preview.web),
      );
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
  late final _preview = _Preview(widget.html, offline: _offline);

  bool _showCode = false;

  @override
  void dispose() {
    _preview.close();
    super.dispose();
  }

  Future<void> _run(_PreviewAction action) async {
    try {
      switch (action) {
        case _PreviewAction.reload:
          setState(() => _showCode = false);
          await _preview.load();
        case _PreviewAction.browser:
          await ExternalNavigationService().openHttpUrl(
            await HtmlPreviewServer.serve(widget.html, offline: false),
            trigger: 'html_preview',
            infoSent: 'The page may load public libraries and fonts',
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
                WebViewWidget(controller: _preview.web),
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
