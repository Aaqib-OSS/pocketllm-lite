import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/models_provider.dart';
import 'package:pocketllm_lite/features/connected_apps/connected_apps_provider.dart';

void main() {
  test('an app gets the last list while providers are slow', () async {
    var searches = 0;
    var slow = Completer<void>()..complete();
    final container = ProviderContainer(
      overrides: [
        unifiedModelsProvider.overrideWith((ref) async {
          final id = 'm${++searches}';
          await slow.future;
          return [
            UnifiedModel(
              id: id,
              name: id,
              isLocal: true,
              size: 0,
              backend: 'local',
            ),
          ];
        }),
      ],
    );
    addTearDown(container.dispose);
    final models = container.read(Provider(ServedModels.new));

    expect((await models.read()).single.id, 'm1');
    expect((await models.read()).single.id, 'm1');
    expect(searches, 1);

    // Something changed, and the provider that is asked does not answer.
    slow = Completer<void>();
    container.invalidate(unifiedModelsProvider);
    expect((await models.read()).single.id, 'm1');
    slow.complete();
    await container.read(unifiedModelsProvider.future);
    final last = 'm$searches';
    expect((await models.read()).single.id, last);
    expect(last, isNot('m1'));
  });
}
