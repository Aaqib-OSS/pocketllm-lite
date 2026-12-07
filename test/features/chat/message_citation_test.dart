import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/message_citation.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/citation_chips.dart';

void main() {
  const citation = MessageCitation(
    filename: 'report.pdf',
    excerpt: 'Revenue grew 12% in Q3.',
    documentId: 'd1',
    chunkId: 'c1',
    page: 3,
  );

  test('a citation survives encode and decode', () {
    expect(MessageCitation.tryDecode(citation.encode()), citation);
  });

  test('labels show page, section or just the file', () {
    expect(citation.label, 'report.pdf, p. 3');
    expect(
      const MessageCitation(filename: 'a.md', excerpt: 'x', section: 2).label,
      'a.md, section 2',
    );
    expect(const MessageCitation(filename: 'a.md', excerpt: 'x').label, 'a.md');
  });

  test('damaged stored citations are skipped, not thrown', () {
    expect(MessageCitation.tryDecode('not json'), isNull);
    expect(MessageCitation.tryDecode('[1,2]'), isNull);
    expect(MessageCitation.tryDecode('{"filename":1}'), isNull);
    final message = ChatMessage(
      role: 'assistant',
      content: 'hi',
      timestamp: DateTime(2026),
      citations: [citation.encode(), 'garbage'],
    );
    expect(message.decodedCitations, [citation]);
  });

  test('citations take part in message equality and copy', () {
    final a = ChatMessage(
      role: 'assistant',
      content: 'hi',
      timestamp: DateTime(2026),
      citations: [citation.encode()],
    );
    final b = a.copyWith(content: 'hi');
    expect(a, b);
    expect(a == a.copyWith(citations: ['{}']), isFalse);
  });

  testWidgets('chips open the passage with a plain caveat', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CitationChips(
            citations: const [citation],
            textColor: Colors.black,
          ),
        ),
      ),
    );
    expect(find.text('report.pdf, p. 3'), findsOneWidget);
    expect(find.text('Source passage'), findsOneWidget);

    await tester.tap(find.text('report.pdf, p. 3'));
    await tester.pumpAndSettle();
    expect(find.text('Page 3'), findsOneWidget);
    expect(find.text('Revenue grew 12% in Q3.'), findsOneWidget);
    expect(find.textContaining('may not have used it'), findsOneWidget);
  });

  testWidgets('no citations draws nothing when RAG did not run',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CitationChips(citations: [], textColor: Colors.black),
      ),
    );
    expect(find.byType(ActionChip), findsNothing);
    expect(find.text('No supporting sources retrieved'), findsNothing);
  });

  testWidgets('ungrounded RAG reply shows honest notice without source chips',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CitationChips(
            citations: [],
            textColor: Colors.black,
            ragAttempted: true,
          ),
        ),
      ),
    );
    expect(find.text('No supporting sources retrieved'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
  });

  test('linkInlineCitations links numbered and exact source labels safely', () {
    const second = MessageCitation(
      filename: 'notes.txt',
      excerpt: 'Second excerpt.',
      section: 2,
    );
    const input =
        'Revenue grew [Source 1] per [notes.txt, section 2]. Ignore [Source 9] '
        'and `[Source 1]` inside code:\n```\n[Source 1]\n```\n'
        'Keep existing [Source 1](https://example.com).';

    final linked = linkInlineCitations(input, const [citation, second]);

    expect(linked, contains('[Source 1](citation://0)'));
    expect(linked, contains('[notes.txt, section 2](citation://1)'));
    expect(linked, contains('Ignore [Source 9]'));
    expect(linked, contains('`[Source 1]`'));
    expect(linked, contains('```\n[Source 1]\n```'));
    expect(linked, contains('[Source 1](https://example.com)'));
  });

  test('ChatMessage distinguishes RAG off vs ungrounded vs cited replies', () {
    final plain = ChatMessage(
      role: 'assistant',
      content: 'hi',
      timestamp: DateTime(2026),
    );
    final ungrounded = ChatMessage(
      role: 'assistant',
      content: 'Not found in your documents.',
      timestamp: DateTime(2026),
      citations: const [],
    );
    final cited = ChatMessage(
      role: 'assistant',
      content: 'Supported [Source 1].',
      timestamp: DateTime(2026),
      citations: [citation.encode()],
    );

    expect(plain.ragWasAttempted, isFalse);
    expect(plain.hasNoRetrievedSources, isFalse);
    expect(ungrounded.ragWasAttempted, isTrue);
    expect(ungrounded.hasNoRetrievedSources, isTrue);
    expect(cited.ragWasAttempted, isTrue);
    expect(cited.hasNoRetrievedSources, isFalse);
  });
}
