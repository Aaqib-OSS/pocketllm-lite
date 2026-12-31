import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../providers/model_manager_provider.dart';
import 'model_store_provider.dart';

/// Picks up model downloads that Android kept running (or finished) while the
/// app was closed, and shows each one in the model lists once it is installed.
/// Watched once from the app root.
final downloadResumeProvider = Provider<void>((ref) {
  unawaited(
    ref.read(modelDownloadServiceProvider).resumeWorkerDownloads(
      onInstalled: () async {
        await ref.read(modelManagerProvider.notifier).scanLocalModels();
        ref.invalidate(installedStoreModelIdsProvider);
      },
    ),
  );
});
