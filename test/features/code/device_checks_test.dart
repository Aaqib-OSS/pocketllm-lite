import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _Storage extends StorageService {
  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      key == AppConstants.codeDevicesKey
          ? [
              {'id': 'd1', 'name': 'Laptop', 'host': '127.0.0.1', 'port': 8765},
            ]
          : defaultValue;
}

class _Devices extends CodeDevicesNotifier {
  int checks = 0;

  @override
  Future<void> refreshAll() async => checks++;

  void work(BridgeJobInfo job) => state = state.copyWith(jobs: [job]);
}

void main() {
  late _Devices devices;
  late ProviderContainer container;

  Future<void> start(WidgetTester tester) async {
    devices = _Devices();
    container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(_Storage()),
        codeDevicesProvider.overrideWith(() => devices),
      ],
    );
    expect(container.read(codeDevicesProvider).devices, hasLength(1));
    await tester.pump();
    expect(devices.checks, 1, reason: 'one look at the start');
  }

  testWidgets('devices are checked once a minute while Code is closed',
      (tester) async {
    await start(tester);
    await tester.pump(const Duration(minutes: 5));
    expect(devices.checks, 1 + 5);
    container.dispose();
  });

  testWidgets('an open Code screen checks at once and every 12 seconds',
      (tester) async {
    await start(tester);
    await tester.pump(const Duration(seconds: 30));
    final screen = container.listen(codeDevicesLiveProvider, (_, __) {});
    await tester.pump();
    expect(devices.checks, 2);
    await tester.pump(const Duration(seconds: 60));
    expect(devices.checks, 2 + 5);
    screen.close();
    await tester.pump();
    await tester.pump(const Duration(minutes: 1));
    expect(devices.checks, 2 + 5 + 1);
    container.dispose();
  });

  testWidgets('in the background only a running job is followed',
      (tester) async {
    await start(tester);
    addTearDown(
      () => tester.binding
          .handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    for (final phase in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(phase);
    }
    await tester.pump(const Duration(minutes: 5));
    expect(devices.checks, 1);
    devices.work(
      BridgeJobInfo(
        id: 'j',
        deviceId: 'd1',
        deviceName: 'Laptop',
        backend: ShellBackendType.termux,
        title: 'Build',
        command: 'make',
        sessionId: 's',
        ownerType: 'user',
        ownerId: 'u',
        cwd: '/',
        status: 'running',
        startedAt: DateTime.utc(2026),
        durationMs: 0,
      ),
    );
    await tester.pump(const Duration(minutes: 1));
    expect(devices.checks, 1 + 5);
    container.dispose();
  });
}
