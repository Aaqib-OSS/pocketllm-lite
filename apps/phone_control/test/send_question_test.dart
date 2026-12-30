import 'package:blorple_phone_control/domain/phone_screen.dart';
import 'package:blorple_phone_control/domain/send_question.dart';
import 'package:flutter_test/flutter_test.dart';

PhoneElement el(
  String role,
  String label, {
  String name = '',
  String hint = '',
  bool listed = false,
}) =>
    PhoneElement(
      index: 0,
      role: role,
      label: label,
      name: name,
      hint: hint,
      listed: listed,
    );

PhoneScreen screenOf(List<PhoneElement> elements, {String app = 'Messages'}) =>
    PhoneScreen(
      id: 1,
      package: 'com.chat',
      app: app,
      elements: [
        for (final (i, e) in elements.indexed)
          PhoneElement(
            index: i,
            role: e.role,
            label: e.label,
            name: e.name,
            hint: e.hint,
            listed: e.listed,
          ),
      ],
    );

void main() {
  const cake = "I'm bringing chocolate cake";

  /// The last control is the button.
  PhoneMessageOut? out(
    List<PhoneElement> elements, {
    String task = 'text Anna $cake',
    String? typed,
    String app = 'Messages',
  }) {
    final screen = screenOf(elements, app: app);
    return messageOut(screen, screen.elements.last, task: task, typed: typed);
  }

  final field = el('field', cake, hint: 'Text message');
  final send = el('button', 'Send');

  test('knows the name in the title that the task also says', () {
    expect(out([el('text', 'Anna'), field, send]), (text: cake, to: 'Anna'));
    expect(out([el('button', 'Anna Smith'), field, send])?.to, 'Anna Smith');
    expect(
      out([el('text', 'アンナ'), field, el('button', '送信')], task: 'アンナにケーキと送って')
          ?.to,
      'アンナ',
    );
  });

  test('takes the title over the task, since that is who gets it', () {
    final title = el('button', 'Bob, online', name: 'conversation_contact');
    expect(out([title, field, send])?.to, 'Bob');
    final name = el('text', 'Bob', name: 'conversation_contact_name');
    expect(out([name, field, send], task: 'reply that I am late')?.to, 'Bob');
  });

  test('says nothing when two names are possible', () {
    final title = el('text', 'Bob', name: 'conversation_title');
    expect(out([title, el('text', 'Anna'), field, send]), isNull);
  });

  test('never takes a name from a list, a message or a button', () {
    expect(out([el('text', 'Anna', listed: true), field, send]), isNull);
    expect(out([field, el('text', 'Anna'), send]), isNull);
    expect(
      out(
        [el('button', 'Back'), el('button', 'Text'), field, send],
        task: 'text my sister I am back: $cake',
      ),
      isNull,
    );
    expect(
      out(
        [el('text', 'Messages'), field, send],
        task: 'open Messages and answer with $cake',
      ),
      isNull,
    );
    // The word is only in the message itself.
    expect(out([el('text', 'Cake'), field, send]), isNull);
    expect(out([el('text', 'Ann'), field, send]), isNull);
  });

  test('needs one filled field', () {
    final anna = el('text', 'Anna');
    final empty = el('field', 'Text message', hint: 'Text message');
    expect(out([anna, empty, send]), isNull);
    expect(out([anna, el('field', 'Hello', hint: 'Subject'), field, send]),
        isNull);
  });

  test('only for a button that sends', () {
    final anna = el('text', 'Anna');
    for (final label in ['Send', 'Send SMS', 'Enviar', '发送', '보내기', 'भेजें']) {
      expect(out([anna, field, el('button', label)]), isNotNull, reason: label);
    }
    expect(out([anna, field, el('button', '', name: 'sendButton')]), isNotNull);
    for (final label in ['Delete', 'Send location', 'Send later', 'Post']) {
      expect(out([anna, field, el('button', label)]), isNull, reason: label);
    }
  });

  test('shows the whole text in one line, also what the screen cuts off', () {
    final long = 'word ' * 60;
    final cut = el('field', long.substring(0, 160));
    final anna = el('text', 'Anna');
    expect(out([anna, cut, send], typed: long)?.text, long.trim());
    expect(out([anna, el('field', 'one\n\ntwo'), send])?.text, 'one two');
    // Someone changed the text meanwhile: what is there now counts.
    expect(out([anna, field, send], typed: 'Something else')?.text, cake);
  });
}
