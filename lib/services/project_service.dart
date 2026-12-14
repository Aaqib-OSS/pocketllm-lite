import 'dart:io';

import 'package:uuid/uuid.dart';

import '../core/avatar/avatar_identity_service.dart';
import '../features/chat/domain/models/chat_session.dart';
import '../features/projects/domain/project.dart';
import '../features/rag/domain/document.dart';
import 'rag_service.dart';
import 'storage_service.dart';
import 'vector_store_service.dart';

/// Coordinates project workspaces across [StorageService], [VectorStoreService],
/// and [RAGService].
class ProjectService {
  final StorageService _storage;
  final VectorStoreService _vectorStore;
  final RAGService? _ragService;
  final AvatarIdentityService _avatars;
  final Uuid _uuid;

  ProjectService({
    required StorageService storage,
    required VectorStoreService vectorStore,
    RAGService? ragService,
    AvatarIdentityService avatars = const AvatarIdentityService(),
    Uuid uuid = const Uuid(),
  })  : _storage = storage,
        _vectorStore = vectorStore,
        _ragService = ragService,
        _avatars = avatars,
        _uuid = uuid;

  List<Project> listProjects({bool includeArchived = false}) =>
      _storage.getProjects(includeArchived: includeArchived);

  Project? getProject(String id) => _storage.getProject(id);

  Future<Project> createProject({
    required String name,
    String? personaId,
    String? modelId,
    String memory = '',
    String? avatarSeed,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Project name cannot be empty.');
    }
    final existingSeeds =
        _storage.getProjects(includeArchived: true).map((p) => p.avatarSeed);
    final seed = avatarSeed != null && avatarSeed.isNotEmpty
        ? avatarSeed
        : _avatars.mintSeed(existingSeeds: existingSeeds);
    final now = DateTime.now().toUtc();
    final project = Project(
      id: _uuid.v4(),
      name: trimmed,
      avatarSeed: seed,
      personaId:
          personaId != null && personaId.trim().isNotEmpty ? personaId : null,
      modelId: modelId != null && modelId.trim().isNotEmpty ? modelId : null,
      memory: memory.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await _storage.saveProject(project);
    return _storage.getProject(project.id) ?? project;
  }

  Future<Project> updateProject(Project project) async {
    final trimmed = project.name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Project name cannot be empty.');
    }
    final updated = project.copyWith(
      name: trimmed,
      updatedAt: DateTime.now().toUtc(),
    );
    await _storage.saveProject(updated);
    return _storage.getProject(updated.id) ?? updated;
  }

  Future<Project?> rerollAvatar(String projectId) async {
    final current = _storage.getProject(projectId);
    if (current == null) return null;
    final existingSeeds =
        _storage.getProjects(includeArchived: true).map((p) => p.avatarSeed);
    final nextSeed = _avatars.reroll(
      current: current.avatarSeed,
      existingSeeds: existingSeeds,
    );
    final updated = current.copyWith(
      avatarSeed: nextSeed,
      updatedAt: DateTime.now().toUtc(),
    );
    await _storage.saveProject(updated);
    return updated;
  }

  Future<Project?> setArchived(String projectId, bool archived) async {
    final current = _storage.getProject(projectId);
    if (current == null) return null;
    final updated = current.copyWith(
      archived: archived,
      updatedAt: DateTime.now().toUtc(),
    );
    await _storage.saveProject(updated);
    return updated;
  }

  Future<Project?> updateMemory(String projectId, String memory) async {
    final current = _storage.getProject(projectId);
    if (current == null) return null;
    final updated = current.copyWith(
      memory: memory.trim(),
      updatedAt: DateTime.now().toUtc(),
    );
    await _storage.saveProject(updated);
    return updated;
  }

  List<ChatSession> getChatsForProject(String projectId) => _storage
      .getChatSessions()
      .where((session) => session.projectId == projectId)
      .toList(growable: false);

