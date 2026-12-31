import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/widgets/html_preview.dart';

void main() {
  const page = '<!DOCTYPE html><html><body><script>1</script></body></html>';

  test('a page reaches only the library hosts, from inside a sandbox', () {
    final online = htmlPreviewPolicy(offline: false);

    // Its own frames are strangers to it, so it can't use what is in them.
    expect(online, startsWith('sandbox allow-scripts allow-forms'));
    expect(online, isNot(contains('allow-same-origin')));
    expect(online, isNot(contains('allow-popups')));
    expect(online, isNot(contains('allow-top-navigation')));
    expect(online, contains('default-src https://cdn.jsdelivr.net'));
    // A bare scheme or a wildcard would let the page reach any site.
    expect(online, isNot(matches(RegExp(r'https:[\s;]|\*'))));
    expect(online, contains("frame-src 'none'"));
  });

  test('a frame filled from a javascript: address is refused', () {
    // WebRTC is still there in such a frame, and it can send data out.
    expect(
      htmlPreviewPolicy(offline: false),
      contains("require-trusted-types-for 'script'"),
    );
    expect(htmlPreviewLock, contains("sink === 'Location href' ? null : text"));
  });

  test('under Strict Offline a page has no network and no scripts', () {
    final policy = htmlPreviewPolicy(offline: true);

    expect(policy, startsWith("sandbox; default-src 'none'"));
    expect(policy, isNot(contains('https:')));
    expect(policy, isNot(contains('script')));
    for (final hint in [
      '<link rel="dns-prefetch" href="//x.example">',
      '<LINK title=">" rel="pre&#99;onnect" href="//x.example">',
      '<iframe srcdoc="&lt;link rel=preconnect href=//x.example>">',
    ]) {
      expect(
        htmlPreviewDocument('$hint<p>a</p>', offline: true),
        isNot(matches(RegExp('<(link|iframe)', caseSensitive: false))),
        reason: hint,
      );
    }
  });

  test('WebRTC is taken away before the first script of the page', () {
    final doc = htmlPreviewDocument(page, offline: false);

    expect('<!DOCTYPE'.allMatches(doc), hasLength(1));
    expect(
      doc.indexOf(htmlPreviewLock),
      inExclusiveRange(0, doc.indexOf('<html>')),
    );
    expect(
      htmlPreviewDocument(
        '<link rel="preconnect" href="https://x.example"><p>a</p>',
        offline: false,
      ),
      isNot(contains('x.example')),
    );
  });

  test('a page is served only at its secret path, and only while open',
      () async {
    final uri = await HtmlPreviewServer.serve('<p>hi</p>', offline: true);
    final other = await HtmlPreviewServer.serve('<p>two</p>', offline: false);
    final client = HttpClient();
    addTearDown(() async {
      client.close(force: true);
      await HtmlPreviewServer.close();
    });
    Future<HttpClientResponse> get(Uri uri) async =>
        (await client.getUrl(uri)).close();

    expect(uri.host, '127.0.0.1');
    final first = await get(uri);
    expect(await first.transform(utf8.decoder).join(), contains('<p>hi</p>'));
    expect(
      first.headers.value('content-security-policy'),
      htmlPreviewPolicy(offline: true),
    );
    expect(
      (await get(other)).headers.value('content-security-policy'),
      htmlPreviewPolicy(offline: false),
    );
    expect((await get(uri.resolve('/x'))).statusCode, HttpStatus.notFound);

    HtmlPreviewServer.remove(uri);
    expect((await get(uri)).statusCode, HttpStatus.notFound);
    expect((await get(other)).statusCode, HttpStatus.ok);
  });
}
