import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/services/document_ingestion_service.dart';
import 'package:pocketllm_lite/services/local_ocr_service.dart';
import 'package:pocketllm_lite/services/pdfium_text_backend.dart';
import 'package:pocketllm_lite/services/scanned_pdf_reader.dart';

/// Builds a PDF with one distinct sentence per page.
Future<File> _buildPdf(Directory directory, List<String> pages) async {
  final document = pw.Document();
  for (final text in pages) {
    document.addPage(
      pw.Page(build: (_) => pw.Center(child: pw.Text(text))),
    );
  }
  final file = File('${directory.path}/fixture.pdf');
  await file.writeAsBytes(await document.save());
  return file;
}

class _FakePdfBackend implements PdfTextBackend {
  final List<String> pages;
  _FakePdfBackend(this.pages);

  @override
  List<String> extractPages(List<int> bytes) => pages;
}

void main() {
  if (Platform.isLinux) {
    PdfiumTextBackend.modulePath =
        File('build/native_assets/linux/libpdfium.so').absolute.path;
  }

  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('pocketllm-pdf-');
  });

  tearDown(() => directory.delete(recursive: true));

  test('pages are extracted in order with real page citations', () async {
    final file = await _buildPdf(directory, [
      'Alpha page discusses quantization formats.',
      'Beta page describes retrieval and citations.',
      'Gamma page covers backups and encryption.',
    ]);

    final result = await DocumentIngestionService().ingestFile(file);
    final document = result['document'] as IngestedDocument;
    final chunks = result['chunks'] as List<DocumentChunk>;

    expect(document.metadata['pageCount'], 3);
    expect(document.metadata['format'], 'pdf');
    final byPage = {
      for (final chunk in chunks) chunk.metadata['page'] as int: chunk.content,
    };
    expect(byPage.keys.toSet(), {1, 2, 3});
    expect(byPage[1], contains('quantization'));
    expect(byPage[2], contains('retrieval'));
    expect(byPage[3], contains('encryption'));
    // A page's text must never leak into another page's citation.
    expect(byPage[1], isNot(contains('retrieval')));
    expect(chunks.every((chunk) => chunk.metadata['section'] == null), isTrue);
  });

  test('the PDF engine can be swapped without touching chunking', () async {
    final file = await _buildPdf(directory, ['ignored by the fake backend']);

    final result = await DocumentIngestionService(
      pdfBackend: _FakePdfBackend(['First page text.', 'Second page text.']),
    ).ingestFile(file);

    final chunks = result['chunks'] as List<DocumentChunk>;
    expect(chunks.map((c) => c.metadata['page']), [1, 2]);
    expect(chunks.first.content, 'First page text.');
  });

  test('a PDF without selectable text explains OCR is Android-only here',
      () async {
    final file = await _buildPdf(directory, ['text']);
    await expectLater(
      DocumentIngestionService(
        pdfBackend: _FakePdfBackend(['', '   ']),
        scannedPdfReader: ScannedPdfReader(isSupported: () => false),
      ).ingestFile(file),
      throwsA(
        isA<DocumentParseError>().having(
          (error) => error.message,
          'message',
          contains('scanned PDFs with OCR'),
        ),
      ),
    );
  });

  test('malformed PDF bytes fail with a structured parse error', () async {
    final file = File('${directory.path}/broken.pdf');
    await file.writeAsBytes(List<int>.generate(256, (i) => i));
    await expectLater(
      DocumentIngestionService().ingestFile(file),
      throwsA(isA<DocumentParseError>()),
    );
  });

  test('a password-protected PDF says so', () async {
    // A page tree plus a standard encryption dictionary whose password check
    // cannot succeed.
    final zeros = '00' * 32;
    final file = File('${directory.path}/locked.pdf');
    await file.writeAsString('%PDF-1.4\n'
        '1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n'
        '2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n'
        '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 9 9]>>endobj\n'
        '4 0 obj<</Filter/Standard/V 1/R 2/O<$zeros>/U<$zeros>/P -4>>endobj\n'
        'trailer<</Root 1 0 R/Encrypt 4 0 R/ID[<00><00>]/Size 5>>\n%%EOF');
    await expectLater(
      DocumentIngestionService().ingestFile(file),
      throwsA(
        isA<DocumentParseError>().having(
          (error) => error.message,
          'message',
          contains('password'),
        ),
      ),
    );
  });

  test('non-Latin text and long documents keep their page order', () async {
    final font = pw.Font.ttf(
      File('assets/fonts/CascadiaMono.ttf')
          .readAsBytesSync()
          .buffer
          .asByteData(),
    );
    final document = pw.Document();
    for (var i = 0; i < 150; i++) {
      document.addPage(
        pw.Page(
          build: (_) => pw.Text(
            'Страница $i. Σελίδα $i. Größe $i.',
            style: pw.TextStyle(font: font),
          ),
        ),
      );
    }
    final pages =
        await const PdfiumTextBackend().extractPages(await document.save());
    expect(pages, hasLength(150));
    for (var i = 0; i < 150; i++) {
      expect(pages[i], 'Страница $i. Σελίδα $i. Größe $i.');
    }
  });

  test('words split at a line end are joined again', () {
    expect(
        cleanPdfText('quanti\u0002\r\nzation\r\nnext'), 'quantization\nnext');
    expect(cleanPdfText('re\uFFFEtrieval'), 'retrieval');
  });

  group('scanned PDFs', () {
    ScannedPdfReader reader(List<String> ocrTexts, List<String> rendered) =>
        ScannedPdfReader(
          isSupported: () => true,
          renderer: _FakeRenderer(directory, ocrTexts.length, rendered),
          ocr: _FakeOcr(ocrTexts),
        );

    test('falls back to OCR page by page and marks the document', () async {
      final file = await _buildPdf(directory, ['text']);
      final progress = <String>[];
      final rendered = <String>[];
      final result = await DocumentIngestionService(
        pdfBackend: _FakePdfBackend(['', '']),
        scannedPdfReader: reader(
          ['Invoice total is forty two dollars.', 'Signed by the supplier.'],
          rendered,
        ),
      ).ingestFile(file, onOcrProgress: (d, t) => progress.add('$d/$t'));

      final document = result['document'] as IngestedDocument;
      final chunks = result['chunks'] as List<DocumentChunk>;
      expect(document.metadata['ocr'], true);
      expect(document.metadata['pageCount'], 2);
      expect(chunks.map((c) => c.metadata['page']).toSet(), {1, 2});
      expect(chunks.first.content, contains('forty two dollars'));
      expect(progress, ['1/2', '2/2']);
      for (final path in rendered) {
        expect(File(path).existsSync(), isFalse,
            reason: 'rendered page images must be deleted after OCR');
      }
    });

    test('text PDFs never touch OCR', () async {
      final file = await _buildPdf(directory, ['real text']);
      final rendered = <String>[];
      final result = await DocumentIngestionService(
        pdfBackend: _FakePdfBackend(['Real selectable text.']),
        scannedPdfReader: reader(['should not be used'], rendered),
      ).ingestFile(file);
      expect((result['document'] as IngestedDocument).metadata['ocr'], isNull);
      expect(rendered, isEmpty);
    });

    test('only the scanned pages of a mixed PDF are read with OCR', () async {
      final file = await _buildPdf(directory, ['text']);
      final rendered = <String>[];
      final result = await DocumentIngestionService(
        pdfBackend: _FakePdfBackend(['Typed one.', '', 'Typed three.', ' ']),
        scannedPdfReader: ScannedPdfReader(
          isSupported: () => true,
          renderer: _FakeRenderer(directory, 4, rendered),
          ocr: _FakeOcr(['Scanned two.', '']),
        ),
      ).ingestFile(file);

      final chunks = result['chunks'] as List<DocumentChunk>;
      expect({
        for (final c in chunks) c.metadata['page']: c.content
      }, {
        1: 'Typed one.',
        2: 'Scanned two.',
        3: 'Typed three.',
      });
      expect(
          rendered.map((path) => path.split('page_').last), ['1.png', '3.png']);
      expect((result['document'] as IngestedDocument).metadata['ocr'], true);
    });

    test('a mixed PDF keeps its typed pages when OCR fails', () async {
      final file = await _buildPdf(directory, ['text']);
      final result = await DocumentIngestionService(
        pdfBackend: _FakePdfBackend(['Typed one.', '']),
        scannedPdfReader: ScannedPdfReader(
          isSupported: () => true,
          renderer: _FakeRenderer(directory, 0, []),
          ocr: _FakeOcr([]),
        ),
      ).ingestFile(file);
      expect((result['chunks'] as List<DocumentChunk>).single.content,
          'Typed one.');
      expect((result['document'] as IngestedDocument).metadata['ocr'], isNull);
    });

    test('a scan OCR cannot read fails with a clear message', () async {
      final file = await _buildPdf(directory, ['x']);
      await expectLater(
        DocumentIngestionService(
          pdfBackend: _FakePdfBackend(['']),
          scannedPdfReader: reader([''], []),
        ).ingestFile(file),
        throwsA(
          isA<DocumentParseError>().having(
            (e) => e.message,
            'message',
            contains('even with OCR'),
          ),
        ),
      );
    });

    test('very long scans are capped', () async {
      final rendered = <String>[];
      final capped = ScannedPdfReader(
        isSupported: () => true,
        renderer: _FakeRenderer(directory, 200, rendered),
        ocr: _FakeOcr(List.filled(200, 'page text')),
        maxPages: 5,
      );
      final pages = await capped.readPages('ignored.pdf');
      expect(pages, hasLength(5));
    });
  });
}

class _FakeRenderer implements PdfPageRenderPlatform {
  _FakeRenderer(this.directory, this.pages, this.rendered);
  final Directory directory;
  final int pages;
  final List<String> rendered;

  @override
  Future<int> pageCount(String pdfPath) async => pages;

  @override
  Future<String> renderPage(String pdfPath, int page, int width) async {
    final file = File('${directory.path}/page_$page.png')
      ..writeAsBytesSync([1, 2, 3]);
    rendered.add(file.path);
    return file.path;
  }

  @override
  Future<void> close() async {}
}

class _FakeOcr implements OcrPlatform {
  _FakeOcr(this.texts);
  final List<String> texts;
  int calls = 0;

  @override
  Future<Map<String, dynamic>> recognize(String imagePath) async =>
      {'text': texts[calls++]};
}
