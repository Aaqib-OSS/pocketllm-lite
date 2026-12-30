import 'phone_screen.dart';

/// The message a Send button would send, and to whom.
typedef PhoneMessageOut = ({String text, String to});

final _send = RegExp(
  r'^(send|enviar)( (sms|mms|rcs|message|text|encrypted|mensaje|now))*$'
  r'|^发送(消息|短信)?$|^發送$|^(メッセージを)?送信(する)?$'
  r'|^(메시지 ?)?(보내기|전송)$|^(संदेश |मैसेज )?भेजें$',
);
final _sendName = RegExp(r'(^|_)send(_|$)');

/// What apps call the title of a conversation, or the bar it is in.
final _titleName = RegExp(
  r'^(conversation|chat|contact|thread|recipient)(_\w+)?_(name|title)(_view)?$'
  r'|^conversation_contact$',
);

/// Words on buttons and pages, which are nobody's name.
const _noName = {
  'message', 'messages', 'text', 'chat', 'chats', 'new', 'more', 'back', //
  'info', 'details', 'sms', 'mail', 'email', 'voice', 'video', 'photo', 'add',
  'reply', 'write', 'search', 'the', 'mensaje', 'mensajes', 'nuevo', 'atrás',
  'संदेश', 'मैसेज', 'नया', 'メッセージ', '新規', '戻る', '메시지', '새', '뒤로',
  '消息', '短信', '信息', '返回', '更多',
};

/// What tapping [button] would send, and to whom, or null when either is not
/// certain. It looks at the screen itself, not at what the model says: a wrong
/// name here would be worse than none. [typed] is what this task wrote.
PhoneMessageOut? messageOut(
  PhoneScreen screen,
  PhoneElement button, {
  required String task,
  String? typed,
}) {
  final name = button.name
      .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (m) => '${m[1]}_${m[2]}')
      .toLowerCase();
  final sends = button.label.isEmpty
      ? _sendName.hasMatch(name)
      : _send.hasMatch(button.label.toLowerCase().trim());
  if (!sends || button.isField) return null;

  // An empty field shows its hint. With two that are filled, such as the
  // subject of an email, it is not clear what the message is.
  final filled = screen.elements
      .where((e) => e.isField && e.label.isNotEmpty && e.label != e.hint)
      .toList();
  if (filled.length != 1 || filled.single.isPassword) return null;
  final field = filled.single;
  // The screen holds only the start of a long text.
  final text = _oneLine(
    typed != null && typed.startsWith(field.label) ? typed : field.label,
  );

  final asked =
      _oneLine(task).toLowerCase().replaceAll(text.toLowerCase(), ' ');
  final found = <String>{};
  for (final e in screen.elements.take(field.index)) {
    if (e.listed || e.checked != null || e.isField || e.role == 'list') {
      continue;
    }
    // A title bar also holds when they were last online.
    final title = _oneLine(e.label.split(', ').first);
    if (title.isEmpty || title.length > 40) continue;
    if (_titleName.hasMatch(e.name.toLowerCase()) ||
        title != screen.app && _isNamed(title, asked)) {
      found.add(title);
    }
  }
  return found.length == 1 ? (text: text, to: found.single) : null;
}

/// Whether [task] says [title], or the first name in "Anna Smith".
bool _isNamed(String title, String task) {
  final words = title.split(' ');
  final first = words.first;
  if (_noName.contains(first.toLowerCase())) return false;
  if (_says(task, title)) return true;
  final isName = words.length > 1 &&
      words.length < 4 &&
      words.every((word) => RegExp(r'^\p{Lu}', unicode: true).hasMatch(word));
  return isName && _says(task, first);
}

/// Chinese, Japanese and Korean put no space around a name.
bool _says(String task, String name) {
  if (name.length < 2) return false;
  const letter = r'[\p{Script=Latin}\p{Script=Devanagari}\p{M}\d]';
  return RegExp(
    '(?<!$letter)${RegExp.escape(name.toLowerCase())}(?!$letter)',
    unicode: true,
  ).hasMatch(task);
}

String _oneLine(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();
