import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/chat_images.dart';
import '../../../core/utils/image_actions.dart';
import '../../../services/background_task_service.dart';
import '../../../services/document_connections_graph.dart';
import '../../../services/error_log_service.dart';
import '../../../services/remote_usage.dart';
import '../../../services/reply_run_log.dart';
import '../../../services/search/search_settings.dart';
import '../../../services/storage_service.dart';
import '../../../services/vector_store_service.dart';
import '../../chat/domain/models/chat_message.dart';
import '../../chat/domain/models/chat_session.dart';
import 'cloud_error.dart';
import 'cloud_item.dart';
import 'cloud_vault.dart';
import 'supabase_client.dart';

const _imageScheme = ChatImages.scheme;

/// Moves pictures out of message JSON and back. Rows hold only the picture's
/// fingerprint; the picture itself goes to the private bucket.
class CloudImages {
  CloudImages(this._download);

  final Future<Uint8List?> Function(String sha) _download;

  /// Fingerprints seen in this run and how to read each picture again.
  final Map<String, String> known = {};

  static List<int>? _decode(String image) {
    if (ChatImages.isStored(image)) return ChatImages.bytes(image);
    try {
      final comma = image.startsWith('data:') ? image.indexOf(',') + 1 : 0;
      return base64Decode(image.substring(comma));
    } on FormatException {
      return null;
    }
  }

  /// The reference stored in the row. Anything that is not an embedded picture
  /// is kept as it is.
  String toRef(String image) {
    if (ChatImages.isStored(image)) {
      known[image.substring(_imageScheme.length)] = image;
      return image;
    }
    if (image.length < 64) return image;
    final bytes = _decode(image);
    if (bytes == null) return image;
    final sha = sha256.convert(bytes).toString();
    known[sha] = image;
    return '$_imageScheme$sha';
  }

  /// The picture for a reference, or null when the bucket no longer has it.
  Future<String?> fromRef(String ref) async {
    if (!ref.startsWith(_imageScheme)) return ref;
    final sha = ref.substring(_imageScheme.length);
    if (known[sha] case final image?) return image;
    if (ChatImages.exists(ref)) return ref;
    final bytes = await _download(sha);
    if (bytes == null) return null;
    if (sha256.convert(bytes).toString() != sha) {
      throw const CloudError(CloudErrorKind.server, 'A picture was damaged');
    }
    return base64Encode(bytes);
  }

  Future<Map<String, dynamic>> restore(CloudPart part) async {
    final images = part.data['images'];
    return {
      ...part.data,
      'content': part.content,
      if (images is List)
        'images': [
          for (final ref in images.whereType<String>())
            if (await fromRef(ref) case final image?) image,
        ],
    };
  }
}

CloudPart _messagePart(Map<String, dynamic> json) {
  final data = cloudJson(json)! as Map<String, dynamic>;
  final hash = hashJson(data);
  final content = data.remove('content') as String? ?? '';
  data.removeWhere((_, value) => value == null);
  return CloudPart(content: content, data: data, hash: hash);
}

class CloudChats extends CloudCollection {
  CloudChats(this._storage, this._images, this._busy);

  final StorageService _storage;
  final CloudImages _images;
  final bool Function(String id) _busy;

  /// Messages never change once made, so each one is worked out only once.
  static final _parts = Expando<({CloudPart part, List<String> shas})>();

  @override
  String get table => 'blorple_chats';
  @override
  CloudPartTable get parts =>
      const CloudPartTable('blorple_messages', 'chat_id', 'blorple_push_chat');
  @override
  bool get keepsBoth => true;
  @override
  bool isBusy(String id) => _busy(id);

  CloudPart _part(ChatMessage message) {
    var cached = _parts[message];
    if (cached == null) {
      final json = _storage.chatMessageToJson(message, embedImages: false);
      final refs = [
        for (final image in message.images ?? const <String>[])
          _images.toRef(image),
      ];
      if (message.images != null) json['images'] = refs;
      cached = (
        part: _messagePart(json),
        shas: [
          for (final ref in refs)
            ref.startsWith(_imageScheme)
                ? ref.substring(_imageScheme.length)
                : '',
        ],
      );
      _parts[message] = cached;
    }
    for (var i = 0; i < cached.shas.length; i++) {
      if (cached.shas[i].isNotEmpty) {
        _images.known[cached.shas[i]] = message.images![i];
      }
    }
    return cached.part;
  }

