import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive_ce.dart';
import '../../../../services/remote_usage.dart';
import 'message_citation.dart';
import 'reply_version.dart';
import 'text_file_attachment.dart';
import 'tool_call_record.dart';

export 'reply_version.dart';

part 'chat_message.g.dart';

const Object _chatMessageUnset = Object();

@HiveType(typeId: 0)
class ChatMessage {
  @HiveField(0)
  final String role; // 'user' or 'assistant'

  @HiveField(1)
  final String content;

  @HiveField(2)
  final DateTime timestamp;

  @HiveField(3)
  final List<String>? images; // Base64 strings

  @HiveField(4)
  final List<TextFileAttachment>? attachments;

  @HiveField(5)
  final String? thinkingContent;

  /// Document passages given to the model for this reply, each stored as the
  /// JSON from `MessageCitation.encode`. Null for replies that used no
  /// documents and for chats saved before this field existed.
  @HiveField(6)
  final List<String>? citations;

  /// The PixelOrb seed of the persona or agent that wrote this reply, stamped
  /// when the reply is created so old messages keep their look after the
  /// persona is renamed, switched or deleted. Null for user messages and for
  /// chats saved before this field existed.
  @HiveField(7)
  final String? avatarSeed;

  /// Tool calls executed during this assistant turn, each stored as JSON from
  /// `ToolCallRecord.encode`. Null for plain replies and older chats.
  @HiveField(8)
  final List<String>? toolCalls;

  /// True after the user edits this prompt in-place.
  @HiveField(9)
  final bool? isEdited;

  /// Generation speed in tokens per second, recorded once an assistant reply
  /// completes. Null for user messages and replies saved before this field.
  @HiveField(10)
  final double? tokensPerSecond;

  /// Other generated versions of an assistant reply, each stored as JSON from
  /// `ReplyVersion.encode` in chronological order (oldest first). The message's
  /// own fields always hold the active version. Null for single-version
  /// messages, user messages, and chats saved before this field existed.
  @HiveField(11)
  final List<String>? versions;

  /// Zero-based index of the currently active version across all versions of
  /// this reply (oldest = 0). Null when there is only one version or for chats
  /// saved before this field existed.
  @HiveField(12)
  final int? activeVersion;

  /// Encoded [RemoteUsage] JSON reported by a remote provider for this reply.
  /// Null for local/Ollama replies, replies without reported usage, user
  /// messages, and chats saved before this field existed.
  @HiveField(13)
  final String? remoteUsage;

  /// Encoded [ReplyFallback] when a paired computer did not answer and a model
  /// on this phone did. Null for every other message.
  @HiveField(14)
  final String? fallback;

  // Cache hashCode to avoid expensive re-calculation, especially for messages with images.
  // This is safe because the images list is made unmodifiable in the constructor.
  // ignore: prefer_final_fields
  int? _cachedHashCode;

  ChatMessage({
    required this.role,
    required this.content,
    required this.timestamp,
    List<String>? images,
    List<TextFileAttachment>? attachments,
    this.thinkingContent,
    List<String>? citations,
    this.avatarSeed,
    List<String>? toolCalls,
    this.isEdited,
    this.tokensPerSecond,
    List<String>? versions,
    int? activeVersion,
    this.remoteUsage,
    this.fallback,
  })  : images = images != null ? List.unmodifiable(images) : null,
        attachments =
            attachments != null ? List.unmodifiable(attachments) : null,
        citations = citations != null ? List.unmodifiable(citations) : null,
        toolCalls = toolCalls != null ? List.unmodifiable(toolCalls) : null,
        versions = versions != null && versions.isNotEmpty
            ? List.unmodifiable(versions)
            : null,
        activeVersion =
            versions != null && versions.isNotEmpty ? activeVersion : null;

