import 'dart:convert';

enum PhoneActionType {
  tap,
  hold,
  type,
  scroll,
  open,
  back,
  home,
  wait,
  ask,
  done;

  /// Needs a control on the screen.
  bool get needsElement =>
      this == PhoneActionType.tap ||
      this == PhoneActionType.hold ||
      this == PhoneActionType.type;
}

/// One thing the model wants to do.
class PhoneAction {
  const PhoneAction(
    this.type, {
    this.element,
    this.name = '',
    this.text = '',
    this.enter = false,
    this.direction = 'down',
    this.search = '',
  });

  final PhoneActionType type;
  final int? element;

  /// The control by its name, for one on a screen the model has not seen yet.
  final String name;

  /// Text to type, the app to open, a question, or the final answer.
  final String text;
  final bool enter;
  final String direction;

  /// With `open`: what to search for in the app.
  final String search;

  /// The same on the control with this number.
  PhoneAction at(int element) => PhoneAction(
        type,
        element: element,
        text: text,
        enter: enter,
        direction: direction,
        search: search,
      );

  @override
  String toString() => [
        type.name,
        if (element != null) '[$element]',
        if (element == null && name.isNotEmpty) '($name)',
        if (type == PhoneActionType.scroll) direction,
        if (text.isNotEmpty) '"$text"',
        if (search.isNotEmpty) 'search "$search"',
        if (enter) '+ enter',
      ].join(' ');
}

/// A model's reply: the next actions, and a short line for the user when the
/// actions alone would not explain themselves.
class PhonePlan {
  const PhonePlan(this.say, this.actions);

  final String say;
  final List<PhoneAction> actions;

  /// More than this and the plan outruns what the model has seen.
  static const maxActions = 4;

  static const jsonSchema = {
    'type': 'json_schema',
    'json_schema': {
      'name': 'phone_plan',
      'strict': true,
      'schema': {
        'type': 'object',
        'properties': {
          'say': {'type': 'string'},
          'actions': {
            'type': 'array',
            'minItems': 1,
            'maxItems': maxActions,
            'items': {
              'type': 'object',
              'properties': {
                'do': {
                  'type': 'string',
                  'enum': [
                    'tap',
                    'hold',
                    'type',
                    'scroll',
                    'open',
                    'back',
                    'home',
                    'wait',
                    'ask',
                    'done',
                  ],
                },
                'on': {'type': 'integer'},
                'name': {'type': 'string'},
                'text': {'type': 'string'},
                'enter': {'type': 'boolean'},
                'search': {'type': 'string'},
                'direction': {
                  'type': 'string',
                  'enum': ['up', 'down', 'left', 'right'],
                },
              },
              'required': ['do'],
            },
          },
        },
        'required': ['actions'],
      },
    },
  };

  /// Reads a reply. Throws [FormatException] with a reason the model can use.
  static PhonePlan parse(String reply) {
    final text = reply.replaceAll(
      RegExp(r'<think>.*?(</think>|$)', dotAll: true),
      '',
    );
    for (final candidate in _objects(text)) {
      final Object? json;
      try {
        json = jsonDecode(candidate);
      } on FormatException {
        continue;
      }
      if (json is! Map<String, dynamic>) continue;
      final list = json['actions'];
      final raw = list is List
          ? list
          : json['do'] is String
              ? [json]
              : null;
      if (raw == null) continue;
      if (raw.isEmpty) throw const FormatException('"actions" was empty.');
      return PhonePlan(
        json['say'] is String ? (json['say'] as String).trim() : '',
        [for (final item in raw.take(maxActions)) _action(item)],
      );
    }
    throw const FormatException('The reply was not the JSON object asked for.');
  }

  static PhoneAction _action(Object? item) {
    if (item is! Map) {
      throw const FormatException('An action was not an object.');
    }
    final type = PhoneActionType.values
        .where((t) => t.name == item['do'].toString().toLowerCase())
        .firstOrNull;
    if (type == null) throw FormatException('Unknown action "${item['do']}".');
    final on = item['on'];
    final element = on is num ? on.toInt() : int.tryParse('$on');
    final name = item['name']?.toString().trim() ?? '';
    if (type.needsElement && element == null && name.isEmpty) {
      throw FormatException('"${type.name}" needs "on", the control number.');
    }
    final text = item['text']?.toString() ?? item['app']?.toString() ?? '';
    if (type == PhoneActionType.open && text.trim().isEmpty) {
      throw const FormatException('"open" needs "text", the app name.');
    }
    final direction = item['direction'];
    return PhoneAction(
      type,
      element: element,
      name: element == null ? name : '',
      text: type == PhoneActionType.type ? text : text.trim(),
      enter: item['enter'] == true,
      search: item['search']?.toString().trim() ?? '',
      direction: const {'up', 'down', 'left', 'right'}.contains(direction)
          ? direction as String
          : 'down',
    );
  }

