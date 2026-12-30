import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/services/document_ingestion_service.dart';
import 'package:pocketllm_lite/services/local_ocr_service.dart';
import 'package:pocketllm_lite/services/rag_service.dart';
import 'package:pocketllm_lite/services/scanned_pdf_reader.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

class _MixedPdfTextBackend implements PdfTextBackend {
  final List<String> pages;
  const _MixedPdfTextBackend(this.pages);

  @override
  List<String> extractPages(List<int> bytes) => pages;
}

class _FakePdfPageRenderPlatform implements PdfPageRenderPlatform {
  final Directory tempDir;
  final int count;

  _FakePdfPageRenderPlatform(this.tempDir, this.count);

  @override
  Future<int> pageCount(String pdfPath) async => count;

  @override
  Future<String> renderPage(String pdfPath, int page, int width) async {
    final file = File('${tempDir.path}/rendered_page_$page.png');
    await file.writeAsBytes(const [1, 2, 3, 4]);
    return file.path;
  }

  @override
  Future<void> close() async {}
}

class _RefusedOcrPlatform implements OcrPlatform {
  @override
  Future<Map<String, dynamic>> recognize(String imagePath) async =>
      throw const OcrError('Text recognition is not allowed.');
}

class _PerPageOcrPlatform implements OcrPlatform {
  final Map<int, Map<String, dynamic>> responsesByPage;
  _PerPageOcrPlatform(this.responsesByPage);

  @override
  Future<Map<String, dynamic>> recognize(String imagePath) async {
    final match = RegExp(r'rendered_page_(\d+)\.png$').firstMatch(imagePath);
    final page = int.parse(match!.group(1)!);
    return responsesByPage[page] ?? const {'text': '', 'confidence': null};
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pocketllm_ingestion_v2_');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test(
      'Markdown ingestion records nested headingPath, ignores fenced code headings, and cites headingPath',
      () async {
    final mdFile = File('${tempDir.path}/guide.md');
    await mdFile.writeAsString('''
# Installation

Overview paragraph for installing Blorple.

## Android

```bash
# This comment inside a fenced block is not a heading
adb devices
```

### Troubleshooting

Clear the app cache if local models do not appear.

## Desktop

Desktop builds use the standard Flutter toolchain.
''');

    final result = await DocumentIngestionService().ingestFile(mdFile);
    final doc = result['document'] as IngestedDocument;
    final chunks = result['chunks'] as List<DocumentChunk>;

    expect(doc.metadata['schemaVersion'], 2);
    expect(doc.metadata['chunkMetadataVersion'], 2);
    expect(doc.needsMetadataReindex, isFalse);

    final paths = [for (final c in chunks) c.headingPath];
    expect(
      paths,
      containsAll([
        'Installation',
        'Installation > Android',
        'Installation > Android > Troubleshooting',
        'Installation > Desktop',
      ]),
    );
    expect(
      paths.any((p) => p != null && p.contains('fenced block')),
      isFalse,
    );

    final troubleshootingChunk = chunks.firstWhere(
      (c) => c.headingPath == 'Installation > Android > Troubleshooting',
    );
    final context = RetrievedDocumentContext([
      DocumentSearchResult(
        DocumentChunk(
          id: troubleshootingChunk.id,
          documentId: troubleshootingChunk.documentId,
          content: troubleshootingChunk.content,
          index: troubleshootingChunk.index,
          metadata: {...troubleshootingChunk.metadata, 'filename': 'guide.md'},
        ),
        0.9,
      ),
    ]);
    expect(
      context.promptContext,
      contains('[guide.md, Installation > Android > Troubleshooting]'),
    );
    expect(
      context.citations.single.label,
      equals('guide.md · Installation > Android > Troubleshooting'),
    );
  });

  test('a short section or file becomes one passage, without repeated tails',
      () async {
    final markdown = File('${tempDir.path}/cabin.md');
    await markdown.writeAsString('''
## Heating

Turn the dial to 3. The cabin needs 40 minutes. Never cover the vent.

## Water

The valve is under the sink. Close it in winter.
''');
    final text = File('${tempDir.path}/cabin.txt');
    await text.writeAsString(
      'The key is in the grey box. Check-in is at 3 pm. The boat is free.',
    );
    final service = DocumentIngestionService();

    final sections = (await service.ingestFile(markdown))['chunks'] as List;
    final plain = (await service.ingestFile(text))['chunks'] as List;

    expect(sections, hasLength(2));
    expect(plain, hasLength(1));
  });

  test(
      'long text overlaps between passages and keeps every sentence once more '
      'at most', () async {
    final sentences = [
      for (var i = 0; i < 120; i++)
        'Sentence number $i describes one more shelf in the old library.',
    ];
    final file = File('${tempDir.path}/long.txt');
    await file.writeAsString(sentences.join(' '));

    final chunks = (await DocumentIngestionService().ingestFile(file))['chunks']
        as List<DocumentChunk>;

    expect(chunks.length, greaterThan(2));
    for (final sentence in sentences) {
      final holders = chunks.where((c) => c.content.contains(sentence)).length;
      expect(holders, inInclusiveRange(1, 2), reason: sentence);
    }
    for (var i = 1; i < chunks.length; i++) {
      final first = chunks[i].content.split('\n\n').first;
      expect(chunks[i - 1].content, contains(first));
      expect(chunks[i - 1].content, isNot(contains(chunks[i].content)));
    }
  });

