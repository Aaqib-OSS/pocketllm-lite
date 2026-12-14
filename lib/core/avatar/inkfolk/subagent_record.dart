import '../avatar_identity_service.dart';

/// Lightweight identity record for a spawned subagent or delegated task run.
class SubagentRecord {
  const SubagentRecord({
    required this.id,
    required this.name,
    required this.seed,
    this.model,
    this.parentRunId,
    this.status = 'running',
    this.task,
  });

  final String id;
  final String name;
  final String? model;
  final String seed;
  final String? parentRunId;
  final String status;
  final String? task;

  bool get isRunning => status == 'running' || status == 'in_progress';

  /// Mints a [SubagentRecord] using [AvatarIdentityService.mintSubagent] when
  /// [parentSeed] is available, or deterministic [AvatarIdentityService.legacySeed]
  /// derived from [id] otherwise.
  factory SubagentRecord.mint({
    required String id,
    required String name,
    String? model,
    String? parentSeed,
    Iterable<String?> siblingSeeds = const [],
    String? parentRunId,
    String status = 'running',
    String? task,
    AvatarIdentityService identity = const AvatarIdentityService(),
  }) {
    final seed = (parentSeed != null && parentSeed.isNotEmpty)
        ? identity.mintSubagent(
            parentSeed: parentSeed,
            siblingSeeds: siblingSeeds,
          )
        : identity.legacySeed(id);
    return SubagentRecord(
      id: id,
      name: name,
      model: model,
      seed: seed,
      parentRunId: parentRunId,
      status: status,
      task: task,
    );
  }

  /// Mints a batch of [SubagentRecord]s with mutually spaced seeds via
  /// [AvatarIdentityService.mintSwarm].
  static List<SubagentRecord> mintSwarm({
    required List<({String id, String name, String? model, String? task})>
        specs,
    String? parentRunId,
    Iterable<String?> existingSeeds = const [],
    AvatarIdentityService identity = const AvatarIdentityService(),
  }) {
    if (specs.isEmpty) return const [];
    final seeds = identity.mintSwarm(
      specs.length,
      existingSeeds: existingSeeds,
    );
    return [
      for (var i = 0; i < specs.length; i++)
        SubagentRecord(
          id: specs[i].id,
          name: specs[i].name,
          model: specs[i].model,
          seed: seeds[i],
          parentRunId: parentRunId,
          task: specs[i].task,
        ),
    ];
  }

  SubagentRecord copyWith({
    String? name,
    String? model,
    String? seed,
    String? parentRunId,
    String? status,
    String? task,
  }) {
    return SubagentRecord(
      id: id,
      name: name ?? this.name,
      model: model ?? this.model,
      seed: seed ?? this.seed,
      parentRunId: parentRunId ?? this.parentRunId,
      status: status ?? this.status,
      task: task ?? this.task,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (model != null) 'model': model,
        'seed': seed,
        if (parentRunId != null) 'parentRunId': parentRunId,
        'status': status,
        if (task != null) 'task': task,
      };

  factory SubagentRecord.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    final rawSeed = json['seed'] as String?;
    return SubagentRecord(
      id: id,
      name: json['name'] as String? ?? id,
      model: json['model'] as String?,
      seed: (rawSeed != null && rawSeed.isNotEmpty)
          ? rawSeed
          : const AvatarIdentityService().legacySeed(id),
      parentRunId: json['parentRunId'] as String?,
      status: json['status'] as String? ?? 'running',
      task: json['task'] as String?,
    );
  }
}