  CloudItem _item(ChatSession chat) {
    final parts = [for (final message in chat.messages) _part(message)];
    final data =
        cloudJson(_storage.chatMetaToJson(chat))! as Map<String, dynamic>;
    data['messageCount'] = parts.length;
    final hash = hashJson([data, for (final part in parts) part.hash]);
    return CloudItem(hash, () => CloudPayload(data, parts: parts));
  }

  @override
  Future<Map<String, CloudItem>> items() async {
    final out = <String, CloudItem>{};
    final watch = Stopwatch()..start();
    for (final chat in _storage.getChatSessions().toList()) {
      for (final message in chat.messages) {
        _part(message);
        if (watch.elapsedMilliseconds > 8) {
          // Let the screen draw between slices.
          await Future<void>.delayed(Duration.zero);
          watch.reset();
        }
      }
      out[chat.id] = _item(chat);
    }
    return out;
  }

  @override
  Future<CloudItem?> item(String id) async {
    final chat = _storage.getChatSession(id);
    return chat == null ? null : _item(chat);
  }

  @override
  Future<void> apply(String id, CloudPayload? payload) async {
    if (payload == null) {
      await _storage.deleteChatSession(id, log: false);
      return;
    }
    final messages = [
      for (final part in payload.parts!) await _images.restore(part),
    ];
    final ChatSession chat;
    try {
      chat = _storage.chatSessionFromJson({
        ...payload.data,
        'id': id,
        'messages': messages,
      });
    } on CloudError {
      rethrow;
    } catch (error) {
      throw FormatException('Chat $id: $error');
    }
    await _storage.saveChatSession(chat, log: false);
  }
}

class CloudCodeSessions extends CloudCollection {
  CloudCodeSessions(this._storage, this._images, this._busy);

  final StorageService _storage;
  final CloudImages _images;
  final bool Function() _busy;

  @override
  String get table => 'blorple_code_sessions';
  @override
  CloudPartTable get parts => const CloudPartTable(
      'blorple_code_messages', 'session_id', 'blorple_push_code_session');
  @override
  bool get keepsBoth => true;
  @override
  bool isBusy(String id) => _busy();

  CloudItem _item(Map<String, dynamic> raw) {
    final parts = [
      for (final message
          in (raw['messages'] as List? ?? const []).whereType<Map>())
        _messagePart({
          ...message.cast<String, dynamic>(),
          if (message['images'] is List)
            'images': [
              for (final image
                  in (message['images'] as List).whereType<String>())
                _images.toRef(image),
            ],
        }),
    ];
    final data =
        cloudJson(Map.of(raw)..remove('messages'))! as Map<String, dynamic>;
    data['messageCount'] = parts.length;
    final hash = hashJson([data, for (final part in parts) part.hash]);
    return CloudItem(hash, () => CloudPayload(data, parts: parts));
  }

  Map<String, Map<String, dynamic>> get _sessions =>
      _listSetting(_storage, AppConstants.codeSessionsKey);

  @override
  Future<Map<String, CloudItem>> items() async {
    final out = <String, CloudItem>{};
    for (final entry in _sessions.entries) {
      await Future<void>.delayed(Duration.zero);
      out[entry.key] = _item(entry.value);
    }
    return out;
  }

  @override
  Future<CloudItem?> item(String id) async {
    final session = _sessions[id];
    return session == null ? null : _item(session);
  }

  @override
  Future<void> apply(String id, CloudPayload? payload) async {
    await _putInList(
      _storage,
      AppConstants.codeSessionsKey,
      id,
      payload == null
          ? null
          : {
              ...payload.data,
              'id': id,
              'messages': [
                for (final part in payload.parts!) await _images.restore(part),
              ],
            },
    );
  }
}

class CloudDocuments extends CloudCollection {
  CloudDocuments(this._store);

  final VectorStoreService _store;

  @override
  String get table => 'blorple_documents';
  @override
  CloudPartTable get parts => const CloudPartTable(
      'blorple_document_chunks', 'document_id', 'blorple_push_document');

  @override
  Future<Map<String, CloudItem>> items() async => {
        for (final document in await _store.getAllDocuments())
          document.id:
              _item(cloudJson(document.toJson())! as Map<String, dynamic>),
      };

