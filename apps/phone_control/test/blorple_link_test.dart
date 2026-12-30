import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:blorple_phone_control/services/blorple_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late HttpServer server;
  late BlorpleLink link;
  late Map<String, Object?> sent;
  late Future<void> Function(HttpResponse response) reply;

  setUp(() async {
    // The test binding answers every request with 400 otherwise.
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    reply = (_) async {};
    server.listen((request) async {
      final body = await utf8.decodeStream(request);
      sent = {
        'path': request.uri.path,
        'key': request.headers.value('authorization'),
        if (body.isNotEmpty) 'body': jsonDecode(body),
      };
      await reply(request.response);
      await request.response.close();
    });
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      BlorpleLink.channel,
      (call) async => call.method == 'connect'
          ? {'status': 'ok', 'port': server.port, 'key': 'secret'}
          : null,
    );
    link = BlorpleLink();
    expect(await link.connect(), LinkResult.ok);
  });

  tearDown(() => server.close(force: true));

  Future<String> ask({
    BlorpleModel model = const BlorpleModel(id: 'm', name: 'M'),
    Uint8List? image,
    bool think = false,
  }) =>
      link
          .ask(
            model,
            system: 'rules',
            messages: [PhoneMessage('user', 'hi', image: image)],
            format: const {'type': 'json_schema'},
            think: think,
          )
          .join();

  String chunk(String text) => 'data: ${jsonEncode({
            'choices': [
              {
                'delta': {'content': text},
              },
            ],
          })}\n\n';

  test('reads the models Blorple offers', () async {
    reply = (response) async => response.write(
          jsonEncode({
            'data': [
              {
                'id': 'x',
                'name': 'Agent',
                'engine': 'agent',
                'leaves_device': true,
                'selected': true,
              },
              {'id': 'plain'},
            ],
          }),
        );
    final [agent, plain] = await link.models();
    expect(sent['key'], 'Bearer secret');
    expect((agent.isAgent, agent.leavesDevice, agent.selected),
        (true, true, true));
    expect((plain.name, plain.isAgent), ('plain', false));
  });

  test('joins a streamed reply and sends a picture along', () async {
    reply = (response) async {
      response
        ..write(': ok\n\n')
        ..write(chunk('{"say":'))
        ..write(chunk('"é"}'))
        ..write('data: [DONE]\n\n');
    };
    expect(await ask(image: utf8.encode('ABC')), '{"say":"é"}');
    final body = sent['body']! as Map;
    expect(body['reasoning_effort'], 'none');
    expect('${body['messages']}', contains('data:image/jpeg;base64,QUJD'));
  });

  test('only an online model thinks, and only when it has to', () async {
    const online = BlorpleModel(id: 'm', name: 'M', leavesDevice: true);
    await ask(model: online);
    expect((sent['body']! as Map)['reasoning_effort'], 'none');
    await ask(model: online, think: true);
    expect((sent['body']! as Map).containsKey('reasoning_effort'), isFalse);
    await ask(think: true);
    expect((sent['body']! as Map)['reasoning_effort'], 'none');
  });

  test("passes Blorple's own error on", () async {
    reply = (response) async => response.write(
          'data: {"error":{"message":"Strict Offline is on."}}\n\n',
        );
    await expectLater(
      ask(),
      throwsA(isA<BlorpleException>()
          .having((e) => e.message, 'message', 'Strict Offline is on.')),
    );
  });

  test('gives every piece at once, and stops the model when nobody listens',
      () async {
    final gone = Completer<void>();
    reply = (response) async {
      response.bufferOutput = false;
      response.write(chunk('half'));
      await response.flush();
      // The connection closes, which is what stops the model in Blorple.
      while (!gone.isCompleted) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        response.write(': ok\n\n');
        await response.flush().catchError((Object _) => gone.complete());
      }
    };
    final first = await link.ask(
      const BlorpleModel(id: 'm', name: 'M'),
      system: 'rules',
      messages: [const PhoneMessage('user', 'hi')],
      format: const {},
    ).first;
    expect(first, 'half');
    unawaited(server.close(force: true).then((_) {
      if (!gone.isCompleted) gone.complete();
    }));
    await gone.future;
  });

  test('says when only the connection broke', () async {
    await server.close(force: true);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      BlorpleLink.channel,
      (_) async => {'status': 'denied'},
    );
    await expectLater(
      ask(),
      throwsA(
          isA<BlorpleException>().having((e) => e.dropped, 'dropped', true)),
    );
    // Without a screen it may not get in again.
    await expectLater(
      ask(),
      throwsA(
          isA<BlorpleException>().having((e) => e.dropped, 'dropped', false)),
    );
  });

  test('connects again by itself, without opening Blorple', () async {
    final quiet = <Object?>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      BlorpleLink.channel,
      (call) async {
        quiet.add((call.arguments as Map)['quietly']);
        return {'status': 'ok', 'port': server.port, 'key': 'new'};
      },
    );
    link.disconnect();
    reply = (response) async => response.write(chunk('{}'));
    expect(await ask(), '{}');
    expect(sent['key'], 'Bearer new');
    expect(quiet, [true]);
  });

  test('only a model on this phone is loaded ahead of a task', () async {
    sent = {};
    await link.warmUp(
      const BlorpleModel(id: 'far', name: '', leavesDevice: true),
      system: 'rules',
    );
    expect(sent, isEmpty);
    await link.warmUp(const BlorpleModel(id: 'near', name: ''),
        system: 'rules');
    expect((sent['body']! as Map)['max_tokens'], 1);
    expect('${(sent['body']! as Map)['messages']}', contains('rules'));
  });

  test('forgets a key that no longer works or a Blorple that closed', () async {
    reply = (response) async => response.statusCode = 401;
    await expectLater(link.models(), throwsA(isA<BlorpleException>()));
    expect(link.isConnected, isFalse);

    await link.connect();
    await server.close(force: true);
    await expectLater(link.models(), throwsA(isA<BlorpleException>()));
    expect(link.isConnected, isFalse);
  });
}
