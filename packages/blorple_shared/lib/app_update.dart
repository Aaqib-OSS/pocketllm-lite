/// A version of the Phone Control app on GitHub.
class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.url,
    required this.sha256,
  });

  final String version;
  final Uri url;
  final String sha256;

  static final _apk = RegExp(r'^blorple-phone-control-(\d+\.\d+\.\d+)\.apk$');
  static final _digest = RegExp(r'^sha256:([0-9a-f]{64})$');

  /// The newest version in [release] (GitHub's JSON) that is above [current]
  /// and can be checked after the download.
  static AppUpdate? find(Map<String, Object?> release, String current) {
    AppUpdate? newest;
    for (final asset in release['assets'] as List? ?? const []) {
      if (asset
          case {
            'name': final String name,
            'browser_download_url': final String url,
            'digest': final String digest,
          }) {
        final version = _apk.firstMatch(name)?.group(1);
        final sha256 = _digest.firstMatch(digest)?.group(1);
        final uri = Uri.parse(url);
        if (version == null ||
            sha256 == null ||
            uri.scheme != 'https' ||
            uri.host != 'github.com' ||
            !isNewer(version, newest?.version ?? current)) {
          continue;
        }
        newest = AppUpdate(version: version, url: uri, sha256: sha256);
      }
    }
    return newest;
  }

  static bool isNewer(String version, String than) {
    List<int> parts(String text) => [
          for (final part in text.split('.')) int.tryParse(part) ?? 0,
        ];
    final a = parts(version);
    final b = parts(than);
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }
}
