import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/domain/background_task.dart';

class BackgroundTaskService {
  BackgroundTaskService({Uuid uuid = const Uuid()}) : _uuid = uuid;

  /// How often progress alone is written to disk. A change of state always is.
  static const Duration _progressSaveInterval = Duration(seconds: 5);

  final Uuid _uuid;
  final Map<String, BackgroundTask> _known = {};
  final Map<String, DateTime> _savedAt = {};
  final Set<Map> _ownWrites = Set.identity();
  Box<Map>? _box;
  StreamSubscription<BoxEvent>? _subscription;
  final ValueNotifier<List<BackgroundTask>> tasks = ValueNotifier(const []);

  Future<void>? _opening;

  Future<void> init() => _opening ??= _open();

  Future<void> _open() async {
    _box = await Hive.openBox<Map>(AppConstants.backgroundTasksBoxName);
    for (final MapEntry(:key, value: raw) in _box!.toMap().entries) {
      _known['$key'] = BackgroundTask.fromJson(Map<String, dynamic>.from(raw));
    }
    await _recoverInterruptedTasks();
    _publish();
    _subscription = _box!.watch().listen(_onStored);
  }

  /// Takes over what something else wrote, such as a restored backup.
  void _onStored(BoxEvent event) {
    final raw = event.value;
    if (event.deleted) {
      if (_known.remove('${event.key}') == null) return;
    } else if (raw is Map) {
      if (_ownWrites.remove(raw)) return;
      _known['${event.key}'] =
          BackgroundTask.fromJson(Map<String, dynamic>.from(raw));
    }
    _publish();
  }

  List<BackgroundTask> get snapshot => List.unmodifiable(tasks.value);

  BackgroundTask? find(String id) => _known[id];

  Future<BackgroundTask> create({
    required BackgroundTaskType type,
    required String title,
    String phase = 'Waiting',
    String? source,
    String? destination,
    Map<String, dynamic> metadata = const {},
  }) async {
    await init();
    final now = DateTime.now().toUtc();
    final task = BackgroundTask(
      id: _uuid.v4(),
      type: type,
      title: title,
      state: BackgroundTaskState.queued,
      phase: phase,
      source: source,
      destination: destination,
      metadata: metadata,
      createdAt: now,
      updatedAt: now,
    );
    await _put(task);
    return task;
  }

  Future<BackgroundTask> start(String id, {required String phase}) => _change(
      id,
      (task) => task.copyWith(
            state: BackgroundTaskState.running,
            phase: phase,
            updatedAt: DateTime.now().toUtc(),
            clearFailure: true,
          ));

  Future<BackgroundTask> report(
    String id, {
    required String phase,
    int? completedUnits,
    int? totalUnits,
    double? progress,
    Map<String, dynamic>? metadata,
  }) =>
      _change(id, progressOnly: metadata == null, (task) {
        final normalized = progress?.clamp(0.0, 1.0);
        return task.copyWith(
          state: BackgroundTaskState.running,
          phase: phase,
          progress: normalized,
          completedUnits: completedUnits,
          totalUnits: totalUnits,
          metadata: metadata == null ? null : {...task.metadata, ...metadata},
          updatedAt: DateTime.now().toUtc(),
        );
      });

  Future<BackgroundTask> complete(
    String id, {
    String phase = 'Completed',
    String? destination,
    Map<String, dynamic>? metadata,
  }) =>
      _change(
          id,
          (task) => task.copyWith(
                state: BackgroundTaskState.completed,
                phase: phase,
                progress: 1,
                destination: destination,
                metadata:
                    metadata == null ? null : {...task.metadata, ...metadata},
                updatedAt: DateTime.now().toUtc(),
                clearFailure: true,
              ));

  Future<BackgroundTask> fail(
    String id, {
    required String message,
    required String action,
    String? details,
  }) =>
      _change(
          id,
          (task) => task.copyWith(
                state: BackgroundTaskState.failed,
                phase: 'Needs attention',
                failure: TaskFailure(
                  message: message,
                  action: action,
                  details: details,
                ),
                updatedAt: DateTime.now().toUtc(),
              ));

  Future<BackgroundTask> cancel(String id) => _change(id, (task) {
        if (task.isTerminal) return task;
        return task.copyWith(
          state: BackgroundTaskState.cancelled,
          phase: 'Cancelled',
          updatedAt: DateTime.now().toUtc(),
        );
      });

  Future<BackgroundTask> retry(String id) => _change(id, (task) {
        if (task.state != BackgroundTaskState.failed &&
            task.state != BackgroundTaskState.interrupted &&
            task.state != BackgroundTaskState.cancelled) {
          throw StateError('Only stopped tasks can be retried.');
        }
        return task.copyWith(
          state: BackgroundTaskState.queued,
          phase: 'Waiting to retry',
          retryCount: task.retryCount + 1,
          updatedAt: DateTime.now().toUtc(),
          clearFailure: true,
          clearProgress: true,
        );
      });

  Future<void> remove(String id) async {
    await init();
    final task = find(id);
    if (task != null &&
        !task.isTerminal &&
        task.state != BackgroundTaskState.interrupted) {
      throw StateError('Stop the task before removing it.');
    }
    _known.remove(id);
    _savedAt.remove(id);
    _publish();
    await _box!.delete(id);
  }

  Future<void> _recoverInterruptedTasks() async {
    for (final task in _known.values.toList()) {
      if (task.state == BackgroundTaskState.running ||
          task.state == BackgroundTaskState.queued ||
          task.state == BackgroundTaskState.paused) {
        await _put(task.copyWith(
          state: BackgroundTaskState.interrupted,
          phase: 'Interrupted by app restart',
          failure: const TaskFailure(
            message: 'This task stopped when the app closed.',
            action: 'Retry to continue from safely saved work.',
          ),
          updatedAt: DateTime.now().toUtc(),
        ));
      }
    }
  }

  Future<BackgroundTask> _change(
    String id,
    BackgroundTask Function(BackgroundTask task) update, {
    bool progressOnly = false,
  }) async {
    await init();
    final current = find(id);
    if (current == null) throw StateError('Task $id was not found.');
    final next = update(current);
    final savedAt = _savedAt[id];
    if (progressOnly &&
        next.state == current.state &&
        savedAt != null &&
        DateTime.now().difference(savedAt) < _progressSaveInterval) {
      _known[id] = next;
      _publish();
    } else {
      await _put(next);
    }
    return next;
  }

  Future<void> _put(BackgroundTask task) async {
    final raw = task.toJson();
    _known[task.id] = task;
    _savedAt[task.id] = DateTime.now();
    _publish();
    if (_subscription != null) _ownWrites.add(raw);
    await _box!.put(task.id, raw);
  }

  void _publish() => tasks.value = List.unmodifiable(
        _known.values.toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)),
      );

  Future<void> dispose() async {
    await _subscription?.cancel();
    tasks.dispose();
  }
}
