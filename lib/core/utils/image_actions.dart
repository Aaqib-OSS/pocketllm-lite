import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Native-backed image save and clipboard copy helpers for sent chat images.
class ImageActions {
  ImageActions._();

  static const MethodChannel _channel = MethodChannel('pocketllm_lite/storage');

  /// Sniffs the image extension and MIME type from magic bytes (defaults to PNG).
  static ({String ext, String mimeType}) detectFormat(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return (ext: 'jpg', mimeType: 'image/jpeg');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return (ext: 'webp', mimeType: 'image/webp');
    }
    if (bytes.length >= 6 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46) {
      return (ext: 'gif', mimeType: 'image/gif');
    }
    return (ext: 'png', mimeType: 'image/png');
  }

  /// Saves [bytes] to the device photo gallery on Android (`Pictures/Blorple`)
  /// or to the app documents folder on desktop/other platforms.
  /// Returns a human-readable destination label on success.
  static Future<String> saveImage(Uint8List bytes) async {
    final fmt = detectFormat(bytes);
    final fileName =
        'blorple_${DateTime.now().millisecondsSinceEpoch}.${fmt.ext}';

    if (!kIsWeb && Platform.isAndroid) {
      try {
        final saved = await _channel.invokeMethod<String>('saveImage', {
          'bytes': bytes,
          'fileName': fileName,
          'mimeType': fmt.mimeType,
        });
        if (saved != null && saved.isNotEmpty) {
          return saved;
        }
      } on MissingPluginException {
        // Fall through to app-directory file write in tests or non-Android hosts.
      }
    }

    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}${Platform.pathSeparator}Blorple');
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final file = File('${folder.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// Copies [bytes] onto the Android system clipboard as a `content://` image
  /// URI via `FileProvider` so other apps can paste the image directly.
  static Future<bool> copyImage(Uint8List bytes) async {
    final fmt = detectFormat(bytes);
    final fileName =
        'blorple_copy_${DateTime.now().millisecondsSinceEpoch}.${fmt.ext}';

    if (!kIsWeb && Platform.isAndroid) {
      try {
        final ok = await _channel.invokeMethod<bool>('copyImage', {
          'bytes': bytes,
          'fileName': fileName,
          'mimeType': fmt.mimeType,
        });
        if (ok == true) return true;
      } on MissingPluginException {
        // Fall through to temp file copy in tests / desktop.
      }
    }

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await Clipboard.setData(ClipboardData(text: file.path));
    return true;
  }
}
