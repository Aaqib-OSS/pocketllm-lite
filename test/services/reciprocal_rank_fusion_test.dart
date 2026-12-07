import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/services/reciprocal_rank_fusion.dart';

void main() {
  test('fuses two ranked lists by 1 / (k + rank) with k = 60', () {
    final scores = reciprocalRankFusion(const [
      ['a', 'b', 'c'],
      ['b', 'd', 'a'],
    ]);

    expect(scores['a'], closeTo(1 / 61 + 1 / 63, 1e-12));
    expect(scores['b'], closeTo(1 / 62 + 1 / 61, 1e-12));
    expect(scores['c'], closeTo(1 / 63, 1e-12));
    expect(scores['d'], closeTo(1 / 62, 1e-12));
    expect(scores['b']!, greaterThan(scores['a']!));
    expect(scores['a']!, greaterThan(scores['d']!));
  });

  test('supports three ranked lists for future reranker composition', () {
    final scores = reciprocalRankFusion(const [
      ['doc-1', 'doc-2'],
      ['doc-2', 'doc-3'],
      ['doc-2', 'doc-1'],
    ]);

    expect(scores['doc-2'], closeTo(1 / 62 + 1 / 61 + 1 / 61, 1e-12));
    expect(scores['doc-1'], closeTo(1 / 61 + 1 / 62, 1e-12));
    expect(scores['doc-3'], closeTo(1 / 62, 1e-12));
  });

  test('ignores duplicate ids within a single list and skips empty lists', () {
    final scores = reciprocalRankFusion(const [
      ['dup', 'dup', 'other'],
      [],
    ]);

    expect(scores['dup'], closeTo(1 / 61, 1e-12));
    expect(scores['other'], closeTo(1 / 63, 1e-12));
  });

  test('rejects non-positive smoothing constants', () {
    expect(
      () => reciprocalRankFusion(const [
        ['a']
      ], k: 0),
      throwsArgumentError,
    );
    expect(
      () => reciprocalRankFusion(const [
        ['a']
      ], k: -10),
      throwsArgumentError,
    );
  });
}
