import 'dart:io';

import 'package:blorple_phone_control/domain/phone_action.dart';
import 'package:blorple_phone_control/domain/phone_record.dart';
import 'package:blorple_phone_control/domain/phone_step.dart';
import 'package:blorple_phone_control/services/phone_history.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory folder;
  late File file;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('history');
    file = File('${folder.path}/history.json');
  });
  tearDown(() => folder.deleteSync(recursive: true));

  ProviderContainer open() {
    final container = ProviderContainer(
      overrides: [historyFileProvider.overrideWithValue(Future.value(file))],
    );
    addTearDown(container.dispose);
    return container;
  }

  PhoneRecord record(int minute, {String task = 'Set a timer'}) =>
      PhoneRecord(at: DateTime(2026, 1, 1, 0, minute), task: task);

  test('keeps a task with what was said and done', () async {
    final history = open().read(phoneHistoryProvider.notifier);
    final started = record(1);
    await history.put(started);
    await history.put(
      started.copyWith(
        entries: [
          PhoneEntry(PhoneEntryKind.said, 'Opening the clock'),
          PhoneEntry(PhoneEntryKind.opened, 'Clock'),
        ],
        steps: const [
          PhoneStep(
            PhoneAction(PhoneActionType.type, text: 'Rome', enter: true),
            say: 'Searching',
            app: 'com.clock',
            role: 'field',
            title: 'City',
          ),
        ],
        result: const PhoneTaskResult(PhoneTaskEnd.done, 'It runs'),
      ),
    );
    final [kept] = await open().read(phoneHistoryProvider.future);
    expect(kept.at, started.at);
    expect(kept.task, 'Set a timer');
    expect(kept.entries.map((e) => e.text), ['Opening the clock', 'Clock']);
    expect(kept.entries.last.kind, PhoneEntryKind.opened);
    expect(kept.result?.end, PhoneTaskEnd.done);
    expect(kept.result?.text, 'It runs');
    expect(
      kept.steps.single.toJson(),
      {
        'do': 'type',
        'text': 'Rome',
        'enter': true,
        'say': 'Searching',
        'app': 'com.clock',
        'role': 'field',
        'title': 'City',
      },
    );
  });

  test('never keeps a card number', () async {
    const card = '4111 1111 1111 1111';
    await open().read(phoneHistoryProvider.notifier).put(
          PhoneRecord(
            at: DateTime(2026),
            task: 'Type $card',
            entries: [PhoneEntry(PhoneEntryKind.typed, card)],
            result: const PhoneTaskResult(PhoneTaskEnd.done, card),
          ),
        );
    expect(await file.readAsString(), isNot(contains('1111 1111')));
  });

  test('has the newest first, a limit, and can be deleted', () async {
    final history = open().read(phoneHistoryProvider.notifier);
    for (var i = 0; i < PhoneHistory.most + 5; i++) {
      await history.put(record(i));
    }
    var kept = await open().read(phoneHistoryProvider.future);
    expect(kept, hasLength(PhoneHistory.most));
    expect(kept.first.at, record(PhoneHistory.most + 4).at);

    await history.remove(kept.first);
    kept = await open().read(phoneHistoryProvider.future);
    expect(kept.first.at, record(PhoneHistory.most + 3).at);

    await history.clear();
    expect(await open().read(phoneHistoryProvider.future), isEmpty);
  });

  test('writes only the running task for every line of it', () async {
    final history = open().read(phoneHistoryProvider.notifier);
    await history.put(
      record(1).copyWith(
        result: const PhoneTaskResult(PhoneTaskEnd.done, 'It runs'),
      ),
    );
    final running = record(2);
    await history.put(running);
    final all = await file.readAsString();
    await history.put(
      running.copyWith(entries: [PhoneEntry(PhoneEntryKind.opened, 'Clock')]),
    );
    expect(await file.readAsString(), all);

    // The app was closed in the middle of it.
    var kept = await open().read(phoneHistoryProvider.future);
    expect(kept.map((r) => r.entries.length), [1, 0]);

    // The next task leaves it as it was.
    final next = open().read(phoneHistoryProvider.notifier);
    await next.put(record(3));
    await next.put(record(3).copyWith(entries: running.entries));
    kept = await open().read(phoneHistoryProvider.future);
    expect(kept.map((r) => r.entries.length), [0, 1, 0]);

    await next.remove(kept.first);
    kept = await open().read(phoneHistoryProvider.future);
    expect(kept, hasLength(2));
  });

  test('starts again when the file is broken', () async {
    file.writeAsStringSync('[{"at":');
    final container = open();
    expect(await container.read(phoneHistoryProvider.future), isEmpty);
    await container.read(phoneHistoryProvider.notifier).put(record(1));
    expect(await open().read(phoneHistoryProvider.future), hasLength(1));
  });
}
