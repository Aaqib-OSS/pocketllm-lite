import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('pocketllm_rag_modes_');
    Hive.init(directory.path);
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('keyword documents are searchable without embedding vectors', () async {
    final store = VectorStoreService();
    final document = IngestedDocument(
      id: 'doc-keyword',
      title: 'Planets',
      filename: 'planets.txt',
      totalChunks: 2,
      sizeBytes: 100,
      ingestedAt: DateTime.utc(2026, 8, 26),
      metadata: const {'retrievalMode': 'keyword'},
    );
    const chunks = [
      DocumentChunk(
        id: 'earth',
        documentId: 'doc-keyword',
        content: 'Earth has one natural moon.',
        index: 0,
      ),
      DocumentChunk(
        id: 'mars',
        documentId: 'doc-keyword',
        content: 'Mars has two small moons.',
        index: 1,
      ),
    ];
    await store.storeDocument(document, chunks, null);

    final results = await store.searchKeyword(queryText: 'Earth moon');
    expect(results.first.chunk.id, 'earth');
    expect(results.first.keywordScore, greaterThan(0));
    expect(results.first.semanticScore, 0);
  });

  test('semantic results expose the measured cosine score', () async {
    final store = VectorStoreService();
    final document = IngestedDocument(
      id: 'doc-semantic',
      title: 'Vectors',
      filename: 'vectors.txt',
      totalChunks: 2,
      sizeBytes: 100,
      ingestedAt: DateTime.utc(2026, 8, 26),
      metadata: const {'retrievalMode': 'semantic'},
    );
    const chunks = [
      DocumentChunk(
        id: 'aligned',
        documentId: 'doc-semantic',
        content: 'Aligned vector',
        index: 0,
      ),
      DocumentChunk(
        id: 'orthogonal',
        documentId: 'doc-semantic',
        content: 'Orthogonal vector',
        index: 1,
      ),
    ];
    await store.storeDocument(document, chunks, const [
      [1, 0],
      [0, 1],
    ]);

    final results = await store.searchWithScores([1, 0]);
    expect(results.first.chunk.id, 'aligned');
    expect(results.first.semanticScore, closeTo(1, 0.0001));
  });

  group('relative relevance cutoffs', () {
    IngestedDocument makeDoc(String id, int totalChunks, String mode) =>
        IngestedDocument(
          id: id,
          title: id,
          filename: '$id.txt',
          totalChunks: totalChunks,
          sizeBytes: 100,
          ingestedAt: DateTime.utc(2026, 8, 26),
          metadata: {'retrievalMode': mode},
        );

    test('semantic keeps only strong hit when others fall below 0.6 * best',
        () async {
      final store = VectorStoreService();
      const chunks = [
        DocumentChunk(
          id: 'strong',
          documentId: 'doc-sem',
          content: 'Strong match',
          index: 0,
        ),
        DocumentChunk(
          id: 'weak-1',
          documentId: 'doc-sem',
          content: 'Weak match 1',
          index: 1,
        ),
        DocumentChunk(
          id: 'weak-2',
          documentId: 'doc-sem',
          content: 'Weak match 2',
          index: 2,
        ),
      ];
      // Cosines vs [1, 0]: 1.0, 0.30 (< 0.60), 0.20 (< 0.60).
      await store.storeDocument(makeDoc('doc-sem', 3, 'semantic'), chunks, [
        [1.0, 0.0],
        [0.3, 0.9539],
        [0.2, 0.9798],
      ]);

      final results = await store.searchWithScores([1, 0], topK: 5);
      expect(results.map((r) => r.chunk.id), ['strong']);
    });

    test(
        'semantic keeps several similarly strong hits and respects minimumSimilarity',
        () async {
      final store = VectorStoreService();
      const chunks = [
        DocumentChunk(
          id: 'hit-1',
          documentId: 'doc-sem-sim',
          content: 'First close hit',
          index: 0,
        ),
        DocumentChunk(
          id: 'hit-2',
          documentId: 'doc-sem-sim',
          content: 'Second close hit',
          index: 1,
        ),
        DocumentChunk(
          id: 'hit-3',
          documentId: 'doc-sem-sim',
          content: 'Third close hit',
          index: 2,
        ),
      ];
      // Cosines vs [1, 0]: 1.0, 0.80, 0.65 (all >= 0.60).
      await store.storeDocument(makeDoc('doc-sem-sim', 3, 'semantic'), chunks, [
        [1.0, 0.0],
        [0.8, 0.6],
        [0.65, 0.7599],
      ]);

      final allKept = await store.searchWithScores([1, 0], topK: 5);
      expect(allKept.map((r) => r.chunk.id), ['hit-1', 'hit-2', 'hit-3']);

      // Custom minimumSimilarity higher than 0.6 * best still filters.
      final strictFloor = await store.searchWithScores(
        [1, 0],
        topK: 5,
        minimumSimilarity: 0.75,
      );
      expect(strictFloor.map((r) => r.chunk.id), ['hit-1', 'hit-2']);
    });

    test('keyword drops weak tail below 0.35 * best and keeps similar hits',
        () async {
      final store = VectorStoreService();
      const chunks = [
        DocumentChunk(
          id: 'strong-kw',
          documentId: 'doc-kw',
          content: 'quantum error correction stabilizer surface code lattice',
          index: 0,
        ),
        DocumentChunk(
          id: 'weak-kw-1',
          documentId: 'doc-kw',
          content:
              'cooking recipe soup bread butter salt pepper onion garlic herbs code',
          index: 1,
        ),
        DocumentChunk(
          id: 'weak-kw-2',
          documentId: 'doc-kw',
          content:
              'travel guide airport train station hotel booking luggage code',
          index: 2,
        ),
      ];
      await store.storeDocument(makeDoc('doc-kw', 3, 'keyword'), chunks, null);

      final singleStrong = await store.searchKeyword(
        queryText: 'quantum error correction stabilizer surface code',
        topK: 5,
      );
      expect(singleStrong.map((r) => r.chunk.id), ['strong-kw']);

      // Several similar keyword hits all survive.
      final similarStore = VectorStoreService();
      await similarStore.deleteDocument('doc-kw');
      const similarChunks = [
        DocumentChunk(
          id: 'sim-1',
          documentId: 'doc-kw-sim',
          content: 'Berlin launch schedule for Tuesday morning.',
          index: 0,
        ),
        DocumentChunk(
          id: 'sim-2',
          documentId: 'doc-kw-sim',
          content: 'Berlin launch checklist for engineering.',
          index: 1,
        ),
        DocumentChunk(
          id: 'sim-3',
          documentId: 'doc-kw-sim',
          content: 'Berlin launch briefing notes.',
          index: 2,
        ),
      ];
      await similarStore.storeDocument(
        makeDoc('doc-kw-sim', 3, 'keyword'),
        similarChunks,
        null,
      );
      final keptAll = await similarStore.searchKeyword(
        queryText: 'Berlin launch',
        topK: 5,
      );
      expect(
          keptAll.map((r) => r.chunk.id).toSet(), {'sim-1', 'sim-2', 'sim-3'});
    });

    test(
        'hybrid keeps strong hit, keyword-only hit with weak semantic, and semantic-only paraphrase while dropping weak noise',
        () async {
      final store = VectorStoreService();
      const chunks = [
        DocumentChunk(
          id: 'strong-both',
          documentId: 'doc-hyb',
          content: 'quantum error correction stabilizer surface code',
          index: 0,
        ),
        DocumentChunk(
          id: 'keyword-only-weak-sem',
          documentId: 'doc-hyb',
          content: 'quantum error correction stabilizer protocol code',
          index: 1,
        ),
        DocumentChunk(
          id: 'semantic-paraphrase-no-kw',
          documentId: 'doc-hyb',
          content: 'Protecting qubits from decoherence using parity checks.',
          index: 2,
        ),
        DocumentChunk(
          id: 'weak-noise-1',
          documentId: 'doc-hyb',
          content:
              'weekend gardening tomatoes basil soil watering compost mulch '
              'sunlight carrots lettuce beans peas herbs patio pots trowel '
              'pruning shears greenhouse bench sprinkler hose fertilizer seeds '
              'seedlings radishes peppers cucumbers squash zucchini spinach '
              'kale arugula mint parsley thyme oregano rosemary sage code',
          index: 3,
        ),
        DocumentChunk(
          id: 'weak-noise-2',
          documentId: 'doc-hyb',
          content: 'sourdough starter hydration fermentation temperature notes',
          index: 4,
        ),
      ];
      await store.storeDocument(makeDoc('doc-hyb', 5, 'hybrid'), chunks, [
        [1.0, 0.0], // dense = 1.0 (best dense)
        [0.2, 0.9798], // dense = 0.20 (< 0.60), strong lexical
        [0.85, 0.5268], // dense = 0.85 (>= 0.60), lexical = 0
        [0.25, 0.9682], // dense = 0.25 (< 0.60), tiny lexical (< 0.35 * best)
        [0.3, 0.9539], // dense = 0.30 (< 0.60), lexical = 0
      ]);

      final results = await store.searchHybrid(
        queryText: 'quantum error correction stabilizer surface code',
        queryEmbedding: const [1.0, 0.0],
        topK: 5,
      );
      final ids = results.map((r) => r.chunk.id).toList();
      expect(ids, contains('strong-both'));
      expect(ids, contains('keyword-only-weak-sem'));
      expect(ids, contains('semantic-paraphrase-no-kw'));
      expect(ids, isNot(contains('weak-noise-1')));
      expect(ids, isNot(contains('weak-noise-2')));
    });

    test('hybrid keeps only strong hit when all other candidates are weak',
        () async {
      final store = VectorStoreService();
      const chunks = [
        DocumentChunk(
          id: 'strong',
          documentId: 'doc-hyb-one',
          content: 'quantum error correction stabilizer surface code',
          index: 0,
        ),
        DocumentChunk(
          id: 'weak-1',
          documentId: 'doc-hyb-one',
          content:
              'gardening tomatoes basil soil watering compost mulch sunlight '
              'carrots lettuce beans peas herbs patio pots trowel pruning '
              'shears greenhouse bench code',
          index: 1,
        ),
        DocumentChunk(
          id: 'weak-2',
          documentId: 'doc-hyb-one',
          content: 'unrelated pasta sauce dinner recipe notes',
          index: 2,
        ),
      ];
      await store.storeDocument(makeDoc('doc-hyb-one', 3, 'hybrid'), chunks, [
        [1.0, 0.0],
        [0.25, 0.9682],
        [0.3, 0.9539],
      ]);

      final results = await store.searchHybrid(
        queryText: 'quantum error correction stabilizer surface code',
        queryEmbedding: const [1.0, 0.0],
        topK: 5,
      );
      expect(results.map((r) => r.chunk.id), ['strong']);
    });

    test('empty store and empty queries return empty lists in all three modes',
        () async {
      final store = VectorStoreService();
      expect(await store.searchWithScores(const []), isEmpty);
      expect(await store.searchWithScores(const [1.0, 0.0]), isEmpty);
      expect(await store.searchKeyword(queryText: ''), isEmpty);
      expect(await store.searchKeyword(queryText: 'anything'), isEmpty);
      expect(
        await store.searchHybrid(
          queryText: '',
          queryEmbedding: const [1.0, 0.0],
        ),
        isEmpty,
      );
      expect(
        await store.searchHybrid(
          queryText: 'anything',
          queryEmbedding: const [],
        ),
        isEmpty,
      );
      expect(
        await store.searchHybrid(
          queryText: 'anything',
          queryEmbedding: const [1.0, 0.0],
        ),
        isEmpty,
      );
    });
  });
}