  Future<ChatSession?> assignChatToProject(
    String chatId,
    String? projectId,
  ) async {
    final session = _storage.getChatSession(chatId);
    if (session == null) return null;
    final normalizedProjectId =
        projectId != null && projectId.trim().isNotEmpty ? projectId : null;
    final updated = session.copyWith(projectId: normalizedProjectId);
    await _storage.saveChatSession(updated, log: false);
    if (normalizedProjectId != null) {
      final project = _storage.getProject(normalizedProjectId);
      if (project != null) {
        await _storage.saveProject(
          project.copyWith(updatedAt: DateTime.now().toUtc()),
          log: false,
        );
      }
    }
    return updated;
  }

  Future<List<IngestedDocument>> getDocumentsForProject(
    String projectId,
  ) async {
    final project = _storage.getProject(projectId);
    final listedIds = project?.documentIds.toSet() ?? const <String>{};
    final allDocs = await _vectorStore.getAllDocuments();
    return allDocs
        .where(
          (doc) => doc.projectId == projectId || listedIds.contains(doc.id),
        )
        .toList(growable: false);
  }

  Future<void> assignDocumentToProject(
    String docId,
    String? projectId,
  ) async {
    final normalizedProjectId =
        projectId != null && projectId.trim().isNotEmpty ? projectId : null;
    await _vectorStore.setDocumentProjectId(docId, normalizedProjectId);

    // Keep Project.documentIds in sync across all projects.
    final now = DateTime.now().toUtc();
    for (final project in _storage.getProjects(includeArchived: true)) {
      final hasDoc = project.documentIds.contains(docId);
      if (project.id == normalizedProjectId && !hasDoc) {
        await _storage.saveProject(
          project.copyWith(
            documentIds: [...project.documentIds, docId],
            updatedAt: now,
          ),
          log: false,
        );
      } else if (project.id != normalizedProjectId && hasDoc) {
        await _storage.saveProject(
          project.copyWith(
            documentIds:
                project.documentIds.where((id) => id != docId).toList(),
            updatedAt: now,
          ),
          log: false,
        );
      }
    }
  }

  Future<IngestedDocument> ingestDocumentIntoProject(
    File file,
    String projectId,
  ) async {
    final rag = _ragService;
    if (rag == null) {
      throw StateError('RAGService is not configured.');
    }
    final doc = await rag.ingestDocument(file, projectId: projectId);
    final project = _storage.getProject(projectId);
    if (project != null && !project.documentIds.contains(doc.id)) {
      await _storage.saveProject(
        project.copyWith(
          documentIds: [...project.documentIds, doc.id],
          updatedAt: DateTime.now().toUtc(),
        ),
        log: false,
      );
    }
    return doc;
  }

  Future<void> deleteDocumentFromProject(
    String docId,
    String projectId, {
    bool deleteFile = false,
  }) async {
    if (deleteFile) {
      await _vectorStore.deleteDocument(docId);
    } else {
      await _vectorStore.setDocumentProjectId(docId, null);
    }
    final project = _storage.getProject(projectId);
    if (project != null && project.documentIds.contains(docId)) {
      await _storage.saveProject(
        project.copyWith(
          documentIds: project.documentIds.where((id) => id != docId).toList(),
          updatedAt: DateTime.now().toUtc(),
        ),
        log: false,
      );
    }
  }

  /// Deletes [projectId].
  ///
  /// By default ([deleteChats] = false, [deleteFiles] = false), chats and
  /// indexed documents are kept and unassigned (`projectId` cleared).
  Future<void> deleteProject(
    String projectId, {
    bool deleteChats = false,
    bool deleteFiles = false,
  }) async {
    final chats = getChatsForProject(projectId);
    for (final chat in chats) {
      if (deleteChats) {
        await _storage.deleteChatSession(chat.id);
      } else {
        await _storage.saveChatSession(
          chat.copyWith(projectId: null),
          log: false,
        );
      }
    }

    final docs = await getDocumentsForProject(projectId);
    for (final doc in docs) {
      if (deleteFiles) {
        await _vectorStore.deleteDocument(doc.id);
      } else {
        await _vectorStore.setDocumentProjectId(doc.id, null);
      }
    }

    await _storage.deleteProjectRecord(projectId);
  }
}
