import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

import '../features/automations/domain/automation.dart';
import '../features/rag/domain/document.dart';
import 'network_gateway.dart';
import 'network_policy_service.dart';
import 'storage_service.dart';
import 'vector_store_service.dart';

enum AutomationCheckStatus {
  unchanged,
  changed,
  blocked,
  error,
}

class AutomationCheckOutcome {
  final AutomationCheckStatus status;
  final int changeCount;
  final String changeSummary;
  final String? payloadText;
  final String? newHash;
  final String? etag;
  final String? lastModified;
  final List<String>? seenItemIds;
  final String? errorMessage;
  final bool blockedByOffline;

  const AutomationCheckOutcome({
    required this.status,
    this.changeCount = 0,
    this.changeSummary = '',
    this.payloadText,
    this.newHash,
    this.etag,
    this.lastModified,
    this.seenItemIds,
    this.errorMessage,
    this.blockedByOffline = false,
  });

  factory AutomationCheckOutcome.unchanged({
    String? newHash,
    String? etag,
    String? lastModified,
    List<String>? seenItemIds,
  }) =>
      AutomationCheckOutcome(
        status: AutomationCheckStatus.unchanged,
        newHash: newHash,
        etag: etag,
        lastModified: lastModified,
        seenItemIds: seenItemIds,
      );

  factory AutomationCheckOutcome.changed({
    required int changeCount,
    required String changeSummary,
    required String payloadText,
    required String newHash,
    String? etag,
    String? lastModified,
    List<String>? seenItemIds,
  }) =>
      AutomationCheckOutcome(
        status: AutomationCheckStatus.changed,
        changeCount: changeCount,
        changeSummary: changeSummary,
        payloadText: payloadText,
        newHash: newHash,
        etag: etag,
        lastModified: lastModified,
        seenItemIds: seenItemIds,
      );

  factory AutomationCheckOutcome.blocked(String message) =>
      AutomationCheckOutcome(
        status: AutomationCheckStatus.blocked,
        errorMessage: message,
        blockedByOffline: true,
      );

  factory AutomationCheckOutcome.error(String message) =>
      AutomationCheckOutcome(
        status: AutomationCheckStatus.error,
        errorMessage: message,
      );
}

class ParsedFeedItem {
  final String id;
  final String title;
  final String link;
  final String summary;
  final String published;

  const ParsedFeedItem({
    required this.id,
    required this.title,
    this.link = '',
    this.summary = '',
    this.published = '',
  });
}

/// Pure-Dart source change checker for scheduled automations.
///
/// Never loads or runs any LLM model. Every network request flows through
/// [NetworkGateway] and [NetworkPolicyService], so Strict Offline blocks
/// network sources with an explicit reason.
class AutomationChecker {
  static const int maxPayloadChars = 12000;
  static const int maxFeedItemsInPayload = 15;
  static const int maxDocExcerptChars = 2500;

  final NetworkGateway _gateway;
  final StorageService _storage;
  final VectorStoreService? _vectorStore;
  final Uuid _uuid;

  AutomationChecker({
    required NetworkGateway gateway,
    required StorageService storage,
    VectorStoreService? vectorStore,
    Uuid uuid = const Uuid(),
  })  : _gateway = gateway,
        _storage = storage,
        _vectorStore = vectorStore,
        _uuid = uuid;

  Future<AutomationCheckOutcome> check(Automation automation) async {
    try {
      switch (automation.source.type) {
        case AutomationSourceType.url:
          return await _checkUrl(automation);
        case AutomationSourceType.rssFeed:
          return await _checkRssFeed(automation);
        case AutomationSourceType.projectFiles:
          return await _checkProjectFiles(automation);
        case AutomationSourceType.notes:
          return _checkNotes(automation);
      }
    } on NetworkPolicyError catch (error) {
      return AutomationCheckOutcome.blocked(error.message);
    } catch (error) {
      return AutomationCheckOutcome.error(_safeErrorMessage(error));
    }
  }

