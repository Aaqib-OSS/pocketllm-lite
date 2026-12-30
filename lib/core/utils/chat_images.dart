import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:path/path.dart' as p;

/// The pictures of saved chats, one file each.
///
/// A message holds `blorple-file:` and the picture's SHA-256 instead of the
/// picture. Pictures of temporary chats are never written here: they stay
/// base64 text in memory, and every method takes both forms.
class ChatImages {
  const ChatImages._();

  static const String scheme = 'blorple-file:';

  /// Unused pictures newer than this are kept: their message may not be saved
  /// yet.
  static const Duration _sweepAge = Duration(minutes: 10);
  static const int _maxCachedBytes = 24 * 1024 * 1024;

  static Directory? _directory;
  static final Map<String, Uint8List> _cache = {};
  static int _cachedBytes = 0;

  /// Pictures stay inside the messages until this is set.
  static set directory(Directory? value) {
    _directory = value;
    _cache.clear();
    _cachedBytes = 0;
  }

  static bool isStored(String image) => image.startsWith(scheme);

  static String refFor(String sha) => '$scheme$sha';

  static File? _fileOf(String ref) {
    final directory = _directory;
    final sha = ref.substring(scheme.length);
    // A reference from a backup must never name another file.
    if (directory == null || !_sha.hasMatch(sha)) return null;
    return File(p.join(directory.path, sha));
  }

  static final RegExp _sha = RegExp(r'^[0-9a-f]{64}$');

  /// Writes [image] to a file and returns its reference. Returns [image] as it
  /// is when it cannot be written, so a picture is never lost.
  static String store(String image) {
    final directory = _directory;
    if (directory == null || isStored(image)) return image;
    try {
      final bytes = _decode(image);
      if (bytes.isEmpty) return image;
      final ref = refFor(sha256.convert(bytes).toString());
      final file = _fileOf(ref)!;
      if (!file.existsSync() || file.lengthSync() != bytes.length) {
        directory.createSync(recursive: true);
        // Renamed when complete: a crash leaves no half picture behind.
        File('${file.path}.part')
          ..writeAsBytesSync(bytes, flush: true)
          ..renameSync(file.path);
      } else {
        // Used again: young enough for [sweep] to leave it.
        file.setLastModifiedSync(DateTime.now());
      }
      return ref;
    } on FormatException {
      return image;
    } on FileSystemException catch (error) {
      debugPrint('A picture stays inside its chat: ${error.message}');
      return image;
    }
  }

  static List<String> storeAll(List<String> images) =>
      [for (final image in images) store(image)];

  static Uint8List _decode(String image) => base64Decode(
        image.startsWith('data:')
            ? image.substring(image.indexOf(',') + 1)
            : image,
      );

  /// The picture itself, or null when it is gone or unreadable.
  static Uint8List? bytes(String image) {
    final cached = _cache.remove(image);
    if (cached != null) return _cache[image] = cached;
    try {
      final read =
          isStored(image) ? _fileOf(image)?.readAsBytesSync() : _decode(image);
      if (read == null) return null;
      _cachedBytes += read.length;
      _cache[image] = read;
      while (_cachedBytes > _maxCachedBytes && _cache.length > 1) {
        _cachedBytes -= _cache.remove(_cache.keys.first)!.length;
      }
      return read;
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  /// Reads the pictures without holding up the screen. An unreadable one is
  /// empty.
  static Future<Uint8List> read(String ref) async {
    try {
      return await _fileOf(ref)?.readAsBytes() ?? Uint8List(0);
    } on FileSystemException {
      return Uint8List(0);
    }
  }

  /// [images] as base64 text, for a model, a backup file or an export.
  /// Pictures that are gone are left out.
  static List<String> embed(List<String> images) => [
        for (final image in images)
          if (!isStored(image))
            image
          else if (bytes(image) case final read?)
            base64Encode(read),
      ];

  /// Whether the picture of [ref] is on this phone.
  static bool exists(String ref) => _fileOf(ref)?.existsSync() ?? false;

  /// Deletes the files that none of [used] names.
  static Future<void> sweep(
    Set<String> used, {
    @visibleForTesting Duration age = _sweepAge,
  }) async {
    final directory = _directory;
    if (directory == null || !await directory.exists()) return;
    final before = DateTime.now().subtract(age);
    await for (final file in directory.list()) {
      if (file is! File) continue;
      final ref = refFor(p.basename(file.path));
      if (used.contains(ref)) continue;
      try {
        if ((await file.lastModified()).isAfter(before)) continue;
        await file.delete();
        final cached = _cache.remove(ref);
        if (cached != null) _cachedBytes -= cached.length;
      } on FileSystemException {
        // Still being read; the next sweep takes it.
      }
    }
  }
}
