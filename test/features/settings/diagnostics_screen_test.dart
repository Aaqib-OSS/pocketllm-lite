import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/core/widgets/m3_empty_state.dart';
import 'package:pocketllm_lite/features/settings/presentation/screens/diagnostics_screen.dart';
import 'package:pocketllm_lite/features/settings/presentation/screens/settings_category_screens.dart';
import 'package:pocketllm_lite/services/chat_diagnostics.dart';
import 'package:pocketllm_lite/services/device_spec_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _DiagnosticsTestStorage extends StorageService {
  final Map<String, dynamic> _settings = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) {
    return _settings.containsKey(key) ? _settings[key] : defaultValue;
  }

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    _settings[key] = value;
  }

  @override
  Future<void> deleteSetting(String key) async {
    _settings.remove(key);
  }
}

class _FakeDeviceSpecService extends DeviceSpecService {
  @override
  Future<DeviceHardwareProfile> getHardwareProfile(
      {bool refresh = false}) async {
    return const DeviceHardwareProfile(
      totalRamGB: 8.0,
      availableRamGB: 4.0,
      cpuArchitecture: 'arm64-v8a',
      cpuCores: 8,
      hasGpuAcceleration: true,
      availableStorageGB: 20.0,
      thermalState: 'none',
    );
  }
}

List<ChatDiagnosticEntry> _sampleEntries() => [
      ChatDiagnosticEntry(
        timestampUtc: DateTime.utc(2026, 12, 16, 12, 0, 0),
        appVersion: '1.0.68',
        modelName: 'Older Model 1B',
        quantization: 'Q4_K_M',
        backend: 'llama.cpp',
        contextWindowTokens: 4096,
        promptTokens: 80,
        completionTokens: 40,
        tokenCountsEstimated: true,
        timeToFirstTokenMs: 650,
        tokensPerSecond: 9.5,
        totalTimeMs: 4860,
        outcome: ChatDiagnosticOutcome.error,
        errorType: 'InferenceException',
        historyMessageCount: 4,
        thermalState: 'moderate',
      ),
      ChatDiagnosticEntry(
        timestampUtc: DateTime.utc(2026, 12, 16, 13, 15, 0),
        appVersion: '1.0.68',
        modelName: 'Newer Model 3B',
        quantization: 'Q4_K_M',
        backend: 'litertlm',
        contextWindowTokens: 8192,
        promptTokens: 210,
        completionTokens: 95,
        tokenCountsEstimated: true,
        timeToFirstTokenMs: 340,
        tokensPerSecond: 18.2,
        totalTimeMs: 5560,
        outcome: ChatDiagnosticOutcome.completed,
        historyMessageCount: 6,
        turnsCompactedOrDropped: 2,
        compactionMode: 'compacted',
        compactionDurationMs: 850,
        toolCallsCount: 1,
        thermalState: 'none',
      ),
    ];

Future<void> _pumpDiagnostics(
  WidgetTester tester,
  _DiagnosticsTestStorage storage, {
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  Future<void> Function(String markdown)? onShare,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        deviceSpecServiceProvider.overrideWithValue(_FakeDeviceSpecService()),
      ],
      child: MaterialApp(
        theme: brightness == Brightness.dark
            ? AppTheme.darkTheme
            : AppTheme.lightTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 640),
            textScaler: TextScaler.linear(textScale),
          ),
          child: DiagnosticsScreen(onShare: onShare),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Blorple',
      packageName: 'app.blorple.android',
      version: '1.0.68',
      buildNumber: '68',
      buildSignature: '',
    );
  });

  testWidgets('empty state shows M3EmptyState title only and disables actions',
      (tester) async {
    final storage = _DiagnosticsTestStorage();
    await _pumpDiagnostics(tester, storage);

    expect(find.byType(M3EmptyState), findsOneWidget);
    expect(find.text('No diagnostics yet'), findsOneWidget);

    final copyBtn = tester.widget<IconButton>(
      find
          .ancestor(
            of: find.byTooltip('Copy'),
            matching: find.byType(IconButton),
          )
          .first,
    );
    expect(copyBtn.onPressed, isNull);
  });

  testWidgets('populated list renders newest first, copies, shares, and clears',
      (tester) async {
    final storage = _DiagnosticsTestStorage();
    storage.saveSetting(
      AppConstants.chatDiagnosticsKey,
      [for (final e in _sampleEntries()) e.toJson()],
    );

    String? sharedMarkdown;
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await _pumpDiagnostics(
      tester,
      storage,
      onShare: (md) async => sharedMarkdown = md,
    );

    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .whereType<String>()
        .toList();
    expect(
      texts.indexWhere((t) => t.contains('Newer Model 3B')),
      lessThan(texts.indexWhere((t) => t.contains('Older Model 1B'))),
    );
    expect(find.text('TTFT 340 ms'), findsOneWidget);
    expect(find.text('18.2 tok/s'), findsOneWidget);
    expect(find.text('InferenceException'), findsOneWidget);

    // Copy action produces markdown.
    await tester.tap(find.byTooltip('Copy'));
    await tester.pumpAndSettle();
    expect(copiedText, contains('### Blorple chat diagnostics'));
    expect(copiedText, contains('Newer Model 3B'));

    // Share action produces markdown.
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    expect(sharedMarkdown, contains('### Blorple chat diagnostics'));
    expect(sharedMarkdown, contains('Older Model 1B'));

    // Clear flow: cancel keeps entries.
    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Clear diagnostics?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Newer Model 3B'), findsOneWidget);

    // Clear flow: confirm removes entries and shows empty state.
    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(find.byType(M3EmptyState), findsOneWidget);
    expect(find.text('No diagnostics yet'), findsOneWidget);
    expect(ChatDiagnosticsStore(storage).load(), isEmpty);
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets(
      'fits 360px width in ${brightness.name} theme without overflow',
      (tester) async {
        final storage = _DiagnosticsTestStorage();
        storage.saveSetting(
          AppConstants.chatDiagnosticsKey,
          [for (final e in _sampleEntries()) e.toJson()],
        );

        await _pumpDiagnostics(
          tester,
          storage,
          brightness: brightness,
          textScale: 1.2,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('SystemToolsSettingsScreen exposes title-only Diagnostics row',
      (tester) async {
    final storage = _DiagnosticsTestStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(storage)],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SystemToolsSettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Diagnostics'), findsOneWidget);
  });
}
