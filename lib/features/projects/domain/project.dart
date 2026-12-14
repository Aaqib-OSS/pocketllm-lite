import '../../../core/avatar/avatar_identity_service.dart';
import '../../../core/avatar/pixel_orb_seed.dart';

/// A single-user local project workspace bundling chats, documents, an
/// optional default persona and model, and project-scoped memory text.
///
/// Stored as JSON maps in the `projects_v1` Hive box (no new Hive typeId).
class Project {
  final String id;
  final String name;
  final String avatarSeed;
  final String? personaId;
  final String? modelId;
  final List<String> documentIds;
  final String memory;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool archived;

  Project({
    required this.id,
    required this.name,
    required this.avatarSeed,
    this.personaId,
    this.modelId,
    List<String> documentIds = const [],
    this.memory = '',
    required this.createdAt,
    DateTime? updatedAt,
    this.archived = false,
  })  : documentIds = List.unmodifiable(documentIds),
        updatedAt = updatedAt ?? createdAt;

  Project copyWith({
    String? id,
    String? name,
    String? avatarSeed,
    Object? personaId = _projectUnset,
    Object? modelId = _projectUnset,
    List<String>? documentIds,
    String? memory,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? archived,
  }) {
    return Project(
      id: id ?? this.id,
      name: name ?? this.name,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      personaId: identical(personaId, _projectUnset)
          ? this.personaId
          : personaId as String?,
      modelId:
          identical(modelId, _projectUnset) ? this.modelId : modelId as String?,
      documentIds: documentIds ?? this.documentIds,
      memory: memory ?? this.memory,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      archived: archived ?? this.archived,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'avatarSeed': avatarSeed,
        'personaId': personaId,
        'modelId': modelId,
        'documentIds': documentIds,
        'memory': memory,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'archived': archived,
      };

  factory Project.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final createdAtRaw = json['createdAt'];
    if (id is! String ||
        id.trim().isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        createdAtRaw is! String) {
      throw const FormatException('Project record is missing required fields.');
    }
    final createdAt = DateTime.parse(createdAtRaw);
    final updatedAtRaw = json['updatedAt'];
    final updatedAt =
        updatedAtRaw is String ? DateTime.parse(updatedAtRaw) : createdAt;
    final rawSeed = json['avatarSeed'];
    final avatarSeed =
        rawSeed is String && PixelOrbSeedGenerator.isValidSeed(rawSeed)
            ? rawSeed
            : const AvatarIdentityService().legacySeed(id);
    final rawDocIds = json['documentIds'];
    final docIds = <String>[];
    if (rawDocIds is List) {
      for (final item in rawDocIds) {
        if (item is String && item.isNotEmpty && !docIds.contains(item)) {
          docIds.add(item);
        }
      }
    }
    final rawPersonaId = json['personaId'];
    final rawModelId = json['modelId'];
    return Project(
      id: id,
      name: name,
      avatarSeed: avatarSeed,
      personaId: rawPersonaId is String && rawPersonaId.isNotEmpty
          ? rawPersonaId
          : null,
      modelId:
          rawModelId is String && rawModelId.isNotEmpty ? rawModelId : null,
      documentIds: docIds,
      memory: json['memory'] is String ? json['memory'] as String : '',
      createdAt: createdAt,
      updatedAt: updatedAt,
      archived: json['archived'] == true,
    );
  }
}

const Object _projectUnset = Object();