  @override
  Future<CloudItem?> item(String id) async {
    final document = await _store.getDocument(id);
    return document == null
        ? null
        : _item(cloudJson(document.toJson())! as Map<String, dynamic>);
  }

  /// Chunks are fixed once a document is added, so its record is enough to
  /// tell whether anything changed.
  CloudItem _item(Map<String, dynamic> data) =>
      CloudItem(hashJson(data), () async {
        final parts = <CloudPart>[];
        final connectionsStore = _store.connectionsStore;
        for (final entry in await _store.exportChunks(data['id'] as String)) {
          final chunk = cloudJson(entry.chunk)! as Map<String, dynamic>;
          final content = chunk.remove('content') as String? ?? '';
          final vector = entry.vector;
          if (vector != null) {
            // Packed as 32-bit floats: a sixth of the size of JSON numbers.
            chunk['vector'] = base64Encode(
              Float32List.fromList(vector).buffer.asUint8List(),
            );
          }
          if (connectionsStore != null) {
            final chunkId = chunk['id'] as String?;
            if (chunkId != null) {
              final triples = await connectionsStore.triplesForChunk(chunkId);
              if (triples.isNotEmpty) {
                chunk['connections'] = [
                  for (final t in triples)
                    {
                      'subject': t.subject,
                      'relation': t.relation,
                      'object': t.object,
                    },
                ];
              }
            }
          }
          parts.add(CloudPart(
            content: content,
            data: chunk,
            hash: hashJson([content, chunk]),
          ));
        }
        return CloudPayload(data, parts: parts);
      });

  @override
  Future<void> apply(String id, CloudPayload? payload) async {
    await _store.deleteDocument(id);
    if (payload == null) return;
    final chunks = <String, dynamic>{};
    final embeddings = <String, dynamic>{};
    final restoredTriples = <String, List<ExtractedTriple>>{};
    final docModelId = (payload.data['metadata'] as Map?)?['embeddingModelId'];
    for (final part in payload.parts!) {
      final data = Map.of(part.data);
      final chunkId = data['id'] as String;
      final vector = data.remove('vector');
      final rawConnections = data.remove('connections');
      chunks[chunkId] = {...data, 'content': part.content};
      if (vector is String) {
        embeddings[chunkId] = {
          'vector': Float32List.view(
            Uint8List.fromList(base64Decode(vector)).buffer,
          ).map((value) => value.toDouble()).toList(),
          if (docModelId is String && docModelId.isNotEmpty)
            'embeddingModelId': docModelId,
          'schemaVersion': 2,
        };
      }
      if (rawConnections is List) {
        final parsed = <ExtractedTriple>[];
        for (final item in rawConnections) {
          if (item is Map) {
            final s = item['subject'];
            final r = item['relation'];
            final o = item['object'];
            if (s is String && r is String && o is String) {
              parsed.add(ExtractedTriple(subject: s, relation: r, object: o));
            }
          }
        }
        if (parsed.isNotEmpty) {
          restoredTriples[chunkId] = parsed;
        }
      }
    }
    try {
      await _store.restoreArchiveAtomically(
        {
          'schemaVersion': 2,
          'documents': {id: payload.data},
          'chunks': chunks,
          'embeddings': embeddings,
        },
        resetConnectionsIfMissing: false,
      );
      final connectionsStore = _store.connectionsStore;
      if (connectionsStore != null && restoredTriples.isNotEmpty) {
        final ingestedAt = payload.data['ingestedAt'] is String
            ? DateTime.tryParse(payload.data['ingestedAt'] as String)
            : null;
        for (final entry in restoredTriples.entries) {
          await connectionsStore.addChunkTriples(
            documentId: id,
            chunkId: entry.key,
            triples: entry.value,
            timestamp: ingestedAt,
          );
        }
      }
    } on StateError {
      rethrow;
    } catch (error) {
      throw FormatException('Document $id: $error');
    }
  }
}

/// A list kept under one settings key, by item id.
Map<String, Map<String, dynamic>> _listSetting(
  StorageService storage,
  String key,
) {
  final raw = storage.getSetting(key);
  return {
    if (raw is List)
      for (final item in raw)
        if (item is Map && item['id'] != null)
          '${item['id']}': item.map((k, v) => MapEntry('$k', v)),
  };
}

