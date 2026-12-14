import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Context usage an external model reported for its latest reply. Only real
/// numbers from the provider or agent go here, never estimates.
@immutable
class ReportedContext {
  const ReportedContext({required this.usedTokens, this.contextWindow});

  final int usedTokens;

  /// Null when the provider does not say how big the window is.
  final int? contextWindow;
}

/// Latest [ReportedContext] per chat and model. Kept in memory only: after a
/// restart it is unknown again until the next reply.
class ReportedContextNotifier extends Notifier<Map<String, ReportedContext>> {
  static String key(String? sessionId, String modelId) =>
      '${sessionId ?? ''}|$modelId';

  @override
  Map<String, ReportedContext> build() => const {};

  void record(String? sessionId, String modelId, ReportedContext usage) {
    if (usage.usedTokens <= 0) return;
    state = {...state, key(sessionId, modelId): usage};
  }
}

final reportedContextProvider =
    NotifierProvider<ReportedContextNotifier, Map<String, ReportedContext>>(
  ReportedContextNotifier.new,
);
