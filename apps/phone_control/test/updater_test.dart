import 'package:blorple_shared/app_update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, Object?> apk(
    String version, {
    String? digest,
    String host = 'github.com',
    String? abi,
  }) =>
      {
        'name':
            'blorple-phone-control-$version${abi == null ? '' : '-$abi'}.apk',
        'browser_download_url':
            'https://$host/a/$version${abi == null ? '' : '-$abi'}.apk',
        'digest': digest ?? 'sha256:${'a' * 64}',
      };
  AppUpdate? find(List<Object?> assets) =>
      AppUpdate.find({'assets': assets}, '1.0.9');

  test('takes the newest version above the installed one', () {
    final update = find([apk('1.0.8'), apk('1.0.10'), apk('1.0.11')]);
    expect(update?.version, '1.0.11');
    expect(update?.sha256, 'a' * 64);
    expect(find([apk('1.0.9')]), isNull);
    expect(find([]), isNull);
  });

  test('takes the smaller file for this processor when there is one', () {
    final assets = [
      apk('1.1.0'),
      apk('1.1.0', abi: 'arm64-v8a'),
      apk('1.1.0', abi: 'x86_64'),
    ];
    String? url(List<Object?> assets, String? abi) =>
        AppUpdate.find({'assets': assets}, '1.0.9', abi: abi)?.url.path;
    for (final list in [assets, assets.reversed.toList()]) {
      expect(url(list, 'arm64-v8a'), '/a/1.1.0-arm64-v8a.apk');
      expect(url(list, 'armeabi-v7a'), '/a/1.1.0.apk');
      expect(url(list, null), '/a/1.1.0.apk');
    }
    // A newer version for every phone beats an older one for this phone.
    expect(url([...assets, apk('1.2.0')], 'arm64-v8a'), '/a/1.2.0.apk');
  });

  test('skips files that cannot be checked or come from elsewhere', () {
    expect(find([apk('2.0.0', digest: '')]), isNull);
    expect(find([apk('2.0.0', host: 'example.com')]), isNull);
    expect(
      find([
        {'name': 'SHA256SUMS.txt'},
      ]),
      isNull,
    );
  });
}
