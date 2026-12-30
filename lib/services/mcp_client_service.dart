import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:http/http.dart' as http;

import '../core/constants/app_constants.dart';
import 'app_secret_service.dart';
import 'local_mcp_command.dart';
import 'mcp_oauth_service.dart';
import 'network_gateway.dart';
import 'network_policy_service.dart';
import 'storage_service.dart';
import 'tool_calling_service.dart';

/// How the app reaches an MCP server.
enum McpTransportMode {
  /// Try Streamable HTTP first; automatically fall back to legacy SSE if the
  /// server responds with an SSE endpoint handshake.
  auto('Auto (HTTP + SSE)'),

  /// MCP 2025 Streamable HTTP (`POST` JSON-RPC returning JSON or SSE).
  streamableHttp('Streamable HTTP'),

  /// Legacy MCP HTTP+SSE (`GET` event stream yielding `endpoint`, `POST` RPC).
  sse('Legacy SSE'),

  /// A program on a paired device, started by its bridge. The bridge carries
  /// JSON-RPC between the program's stdin and stdout and this app.
  stdio('Program');

  const McpTransportMode(this.label);
  final String label;

  static McpTransportMode parse(Object? raw) => McpTransportMode.values
      .firstWhere((m) => m.name == raw, orElse: () => McpTransportMode.auto);
}

/// One tool discovered from a remote MCP server via `tools/list`.
class McpToolDescriptor {
  final String serverId;
  final String serverName;
  final String toolName;
  final String description;
  final Map<String, dynamic> inputSchema;

  /// The server says this tool only reads. A hint, not a guarantee.
  final bool readOnly;

  const McpToolDescriptor({
    required this.serverId,
    required this.serverName,
    required this.toolName,
    required this.description,
    required this.inputSchema,
    this.readOnly = false,
  });

  static const _readWords = {
    'get', 'list', 'search', 'query', 'fetch', 'read', 'find', 'retrieve', //
    'view', 'describe', 'count', 'resolve',
  };
  static const _writeWords = {
    'create', 'update', 'add', 'write', 'append', 'insert', 'save', 'edit', //
    'delete', 'remove', 'move', 'send', 'post', 'put', 'patch', 'set',
    'upload', 'archive', 'merge', 'close', 'assign', 'publish', 'rename',
    'complete', 'reply', 'duplicate', 'upsert',
  };

  /// Whether this tool changes something, as far as its name tells. Most
  /// servers give no [readOnly] hint, and a wrong guess only costs a notice.
  bool get writes {
    if (readOnly) return false;
    final words = toolName
        .replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .toLowerCase()
        .split(RegExp('[^a-z]+'));
    return !words.any(_readWords.contains) && words.any(_writeWords.contains);
  }

  static String sanitizeSlug(String raw) {
    final clean = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return clean.isEmpty ? 'tool' : clean;
  }

  /// Whether [other] is this tool exactly as it was when it was approved.
  bool sameDefinitionAs(McpToolDescriptor other) =>
      toolName == other.toolName &&
      description == other.description &&
      readOnly == other.readOnly &&
      jsonEncode(_sorted(inputSchema)) ==
          jsonEncode(_sorted(other.inputSchema));

  static Object? _sorted(Object? value) => switch (value) {
        Map() => {
            for (final key in value.keys.map((k) => '$k').toList()..sort())
              key: _sorted(value[key]),
          },
        List() => [for (final item in value) _sorted(item)],
        _ => value,
      };

  /// Tool name registered inside [ToolCallingService] (`mcp__<server>__<tool>`).
  String get registeredName =>
      'mcp__${sanitizeSlug(serverId)}__${sanitizeSlug(toolName)}';

  Map<String, dynamic> toJson() => {
        'serverId': serverId,
        'serverName': serverName,
        'toolName': toolName,
        'description': description,
        'inputSchema': inputSchema,
        if (readOnly) 'readOnly': true,
      };

