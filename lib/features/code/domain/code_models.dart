import 'dart:convert';
import 'dart:typed_data';

import '../../chat/domain/models/chat_message.dart';
import 'agent_models.dart';

export 'agent_models.dart';
export 'code_task_item.dart';

enum ShellBackendType {
  termux,
  avfLinux,
  custom;

  String get label => switch (this) {
        ShellBackendType.termux => 'Termux',
        ShellBackendType.avfLinux => 'Android Linux (AVF)',
        ShellBackendType.custom => 'Custom Bridge',
      };

  String get shortLabel => switch (this) {
        ShellBackendType.termux => 'Termux',
        ShellBackendType.avfLinux => 'AVF Linux',
        ShellBackendType.custom => 'Custom',
      };

  String get wireValue => switch (this) {
        ShellBackendType.termux => 'termux',
        ShellBackendType.avfLinux => 'avf_linux',
        ShellBackendType.custom => 'custom',
      };

  static ShellBackendType fromWire(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'termux':
        return ShellBackendType.termux;
      case 'avf_linux':
      case 'avf':
      case 'debian':
      case 'linux':
        return ShellBackendType.avfLinux;
      default:
        return ShellBackendType.custom;
    }
  }
}

enum CodePermissionMode {
  manual,
  acceptEdits,
  plan,
  build,
  bypassAll;

  String get title => switch (this) {
        CodePermissionMode.manual => 'Manual',
        CodePermissionMode.acceptEdits => 'Accept edits',
        CodePermissionMode.plan => 'Plan',
        CodePermissionMode.build => 'Build',
        CodePermissionMode.bypassAll => 'Bypass all',
      };

  String get description => switch (this) {
        CodePermissionMode.manual => 'Always ask before running or editing',
        CodePermissionMode.acceptEdits =>
          'Auto-accept file edits; ask for shell',
        CodePermissionMode.plan => 'Read-only inspection and planning',
        CodePermissionMode.build => 'Auto-run workspace builds and edits',
        CodePermissionMode.bypassAll => 'Approve everything without asking',
      };

  bool get isDangerous => this == CodePermissionMode.bypassAll;

  static CodePermissionMode fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return CodePermissionMode.manual;
  }
}

class BridgeDevice {
  final String id;
  final String name;
  final ShellBackendType backend;
  final String host;
  final int port;
  final bool isConnected;
  final String? bridgeVersion;
  final bool supportsAgentRelay;
  final String? os;
  final String? arch;
  final String? workspaceRoot;
  final bool wakeLockActive;
  final int activeSessions;
  final int activeJobs;
  final int? latencyMs;
  final DateTime? lastSeenAt;
  final String? lastError;

  const BridgeDevice({
    required this.id,
    required this.name,
    required this.backend,
    this.host = '127.0.0.1',
    this.port = 8765,
    this.isConnected = false,
    this.bridgeVersion,
    this.supportsAgentRelay = false,
    this.os,
    this.arch,
    this.workspaceRoot,
    this.wakeLockActive = false,
    this.activeSessions = 0,
    this.activeJobs = 0,
    this.latencyMs,
    this.lastSeenAt,
    this.lastError,
  });

  String get endpointLabel => '$host:$port';

  Uri get baseUri => Uri(scheme: 'http', host: host, port: port);

  /// Latest recommended `blorple-bridge` version shipped with this release.
  static const String latestBridgeVersion = '1.5.2';

  /// First bridge version that ships the `blorple` CLI (`start`, `update`, etc.).
  static const String blorpleCliMinVersion = '1.3.0';

  /// True when the connected bridge predates v1.2.2 (missing Termux agent
  /// detection fixes and Claude sign-in detection).
  bool get needsBridgeUpdate =>
      isConnected &&
      (!supportsAgentRelay || !_meetsMinVersion(bridgeVersion, 1, 2, 2));

  /// True when the connected bridge includes the `blorple` CLI subcommands
  /// (v1.3.0+).
  bool get supportsBlorpleCli => _meetsMinVersion(bridgeVersion, 1, 3, 0);

