import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:llamadart/llamadart.dart' show ComputeDevice;

/// Remembers how fast each model ran on this phone, and picks the processor
/// and the number of CPU threads from it.
///
/// Thread counts are tried one after another as a model is loaded, measured on
/// ordinary replies: no extra test runs. The GPU is compared with the CPU only
/// by the processor comparison, which the person starts.
class EngineTuner {
  EngineTuner({required File stateFile, Future<int> Function()? fastCores})
      : _stateFile = stateFile,
        _fastCores = fastCores ?? readFastCores;

  /// A shorter reply says little about speed.
  static const int minTokens = 32;

  final File _stateFile;
  final Future<int> Function() _fastCores;
  Map<String, Map<String, double>>? _speeds;

  late final Future<List<int>> _threadChoices = _fastCores().then(
    (fast) => [
      for (final threads in const [4, 5, 6])
        if (threads <= fast) threads,
    ],
  );

  static String _key(ComputeDevice device, int threads) =>
      device == ComputeDevice.cpu ? 'cpu$threads' : device.name;

  /// The faster processor, or null while they were not compared.
  Future<ComputeDevice?> fasterProcessor(String modelId) async {
    final speeds = (await _load())[modelId] ?? const {};
    final cpu = speeds['cpu'];
    final gpu = speeds['gpu'];
    if (cpu == null || gpu == null) return null;
    return gpu > cpu ? ComputeDevice.gpu : ComputeDevice.cpu;
  }

  /// CPU threads for the next load: one not tried yet, then the fastest. Zero
  /// leaves the choice to the runtime.
  Future<int> threads(String modelId) async {
    final choices = await _threadChoices;
    if (choices.length < 2) return 0;
    final speeds = (await _load())[modelId] ?? const {};
    double speed(int threads) =>
        speeds[_key(ComputeDevice.cpu, threads)] ?? double.infinity;
    return choices.reduce((a, b) => speed(b) > speed(a) ? b : a);
  }

  /// Notes a reply. The best figure counts, so a hot phone does not make a
  /// good choice look slow.
  Future<void> recordReply(
    String modelId, {
    required int threads,
    required double tokensPerSecond,
    required int tokens,
  }) async {
    if (threads == 0 || tokens < minTokens || tokensPerSecond <= 0) return;
    final speeds = (await _load()).putIfAbsent(modelId, () => {});
    final key = _key(ComputeDevice.cpu, threads);
    if (tokensPerSecond <= (speeds[key] ?? 0)) return;
    speeds[key] = tokensPerSecond;
    await _save();
  }

  /// Notes the result of a processor comparison. A processor that gave wrong
  /// answers counts as zero.
  Future<void> recordComparison(
    String modelId, {
    required double cpu,
    required double gpu,
  }) async {
    (await _load()).putIfAbsent(modelId, () => {})
      ..['cpu'] = cpu
      ..['gpu'] = gpu;
    await _save();
  }

  Future<Map<String, Map<String, double>>> _load() async {
    final known = _speeds;
    if (known != null) return known;
    final loaded = <String, Map<String, double>>{};
    try {
      final raw = jsonDecode(await _stateFile.readAsString());
      for (final MapEntry(:key, :value) in (raw as Map).entries) {
        loaded['$key'] = {
          for (final speed in (value as Map).entries)
            '${speed.key}': (speed.value as num).toDouble(),
        };
      }
    } catch (_) {
      // Nothing measured yet, or unreadable: it is measured again.
    }
    return _speeds ??= loaded;
  }

  Future<void> _save() async {
    try {
      await _stateFile.writeAsString(jsonEncode(_speeds));
    } on FileSystemException {
      // Kept for this run only.
    }
  }

  /// How many cores are not in the slowest group. Threads on slow cores hold
  /// the others up.
  static Future<int> readFastCores() async {
    if (!Platform.isAndroid) return 0;
    try {
      final speeds = [
        for (var core = 0; core < Platform.numberOfProcessors; core++)
          int.parse(
            (await File(
              '/sys/devices/system/cpu/cpu$core/cpufreq/cpuinfo_max_freq',
            ).readAsString())
                .trim(),
          ),
      ];
      return countFastCores(speeds);
    } catch (_) {
      return 0;
    }
  }

  static int countFastCores(List<int> maxFrequencies) {
    if (maxFrequencies.isEmpty) return 0;
    final slowest = maxFrequencies.reduce(min);
    final fast = maxFrequencies.where((speed) => speed > slowest).length;
    // Phones with one kind of core have no slow group.
    return fast == 0 ? maxFrequencies.length : fast;
  }
}
