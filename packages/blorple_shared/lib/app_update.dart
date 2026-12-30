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

  /// One for every phone, and smaller ones for one kind of processor.
  static final _apk = RegExp(
    r'^blorple-phone-control-(\d+\.\d+\.\d+)(?:-([a-z][a-z0-9_-]+))?\.apk$',
  );
  static final _digest = RegExp(r'^sha256:([0-9a-f]{64})$');

  /// The newest version in [release] (GitHub's JSON) that is above [current]
  /// and can be checked after the download, for the processor [abi] if there
  /// is one.
  static AppUpdate? find(
    Map<String, Object?> release,
    String current, {
    String? abi,
  }) {
    AppUpdate? newest;
    var fits = false;
    for (final asset in release['assets'] as List? ?? const []) {
      if (asset
          case {
            'name': final String name,
            'browser_download_url': final String url,
            'digest': final String digest,
          }) {
        final apk = _apk.firstMatch(name);
        final version = apk?.group(1);
        final only = apk?.group(2);
        final sha256 = _digest.firstMatch(digest)?.group(1);
        final uri = Uri.parse(url);
        if (version == null ||
            sha256 == null ||
            uri.scheme != 'https' ||
            uri.host != 'github.com' ||
            only != null && only != abi) {
          continue;
        }
        final better = version == newest?.version && only != null && !fits;
        if (!better && !isNewer(version, newest?.version ?? current)) continue;
        fits = only != null;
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
