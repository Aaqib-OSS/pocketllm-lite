import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:pdfium_dart/pdfium_dart.dart';

import 'document_ingestion_service.dart';

/// Reads PDF text with PDFium, the engine Chrome uses.
class PdfiumTextBackend implements PdfTextBackend {
  const PdfiumTextBackend();

  /// Where `flutter test` puts the library on Linux: the package only looks
  /// next to the app there.
  @visibleForTesting
  static String? modulePath;

  static PDFium? _instance;

  static PDFium get _pdfium {
    final ready = _instance;
    if (ready != null) return ready;
    final pdfium = getPdfium(modulePath: modulePath)..FPDF_InitLibrary();
    return _instance = pdfium;
  }

  /// PDFium handles one call at a time, so documents wait for each other.
  static Future<void> _previous = Future.value();

  /// Runs in the background: a long PDF takes seconds.
  @override
  Future<List<String>> extractPages(List<int> bytes) {
    final path = modulePath;
    final pages = _previous.then(
      (_) => Isolate.run(() {
        modulePath = path;
        return _readPages(bytes);
      }),
    );
    _previous = pages.then<void>((_) {}, onError: (_) {});
    return pages;
  }

  static List<String> _readPages(List<int> bytes) {
    final pdfium = _pdfium;
    // PDFium reads from this buffer until the document is closed.
    final data = malloc<Uint8>(bytes.length);
    try {
      data.asTypedList(bytes.length).setAll(0, bytes);
      final document =
          pdfium.FPDF_LoadMemDocument64(data.cast(), bytes.length, nullptr);
      if (document == nullptr) {
        throw DocumentParseError(switch (pdfium.FPDF_GetLastError()) {
          FPDF_ERR_PASSWORD => 'This PDF is protected with a password.',
          FPDF_ERR_FORMAT => 'This file is not a readable PDF.',
          // On Windows the runtime clears the code before it can be read.
          0 when latin1.decode(bytes).contains('/Encrypt') =>
            'This PDF is protected with a password.',
          final code => 'This PDF could not be opened (PDFium error $code).',
        });
      }
      try {
        return List.generate(
          pdfium.FPDF_GetPageCount(document),
          (index) => _pageText(pdfium, document, index),
          growable: false,
        );
      } finally {
        pdfium.FPDF_CloseDocument(document);
      }
    } finally {
      malloc.free(data);
    }
  }

  /// The text of one page. A damaged page reads as empty, so the rest of the
  /// document is still usable and the page can go to OCR.
  static String _pageText(PDFium pdfium, FPDF_DOCUMENT document, int index) {
    final page = pdfium.FPDF_LoadPage(document, index);
    if (page == nullptr) return '';
    try {
      final text = pdfium.FPDFText_LoadPage(page);
      if (text == nullptr) return '';
      try {
        final count = pdfium.FPDFText_CountChars(text);
        if (count <= 0) return '';
        // UTF-16, plus the terminating zero that PDFium writes and counts.
        final buffer = malloc<Uint16>(count + 1);
        try {
          final written =
              pdfium.FPDFText_GetText(text, 0, count, buffer.cast());
          if (written <= 1) return '';
          return cleanPdfText(
            String.fromCharCodes(
              Uint16List.sublistView(buffer.asTypedList(written - 1)),
            ),
          );
        } finally {
          malloc.free(buffer);
        }
      } finally {
        pdfium.FPDFText_ClosePage(text);
      }
    } finally {
      pdfium.FPDF_ClosePage(page);
    }
  }
}

final RegExp _brokenWord = RegExp('[\u0002\uFFFE]\r?\n?');

/// PDFium marks a word that was hyphenated at a line end with U+0002 or
/// U+FFFE. Joins such words again and uses plain line breaks.
String cleanPdfText(String raw) => raw
    .replaceAll(_brokenWord, '')
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAll('\u0000', '');