Future<void> _putInList(
  StorageService storage,
  String key,
  String id,
  Map<String, dynamic>? value,
) {
  final all = _listSetting(storage, key);
  if (value == null) {
    all.remove(id);
  } else {
    all[id] = value;
  }
  return storage.saveSetting(key, all.values.toList());
}

/// Items held in a list under one settings key: notes and memories.
class CloudListSetting extends CloudCollection {
  CloudListSetting(
    this._storage, {
    required this.table,
    required this.settingKey,
    this.keepsBoth = false,
    this.restores = true,
  });

  final StorageService _storage;
  final String settingKey;
  @override
  final String table;
  @override
  final bool keepsBoth;
  @override
  final bool restores;

  @override
  Map<String, CloudItem> items() => {
        for (final entry in _listSetting(_storage, settingKey).entries)
          entry.key:
              CloudItem.of(cloudJson(entry.value)! as Map<String, dynamic>),
      };

  @override
  Future<void> apply(String id, CloudPayload? payload) => _putInList(
        _storage,
        settingKey,
        id,
        payload == null ? null : {...payload.data, 'id': id},
      );
}

/// Personas, prompts, skills, projects and automations.
class CloudRecords extends CloudCollection {
  CloudRecords({
    required this.table,
    required this.read,
    required this.write,
    required this.delete,
    this.backupWinsFirst = false,
  });

  @override
  final String table;
  @override
  final bool backupWinsFirst;
  final Iterable<dynamic> Function() read;
  final Future<void> Function(Map<String, dynamic> json) write;
  final Future<void> Function(String id) delete;

  @override
  Map<String, CloudItem> items() => {
        for (final json in read().whereType<Map>())
          '${json['id']}':
              CloudItem.of(cloudJson(json)! as Map<String, dynamic>),
      };

  @override
  Future<void> apply(String id, CloudPayload? payload) async {
    if (payload == null) return delete(id);
    try {
      await write({...payload.data, 'id': id});
    } catch (error) {
      throw FormatException('$table $id: $error');
    }
  }
}

/// Settings that follow the user to a new phone, each with its value type.
/// Left out on purpose: the Strict Offline switch, tool permissions and
/// consents (asked again on each phone), and tuning made for this phone's
/// hardware. Those are listed in the device row instead.
class CloudSettings extends CloudCollection {
  CloudSettings(this._storage);

  final StorageService _storage;

  @override
  String get table => 'blorple_settings';
  @override
  bool get backupWinsFirst => true;

  static final _types = <String, bool Function(Object?)>{
    for (final key in const [
      AppConstants.ollamaBaseUrlKey,
      AppConstants.themeModeKey,
      AppConstants.appLocaleKey,
      AppConstants.defaultModelKey,
      AppConstants.promptEnhancerModelKey,
      AppConstants.ragRetrievalModeKey,
      AppConstants.ragEmbeddingModelKey,
      AppConstants.ragSourceFilterKey,
      AppConstants.audioLanguageKey,
      AppConstants.traceStyleKey,
      AppConstants.neuralTtsModelIdKey,
      AppConstants.neuralTtsVoiceKey,
      AppConstants.voiceSelectionKey,
      AppConstants.toolRouterModelIdKey,
      AppConstants.selectedReasoningLevelKey,
      AppConstants.activeCodeDeviceIdKey,
    ])
      key: (value) => value is String,
    for (final key in const [
      AppConstants.autoSaveChatsKey,
      AppConstants.hapticFeedbackKey,
      AppConstants.showAvatarsKey,
      'show_avatars_default_off_v1',
      AppConstants.animatedIconsKey,
      AppConstants.asciiAnimationsKey,
      AppConstants.bubbleElevationKey,
      AppConstants.autoUpdateCheckKey,
      AppConstants.onlineModelBrowsingKey,
      AppConstants.tavilySearchEnabledKey,
      AppConstants.githubSkillsEnabledKey,
      AppConstants.autoMemoryExtractionKey,
      AppConstants.runtimeContextEnabledKey,
      AppConstants.onDemandToolsEnabledKey,
      AppConstants.ragQueryRewriteEnabledKey,
      AppConstants.ragHydeEnabledKey,
      AppConstants.ragRerankingEnabledKey,
      AppConstants.ragConnectionsEnabledKey,
      AppConstants.healthPersonaSeededKey,
      AppConstants.voiceAutoReadKey,
    ])
      key: (value) => value is bool,
    for (final key in const [
      AppConstants.userMsgColorKey,
      AppConstants.aiMsgColorKey,
      AppConstants.customBgColorKey,
    ])
      key: (value) => value is int,
    for (final key in const [
      AppConstants.bubbleRadiusKey,
      AppConstants.fontSizeKey,
      AppConstants.chatPaddingKey,
      AppConstants.msgOpacityKey,
      AppConstants.voiceSpeedKey,
      'totalTokensUsedKey',
    ])
      key: (value) => value is num,
    for (final key in const [
      AppConstants.pinnedChatsKey,
      AppConstants.archivedChatsKey,
      AppConstants.messageTemplatesKey,
      AppConstants.starredMessagesKey,
      AppConstants.mcpToolServersKey,
      AppConstants.codeDevicesKey,
      'benchmark_history_runs',
    ])
      key: (value) => value is List,
    for (final key in const [
      AppConstants.chatTagsKey,
      AppConstants.appConnectorCapsKey,
      AppConstants.cloudAgentDefaultsKey,
      AppSearchConfigSource.settingsKey,
      AppConstants.remoteUsageLedgerKey,
    ])
      key: (value) => value is Map,
  };

