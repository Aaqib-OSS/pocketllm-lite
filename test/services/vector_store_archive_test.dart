import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:pocketllm_lite/features/rag/domain/document.dart';
import 'package:pocketllm_lite/services/vector_store_service.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('pocketllm-vector-');
    Hive.init(directory.path);
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('document metadata, chunks, and real vectors survive archive restore',
      () async {
    final store = VectorStoreService();
    final document = IngestedDocument(
      id: 'doc-1',
      title: 'Evidence',
      filename: 'Evidence.pdf',
      totalChunks: 1,
      sizeBytes: 42,
      ingestedAt: DateTime.utc(2026),
    );
    const chunk = DocumentChunk(
      id: 'chunk-1',
      documentId: 'doc-1',
      content: 'Verified evidence',
      index: 0,
      metadata: {'page': 4, 'filename': 'Evidence.pdf'},
    );
    await store.storeDocument(document, const [
      chunk
    ], const [
      [1.0, 0.0],
    ]);
    final archive = await store.exportArchive();
    await store.deleteDocument('doc-1');

    await store.restoreArchiveAtomically(archive);

    expect((await store.getAllDocuments()).single.filename, 'Evidence.pdf');
    final matches = await store.searchWithScores(const [1.0, 0.0]);
    expect(matches.single.chunk.metadata['page'], 4);
  });

  // Regression for #415: Hive returns nested maps as Map<dynamic, dynamic>,
  // but only once the box has been closed and read back from disk.
  test('documents with metadata still load after the app restarts', () async {
    await VectorStoreService().storeDocument(
      IngestedDocument(
        id: 'doc-1',
        title: 'Notes',
        filename: 'notes.txt',
        totalChunks: 1,
        sizeBytes: 42,
        ingestedAt: DateTime.utc(2026),
        metadata: const {'pageCount': 3},
      ),
      const [
        DocumentChunk(
          id: 'chunk-1',
          documentId: 'doc-1',
          content: 'lighthouse maintenance schedule',
          index: 0,
          metadata: {'page': 2},
        ),
      ],
      null,
    );
    await Hive.close();

    final store = VectorStoreService();
    final document = (await store.getAllDocuments()).single;
    expect(document.metadata['pageCount'], 3);
    final matches = await store.searchKeyword(queryText: 'lighthouse');
    expect(matches.single.chunk.metadata['page'], 2);
    await store.deleteDocument('doc-1');
    expect(await store.getAllDocuments(), isEmpty);
  });

  test('invalid archives are rejected before changing the index', () async {
    final store = VectorStoreService();
    await expectLater(
      store.restoreArchiveAtomically({
        'schemaVersion': 2,
        'documents': {
          'other-key': IngestedDocument(
            id: 'doc-1',
            title: 'Notes',
            filename: 'notes.txt',
            totalChunks: 0,
            sizeBytes: 1,
            ingestedAt: DateTime.utc(2026),
          ).toJson(),
        },
      }),
      throwsFormatException,
    );
    expect(await store.getAllDocuments(), isEmpty);
  });

  test('text left by an interrupted import does not block a restore', () async {
    final store = VectorStoreService();
    Map<String, dynamic> chunk(String id, String documentId) => DocumentChunk(
          id: id,
          documentId: documentId,
          content: 'harbour $id',
          index: 0,
        ).toJson();
    await store.restoreArchiveAtomically({
      'schemaVersion': 2,
      'documents': {
        'doc-1': IngestedDocument(
          id: 'doc-1',
          title: 'Notes',
          filename: 'notes.txt',
          totalChunks: 1,
          sizeBytes: 1,
          ingestedAt: DateTime.utc(2026),
          metadata: const {'retrievalMode': 'keyword'},
        ).toJson(),
      },
      'chunks': {
        'kept': chunk('kept', 'doc-1'),
        'leftover': chunk('leftover', 'never-saved'),
      },
      'embeddings': {
        'leftover': {
          'vector': [1.0],
        },
      },
    });
    final archive = await store.exportArchive();
    expect((archive['chunks'] as Map).keys, ['kept']);
    expect(archive['embeddings'], isEmpty);
  });

  test('hybrid retrieval fuses real cosine, BM25, and MMR diversity', () async {
    final store = VectorStoreService();
    final document = IngestedDocument(
      id: 'doc-hybrid',
      title: 'Hybrid evidence',
      filename: 'hybrid.pdf',
      totalChunks: 3,
      sizeBytes: 100,
      ingestedAt: DateTime.utc(2026),
    );
    const chunks = [
      DocumentChunk(
        id: 'dense-only',
        documentId: 'doc-hybrid',
        content: 'General travel background without the requested place.',
        index: 0,
      ),
      DocumentChunk(
        id: 'berlin-primary',
        documentId: 'doc-hybrid',
        content: 'The Berlin launch date is Tuesday.',
        index: 1,
      ),
      DocumentChunk(
        id: 'berlin-diverse',
        documentId: 'doc-hybrid',
        content: 'Berlin logistics require the blue access badge.',
        index: 2,
      ),
    ];
    await store.storeDocument(document, chunks, const [
      [1.0, 0.0],
      [0.9, 0.1],
      [0.0, 1.0],
    ]);

    final results = await store.searchHybrid(
      queryText: 'Berlin launch logistics',
      queryEmbedding: const [1.0, 0.0],
      topK: 2,
      denseWeight: 0.2,
      lambdaMmr: 0.6,
    );

    expect(results.first.chunk.id, 'berlin-primary');
    expect(
      results.map((result) => result.chunk.id),
      contains('berlin-diverse'),
    );
  });

  test(
    'hybrid retrieval uses RRF ranks and includes keyword-only chunks',
    () async {
      final store = VectorStoreService();
      final document = IngestedDocument(
        id: 'doc-rrf',
        title: 'RRF evidence',
        filename: 'rrf.txt',
        totalChunks: 4,
        sizeBytes: 100,
        ingestedAt: DateTime.utc(2026),
      );
      const chunks = [
        DocumentChunk(
          id: 'lexical-only',
          documentId: 'doc-rrf',
          content: 'Berlin launch logistics schedule and launch details.',
          index: 0,
        ),
        DocumentChunk(
          id: 'semantic-first',
          documentId: 'doc-rrf',
          content: 'Travel planning notes for the northern region.',
          index: 1,
        ),
        DocumentChunk(
          id: 'both-lists',
          documentId: 'doc-rrf',
          content: 'Berlin launch date and access details.',
          index: 2,
        ),
        DocumentChunk(
          id: 'unrelated',
          documentId: 'doc-rrf',
          content: 'A recipe for sourdough bread.',
          index: 3,
        ),
      ];
      await store.storeDocument(
        document,
        chunks,
        const [
          [0.0, 1.0],
          [1.0, 0.0],
          [0.9, 0.1],
          [0.0, 0.0],
        ],
      );

      final results = await store.searchHybrid(
        queryText: 'Berlin launch logistics',
        queryEmbedding: const [1.0, 0.0],
        topK: 4,
      );

      expect(
        results.map((result) => result.chunk.id),
        containsAll(['lexical-only', 'semantic-first', 'both-lists']),
      );
      expect(
        results.map((result) => result.chunk.id),
        isNot(contains('unrelated')),
      );
      expect(
        results.where((result) => result.chunk.id == 'both-lists'),
        hasLength(1),
      );
      expect(
        results
            .firstWhere((result) => result.chunk.id == 'both-lists')
            .fusedScore,
        greaterThan(
          results
              .firstWhere((result) => result.chunk.id == 'semantic-first')
              .fusedScore,
        ),
      );
    },
  );

  test(
    'RRF rank ties are deterministic and MMR keeps high-RRF candidates above weak noise',
    () async {
      final store = VectorStoreService();
      final document = IngestedDocument(
        id: 'doc-mmr-scale',
        title: 'MMR scale evidence',
        filename: 'mmr.txt',
        totalChunks: 3,
        sizeBytes: 100,
        ingestedAt: DateTime.utc(2026),
      );
      const chunks = [
        DocumentChunk(
          id: 'top-both',
          documentId: 'doc-mmr-scale',
          content: 'Berlin launch schedule and timing.',
          index: 0,
        ),
        DocumentChunk(
          id: 'second-both',
          documentId: 'doc-mmr-scale',
          content: 'Berlin launch team checklist.',
          index: 1,
        ),
        DocumentChunk(
          id: 'weak-semantic-only',
          documentId: 'doc-mmr-scale',
          content: 'Completely unrelated weekend gardening note.',
          index: 2,
        ),
      ];
      await store.storeDocument(
        document,
        chunks,
        const [
          [1.0, 0.0],
          [0.8, 0.6],
          [0.2, 0.98],
        ],
      );

      final first = await store.searchHybrid(
        queryText: 'Berlin launch',
        queryEmbedding: const [1.0, 0.0],
        topK: 2,
        lambdaMmr: 0.75,
      );
      final second = await store.searchHybrid(
        queryText: 'Berlin launch',
        queryEmbedding: const [1.0, 0.0],
        topK: 2,
        lambdaMmr: 0.75,
      );

      expect(
        first.map((r) => r.chunk.id).toList(),
        second.map((r) => r.chunk.id).toList(),
      );
      // Both share identical RRF scores (1/61 + 1/62), so tie-breaking orders
      // 'second-both' before 'top-both' alphabetically, and normalized MMR
      // keeps both ahead of 'weak-semantic-only'.
      expect(
        first.map((r) => r.chunk.id).toList(),
        ['second-both', 'top-both'],
      );
    },
  );

  test(
    'hybrid retrieval supports a lexical-only corpus with no embeddings',
    () async {
      final store = VectorStoreService();
      final document = IngestedDocument(
        id: 'doc-keyword',
        title: 'Keyword-only',
        filename: 'keyword.txt',
        totalChunks: 1,
        sizeBytes: 20,
        ingestedAt: DateTime.utc(2026),
        metadata: const {'retrievalMode': 'keyword'},
      );
      const chunk = DocumentChunk(
        id: 'keyword-chunk',
        documentId: 'doc-keyword',
        content: 'The Berlin office opens on Tuesday.',
        index: 0,
      );
      await store.storeDocument(document, const [chunk], null);

      final results = await store.searchHybrid(
        queryText: 'Berlin office',
        queryEmbedding: const [1.0, 0.0],
      );

      expect(results.map((result) => result.chunk.id), ['keyword-chunk']);
      expect(results.single.semanticScore, 0);
      expect(results.single.keywordScore, greaterThan(0));
    },
  );
}
