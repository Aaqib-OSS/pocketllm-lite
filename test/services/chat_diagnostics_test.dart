import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/services/chat_diagnostics.dart';
import 'package:pocketllm_lite/services/device_spec_service.dart';
import 'package:pocketllm_lite/services/remote_provider_registry.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _InMemorySettingsStorage extends StorageService {
  final Map<String, dynamic> settings = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) {
    return settings.containsKey(key) ? settings[key] : defaultValue;
  }

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    settings[key] = value;
  }

  @override
  Future<void> deleteSetting(String key) async {
    settings.remove(key);
  }
}

class _SecretBearingException implements Exception {
  final String message;
  const _SecretBearingException(this.message);

  @override
  String toString() => 'SecretBearingException: $message';
}

void main() {
  group('ChatDiagnosticEntry & ChatDiagnosticsReport', () {
    test('markdown includes all recorded facts and labels estimates', () {
      final entry = ChatDiagnosticEntry(
        timestampUtc: DateTime.utc(2026, 12, 16, 14, 30, 5),
        appVersion: '1.0.68',
        modelName: 'Qwen3 1.7B',
        quantization: 'Q4_K_M',
        backend: 'llama.cpp',
        contextWindowTokens: 8192,
        promptTokens: 320,
        completionTokens: 145,
        tokenCountsEstimated: true,
        timeToFirstTokenMs: 480,
        tokensPerSecond: 16.4,
        totalTimeMs: 9320,
        outcome: ChatDiagnosticOutcome.completed,
        historyMessageCount: 8,
        turnsCompactedOrDropped: 3,
        compactionMode: 'compacted',
        compactionDurationMs: 1120,
        toolCallsCount: 2,
        thermalState: 'moderate',
      );
      const device = DeviceHardwareProfile(
        totalRamGB: 8.0,
        availableRamGB: 3.5,
        cpuArchitecture: 'arm64-v8a',
        cpuCores: 8,
        hasGpuAcceleration: true,
        availableStorageGB: 24.5,
        thermalState: 'moderate',
        deviceModel: 'PersonalPixel9Pro-SECRET',
      );

      final md = ChatDiagnosticsReport.toMarkdown(
        [entry],
        device: device,
        appVersion: '1.0.68',
        generatedAtUtc: DateTime.utc(2026, 12, 16, 14, 35, 0),
      );

      expect(md, contains('### Blorple chat diagnostics'));
      expect(md, contains('**App version:** 1.0.68'));
      expect(md, contains('arm64-v8a, 8 cores'));
      expect(md, contains('8.00 GiB total, 3.50 GiB available'));
      expect(md, contains('24.50 GiB'));
      expect(md, contains('2026-12-16T14:30:05.000Z'));
      expect(md, contains('Qwen3 1.7B (Q4_K_M)'));
      expect(md, contains('**Backend:** llama.cpp'));
      expect(md, contains('**Context window:** 8192 tokens'));
      expect(md, contains('**Outcome:** Completed'));
      expect(
          md, contains('**Tokens (estimated):** 320 prompt, 145 completion'));
      expect(md, contains('TTFT 480 ms'));
      expect(md, contains('16.4 tokens/s'));
      expect(md, contains('9.32 s total'));
      expect(md, contains('8 messages'));
      expect(md, contains('3 turns compacted/dropped in 1120 ms'));
      expect(md, contains('**Tools:** 2 tool calls'));
      expect(md, contains('**Thermal:** moderate'));
      expect(md, isNot(contains('PersonalPixel9Pro-SECRET')));
    });

    test('never leaks secrets from prompt, reply, error, path, URL, or key',
        () async {
      const secret = 'ULTRA_SECRET_CANARY_429182';
      final storage = _InMemorySettingsStorage();
      final store = ChatDiagnosticsStore(storage);

      // Simulate a turn where path, remote provider, error message, and device
      // name all carry the secret string.
      final secretException = _SecretBearingException(
        'prompt=$secret reply=$secret key=sk-$secret https://host.internal/$secret',
      );
      final remoteId = RemoteProviderConfig.encodeSelection(
        'https://private-$secret.example.com:8443',
        'https://user:pass@10.0.0.5:8080/v1/gpt-4o-mini?api_key=sk-$secret',
      );
      final localPathModel =
          '/data/user/0/app.blorple.android/files/$secret/qwen3-1.7b-q4_k_m.gguf';

      final remoteEntry = ChatDiagnosticEntry(
        timestampUtc: DateTime.utc(2026, 12, 16, 15, 0, 0),
        appVersion: '1.0.68',
        modelName: remoteId,
        backend: 'remote',
        contextWindowTokens: 4096,
        promptTokens: 50,
        completionTokens: 20,
        tokenCountsEstimated: true,
        timeToFirstTokenMs: 120,
        tokensPerSecond: 11.0,
        totalTimeMs: 2100,
        outcome: ChatDiagnosticOutcome.error,
        error: secretException,
        historyMessageCount: 2,
        thermalState: secret,
      );
      final localEntry = ChatDiagnosticEntry(
        timestampUtc: DateTime.utc(2026, 12, 16, 15, 1, 0),
        appVersion: '1.0.68',
        modelName: localPathModel,
        backend: 'llama.cpp',
        contextWindowTokens: 4096,
        promptTokens: 100,
        completionTokens: 40,
        tokenCountsEstimated: true,
        timeToFirstTokenMs: 310,
        tokensPerSecond: 14.5,
        totalTimeMs: 3000,
        outcome: ChatDiagnosticOutcome.error,
        errorType: 'FormatException: $secret',
        historyMessageCount: 4,
      );

      await store.record(remoteEntry);
      await store.record(localEntry);

      final rawStored =
          jsonEncode(storage.settings[AppConstants.chatDiagnosticsKey]);
      expect(rawStored, isNot(contains(secret)));
      expect(rawStored, isNot(contains('private-')));
      expect(rawStored, isNot(contains('10.0.0.5')));
      expect(rawStored, isNot(contains('/data/user/0')));
      expect(rawStored, contains('_SecretBearingException'));
      expect(rawStored, contains('FormatException'));

      const device = DeviceHardwareProfile(
        totalRamGB: 12.0,
        availableRamGB: 6.0,
        cpuArchitecture: 'arm64-v8a',
        cpuCores: 8,
        hasGpuAcceleration: true,
        availableStorageGB: 40.0,
        thermalState: 'none',
        deviceModel: 'Device-$secret',
      );
      final loaded = store.load();
      final markdown = ChatDiagnosticsReport.toMarkdown(
        loaded,
        device: device,
        appVersion: '1.0.68',
      );

      expect(markdown, isNot(contains(secret)));
      expect(markdown, isNot(contains('/data/user/0')));
      expect(markdown, isNot(contains('10.0.0.5')));
      expect(markdown, contains('Error (_SecretBearingException)'));
      expect(markdown, contains('Error (FormatException)'));
      expect(markdown, contains('qwen3-1.7b-q4_k_m.gguf (Q4_K_M)'));
      expect(markdown, contains('gpt-4o-mini'));
    });
  });

  group('ChatDiagnosticsStore ring buffer & persistence', () {
    test('keeps only newest 20 entries in newest-first order and clear empties',
        () async {
      final storage = _InMemorySettingsStorage();
      final store = ChatDiagnosticsStore(storage);

      for (var i = 1; i <= 25; i++) {
        await store.record(
          ChatDiagnosticEntry(
            timestampUtc: DateTime.utc(2026, 12, 16, 10, 0, i),
            appVersion: '1.0.68',
            modelName: 'model-$i',
            backend: 'llama.cpp',
            promptTokens: i * 10,
            completionTokens: i * 5,
            totalTimeMs: i * 100,
            outcome: ChatDiagnosticOutcome.completed,
            historyMessageCount: i,
          ),
        );
      }

      final loaded = store.load();
      expect(loaded, hasLength(20));
      expect(loaded.first.modelName, 'model-25');
      expect(loaded.last.modelName, 'model-6');

      await store.clear();
      expect(store.load(), isEmpty);
      expect(storage.settings.containsKey(AppConstants.chatDiagnosticsKey),
          isFalse);
    });

    test('corrupt stored data loads as empty without throwing', () {
      final storage = _InMemorySettingsStorage();
      final store = ChatDiagnosticsStore(storage);

      for (final corrupt in <dynamic>[
        'not-a-list',
        42,
        {'unexpected': 'map'},
        [
          'bad-item',
          123,
          {'missing': 'fields'},
          {
            'timestampUtc': 'not-a-date',
            'outcome': 'completed',
            'modelName': 'x',
            'totalTimeMs': 1
          },
          {
            'timestampUtc': '2026-12-16T00:00:00Z',
            'outcome': 'bogus',
            'modelName': 'x',
            'totalTimeMs': 1
          },
        ],
      ]) {
        storage.settings[AppConstants.chatDiagnosticsKey] = corrupt;
        expect(store.load(), isEmpty);
      }
    });

    test('skips recording when auto-save chats is disabled', () async {
      final storage = _InMemorySettingsStorage();
      storage.settings[AppConstants.autoSaveChatsKey] = false;
      final store = ChatDiagnosticsStore(storage);

      expect(store.isRecordingAllowed, isFalse);
      await store.record(
        ChatDiagnosticEntry(
          timestampUtc: DateTime.utc(2026, 12, 16, 12, 0, 0),
          appVersion: '1.0.68',
          modelName: 'Qwen3 1.7B',
          backend: 'llama.cpp',
          promptTokens: 10,
          completionTokens: 10,
          totalTimeMs: 500,
          outcome: ChatDiagnosticOutcome.completed,
          historyMessageCount: 1,
        ),
      );
      expect(store.load(), isEmpty);
    });

    test(
        'StorageService.clearAllChats clears diagnostics and backup excludes it',
        () async {
      final dir = await Directory.systemTemp.createTemp('blorple_diag_test_');
      try {
        final storage = StorageService();
        await storage.init(testPath: dir.path);
        final store = ChatDiagnosticsStore(storage);

        await store.record(
          ChatDiagnosticEntry(
            timestampUtc: DateTime.utc(2026, 12, 16, 12, 0, 0),
            appVersion: '1.0.68',
            modelName: 'Qwen3 1.7B',
            backend: 'llama.cpp',
            promptTokens: 12,
            completionTokens: 8,
            totalTimeMs: 420,
            outcome: ChatDiagnosticOutcome.completed,
            historyMessageCount: 1,
          ),
        );
        expect(store.load(), hasLength(1));

        // Backup/export settings should not include ephemeral diagnostics.
        final exportedSettings = storage.getExportableSettings();
        expect(
          exportedSettings.containsKey(AppConstants.chatDiagnosticsKey),
          isFalse,
        );

        await storage.clearAllChats();
        expect(store.load(), isEmpty);
      } finally {
        await Hive.close();
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      }
    });
  });
}