  /// Applies [outcome] to [automation] without invoking any model.
  ///
  /// When changes are detected, queues a single [AutomationPendingRun] (or
  /// updates the queued payload if another change arrived before the user
  /// opened the app) and updates fingerprints so unchanged re-checks skip work.
  Automation applyCheckOutcome(
    Automation automation,
    AutomationCheckOutcome outcome, {
    DateTime? now,
  }) {
    final timestamp = (now ?? DateTime.now()).toUtc();
    final history = List<AutomationHistoryEntry>.from(automation.history);

    void record(AutomationHistoryEntry entry) {
      history.insert(0, entry);
      if (history.length > Automation.maxHistoryEntries) {
        history.removeRange(Automation.maxHistoryEntries, history.length);
      }
    }

    switch (outcome.status) {
      case AutomationCheckStatus.unchanged:
        record(
          AutomationHistoryEntry(
            id: _uuid.v4(),
            timestamp: timestamp,
            kind: AutomationHistoryKind.checkedUnchanged,
          ),
        );
        return automation.copyWith(
          lastHash: outcome.newHash ?? automation.lastHash,
          lastEtag: outcome.etag ?? automation.lastEtag,
          lastModified: outcome.lastModified ?? automation.lastModified,
          seenItemIds: outcome.seenItemIds ?? automation.seenItemIds,
          lastCheckedAt: timestamp,
          lastResult: automation.hasPendingRun
              ? automation.lastResult
              : AutomationRunResult(
                  status: AutomationRunStatus.unchanged,
                  updatedAt: timestamp,
                ),
          history: history,
          updatedAt: timestamp,
        );

      case AutomationCheckStatus.changed:
        final existingPending = automation.pendingRun;
        final combinedCount =
            (existingPending?.changeCount ?? 0) + outcome.changeCount;
        final combinedPayload = existingPending == null ||
                existingPending.payloadText.trim().isEmpty
            ? (outcome.payloadText ?? '')
            : _truncate(
                '${outcome.payloadText ?? ''}\n\n---\n\n${existingPending.payloadText}',
                maxPayloadChars,
              );
        final changeSummary = outcome.changeSummary.isNotEmpty
            ? outcome.changeSummary
            : (combinedCount == 1
                ? '1 change to summarize'
                : '$combinedCount changes to summarize');
        record(
          AutomationHistoryEntry(
            id: _uuid.v4(),
            timestamp: timestamp,
            kind: AutomationHistoryKind.changeDetected,
            changeCount: outcome.changeCount,
            message: outcome.changeSummary,
          ),
        );
        return automation.copyWith(
          lastHash: outcome.newHash ?? automation.lastHash,
          lastEtag: outcome.etag ?? automation.lastEtag,
          lastModified: outcome.lastModified ?? automation.lastModified,
          seenItemIds: outcome.seenItemIds ?? automation.seenItemIds,
          lastCheckedAt: timestamp,
          lastResult: AutomationRunResult(
            status: AutomationRunStatus.queued,
            summary: changeSummary,
            changeCount: combinedCount,
            updatedAt: timestamp,
          ),
          pendingRun: AutomationPendingRun(
            detectedAt: timestamp,
            changeCount: combinedCount,
            changeSummary: changeSummary,
            payloadText: _truncate(combinedPayload, maxPayloadChars),
            sourceHash: outcome.newHash ?? '',
          ),
          history: history,
          updatedAt: timestamp,
        );

      case AutomationCheckStatus.blocked:
        final msg = outcome.errorMessage ?? 'Blocked by Strict Offline Mode';
        record(
          AutomationHistoryEntry(
            id: _uuid.v4(),
            timestamp: timestamp,
            kind: AutomationHistoryKind.blocked,
            message: msg,
          ),
        );
        return automation.copyWith(
          lastCheckedAt: timestamp,
          lastResult: AutomationRunResult(
            status: AutomationRunStatus.blocked,
            errorMessage: msg,
            updatedAt: timestamp,
          ),
          history: history,
          updatedAt: timestamp,
        );

      case AutomationCheckStatus.error:
        final msg = outcome.errorMessage ?? 'Check failed.';
        record(
          AutomationHistoryEntry(
            id: _uuid.v4(),
            timestamp: timestamp,
            kind: AutomationHistoryKind.error,
            message: msg,
          ),
        );
        return automation.copyWith(
          lastCheckedAt: timestamp,
          lastResult: AutomationRunResult(
            status: AutomationRunStatus.error,
            errorMessage: msg,
            updatedAt: timestamp,
          ),
          history: history,
          updatedAt: timestamp,
        );
    }
  }

