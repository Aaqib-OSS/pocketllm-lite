import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:pocketllm_lite/core/avatar/pixel_orb_seed.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_persona.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pllm_health_persona_');
  });

  tearDown(() async {
    await Hive.close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  test('new install seeds Health Explainer with safety prompt and valid seed',
      () async {
    final storage = StorageService();
    await storage.init(testPath: tempDir.path);

    final health = storage.getPersonas().firstWhere(
          (p) => p.id == StorageService.healthExplainerPersonaId,
        );
    expect(health.name, 'Health Explainer');
    expect(health.avatarIcon, '🩺');
    expect(health.temperature, 0.3);
    expect(PixelOrbSeedGenerator.isValidSeed(health.avatarSeed), isTrue);
    expect(health.systemPrompt, contains('not a doctor'));
    expect(health.systemPrompt, contains('clinician'));
    expect(health.systemPrompt, contains('emergency services'));
    expect(health.systemPrompt, contains('unsure'));
    expect(storage.getSetting(AppConstants.healthPersonaSeededKey), isTrue);
  });

  test('existing install without flag receives Health Explainer once',
      () async {
    // Simulate a pre-upgrade install that has personas but no health_explainer
    // and no healthPersonaSeededKey flag.
    final first = StorageService();
    await first.init(testPath: tempDir.path);
    await first.deletePersona(StorageService.healthExplainerPersonaId);
    await first.deleteSetting(AppConstants.healthPersonaSeededKey);
    expect(
      first
          .getPersonas()
          .any((p) => p.id == StorageService.healthExplainerPersonaId),
      isFalse,
    );
    await Hive.close();

    final upgraded = StorageService();
    await upgraded.init(testPath: tempDir.path);
    final health = upgraded.getPersonas().firstWhere(
          (p) => p.id == StorageService.healthExplainerPersonaId,
        );
    expect(health.name, 'Health Explainer');
    expect(PixelOrbSeedGenerator.isValidSeed(health.avatarSeed), isTrue);
    expect(upgraded.getSetting(AppConstants.healthPersonaSeededKey), isTrue);
  });

  test('deleting Health Explainer after seeding never re-adds it on restart',
      () async {
    final first = StorageService();
    await first.init(testPath: tempDir.path);
    await first.deletePersona(StorageService.healthExplainerPersonaId);
    await Hive.close();

    final second = StorageService();
    await second.init(testPath: tempDir.path);
    expect(
      second
          .getPersonas()
          .any((p) => p.id == StorageService.healthExplainerPersonaId),
      isFalse,
    );
  });

  test('existing custom persona with id health_explainer is not overwritten',
      () async {
    final first = StorageService();
    await first.init(testPath: tempDir.path);
    await first.savePersona(
      ChatPersona(
        id: StorageService.healthExplainerPersonaId,
        name: 'My Custom Health',
        systemPrompt: 'Custom prompt',
        temperature: 0.2,
        avatarIcon: '🩺',
      ),
    );
    await first.deleteSetting(AppConstants.healthPersonaSeededKey);
    await Hive.close();

    final second = StorageService();
    await second.init(testPath: tempDir.path);
    final health = second.getPersonas().firstWhere(
          (p) => p.id == StorageService.healthExplainerPersonaId,
        );
    expect(health.name, 'My Custom Health');
    expect(second.getSetting(AppConstants.healthPersonaSeededKey), isTrue);
  });
}
