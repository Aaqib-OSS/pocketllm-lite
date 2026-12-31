import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/widgets/html_preview.dart';

void main() {
  const page = '<!DOCTYPE html><html><body><script>1</script></body></html>';

  test('the content policy comes before anything the model wrote', () {
    final doc = htmlPreviewDocument(page, offline: true);

    expect(
      doc.indexOf('Content-Security-Policy'),
      lessThan(doc.indexOf('<html>')),
    );
    expect('<!DOCTYPE'.allMatches(doc), hasLength(1));
    expect(doc, contains("default-src 'none'"));
    expect(doc, isNot(contains('https:')));
    expect(doc, isNot(contains('script-src')));
    expect(
      htmlPreviewDocument(
        '<link rel="dns-prefetch" href="//x.example"><p>a</p>',
        offline: true,
      ),
      isNot(contains('x.example')),
    );
    final online = htmlPreviewDocument(page, offline: false);
    expect(online, contains("default-src https://cdn.jsdelivr.net"));
    // A bare scheme or a wildcard would let the page reach any site.
    expect(online, isNot(matches(RegExp(r'https:[\s;]|\*'))));
    expect(
      htmlPreviewDocument(
        '<link rel="preconnect" href="https://x.example"><p>a</p>',
        offline: false,
      ),
      isNot(contains('x.example')),
    );
    expect(online, contains("frame-src 'none'"));
    // Taken away before the page's own scripts can use it.
    expect(online, contains(htmlPreviewLock));
    expect(
      online.indexOf(htmlPreviewLock),
      lessThan(online.indexOf('<html>')),
    );
  });

  test('the browser gets the page only at its secret path', () async {
    final uri = await HtmlPreviewServer.serve('<p>hi</p>');
    final client = HttpClient();
    addTearDown(() async {
      client.close(force: true);
      await HtmlPreviewServer.close();
    });

    expect(uri.host, '127.0.0.1');
    final ok = await (await client.getUrl(uri)).close();
    expect(await ok.transform(utf8.decoder).join(), '<p>hi</p>');
    final other = await (await client.getUrl(uri.resolve('/x'))).close();
    expect(other.statusCode, HttpStatus.notFound);
  });
}