  Future<AutomationCheckOutcome> _checkUrl(Automation automation) async {
    final uri = _parseSourceUri(automation.source.url);
    if (uri == null) {
      return AutomationCheckOutcome.error('Invalid URL.');
    }

    final headers = _conditionalHeaders(automation);
    final response = await _gateway.get(
      uri,
      purpose: ConnectionPurpose.automationCheck,
      trigger: 'automation_check',
      infoSent: 'HTTP GET for scheduled URL change check',
      headers: headers,
    );

    final etag = _headerValue(response.headers, 'etag') ?? automation.lastEtag;
    final lastModified = _headerValue(response.headers, 'last-modified') ??
        automation.lastModified;

    if (response.statusCode == 304) {
      return AutomationCheckOutcome.unchanged(
        newHash: automation.lastHash,
        etag: etag,
        lastModified: lastModified,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return AutomationCheckOutcome.error('HTTP ${response.statusCode}');
    }

    final text = extractReadableText(response.body);
    final hash = sha256Hex(text);
    if (automation.lastHash != null && automation.lastHash == hash) {
      return AutomationCheckOutcome.unchanged(
        newHash: hash,
        etag: etag,
        lastModified: lastModified,
      );
    }

    final excerpt = _truncate(text, maxPayloadChars);
    final summary =
        automation.lastHash == null ? 'Initial page snapshot' : '1 page change';
    return AutomationCheckOutcome.changed(
      changeCount: 1,
      changeSummary: summary,
      payloadText: 'URL: ${sanitizeAutomationUrl(uri.toString())}\n\n$excerpt',
      newHash: hash,
      etag: etag,
      lastModified: lastModified,
    );
  }

  Future<AutomationCheckOutcome> _checkRssFeed(Automation automation) async {
    final uri = _parseSourceUri(automation.source.url);
    if (uri == null) {
      return AutomationCheckOutcome.error('Invalid feed URL.');
    }

    final headers = _conditionalHeaders(automation);
    final response = await _gateway.get(
      uri,
      purpose: ConnectionPurpose.automationCheck,
      trigger: 'automation_check',
      infoSent: 'HTTP GET for scheduled feed change check',
      headers: headers,
    );

    final etag = _headerValue(response.headers, 'etag') ?? automation.lastEtag;
    final lastModified = _headerValue(response.headers, 'last-modified') ??
        automation.lastModified;

    if (response.statusCode == 304) {
      return AutomationCheckOutcome.unchanged(
        newHash: automation.lastHash,
        etag: etag,
        lastModified: lastModified,
        seenItemIds: automation.seenItemIds,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return AutomationCheckOutcome.error('HTTP ${response.statusCode}');
    }

    final items = parseFeedItems(response.body);
    if (items.isEmpty) {
      final hash = sha256Hex(extractReadableText(response.body));
      if (automation.lastHash != null && automation.lastHash == hash) {
        return AutomationCheckOutcome.unchanged(
          newHash: hash,
          etag: etag,
          lastModified: lastModified,
          seenItemIds: automation.seenItemIds,
        );
      }
      return AutomationCheckOutcome.error('No feed items found.');
    }

    final seenSet = automation.seenItemIds.toSet();
    final newItems = seenSet.isEmpty
        ? items
        : items.where((item) => !seenSet.contains(item.id)).toList();

    final mergedSeen = <String>[
      ...automation.seenItemIds,
      for (final item in items)
        if (!seenSet.contains(item.id)) item.id,
    ];
    final boundedSeen = mergedSeen.length > Automation.maxSeenItemIds
        ? mergedSeen.sublist(mergedSeen.length - Automation.maxSeenItemIds)
        : mergedSeen;
    final hash = sha256Hex(boundedSeen.join('\n'));

    if (newItems.isEmpty) {
      return AutomationCheckOutcome.unchanged(
        newHash: hash,
        etag: etag,
        lastModified: lastModified,
        seenItemIds: boundedSeen,
      );
    }

    final buffer = StringBuffer()
      ..writeln('Feed: ${sanitizeAutomationUrl(uri.toString())}')
      ..writeln('New items (${newItems.length}):')
      ..writeln();
    for (final item in newItems.take(maxFeedItemsInPayload)) {
      buffer.writeln('- ${item.title}');
      if (item.published.isNotEmpty) {
        buffer.writeln('  Date: ${item.published}');
      }
      if (item.link.isNotEmpty) {
        buffer.writeln('  Link: ${sanitizeAutomationUrl(item.link)}');
      }
      if (item.summary.isNotEmpty) {
        buffer.writeln('  ${_truncate(item.summary, 600)}');
      }
      buffer.writeln();
    }

    final summary = newItems.length == 1
        ? '1 new feed item'
        : '${newItems.length} new feed items';
    return AutomationCheckOutcome.changed(
      changeCount: newItems.length,
      changeSummary: summary,
      payloadText: _truncate(buffer.toString().trim(), maxPayloadChars),
      newHash: hash,
      etag: etag,
      lastModified: lastModified,
      seenItemIds: boundedSeen,
    );
  }

  Future<AutomationCheckOutcome> _checkProjectFiles(
    Automation automation,
  ) async {
    final projectId = automation.source.projectId ?? automation.projectId;
    if (projectId == null || projectId.trim().isEmpty) {
      return AutomationCheckOutcome.error('No project selected.');
    }
    final vectorStore = _vectorStore;
    if (vectorStore == null) {
      return AutomationCheckOutcome.error('Document store is unavailable.');
    }

    final project = _storage.getProject(projectId);
    final listedIds = project?.documentIds.toSet() ?? const <String>{};
    final allDocs = await vectorStore.getAllDocuments();
    final docs = allDocs
        .where(
            (doc) => doc.projectId == projectId || listedIds.contains(doc.id))
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));

    if (docs.isEmpty && automation.lastHash == null) {
      return AutomationCheckOutcome.unchanged();
    }

    final docFingerprints = <String, String>{};
    final orderedKeys = <String>[];
    for (final doc in docs) {
      final fp = _documentFingerprint(doc);
      docFingerprints[doc.id] = fp;
      orderedKeys.add(fp);
    }

    final hash = sha256Hex(orderedKeys.join('\n'));
    if (automation.lastHash != null && automation.lastHash == hash) {
      return AutomationCheckOutcome.unchanged(
        newHash: hash,
        seenItemIds: orderedKeys,
      );
    }

    final previous = automation.seenItemIds.toSet();
    final changedDocs = docs
        .where((doc) => !previous.contains(docFingerprints[doc.id]))
        .toList();

    final buffer = StringBuffer();
    if (project != null) {
      buffer.writeln('Project: ${project.name}');
    }
    if (changedDocs.isEmpty) {
      buffer.writeln('Project files changed (files removed or updated).');
      buffer.writeln('Current files (${docs.length}):');
      for (final doc in docs) {
        buffer.writeln('- ${doc.title}');
      }
    } else {
      buffer.writeln('New or updated files (${changedDocs.length}):');
      buffer.writeln();
      for (final doc in changedDocs) {
        buffer.writeln('### ${doc.title}');
        final chunks = await vectorStore.getChunksForDocument(doc.id);
        final combinedText = chunks.map((c) => c.content.trim()).join('\n');
        if (combinedText.isNotEmpty) {
          buffer.writeln(_truncate(combinedText, maxDocExcerptChars));
        } else {
          buffer.writeln('(${doc.totalChunks} chunks indexed)');
        }
        buffer.writeln();
      }
    }

    final count = changedDocs.isEmpty ? 1 : changedDocs.length;
    final summary = count == 1 ? '1 file changed' : '$count files changed';
    return AutomationCheckOutcome.changed(
      changeCount: count,
      changeSummary: summary,
      payloadText: _truncate(buffer.toString().trim(), maxPayloadChars),
      newHash: hash,
      seenItemIds: orderedKeys,
    );
  }

