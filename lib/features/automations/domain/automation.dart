/// Source watched by a scheduled local automation.
enum AutomationSourceType {
  url,
  rssFeed,
  projectFiles,
  notes;

  bool get usesNetwork =>
      this == AutomationSourceType.url || this == AutomationSourceType.rssFeed;

  static AutomationSourceType fromName(Object? raw) {
    if (raw is String) {
      for (final value in AutomationSourceType.values) {
        if (value.name == raw) return value;
      }
    }
    return AutomationSourceType.url;
  }
}

/// Periodic check cadence presets (all >= Android WorkManager's 15-min floor).
enum AutomationSchedulePreset {
  hourly(Duration(hours: 1)),
  every6Hours(Duration(hours: 6)),
  daily(Duration(hours: 24));

  final Duration interval;

  const AutomationSchedulePreset(this.interval);

  static AutomationSchedulePreset fromName(Object? raw) {
    if (raw is String) {
      for (final value in AutomationSchedulePreset.values) {
        if (value.name == raw) return value;
      }
    }
    return AutomationSchedulePreset.every6Hours;
  }
}

/// Latest status recorded for an automation.
enum AutomationRunStatus {
  idle,
  unchanged,
  queued,
  completed,
  blocked,
  error;

  static AutomationRunStatus fromName(Object? raw) {
    if (raw is String) {
      for (final value in AutomationRunStatus.values) {
        if (value.name == raw) return value;
      }
    }
    return AutomationRunStatus.idle;
  }
}

/// Event kind stored in per-automation history.
enum AutomationHistoryKind {
  checkedUnchanged,
  changeDetected,
  ran,
  blocked,
  error;

  static AutomationHistoryKind fromName(Object? raw) {
    if (raw is String) {
      for (final value in AutomationHistoryKind.values) {
        if (value.name == raw) return value;
      }
    }
    return AutomationHistoryKind.checkedUnchanged;
  }
}

/// Removes any embedded URL credentials (`user:pass@`) before saving or export.
String sanitizeAutomationUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final parsed = Uri.tryParse(trimmed);
  if (parsed == null || parsed.userInfo.isEmpty) return trimmed;
  return parsed.replace(userInfo: '').toString();
}

class AutomationSource {
  final AutomationSourceType type;
  final String? url;
  final String? projectId;
  final String? noteId;
  final String? prompt;

  const AutomationSource({
    required this.type,
    this.url,
    this.projectId,
    this.noteId,
    this.prompt,
  });

  AutomationSource copyWith({
    AutomationSourceType? type,
    Object? url = _automationUnset,
    Object? projectId = _automationUnset,
    Object? noteId = _automationUnset,
    Object? prompt = _automationUnset,
  }) {
    return AutomationSource(
      type: type ?? this.type,
      url: identical(url, _automationUnset) ? this.url : url as String?,
      projectId: identical(projectId, _automationUnset)
          ? this.projectId
          : projectId as String?,
      noteId:
          identical(noteId, _automationUnset) ? this.noteId : noteId as String?,
      prompt:
          identical(prompt, _automationUnset) ? this.prompt : prompt as String?,
    );
  }

  AutomationSource sanitizedForBackup() {
    final cleanUrl = url == null ? null : sanitizeAutomationUrl(url!);
    return AutomationSource(
      type: type,
      url: cleanUrl != null && cleanUrl.isNotEmpty ? cleanUrl : null,
      projectId: projectId,
      noteId: noteId,
      prompt: prompt,
    );
  }

  Map<String, dynamic> toJson() {
    final cleanUrl = url == null ? null : sanitizeAutomationUrl(url!);
    return {
      'type': type.name,
      if (cleanUrl != null && cleanUrl.isNotEmpty) 'url': cleanUrl,
      if (projectId != null && projectId!.isNotEmpty) 'projectId': projectId,
      if (noteId != null && noteId!.isNotEmpty) 'noteId': noteId,
      if (prompt != null && prompt!.trim().isNotEmpty) 'prompt': prompt!.trim(),
    };
  }

  factory AutomationSource.fromJson(Map<String, dynamic> json) {
    final rawUrl = json['url'];
    final rawProjectId = json['projectId'];
    final rawNoteId = json['noteId'];
    final rawPrompt = json['prompt'];
    final cleanUrl = rawUrl is String ? sanitizeAutomationUrl(rawUrl) : null;
    return AutomationSource(
      type: AutomationSourceType.fromName(json['type']),
      url: cleanUrl != null && cleanUrl.isNotEmpty ? cleanUrl : null,
      projectId: rawProjectId is String && rawProjectId.trim().isNotEmpty
          ? rawProjectId.trim()
          : null,
      noteId: rawNoteId is String && rawNoteId.trim().isNotEmpty
          ? rawNoteId.trim()
          : null,
      prompt: rawPrompt is String && rawPrompt.trim().isNotEmpty
          ? rawPrompt.trim()
          : null,
    );
  }
}

