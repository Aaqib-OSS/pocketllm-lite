import 'embedding_service.dart';
import 'local_ocr_service.dart';
import 'pdfium_text_backend.dart';
import 'scanned_pdf_reader.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../features/rag/domain/document.dart';
import 'context_budget_manager.dart';

class DocumentParseError implements Exception {
  final String message;
  final Object? cause;

  const DocumentParseError(this.message, [this.cause]);

  @override
  String toString() => cause == null ? message : '$message: $cause';
}

/// Extracts the text of each page of a PDF.
///
/// Kept behind an interface so the PDF engine can be replaced without touching
/// chunking, citations or retrieval. Implementations must return one string per page, in
/// page order, and throw on malformed or encrypted input.
abstract class PdfTextBackend {
  FutureOr<List<String>> extractPages(List<int> bytes);
}

class _ExtractedPage {
  final int number;
  final String text;
  final bool usedOcr;
  final double? ocrConfidence;

  const _ExtractedPage(
    this.number,
    this.text, {
    this.usedOcr = false,
    this.ocrConfidence,
  });
}

class _MarkdownSection {
  final String headingPath;
  final String text;

  const _MarkdownSection({
    required this.headingPath,
    required this.text,
  });
}

/// Cuts the text of a document into passages. Holds nothing but plain data, so
/// it can run in the background.
class _DocumentChunker {
  const _DocumentChunker(this._uuid, this._tokenizer);

  static final RegExp _paragraphBreak =
      RegExp(r'\n\s*\n|(?<=[.!?])\s+(?=[A-Z0-9])');
  static final RegExp _spaces = RegExp(r'\s+');

  final Uuid _uuid;
  final ContextBudgetManager _tokenizer;

  List<DocumentChunk> chunk(
    String documentId,
    String extension,
    List<_ExtractedPage> pages,
  ) =>
      switch (extension) {
        '.md' => _chunkMarkdown(documentId, pages.single.text),
        '.csv' => _chunkCsv(documentId, pages.single.text),
        _ => _chunkPages(documentId, pages, paged: extension == '.pdf'),
      };

  /// Joins [paragraphs] into passages of about [targetTokens]. Neighbouring
  /// passages share about [overlapTokens], so a fact on the border is found
  /// from both sides. The passage that reaches the end is the last one.
  Iterable<({String content, int tokens})> _passages(
    List<String> paragraphs,
    int targetTokens,
    int overlapTokens,
  ) sync* {
    final costs = [for (final p in paragraphs) _tokenizer.estimateTokens(p)];
    var start = 0;
    while (start < paragraphs.length) {
      var end = start + 1;
      var tokens = costs[start];
      while (end < paragraphs.length && tokens + costs[end] <= targetTokens) {
        tokens += costs[end++];
      }
      yield (
        content: paragraphs.sublist(start, end).join('\n\n'),
        tokens: tokens,
      );
      if (end == paragraphs.length) return;

      var shared = 0;
      var next = end;
      while (next > start + 1 && shared < overlapTokens) {
        shared += costs[--next];
      }
      start = next;
    }
  }

  List<DocumentChunk> _chunkMarkdown(
    String documentId,
    String markdown, {
    int targetTokens = 450,
    int overlapTokens = 75,
  }) {
    if (targetTokens <= 0 ||
        overlapTokens < 0 ||
        overlapTokens >= targetTokens) {
      throw ArgumentError('Chunk token settings are invalid.');
    }

    final sections = _splitMarkdownSections(markdown);
    final chunks = <DocumentChunk>[];
    for (final section in sections) {
      final paragraphs = section.text
          .replaceAll('\r\n', '\n')
          .split(_paragraphBreak)
          .map((part) => part.replaceAll(_spaces, ' ').trim())
          .where((part) => part.isNotEmpty)
          .toList(growable: false);
      final passages = _passages(paragraphs, targetTokens, overlapTokens);
      for (final (:content, :tokens) in passages) {
        final hasHeading = section.headingPath.isNotEmpty;
        chunks.add(
          DocumentChunk(
            id: _uuid.v4(),
            documentId: documentId,
            content: content,
            index: chunks.length,
            metadata: {
              'sourceType': DocumentChunk.sourceTypeDocument,
              'section': chunks.length + 1,
              if (hasHeading) 'headingPath': section.headingPath,
              'tokenCount': tokens,
              'citation': hasHeading
                  ? section.headingPath
                  : 'Section ${chunks.length + 1}',
            },
          ),
        );
      }
    }
    return chunks;
  }