  /// Every top-level `{...}` in [text], ignoring braces inside strings.
  static Iterable<String> _objects(String text) sync* {
    var depth = 0;
    var start = 0;
    var inString = false;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (inString) {
        if (c == r'\') {
          i++;
        } else if (c == '"') {
          inString = false;
        }
      } else if (c == '"' && depth > 0) {
        inString = true;
      } else if (c == '{') {
        if (depth++ == 0) start = i;
      } else if (c == '}' && depth > 0 && --depth == 0) {
        yield text.substring(start, i + 1);
      }
    }
  }
}

/// Reads a plan while the model still writes it, so that its first action can
/// begin before the last one is there.
class PlanReader {
  final _text = StringBuffer();
  var _all = '';
  var _at = 0;

  /// The brackets that are open, and where each began.
  final _open = <(String, int)>[];
  var _inString = false;
  var _inActions = false;

  /// The line for the user, once all of it is there.
  String? say;

  /// The actions that are complete.
  final actions = <PhoneAction>[];

  /// The control the first action is for, while that is still being written.
  int? aim;

  /// The whole plan is there. What the model still writes means nothing.
  bool isClosed = false;

  String get text => _all;

  /// Takes the next piece of the reply. Throws [FormatException] with a reason
  /// the model can use.
  void add(String piece) {
    _text.write(piece);
    _all = _text.toString();
    for (; _at < _all.length && !isClosed; _at++) {
      final c = _all[_at];
      if (_inString) {
        if (c == r'\') {
          // What it escapes may still be on its way.
          if (_at + 1 >= _all.length) return;
          _at++;
        } else if (c == '"') {
          _inString = false;
          if (_open.length == 1) _readSay();
        }
      } else if (c == '"') {
        _inString = _open.isNotEmpty;
      } else if (c == ',') {
        if (_inActions && _open.length == 3 && actions.isEmpty) {
          final named = _elementKey.firstMatch(
            _all.substring(_open.last.$2, _at).trimRight(),
          );
          aim ??= int.tryParse(named?[1] ?? '');
        }
      } else if (c == '{' || c == '[') {
        if (_open.isEmpty && (c == '[' || _isThinking)) continue;
        if (_open.length == 1 && c == '[') {
          _inActions = _actionsKey.hasMatch(_all.substring(0, _at));
        }
        _open.add((c, _at));
      } else if ((c == '}' || c == ']') && _open.isNotEmpty) {
        final (_, start) = _open.removeLast();
        if (_open.isEmpty) {
          _close(_all.substring(start, _at + 1));
        } else if (_open.length == 2 && _inActions && c == '}') {
          _readAction(_all.substring(start, _at + 1));
        } else if (_open.length == 1) {
          _inActions = false;
        }
      }
    }
  }

  /// The reply is over. Throws when there is no action in it.
  void end() {
    if (actions.isEmpty) {
      final plan = PhonePlan.parse(_all);
      say ??= plan.say.isEmpty ? null : plan.say;
      actions.addAll(plan.actions);
    }
    isClosed = true;
  }

  static final _elementKey = RegExp(r'"on"\s*:\s*(\d+)$');
  static final _actionsKey = RegExp(r'"actions"\s*:\s*$');

  bool get _isThinking =>
      _all.lastIndexOf('<think>', _at) > _all.lastIndexOf('</think>', _at);

  void _readSay() {
    if (say != null) return;
    try {
      final json = jsonDecode('${_all.substring(_open.single.$2, _at + 1)}}');
      if (json case {'say': final String line} when line.trim().isNotEmpty) {
        say = line.trim();
      }
    } on FormatException {
      // It was a key, or a value is still missing.
    }
  }

  void _readAction(String json) {
    if (actions.length >= PhonePlan.maxActions) return;
    final Object? item;
    try {
      item = jsonDecode(json);
    } on FormatException {
      throw const FormatException('An action was not correct JSON.');
    }
    actions.add(PhonePlan._action(item));
  }

  /// An object ended. Without actions it was something else, and the plan can
  /// still follow.
  void _close(String json) {
    if (actions.isEmpty) {
      final PhonePlan plan;
      try {
        plan = PhonePlan.parse(json);
      } on FormatException {
        if (json.contains('"actions"') || json.contains('"do"')) rethrow;
        return;
      }
      say ??= plan.say.isEmpty ? null : plan.say;
      actions.addAll(plan.actions);
    }
    isClosed = true;
  }
}