  test('CSV ingestion repeats headers, stores rowRange, and cites row ranges',
      () async {
    final csvFile = File('${tempDir.path}/sales.csv');
    final rows = [
      'id,customer,notes',
      for (var i = 1; i <= 60; i++)
        '$i,"Customer, #$i","Order note for item $i with enough detail to span chunks"',
    ];
    await csvFile.writeAsString(rows.join('\n'));

    final result = await DocumentIngestionService().ingestFile(csvFile);
    final chunks = result['chunks'] as List<DocumentChunk>;

    expect(chunks.length, greaterThan(1));
    expect(chunks.first.metadata['rowStart'], equals(1));
    expect(chunks.first.rowRange, isNotNull);
    expect(chunks.last.metadata['rowEnd'], equals(60));
    for (final chunk in chunks) {
      expect(chunk.content.startsWith('id,customer,notes\n'), isTrue);
      expect(chunk.rowRange, isNotNull);
    }

    final second = chunks[1];
    final context = RetrievedDocumentContext([
      DocumentSearchResult(
        DocumentChunk(
          id: second.id,
          documentId: second.documentId,
          content: second.content,
          index: second.index,
          metadata: {...second.metadata, 'filename': 'sales.csv'},
        ),
        0.8,
      ),
    ]);
    expect(context.promptContext,
        contains('[sales.csv, rows ${second.rowRange}]'));
    expect(context.citations.single.label,
        equals('sales.csv, rows ${second.rowRange}'));
  });

  test(
      'mixed PDF stores per-page OCR confidence, flags low-confidence pages for review, and never fabricates null confidence',
      () async {
    final pdfFile = File('${tempDir.path}/mixed_scan.pdf');
    await pdfFile.writeAsBytes(const [0x25, 0x50, 0x44, 0x46]); // dummy bytes

    final reader = ScannedPdfReader(
      renderer: _FakePdfPageRenderPlatform(tempDir, 4),
      ocr: _PerPageOcrPlatform({
        1: {'text': 'Clear scanned contract clause.', 'confidence': 0.94},
        2: {'text': 'Blurry f4int scan t3xt.', 'confidence': 0.48},
        3: {'text': 'Scan where engine gave no score.', 'confidence': null},
      }),
      isSupported: () => true,
    );
    final service = DocumentIngestionService(
      pdfBackend: const _MixedPdfTextBackend([
        'Page one has selectable typed text.',
        '',
        '',
        '',
      ]),
      scannedPdfReader: reader,
    );

    final result = await service.ingestFile(pdfFile);
    final doc = result['document'] as IngestedDocument;
    final chunks = result['chunks'] as List<DocumentChunk>;

    expect(doc.metadata['ocr'], isTrue);
    expect(doc.ocrPageConfidences[1], isNull); // typed page
    expect(doc.ocrPageConfidences[2], closeTo(0.94, 0.0001));
    expect(doc.ocrPageConfidences[3], closeTo(0.48, 0.0001));
    expect(doc.ocrPageConfidences.containsKey(4), isFalse); // never fabricated
    expect(doc.ocrNeedsReviewPages, equals([3]));
    expect(doc.hasPagesNeedingReview, isTrue);
    expect(doc.pagesWithoutText, isEmpty);

    final page1Chunk = chunks.firstWhere((c) => c.metadata['page'] == 1);
    final page2Chunk = chunks.firstWhere((c) => c.metadata['page'] == 2);
    final page3Chunk = chunks.firstWhere((c) => c.metadata['page'] == 3);
    final page4Chunk = chunks.firstWhere((c) => c.metadata['page'] == 4);

    expect(page1Chunk.ocrConfidence, isNull);
    expect(page1Chunk.needsReview, isFalse);

    expect(page2Chunk.ocrConfidence, closeTo(0.94, 0.0001));
    expect(page2Chunk.needsReview, isFalse);

    expect(page3Chunk.ocrConfidence, closeTo(0.48, 0.0001));
    expect(page3Chunk.needsReview, isTrue);

    expect(page4Chunk.ocrConfidence, isNull);
    expect(page4Chunk.needsReview, isFalse);
  });

  test('a scan that could not be read is listed as a page without text',
      () async {
    final pdfFile = File('${tempDir.path}/refused.pdf');
    await pdfFile.writeAsBytes(const [0x25, 0x50, 0x44, 0x46]);
    final service = DocumentIngestionService(
      pdfBackend: const _MixedPdfTextBackend([
        'Page one has selectable typed text.',
        '',
      ]),
      scannedPdfReader: ScannedPdfReader(
        renderer: _FakePdfPageRenderPlatform(tempDir, 2),
        ocr: _RefusedOcrPlatform(),
        isSupported: () => true,
      ),
    );

    final result = await service.ingestFile(pdfFile);
    final doc = result['document'] as IngestedDocument;

    expect(doc.totalChunks, 1);
    expect(doc.metadata['ocr'], isNull);
    expect(doc.pagesWithoutText, [2]);
    expect(
      IngestedDocument.fromJson(doc.toJson()).pagesWithoutText,
      [2],
    );
  });
}
