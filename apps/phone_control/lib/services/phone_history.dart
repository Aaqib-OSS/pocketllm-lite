import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/phone_record.dart';

/// Where the history is kept: this app's own folder, which no other app can
/// read and Android does not back up.
final historyFileProvider = Provider<Future<File>>(
  (ref) async =>
      File('${(await getApplicationSupportDirectory()).path}/history.json'),
);

/// The last tasks, the newest first.
class PhoneHistory extends AsyncNotifier<List<PhoneRecord>> {
  static const most = 100;

  /// Writes happen one after the other, so that the last one wins.
  Future<void> _writing = Future.value();

  @override
  Future<List<PhoneRecord>> build() async {
    final file = await ref.read(historyFileProvider);
    try {
      final records = [
        for (final record in jsonDecode(await file.readAsString()) as List)
          PhoneRecord.fromJson(record as Map<String, Object?>),
      ];
      final last = await _lastTask(file);
      return [
        for (final record in records)
          record.at == last?.at && record.result == null ? last! : record,
      ];
    } on PathNotFoundException {
      return const []; // Nothing was kept yet.
    } on Exception catch (e) {
      debugPrint('The history cannot be read: $e');
      return const [];
    }
  }

  /// The lines of the task that runs, which come one by one, are kept apart:
  /// writing everything again for each of them takes long.
  static File _taskFile(File file) => File('${file.path}.task');

  Future<PhoneRecord?> _lastTask(File file) async {
    try {
      final json = jsonDecode(await _taskFile(file).readAsString());
      return PhoneRecord.fromJson(json as Map<String, Object?>);
    } on Object {
      return null; // There is none, or it was only half written.
    }
  }

  /// The running task that is already in the file with all of them.
  DateTime? _running;

  /// Keeps [record], in place of the one with the same time.
  Future<void> put(PhoneRecord record) async {
    final records = [
      record,
      for (final other in await future)
        if (other.at != record.at) other,
    ].take(most).toList();
    if (record.result != null || record.at != _running) {
      _running = record.at;
      return _set(records);
    }
    state = AsyncData(records);
    return _write((file) => _taskFile(file).writeAsString(jsonEncode(record)));
  }

  Future<void> remove(PhoneRecord record) async => _set([
        for (final other in await future)
          if (other.at != record.at) other,
      ]);

  Future<void> clear() => _set(const []);

  Future<void> _set(List<PhoneRecord> records) {
    state = AsyncData(records);
    return _write((file) async {
      // Written beside it first: a half written file would lose everything.
      final fresh = File('${file.path}.new');
      await fresh.writeAsString(jsonEncode(records), flush: true);
      await fresh.rename(file.path);
      final task = _taskFile(file);
      if (await task.exists()) await task.delete();
    });
  }

  Future<void> _write(Future<void> Function(File file) write) =>
      _writing = _writing.then((_) async {
        try {
          await write(await ref.read(historyFileProvider));
        } on FileSystemException catch (e) {
          debugPrint('The history cannot be saved: $e');
        }
      });
}

final phoneHistoryProvider =
    AsyncNotifierProvider<PhoneHistory, List<PhoneRecord>>(PhoneHistory.new);