class AutomationSchedule {
  static const Duration minimumInterval = Duration(minutes: 15);

  final AutomationSchedulePreset preset;
  final bool wifiOnly;
  final bool autoRunWhenOpen;

  const AutomationSchedule({
    this.preset = AutomationSchedulePreset.every6Hours,
    this.wifiOnly = false,
    this.autoRunWhenOpen = true,
  });

  Duration get interval =>
      preset.interval < minimumInterval ? minimumInterval : preset.interval;

  AutomationSchedule copyWith({
    AutomationSchedulePreset? preset,
    bool? wifiOnly,
    bool? autoRunWhenOpen,
  }) {
    return AutomationSchedule(
      preset: preset ?? this.preset,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      autoRunWhenOpen: autoRunWhenOpen ?? this.autoRunWhenOpen,
    );
  }

  Map<String, dynamic> toJson() => {
        'preset': preset.name,
        'wifiOnly': wifiOnly,
        'autoRunWhenOpen': autoRunWhenOpen,
      };

  factory AutomationSchedule.fromJson(Map<String, dynamic> json) {
    return AutomationSchedule(
      preset: AutomationSchedulePreset.fromName(json['preset']),
      wifiOnly: json['wifiOnly'] == true,
      autoRunWhenOpen: json['autoRunWhenOpen'] != false,
    );
  }
}

class AutomationRunResult {
  final AutomationRunStatus status;
  final String? summary;
  final int changeCount;
  final String? chatSessionId;
  final String? errorMessage;
  final DateTime updatedAt;

