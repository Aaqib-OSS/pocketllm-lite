import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/services/context_fit.dart';
import 'package:pocketllm_lite/services/token_counter.dart';

void main() {
  int cost(String s) => s.length;

  /// Reference old minimum-drop algorithm for comparison in stability tests.
  ContextFitResult<T> legacyMinDrop<T>(
    List<T> turns, {
    required int budget,
    required int Function(T turn) cost,
  }) {
    if (turns.isEmpty) return ContextFitResult<T>(const [], 0);
    final kept = <T>[turns.last];
    var used = cost(turns.last);
    for (var i = turns.length - 2; i >= 0; i--) {
      final next = cost(turns[i]);
      if (used + next > budget) break;
      used += next;
      kept.add(turns[i]);
    }
    final ordered = kept.reversed.toList(growable: false);
    return ContextFitResult<T>(ordered, turns.length - ordered.length);
  }

  test('everything is kept when it fits', () {
    final r = fitToContext(['aa', 'bb', 'cc'], budget: 100, cost: cost);
    expect(r.kept, ['aa', 'bb', 'cc']);
    expect(r.trimmed, isFalse);
    expect(r.droppedCount, 0);
  });

  test('the oldest turns are dropped first, order is preserved', () {
    final r =
        fitToContext(['aaaa', 'bbbb', 'cccc', 'dd'], budget: 9, cost: cost);
    expect(r.kept, ['cccc', 'dd']);
    expect(r.droppedCount, 2);
  });

  test('the newest turn is kept even if it alone is over budget', () {
    final r = fitToContext(['a', 'b', 'x' * 500], budget: 10, cost: cost);
    expect(r.kept, ['x' * 500]);
    expect(r.droppedCount, 2);
  });

  test('stops at the first turn that does not fit, never skips over it', () {
    // A small old turn must not be kept while a big newer one is dropped,
    // or the conversation would have a hole in the middle.
    final r = fitToContext(['s', 'BIGBIGBIG', 'ok'], budget: 5, cost: cost);
    expect(r.kept, ['ok']);
    expect(r.droppedCount, 2);
  });

  test('empty input is fine', () {
    final r = fitToContext(<String>[], budget: 10, cost: cost);
    expect(r.kept, isEmpty);
    expect(r.droppedCount, 0);
  });

  test('estimate delegates to the shared TokenCounter heuristic', () {
    expect(estimateTokens('x' * 300), TokenCounter.estimateText('x' * 300));
    expect(estimateTokens(''), 0);
  });

  test('never exceeds budget unless newest turn alone is over budget', () {
    final turns = List.generate(40, (i) => 't' * (30 + (i * 17) % 90));
    for (final budget in [200, 500, 1024, 2048]) {
      final r = fitToContext(turns, budget: budget, cost: cost);
      final total = r.kept.fold<int>(0, (sum, t) => sum + cost(t));
      if (cost(turns.last) <= budget) {
        expect(total, lessThanOrEqualTo(budget));
      } else {
        expect(r.kept, [turns.last]);
      }
      // Kept history is always a contiguous suffix of input.
      expect(r.kept, turns.sublist(r.droppedCount));
    }
  });

  test('60 appended turns over a full window moves cut <= 1/4 as often', () {
    const budget = 1600;
    final history = <String>[];
    String? prevChunkedFirst;
    String? prevLegacyFirst;
    var chunkedChanges = 0;
    var legacyChanges = 0;

    for (var turn = 0; turn < 60; turn++) {
      // Realistic varied turn lengths (~45..85 tokens).
      final len = 45 + (turn * 13) % 41;
      history.add('T${turn.toString().padLeft(2, '0')}_${'a' * (len - 4)}');

      final chunked = fitToContext(history, budget: budget, cost: cost);
      final legacy = legacyMinDrop(history, budget: budget, cost: cost);

      // Every step satisfies budget and suffix invariants.
      expect(
        chunked.kept.fold<int>(0, (s, t) => s + cost(t)),
        lessThanOrEqualTo(budget),
      );
      expect(chunked.kept, history.sublist(chunked.droppedCount));

      final chunkedFirst = chunked.kept.first;
      final legacyFirst = legacy.kept.first;
      if (prevChunkedFirst != null && chunkedFirst != prevChunkedFirst) {
        chunkedChanges++;
      }
      if (prevLegacyFirst != null && legacyFirst != prevLegacyFirst) {
        legacyChanges++;
      }
      prevChunkedFirst = chunkedFirst;
      prevLegacyFirst = legacyFirst;
    }

    expect(legacyChanges, greaterThanOrEqualTo(25));
    expect(chunkedChanges, lessThanOrEqualTo(legacyChanges ~/ 4));
  });

  test('pinned leading rolling summary stays first when trimming', () {
    const summary = 'Rolling conversation summary:\nUser builds Blorple.';
    final turns = <String>[
      summary,
      for (var i = 0; i < 12; i++) 'Turn $i ${'word ' * 12}',
    ];

    final r = fitToContext<String>(
      turns,
      budget: 300,
      cost: cost,
      isPinnedLeadingSummary: (t) =>
          t.startsWith(TokenCounter.rollingSummaryPrefix),
    );

    expect(r.trimmed, isTrue);
    expect(r.kept.first, summary);
    final total = r.kept.fold<int>(0, (s, t) => s + cost(t));
    expect(total, lessThanOrEqualTo(300));
    // Conversation turns after the summary form a contiguous suffix.
    final chatTurns = turns.sublist(1);
    expect(r.kept.sublist(1), chatTurns.sublist(r.droppedCount));
  });

  test(
      'chunk rounding stops before dropping a huge message past excess + chunk',
      () {
    // Costs [100, 900, 50] with budget 1000: excess is 50, chunk is 250.
    // Dropping the 100-token message covers the excess; dropping the 900-token
    // assistant reply next would total 1000 > excess + chunk (300).
    final turns = ['a' * 100, 'b' * 900, 'c' * 50];
    final r = fitToContext(turns, budget: 1000, cost: cost);

    expect(r.droppedCount, 1);
    expect(r.kept, [turns[1], turns[2]]);
    expect(
      r.kept.fold<int>(0, (sum, t) => sum + cost(t)),
      lessThanOrEqualTo(1000),
    );
  });
}