  factory McpToolDescriptor.fromJson(
    Map<String, dynamic> json, {
    String? fallbackServerId,
    String? fallbackServerName,
  }) {
    final rawSchema = json['inputSchema'];
    return McpToolDescriptor(
      serverId: (json['serverId'] as String?) ?? fallbackServerId ?? 'mcp',
      serverName:
          (json['serverName'] as String?) ?? fallbackServerName ?? 'MCP',
      toolName: (json['toolName'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      inputSchema: rawSchema is Map
          ? Map<String, dynamic>.from(rawSchema)
          : const {'type': 'object', 'properties': <String, dynamic>{}},
      readOnly: json['readOnly'] == true,
    );
  }
}

/// Persisted configuration for one general-purpose MCP tool server.
///
/// Auth tokens are stored separately in [AppSecretService] (secure storage)
/// and never written into plain settings storage.
class McpToolServerConfig {
  final String id;
  final String name;
  final String url;
  final McpTransportMode transport;
  final String authHeader;
  final bool enabled;
  final List<McpToolDescriptor> cachedTools;
  final List<String> pinnedTools;

  /// Tools the server marks as read-only run without asking first.
  final bool readsWithoutAsking;

  /// For [McpTransportMode.stdio]: the paired device that runs the server, the
  /// approved program with its arguments, and the names of the variables it
  /// gets. The values are kept on that device only.
  final String? deviceId;
  final List<String> command;
  final List<String> environmentNames;

  bool get isLocalProgram => transport == McpTransportMode.stdio;

  const McpToolServerConfig({
    required this.id,
    required this.name,
    required this.url,
    this.transport = McpTransportMode.auto,
    this.authHeader = 'Authorization',
    this.enabled = true,
    this.cachedTools = const [],
    this.pinnedTools = const [],
    this.readsWithoutAsking = false,
    this.deviceId,
    this.command = const [],
    this.environmentNames = const [],
  });

  /// Registered tool IDs (`mcp__<server>__<tool>`) pinned on this server.
  Set<String> get pinnedRegisteredToolIds {
    final serverSlug = McpToolDescriptor.sanitizeSlug(id);
    return {
      for (final name in pinnedTools)
        if (name.trim().isNotEmpty)
          name.startsWith('mcp__')
              ? name
              : 'mcp__${serverSlug}__${McpToolDescriptor.sanitizeSlug(name)}',
    };
  }

  String get host => Uri.tryParse(url)?.host ?? url;

  /// HTTPS anywhere; plain HTTP only on loopback or private LAN.
  static String? validateUrl(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.host.isEmpty) return 'Enter a valid server URL.';
    if (uri.scheme == 'https') return null;
    if (uri.scheme != 'http') return 'Use an https:// address.';
    if (NetworkPolicyService().isLocalNetwork(uri)) return null;
    return 'Plain http:// is only allowed on this device or your local network.';
  }

  McpToolServerConfig copyWith({
    String? name,
    String? url,
    McpTransportMode? transport,
    String? authHeader,
    bool? enabled,
    List<McpToolDescriptor>? cachedTools,
    List<String>? pinnedTools,
    bool? readsWithoutAsking,
    List<String>? environmentNames,
  }) =>
      McpToolServerConfig(
        id: id,
        name: name ?? this.name,
        url: url ?? this.url,
        transport: transport ?? this.transport,
        authHeader: authHeader ?? this.authHeader,
        enabled: enabled ?? this.enabled,
        cachedTools: cachedTools ?? this.cachedTools,
        pinnedTools: pinnedTools ?? this.pinnedTools,
        readsWithoutAsking: readsWithoutAsking ?? this.readsWithoutAsking,
        deviceId: deviceId,
        command: command,
        environmentNames: environmentNames ?? this.environmentNames,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'transport': transport.name,
        'authHeader': authHeader,
        'enabled': enabled,
        'cachedTools': [for (final tool in cachedTools) tool.toJson()],
        if (pinnedTools.isNotEmpty) 'pinnedTools': pinnedTools,
        if (readsWithoutAsking) 'readsWithoutAsking': true,
        if (deviceId != null) 'deviceId': deviceId,
        if (command.isNotEmpty) 'command': command,
        if (environmentNames.isNotEmpty) 'environmentNames': environmentNames,
      };

  factory McpToolServerConfig.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? 'mcp';
    final name = json['name'] as String? ?? 'MCP Server';
    final rawTools = json['cachedTools'];
    final tools = rawTools is List
        ? rawTools
            .whereType<Map>()
            .map(
              (m) => McpToolDescriptor.fromJson(
                Map<String, dynamic>.from(m),
                fallbackServerId: id,
                fallbackServerName: name,
              ),
            )
            .where((t) => t.toolName.isNotEmpty)
            .toList()
        : const <McpToolDescriptor>[];
    final rawPinned = json['pinnedTools'];
    final pinned = rawPinned is List
        ? rawPinned
            .whereType<String>()
            .map((name) => name.trim())
            .where((name) => name.isNotEmpty)
            .toSet()
            .toList(growable: false)
        : const <String>[];
    return McpToolServerConfig(
      id: id,
      name: name,
      url: json['url'] as String? ?? '',
      transport: McpTransportMode.parse(json['transport']),
      authHeader: json['authHeader'] as String? ?? 'Authorization',
      enabled: json['enabled'] as bool? ?? true,
      cachedTools: tools,
      pinnedTools: pinned,
      readsWithoutAsking: json['readsWithoutAsking'] == true,
      deviceId: json['deviceId'] as String?,
      command: [...?(json['command'] as List?)?.whereType<String>()],
      environmentNames: [
        ...?(json['environmentNames'] as List?)?.whereType<String>(),
      ],
    );
  }
}

class McpClientException implements Exception {
  final String message;

  /// The server wants the user to sign in, or to sign in again.
  final bool needsSignIn;

  const McpClientException(this.message, {this.needsSignIn = false});

  @override
  String toString() => message;
}

