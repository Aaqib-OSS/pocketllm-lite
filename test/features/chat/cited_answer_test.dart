import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/chat/domain/models/cited_answer_model.dart';
import 'package:pocketllm_lite/features/chat/domain/models/message_citation.dart';
import 'package:pocketllm_lite/features/chat/domain/models/tool_call_record.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/cited_answer_view.dart';

void main() {
  const webSearchOutput = '''
Search Results for "Wadi Shab best time" (via Tavily):
[Source 1] Title: Wadi Shab — walking routes and safety notes
URL: https://www.omantourism.gov.om/wadi-shab
Published: 2026-01-10
Snippet: The walk to the pools takes about 45 minutes each way and involves a short boat crossing at the trailhead.

[Source 2] Title: The best time to visit Oman: a month-by-month guide
URL: https://lonelyplanet.com/oman-best-time
Snippet: November to March is the most comfortable window for Wadi Shab, with daytime highs in the high twenties.

[Source 3] Title: Muscat climate normals, 1991–2020
URL: https://met.gov.om/climate
Snippet: Summer temperatures regularly pass 40°C in Muscat and surrounding wadis.
''';

  const webTool = ToolCallRecord(
    id: 'tc_1',
    toolName: 'web_search',
    humanSummary: 'Searched the web for "Wadi Shab best time"',
    status: ToolCallStatus.success,
    rawOutput: webSearchOutput,
  );

  test('extracts web search and RAG sources cleanly and deduplicates fetch_url',
      () {
    const fetchTool = ToolCallRecord(
      id: 'tc_2',
      toolName: 'fetch_url',
      humanSummary: 'Read https://www.omantourism.gov.om/wadi-shab',
      status: ToolCallStatus.success,
      rawOutput:
          'Page: https://www.omantourism.gov.om/wadi-shab\nRead with: jina\n\n# Wadi Shab Official Guide\nFull details.',
    );
    const rag = MessageCitation(
      filename: 'oman-trip.pdf',
      excerpt: 'Bring water shoes for the cave swim.',
      page: 2,
      documentId: 'doc_1',
      chunkId: 'ch_1',
    );

    final sources = CitedAnswerParser.extractSources(
      toolCalls: const [webTool, fetchTool],
      ragCitations: const [rag],
      content: 'November to March is ideal [2][3].',
    );

    expect(sources.length, 4);
    expect(sources[0].domain, 'omantourism.gov.om');
    expect(sources[0].title, contains('Wadi Shab'));
    expect(sources[1].domain, 'lonelyplanet.com');
    expect(sources[2].domain, 'met.gov.om');
    expect(sources[3].kind, CitedSourceKind.document);
    expect(sources[3].title, 'oman-trip.pdf');
    expect(sources[3].domain, 'Page 2');
  });

  test(
      'parses inline [n], [Source N], markdown links, and preserves code/decimals',
      () {
    const answer = '''
## Timing

November to March is comfortable (around 28.5°C) [2, 3]. The walk takes 45 minutes ([omantourism.gov.om](https://www.omantourism.gov.om/wadi-shab)).

- Check the [climate guide](https://met.gov.om/climate) before summer.
- Keep `arr[1]` untouched inside inline code.

```dart
final x = items[1];
```
''';

    final doc = CitedAnswerParser.build(
      content: answer,
      toolCalls: const [webTool],
      ragCitations: const [],
    );

    expect(doc, isNotNull);
    expect(doc!.sources.length, 3);
    expect(doc.hasInlineCitations, isTrue);

    final heading = doc.blocks[0];
    expect(heading.kind, CitedBlockKind.heading);
    expect(heading.headingLevel, 2);

    final para = doc.blocks[1];
    expect(para.kind, CitedBlockKind.paragraph);
    expect(para.sentences.length, 2);
    expect(para.sentences[0].text, contains('28.5°C'));
    expect(para.sentences[0].cites, [1, 2]);
    expect(para.sentences[1].text, 'The walk takes 45 minutes.');
    expect(para.sentences[1].cites, [0]);

    final bullet1 = doc.blocks[2];
    expect(bullet1.kind, CitedBlockKind.bulletItem);
    // Grammatical link text is preserved while attaching cite index 2
    expect(bullet1.sentences.first.text, contains('climate guide'));
    expect(bullet1.sentences.first.cites, [2]);

    final bullet2 = doc.blocks[3];
    expect(bullet2.sentences.first.text, contains('`arr[1]`'));
    expect(bullet2.sentences.first.cites, isEmpty);

    final codeBlock = doc.blocks[4];
    expect(codeBlock.kind, CitedBlockKind.rawMarkdown);
    expect(codeBlock.rawMarkdown, contains('items[1]'));
  });

  test('a space before punctuation is never turned into other text', () {
    final doc = CitedAnswerParser.build(
      content: 'The walk takes 45 minutes [1] .\n\n'
          'On y va en mars ?\n\n'
          'Here it is: ![map](https://met.gov.om/map.png)',
      toolCalls: const [webTool],
      ragCitations: const [],
    )!;

    expect(doc.blocks[0].sentences.single.text, 'The walk takes 45 minutes.');
    expect(doc.blocks[1].sentences.single.text, 'On y va en mars ?');
    expect(
      doc.blocks[2].sentences.single.text,
      'Here it is: ![map](https://met.gov.om/map.png)',
    );
    expect(doc.sources.length, 3, reason: 'a picture is not a source');
  });

  test('a document source shows its heading, page or rows', () {
    String label(MessageCitation citation) => CitedAnswerParser.extractSources(
          toolCalls: const [],
          ragCitations: [citation],
          content: 'Answer [1].',
        ).single.domain;

    expect(
      label(const MessageCitation(
        filename: 'cabin.md',
        excerpt: 'The valve is under the sink.',
        section: 6,
        headingPath: 'Cabin guide > Water',
      )),
      'Water',
    );
    expect(
      label(const MessageCitation(
        filename: 'plan.pdf',
        excerpt: 'Start in May.',
        page: 2,
      )),
      'Page 2',
    );
    expect(
      label(const MessageCitation(
        filename: 'sales.csv',
        excerpt: '12, Oslo',
        section: 1,
        rowRange: '1-40',
      )),
      'Rows 1-40',
    );
  });

  test('falls back to lexical grounding when model omits inline markers', () {
    const answer =
        'November to March is the most comfortable window for Wadi Shab with highs in the twenties. '
        'The walk to the pools takes about 45 minutes with a short boat crossing at the trailhead.';

    final doc = CitedAnswerParser.build(
      content: answer,
      toolCalls: const [webTool],
      ragCitations: const [],
    );

    expect(doc, isNotNull);
    expect(doc!.hasInlineCitations, isTrue);
    final sentences = doc.blocks.first.sentences;
    expect(sentences.length, 2);
    expect(sentences[0].cites, contains(1));
    expect(sentences[1].cites, contains(0));
  });

  test('returns null for ordinary assistant replies without sources', () {
    final doc = CitedAnswerParser.build(
      content: 'Here is a normal answer without web or RAG sources.',
      toolCalls: const [],
      ragCitations: const [],
    );
    expect(doc, isNull);
  });

  testWidgets(
      'CitedAnswerView highlights bidirectionally and opens source sheet',
      (tester) async {
    final doc = CitedAnswerParser.build(
      content:
          'November to March is best [2][3]. The trail takes 45 minutes [1].',
      toolCalls: const [webTool],
      ragCitations: const [],
    )!;

    Uri? openedUri;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Builder(
              builder: (context) => CitedAnswerView(
                document: doc,
                textColor: Theme.of(context).colorScheme.onSurface,
                fontSize: 15,
                markdownStyleSheet:
                    MarkdownStyleSheet.fromTheme(Theme.of(context)),
                onOpenUrl: (uri) async {
                  openedUri = uri;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sources'), findsOneWidget);
    expect(find.text('Answer'), findsOneWidget);
    expect(find.text('omantourism.gov.om'), findsOneWidget);
    expect(find.text('lonelyplanet.com'), findsOneWidget);

    // 1st tap on Source 1 highlights and shows Clear pill
    await tester.tap(find.text('omantourism.gov.om'));
    await tester.pumpAndSettle();
    expect(find.text('Clear'), findsOneWidget);

    // 2nd tap on active Source 1 opens the source preview sheet
    await tester.tap(find.text('omantourism.gov.om'));
    await tester.pumpAndSettle();
    expect(find.text('Open source'), findsOneWidget);

    await tester.tap(find.text('Open source'));
    await tester.pumpAndSettle();
    expect(openedUri?.host, 'www.omantourism.gov.om');
  });

  testWidgets('a picture in an answer with sources is shown as blocked',
      (tester) async {
    final doc = CitedAnswerParser.build(
      content: 'It opens in March [1]. Map: ![Trail map](https://x.example/a)',
      toolCalls: const [webTool],
      ragCitations: const [],
    )!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CitedAnswerView(
            document: doc,
            textColor: Colors.black,
            fontSize: 15,
            markdownStyleSheet: MarkdownStyleSheet(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Network image blocked for privacy'), findsOneWidget);
    expect(find.text('Trail map'), findsOneWidget);
    expect(find.textContaining('!', findRichText: true), findsNothing);
  });
}