  static bool accepts(String key, Object? value) {
    if (key.startsWith(AppConstants.modelSettingsPrefixKey)) {
      return value is Map;
    }
    if (key.startsWith(AppConstants.rollingSummaryPrefixKey)) {
      return value is Map || value is String;
    }
    if (key.startsWith(AppConstants.lorebookSyncPrefixKey) ||
        key.startsWith(AppConstants.transcriptSyncPrefixKey)) {
      return value is Map;
    }
    return _types[key]?.call(value) ?? false;
  }

  @override
  Map<String, CloudItem> items() {
    final out = <String, CloudItem>{};
    for (final entry in _storage.settingsSnapshot().entries) {
      if (!accepts(entry.key, entry.value)) continue;
      var value = cloudJson(entry.value);
      if (entry.key == AppConstants.codeDevicesKey) {
        // These change by themselves every few seconds.
        value = [
          for (final device in (value! as List).whereType<Map>())
            Map.of(device)
              ..remove('lastSeenAt')
              ..remove('wakeLockActive'),
        ];
      }
      out[entry.key] = CloudItem.of({'value': value});
    }
    for (final book in _storage.getLorebooks()) {
      out['${AppConstants.lorebookSyncPrefixKey}${book.id}'] =
          CloudItem.of({'value': cloudJson(book.toJson())});
    }
    for (final item in _storage.getTranscripts()) {
      out['${AppConstants.transcriptSyncPrefixKey}${item.id}'] =
          CloudItem.of({'value': cloudJson(item.toBackupJson())});
    }
    return out;
  }

  @override
  Future<void> apply(String id, CloudPayload? payload) async {
    if (id.startsWith(AppConstants.lorebookSyncPrefixKey)) {
      final bookId = id.substring(AppConstants.lorebookSyncPrefixKey.length);
      if (payload == null) {
        await _storage.deleteLorebook(bookId, log: false);
        return;
      }
      final value = payload.data['value'];
      if (value is! Map) throw FormatException('Lorebook $id');
      await _storage.restoreLorebook({
        ...Map<String, dynamic>.from(value),
        'id': bookId,
      });
      return;
    }
    if (id.startsWith(AppConstants.transcriptSyncPrefixKey)) {
      final own = id.substring(AppConstants.transcriptSyncPrefixKey.length);
      if (payload == null) return _storage.deleteTranscript(own);
      final value = payload.data['value'];
      if (value is! Map) throw FormatException('Transcript $id');
      return _storage.restoreTranscript({
        ...Map<String, dynamic>.from(value),
        'id': own,
      });
    }
    if (payload == null) {
      if (_types.containsKey(id) ||
          id.startsWith(AppConstants.modelSettingsPrefixKey) ||
          id.startsWith(AppConstants.rollingSummaryPrefixKey)) {
        await _storage.deleteSetting(id);
      }
      return;
    }
    final value = payload.data['value'];
    if (!accepts(id, value)) throw FormatException('Setting $id');
    if (id == AppConstants.remoteUsageLedgerKey) {
      final current = RemoteUsageLedger.fromJson(
        _storage.getSetting(AppConstants.remoteUsageLedgerKey),
      );
      final incoming = RemoteUsageLedger.fromJson(value);
      await _storage.restoreSetting(
        id,
        RemoteUsageCalculator.mergeLedgers(current, incoming).toJson(),
      );
      return;
    }
    await _storage.restoreSetting(id, value);
  }
}

