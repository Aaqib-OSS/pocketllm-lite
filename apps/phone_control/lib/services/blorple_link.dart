import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Blorple refused, failed or did not answer.
class BlorpleException implements Exception {
  const BlorpleException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// A model the user set up in Blorple.
class BlorpleModel {
  const BlorpleModel({
    required this.id,
    required this.name,
    this.provider = '',
    this.isAgent = false,
    this.leavesDevice = false,
    this.vision = false,
    this.selected = false,
  });

  factory BlorpleModel.fromJson(Map<String, Object?> json) => BlorpleModel(
        id: json['id']! as String,
        name: json['name'] as String? ?? json['id']! as String,
        provider: json['provider'] as String? ?? '',
        isAgent: json['engine'] == 'agent',
        leavesDevice: json['leaves_device'] == true,
        vision: json['vision'] == true,
        selected: json['selected'] == true,
      );

  final String id;
  final String name;
  final String provider;

  /// A coding agent. It keeps the conversation, so it gets all of it.
  final bool isAgent;
  final bool leavesDevice;
  final bool vision;

  /// The model Blorple's chat uses.
  final bool selected;
}

class PhoneMessage {
  const PhoneMessage(this.role, this.text, {this.image});
  final String role;
  final String text;

  /// A JPEG in base64.
  final String? image;
}

/// What came of asking Blorple for access: it is not installed, too old, the
/// user or Blorple said no, or it worked.
enum LinkResult { missing, old, denied, ok }

/// Uses the models in Blorple, which answers on this phone only, with a key it
/// made for this app. The key is never stored.
class BlorpleLink {
  BlorpleLink() {
    channel.setMethodCallHandler((call) async {
      // Blorple closed. Its port could belong to another app next.
      if (call.method == 'lost') disconnect();
    });
  }

  static const channel = MethodChannel('blorple_control/link');

  /// Longer than Blorple itself waits for a model.
  static const _patience = Duration(minutes: 4);

  final _client = HttpClient()
    ..findProxy = ((_) => 'DIRECT')
    ..connectionTimeout = const Duration(seconds: 5);
  ({int port, String key})? _access;

  bool get isConnected => _access != null;

  void disconnect() => _access = null;

  Future<void> openBlorple() => channel.invokeMethod('openBlorple');

  /// Whether Blorple is on this phone and new enough. Asks the user nothing.
  Future<LinkResult> installed() async {
    try {
      return switch (await channel.invokeMethod<String>('installed')) {
        'ok' => LinkResult.ok,
        'old' => LinkResult.old,
        _ => LinkResult.missing,
      };
    } on MissingPluginException {
      return LinkResult.missing; // not Android
    }
  }

  Future<LinkResult> connect() async {
    final answer =
        await channel.invokeMapMethod<String, Object?>('connect') ?? const {};
    if (answer case {'port': final int port, 'key': final String key}) {
      _access = (port: port, key: key);
    }
    return switch (answer['status']) {
      'ok' => LinkResult.ok,
      'missing' => LinkResult.missing,
      'old' => LinkResult.old,
      _ => LinkResult.denied,
    };
  }

  Future<HttpClientResponse> _send(
    String method,
    String path, {
    Object? body,
    Duration patience = _patience,
  }) async {
    final access = _access;
    if (access == null) throw const BlorpleException('Blorple is closed.');
    final HttpClientResponse response;
    try {
      final request =
          await _client.open(method, '127.0.0.1', access.port, '/v1/$path');
      request
        ..followRedirects = false
        ..headers.set('Authorization', 'Bearer ${access.key}');
      if (body != null) {
        request
          ..headers.contentType = ContentType.json
          ..add(utf8.encode(jsonEncode(body)));
      }
      response = await request.close().timeout(patience);
    } on IOException {
      disconnect();
      throw const BlorpleException('Blorple is closed.');
    } on TimeoutException {
      throw const BlorpleException('Blorple did not answer.');
    }
    if (response.statusCode == HttpStatus.ok) return response;
    if (response.statusCode == HttpStatus.unauthorized) disconnect();
    final text = await response.transform(utf8.decoder).join();
    throw BlorpleException(_errorIn(text) ?? 'Blorple refused the request.');
  }

  static String? _errorIn(String json) {
    try {
      if (jsonDecode(json) case {'error': {'message': final String message}}) {
        return message;
      }
    } on FormatException {
      // Not from Blorple's API.
    }
    return null;
  }

  Future<List<BlorpleModel>> models() async {
    final response = await _send(
      'GET',
      'models',
      patience: const Duration(seconds: 40),
    );
    final json = jsonDecode(await response.transform(utf8.decoder).join());
    return [
      for (final model in (json as Map<String, Object?>)['data']! as List)
        BlorpleModel.fromJson(model as Map<String, Object?>),
    ];
  }

  /// The model's whole reply. Ends early when [cancelled] completes, which
  /// also stops the model.
  Future<String> ask(
    BlorpleModel model, {
    required String system,
    required List<PhoneMessage> messages,
    required Map<String, Object?> format,
    required Future<void> cancelled,
    bool think = false,
  }) async {
    final response = await _send('POST', 'chat/completions', body: {
      'model': model.id,
      'stream': true,
      'temperature': 0.1,
      // Some models online think anyway, and that counts.
      'max_tokens': model.leavesDevice ? 4000 : 700,
      'response_format': format,
      // Small models on the phone think for minutes about one tap.
      if (!think || !model.leavesDevice) 'reasoning_effort': 'none',
      'messages': [
        {'role': 'system', 'content': system},
        for (final message in messages)
          {
            'role': message.role,
            'content': message.image == null
                ? message.text
                : [
                    {'type': 'text', 'text': message.text},
                    {
                      'type': 'image_url',
                      'image_url': {
                        'url': 'data:image/jpeg;base64,${message.image}',
                      },
                    },
                  ],
          },
      ],
    });

    final done = Completer<String>();
    final reply = StringBuffer();
    void fail(Object error) {
      if (!done.isCompleted) done.completeError(error);
    }

    final lines = response
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(_patience)
        .listen(
          (line) {
            if (!line.startsWith('data: ') || line == 'data: [DONE]') return;
            final data = line.substring(6);
            final error = _errorIn(data);
            if (error != null) return fail(BlorpleException(error));
            if (jsonDecode(data)
                case {
                  'choices': [{'delta': {'content': final String text}}, ...]
                }) {
              reply.write(text);
            }
          },
          onError: fail,
          onDone: () {
            if (!done.isCompleted) done.complete(reply.toString());
          },
          cancelOnError: true,
        );
    unawaited(
      cancelled.then((_) {
        if (!done.isCompleted) done.complete(reply.toString());
      }),
    );
    try {
      return await done.future;
    } finally {
      await lines.cancel();
    }
  }
}