  AutomationCheckOutcome _checkNotes(Automation automation) {
    final allNotes = _storage.getLocalNotes();
    final targetId = automation.source.noteId;
    final notes = targetId != null && targetId.isNotEmpty
        ? allNotes.where((n) => n['id'] == targetId).toList()
        : allNotes.toList();
    notes.sort(
      (a, b) => (a['id'] as String? ?? '').compareTo(b['id'] as String? ?? ''),
    );

    if (targetId != null && targetId.isNotEmpty && notes.isEmpty) {
      return AutomationCheckOutcome.error('Selected note was not found.');
    }
    if (notes.isEmpty && automation.lastHash == null) {
      return AutomationCheckOutcome.unchanged();
    }

    final noteFingerprints = <String, String>{};
    final orderedKeys = <String>[];
    for (final note in notes) {
      final id = note['id'] as String? ?? '';
      final title = note['title'] as String? ?? '';
      final content = note['content'] as String? ?? '';
      final stamp =
          (note['updatedAt'] ?? note['createdAt'] ?? '').toString().trim();
      final fp = '$id|$stamp|${sha256Hex('$title\n$content')}';
      noteFingerprints[id] = fp;
      orderedKeys.add(fp);
    }

    final hash = sha256Hex(orderedKeys.join('\n'));
    if (automation.lastHash != null && automation.lastHash == hash) {
      return AutomationCheckOutcome.unchanged(
        newHash: hash,
        seenItemIds: orderedKeys,
      );
    }

    final previous = automation.seenItemIds.toSet();
    final changedNotes = notes.where((note) {
      final id = note['id'] as String? ?? '';
      return !previous.contains(noteFingerprints[id]);
    }).toList();

    final buffer = StringBuffer();
    if (changedNotes.isEmpty) {
      buffer.writeln('Notes updated (${notes.length} remaining).');
    } else {
      buffer.writeln('Updated notes (${changedNotes.length}):');
      buffer.writeln();
      for (final note in changedNotes) {
        final title = (note['title'] as String? ?? 'Untitled').trim();
        final content = (note['content'] as String? ?? '').trim();
        buffer.writeln('### $title');
        buffer.writeln(content);
        buffer.writeln();
      }
    }

    final count = changedNotes.isEmpty ? 1 : changedNotes.length;
    final summary = count == 1 ? '1 note changed' : '$count notes changed';
    return AutomationCheckOutcome.changed(
      changeCount: count,
      changeSummary: summary,
      payloadText: _truncate(buffer.toString().trim(), maxPayloadChars),
      newHash: hash,
      seenItemIds: orderedKeys,
    );
  }

