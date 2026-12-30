import 'package:blorple_shared/app_update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, Object?> apk(
    String version, {
    String? digest,
    String host = 'github.com',
  }) =>
      {
        'name': 'blorple-phone-control-$version.apk',
        'browser_download_url': 'https://$host/a/$version.apk',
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