/// The server no longer knows the session, so it did not run the request.
class _McpSessionLost extends McpClientException {
  const _McpSessionLost(super.message);
}

/// General-purpose MCP client supporting both Streamable HTTP (2025-06-18) and
/// legacy HTTP+SSE endpoints, routed through [NetworkGateway] so Strict
/// Offline Mode and the network audit log apply automatically.
class McpToolClient {
  static const String protocolVersion = '2025-06-18';

  final McpToolServerConfig config;
  final String? authToken;
  final NetworkGateway _gateway;
  final http.Client? _httpClient;
  final Duration timeout;

  String? _sessionId;
  String? _negotiatedVersion;
  Future<void>? _handshake;
  bool _legacyOnly = false;
  Future<_SseSession>? _sse;
  Timer? _sseIdle;
  int _nextId = 1;

  /// How long an unused stream of the older transport stays open.
  static const _sseKeep = Duration(minutes: 1);

  McpToolClient({
    required this.config,
    this.authToken,
    NetworkGateway? gateway,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 25),
  })  : _gateway = gateway ?? NetworkGateway(),
        _httpClient = httpClient;

  Map<String, String> _headers({bool acceptSseOnly = false}) {
    final token = authToken?.trim();
    final headerName = config.authHeader.trim().isEmpty
        ? 'Authorization'
        : config.authHeader.trim();
    String? authValue;
    if (token != null && token.isNotEmpty) {
      authValue =
          headerName.toLowerCase() == 'authorization' && !token.contains(' ')
              ? 'Bearer $token'
              : token;
    }
    return {
      'Accept': acceptSseOnly
          ? 'text/event-stream'
          : 'application/json, text/event-stream',
      if (!acceptSseOnly) 'Content-Type': 'application/json',
      if (authValue != null) headerName: authValue,
      if (_sessionId != null) 'Mcp-Session-Id': _sessionId!,
      if (_negotiatedVersion != null)
        'MCP-Protocol-Version': _negotiatedVersion!,
    };
  }

  Future<http.Response> _post(
    Uri uri,
    Map<String, dynamic> payload, {
    required String infoSent,
  }) async {
    if (config.isLocalProgram) infoSent = 'Local program (stdio): $infoSent';
    final encoded = jsonEncode(payload);
    final headers = _headers();
    if (_httpClient != null) {
      return _httpClient
          .post(uri, headers: headers, body: encoded)
          .timeout(timeout);
    }
    try {
      return await _gateway
          .post(
            uri,
            purpose: ConnectionPurpose.remoteInference,
            trigger: 'mcp_tool_${config.id}',
            infoSent: infoSent,
            headers: headers,
            body: encoded,
          )
          .timeout(timeout);
    } on SocketException {
      if (config.isLocalProgram) throw McpToolRegistry._bridgeStopped;
      rethrow;
    } on http.ClientException {
      if (config.isLocalProgram) throw McpToolRegistry._bridgeStopped;
      rethrow;
    }
  }

  /// Greets the server once. A failed greeting can be tried again.
  Future<void> initialize() {
    if (config.transport == McpTransportMode.sse) return Future.value();
    return _handshake ??= _greet().onError<Object>((error, stack) {
      _handshake = null;
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<void> _greet() async {
    final result = await _rpcStreamable(
      'initialize',
      {
        'protocolVersion': protocolVersion,
        'capabilities': <String, dynamic>{},
        'clientInfo': {'name': 'blorple', 'version': '1.0'},
      },
      infoSent: 'MCP initialize handshake',
    );
    final negotiated = result['protocolVersion'];
    _negotiatedVersion = negotiated is String ? negotiated : protocolVersion;
    try {
      await _rpcStreamable(
        'notifications/initialized',
        const {},
        notification: true,
        infoSent: 'MCP initialized notification',
      );
    } catch (_) {
      // Some servers ignore notifications/initialized; handshake succeeded.
    }
  }

  /// Whether [other] talks to the same server in the same way.
  bool sameTarget(McpToolClient other) =>
      config.url == other.config.url &&
      config.transport == other.config.transport &&
      config.authHeader == other.config.authHeader &&
      authToken == other.authToken;

  /// Forgets the session and closes the stream, if there is one.
  void close() {
    _sessionId = null;
    _negotiatedVersion = null;
    _handshake = null;
    _closeSse();
  }

  void _closeSse() {
    _sseIdle?.cancel();
    final open = _sse;
    _sse = null;
    open?.then((session) => session.close(), onError: (_) {});
  }

  /// Runs [action], and once more on a new session when the server forgot one
  /// that was kept from an earlier call.
  Future<T> _onSession<T>(Future<T> Function() action) async {
    final handshake = _handshake;
    final sse = _sse;
    try {
      return await action();
    } on _McpSessionLost {
      if (handshake == null && sse == null) rethrow;
      // Another call may have started a new session already.
      if (identical(handshake, _handshake) && identical(sse, _sse)) close();
      return action();
    }
  }

  /// Connects, and says whether the server only speaks the legacy transport.
  /// Falling back is decided here, before any tool runs: repeating a failed
  /// call over the other transport could do the same thing twice.
  Future<bool> _useSse(Future<void> Function() probeSse) async {
    if (_legacyOnly || config.transport == McpTransportMode.sse) return true;
    try {
      await initialize();
      return false;
    } catch (error) {
      if (config.transport != McpTransportMode.auto ||
          (error is McpClientException && error.needsSignIn)) {
        rethrow;
      }
      try {
        await probeSse();
        return _legacyOnly = true;
      } on McpClientException catch (sseError) {
        if (sseError.needsSignIn) rethrow;
        throw error;
      } catch (_) {
        throw error;
      }
    }
  }

  Future<List<McpToolDescriptor>> listTools() => _onSession(_listTools);

  Future<List<McpToolDescriptor>> _listTools() async {
    List<McpToolDescriptor>? legacy;
    if (await _useSse(() async => legacy = await _listToolsViaSse())) {
      return legacy ?? await _listToolsViaSse();
    }
    final tools = <McpToolDescriptor>[];
    String? cursor;
    // Servers with many tools send them in pages.
    for (var page = 0; page < 20; page++) {
      final result = await _rpcStreamable(
        'tools/list',
        {if (cursor != null) 'cursor': cursor},
        infoSent: 'MCP tools/list discovery',
      );
      tools.addAll(_parseToolsList(result));
      final next = result['nextCursor'];
      if (next is! String || next.isEmpty || next == cursor) break;
      cursor = next;
    }
    return tools;
  }

  Future<String> callTool(
    String toolName,
    Map<String, dynamic> arguments,
  ) async {
    final params = {'name': toolName, 'arguments': arguments};
    final result = await _onSession(
      () async => await _useSse(_listToolsViaSse)
          ? await _rpcSse('tools/call', params)
          : await _rpcStreamable(
              'tools/call',
              params,
              infoSent: 'MCP tool call "$toolName"',
            ),
    );

    if (result['isError'] == true) {
      final errText = formatToolResult(result);
      throw McpClientException(
        errText.isEmpty ? 'MCP tool "$toolName" returned an error.' : errText,
      );
    }
    return formatToolResult(result);
  }

  Future<Map<String, dynamic>> _rpcStreamable(
    String method,
    Map<String, dynamic> params, {
    bool notification = false,
    required String infoSent,
  }) async {
    final id = notification ? null : _nextId++;
    final hadSession = _sessionId != null;
    final response = await _post(
      Uri.parse(config.url),
      {
        'jsonrpc': '2.0',
        if (id != null) 'id': id,
        'method': method,
        'params': params,
      },
      infoSent: infoSent,
    );

    final session = response.headers['mcp-session-id'];
    if (session != null && session.isNotEmpty) _sessionId = session;

    if (config.isLocalProgram && response.statusCode >= 400) {
      throw _bridgeError(response);
    }
    if (response.statusCode == 401) throw _signInNeeded();
    if (response.statusCode >= 400) {
      final message = 'MCP server returned HTTP ${response.statusCode}: '
          '${response.body.length > 180 ? response.body.substring(0, 180) : response.body}';
      throw hadSession && _unknownSession(response.statusCode)
          ? _McpSessionLost(message)
          : McpClientException(message);
    }
    if (notification) return const {};

    final decoded = decodeRpcResponse(response, id!);
    if (decoded == null) {
      throw const McpClientException(
          'MCP server returned no matching JSON-RPC reply.');
    }
    final error = decoded['error'];
    if (error is Map) {
      throw McpClientException('${error['message'] ?? 'MCP JSON-RPC error'}');
    }
    final res = decoded['result'];
    return res is Map ? Map<String, dynamic>.from(res) : const {};
  }

  static bool _unknownSession(int status) => status == 404 || status == 400;

  Future<List<McpToolDescriptor>> _listToolsViaSse() async =>
      _parseToolsList(await _rpcSse('tools/list', const {}));

  /// Legacy MCP SSE transport: a `GET` stream names the address to `POST` to
  /// and carries the replies. The stream is kept for the next call.
  Future<Map<String, dynamic>> _rpcSse(
    String method,
    Map<String, dynamic> params,
  ) async {
    final baseUri = Uri.parse(config.url);
    final policy = NetworkPolicyService();
    if (policy.isStrictOfflineMode && !policy.isLoopback(baseUri)) {
      _closeSse();
      throw McpClientException(
        'Blocked by Strict Offline Mode: ${baseUri.host}',
      );
    }
    _sseIdle?.cancel();
    final last = _sse;
    final kept = await last?.then<_SseSession?>((s) => s, onError: (_) => null);
    if (kept != null && kept.closed && identical(_sse, last)) _sse = null;
    final opening = _sse ??= _openSse(baseUri);
    final _SseSession session;
    try {
      session = await opening;
    } catch (_) {
      if (identical(_sse, opening)) _sse = null;
      rethrow;
    }
    session.waiting++;
    try {
      return await _sendSse(session, method, params);
    } finally {
      session.waiting--;
      if (session.waiting == 0 && identical(_sse, opening)) {
        _sseIdle?.cancel();
        _sseIdle = Timer(_sseKeep, _closeSse);
      }
    }
  }

  Future<_SseSession> _openSse(Uri baseUri) async {
    final session = _SseSession(
      _httpClient ?? http.Client(),
      ownsClient: _httpClient == null,
    );
    try {
      final request = http.Request('GET', baseUri)
        ..headers.addAll(_headers(acceptSseOnly: true));
      final streamed = await session.client.send(request).timeout(timeout);
      if (streamed.statusCode == 401) throw _signInNeeded();
      if (streamed.statusCode >= 400) {
        throw McpClientException(
          'SSE endpoint returned HTTP ${streamed.statusCode}.',
        );
      }
      session.listen(streamed.stream, baseUri);
      await session.endpoint.future.timeout(timeout);
      await _sendSse(session, 'initialize', {
        'protocolVersion': protocolVersion,
        'capabilities': <String, dynamic>{},
        'clientInfo': {'name': 'blorple', 'version': '1.0'},
      });
      return session;
    } catch (_) {
      session.close();
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _sendSse(
    _SseSession session,
    String method,
    Map<String, dynamic> params,
  ) async {
    final postUri = await session.endpoint.future;
    final id = _nextId++;
    final waiter = Completer<Map<String, dynamic>>();
    // The stream may fail while the request is still being sent.
    waiter.future.ignore();
    session.pending[id] = waiter;
    try {
      final resp = await session.client
          .post(
            postUri,
            headers: _headers(),
            body: jsonEncode({
              'jsonrpc': '2.0',
              'id': id,
              'method': method,
              'params': params,
            }),
          )
          .timeout(timeout);

      if (resp.statusCode >= 400) {
        final message = 'MCP SSE POST failed with HTTP ${resp.statusCode}.';
        throw _unknownSession(resp.statusCode)
            ? _McpSessionLost(message)
            : McpClientException(message);
      }

      // Some servers return the JSON-RPC reply synchronously in the POST body.
      final message =
          decodeRpcResponse(resp, id) ?? await waiter.future.timeout(timeout);
      final err = message['error'];
      if (err is Map) {
        throw McpClientException('${err['message'] ?? 'MCP error'}');
      }
      final result = message['result'];
      return result is Map ? Map<String, dynamic>.from(result) : const {};
    } finally {
      session.pending.remove(id);
    }
  }

  McpClientException _signInNeeded() => McpClientException(
        '${config.name} needs you to sign in.',
        needsSignIn: true,
      );

  List<McpToolDescriptor> _parseToolsList(Map<String, dynamic> result) {
    final rawTools = result['tools'];
    if (rawTools is! List) return const [];
    final out = <McpToolDescriptor>[];
    for (final item in rawTools) {
      if (item is! Map) continue;
      final name = (item['name'] as String?)?.trim() ?? '';
      if (name.isEmpty) continue;
      final desc = (item['description'] as String?)?.trim() ??
          'Tool provided by ${config.name}.';
      final rawSchema = item['inputSchema'];
      final schema = rawSchema is Map
          ? Map<String, dynamic>.from(rawSchema)
          : const {'type': 'object', 'properties': <String, dynamic>{}};
      out.add(
        McpToolDescriptor(
          serverId: config.id,
          serverName: config.name,
          toolName: name,
          description: desc,
          inputSchema: schema,
          readOnly: item['annotations'] is Map &&
              (item['annotations'] as Map)['readOnlyHint'] == true,
        ),
      );
    }
    return out;
  }

  /// Extracts a JSON-RPC reply with [id] from either a JSON body or an SSE
  /// `text/event-stream` response body.
  static Map<String, dynamic>? decodeRpcResponse(
    http.Response response,
    int id,
  ) {
    final body = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
    if (body.isEmpty) return null;
    final contentType = response.headers['content-type'] ?? '';
    final candidates = <dynamic>[];

    if (contentType.contains('text/event-stream') ||
        body.startsWith('event:') ||
        body.startsWith('data:')) {
      final buf = StringBuffer();
      for (final line in const LineSplitter().convert(body)) {
        if (line.startsWith('data:')) {
          buf.write(line.substring(5).trimLeft());
        } else if (line.trim().isEmpty && buf.isNotEmpty) {
          candidates.add(_tryJson(buf.toString()));
          buf.clear();
        }
      }
      if (buf.isNotEmpty) candidates.add(_tryJson(buf.toString()));
    } else {
      candidates.add(_tryJson(body));
    }

    for (final candidate in candidates) {
      final list = candidate is List ? candidate : [candidate];
      for (final msg in list) {
        if (msg is Map && msg['id'] == id) {
          return Map<String, dynamic>.from(msg);
        }
      }
    }
    return null;
  }

  static String formatToolResult(Map<String, dynamic> result) {
    if (result['structuredContent'] != null) {
      return jsonEncode(result['structuredContent']);
    }
    final content = result['content'];
    if (content is List) {
      final parts = <String>[];
      for (final item in content) {
        if (item is Map) {
          if (item['type'] == 'text' && item['text'] is String) {
            parts.add(item['text'] as String);
          } else {
            parts.add(jsonEncode(item));
          }
        }
      }
      if (parts.isNotEmpty) return parts.join('\n').trim();
    }
    return jsonEncode(result);
  }

  static dynamic _tryJson(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }
}

McpClientException _bridgeError(http.Response response) {
  if (response.statusCode == 401) {
    return const McpClientException(
      'This device no longer accepts the saved pairing. Pair it again in Code.',
    );
  }
  try {
    if (jsonDecode(utf8.decode(response.bodyBytes))
        case {'error': final String message}) {
      return McpClientException(message);
    }
  } catch (_) {
    // A bridge without this feature answers with plain text.
  }
  return const McpClientException('Update the bridge on this device first.');
}

/// Manages saved general-purpose MCP tool servers and dynamically registers
/// their discovered tools into [ToolCallingService].
/// One open stream of the legacy transport.
class _SseSession {
  _SseSession(this.client, {required this.ownsClient}) {
    endpoint.future.ignore();
  }

  final http.Client client;
  final bool ownsClient;
  final endpoint = Completer<Uri>();
  final pending = <int, Completer<Map<String, dynamic>>>{};
  StreamSubscription<String>? _lines;
  int waiting = 0;
  bool closed = false;

  void listen(Stream<List<int>> stream, Uri baseUri) {
    String? event;
    final data = <String>[];

    void dispatch() {
      final text = data.join('\n').trim();
      final name = event ?? 'message';
      event = null;
      if (data.isEmpty) return;
      data.clear();
      if (name == 'endpoint') {
        if (!endpoint.isCompleted) endpoint.complete(baseUri.resolve(text));
        return;
      }
      final parsed = McpToolClient._tryJson(text);
      if (parsed is Map && parsed['id'] is int) {
        pending
            .remove(parsed['id'])
            ?.complete(Map<String, dynamic>.from(parsed));
      }
    }

    _lines =
        stream.transform(utf8.decoder).transform(const LineSplitter()).listen(
              (line) {
                if (line.startsWith('event:')) {
                  event = line.substring(6).trim();
                } else if (line.startsWith('data:')) {
                  data.add(line.substring(5).trimLeft());
                } else if (line.trim().isEmpty) {
                  dispatch();
                }
              },
              onError: _end,
              onDone: () {
                dispatch();
                _end(
                  McpClientException(
                    endpoint.isCompleted
                        ? 'The MCP server closed the connection.'
                        : 'SSE stream closed before sending endpoint.',
                  ),
                );
              },
            );
  }

  void _end(Object error) {
    closed = true;
    if (!endpoint.isCompleted) endpoint.completeError(error);
    for (final waiter in pending.values) {
      waiter.completeError(error);
    }
    pending.clear();
  }

  void close() {
    closed = true;
    unawaited(_lines?.cancel());
    _end(const McpClientException('The connection was closed.'));
    if (ownsClient) client.close();
  }
}

class McpToolRegistry {
  static const String _tokenSecretPrefix = 'MCP_TOOL_TOKEN_';

  final StorageService _storage;
  final AppSecretService _secrets;
  final NetworkGateway _gateway;
  final McpOAuthService oauth;

  /// Servers that refused a call until the user signs in again.
  final ValueNotifier<Set<String>> signInNeeded = ValueNotifier(const {});

  McpToolRegistry({
    required StorageService storage,
    required AppSecretService secrets,
    NetworkGateway? gateway,
    McpOAuthService? oauth,
  })  : _storage = storage,
        _secrets = secrets,
        _gateway = gateway ?? NetworkGateway(),
        oauth = oauth ?? McpOAuthService(gateway: gateway);

  /// What to send [server]: the token the user typed, else their sign-in.
  Future<String?> _credential(McpToolServerConfig server) async {
    final typed = await readAuthToken(server.id);
    if (typed != null && typed.isNotEmpty) return typed;
    return oauth.accessToken(server.id, server.url);
  }

  /// The paired device [server] runs on, as Code saved it.
  Map? _device(McpToolServerConfig server) {
    final devices = _storage.getSetting(AppConstants.codeDevicesKey);
    if (devices is! List) return null;
    return devices
        .whereType<Map>()
        .where((device) => device['id'] == server.deviceId)
        .firstOrNull;
  }

  Future<({Uri uri, String token})> _bridge(McpToolServerConfig server) async {
    final device = _device(server);
    final token = device == null
        ? null
        : await _secrets.readBridgeToken(server.deviceId!);
    if (device == null || token == null || token.isEmpty) {
      throw const McpClientException(
        'The device this runs on is not paired. Pair it again in Code.',
      );
    }
    return (
      uri: Uri(
        scheme: 'http',
        host: '${device['host'] ?? '127.0.0.1'}',
        port: (device['port'] as num?)?.toInt() ?? 8765,
        path: '/v1/mcp/${server.id}',
      ),
      token: token,
    );
  }

  Future<void> _callBridge(
    McpToolServerConfig server,
    String method, {
    Map<String, dynamic>? body,
  }) async {
    final bridge = await _bridge(server);
    final request = http.Request(method, bridge.uri)
      ..headers['Authorization'] = 'Bearer ${bridge.token}';
    if (body != null) {
      request
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _gateway
            .send(
              request,
              purpose: ConnectionPurpose.remoteInference,
              trigger: 'mcp_program_${server.id}',
              infoSent: method == 'DELETE'
                  ? 'Local program (stdio): remove'
                  : 'Local program (stdio): approved command',
            )
            .timeout(const Duration(seconds: 15)),
      );
    } on SocketException {
      throw _bridgeStopped;
    } on http.ClientException {
      throw _bridgeStopped;
    }
    if (response.statusCode >= 400) throw _bridgeError(response);
  }

  static const _bridgeStopped = McpClientException(
    'The bridge on this device is not running.',
  );

  /// Clients kept between tool calls, so a call does not greet the server
  /// again each time.
  final Map<String, McpToolClient> _kept = {};

  Future<McpToolClient> _keptClient(McpToolServerConfig server) async {
    final fresh = await _open(server);
    final known = _kept[server.id];
    if (known != null && known.sameTarget(fresh)) return known;
    known?.close();
    return _kept[server.id] = fresh;
  }

  /// A client for [server]. A program is reached through its device's bridge,
  /// and never while Strict Offline is on: the program itself can go online.
  Future<McpToolClient> _open(
    McpToolServerConfig server, {
    String? authToken,
    http.Client? httpClient,
    Duration? programTimeout,
  }) async {
    if (!server.isLocalProgram) {
      return McpToolClient(
        config: server,
        authToken: authToken ?? await _credential(server),
        gateway: _gateway,
        httpClient: httpClient,
      );
    }
    if (NetworkPolicyService().isStrictOfflineMode) {
      throw McpClientException(
        'Blocked by Strict Offline Mode: ${server.name}',
      );
    }
    final bridge = await _bridge(server);
    return McpToolClient(
      config: server.copyWith(url: '${bridge.uri}/rpc'),
      authToken: bridge.token,
      gateway: _gateway,
      httpClient: httpClient,
      timeout: programTimeout ?? const Duration(seconds: 60),
    );
  }

  /// Saves an approved program on its device, starts it and reads its tools.
  /// Leave [environment] null to keep the values the device already has.
  Future<McpToolServerConfig> connectProgram(
    McpToolServerConfig server, {
    Map<String, String>? environment,
    ToolCallingService? toolService,
  }) async {
    if (NetworkPolicyService().isStrictOfflineMode) {
      throw McpClientException(
        'Blocked by Strict Offline Mode: ${server.name}',
      );
    }
    final known = listServers().any((s) => s.id == server.id);
    await _callBridge(server, 'PUT', body: {
      'name': server.name,
      'command': server.command.first,
      'args': server.command.sublist(1),
      if (environment != null) 'env': environment,
    });
    // From here the device runs this command, so the app must show this one.
    if (known) {
      await upsertServer(
        server.copyWith(cachedTools: const []),
        toolService: toolService,
      );
    }
    try {
      return await discoverAndSync(server, toolService: toolService);
    } catch (_) {
      if (!known) {
        try {
          await _callBridge(server, 'DELETE');
        } catch (_) {
          // The first problem is the one worth showing.
        }
      }
      rethrow;
    }
  }

  void markSignIn(String serverId, {required bool needed}) {
    if (signInNeeded.value.contains(serverId) == needed) return;
    signInNeeded.value = needed
        ? {...signInNeeded.value, serverId}
        : ({...signInNeeded.value}..remove(serverId));
  }

  List<McpToolServerConfig> listServers() {
    final raw = _storage.getSetting(AppConstants.mcpToolServersKey);
    if (raw is! List) return const [];
    final out = <McpToolServerConfig>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      try {
        out.add(McpToolServerConfig.fromJson(Map<String, dynamic>.from(entry)));
      } catch (_) {
        // Ignore corrupted entries.
      }
    }
    return out;
  }

  Future<void> saveServers(List<McpToolServerConfig> servers) {
    return _storage.saveSetting(
      AppConstants.mcpToolServersKey,
      [for (final s in servers) s.toJson()],
    );
  }

  Future<String?> readAuthToken(String serverId) =>
      _secrets.readSearchSecret('$_tokenSecretPrefix$serverId');

  Future<void> saveAuthToken(String serverId, String token) =>
      _secrets.writeSearchSecret('$_tokenSecretPrefix$serverId', token);

  Future<void> deleteServer(
    String serverId, {
    ToolCallingService? toolService,
  }) async {
    final servers = listServers();
    final server = servers.where((s) => s.id == serverId).firstOrNull;
    // The device may hold keys for a program, so it has to forget it first.
    if (server != null && server.isLocalProgram && _device(server) != null) {
      await _callBridge(server, 'DELETE');
    }
    _kept.remove(serverId)?.close();
    await saveServers(servers.where((s) => s.id != serverId).toList());
    await saveAuthToken(serverId, '');
    markSignIn(serverId, needed: false);
    if (toolService != null) syncIntoToolService(toolService);
    await oauth.signOut(serverId);
  }

  Future<McpToolServerConfig> upsertServer(
    McpToolServerConfig config, {
    String? authToken,
    ToolCallingService? toolService,
  }) async {
    final existing = listServers();
    final idx = existing.indexWhere((s) => s.id == config.id);
    final next = [...existing];
    if (idx >= 0) {
      next[idx] = config;
    } else {
      next.add(config);
    }
    await saveServers(next);
    if (authToken != null) {
      await saveAuthToken(config.id, authToken);
    }
    if (toolService != null) syncIntoToolService(toolService);
    return config;
  }

  /// Connects to [config], discovers its tools via `tools/list`, persists the
  /// cached descriptors, and registers them into [toolService].
  Future<McpToolServerConfig> discoverAndSync(
    McpToolServerConfig config, {
    String? authToken,
    ToolCallingService? toolService,
    http.Client? httpClient,
  }) async {
    final client = await _open(
      config,
      authToken: authToken,
      httpClient: httpClient,
      // The first start may have to fetch the program's own packages.
      programTimeout: const Duration(minutes: 3),
    );
    final List<McpToolDescriptor> tools;
    try {
      tools = await client.listTools();
    } finally {
      client.close();
    }
    markSignIn(config.id, needed: false);
    final updated = config.copyWith(cachedTools: tools);
    await upsertServer(
      updated,
      authToken: authToken,
      toolService: toolService,
    );
    return updated;
  }

  /// Returns all registered MCP tool IDs across enabled servers.
  Set<String> enabledToolIds({Set<String> except = const {}}) {
    final ids = <String>{};
    for (final server in listServers()) {
      if (!server.enabled || except.contains(server.id)) continue;
      for (final tool in server.cachedTools) {
        ids.add(tool.registeredName);
      }
    }
    return ids;
  }

  /// Returns all pinned registered MCP tool IDs across enabled servers.
  Set<String> pinnedToolIds() {
    final ids = <String>{};
    for (final server in listServers()) {
      if (!server.enabled) continue;
      ids.addAll(server.pinnedRegisteredToolIds);
    }
    return ids;
  }

  /// A program can be updated under the user, so a tool that no longer matches
  /// what they approved does not run.
  Future<void> _requireUnchanged(
    McpToolClient client,
    McpToolDescriptor approved,
  ) async {
    final now = await client.listTools();
    if (now.any(approved.sameDefinitionAs)) return;
    throw McpClientException(
      '${approved.serverName} changed "${approved.toolName}" since you '
      'approved it. Open it in Connectors to approve it again.',
    );
  }

  /// Registers all enabled servers' discovered tools into [toolService] behind
  /// confirmation, network scope, and Strict Offline checks.
  void syncIntoToolService(ToolCallingService toolService) {
    toolService.unregisterToolsByPrefix('mcp__');
    for (final server in listServers()) {
      if (!server.enabled) continue;
      final host = server.host;
      for (final descriptor in server.cachedTools) {
        toolService.registerTool(
          ToolDefinition(
            name: descriptor.registeredName,
            description: '[MCP: ${server.name}] ${descriptor.description}',
            parameters: descriptor.inputSchema,
            requiresNetwork: true,
            requiresConfirmation:
                !(server.readsWithoutAsking && descriptor.readOnly),
            writesTo: descriptor.writes ? server.name : null,
            riskLevel: ToolRiskLevel.medium,
            networkScope: 'mcp-tool-call',
            networkHost: server.isLocalProgram ? null : host,
            dataSent: server.isLocalProgram
                ? 'Calls "${descriptor.toolName}" in ${server.name}, a program '
                    'on your device: '
                    '${LocalMcpCommand.joinCommandLine(server.command)}'
                : 'Calls "${descriptor.toolName}" on MCP server ${server.name} ($host).',
            timeout: Duration(seconds: server.isLocalProgram ? 60 : 30),
            handler: (args) async {
              final client = await _keptClient(server);
              try {
                if (server.isLocalProgram) {
                  await _requireUnchanged(client, descriptor);
                }
                return await client.callTool(descriptor.toolName, args);
              } on McpClientException catch (error) {
                if (error.needsSignIn) markSignIn(server.id, needed: true);
                rethrow;
              }
            },
          ),
        );
      }
    }
  }
}
