import 'phone_screen.dart';

const _on = {'on', 'enable', 'activate', 'activa', 'enciende', 'चालू', 'ऑन'};

final _forms = [
  RegExp(r'^(?:turn|switch) (?<how>on|off) (?<what>.+)$'),
  RegExp(r'^(?:turn|switch) (?<what>.+) (?<how>on|off)$'),
  RegExp(r'^(?<how>enable|disable|activate|deactivate) (?<what>.+)$'),
  RegExp(r'^(?<how>activa|enciende|desactiva|apaga) (?<what>.+)$'),
  RegExp(
    r'^(?<what>.+?)(?: को)? (?<how>चालू|ऑन|बंद|ऑफ)(?: (?:करो|करें|कर दो|कर दें))?$',
  ),
  RegExp(r'^(?<what>.+?)を?(?<how>オン|オフ)に(?:して|する)$'),
  RegExp(r'^(?<what>.+?)(?:을|를)? ?(?<how>켜|꺼)$'),
  RegExp(r'^(?:请|帮我)?(?<how>打开|开启|关闭|关掉)(?<what>.+)$'),
  RegExp(r'^(?:请|帮我)?把(?<what>.+)(?<how>打开|开启|关闭|关掉)$'),
];
const _onParts = {'オン', '켜', '打开', '开启'};

final _polite = RegExp(
  r'^(?:please|por favor|कृपया) | (?:please|por favor)$'
  r'|(?:ください|お願いします| ?주세요| ?줘|吧)$',
);

/// Words that only join a switch to the app it is in.
final _joins = RegExp(
  r'^(?:the|my|el|la|los|las|मेरा|मेरी|में) |^(?:の|에서|里的|的) ?'
  r'| (?:in|on|for|en|de|में)$| ?(?:で|の|에서|里|在)$',
);

/// The switch on [screen] that already is what [task] asks for, or null. Only
/// when that is the whole task and one switch has exactly that name.
PhoneElement? alreadySet(String task, PhoneScreen screen) {
  var words = _plain(task);
  for (var before = ''; before != words;) {
    before = words;
    words = words.replaceAll(_polite, '').trim();
  }
  for (final form in _forms) {
    final match = form.firstMatch(words);
    if (match == null) continue;
    final how = match.namedGroup('how')!;
    final on = _on.contains(how) || _onParts.contains(how);
    final what = _name(match.namedGroup('what')!, screen.app);
    if (what.isEmpty) continue;
    final same = [
      for (final e in screen.elements)
        if (e.checked != null && _name(switchName(e), '') == what) e,
    ];
    if (same.length == 1) return same.single.checked == on ? same.single : null;
  }
  return null;
}

/// The name of a switch, without the explanation that often follows it.
String switchName(PhoneElement element) => element.label.split(', ').first;

String _name(String text, String app) {
  var name = _plain(text);
  final where = _plain(app);
  if (where.isNotEmpty) name = name.replaceFirst(where, ' ').trim();
  for (var before = ''; before != name;) {
    before = name;
    name = name.replaceAll(_joins, '').trim();
  }
  return name.replaceAll(RegExp(r'\s+'), ' ');
}

String _plain(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[.,!?;。！？、，।¿¡]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
