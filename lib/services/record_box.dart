import 'package:hive_ce/hive_ce.dart';

import '../core/constants/app_constants.dart';

/// Values that are large or saved often, kept apart from the settings.
///
/// Memories and Code sessions are lists under one settings key. Here each item
/// is an entry of its own, so a change writes that item and not the list. The
/// reply being written has its own entry too, and saving it wakes nobody who
/// listens to settings.
class RecordBox {
  const RecordBox(this.box);

  final Box box;

  static const Set<String> _lists = {
    AppConstants.localMemoryRecordsKey,
    AppConstants.codeSessionsKey,
  };

  static const String _drafts = '${AppConstants.chatDraftsKey}/';

  static bool owns(String key) =>
      _lists.contains(key) || key == AppConstants.pendingReplyKey;

  /// The settings key that the entry [boxKey] belongs to.
  static String settingOf(String boxKey) => boxKey.split('/').first;

  dynamic read(String key) {
    if (!_lists.contains(key)) return box.get(key);
    final ids = box.get(key);
    if (ids is! List) return null;
    return [
      for (final id in ids)
        if (box.get('$key/$id') case final item?) item,
    ];
  }

  Future<void> write(String key, dynamic value) async {
    if (!_lists.contains(key) || value is! List) return box.put(key, value);
    final before = box.get(key);
    final ids = <String>[];
    final changed = <String, dynamic>{};
    for (final (index, item) in value.indexed) {
      final id =
          item is Map && item['id'] != null ? '${item['id']}' : '#$index';
      ids.add(id);
      // An item that did not change is the same object as last time.
      if (!identical(box.get('$key/$id'), item)) changed['$key/$id'] = item;
    }
    if (before is! List || !_same(before, ids)) changed[key] = ids;
    if (changed.isNotEmpty) await box.putAll(changed);
    if (before is List) {
      final gone = before.toSet().difference(ids.toSet());
      if (gone.isNotEmpty) {
        await box.deleteAll([for (final id in gone) '$key/$id']);
      }
    }
  }

  static bool _same(List<dynamic> a, List<dynamic> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> delete(String key) async {
    final ids = _lists.contains(key) ? box.get(key) : null;
    await box.deleteAll([
      key,
      if (ids is List)
        for (final id in ids) '$key/$id',
    ]);
  }

  String? draft(String chatId) => box.get('$_drafts$chatId') as String?;

  Future<void> saveDraft(String chatId, String draft) async {
    if (box.get('$_drafts$chatId') != draft) {
      await box.put('$_drafts$chatId', draft);
    }
  }

  Future<void> deleteDraft(String chatId) async {
    if (box.containsKey('$_drafts$chatId')) {
      await box.delete('$_drafts$chatId');
    }
  }

  Future<void> clearDrafts() => box.deleteAll([
        for (final key in box.keys)
          if ('$key'.startsWith(_drafts)) key,
      ]);

  /// Takes over what earlier versions kept in [settings]. Each value is
  /// removed there only after it is saved here.
  Future<void> takeOver(Box settings) async {
    for (final key in [..._lists, AppConstants.pendingReplyKey]) {
      final value = settings.get(key);
      if (value == null) continue;
      if (box.get(key) == null) await write(key, value);
      await box.flush();
      await settings.delete(key);
    }
    final drafts = settings.get(AppConstants.chatDraftsKey);
    if (drafts is Map) {
      await box.putAll({
        for (final MapEntry(:key, :value) in drafts.entries)
          '$_drafts$key': '$value',
      });
      await box.flush();
      await settings.delete(AppConstants.chatDraftsKey);
    }
  }
}