  static String _documentFingerprint(IngestedDocument doc) {
    final contentHash = doc.metadata['contentHash']?.toString() ?? '';
    return '${doc.id}|${doc.title}|${doc.ingestedAt.toUtc().toIso8601String()}|${doc.totalChunks}|${doc.sizeBytes}|$contentHash';
  }

  static Uri? _parseSourceUri(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') return null;
    return uri;
  }

  static Map<String, String>? _conditionalHeaders(Automation automation) {
    final headers = <String, String>{};
    if (automation.lastEtag != null && automation.lastEtag!.isNotEmpty) {
      headers['If-None-Match'] = automation.lastEtag!;
    }
    if (automation.lastModified != null &&
        automation.lastModified!.isNotEmpty) {
      headers['If-Modified-Since'] = automation.lastModified!;
    }
    return headers.isEmpty ? null : headers;
  }

  static String? _headerValue(Map<String, String> headers, String name) {
    final target = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target && entry.value.trim().isNotEmpty) {
        return entry.value.trim();
      }
    }
    return null;
  }

  static String sha256Hex(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  static String _truncate(String input, int maxChars) {
    if (input.length <= maxChars) return input;
    return '${input.substring(0, maxChars).trimRight()}…';
  }

  static String _safeErrorMessage(Object error) {
    final text = error.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    return text.length > 180 ? '${text.substring(0, 180)}…' : text;
  }

  /// Strips scripts, styles, comments, and markup tags to produce deterministic
  /// visible text for page hashing and summarization.
  static String extractReadableText(String html) {
    var cleaned = html
        .replaceAll(
          RegExp(r'<!--[\s\S]*?-->', caseSensitive: false),
          ' ',
        )
        .replaceAll(
          RegExp(
            r'<(script|style|noscript|svg|head)\b[^>]*>[\s\S]*?</\1>',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'<[^>]+>'), ' ');
    cleaned = decodeXmlEntities(cleaned);
    return cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Parses RSS 2.0 `<item>` and Atom `<entry>` feeds in pure Dart.
  static List<ParsedFeedItem> parseFeedItems(String xml) {
    final items = <ParsedFeedItem>[];
    final seenIds = <String>{};

    final rssBlocks = RegExp(
      r'<item\b[^>]*>([\s\S]*?)</item>',
      caseSensitive: false,
    ).allMatches(xml);
    for (final match in rssBlocks) {
      final block = match.group(1) ?? '';
      final title = _extractTagText(block, 'title');
      final link = _extractTagText(block, 'link');
      final guid = _extractTagText(block, 'guid');
      final description = _extractTagText(block, 'description');
      final content = _extractTagText(block, 'content:encoded');
      final published = _extractTagText(block, 'pubDate');
      final id = guid.isNotEmpty
          ? guid
          : (link.isNotEmpty
              ? link
              : sha256Hex('$title|$published|$description'));
      if (id.isEmpty || !seenIds.add(id)) continue;
      items.add(
        ParsedFeedItem(
          id: id,
          title: title.isEmpty ? id : title,
          link: link,
          summary: extractReadableText(
            description.isNotEmpty ? description : content,
          ),
          published: published,
        ),
      );
    }

    if (items.isNotEmpty) return items;

    final atomBlocks = RegExp(
      r'<entry\b[^>]*>([\s\S]*?)</entry>',
      caseSensitive: false,
    ).allMatches(xml);
    for (final match in atomBlocks) {
      final block = match.group(1) ?? '';
      final title = _extractTagText(block, 'title');
      final atomId = _extractTagText(block, 'id');
      final link = _extractAtomLink(block);
      final summary = _extractTagText(block, 'summary');
      final content = _extractTagText(block, 'content');
      final updated = _extractTagText(block, 'updated');
      final published = _extractTagText(block, 'published');
      final date = published.isNotEmpty ? published : updated;
      final id = atomId.isNotEmpty
          ? atomId
          : (link.isNotEmpty ? link : sha256Hex('$title|$date'));
      if (id.isEmpty || !seenIds.add(id)) continue;
      items.add(
        ParsedFeedItem(
          id: id,
          title: title.isEmpty ? id : title,
          link: link,
          summary: extractReadableText(summary.isNotEmpty ? summary : content),
          published: date,
        ),
      );
    }

    return items;
  }

  static String _extractTagText(String block, String tagName) {
    final escaped = RegExp.escape(tagName);
    final match = RegExp(
      '<$escaped\\b[^>]*>([\\s\\S]*?)</$escaped>',
      caseSensitive: false,
    ).firstMatch(block);
    if (match == null) return '';
    var raw = (match.group(1) ?? '').trim();
    final cdata = RegExp(r'^<!\[CDATA\[([\s\S]*?)\]\]>$').firstMatch(raw);
    if (cdata != null) {
      raw = cdata.group(1) ?? '';
    }
    return decodeXmlEntities(raw).trim();
  }

  static String _extractAtomLink(String block) {
    final hrefMatch = RegExp(
      r'''<link\b[^>]*\bhref\s*=\s*["']([^"']+)["']''',
      caseSensitive: false,
    ).firstMatch(block);
    if (hrefMatch != null) {
      return decodeXmlEntities(hrefMatch.group(1) ?? '').trim();
    }
    return _extractTagText(block, 'link');
  }

  static String decodeXmlEntities(String text) {
    if (!text.contains('&')) return text;
    var out = text
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
    out = out.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1)!, radix: 16);
      return code != null && code > 0 && code <= 0x10FFFF
          ? String.fromCharCode(code)
          : m.group(0)!;
    });
    out = out.replaceAllMapped(RegExp(r'&#([0-9]+);'), (m) {
      final code = int.tryParse(m.group(1)!);
      return code != null && code > 0 && code <= 0x10FFFF
          ? String.fromCharCode(code)
          : m.group(0)!;
    });
    return out;
  }
}
