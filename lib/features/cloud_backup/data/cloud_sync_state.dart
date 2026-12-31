import 'package:hive_ce/hive.dart';
import 'package:uuid/uuid.dart';

import 'cloud_item.dart';

/// What this phone knew about an item at the last sync.
class CloudItemState {
  const CloudItemState({
    required this.hash,
    required this.rev,
    this.parts = const [],
    this.absent = false,
  });

  /// The local fingerprint then. Empty means "upload it again".
  final String hash;

  /// The backup's version number then.
  final int rev;

  /// Fingerprints of the parts, so only changed messages are sent.
  final List<String> parts;

  /// In the backup but not on this phone, for example written by a newer app
  /// version. Never treated as deleted here.
  final bool absent;

  Map<String, Object> toMap() => {
        'h': hash,
        'r': rev,
        if (parts.isNotEmpty) 'p': parts,
        if (absent) 'x': true,
      };

  static CloudItemState fromMap(Map<dynamic, dynamic> map) => CloudItemState(
        hash: map['h'] as String,
        rev: map['r'] as int,
        parts: (map['p'] as List?)?.cast<String>() ?? const [],
        absent: map['x'] == true,
      );
}

/// Sync bookkeeping, saved after every step so a stopped sync carries on.
class CloudSyncState {
  CloudSyncState(this._box);

  final Box _box;

  static const boxName = 'cloud_sync_v1';
  static const maxJobs = 50;

  static Future<CloudSyncState> open() async =>
      CloudSyncState(await Hive.openBox(boxName));

  String get deviceId {
    final saved = _box.get('deviceId');
    if (saved is String) return saved;
    final created = const Uuid().v4();
    _box.put('deviceId', created);
    return created;
  }

  /// The project and user the bookkeeping belongs to.
  String? get account => _box.get('account') as String?;

  /// Starts fresh when [account] is not the one used before.
  Future<void> bind(String account) async {
    if (this.account == account) return;
    await reset();
    await _box.put('account', account);
  }

  /// Forgets what was synced; the next sync compares everything again.
  Future<void> reset() async {
    final keep = {'deviceId', 'auto'};
    await _box.deleteAll(
      _box.keys.where((key) => !keep.contains(key)).toList(),
    );
  }

  bool get automatic => _box.get('auto') != false;
  Future<void> setAutomatic(bool value) => _box.put('auto', value);

  DateTime? get lastSync => DateTime.tryParse('${_box.get('lastSync')}');
  Future<void> setLastSync(DateTime value) =>
      _box.put('lastSync', value.toUtc().toIso8601String());

  /// Whether Supabase ended the login, not the user. Saved, because a restart
  /// would otherwise look the same as signing out on purpose.
  bool get loginEnded => _box.get('loginEnded') == true;
  Future<void> setLoginEnded(bool value) => _box.put('loginEnded', value);

  /// The problem the user was already told about, until a backup works again.
  String? get noticed => _box.get('noticed') as String?;
  Future<void> setNoticed(String? kind) => _box.put('noticed', kind);

  int cursor(String table) => _box.get('cursor/$table') as int? ?? 0;
  Future<void> setCursor(String table, int rev) =>
      _box.put('cursor/$table', rev);

  static String _key(String table, String id) {
    // Hive keys hold at most 255 characters.
    final key = 'item/$table/$id';
    if (key.length > 200) return 'item/$table/#${hashText(id)}';
    return key;
  }

  CloudItemState? item(String table, String id) {
    final raw = _box.get(_key(table, id));
    return raw is Map ? CloudItemState.fromMap(raw) : null;
  }

  Future<void> setItem(String table, String id, CloudItemState value) =>
      _box.put(_key(table, id), {...value.toMap(), 'id': id});

  Future<void> removeItem(String table, String id) =>
      _box.delete(_key(table, id));

  Map<String, CloudItemState> itemsOf(String table) {
    final prefix = 'item/$table/';
    return {
      for (final key in _box.keys)
        if (key is String && key.startsWith(prefix))
          (_box.get(key) as Map)['id'] as String:
              CloudItemState.fromMap(_box.get(key) as Map),
    };
  }

  /// Past sync runs, newest last, by job id.
  Map<String, Map<String, dynamic>> get jobs => {
        for (final entry in (_box.get('jobs') as Map? ?? const {}).entries)
          '${entry.key}': Map<String, dynamic>.from(entry.value as Map),
      };

  Future<void> saveJob(Map<String, dynamic> job) async {
    final all = jobs..[job['id'] as String] = job;
    while (all.length > maxJobs) {
      all.remove(all.keys.first);
    }
    await _box.put('jobs', all);
  }
}
