import 'dart:typed_data';

/// One control or piece of text on the screen another app shows.
class PhoneElement {
  const PhoneElement({
    required this.index,
    required this.role,
    this.label = '',
    this.hint = '',
    this.name = '',
    this.isPassword = false,
    this.listed = false,
    this.checked,
    this.focused = false,
    this.selected = false,
    this.enabled = true,
  });

  factory PhoneElement.fromMap(int index, Map<Object?, Object?> map) =>
      PhoneElement(
        index: index,
        role: map['role'] as String? ?? 'text',
        label: (map['label'] as String? ?? '').trim(),
        hint: (map['hint'] as String? ?? '').trim(),
        name: (map['name'] as String? ?? '').trim(),
        isPassword: map['password'] == true,
        listed: map['listed'] == true,
        checked: map['checked'] as bool?,
        focused: map['focused'] == true,
        selected: map['selected'] == true,
        enabled: map['enabled'] != false,
      );

  final int index;

  /// `button`, `switch`, `field`, `list` or `text`.
  final String role;
  final String label;
  final String hint;

  /// The name the app's developer gave the control, such as `send_button`.
  final String name;
  final bool isPassword;

  /// In a list, where something else can be next time.
  final bool listed;
  final bool? checked;
  final bool focused;

  /// The open tab or the picked item of a list.
  final bool selected;
  final bool enabled;

  bool get isField => role == 'field';

  /// What a field is for, whatever is in it now.
  String get field => hint.isNotEmpty ? hint : name;

  /// What it is called on another reading, whatever is typed in it now.
  String get key => isField ? field : title;

  /// What to call this control when talking to the user.
  String get title => [label, hint, name.replaceAll('_', ' ')]
      .firstWhere((text) => text.isNotEmpty, orElse: () => '');
}

/// What is on the phone's screen right now.
class PhoneScreen {
  const PhoneScreen({
    required this.id,
    required this.package,
    required this.app,
    this.blocked = false,
    this.home = false,
    this.elements = const [],
    this.image,
  });

  factory PhoneScreen.fromMap(Map<Object?, Object?> map) {
    final raw = map['elements'] as List<Object?>? ?? const [];
    return PhoneScreen(
      id: (map['id'] as num?)?.toInt() ?? 0,
      package: map['package'] as String? ?? '',
      app: map['app'] as String? ?? '',
      blocked: map['blocked'] == true,
      home: map['home'] == true,
      image: map['image'] as Uint8List?,
      elements: [
        for (final (index, item) in raw.indexed)
          PhoneElement.fromMap(index, item! as Map<Object?, Object?>),
      ],
    );
  }

  /// Names this exact reading. Actions refer to it, so one planned on an old
  /// screen never lands on a new one.
  final int id;

  /// Empty for a screen Android shows to the user only.
  final String package;
  final String app;

  /// An app Blorple never acts in. [elements] is then empty.
  final bool blocked;

  /// The home screen.
  final bool home;
  final List<PhoneElement> elements;

  /// A JPEG, when the model may have pictures.
  final Uint8List? image;

  PhoneElement? element(int? index) =>
      index == null || index < 0 || index >= elements.length
          ? null
          : elements[index];

  /// The one control here that is what [other] was on an earlier reading, or
  /// null when there is none or more than one.
  PhoneElement? like(PhoneElement other) => other.key.isEmpty
      ? null
      : _only((e) => e.role == other.role && e.key == other.key);

  /// The one button, field or list called [name]. A switch is left out: what a
  /// tap does there depends on whether it is on.
  PhoneElement? named(String name) {
    final wanted = name.toLowerCase();
    return _only(
      (e) =>
          e.role != 'text' &&
          e.checked == null &&
          e.key.toLowerCase() == wanted,
    );
  }

  PhoneElement? _only(bool Function(PhoneElement e) fits) {
    final found = elements.where((e) => e.enabled && fits(e)).take(2).toList();
    return found.length == 1 ? found.single : null;
  }

  /// The same for two readings that show the same thing.
  String get signature => [
        package,
        for (final e in elements)
          '${e.role}:${e.label}:${e.checked}:${e.selected}',
      ].join('|');

  static const _briefMost = 60;
  static const _briefText = 80;

  /// The screen as text for the model. A small model gets a [brief] one: every
  /// line costs it time to read, so of a full screen it sees what it can use
  /// first, and long text only in part.
  String describe({bool brief = false}) {
    final out = StringBuffer();
    final short = brief && elements.length > _briefMost ~/ 2;
    final shown = short ? _useful() : elements;
    for (final e in shown) {
      var label = hideCardNumbers(e.label);
      if (short && e.role == 'text' && label.length > _briefText) {
        label = '${label.substring(0, _briefText)}…';
      }
      final parts = [
        '[${e.index}] ${e.role}',
        if (label.isNotEmpty) '"$label"',
        if (e.label.isEmpty && e.hint.isEmpty && e.name.isNotEmpty)
          '(${e.name})',
        if (e.hint.isNotEmpty && e.hint != e.label)
          'hint "${hideCardNumbers(e.hint)}"',
        if (e.isPassword) 'password',
        if (e.checked != null) e.checked! ? 'on' : 'off',
        if (e.selected) 'selected',
        if (e.focused) 'focused',
        if (!e.enabled) 'disabled',
      ];
      out.writeln(parts.join(' ').replaceAll('\n', ' '));
    }
    final left = elements.length - shown.length;
    if (left > 0) out.writeln('($left more; scroll to see them)');
    return out.toString().trimRight();
  }

  /// At most [_briefMost], controls before plain text, in their own order.
  List<PhoneElement> _useful() {
    if (elements.length <= _briefMost) return elements;
    final picked = [
      ...elements.where((e) => e.role != 'text'),
      ...elements.where((e) => e.role == 'text'),
    ].take(_briefMost).toList();
    return picked..sort((a, b) => a.index.compareTo(b.index));
  }
}

final _digitRun = RegExp(r'\d(?:[ -]?\d){12,18}');

/// True when [text] holds a payment card number.
bool hasCardNumber(String text) =>
    _digitRun.allMatches(text).any((m) => _isCard(m[0]!));

String hideCardNumbers(String text) => text.replaceAllMapped(
      _digitRun,
      (m) => _isCard(m[0]!) ? '(card number hidden)' : m[0]!,
    );

bool _isCard(String text) {
  final digits = text.replaceAll(RegExp(r'\D'), '');
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    var digit = digits.codeUnitAt(digits.length - 1 - i) - 48;
    if (i.isOdd) {
      digit *= 2;
      if (digit > 9) digit -= 9;
    }
    sum += digit;
  }
  return sum > 0 && sum % 10 == 0;
}
