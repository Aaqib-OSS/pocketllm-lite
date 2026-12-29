import '../features/chat/domain/models/chat_message.dart';
import '../features/chat/domain/models/chat_session.dart';
import 'bm25_scorer.dart';

/// Read-only view of the other chats in a project, for the chat that is open.
class ProjectChats {
  ProjectChats(Iterable<ChatSession> sessions, {String? currentChatId})
      : chats = [
          for (final session in sessions)
            if (session.id != currentChatId && session.messages.isNotEmpty)
              session,
        ]..sort((a, b) => _lastActive(b).compareTo(_lastActive(a)));

  static const searchToolId = 'project_chat_search';
  static const readToolId = 'project_chat_read';
  static const toolIds = {searchToolId, readToolId};

  /// What a message about earlier chats tends to say.
  static const topicWords = 'chat conversation discussion project earlier';

  static const _pageLength = 6000;
  static const _excerptLength = 320;

  /// Newest first, without the open chat.
  final List<ChatSession> chats;

  bool get isEmpty => chats.isEmpty;

  /// The titles, for the prompt.
  String index({int limit = 12}) => [
        for (final chat in chats.take(limit))
          '- ${_oneLine(chat.title, 80)} (${_day(_lastActive(chat))})',
        if (chats.length > limit) '- and ${chats.length - limit} older chats',
      ].join('\n');

  /// Messages that share words with [query], best match first. An empty query
  /// lists the newest chats.
  List<Map<String, dynamic>> search(
    String query, {
    int limit = 6,
    int minMatches = 1,
  }) {
    if (query.trim().isEmpty) {
      return [
        for (final chat in chats.take(limit))
          _hit(chat, _visible(chat).lastOrNull, const []),
      ];
    }
    final terms = _terms(query);
    if (terms.isEmpty) return const [];
    final needed = minMatches.clamp(1, terms.length);
    final hits = <({int score, ChatSession chat, ChatMessage? message})>[];
    for (final chat in chats) {
      final titleMatches = terms.where((t) => t.hasMatch(chat.title)).toSet();
      final before = hits.length;
      for (final message in _visible(chat)) {
        final inMessage = terms.where((t) => t.hasMatch(message.content));
        if (inMessage.isEmpty) continue;
        final score = {...titleMatches, ...inMessage}.length;
        if (score >= needed) {
          hits.add((score: score, chat: chat, message: message));
        }
      }
      if (hits.length == before && titleMatches.length >= needed) {
        hits.add((
          score: titleMatches.length,
          chat: chat,
          message: _visible(chat).lastOrNull,
        ));
      }
    }
    // List.sort is not stable, so newer chats win ties by position.
    final ranked = hits.indexed.toList()
      ..sort((a, b) {
        final byScore = b.$2.score.compareTo(a.$2.score);
        return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
      });
    return [
      for (final (_, hit) in ranked.take(limit))
        _hit(hit.chat, hit.message, terms),
    ];
  }

  /// Excerpts that fit [message], for a model that cannot search by itself.
  /// Null when nothing fits well.
  String? excerptsFor(String message) {
    final hits = search(message, limit: 3, minMatches: 2);
    if (hits.isEmpty) return null;
    return [
      for (final hit in hits)
        'From "${hit['chat']}" (${hit['date']}), ${hit['by']}: '
            '${hit['excerpt']}',
    ].join('\n');
  }

  /// One page of a chat, picked by its id or title.
  Map<String, dynamic> read(String chat, {int offset = 0}) {
    final wanted = chat.trim().toLowerCase();
    final match = chats
            .where(
              (c) => c.id == chat.trim() || c.title.toLowerCase() == wanted,
            )
            .firstOrNull ??
        (wanted.isEmpty
            ? null
            : chats
                .where((c) => c.title.toLowerCase().contains(wanted))
                .firstOrNull);
    if (match == null) {
      throw StateError('No other chat in this project is called "$chat".');
    }
    final text = [
      for (final message in _visible(match))
        '${_speaker(message)}: ${message.content.trim()}',
    ].join('\n\n');
    final start = offset.clamp(0, text.length);
    final end = (start + _pageLength).clamp(0, text.length);
    return {
      'chat': match.title,
      'date': _day(_lastActive(match)),
      'text': text.substring(start, end),
      if (end < text.length) 'next_offset': end,
    };
  }

  static Iterable<ChatMessage> _visible(ChatSession chat) =>
      chat.messages.where(
        (m) =>
            (m.role == 'user' || m.role == 'assistant') &&
            m.content.trim().isNotEmpty &&
            // Saved tool calls and their results.
            !m.content.startsWith('🔧 [TOOL_'),
      );

  static Map<String, dynamic> _hit(
    ChatSession chat,
    ChatMessage? message,
    List<RegExp> terms,
  ) =>
      {
        'chat': chat.title,
        'chat_id': chat.id,
        'date': _day(message?.timestamp ?? _lastActive(chat)),
        if (message != null) 'by': _speaker(message),
        if (message != null) 'excerpt': _excerpt(message.content, terms),
      };

  static String _excerpt(String content, List<RegExp> terms) {
    final text = content.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.length <= _excerptLength) return text;
    var at = text.length;
    for (final term in terms) {
      final found = term.firstMatch(text)?.start;
      if (found != null && found < at) at = found;
    }
    if (at == text.length) at = 0;
    final start = (at - 80).clamp(0, text.length - _excerptLength);
    final end = start + _excerptLength;
    return '${start > 0 ? '…' : ''}${text.substring(start, end)}'
        '${end < text.length ? '…' : ''}';
  }

  static final _noSpaces = RegExp(
    r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}]',
    unicode: true,
  );

  /// Words worth searching for. Scripts without spaces are split into pairs.
  static List<RegExp> _terms(String query) {
    final words = <String>{};
    for (final word in Bm25Scorer.tokenize(query)) {
      if (_noSpaces.hasMatch(word)) {
        if (word.length < 2) words.add(word);
        for (var i = 0; i + 2 <= word.length; i++) {
          words.add(word.substring(i, i + 2));
        }
      } else if (word.length > 2 && !_common.contains(word)) {
        words.add(word);
      }
    }
    return [
      for (final word in words)
        RegExp(
          _noSpaces.hasMatch(word)
              ? RegExp.escape(word)
              : '(?<![\\p{L}\\p{N}])${RegExp.escape(word)}',
          caseSensitive: false,
          unicode: true,
        ),
    ];
  }

  static const _common = {
    'about', 'and', 'any', 'are', 'can', 'chat', 'chats', 'could', 'did', //
    'does', 'for', 'from', 'give', 'had', 'has', 'have', 'help', 'how', //
    'into', 'its', 'just', 'like', 'make', 'more', 'not', 'our', 'out', //
    'please', 'project', 'say', 'should', 'some', 'tell', 'that', 'the', //
    'their', 'them', 'then', 'there', 'they', 'this', 'was', 'were', //
    'what', 'when', 'where', 'which', 'who', 'why', 'will', 'with', //
    'would', 'write', 'you', 'your',
  };

  static String _speaker(ChatMessage message) =>
      message.role == 'user' ? 'User' : 'Assistant';

  static DateTime _lastActive(ChatSession chat) =>
      chat.messages.lastOrNull?.timestamp ?? chat.createdAt;

  static String _day(DateTime date) =>
      date.toLocal().toIso8601String().substring(0, 10);

  static String _oneLine(String text, int max) {
    final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return line.length > max ? '${line.substring(0, max)}…' : line;
  }
}
