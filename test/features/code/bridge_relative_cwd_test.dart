import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/code/services/bridge_client.dart';

void main() {
  const root = '/data/data/com.termux/files/home/blorple_workspace';

  test('the workspace root itself becomes "."', () {
    expect(bridgeRelativeCwd(root, root), '.');
    expect(bridgeRelativeCwd('$root/', root), '.');
  });

  test('a folder inside the workspace is sent relative to it', () {
    expect(bridgeRelativeCwd('$root/app/src', root), 'app/src');
  });

  test('relative, empty and outside folders are left to the bridge', () {
    expect(bridgeRelativeCwd('app', root), 'app');
    expect(bridgeRelativeCwd('  ', root), isNull);
    expect(bridgeRelativeCwd(null, root), isNull);
    expect(bridgeRelativeCwd('/sdcard/x', root), '/sdcard/x');
    expect(bridgeRelativeCwd('${root}2/x', root), '${root}2/x');
    expect(bridgeRelativeCwd('/tmp/x', null), '/tmp/x');
  });
}
