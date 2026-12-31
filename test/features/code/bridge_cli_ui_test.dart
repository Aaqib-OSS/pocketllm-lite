import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/code/domain/code_models.dart';
import 'package:pocketllm_lite/features/code/presentation/widgets/device_setup_sheet.dart';
import 'package:pocketllm_lite/features/code/providers/code_providers.dart';
import 'package:pocketllm_lite/features/code/services/bridge_pairing_service.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';

class _TestDevicesNotifier extends CodeDevicesNotifier {
  _TestDevicesNotifier(this._initial);

  final CodeDevicesState _initial;

  @override
  CodeDevicesState build() => _initial;

  @override
  Future<void> refreshAll() async {}

  @override
  Future<void> refreshDevice(String deviceId) async {}
}

class _FakeBridgePairingChannel extends BridgePairingChannel {
  int openTermuxCalls = 0;

  @override
  Future<bool> openTermux() async {
    openTermuxCalls++;
    return true;
  }

  @override
  Future<bool> isTermuxInstalled() async => true;
}

void main() {
  group('BridgeDevice version and update helpers', () {
    test(
        'pre-1.3.0 bridges point to setup command and keep cloud agents working on 1.2.2+',
        () {
      const v121 = BridgeDevice(
        id: 'd1',
        name: 'Termux',
        backend: ShellBackendType.termux,
        isConnected: true,
        supportsAgentRelay: true,
        bridgeVersion: '1.2.1',
      );
      expect(v121.needsBridgeUpdate, isTrue);
      expect(v121.hasBridgeUpdate(), isTrue);
      expect(v121.supportsBlorpleCli, isFalse);
      expect(bridgeUpdateCommandFor(v121), blorpleSetupCommand);

      const v123 = BridgeDevice(
        id: 'd2',
        name: 'Termux',
        backend: ShellBackendType.termux,
        isConnected: true,
        supportsAgentRelay: true,
        bridgeVersion: '1.2.3',
      );
      expect(v123.needsBridgeUpdate, isFalse);
      expect(v123.hasBridgeUpdate(), isTrue);
      expect(v123.supportsBlorpleCli, isFalse);
      expect(bridgeUpdateCommandFor(v123), blorpleSetupCommand);
    });

    test('v1.3.0+ bridges use blorple update when an update is available', () {
      const v130 = BridgeDevice(
        id: 'd3',
        name: 'Termux',
        backend: ShellBackendType.termux,
        isConnected: true,
        supportsAgentRelay: true,
        bridgeVersion: BridgeDevice.latestBridgeVersion,
      );
      expect(v130.supportsBlorpleCli, isTrue);
      expect(v130.hasBridgeUpdate(), isFalse);
      expect(v130.hasBridgeUpdate(targetVersion: '99.0.0'), isTrue);
      expect(bridgeUpdateCommandFor(v130), blorpleUpdateCommand);

      const offline = BridgeDevice(
        id: 'd4',
        name: 'Termux',
        backend: ShellBackendType.termux,
        isConnected: false,
        bridgeVersion: '1.2.3',
      );
      expect(offline.hasBridgeUpdate(), isFalse);
      expect(offline.mayFailToStart, isTrue);
    });

    test('Termux before 1.5.2 gets the setup command, a computer does not', () {
      BridgeDevice bridge(
        ShellBackendType backend,
        String version, {
        bool connected = true,
      }) =>
          BridgeDevice(
            id: 'd',
            name: 'd',
            backend: backend,
            isConnected: connected,
            supportsAgentRelay: true,
            bridgeVersion: version,
          );
      final broken = bridge(ShellBackendType.termux, '1.5.1');
      expect(broken.hasBridgeUpdate(), isTrue);
      expect(bridgeUpdateCommandFor(broken), blorpleSetupCommand);
      for (final backend in ShellBackendType.values) {
        final old = bridge(backend, '1.5.1');
        final fixed = bridge(backend, '1.5.2');
        expect(bridgeUpdateCommandFor(fixed), blorpleUpdateCommand);
        expect(old.mayFailToStart, isFalse);
        if (backend != ShellBackendType.termux) {
          expect(bridgeUpdateCommandFor(old), blorpleUpdateCommand);
          expect(bridge(backend, '1.5.1', connected: false).mayFailToStart,
              isFalse);
        }
      }
      expect(
        bridge(ShellBackendType.termux, '1.5.1', connected: false)
            .mayFailToStart,
        isTrue,
      );
      expect(
        bridge(ShellBackendType.termux, '1.5.2', connected: false)
            .mayFailToStart,
        isFalse,
      );
    });
  });

  group('DevicePickerSheetContent Phase 4 controls', () {
    String? copiedText;

    setUp(() {
      copiedText = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map?;
          copiedText = args?['text'] as String?;
        }
        return null;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    testWidgets(
      'offline Termux device card shows Start bridge, copies `blorple start`, and opens Termux',
      (tester) async {
        const offlineDevice = BridgeDevice(
          id: 'dev_offline',
          name: 'Termux · This phone',
          backend: ShellBackendType.termux,
          isConnected: false,
        );
        final pairing = _FakeBridgePairingChannel();
        addTearDown(pairing.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              codeDevicesProvider.overrideWith(
                () => _TestDevicesNotifier(
                  const CodeDevicesState(
                    devices: [offlineDevice],
                    activeDeviceId: 'dev_offline',
                  ),
                ),
              ),
              bridgePairingChannelProvider.overrideWithValue(pairing),
            ],
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: DevicePickerSheetContent(
                  selectedDeviceId: 'dev_offline',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final startBtn = find.text('Start bridge');
        expect(startBtn, findsOneWidget);

        await tester.tap(startBtn);
        await tester.pumpAndSettle();

        expect(copiedText, blorpleStartCommand);
        expect(pairing.openTermuxCalls, 1);
      },
    );

    testWidgets(
      'connected pre-1.3.0 bridge points to setup command; connected 1.3.0+ older bridge shows `blorple update`',
      (tester) async {
        const oldBridge = BridgeDevice(
          id: 'dev_123',
          name: 'Old Termux',
          backend: ShellBackendType.termux,
          isConnected: true,
          supportsAgentRelay: true,
          bridgeVersion: '1.2.3',
        );
        const modernBridge = BridgeDevice(
          id: 'dev_130',
          name: 'Modern Termux',
          backend: ShellBackendType.termux,
          isConnected: true,
          supportsAgentRelay: true,
          bridgeVersion: '1.3.0',
        );
        final pairing = _FakeBridgePairingChannel();
        addTearDown(pairing.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              codeDevicesProvider.overrideWith(
                () => _TestDevicesNotifier(
                  const CodeDevicesState(
                    devices: [oldBridge, modernBridge],
                    activeDeviceId: 'dev_130',
                  ),
                ),
              ),
              bridgePairingChannelProvider.overrideWithValue(pairing),
            ],
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: DevicePickerSheetContent(
                  selectedDeviceId: 'dev_130',
                  targetBridgeVersion: '1.4.0',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Update bridge: run the setup command (bridges before 1.3.0 do not have `blorple update`)',
          ),
          findsOneWidget,
        );
        expect(
          find.text('Update bridge: run `blorple update`'),
          findsOneWidget,
        );

        final copyButtons = find.text('Copy update');
        expect(copyButtons, findsNWidgets(2));

        // First device is 1.2.3 -> copies setup command.
        await tester.tap(copyButtons.first);
        await tester.pumpAndSettle();
        expect(copiedText, blorpleSetupCommand);

        // Second device is 1.3.0 -> copies `blorple update`.
        await tester.tap(copyButtons.last);
        await tester.pumpAndSettle();
        expect(copiedText, blorpleUpdateCommand);
      },
    );
  });
}