class CloudProfile extends CloudCollection {
  CloudProfile(this._storage);

  final StorageService _storage;

  static const _keys = [
    AppConstants.profileNameKey,
    AppConstants.profileBioKey,
    AppConstants.profileAvatarColorKey,
    AppConstants.profileAvatarImageKey,
    AppConstants.profileAvatarSvgKey,
    AppConstants.profileInkfolkConfigKey,
  ];

  @override
  String get table => 'blorple_profile';
  @override
  bool get backupWinsFirst => true;

  @override
  Map<String, CloudItem> items() {
    final data = {
      for (final key in _keys)
        if (_storage.getSetting(key) case final value?) key: cloudJson(value),
    };
    return data.isEmpty ? const {} : {'me': CloudItem.of(data)};
  }

  @override
  Future<void> apply(String id, CloudPayload? payload) async {
    if (payload == null || id != 'me') return;
    for (final key in _keys) {
      final value = payload.data[key];
      final valid = switch (key) {
        AppConstants.profileAvatarColorKey => value is int,
        AppConstants.profileInkfolkConfigKey => value is Map,
        _ => value is String,
      };
      if (valid) {
        await _storage.saveSetting(key, value);
      } else if (value == null) {
        await _storage.deleteSetting(key);
      }
    }
  }
}

/// API keys and connection tokens, encrypted before upload. ChatGPT login
/// tokens stay out: they work once and on one phone.
class CloudSecrets extends CloudCollection {
  CloudSecrets(this._secure, this._vault);

  final FlutterSecureStorage _secure;
  final CloudVault _vault;

  @override
  String get table => 'blorple_secrets';
  @override
  bool get backupWinsFirst => true;

  static bool accepts(String slot) =>
      const {
        'tavily_api_key_v1',
        'remote_provider_configs_v1',
        'openai_server_api_key_v1',
        'hf_access_token',
      }.contains(slot) ||
      slot.startsWith('search_secret_v1_') ||
      slot.startsWith('bridge_token_v1_');

  @override
  Future<Map<String, CloudItem>> items() async => {
        for (final entry in (await _secure.readAll()).entries)
          if (accepts(entry.key))
            entry.key: CloudItem(
              await _vault.fingerprint(entry.key, entry.value),
              () async =>
                  CloudPayload(await _vault.encrypt(entry.key, entry.value)),
            ),
      };

  @override
  Future<void> apply(String id, CloudPayload? payload) async {
    if (!accepts(id)) throw FormatException('Secret $id');
    if (payload == null) return _secure.delete(key: id);
    await _secure.write(
      key: id,
      value: await _vault.decrypt(id, payload.data),
    );
  }
}

/// Recordings, generated pictures and the pictures inside chats.
class CloudFiles extends CloudCollection {
  CloudFiles(this._documents, this._images, this._client, this._usesImages);

  final Directory _documents;
  final CloudImages _images;
  final SupabaseClient _client;

  /// Chats and Code sessions. Reading them tells which pictures are in use.
  final List<CloudCollection> _usesImages;

  @override
  bool get uploadsFirst => true;

  static const _folders = {'audio': 'recording', 'generated_images': 'image'};
  static const _chatImage = 'chat_image/';

  static String _mime(String name) => switch (p.extension(name).toLowerCase()) {
        '.png' => 'image/png',
        '.jpg' || '.jpeg' => 'image/jpeg',
        '.webp' => 'image/webp',
        '.m4a' || '.aac' => 'audio/mp4',
        '.wav' => 'audio/wav',
        '.mp3' => 'audio/mpeg',
        '.json' => 'application/json',
        '.txt' => 'text/plain',
        _ => 'application/octet-stream',
      };

  /// Files over the 50 MB limit of a free project, found in the last read.
  int tooLarge = 0;

  @override
  String get table => 'blorple_files';

