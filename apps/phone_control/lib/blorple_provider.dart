import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'phone_control_provider.dart';
import 'services/blorple_link.dart';
import 'settings.dart';

enum BlorpleStatus { off, connecting, missing, old, ready }

typedef BlorpleState = ({BlorpleStatus status, List<BlorpleModel> models});

final blorpleLinkProvider = Provider<BlorpleLink>((ref) => BlorpleLink());

/// The connection to Blorple and the models that can run a task.
class BlorpleNotifier extends Notifier<BlorpleState> {
  static const _allowedKey = 'blorple_connected';

  @override
  BlorpleState build() => (status: BlorpleStatus.off, models: const []);

  void _show(BlorpleStatus status, [List<BlorpleModel> models = const []]) {
    if (ref.mounted) state = (status: status, models: models);
  }

  /// The attempt under way, and whether it is a quiet one.
  ({Future<void> done, bool quietly})? _busy;

  /// When the list of models was last read.
  DateTime? _readAt;

  /// Connects again when Blorple allowed it before, so it asks nothing.
  Future<void> resume() async {
    if (ref.read(settingsProvider).getBool(_allowedKey) != true) return;
    await connect(quietly: true);
    if (!ref.mounted || state.status != BlorpleStatus.off) return;
    // An older Blorple only answers from a screen of its own, which may not
    // open while the user is in another app.
    final life = WidgetsBinding.instance.lifecycleState;
    if (life == AppLifecycleState.resumed ||
        life == AppLifecycleState.inactive) {
      await connect();
    }
  }

  /// Reads the list of models again, unless that was just done.
  Future<void> refresh() async {
    final last = _readAt;
    if (last != null &&
        state.models.isNotEmpty &&
        DateTime.now().difference(last).abs() < const Duration(seconds: 30)) {
      return;
    }
    await connect(quietly: true);
  }

  /// Connects if needed and reads the list of models again. [quietly] never
  /// opens a screen of Blorple.
  Future<void> connect({bool quietly = false}) async {
    for (var busy = _busy; busy != null; busy = _busy) {
      await busy.done;
      if (quietly || !busy.quietly || state.status == BlorpleStatus.ready) {
        return;
      }
    }
    final done = _connect(quietly: quietly);
    _busy = (done: done, quietly: quietly);
    try {
      await done;
    } finally {
      _busy = null;
    }
  }

  Future<void> _connect({required bool quietly}) async {
    final link = ref.read(blorpleLinkProvider);
    // The list stays on screen while it is only read again.
    if (!link.isConnected) _show(BlorpleStatus.connecting);
    try {
      if (link.isConnected) {
        try {
          return await _read(link);
        } on BlorpleException {
          if (link.isConnected) {
            if (state.models.isNotEmpty) return; // The old list still works.
            rethrow;
          }
          _show(BlorpleStatus.connecting);
        }
      }
      final result = await link.connect(quietly: quietly);
      if (!quietly || result == LinkResult.ok) {
        await ref
            .read(settingsProvider)
            .setBool(_allowedKey, result == LinkResult.ok);
      }
      switch (result) {
        case LinkResult.ok:
          await _read(link);
        case LinkResult.missing:
          _show(BlorpleStatus.missing);
        case LinkResult.old:
          _show(BlorpleStatus.old);
        case LinkResult.denied:
          _show(BlorpleStatus.off);
      }
    } on BlorpleException {
      _show(BlorpleStatus.off);
    } on MissingPluginException {
      _show(BlorpleStatus.missing); // not Android
    }
  }

  Future<void> _read(BlorpleLink link) async {
    final models = await link.models();
    _readAt = DateTime.now();
    _show(BlorpleStatus.ready, models);
  }
}

final blorpleProvider =
    NotifierProvider<BlorpleNotifier, BlorpleState>(BlorpleNotifier.new);

/// The model that runs the next task: the one picked here, or the one the chat
/// in Blorple uses.
final phoneModelProvider = Provider<BlorpleModel?>((ref) {
  final models = ref.watch(blorpleProvider.select((s) => s.models));
  final wanted = ref.watch(phoneControlProvider.select((s) => s.modelId));
  return modelFor(wanted, models);
});

BlorpleModel? modelFor(String? wanted, List<BlorpleModel> models) =>
    models.where((m) => m.id == wanted).firstOrNull ??
    models.where((m) => m.selected).firstOrNull ??
    models.firstOrNull;
