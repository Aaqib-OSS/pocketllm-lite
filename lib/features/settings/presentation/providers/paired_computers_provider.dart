import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers.dart';
import '../../../../models/local_model.dart';
import '../../../../providers/model_manager_provider.dart';
import '../../../../services/network_gateway.dart';
import '../../../../services/paired_host.dart';
import '../../../../services/paired_host_finder.dart';
import '../../../../services/remote_provider_registry.dart';
import '../../../chat/presentation/providers/models_provider.dart';

/// The computers this phone may use, oldest first.
final pairedComputersProvider =
    FutureProvider<List<RemoteProviderConfig>>((ref) async {
  final providers = await ref.watch(remoteProviderRegistryProvider).load();
  return [
    for (final provider in providers)
      if (provider.paired) provider,
  ];
});

/// Replaced in tests.
final pairedHostServiceProvider =
    Provider<PairedHostInferenceService Function(RemoteProviderConfig)>(
  (_) => PairedHostInferenceService.new,
);
final pairedHostFinderProvider =
    Provider<PairedHostFinder Function()>((_) => PairedHostFinder.new);

enum ComputerState { connected, unreachable, blocked, refused }

class ComputerStatus {
  const ComputerStatus(this.state, [this.models = const []]);

  final ComputerState state;
  final List<String> models;
}

/// Asks [config] for its models. Never throws.
Future<ComputerStatus> askComputer(
  PairedHostInferenceService service,
) async {
  try {
    final models = await service.listModels().timeout(service.checkTimeout * 2);
    return ComputerStatus(ComputerState.connected, [
      for (final model in models)
        RemoteProviderConfig.decodeSelection(model.id)!.modelId,
    ]);
  } on NetworkPolicyError {
    return const ComputerStatus(ComputerState.blocked);
  } catch (error) {
    return ComputerStatus(
      service.explain(error) is PairedHostUnreachableError
          ? ComputerState.unreachable
          : ComputerState.refused,
    );
  }
}

final computerStatusProvider =
    FutureProvider.autoDispose.family<ComputerStatus, String>((ref, id) async {
  final computers = await ref.watch(pairedComputersProvider.future);
  for (final config in computers) {
    if (config.id == id) {
      return askComputer(ref.watch(pairedHostServiceProvider)(config));
    }
  }
  return const ComputerStatus(ComputerState.unreachable);
});

final pairedComputersControllerProvider =
    Provider<PairedComputersController>(PairedComputersController.new);

class PairedComputersController {
  const PairedComputersController(this._ref);

  final Ref _ref;

  static String idFor(Uri baseUrl, String? fingerprint) => fingerprint != null
      ? 'computer-${fingerprint.substring(0, 12)}'
      : 'computer-${baseUrl.host.replaceAll(RegExp('[^A-Za-z0-9]+'), '-')}'
          '-${baseUrl.port}';

  /// A computer as it would be saved, before the person agreed.
  RemoteProviderConfig candidate({
    required Uri baseUrl,
    required String name,
    String key = '',
    String? fingerprint,
  }) =>
      RemoteProviderConfig(
        id: idFor(baseUrl, fingerprint),
        name: name.isEmpty ? 'Blorple' : name,
        baseUrl: '$baseUrl',
        apiKey: key,
        modelId: '',
        paired: true,
        certificateSha256: fingerprint,
      );

  Future<void> pair(RemoteProviderConfig candidate, List<String> models) async {
    final registry = _ref.read(remoteProviderRegistryProvider);
    final known = await registry.find(candidate.id);
    final installed = [
      for (final model in _ref.read(modelManagerProvider).models.values)
        if (model.status == DownloadStatus.downloaded) model.id,
    ];
    await registry.save(
      RemoteProviderConfig(
        id: candidate.id,
        name: known?.name ?? candidate.name,
        baseUrl: candidate.baseUrl,
        apiKey: candidate.apiKey,
        modelId: models.firstOrNull ?? '',
        supportsVision: known?.supportsVision ?? false,
        supportsTools: known?.supportsTools ?? false,
        paired: true,
        certificateSha256: candidate.certificateSha256,
        // Pairing again keeps "show a message" when that was chosen.
        fallbackModelId:
            known == null ? installed.firstOrNull : known.fallbackModelId,
        pairedModels: models,
      ),
    );
    _changed();
  }

  Future<void> save(RemoteProviderConfig config) async {
    await _ref.read(remoteProviderRegistryProvider).save(config);
    _changed();
  }

  Future<void> remove(String id) async {
    await _ref.read(remoteProviderRegistryProvider).delete(id);
    _changed();
  }

  void _changed() {
    _ref
      ..invalidate(pairedComputersProvider)
      ..invalidate(networkModelsProvider)
      ..invalidate(unifiedModelsProvider);
  }
}