  /// Whether `blorple update` works on this bridge. In Termux it could not
  /// look up any address before 1.5.2, so those need the setup command again.
  bool get canUpdateItself =>
      supportsBlorpleCli &&
      (backend != ShellBackendType.termux ||
          _meetsMinVersion(bridgeVersion, 1, 5, 2));

  /// A Termux bridge that may be offline because it can't start: before 1.5.2
  /// some Android versions stopped it at once. Starting it again won't help.
  bool get mayFailToStart =>
      !isConnected &&
      backend == ShellBackendType.termux &&
      bridgeVersion != null &&
      !_meetsMinVersion(bridgeVersion, 1, 5, 2);

  /// True when the connected bridge reports a version older than
  /// [targetVersion] (defaults to [latestBridgeVersion]).
  bool hasBridgeUpdate({String targetVersion = latestBridgeVersion}) =>
      isConnected && !meetsVersion(bridgeVersion, targetVersion);

  /// Compares [raw] against [requiredVersion] (`major.minor.patch`).
  static bool meetsVersion(String? raw, String requiredVersion) {
    final reqParts = requiredVersion
        .trim()
        .replaceFirst(RegExp(r'^v'), '')
        .split('-')
        .first
        .split('.');
    final reqMaj = reqParts.isNotEmpty ? (int.tryParse(reqParts[0]) ?? 0) : 0;
    final reqMin = reqParts.length > 1 ? (int.tryParse(reqParts[1]) ?? 0) : 0;
    final reqPat = reqParts.length > 2 ? (int.tryParse(reqParts[2]) ?? 0) : 0;
    return _meetsMinVersion(raw, reqMaj, reqMin, reqPat);
  }

  static bool _meetsMinVersion(
      String? raw, int reqMaj, int reqMin, int reqPatch) {
    if (raw == null || raw.trim().isEmpty) return false;
    final clean = raw.trim().replaceFirst(RegExp(r'^v'), '').split('-').first;
    final parts = clean.split('.');
    final maj = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 0) : 0;
    final min = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    final pat = parts.length > 2 ? (int.tryParse(parts[2]) ?? 0) : 0;
    if (maj != reqMaj) return maj > reqMaj;
    if (min != reqMin) return min > reqMin;
    return pat >= reqPatch;
  }

  /// True when running on a 32-bit ARM host where 64-bit-only CLIs cannot run.
  bool get is32BitArm {
    final a = (arch ?? '').toLowerCase();
    return a == 'arm' || a == 'armv7l' || a == 'armeabi-v7a' || a == '386';
  }

  BridgeDevice copyWith({
    String? name,
    ShellBackendType? backend,
    String? host,
    int? port,
    bool? isConnected,
    String? bridgeVersion,
    bool? supportsAgentRelay,
    String? os,
    String? arch,
    String? workspaceRoot,
    bool? wakeLockActive,
    int? activeSessions,
    int? activeJobs,
    int? latencyMs,
    DateTime? lastSeenAt,
    String? lastError,
    bool clearError = false,
  }) {
    return BridgeDevice(
      id: id,
      name: name ?? this.name,
      backend: backend ?? this.backend,
      host: host ?? this.host,
      port: port ?? this.port,
      isConnected: isConnected ?? this.isConnected,
      bridgeVersion: bridgeVersion ?? this.bridgeVersion,
      supportsAgentRelay: supportsAgentRelay ?? this.supportsAgentRelay,
      os: os ?? this.os,
      arch: arch ?? this.arch,
      workspaceRoot: workspaceRoot ?? this.workspaceRoot,
      wakeLockActive: wakeLockActive ?? this.wakeLockActive,
      activeSessions: activeSessions ?? this.activeSessions,
      activeJobs: activeJobs ?? this.activeJobs,
      latencyMs: latencyMs ?? this.latencyMs,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'backend': backend.wireValue,
        'host': host,
        'port': port,
        if (bridgeVersion != null) 'bridgeVersion': bridgeVersion,
        'supportsAgentRelay': supportsAgentRelay,
        if (os != null) 'os': os,
        if (arch != null) 'arch': arch,
        if (workspaceRoot != null) 'workspaceRoot': workspaceRoot,
        'wakeLockActive': wakeLockActive,
        if (lastSeenAt != null)
          'lastSeenAt': lastSeenAt!.toUtc().toIso8601String(),
      };

  factory BridgeDevice.fromJson(Map<String, dynamic> json) {
    final rawHost = (json['host'] as String? ?? '127.0.0.1').trim();
    // Always normalize localhost -> 127.0.0.1 to avoid Android VPN/Private DNS issues.
    final safeHost =
        rawHost.toLowerCase() == 'localhost' ? '127.0.0.1' : rawHost;
    return BridgeDevice(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Local Shell',
      backend: ShellBackendType.fromWire(json['backend'] as String?),
      host: safeHost.isEmpty ? '127.0.0.1' : safeHost,
      port: (json['port'] as num?)?.toInt() ?? 8765,
      bridgeVersion: json['bridgeVersion'] as String?,
      supportsAgentRelay: json['supportsAgentRelay'] == true,
      os: json['os'] as String?,
      arch: json['arch'] as String?,
      workspaceRoot: json['workspaceRoot'] as String?,
      wakeLockActive: json['wakeLockActive'] as bool? ?? false,
      lastSeenAt: json['lastSeenAt'] is String
          ? DateTime.tryParse(json['lastSeenAt'] as String)
          : null,
    );
  }
}