  @override
  Future<Map<String, CloudItem>> items() async {
    tooLarge = 0;
    _images.known.clear();
    for (final collection in _usesImages) {
      await collection.items();
    }
    final out = <String, CloudItem>{};
    for (final MapEntry(key: folder, value: kind) in _folders.entries) {
      final directory = Directory(p.join(_documents.path, folder));
      if (!await directory.exists()) continue;
      await for (final entity in directory.list()) {
        if (entity is! File || entity.path.endsWith('.part')) continue;
        final item = await _fileItem(entity, kind);
        if (item != null) out['$folder/${p.basename(entity.path)}'] = item;
      }
    }
    for (final sha in _images.known.keys) {
      out['$_chatImage$sha'] = _imageItem(sha);
    }
    return out;
  }

  @override
  Future<CloudItem?> item(String id) async {
    if (id.startsWith(_chatImage)) {
      final sha = id.substring(_chatImage.length);
      return _images.known.containsKey(sha) ? _imageItem(sha) : null;
    }
    final (folder, name) = _split(id);
    final file = File(p.join(_documents.path, folder, name));
    return await file.exists() ? _fileItem(file, _folders[folder]!) : null;
  }

  Future<CloudItem?> _fileItem(File file, String kind) async {
    final stat = await file.stat();
    if (stat.size == 0) return null;
    if (stat.size > SupabaseClient.maxFileBytes) {
      tooLarge++;
      return null;
    }
    final name = p.basename(file.path);
    return CloudItem(
      '${stat.size}:${stat.modified.millisecondsSinceEpoch}',
      () async {
        final sha = '${await sha256.bind(file.openRead()).first}';
        return _payload(
            sha, kind, name, stat.size, _mime(name), file.readAsBytes);
      },
    );
  }

  CloudItem _imageItem(String sha) => CloudItem(sha, () {
        final read = CloudImages._decode(_images.known[sha]!);
        if (read == null) throw FormatException('Picture $sha is gone');
        final bytes = Uint8List.fromList(read);
        final format = ImageActions.detectFormat(bytes);
        return _payload(sha, 'chat_image', '$sha.${format.ext}', bytes.length,
            format.mimeType, () async => bytes);
      });

  /// The name comes from the network, so it must stay inside its folder.
  static (String, String) _split(String id) {
    final parts = id.split('/');
    if (parts.length != 2 ||
        !_folders.containsKey(parts[0]) ||
        parts[1].isEmpty ||
        parts[1].startsWith('.') ||
        parts[1].contains(RegExp(r'[\\:\x00-\x1f]'))) {
      throw FormatException('File $id');
    }
    return (parts[0], parts[1]);
  }

  CloudPayload _payload(String sha, String kind, String name, int size,
          String mime, Future<Uint8List> Function() read) =>
      CloudPayload(
        {
          'kind': kind,
          'name': cleanText(name),
          'size': size,
          'mime': mime,
          'sha256': sha,
          'path': _client.filePath(sha),
        },
        blob: CloudBlob(sha: sha, mime: mime, read: read),
      );

  @override
  Future<void> apply(String id, CloudPayload? payload) async {
    // Pictures in chats come back together with their chat.
    if (id.startsWith(_chatImage)) return;
    final (folder, name) = _split(id);
    final file = File(p.join(_documents.path, folder, name));
    if (payload == null) {
      if (await file.exists()) await file.delete();
      return;
    }
    final sha = payload.data['sha256'];
    if (sha is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha)) {
      throw FormatException('File $id');
    }
    final bytes = await _client.downloadFile(sha);
    if (bytes == null) throw FormatException('File $id is gone');
    if ('${sha256.convert(bytes)}' != sha) {
      throw const CloudError(CloudErrorKind.server, 'A file was damaged');
    }
    await file.parent.create(recursive: true);
    // Written beside the target first, so a stop half-way leaves no torn file.
    final partial = File('${file.path}.part');
    await partial.writeAsBytes(bytes, flush: true);
    await partial.rename(file.path);
  }
}

/// History that is only added to: runs, errors, activity, jobs, models and
/// this phone's own row.
class CloudLog extends CloudCollection {
  CloudLog(this.table, this._read);

  @override
  final String table;
  final FutureOr<Map<String, Map<String, dynamic>>> Function() _read;

  @override
  bool get restores => false;

  @override
  Future<Map<String, CloudItem>> items() async => {
        for (final entry in (await _read()).entries)
          entry.key:
              CloudItem.of(cloudJson(entry.value)! as Map<String, dynamic>),
      };
}

