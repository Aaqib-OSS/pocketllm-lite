import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/workspace_file_card.dart';

void main() {
  const root = '/data/data/com.termux/files/home/blorple_workspace';

  test('reads the path out of the links agents write', () {
    expect(
      workspaceFilePath('file://$root/liquid-glass.html'),
      '$root/liquid-glass.html',
    );
    expect(workspaceFilePath('$root/app.py:12'), '$root/app.py');
    expect(workspaceFilePath('site/index.html'), 'site/index.html');
    expect(
        workspaceFilePath('file:///tmp/my%20page.html'), '/tmp/my page.html');
  });

  test('leaves every other link alone', () {
    for (final href in [
      null,
      'https://example.com/index.html',
      'example.com',
      'mailto:someone@example.com',
      'skill://web',
      'citation://0',
      '#section',
      'file://server/share/a.html',
    ]) {
      expect(workspaceFilePath(href), isNull, reason: '$href');
    }
  });

  test('lists each linked file once', () {
    const reply =
        'I created [liquid-glass.html](file://$root/liquid-glass.html)'
        ' and [notes](notes.md). Docs: [MDN](https://developer.mozilla.org). '
        'Open [it](file://$root/liquid-glass.html). ![shot](shot.png)';
    expect(workspaceFileLinks(reply), ['$root/liquid-glass.html', 'notes.md']);
  });

  test('asks the bridge for a path inside its workspace folder', () {
    expect(bridgePathFor('$root/a/b.html', root), 'a/b.html');
    expect(bridgePathFor('$root/a.html', '$root/'), 'a.html');
    expect(bridgePathFor('/etc/hosts.txt', root), '/etc/hosts.txt');
    expect(bridgePathFor('${root}2/a.html', root), '${root}2/a.html');
  });
}