  List<_MarkdownSection> _splitMarkdownSections(String markdown) {
    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final headingPattern = RegExp(r'^(#{1,6})\s+(.+?)\s*#*$');
    final fencePattern = RegExp(r'^\s*(```|~~~)');
    final headingStack = <({int level, String title})>[];
    final sections = <_MarkdownSection>[];
    final currentLines = <String>[];
    var currentPath = '';
    var hasBodySinceHeading = false;
    String? activeFence;

    void flushCurrent() {
      final text = currentLines.join('\n').trim();
      if (text.isNotEmpty) {
        sections.add(_MarkdownSection(headingPath: currentPath, text: text));
      }
      currentLines.clear();
      hasBodySinceHeading = false;
    }

    for (final line in lines) {
      final fenceMatch = fencePattern.firstMatch(line);
      if (fenceMatch != null) {
        final marker = fenceMatch.group(1)!;
        if (activeFence == null) {
          activeFence = marker;
        } else if (activeFence == marker) {
          activeFence = null;
        }
        currentLines.add(line);
        hasBodySinceHeading = true;
        continue;
      }

      if (activeFence == null) {
        final headingMatch = headingPattern.firstMatch(line);
        if (headingMatch != null) {
          final level = headingMatch.group(1)!.length;
          final title = headingMatch.group(2)!.trim();
          if (hasBodySinceHeading) {
            flushCurrent();
          } else {
            currentLines.clear();
          }
          while (headingStack.isNotEmpty && headingStack.last.level >= level) {
            headingStack.removeLast();
          }
          headingStack.add((level: level, title: title));
          currentPath = headingStack.map((entry) => entry.title).join(' > ');
          currentLines.add(line);
          continue;
        }
      }

      if (line.trim().isNotEmpty) {
        hasBodySinceHeading = true;
      }
      currentLines.add(line);
    }

    flushCurrent();
    return sections;
  }

  List<DocumentChunk> _chunkCsv(
    String documentId,
    String csvText, {
    int targetTokens = 450,
  }) {
    if (targetTokens <= 0) {
      throw ArgumentError('Chunk token settings are invalid.');
    }
    final rows = _parseCsvRows(csvText)
        .where((row) => row.trim().isNotEmpty)
        .toList(growable: false);
    if (rows.isEmpty) return const [];

    if (rows.length == 1) {
      final tokens = _tokenizer.estimateTokens(rows.first);
      return [
        DocumentChunk(
          id: _uuid.v4(),
          documentId: documentId,
          content: rows.first,
          index: 0,
          metadata: {
            'sourceType': DocumentChunk.sourceTypeDocument,
            'section': 1,
            'rowStart': 1,
            'rowEnd': 1,
            'rowRange': '1',
            'tokenCount': tokens,
            'citation': 'Rows 1',
          },
        ),
      ];
    }

    final header = rows.first;
    final headerTokens = _tokenizer.estimateTokens(header);
    final dataRows = rows.sublist(1);
    final chunks = <DocumentChunk>[];

    var cursor = 0;
    while (cursor < dataRows.length) {
      final selected = <String>[header];
      var tokens = headerTokens;
      final rowStart = cursor + 1; // 1-based data row index
      var rowEnd = rowStart;
      var index = cursor;

      while (index < dataRows.length) {
        final row = dataRows[index];
        final rowTokens = _tokenizer.estimateTokens(row);
        if (selected.length > 1 && tokens + rowTokens > targetTokens) {
          break;
        }
        selected.add(row);
        tokens += rowTokens;
        rowEnd = index + 1;
        index++;
      }

      final range = rowStart == rowEnd ? '$rowStart' : '$rowStart-$rowEnd';
      chunks.add(
        DocumentChunk(
          id: _uuid.v4(),
          documentId: documentId,
          content: selected.join('\n'),
          index: chunks.length,
          metadata: {
            'sourceType': DocumentChunk.sourceTypeDocument,
            'section': chunks.length + 1,
            'rowStart': rowStart,
            'rowEnd': rowEnd,
            'rowRange': range,
            'tokenCount': tokens,
            'citation': 'Rows $range',
          },
        ),
      );
      cursor = index > cursor ? index : cursor + 1;
    }

    return chunks;
  }

  /// Splits CSV text into logical record strings, keeping newlines inside
  /// double-quoted fields attached to their owning row.
  List<String> _parseCsvRows(String input) {
    final normalized = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    const quote = 0x22;
    const lineEnd = 0x0A;
    final rows = <String>[];
    var start = 0;
    // An escaped quote ("") switches twice, so it changes nothing.
    var inQuotes = false;
    for (var i = 0; i < normalized.length; i++) {
      final unit = normalized.codeUnitAt(i);
      if (unit == quote) {
        inQuotes = !inQuotes;
      } else if (unit == lineEnd && !inQuotes) {
        rows.add(normalized.substring(start, i));
        start = i + 1;
      }
    }
    if (start < normalized.length) rows.add(normalized.substring(start));
    return rows;
  }

