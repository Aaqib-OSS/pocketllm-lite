import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/avatar/inkfolk/inkfolk.dart';
import 'package:pocketllm_lite/core/avatar/pixel_orb_seed.dart';

void main() {
  final fixtureFile = File('test/core/avatar/inkfolk/reference.json');
  late Map<String, dynamic> fixture;

  setUpAll(() {
    expect(fixtureFile.existsSync(), isTrue,
        reason: 'Missing test/core/avatar/inkfolk/reference.json');
    fixture =
        jsonDecode(fixtureFile.readAsStringSync()) as Map<String, dynamic>;
  });

  setUp(InkfolkRenderer.clearCache);

  group('Inkfolk Node parity', () {
    test('matches all 26 full SVG references (rounded to 4 decimals)', () {
      final fullList = (fixture['full'] as List).cast<Map<String, dynamic>>();
      expect(fullList.length, 26);

      for (final item in fullList) {
        final style = InkfolkStyle.fromId(item['style'] as String);
        final seed = item['seed'] as String;
        final shape = InkfolkShape.fromId(item['shape'] as String);
        final expectedSvg =
            InkfolkRenderer.roundSvgDecimals(item['svg'] as String);

        final actualSvg = InkfolkRenderer.createAvatar(
          InkfolkSettings(
            style: style,
            seed: seed,
            shape: shape,
            size: 128,
          ),
        );

        expect(
          actualSvg,
          expectedSvg,
          reason:
              'SVG mismatch for style=${style.id} seed=$seed shape=${shape.id}',
        );
        expect(actualSvg.contains('<style>'), isFalse,
            reason: 'motion is always false; output must not contain <style>');
      }
    });

    test('matches all 600 FNV-1a rounded SVG hashes (300 folk + 300 ink)', () {
      final hashes = (fixture['hashes'] as List).cast<Map<String, dynamic>>();
      expect(hashes.length, 600);

      for (final item in hashes) {
        final style = InkfolkStyle.fromId(item['style'] as String);
        final seed = item['seed'] as String;
        final expectedHash = item['fnv1aOfRounded'] as int;

        final svg = InkfolkRenderer.createAvatar(
          InkfolkSettings(
            style: style,
            seed: seed,
            shape: InkfolkShape.circle,
            size: 128,
          ),
        );

        expect(
          inkfolkHashSeed(svg),
          expectedHash,
          reason: 'Hash mismatch for style=${style.id} seed=$seed',
        );
      }
    });
  });

  group('InkfolkRenderer determinism & cache', () {
    test('memoizes rendered SVG strings per key', () {
      expect(InkfolkRenderer.cacheLength, 0);
      final a = InkfolkRenderer.render(seed: 'skill-review', size: 48);
      final b = InkfolkRenderer.render(seed: 'skill-review', size: 48);
      expect(identical(a, b), isTrue);
      expect(InkfolkRenderer.cacheLength, 1);

      final c = InkfolkRenderer.render(
        seed: 'skill-review',
        size: 48,
        style: InkfolkStyle.ink,
      );
      expect(a, isNot(equals(c)));
      expect(InkfolkRenderer.cacheLength, 2);
    });

    test('normalizes blank or >128 char seeds safely and deterministically',
        () {
      final blank =
          InkfolkRenderer.normalizeSeed('   ', fallbackKey: 'fallback');
      expect(blank, 'fallback');

      final longSeed = 'x' * 200;
      final normalizedA = InkfolkRenderer.normalizeSeed(longSeed);
      final normalizedB = InkfolkRenderer.normalizeSeed(longSeed);
      expect(normalizedA, normalizedB);
      expect(normalizedA.length, lessThanOrEqualTo(128));
      expect(
        InkfolkRenderer.render(seed: longSeed),
        contains('<svg '),
      );
    });
  });

  group('SubagentRecord & license asset', () {
    test('SubagentRecord.mint and mintSwarm produce valid av1 seeds', () {
      final solo = SubagentRecord.mint(
        id: 'sub-research',
        name: 'Researcher',
        model: 'claude-sonnet-4-5',
      );
      expect(PixelOrbSeedGenerator.isValidSeed(solo.seed), isTrue);
      expect(
        SubagentRecord.mint(id: 'sub-research', name: 'Renamed').seed,
        solo.seed,
        reason: 'Deterministic seed must come from id, not display name',
      );

      final swarm = SubagentRecord.mintSwarm(
        parentRunId: 'run-1',
        specs: const [
          (id: 's1', name: 'Planner', model: 'm1', task: 'plan'),
          (id: 's2', name: 'Coder', model: 'm2', task: 'code'),
          (id: 's3', name: 'Tester', model: 'm3', task: 'test'),
        ],
      );
      expect(swarm.length, 3);
      expect(swarm.map((s) => s.seed).toSet().length, 3);
      for (final member in swarm) {
        expect(PixelOrbSeedGenerator.isValidSeed(member.seed), isTrue);
        expect(SubagentRecord.fromJson(member.toJson()).seed, member.seed);
      }
    });

    test('bundled MIT license exists with Inkfolk attribution', () {
      final licenseFile = File('third_party/inkfolk/LICENSE');
      expect(licenseFile.existsSync(), isTrue);
      final text = licenseFile.readAsStringSync();
      expect(text, contains('MIT License'));
      expect(text, contains('Inkfolk'));
    });
  });

  group('InkfolkAvatar & InkfolkRosterCluster widgets', () {
    testWidgets('InkfolkAvatar is static, bounded, and respects semantics',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: InkfolkAvatar(
                seed: 'skill-code-review',
                size: 48,
                semanticLabel: 'Code Review skill',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(SvgPicture),
          matching: find.byType(RepaintBoundary),
        ),
        findsWidgets,
      );
      expect(find.bySemanticsLabel('Code Review skill'), findsOneWidget);
      expect(tester.getSize(find.byType(InkfolkAvatar)), const Size(48, 48));
      handle.dispose();
    });

    testWidgets('InkfolkAvatar with ring preserves requested square size',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: InkfolkAvatar(
                seed: 'av1_00000000',
                size: 56,
                style: InkfolkStyle.ink,
                ringColor: Colors.black,
                ringWidth: 2,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.getSize(find.byType(InkfolkAvatar)), const Size(56, 56));
      expect(tester.takeException(), isNull);
    });

    testWidgets('InkfolkRosterCluster caps visible avatars and shows +N chip',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: InkfolkRosterCluster(
                seeds: ['sub-1', 'sub-2', 'sub-3', 'sub-4', 'sub-5', 'sub-6'],
                maxVisible: 3,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(InkfolkAvatar), findsNWidgets(3));
      expect(find.text('+3'), findsOneWidget);
    });
  });
}