class TerminalSessionInfo {
  final String id;
  final String label;
  final String ownerType; // 'user' | 'agent'
  final String ownerId;
  final String cwd;
  final String status; // 'running' | 'exited'
  final int? exitCode;
  final int cols;
  final int rows;
  final DateTime createdAt;
  final String? model;
  final String? seed;

  const TerminalSessionInfo({
    required this.id,
    required this.label,
    required this.ownerType,
    required this.ownerId,
    required this.cwd,
    required this.status,
    this.exitCode,
    this.cols = 80,
    this.rows = 24,
    required this.createdAt,
    this.model,
    this.seed,
  });

  bool get isAgent => ownerType == 'agent';
  bool get isRunning => status == 'running';

  factory TerminalSessionInfo.fromJson(Map<String, dynamic> json) {
    return TerminalSessionInfo(
      id: json['id'] as String,
      label: json['label'] as String? ?? 'Terminal',
      ownerType: json['ownerType'] as String? ?? 'user',
      ownerId: json['ownerId'] as String? ?? '',
      cwd: json['cwd'] as String? ?? '',
      status: json['status'] as String? ?? 'running',
      exitCode: (json['exitCode'] as num?)?.toInt(),
      cols: (json['cols'] as num?)?.toInt() ?? 80,
      rows: (json['rows'] as num?)?.toInt() ?? 24,
      createdAt: json['createdAt'] is String
          ? (DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now())
          : DateTime.now(),
      model: json['model'] as String?,
      seed: json['seed'] as String?,
    );
  }
}

class BridgeJobInfo {
  final String id;
  final String deviceId;
  final String deviceName;
  final ShellBackendType backend;
  final String title;
  final String command;
  final String sessionId;
  final String ownerType;
  final String ownerId;
  final String cwd;
  final String status; // 'running' | 'completed' | 'failed' | 'stopped'
  final int? exitCode;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final int durationMs;
  final String? model;
  final String? seed;
  final String? subagentName;

  const BridgeJobInfo({
    required this.id,
    required this.deviceId,
    required this.deviceName,
    required this.backend,
    required this.title,
    required this.command,
    required this.sessionId,
    required this.ownerType,
    required this.ownerId,
    required this.cwd,
    required this.status,
    this.exitCode,
    required this.startedAt,
    this.finishedAt,
    required this.durationMs,
    this.model,
    this.seed,
    this.subagentName,
  });

  bool get isRunning => status == 'running';

  String get elapsedLabel {
    final totalSec = (isRunning
            ? DateTime.now().toUtc().difference(startedAt.toUtc()).inSeconds
            : (durationMs / 1000).round())
        .clamp(0, 86400 * 7);
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return mins > 0 ? '${mins}m ${secs}s' : '${secs}s';
  }

