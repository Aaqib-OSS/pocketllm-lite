import 'dart:isolate';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/services/automation_isolate_bridge.dart';

const _quick = Duration(milliseconds: 50);

void main() {
  tearDown(() {
    IsolateNameServer.removePortNameMapping(AutomationIsolateBridge.uiPortName);
    IsolateNameServer.removePortNameMapping(
      AutomationIsolateBridge.backgroundPortName,
    );
  });

  test('a running app takes over the background check', () async {
    await AutomationIsolateBridge.claimForApp();
    final received = <String?>[];
    AutomationIsolateBridge.listen((id) async => received.add(id));

    expect(await AutomationIsolateBridge.handOffToApp('a1'), isTrue);
    expect(received, ['a1']);
  });

  test('with no app, or a dead one, the background job checks itself',
      () async {
    expect(
      await AutomationIsolateBridge.handOffToApp('a1', timeout: _quick),
      isFalse,
    );

    final dead = ReceivePort();
    IsolateNameServer.registerPortWithName(
      dead.sendPort,
      AutomationIsolateBridge.uiPortName,
    );
    dead.close();
    expect(
      await AutomationIsolateBridge.handOffToApp('a1', timeout: _quick),
      isFalse,
    );
  });

  test('a starting app waits for a running background check', () async {
    var finished = false;
    final check = AutomationIsolateBridge.whileBusy(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      finished = true;
    });

    await AutomationIsolateBridge.claimForApp();
    expect(finished, isTrue);
    await check;
  });
}