/// Whether a change to this setting is worth a backup. The box also holds
/// drafts, the network log and other things that never leave the phone.
bool isBackedUpSetting(String key) =>
    CloudProfile._keys.contains(key) ||
    CloudSettings._types.containsKey(key) ||
    key.startsWith(AppConstants.modelSettingsPrefixKey) ||
    key.startsWith(AppConstants.rollingSummaryPrefixKey) ||
    key.startsWith(AppConstants.lorebookSyncPrefixKey) ||
    key.startsWith(AppConstants.transcriptSyncPrefixKey) ||
    const {
      AppConstants.localMemoryRecordsKey,
      AppConstants.localNotesKey,
      AppConstants.codeSessionsKey,
      AppConstants.modelManifestRegistryKey,
    }.contains(key);

/// Everything the backup holds, in the order it is restored: what other items
/// point to comes first.
List<CloudCollection> buildCloudCollections({
  required StorageService storage,
  required VectorStoreService documents,
  required ErrorLogService errors,
  required BackgroundTaskService tasks,
  required FlutterSecureStorage secure,
  required Directory documentsDirectory,
  required SupabaseClient client,
  required CloudVault? vault,
  required bool Function(String chatId) isChatBusy,
  required bool Function() isCodeBusy,
  required Map<String, dynamic> device,
  required String deviceId,
  required Map<String, Map<String, dynamic>> Function() syncJobs,
}) {
  final images = CloudImages(client.downloadFile);
  final backup = storage.backupRecords;
  final chats = CloudChats(storage, images, isChatBusy);
  final code = CloudCodeSessions(storage, images, isCodeBusy);
  return [
    CloudProfile(storage),
    CloudSettings(storage),
    // Left alone while locked, so nothing is deleted or written unreadable.
    if (vault != null) CloudSecrets(secure, vault),
    CloudRecords(
      table: 'blorple_personas',
      read: () => backup()['personas'] as List,
      write: (json) =>
          storage.savePersona(storage.personaFromJson(json), log: false),
      delete: (id) => storage.deletePersona(id, log: false),
      backupWinsFirst: true,
    ),
    CloudRecords(
      table: 'blorple_prompts',
      read: () => backup()['prompts'] as List,
      write: storage.restoreSystemPrompt,
      delete: (id) => storage.deleteSystemPrompt(id, log: false),
      backupWinsFirst: true,
    ),
    CloudRecords(
      table: 'blorple_skills',
      read: () => backup()['skills'] as List,
      write: (json) =>
          storage.saveSkill(storage.skillFromJson(json), log: false),
      delete: (id) => storage.deleteSkill(id, log: false),
      backupWinsFirst: true,
    ),
    CloudRecords(
      table: 'blorple_projects',
      read: () => backup()['projects'] as List,
      write: storage.restoreProject,
      delete: (id) => storage.deleteProjectRecord(id, log: false),
    ),
    CloudRecords(
      table: 'blorple_automations',
      read: () => backup()['automations'] as List,
      write: storage.restoreAutomation,
      delete: (id) => storage.deleteAutomationRecord(id, log: false),
    ),
    CloudListSetting(
      storage,
      table: 'blorple_memories',
      settingKey: AppConstants.localMemoryRecordsKey,
    ),
    CloudListSetting(
      storage,
      table: 'blorple_notes',
      settingKey: AppConstants.localNotesKey,
      keepsBoth: true,
    ),
    CloudDocuments(documents),
    chats,
    code,
    // After chats, so the pictures they use are known.
    CloudFiles(documentsDirectory, images, client, [chats, code]),
    CloudListSetting(
      storage,
      table: 'blorple_models',
      settingKey: AppConstants.modelManifestRegistryKey,
      restores: false,
    ),
    CloudLog('blorple_runs', ReplyRunLog.entries),
    CloudLog('blorple_errors', () async {
      return {
        for (final entry in await errors.getEntries())
          entry.id: {
            ...entry.toJson(),
            'message': redactSecrets(entry.message),
            'details':
                entry.details == null ? null : redactSecrets(entry.details!),
          },
      };
    }),
    CloudLog(
      'blorple_activity',
      () => {
        for (final log in storage.getActivityLogs())
          '${log['id'] ?? hashJson(cloudJson(log))}': log,
      },
    ),
    CloudLog(
      'blorple_jobs',
      () => {
        for (final task in tasks.snapshot) task.id: task.toJson(),
        ...syncJobs(),
      },
    ),
    CloudLog('blorple_devices', () => {deviceId: device}),
  ];
}