  ChatMessage copyWith({
    String? role,
    String? content,
    DateTime? timestamp,
    List<String>? images,
    List<TextFileAttachment>? attachments,
    String? thinkingContent,
    List<String>? citations,
    String? avatarSeed,
    List<String>? toolCalls,
    bool? isEdited,
    double? tokensPerSecond,
    Object? versions = _chatMessageUnset,
    Object? activeVersion = _chatMessageUnset,
    Object? remoteUsage = _chatMessageUnset,
    Object? fallback = _chatMessageUnset,
  }) {
    return ChatMessage(
      role: role ?? this.role,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      images: images ?? this.images,
      attachments: attachments ?? this.attachments,
      thinkingContent: thinkingContent ?? this.thinkingContent,
      citations: citations ?? this.citations,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      toolCalls: toolCalls ?? this.toolCalls,
      isEdited: isEdited ?? this.isEdited,
      tokensPerSecond: tokensPerSecond ?? this.tokensPerSecond,
      versions: identical(versions, _chatMessageUnset)
          ? this.versions
          : versions as List<String>?,
      activeVersion: identical(activeVersion, _chatMessageUnset)
          ? this.activeVersion
          : activeVersion as int?,
      remoteUsage: identical(remoteUsage, _chatMessageUnset)
          ? this.remoteUsage
          : remoteUsage as String?,
      fallback: identical(fallback, _chatMessageUnset)
          ? this.fallback
          : fallback as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is ChatMessage &&
        other.role == role &&
        other.content == content &&
        other.timestamp == timestamp &&
        listEquals(other.images, images) &&
        listEquals(other.attachments, attachments) &&
        listEquals(other.citations, citations) &&
        listEquals(other.toolCalls, toolCalls) &&
        other.avatarSeed == avatarSeed &&
        other.thinkingContent == thinkingContent &&
        other.isEdited == isEdited &&
        other.tokensPerSecond == tokensPerSecond &&
        listEquals(other.versions, versions) &&
        other.activeVersion == activeVersion &&
        other.remoteUsage == remoteUsage &&
        other.fallback == fallback;
  }

  @override
  int get hashCode {
    _cachedHashCode ??= Object.hash(
      role,
      content,
      timestamp,
      // Use Object.hashAll for lists to generate a consistent hash code based on content
      images != null ? Object.hashAll(images!) : null,
      attachments != null ? Object.hashAll(attachments!) : null,
      thinkingContent,
      citations != null ? Object.hashAll(citations!) : null,
      toolCalls != null ? Object.hashAll(toolCalls!) : null,
      avatarSeed,
      isEdited,
      tokensPerSecond,
      versions != null ? Object.hashAll(versions!) : null,
      activeVersion,
      remoteUsage,
      fallback,
    );
    return _cachedHashCode!;
  }
}

// Messages never change their lists, so each is unpacked once.
final _citations = Expando<List<MessageCitation>>();
final _toolCalls = Expando<List<ToolCallRecord>>();
final _versions = Expando<List<ReplyVersion>>();

extension ChatMessageRemoteUsage on ChatMessage {
  /// Decoded remote usage for this reply, or `null` when absent/malformed.
  RemoteUsage? get decodedRemoteUsage => RemoteUsage.tryDecode(remoteUsage);
}

extension ChatMessageCitations on ChatMessage {
  /// Whether document retrieval ran for this reply (`citations` is non-null).
  ///
  /// A non-null empty list means retrieval ran and found no supporting sources;
  /// `null` means RAG did not run (or the chat predates citation persistence).
  bool get ragWasAttempted => citations != null;

  /// True when RAG retrieval ran for this reply but returned no valid passages.
  bool get hasNoRetrievedSources =>
      citations != null && decodedCitations.isEmpty;

  /// The readable citations, skipping any stored value that cannot be decoded
  /// or represents a retrieval status notice rather than a source passage.
  List<MessageCitation> get decodedCitations {
    final stored = citations;
    if (stored == null || stored.isEmpty) return const [];
    return _citations[stored] ??= List.unmodifiable([
      for (final raw in stored)
        if (MessageCitation.tryDecode(raw) case final c?)
          if (!c.isNotice) c,
    ]);
  }

  /// Optional retrieval notice (for example when semantic search fell back to
  /// keyword search because the embedder was missing or failed).
  String? get retrievalNotice {
    for (final raw in citations ?? const <String>[]) {
      final decoded = MessageCitation.tryDecode(raw);
      if (decoded != null && decoded.isNotice && decoded.excerpt.isNotEmpty) {
        return decoded.excerpt;
      }
    }
    return null;
  }
}

extension ChatMessageToolCalls on ChatMessage {
  /// Decoded tool-call timeline entries for this message.
  List<ToolCallRecord> get decodedToolCalls {
    final stored = toolCalls;
    if (stored == null || stored.isEmpty) return const [];
    return _toolCalls[stored] ??= List.unmodifiable([
      for (final raw in stored)
        if (ToolCallRecord.tryDecode(raw) case final r?) r,
    ]);
  }
}

extension ChatMessageVersions on ChatMessage {
  /// The other (non-active) versions of this reply, skipping malformed JSON.
  List<ReplyVersion> get decodedOtherVersions {
    final stored = versions;
    if (stored == null || stored.isEmpty) return const [];
    return _versions[stored] ??= List.unmodifiable([
      for (final raw in stored)
        if (ReplyVersion.tryDecode(raw) case final v?) v,
    ]);
  }