  List<DocumentChunk> _chunkPages(
    String documentId,
    List<_ExtractedPage> pages, {
    bool paged = true,
    int targetTokens = 450,
    int overlapTokens = 75,
  }) {
    if (targetTokens <= 0 ||
        overlapTokens < 0 ||
        overlapTokens >= targetTokens) {
      throw ArgumentError('Chunk token settings are invalid.');
    }
    final chunks = <DocumentChunk>[];
    for (final page in pages) {
      final paragraphs = page.text
          .replaceAll('\r\n', '\n')
          .split(_paragraphBreak)
          .map((part) => part.replaceAll(_spaces, ' ').trim())
          .where((part) => part.isNotEmpty)
          .toList(growable: false);
      final needsReview = page.usedOcr &&
          page.ocrConfidence != null &&
          page.ocrConfidence! <
              DocumentIngestionService.lowOcrConfidenceThreshold;
      final passages = _passages(paragraphs, targetTokens, overlapTokens);
      for (final (:content, :tokens) in passages) {
        chunks.add(
          DocumentChunk(
            id: _uuid.v4(),
            documentId: documentId,
            content: content,
            index: chunks.length,
            // Only paginated formats have real page numbers. Plain text is
            // cited by excerpt number so the model never claims "page 1".
            metadata: {
              'sourceType': DocumentChunk.sourceTypeDocument,
              if (paged) 'page': page.number else 'section': chunks.length + 1,
              'tokenCount': tokens,
              'citation': paged
                  ? 'Page ${page.number}'
                  : 'Section ${chunks.length + 1}',
              if (page.usedOcr) 'ocr': true,
              if (page.usedOcr && page.ocrConfidence != null)
                'ocrConfidence': page.ocrConfidence,
              if (needsReview) 'needsReview': true,
            },
          ),
        );
      }
    }
    return chunks;
  }
}

class DocumentIngestionService {
  /// OCR pages with native confidence strictly below this threshold are flagged
  /// as needing user review. Pages with `null` confidence are never silently
  /// flagged or assigned a fabricated score.
  static const double lowOcrConfidenceThreshold = 0.70;
  static const int currentChunkMetadataVersion = 2;

  final Uuid _uuid;
  final ContextBudgetManager _tokenizer;
  final PdfTextBackend _pdf;
  final ScannedPdfReader? _scannedReader;

  DocumentIngestionService({
    Uuid uuid = const Uuid(),
    ContextBudgetManager? tokenizer,
    PdfTextBackend pdfBackend = const PdfiumTextBackend(),
    ScannedPdfReader? scannedPdfReader,
  })  : _uuid = uuid,
        _tokenizer = tokenizer ?? ContextBudgetManager(),
        _pdf = pdfBackend,
        _scannedReader = scannedPdfReader ?? ScannedPdfReader();

  Future<List<_ExtractedPage>> _extractPages(
    File file,
    String extension,
  ) async {
    try {
      switch (extension) {
        case '.txt':
        case '.md':
        case '.csv':
          return [_ExtractedPage(1, _decodeText(await file.readAsBytes()))];
        case '.pdf':
          final pages = await _pdf.extractPages(await file.readAsBytes());
          return [
            for (var index = 0; index < pages.length; index++)
              _ExtractedPage(index + 1, pages[index]),
          ];
        default:
          throw DocumentParseError('Unsupported file type: $extension');
      }
    } on DocumentParseError {
      rethrow;
    } catch (error) {
      throw DocumentParseError('Could not extract document text.', error);
    }
  }

