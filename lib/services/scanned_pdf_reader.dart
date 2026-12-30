import 'dart:io';

import 'package:flutter/services.dart';

import 'embedding_service.dart';
import 'local_ocr_service.dart';

/// Renders PDF pages to images. Android implementation uses `PdfRenderer`.
abstract class PdfPageRenderPlatform {
  Future<int> pageCount(String pdfPath);

  /// Renders [page] (0-based) about [width] pixels wide and returns the path of
  /// an image file. The caller deletes the file.
  Future<String> renderPage(String pdfPath, int page, int width);

  /// Lets go of the document that was read last.
  Future<void> close();
}

class MethodChannelPdfPageRenderPlatform implements PdfPageRenderPlatform {
  static const _channel = MethodChannel('pocketllm_lite/pdf');

  @override
  Future<int> pageCount(String pdfPath) async =>
      (await _channel.invokeMethod<int>('pageCount', {'path': pdfPath})) ?? 0;

  @override
  Future<String> renderPage(String pdfPath, int page, int width) async {
    final path = await _channel.invokeMethod<String>('renderPage', {
      'path': pdfPath,
      'page': page,
      'width': width,
    });
    if (path == null || path.isEmpty) {
      throw const OcrError('The PDF page could not be rendered.');
    }
    return path;
  }

  @override
  Future<void> close() => _channel.invokeMethod<void>('close');
}

/// OCR output for a single scanned PDF page.
///
/// [confidence] is the 0.0..1.0 score returned by native OCR, or `null` when
/// the native recognizer did not provide one (never fabricated).
class ScannedPdfPage {
  final int pageNumber;
  final String text;
  final double? confidence;

  const ScannedPdfPage({
    required this.pageNumber,
    required this.text,
    this.confidence,
  });
}

/// Reads the text of a scanned PDF by rendering each page and running the
/// on-device OCR on it. Used for the pages of a PDF with no selectable text.
///
/// Everything stays on the phone. While one page is read, the next is rendered.
/// Each temporary image is deleted right after it is read.
class ScannedPdfReader {
  ScannedPdfReader({
    PdfPageRenderPlatform? renderer,
    OcrPlatform? ocr,
    bool Function()? isSupported,
    this.maxPages = 60,
    this.renderWidth = 1600,
  })  : _renderer = renderer ?? MethodChannelPdfPageRenderPlatform(),
        _ocr = ocr ?? MethodChannelOcrPlatform(),
        _isSupported = isSupported ?? (() => Platform.isAndroid);

  final PdfPageRenderPlatform _renderer;
  final OcrPlatform _ocr;
  final bool Function() _isSupported;

  /// Upper bound on pages read, so a huge scan cannot run for many minutes.
  final int maxPages;
  final int renderWidth;

  bool get isSupported => _isSupported();

  /// Returns the text and native OCR confidence (when available) for each page
  /// in order. A page with no recognizable text has an empty [ScannedPdfPage.text].
  ///
  /// With [only] (0-based page numbers), just those pages are read, and the
  /// results come back in that order.
  Future<List<ScannedPdfPage>> readPagesWithConfidence(
    String pdfPath, {
    List<int>? only,
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    if (!_isSupported()) {
      throw const OcrError(
        'Reading scanned PDFs is currently available on Android only.',
      );
    }
    try {
      if (isCancelled?.call() == true) {
        throw const IndexingCancelledError();
      }
      final total = await _renderer.pageCount(pdfPath);
      if (total <= 0) throw const OcrError('The PDF has no pages.');
      final pages = [
        for (final page in only ?? List.generate(total, (page) => page))
          if (page < total) page,
      ].take(maxPages).toList();
      final results = <ScannedPdfPage>[];
      Future<String>? next;
      try {
        for (var index = 0; index < pages.length; index++) {
          if (isCancelled?.call() == true) {
            throw const IndexingCancelledError();
          }
          final page = pages[index];
          final imagePath =
              await (next ?? _renderer.renderPage(pdfPath, page, renderWidth));
          next = null;
          if (index + 1 < pages.length) {
            next = _renderer.renderPage(pdfPath, pages[index + 1], renderWidth)
              ..ignore();
          }
          try {
            if (isCancelled?.call() == true) {
              throw const IndexingCancelledError();
            }
            final result = await _ocr.recognize(imagePath);
            final text = (result['text'] as String? ?? '').trim();
            final rawConfidence = result['confidence'];
            final double? confidence = rawConfidence is num &&
                    rawConfidence.isFinite &&
                    rawConfidence >= 0 &&
                    rawConfidence <= 1
                ? rawConfidence.toDouble()
                : null;
            results.add(
              ScannedPdfPage(
                pageNumber: page + 1,
                text: text,
                confidence: confidence,
              ),
            );
          } finally {
            await _deleteImage(imagePath);
          }
          onProgress?.call(results.length, pages.length);
        }
      } finally {
        // Stopped or failed: the page rendered ahead is not needed any more.
        if (next != null) {
          try {
            await _deleteImage(await next);
          } catch (_) {
            // It was never written.
          }
        }
        await _renderer.close();
      }
      return results;
    } on IndexingCancelledError {
      rethrow;
    } on PlatformException catch (error) {
      throw OcrError(error.message ?? 'Reading the scanned PDF failed.');
    }
  }

  static Future<void> _deleteImage(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  /// Returns the text of each page in order. A page with no recognizable text
  /// is an empty string. [onProgress] receives (pagesDone, pagesTotal).
  ///
  /// With [only] (0-based page numbers), just those pages are read, and the
  /// texts come back in that order.
  Future<List<String>> readPages(
    String pdfPath, {
    List<int>? only,
    void Function(int done, int total)? onProgress,
  }) async {
    final pages = await readPagesWithConfidence(
      pdfPath,
      only: only,
      onProgress: onProgress,
    );
    return pages.map((page) => page.text).toList(growable: false);
  }
}