  /// Total number of versions (active plus stored alternatives).
  int get versionCount => 1 + decodedOtherVersions.length;

  /// Whether this message has more than one version.
  bool get hasMultipleVersions => decodedOtherVersions.isNotEmpty;

  /// Zero-based index of the currently active version in chronological order.
  int get activeVersionIndex {
    final otherCount = decodedOtherVersions.length;
    if (otherCount == 0) return 0;
    return (activeVersion ?? otherCount).clamp(0, otherCount);
  }

  /// Every version of this reply in chronological order, including the active
  /// one at [activeVersionIndex].
  List<ReplyVersion> allVersions({String? activeModelId}) {
    final others = decodedOtherVersions;
    if (others.isEmpty) {
      return [ReplyVersion.fromMessage(this, modelId: activeModelId)];
    }
    final idx = activeVersionIndex;
    final all = <ReplyVersion>[...others];
    all.insert(idx, ReplyVersion.fromMessage(this, modelId: activeModelId));
    return all;
  }

  /// Appends [newReply] as the newest active version while keeping all earlier
  /// versions (including the previous active one). Caps the total at
  /// [maxVersions] by dropping the oldest non-active version.
  ChatMessage withAddedVersion(
    ChatMessage newReply, {
    String? previousModelId,
    String? newModelId,
    int maxVersions = maxReplyVersions,
  }) {
    final all = [
      ...allVersions(activeModelId: previousModelId),
      ReplyVersion.fromMessage(newReply, modelId: newModelId),
    ];
    var nextActive = all.length - 1;
    final cap = maxVersions < 1 ? 1 : maxVersions;
    while (all.length > cap) {
      if (nextActive > 0) {
        all.removeAt(0);
        nextActive--;
      } else {
        all.removeAt(1);
      }
    }
    return _materializeVersion(
      all,
      activeIndex: nextActive,
      role: newReply.role,
      images: newReply.images,
      attachments: newReply.attachments,
      isEdited: newReply.isEdited,
    );
  }

  /// Returns a copy of this message with version [targetIndex] active, moving
  /// the previously active version into [versions].
  ChatMessage switchToVersion(int targetIndex, {String? activeModelId}) {
    final all = allVersions(activeModelId: activeModelId);
    if (targetIndex < 0 ||
        targetIndex >= all.length ||
        targetIndex == activeVersionIndex) {
      return this;
    }
    return _materializeVersion(
      all,
      activeIndex: targetIndex,
      role: role,
      images: images,
      attachments: attachments,
      isEdited: isEdited,
    );
  }

  /// Deletes the currently active version and activates an immediate neighbour.
  /// Returns `this` unchanged if there is only one version.
  ChatMessage deleteActiveVersion({String? activeModelId}) {
    final all = allVersions(activeModelId: activeModelId);
    if (all.length <= 1) return this;
    final current = activeVersionIndex;
    all.removeAt(current);
    final nextIndex = current >= all.length ? all.length - 1 : current;
    return _materializeVersion(
      all,
      activeIndex: nextIndex,
      role: role,
      images: images,
      attachments: attachments,
      isEdited: isEdited,
    );
  }

  static ChatMessage _materializeVersion(
    List<ReplyVersion> all, {
    required int activeIndex,
    required String role,
    required List<String>? images,
    required List<TextFileAttachment>? attachments,
    required bool? isEdited,
  }) {
    final active = all[activeIndex];
    final others = <String>[
      for (var i = 0; i < all.length; i++)
        if (i != activeIndex) all[i].encode(),
    ];
    return ChatMessage(
      role: role,
      content: active.content,
      timestamp: active.timestamp,
      images: images,
      attachments: attachments,
      thinkingContent: active.thinkingContent,
      citations: active.citations,
      avatarSeed: active.avatarSeed,
      toolCalls: active.toolCalls,
      isEdited: isEdited,
      tokensPerSecond: active.tokensPerSecond,
      versions: others.isEmpty ? null : others,
      activeVersion: others.isEmpty ? null : activeIndex,
      remoteUsage: active.remoteUsage,
      fallback: active.fallback,
    );
  }
}
