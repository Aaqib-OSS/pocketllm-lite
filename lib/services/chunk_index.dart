import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:hive_ce/hive.dart';

import '../features/rag/domain/document.dart';
import 'bm25_scorer.dart';

/// Stored form of an embedding: 32-bit floats, half the size of the list of
/// doubles that earlier versions wrote under `vector`.
const String packedVectorKey = 'vector32';

Map<String, dynamic> packEmbedding(Map<dynamic, dynamic> record) {
  final packed = Map<String, dynamic>.from(record);
  final vector = packed.remove('vector');
  if (vector is List) {
    packed[packedVectorKey] = Uint8List.sublistView(
      Float32List.fromList(
        [for (final value in vector) (value as num).toDouble()],
      ),
    );
  }
  return packed;
}

/// The vector of a stored [record], or null when it has none.
Float32List? unpackVector(Map<dynamic, dynamic>? record) {
  final packed = record?[packedVectorKey];
  if (packed is Uint8List) {
    // A view needs an aligned start; Hive hands out unaligned slices.
    return packed.offsetInBytes % Float32List.bytesPerElement == 0
        ? Float32List.sublistView(packed)
        : Float32List.sublistView(Uint8List.fromList(packed));
  }
  final legacy = record?['vector'];
  if (legacy is! List) return null;
  return Float32List.fromList(
    [for (final value in legacy.whereType<num>()) value.toDouble()],
  );
}

/// Cosine similarity of two vectors whose lengths are known already.
double cosineOf(Float32List a, double normA, Float32List b, double normB) {
  if (a.length != b.length || normA == 0 || normB == 0) return 0;
  var dot = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
  }
  return dot / (normA * normB);
}

double normOf(Float32List vector) {
  var sum = 0.0;
  for (var i = 0; i < vector.length; i++) {
    sum += vector[i] * vector[i];
  }
  return sqrt(sum);
}

/// One stored chunk, ready to search.
class IndexedChunk {
  IndexedChunk._(this._raw, this.chunk);

  final Map<dynamic, dynamic> _raw;
  final DocumentChunk chunk;

  Map<dynamic, dynamic>? _rawEmbedding;
  Float32List? vector;
  double norm = 0;

  /// The model recorded with the vector, if any.
  String? embeddingModelId;

  /// The different words of the chunk as sorted ids, how often each one occurs
  /// and how many words there are in all. Filled by [ChunkIndex.readWords].
  Uint32List? _words;
  Uint16List _counts = Uint16List(0);
  int wordCount = 0;

  int occurrencesOf(int wordId) {
    final words = _words;
    if (words == null) return 0;
    var low = 0;
    var high = words.length - 1;
    while (low <= high) {
      final middle = (low + high) >> 1;
      final found = words[middle];
      if (found == wordId) return _counts[middle];
      if (found < wordId) {
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return 0;
  }

  /// Share of different words that both chunks have.
  double wordOverlap(IndexedChunk other) {
    final a = _words ?? Uint32List(0);
    final b = other._words ?? Uint32List(0);
    var i = 0;
    var j = 0;
    var shared = 0;
    while (i < a.length && j < b.length) {
      if (a[i] == b[j]) {
        shared++;
        i++;
        j++;
      } else if (a[i] < b[j]) {
        i++;
      } else {
        j++;
      }
    }
    final all = a.length + b.length - shared;
    return all == 0 ? 0 : shared / all;
  }

  void _setEmbedding(Map<dynamic, dynamic>? raw) {
    if (identical(raw, _rawEmbedding)) return;
    _rawEmbedding = raw;
    final next = unpackVector(raw);
    vector = next == null || next.isEmpty ? null : next;
    norm = vector == null ? 0 : normOf(vector!);
    final model = raw?['embeddingModelId'];
    embeddingModelId = model is String && model.isNotEmpty ? model : null;
  }
}

/// Keeps the stored chunks unpacked in memory between questions.
///
/// Hive returns the same object until a record is written again, so comparing
/// identities finds every change, whoever made it.
class ChunkIndex {
  ChunkIndex(this._chunks, this._embeddings);

  /// Below this, starting an isolate costs more than reading the words here.
  static const int _isolateThreshold = 48;

  final Box<Map> _chunks;
  final Box<Map> _embeddings;
  Map<dynamic, IndexedChunk> _entries = {};
  final Map<String, int> _wordIds = {};

  List<IndexedChunk> get all {
    final next = <dynamic, IndexedChunk>{};
    final embeddings = _embeddings.toMap();
    for (final MapEntry(:key, value: raw) in _chunks.toMap().entries) {
      final known = _entries[key];
      final entry = known != null && identical(known._raw, raw)
          ? known
          : IndexedChunk._(
              raw,
              DocumentChunk.fromJson(Map<String, dynamic>.from(raw)),
            );
      entry._setEmbedding(embeddings[key]);
      next[key] = entry;
    }
    _entries = next;
    if (next.isEmpty) _wordIds.clear();
    return next.values.toList(growable: false);
  }

  /// The id of [word], or null when no chunk contains it.
  int? wordId(String word) => _wordIds[word];

  /// Splits the text of [chunks] into words, once per chunk. Many at a time
  /// happen in the background, so the screen keeps moving.
  Future<void> readWords(Iterable<IndexedChunk> chunks) async {
    final missing = [
      for (final chunk in chunks)
        if (chunk._words == null) chunk,
    ];
    if (missing.isEmpty) return;
    final texts = [for (final entry in missing) _searchText(entry.chunk)];
    final counted = missing.length < _isolateThreshold
        ? _countWords(texts)
        : await _countWordsInBackground(texts);
    for (var i = 0; i < missing.length; i++) {
      final (words, counts, total) = counted[i];
      final ids = [
        for (final word in words)
          _wordIds.putIfAbsent(word, () => _wordIds.length),
      ];
      final order = List<int>.generate(ids.length, (index) => index)
        ..sort((a, b) => ids[a].compareTo(ids[b]));
      missing[i]
        .._counts = Uint16List.fromList([for (final at in order) counts[at]])
        ..wordCount = total
        .._words = Uint32List.fromList([for (final at in order) ids[at]]);
    }
  }

  static String _searchText(DocumentChunk chunk) {
    final headingPath = chunk.headingPath;
    if (headingPath == null || headingPath.isEmpty) return chunk.content;
    return '$headingPath\n${chunk.content}';
  }

  /// Static, so that only the text travels: a closure made in a method takes
  /// the index and its open box along, which cannot be sent.
  static Future<List<(List<String>, List<int>, int)>> _countWordsInBackground(
    List<String> texts,
  ) =>
      Isolate.run(() => _countWords(texts));

  static List<(List<String>, List<int>, int)> _countWords(List<String> texts) =>
      [
        for (final text in texts) _countIn(Bm25Scorer.tokenize(text)),
      ];

  static (List<String>, List<int>, int) _countIn(List<String> words) {
    final counts = <String, int>{};
    for (final word in words) {
      counts[word] = min(0xFFFF, (counts[word] ?? 0) + 1);
    }
    return (
      counts.keys.toList(growable: false),
      counts.values.toList(growable: false),
      words.length,
    );
  }
}
