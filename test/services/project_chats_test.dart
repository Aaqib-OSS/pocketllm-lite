import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/services/project_chats.dart';

ChatSession _chat(String id, String title, List<String> lines, {int day = 1}) =>
    ChatSession(
      id: id,
      title: title,
      model: 'm',
      projectId: 'p',
      createdAt: DateTime(2026, 12, day),
      messages: [
        for (final (i, line) in lines.indexed)
          ChatMessage(
            role: i.isEven ? 'user' : 'assistant',
            content: line,
            timestamp: DateTime(2026, 12, day, 12),
          ),
      ],
    );

void main() {
  final chats = ProjectChats([
    _chat('a', 'Launch plan', ['When do we launch?', 'We launch on 14 March.']),
    _chat('b', 'Budget', ['Set the hotel budget', 'The hotel budget is 900.'],
        day: 5),
    _chat('open', 'Open chat', ['hotel budget again'], day: 9),
    _chat('empty', 'Empty', []),
  ], currentChatId: 'open');

  test('lists the other chats, newest first', () {
    expect(chats.chats.map((c) => c.id), ['b', 'a']);
    expect(chats.index(), '- Budget (2026-12-05)\n- Launch plan (2026-12-01)');
    expect(chats.index(limit: 1), endsWith('- and 1 older chats'));
  });

  test('search ranks by shared words and leaves the open chat out', () {
    final hits = chats.search('what is the hotel budget?');
    expect(hits.first['chat_id'], 'b');
    expect(hits.map((h) => h['chat_id']), isNot(contains('open')));
    expect(chats.search('zebra'), isEmpty);
    expect(chats.search('what about the'), isEmpty);
    expect(chats.search('').first['chat'], 'Budget');
  });

  test('a title match counts even when no message has the word', () {
    final hits = ProjectChats([
      _chat('t', 'Garden', ['Hi', 'Plant roses.']),
    ]).search('garden');
    expect(hits.single['excerpt'], 'Plant roses.');
  });

  test('searches scripts without spaces', () {
    final hits = ProjectChats([
      _chat('z', '旅行', ['酒店预算是多少', '酒店预算是九百']),
    ]).search('我们的酒店预算');
    expect(hits, hasLength(2));
  });

  test('excerpts only come with a good match and stay short', () {
    expect(chats.excerptsFor('How much is the hotel budget?'), contains('900'));
    expect(chats.excerptsFor('Which hotel is nice in Rome?'), isNull);
    final long = ProjectChats([
      _chat('l', 'Long', ['${'x ' * 900}hotel budget ${'y ' * 900}']),
    ]);
    final excerpt = long.search('hotel budget').single['excerpt'] as String;
    expect(excerpt, contains('hotel budget'));
    expect(excerpt.length, lessThan(330));
  });

  test('tool traces are not chat text', () {
    final traced = ProjectChats([
      _chat('x', 'Trace', ['hotel', '🔧 [TOOL_CALL] {"q":"hotel"}']),
    ]);
    expect(traced.search('hotel'), hasLength(1));
    expect(traced.read('x')['text'], 'User: hotel');
  });

  test('reads by id or title, page by page, never the open chat', () {
    expect(chats.read('a')['text'], contains('Assistant: We launch on 14'));
    expect(chats.read('launch PLAN')['chat'], 'Launch plan');
    expect(() => chats.read('open'), throwsStateError);
    expect(() => chats.read('Open chat'), throwsStateError);

    final long = ProjectChats([
      _chat('l', 'Long', ['a' * 7000])
    ]);
    final first = long.read('l');
    expect(first['next_offset'], 6000);
    final rest = long.read('l', offset: 6000);
    expect(rest.containsKey('next_offset'), isFalse);
    expect(
      '${first['text']}${rest['text']}',
      'User: ${'a' * 7000}',
    );
  });
}