  factory BridgeJobInfo.fromJson(
    Map<String, dynamic> json, {
    required BridgeDevice device,
  }) {
    return BridgeJobInfo(
      id: json['id'] as String,
      deviceId: device.id,
      deviceName: device.name,
      backend: device.backend,
      title: json['title'] as String? ?? 'Shell command',
      command: json['command'] as String? ?? '',
      sessionId: json['sessionId'] as String? ?? '',
      ownerType: json['ownerType'] as String? ?? 'agent',
      ownerId: json['ownerId'] as String? ?? '',
      cwd: json['cwd'] as String? ?? '',
      status: json['status'] as String? ?? 'completed',
      exitCode: (json['exitCode'] as num?)?.toInt(),
      startedAt: json['startedAt'] is String
          ? (DateTime.tryParse(json['startedAt'] as String) ?? DateTime.now())
          : DateTime.now(),
      finishedAt: json['finishedAt'] is String
          ? DateTime.tryParse(json['finishedAt'] as String)
          : null,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      model: json['model'] as String?,
      seed: json['seed'] as String?,
      subagentName: json['subagentName'] as String?,
    );
  }
}

class BridgeArtifact {
  final String name;
  final String path;
  final String mimeType;
  final int size;
  final String base64Data;

  const BridgeArtifact({
    required this.name,
    required this.path,
    required this.mimeType,
    required this.size,
    required this.base64Data,
  });

  Uint8List get bytes => base64Decode(base64Data);

  bool get isImage => mimeType.startsWith('image/');

  bool get isTextLike =>
      mimeType.startsWith('text/') ||
      mimeType.contains('json') ||
      mimeType.contains('xml') ||
      name.endsWith('.md') ||
      name.endsWith('.csv') ||
      name.endsWith('.py') ||
      name.endsWith('.dart') ||
      name.endsWith('.js') ||
      name.endsWith('.ts') ||
      name.endsWith('.sh');

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'path': path,
        'mimeType': mimeType,
        'size': size,
        'base64': base64Data,
      };

  factory BridgeArtifact.fromJson(Map<String, dynamic> json) {
    return BridgeArtifact(
      name: json['name'] as String? ?? 'artifact',
      path: json['path'] as String? ?? '',
      mimeType: json['mimeType'] as String? ?? 'application/octet-stream',
      size: (json['size'] as num?)?.toInt() ?? 0,
      base64Data: json['base64'] as String? ?? '',
    );
  }
}

class CodeSession {
  final String id;
  final String title;
  final String? deviceId;
  final String terminalSessionId;
  final CodeEngineKind engine;
  final String? agentSessionId;
  final String model;
  final String? reasoningLevel;
  final CodePermissionMode permissionMode;
  final bool egressFilterEnabled;
  final List<ChatMessage> messages;
  final List<BridgeArtifact> artifacts;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String status; // 'idle' | 'running' | 'stopped'

  const CodeSession({
    required this.id,
    required this.title,
    this.deviceId,
    required this.terminalSessionId,
    this.engine = CodeEngineKind.local,
    this.agentSessionId,
    required this.model,
    this.reasoningLevel,
    this.permissionMode = CodePermissionMode.manual,
    this.egressFilterEnabled = false,
    this.messages = const [],
    this.artifacts = const [],
    required this.createdAt,
    required this.updatedAt,
    this.status = 'idle',
  });

  bool get isCloudAgent => engine.isCloudAgent;

