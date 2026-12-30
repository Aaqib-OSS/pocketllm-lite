import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketllm_lite/services/mcp_client_service.dart';

McpToolServerConfig _server(McpTransportMode transport) => McpToolServerConfig(
      id: 'notes',
      name: 'Notes',
      url: 'http://127.0.0.1:9000/mcp',
      transport: transport,
    );

String _reply(Object? id, String text) => jsonEncode({
      'jsonrpc': '2.0',
      'id': id,
      'result': {
        'content': [
          {'type': 'text', 'text': text},
        ],
      },
    });

void main() {
  group('Streamable HTTP', () {
    late List<String> sent;
    late Set<String> sessions;
    late McpToolClient mcp;

    setUp(() {
      sent = [];
      sessions = {};
      mcp = McpToolClient(
        config: _server(McpTransportMode.streamableHttp),
        httpClient: MockClient((request) async {
          final body = jsonDecode(request.body) as Map;
          final method = body['method'] as String;
          sent.add(method);
          if (method == 'initialize') {
            final id = 's${sent.length}';
            sessions.add(id);
            return http.Response(_reply(body['id'], ''), 200,
                headers: {'mcp-session-id': id});
          }
          if (!sessions.contains(request.headers['Mcp-Session-Id'])) {
            return http.Response('unknown session', 404);
          }
          return http.Response(_reply(body['id'], 'done'), 200);
        }),
      );
    });

    test('greets the server once for several calls', () async {
      await Future.wait([mcp.callTool('a', {}), mcp.callTool('b', {})]);
      await mcp.callTool('c', {});
      expect(sent.where((m) => m == 'initialize'), hasLength(1));
      expect(sent.where((m) => m == 'tools/call'), hasLength(3));
    });

    test('starts a new session when the server forgot the old one', () async {
      await mcp.callTool('a', {});
      sessions.clear();
      expect(
        await Future.wait([mcp.callTool('b', {}), mcp.callTool('c', {})]),
        ['done', 'done'],
      );
      expect(sent.where((m) => m == 'initialize'), hasLength(2));
    });
  });

  group('Legacy SSE', () {
    late List<StreamController<List<int>>> streams;
    late List<String> sent;
    late bool silent;
    late McpToolClient mcp;

    setUp(() {
      streams = [];
      sent = [];
      silent = false;
      mcp = McpToolClient(
        config: _server(McpTransportMode.sse),
        httpClient: MockClient.streaming((request, bytes) async {
          if (request.method == 'GET') {
            final stream = StreamController<List<int>>();
            streams.add(stream);
            stream.add(utf8.encode('event: endpoint\ndata: /post\n\n'));
            return http.StreamedResponse(stream.stream, 200);
          }
          final body = jsonDecode(await bytes.bytesToString()) as Map;
          sent.add(body['method'] as String);
          if (!silent) {
            streams.last.add(
              utf8.encode('data: ${_reply(body['id'], 'done')}\n\n'),
            );
          }
          return http.StreamedResponse(const Stream.empty(), 202);
        }),
      );
    });

    tearDown(() => mcp.close());

    test('keeps one stream for several calls', () async {
      await Future.wait([mcp.callTool('a', {}), mcp.callTool('b', {})]);
      expect(await mcp.callTool('c', {}), 'done');
      expect(streams, hasLength(1));
      expect(sent.where((m) => m == 'initialize'), hasLength(1));
    });

    test('opens a new stream after the server closed the last one', () async {
      await mcp.callTool('a', {});
      await streams.last.close();
      expect(await mcp.callTool('b', {}), 'done');
      expect(streams, hasLength(2));
    });

    test('a stream that ends mid-call fails it and does not repeat it',
        () async {
      await mcp.callTool('a', {});
      silent = true;
      final call = expectLater(
        mcp.callTool('b', {}),
        throwsA(isA<McpClientException>()),
      );
      await pumpEventQueue();
      await streams.last.close();
      await call;
      expect(sent.where((m) => m == 'tools/call'), hasLength(2));
    });
  });
}