  /// Decodes UTF-8 (with or without a BOM) and falls back to Latin-1 so legacy
  /// Windows exports do not fail with an opaque extraction error.
  String _decodeText(List<int> bytes) {
    var start = 0;
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      start = 3;
    }
    final body = start == 0 ? bytes : bytes.sublist(start);
    try {
      return utf8.decode(body);
    } on FormatException {
      return latin1.decode(body);
    }
  }

  /// Below this many characters, cutting the text takes no noticeable time.
  static const int _backgroundLength = 40000;

  Future<List<DocumentChunk>> _chunk(
    String documentId,
    String extension,
    List<_ExtractedPage> pages,
  ) async {
    final chunker = _DocumentChunker(_uuid, _tokenizer);
    final length = pages.fold<int>(0, (sum, page) => sum + page.text.length);
    return length < _backgroundLength
        ? chunker.chunk(documentId, extension, pages)
        : await Isolate.run(() => chunker.chunk(documentId, extension, pages));
  }

  /// [onOcrProgress] reports (pagesDone, pagesTotal) when a scanned PDF has to
  /// be read with OCR, which is much slower than reading selectable text.
  Future<Map<String, dynamic>> ingestFile(
    File file, {
    String? documentIdOverride,
    void Function(int done, int total)? onOcrProgress,
    bool Function()? isCancelled,
  }) async {
    if (isCancelled?.call() == true) {
      throw const IndexingCancelledError();
    }
    if (!await file.exists()) {
      throw const DocumentParseError('The selected document no longer exists.');
    }
    final extension = p.extension(file.path).toLowerCase();
    final filename = p.basename(file.path);
    var pages = await _extractPages(file, extension);
    var usedOcr = false;
    if (pages.every((page) => page.text.trim().isEmpty)) {
      final reader = _scannedReader;
      if (extension != '.pdf' || reader == null || !reader.isSupported) {
        throw DocumentParseError(
          extension == '.pdf'
              ? 'No selectable text was found. Reading scanned PDFs with OCR '
                  'is available on Android only.'
              : 'No selectable text was found in this document.',
        );
      }
      // A scanned PDF has no text layer, so each page is read as an image.
      try {
        final ocrPages = await reader.readPagesWithConfidence(
          file.path,
          onProgress: onOcrProgress,
          isCancelled: isCancelled,
        );
        pages = [
          for (final ocrPage in ocrPages)
            _ExtractedPage(
              ocrPage.pageNumber,
              ocrPage.text,
              usedOcr: true,
              ocrConfidence: ocrPage.confidence,
            ),
        ];
        usedOcr = true;
      } on IndexingCancelledError {
        rethrow;
      } on OcrError catch (error) {
        throw DocumentParseError(
          'This looks like a scanned PDF and reading it failed: '
          '${error.message}',
          error,
        );
      }
      if (pages.every((page) => page.text.trim().isEmpty)) {
        throw const DocumentParseError(
          'No text could be read from this scanned PDF, even with OCR. '
          'The scan may be too faint or in an unsupported script.',
        );
      }
    } else if (extension == '.pdf') {
      // Some pages have text and some are scans: read only the scans.
      final blank = [
        for (var index = 0; index < pages.length; index++)
          if (pages[index].text.trim().isEmpty) index,
      ];
      final reader = _scannedReader;
      if (blank.isNotEmpty && reader != null && reader.isSupported) {
        try {
          final ocrPages = await reader.readPagesWithConfidence(
            file.path,
            only: blank,
            onProgress: onOcrProgress,
            isCancelled: isCancelled,
          );
          for (var index = 0; index < ocrPages.length; index++) {
            final ocrPage = ocrPages[index];
            if (ocrPage.text.isEmpty) continue;
            pages[blank[index]] = _ExtractedPage(
              blank[index] + 1,
              ocrPage.text,
              usedOcr: true,
              ocrConfidence: ocrPage.confidence,
            );
            usedOcr = true;
          }
        } on IndexingCancelledError {
          rethrow;
        } catch (error) {
          // Also when ML Kit is refused: the typed pages are still worth having.
          debugPrint('Reading the scanned pages failed: $error');
        }
      }
    }

    if (isCancelled?.call() == true) {
      throw const IndexingCancelledError();
    }

    final documentId = documentIdOverride ?? _uuid.v4();
    final chunks = await _chunk(documentId, extension, pages);

    final ocrPageConfidences = <String, double>{
      for (final page in pages)
        if (page.usedOcr && page.ocrConfidence != null)
          '${page.number}': page.ocrConfidence!,
    };
    final ocrNeedsReviewPages = <int>[
      for (final page in pages)
        if (page.usedOcr &&
            page.ocrConfidence != null &&
            page.ocrConfidence! < lowOcrConfidenceThreshold)
          page.number,
    ];
    final ocrPages = <int>[
      for (final page in pages)
        if (page.usedOcr) page.number,
    ];
    // Scans that were not read (OCR refused or failed) and truly empty pages.
    final pagesWithoutText = <int>[
      if (extension == '.pdf')
        for (final page in pages)
          if (page.text.trim().isEmpty) page.number,
    ];

    final document = IngestedDocument(
      id: documentId,
      title: p.basenameWithoutExtension(filename),
      filename: filename,
      totalChunks: chunks.length,
      sizeBytes: await file.length(),
      ingestedAt: DateTime.now(),
      metadata: {
        'sourceType': DocumentChunk.sourceTypeDocument,
        'format': extension.replaceFirst('.', ''),
        'pageCount': pages.length,
        'sourcePath': file.path,
        if (usedOcr) 'ocr': true,
        if (ocrPages.isNotEmpty) 'ocrPages': ocrPages,
        if (ocrPageConfidences.isNotEmpty)
          'ocrPageConfidences': ocrPageConfidences,
        if (ocrNeedsReviewPages.isNotEmpty)
          'ocrNeedsReviewPages': ocrNeedsReviewPages,
        if (pagesWithoutText.isNotEmpty) 'pagesWithoutText': pagesWithoutText,
        'schemaVersion': 2,
        'chunkMetadataVersion': currentChunkMetadataVersion,
      },
    );
    return {'document': document, 'chunks': chunks};
  }
}
