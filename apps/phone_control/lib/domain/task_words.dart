/// Small words that change nothing about a task, in the app's languages.
const _filler = {
  'please', 'the', 'a', 'an', 'my', 'me', 'can', 'could', 'would', 'you', //
  'now', 'just', 'kindly',
  'por', 'favor', 'el', 'la', 'los', 'las', 'un', 'una', 'mi', 'mis', 'puedes',
  'कृपया', 'ज़रा', 'मेरा', 'मेरी', 'मेरे',
};

/// The same in Chinese, Japanese and Korean, where words are not apart. Only
/// at the start or the end, since inside they can be part of another word.
final _politeStart = RegExp(r'^(请|麻烦|帮我|给我)+');
final _politeEnd = RegExp(
  r'(吧|一下|をお願いします|お願いします|お願い|ください|해 ?주세요|주세요|줘)+$',
);

/// [task] in small letters, without signs and small words.
String taskWords(String task) {
  final plain = task
      .toLowerCase()
      .replaceAll(RegExp(r'[.,!?;。！？、，।¿¡]'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
  final bare = plain
      .replaceFirst(_politeStart, '')
      .replaceFirst(_politeEnd, '')
      .split(' ')
      .where((word) => word.isNotEmpty && !_filler.contains(word))
      .join(' ');
  return bare.isEmpty ? plain : bare;
}

/// Whether both ask for the same thing, typed or spoken.
bool isSameTask(String one, String other) => taskWords(one) == taskWords(other);

final _open = [
  RegExp(r'^(?:open|launch|abre|abrir|lanza) (.+)$'),
  RegExp(r'^(?:打开|開啟|开启|启动)\s*(.+)$'),
  RegExp(r'^(.+?)\s*(?:を開いて|を開く|開いて|を起動して|を起動)$'),
  RegExp(r'^(.+?)(?:을|를)?\s*(?:열어|실행해|실행)$'),
  RegExp(r'^(.+) (?:खोलो|खोलें|खोल दो|ओपन करो)$'),
];

/// The app to open when that may be all [task] asks for. It can still be
/// something else, so it only counts when an app has exactly this name.
String? appToOpen(String task) {
  final words = taskWords(task);
  for (final pattern in _open) {
    if (pattern.firstMatch(words)?.group(1) case final name?) return name;
  }
  return null;
}

final _apart = RegExp(r'[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]');

/// Whether [task] itself says [name], as whole words.
bool taskNames(String task, String name) {
  final wanted = taskWords(name);
  if (wanted.length < 2) return false;
  final words = taskWords(task);
  return wanted.contains(_apart)
      ? words.contains(wanted)
      : ' $words '.contains(' $wanted ');
}
