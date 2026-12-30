import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/services/bm25_scorer.dart';
import 'package:pocketllm_lite/services/chunk_index.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

/// The formula as it was before the counts were shared, one document at a time.
double _referenceScore(
  List<String> query,
  List<String> document,
  List<List<String>> corpus,
) {
  final average =
      corpus.fold<int>(0, (sum, d) => sum + d.length) / max(1, corpus.length);
  var score = 0.0;
  for (final term in query.toSet()) {
    final frequency = document.where((word) => word == term).length;
    if (frequency == 0) continue;
    final containing = corpus.where((d) => d.contains(term)).length;
    final idf =
        log(1 + ((corpus.length - containing + 0.5) / (containing + 0.5)));
    score += idf *
        (frequency * 2.2) /
        (frequency + 1.2 * (0.25 + 0.75 * document.length / max(1, average)));
  }
  return 1 - exp(-score);
}

DocumentChunk _chunk(String id, String text, {String document = 'doc'}) =>
    DocumentChunk(id: id, documentId: document, content: text, index: 0);

IngestedDocument _document(String id) => IngestedDocument(
      id: id,
      title: id,
      filename: '$id.txt',
      totalChunks: 1,
      sizeBytes: 1,
      ingestedAt: DateTime(2026),
    );

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('chunk_index_');
    Hive.init(directory.path);
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('scores every document as the one-by-one formula does', () {
    final random = Random(7);
    final corpus = [
      for (var i = 0; i < 40; i++)
        [for (var w = 0; w < 5 + i % 9; w++) 'w${random.nextInt(25)}'],
    ];
    const query = ['w1', 'w7', 'w7', 'w12', 'missing'];
    final terms = query.toSet().toList();
    final scores = Bm25Scorer.scoreAll(
      termCount: terms.length,
      documentLengths: [for (final document in corpus) document.length],
      frequency: (term, at) =>
          corpus[at].where((word) => word == terms[term]).length,
    );
    for (var i = 0; i < corpus.length; i++) {
      expect(
          scores[i], closeTo(_referenceScore(query, corpus[i], corpus), 1e-9));
    }
  });

  test('finds text that something else wrote, changed or deleted', () async {
    final store = VectorStoreService();
    await store.storeDocument(
      _document('doc'),
      [_chunk('a', 'green apples'), _chunk('b', 'yellow bananas')],
      null,
    );
    Future<List<String>> find(String text) async => [
          for (final hit in await store.searchKeyword(queryText: text))
            hit.chunk.id,
        ];
    expect(await find('apples'), ['a']);

    final chunks = Hive.box<Map>('rag_chunks');
    await chunks.put('a', _chunk('a', 'red cherries').toJson());
    expect(await find('apples'), isEmpty);
    expect(await find('cherries'), ['a']);
    await chunks.delete('b');
    expect(await find('bananas'), isEmpty);
  });

  test('reads many chunks in the background with the same result', () async {
    final store = VectorStoreService();
    await store.storeDocument(
      _document('doc'),
      [for (var i = 0; i < 200; i++) _chunk('c$i', 'common word$i text')],
      null,
    );
    final hits = await store.searchKeyword(queryText: 'word137');
    expect(hits.first.chunk.id, 'c137');
  });

  test('packs vectors of earlier versions once and keeps their values',
      () async {
    final embeddings = await Hive.openBox<Map>('rag_embeddings');
    await (await Hive.openBox<Map>('rag_chunks'))
        .put('a', _chunk('a', 'text').toJson());
    await embeddings.put('a', {
      'vector': [0.5, -0.25, 1.0],
      'embeddingModelId': 'model',
      'schemaVersion': 2,
    });
    final store = VectorStoreService();
    await store.init();
    expect(embeddings.get('a')!.containsKey('vector'), isFalse);
    expect(embeddings.get('a')!['embeddingModelId'], 'model');
    expect(unpackVector(embeddings.get('a')), [0.5, -0.25, 1.0]);

    final archive = await store.exportArchive();
    expect(((archive['embeddings'] as Map)['a'] as Map)['vector'],
        [0.5, -0.25, 1.0]);
    final hits = await store.searchWithScores([0.5, -0.25, 1.0]);
    expect(hits.single.similarity, closeTo(1, 1e-6));

    // Also after a restart, when Hive reads the bytes from the file.
    await Hive.close();
    Hive.init(directory.path);
    expect(
      (await VectorStoreService().searchWithScores([0.5, -0.25, 1.0]))
          .single
          .similarity,
      closeTo(1, 1e-6),
    );
  });
}