  const AutomationRunResult({
    required this.status,
    this.summary,
    this.changeCount = 0,
    this.chatSessionId,
    this.errorMessage,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'status': status.name,
        if (summary != null && summary!.isNotEmpty) 'summary': summary,
        'changeCount': changeCount,
        if (chatSessionId != null && chatSessionId!.isNotEmpty)
          'chatSessionId': chatSessionId,
        if (errorMessage != null && errorMessage!.isNotEmpty)
          'errorMessage': errorMessage,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory AutomationRunResult.fromJson(Map<String, dynamic> json) {
    final updatedRaw = json['updatedAt'];
    final updatedAt = updatedRaw is String
        ? DateTime.tryParse(updatedRaw) ?? DateTime.now().toUtc()
        : DateTime.now().toUtc();
    return AutomationRunResult(
      status: AutomationRunStatus.fromName(json['status']),
      summary: json['summary'] is String ? json['summary'] as String : null,
      changeCount: (json['changeCount'] as num?)?.toInt() ?? 0,
      chatSessionId: json['chatSessionId'] is String
          ? json['chatSessionId'] as String
          : null,
      errorMessage: json['errorMessage'] is String
          ? json['errorMessage'] as String
          : null,
      updatedAt: updatedAt,
    );
  }
}

/// Queued change payload waiting for foreground model execution.
class AutomationPendingRun {
  final DateTime detectedAt;
  final int changeCount;
  final String changeSummary;
  final String payloadText;
  final String sourceHash;

  const AutomationPendingRun({
    required this.detectedAt,
    required this.changeCount,
    required this.changeSummary,
    required this.payloadText,
    required this.sourceHash,
  });

  Map<String, dynamic> toJson() => {
        'detectedAt': detectedAt.toUtc().toIso8601String(),
        'changeCount': changeCount,
        'changeSummary': changeSummary,
        'payloadText': payloadText,
        'sourceHash': sourceHash,
      };

  factory AutomationPendingRun.fromJson(Map<String, dynamic> json) {
    final detectedRaw = json['detectedAt'];
    final detectedAt = detectedRaw is String
        ? DateTime.tryParse(detectedRaw) ?? DateTime.now().toUtc()
        : DateTime.now().toUtc();
    return AutomationPendingRun(
      detectedAt: detectedAt,
      changeCount: (json['changeCount'] as num?)?.toInt() ?? 1,
      changeSummary: json['changeSummary'] is String
          ? json['changeSummary'] as String
          : '',
      payloadText:
          json['payloadText'] is String ? json['payloadText'] as String : '',
      sourceHash:
          json['sourceHash'] is String ? json['sourceHash'] as String : '',
    );
  }
}

class AutomationHistoryEntry {
  final String id;
  final DateTime timestamp;
  final AutomationHistoryKind kind;
  final int changeCount;
  final String? message;
  final String? chatSessionId;

  const AutomationHistoryEntry({
    required this.id,
    required this.timestamp,
    required this.kind,
    this.changeCount = 0,
    this.message,
    this.chatSessionId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toUtc().toIso8601String(),
        'kind': kind.name,
        'changeCount': changeCount,
        if (message != null && message!.isNotEmpty) 'message': message,
        if (chatSessionId != null && chatSessionId!.isNotEmpty)
          'chatSessionId': chatSessionId,
      };

  factory AutomationHistoryEntry.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final tsRaw = json['timestamp'];
    return AutomationHistoryEntry(
      id: id is String && id.isNotEmpty ? id : 'entry',
      timestamp: tsRaw is String
          ? DateTime.tryParse(tsRaw) ?? DateTime.now().toUtc()
          : DateTime.now().toUtc(),
      kind: AutomationHistoryKind.fromName(json['kind']),
      changeCount: (json['changeCount'] as num?)?.toInt() ?? 0,
      message: json['message'] is String ? json['message'] as String : null,
      chatSessionId: json['chatSessionId'] is String
          ? json['chatSessionId'] as String
          : null,
    );
  }
}

/// A scheduled local automation stored as a JSON map in `automations_v1`.
///
/// Background checks compare source fingerprints without loading any model;
/// model execution happens only when the app is open.
class Automation {
  static const int maxHistoryEntries = 30;
  static const int maxSeenItemIds = 200;

  final String id;
  final String name;
  final String personaId;
  final String? projectId;
  final AutomationSource source;
  final AutomationSchedule schedule;
  final String? lastHash;
  final String? lastEtag;
  final String? lastModified;
  final List<String> seenItemIds;
  final DateTime? lastCheckedAt;
  final DateTime? lastRunAt;
  final AutomationRunResult? lastResult;
  final AutomationPendingRun? pendingRun;
  final List<AutomationHistoryEntry> history;
  final bool enabled;
  final DateTime createdAt;
  final DateTime updatedAt;

  Automation({
    required this.id,
    required this.name,
    required this.personaId,
    this.projectId,
    required this.source,
    this.schedule = const AutomationSchedule(),
    this.lastHash,
    this.lastEtag,
    this.lastModified,
    List<String> seenItemIds = const [],
    this.lastCheckedAt,
    this.lastRunAt,
    this.lastResult,
    this.pendingRun,
    List<AutomationHistoryEntry> history = const [],
    this.enabled = true,
    required this.createdAt,
    DateTime? updatedAt,
  })  : seenItemIds = List.unmodifiable(
          seenItemIds.length > maxSeenItemIds
              ? seenItemIds.sublist(seenItemIds.length - maxSeenItemIds)
              : seenItemIds,
        ),
        history = List.unmodifiable(
          history.length > maxHistoryEntries
              ? history.sublist(0, maxHistoryEntries)
              : history,
        ),
        updatedAt = updatedAt ?? createdAt;

  bool get hasPendingRun => pendingRun != null;

  Automation copyWith({
    String? id,
    String? name,
    String? personaId,
    Object? projectId = _automationUnset,
    AutomationSource? source,
    AutomationSchedule? schedule,
    Object? lastHash = _automationUnset,
    Object? lastEtag = _automationUnset,
    Object? lastModified = _automationUnset,
    List<String>? seenItemIds,
    Object? lastCheckedAt = _automationUnset,
    Object? lastRunAt = _automationUnset,
    Object? lastResult = _automationUnset,
    Object? pendingRun = _automationUnset,
    List<AutomationHistoryEntry>? history,
    bool? enabled,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Automation(
      id: id ?? this.id,
      name: name ?? this.name,
      personaId: personaId ?? this.personaId,
      projectId: identical(projectId, _automationUnset)
          ? this.projectId
          : projectId as String?,
      source: source ?? this.source,
      schedule: schedule ?? this.schedule,
      lastHash: identical(lastHash, _automationUnset)
          ? this.lastHash
          : lastHash as String?,
      lastEtag: identical(lastEtag, _automationUnset)
          ? this.lastEtag
          : lastEtag as String?,
      lastModified: identical(lastModified, _automationUnset)
          ? this.lastModified
          : lastModified as String?,
      seenItemIds: seenItemIds ?? this.seenItemIds,
      lastCheckedAt: identical(lastCheckedAt, _automationUnset)
          ? this.lastCheckedAt
          : lastCheckedAt as DateTime?,
      lastRunAt: identical(lastRunAt, _automationUnset)
          ? this.lastRunAt
          : lastRunAt as DateTime?,
      lastResult: identical(lastResult, _automationUnset)
          ? this.lastResult
          : lastResult as AutomationRunResult?,
      pendingRun: identical(pendingRun, _automationUnset)
          ? this.pendingRun
          : pendingRun as AutomationPendingRun?,
      history: history ?? this.history,
      enabled: enabled ?? this.enabled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'personaId': personaId,
        'projectId': projectId,
        'source': source.toJson(),
        'schedule': schedule.toJson(),
        'lastHash': lastHash,
        'lastEtag': lastEtag,
        'lastModified': lastModified,
        'seenItemIds': seenItemIds,
        'lastCheckedAt': lastCheckedAt?.toUtc().toIso8601String(),
        'lastRunAt': lastRunAt?.toUtc().toIso8601String(),
        'lastResult': lastResult?.toJson(),
        'pendingRun': pendingRun?.toJson(),
        'history': history.map((entry) => entry.toJson()).toList(),
        'enabled': enabled,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  /// Secret-free representation exported into encrypted/JSON backups.
  Map<String, dynamic> toBackupJson() => {
        'id': id,
        'name': name,
        'personaId': personaId,
        'projectId': projectId,
        'source': source.sanitizedForBackup().toJson(),
        'schedule': schedule.toJson(),
        'lastHash': lastHash,
        'lastEtag': lastEtag,
        'lastModified': lastModified,
        'seenItemIds': seenItemIds,
        'lastCheckedAt': lastCheckedAt?.toUtc().toIso8601String(),
        'lastRunAt': lastRunAt?.toUtc().toIso8601String(),
        'lastResult': lastResult?.toJson(),
        'history': history.map((entry) => entry.toJson()).toList(),
        'enabled': enabled,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory Automation.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final personaId = json['personaId'];
    final createdRaw = json['createdAt'];
    if (id is! String ||
        id.trim().isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        personaId is! String ||
        personaId.trim().isEmpty ||
        createdRaw is! String) {
      throw const FormatException(
        'Automation record is missing required fields.',
      );
    }
    final createdAt = DateTime.parse(createdRaw);
    final updatedRaw = json['updatedAt'];
    final updatedAt =
        updatedRaw is String ? DateTime.parse(updatedRaw) : createdAt;

    final rawProjectId = json['projectId'];
    final rawSource = json['source'];
    final source = rawSource is Map
        ? AutomationSource.fromJson(Map<String, dynamic>.from(rawSource))
        : const AutomationSource(type: AutomationSourceType.url);
    final rawSchedule = json['schedule'];
    final schedule = rawSchedule is Map
        ? AutomationSchedule.fromJson(Map<String, dynamic>.from(rawSchedule))
        : const AutomationSchedule();

    final seenIds = <String>[];
    final rawSeen = json['seenItemIds'];
    if (rawSeen is List) {
      for (final item in rawSeen) {
        if (item is String && item.isNotEmpty && !seenIds.contains(item)) {
          seenIds.add(item);
        }
      }
    }

    final history = <AutomationHistoryEntry>[];
    final rawHistory = json['history'];
    if (rawHistory is List) {
      for (final item in rawHistory) {
        if (item is Map) {
          history.add(
            AutomationHistoryEntry.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final rawLastResult = json['lastResult'];
    final lastResult = rawLastResult is Map
        ? AutomationRunResult.fromJson(Map<String, dynamic>.from(rawLastResult))
        : null;
    final rawPending = json['pendingRun'];
    final pendingRun = rawPending is Map
        ? AutomationPendingRun.fromJson(Map<String, dynamic>.from(rawPending))
        : null;

    DateTime? parseOptionalDate(Object? raw) =>
        raw is String ? DateTime.tryParse(raw) : null;

    return Automation(
      id: id,
      name: name,
      personaId: personaId,
      projectId: rawProjectId is String && rawProjectId.trim().isNotEmpty
          ? rawProjectId.trim()
          : null,
      source: source,
      schedule: schedule,
      lastHash: json['lastHash'] is String ? json['lastHash'] as String : null,
      lastEtag: json['lastEtag'] is String ? json['lastEtag'] as String : null,
      lastModified: json['lastModified'] is String
          ? json['lastModified'] as String
          : null,
      seenItemIds: seenIds,
      lastCheckedAt: parseOptionalDate(json['lastCheckedAt']),
      lastRunAt: parseOptionalDate(json['lastRunAt']),
      lastResult: lastResult,
      pendingRun: pendingRun,
      history: history,
      enabled: json['enabled'] != false,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

const Object _automationUnset = Object();