  CodeSession copyWith({
    String? title,
    String? deviceId,
    String? terminalSessionId,
    CodeEngineKind? engine,
    String? agentSessionId,
    bool clearAgentSessionId = false,
    String? model,
    String? reasoningLevel,
    bool clearReasoningLevel = false,
    CodePermissionMode? permissionMode,
    bool? egressFilterEnabled,
    List<ChatMessage>? messages,
    List<BridgeArtifact>? artifacts,
    DateTime? updatedAt,
    String? status,
  }) {
    final nextEngine = engine ?? this.engine;
    final rawMode = permissionMode ?? this.permissionMode;
    final safeMode = rawMode;
    return CodeSession(
      id: id,
      title: title ?? this.title,
      deviceId: deviceId ?? this.deviceId,
      terminalSessionId: terminalSessionId ?? this.terminalSessionId,
      engine: nextEngine,
      agentSessionId:
          clearAgentSessionId ? null : (agentSessionId ?? this.agentSessionId),
      model: model ?? this.model,
      reasoningLevel:
          clearReasoningLevel ? null : (reasoningLevel ?? this.reasoningLevel),
      permissionMode: safeMode,
      egressFilterEnabled: egressFilterEnabled ?? this.egressFilterEnabled,
      messages: messages ?? this.messages,
      artifacts: artifacts ?? this.artifacts,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        if (deviceId != null) 'deviceId': deviceId,
        'terminalSessionId': terminalSessionId,
        'engine': engine.wireId,
        if (agentSessionId != null) 'agentSessionId': agentSessionId,
        'model': model,
        if (reasoningLevel != null) 'reasoningLevel': reasoningLevel,
        'permissionMode': permissionMode.name,
        if (egressFilterEnabled) 'egressFilterEnabled': true,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'status': status,
        'messages': [
          for (final m in messages)
            {
              'role': m.role,
              'content': m.content,
              'timestamp': m.timestamp.toUtc().toIso8601String(),
              if (m.thinkingContent != null)
                'thinkingContent': m.thinkingContent,
              if (m.toolCalls != null) 'toolCalls': m.toolCalls,
              if (m.images != null) 'images': m.images,
            },
        ],
        'artifacts': [for (final a in artifacts) a.toJson()],
      };

  factory CodeSession.fromJson(Map<String, dynamic> json) {
    final rawMsgs = json['messages'] as List? ?? const [];
    final msgs = <ChatMessage>[];
    for (final raw in rawMsgs) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final encodedCalls = (map['toolCalls'] as List?)
          ?.whereType<String>()
          .toList(growable: false);
      msgs.add(
        ChatMessage(
          role: map['role'] as String? ?? 'user',
          content: map['content'] as String? ?? '',
          timestamp: map['timestamp'] is String
              ? (DateTime.tryParse(map['timestamp'] as String) ??
                  DateTime.now())
              : DateTime.now(),
          thinkingContent: map['thinkingContent'] as String?,
          images: (map['images'] as List?)?.whereType<String>().toList(),
          toolCalls: encodedCalls,
        ),
      );
    }
    final rawArts = json['artifacts'] as List? ?? const [];
    final arts = <BridgeArtifact>[
      for (final raw in rawArts)
        if (raw is Map) BridgeArtifact.fromJson(Map<String, dynamic>.from(raw)),
    ];
    final engine = CodeEngineKind.fromWire(json['engine'] as String?);
    final mode = CodePermissionMode.fromName(json['permissionMode'] as String?);
    return CodeSession(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'New session',
      deviceId: json['deviceId'] as String?,
      terminalSessionId:
          json['terminalSessionId'] as String? ?? 'agent_${json['id']}',
      engine: engine,
      agentSessionId: json['agentSessionId'] as String?,
      model: json['model'] as String? ?? '',
      reasoningLevel: json['reasoningLevel'] as String?,
      permissionMode: mode,
      egressFilterEnabled: json['egressFilterEnabled'] == true,
      messages: msgs,
      artifacts: arts,
      createdAt: json['createdAt'] is String
          ? (DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now())
          : DateTime.now(),
      updatedAt: json['updatedAt'] is String
          ? (DateTime.tryParse(json['updatedAt'] as String) ?? DateTime.now())
          : DateTime.now(),
      status: json['status'] as String? ?? 'idle',
    );
  }
}

/// Display label for an agent reasoning level id ("xhigh" -> "X-High").
String formatReasoningLevel(String raw) {
  final id = raw.trim();
  if (id.isEmpty) return id;
  if (id.toLowerCase() == 'xhigh') return 'X-High';
  // The model decides.
  if (id.toLowerCase() == 'default') return 'Auto';
  return id
      .split(RegExp(r'[_\-\s]+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
}
