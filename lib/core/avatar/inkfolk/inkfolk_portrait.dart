import 'dart:math' as math;

import 'inkfolk_hash.dart';
import 'inkfolk_traits.dart';

const String _black = '#181622';
const String _cream = '#fffaf2';
const String _white = '#fff';

/// Formats a number like JavaScript (`122`, not `122.0`), rounding decimals to
/// 4 places and stripping trailing fractional zeros.
String inkfolkFormatNumber(num value) {
  if (value is int) return value.toString();
  final d = value.toDouble();
  if (d == 0) return '0';
  final fixed = d.toStringAsFixed(4);
  final dotIdx = fixed.indexOf('.');
  if (dotIdx == -1) return fixed == '-0' ? '0' : fixed;
  var end = fixed.length;
  while (end > dotIdx + 1 && fixed.codeUnitAt(end - 1) == 0x30) {
    end--;
  }
  if (end == dotIdx + 1) end = dotIdx;
  final result = fixed.substring(0, end);
  return result == '-0' ? '0' : result;
}

String _p(String d, [String c = 'none', num s = 0, String ink = _black]) =>
    '<path d="$d" fill="$c" stroke="$ink" stroke-width="${inkfolkFormatNumber(s)}"/>';

String _rect(
  num x,
  num y,
  num w,
  num h,
  String c, [
  num r = 0,
  num s = 0,
  String ink = _black,
]) =>
    '<rect x="${inkfolkFormatNumber(x)}" y="${inkfolkFormatNumber(y)}" '
    'width="${inkfolkFormatNumber(w)}" height="${inkfolkFormatNumber(h)}" '
    'rx="${inkfolkFormatNumber(r)}" fill="$c" stroke="$ink" '
    'stroke-width="${inkfolkFormatNumber(s)}"/>';

String _oval(
  num x,
  num y,
  num w,
  num h,
  String c, [
  num s = 0,
  String ink = _black,
]) =>
    '<ellipse cx="${inkfolkFormatNumber(x)}" cy="${inkfolkFormatNumber(y)}" '
    'rx="${inkfolkFormatNumber(w)}" ry="${inkfolkFormatNumber(h)}" '
    'fill="$c" stroke="$ink" stroke-width="${inkfolkFormatNumber(s)}"/>';

String _dot(
  num x,
  num y,
  num r,
  String c, [
  num s = 0,
  String ink = _black,
]) =>
    _oval(x, y, r, r, c, s, ink);

String _g(String transform, String art) => '<g transform="$transform">$art</g>';

String _reflect(String art) => '$art${_g('translate(160 0) scale(-1 1)', art)}';

String _repeat(int n, String Function(int i) f) {
  final buf = StringBuffer();
  for (var i = 0; i < n; i++) {
    buf.write(f(i));
  }
  return buf.toString();
}

String _blink(String content) => '<g class="of-blink">$content</g>';

String _pick(
  InkfolkDice roll,
  Map<String, String> traits,
  String key,
  List<String> choices,
) =>
    traits[key] ?? choices[roll(key, choices.length)];

/// Renders the inner portrait SVG fragment for `folk` (`ink == false`) or `ink`
/// (`ink == true`), matching `portrait()` in Inkfolk's `illustrations.ts`.
String inkfolkPortrait(
  InkfolkDice roll,
  Map<String, String> traits, {
  bool ink = false,
}) {
  final look = inkfolkByGender[traits['gender'] ?? ''];
  final hair = _pick(
    roll,
    traits,
    'hair',
    look != null ? look.hair : inkfolkHumanOptions['hair']!,
  );
  final glasses = traits['glasses'] ??
      (roll('specs', 5) < 2
          ? _pick(roll, traits, 'glasses', inkfolkHumanOptions['glasses']!)
          : 'none');
  final mouth = _pick(roll, traits, 'mouth', inkfolkHumanOptions['mouth']!);
  final extra = traits['extra'] ??
      (roll('extras', 3) != 0
          ? 'none'
          : _pick(
              roll,
              traits,
              'extra',
              look != null ? look.extra : inkfolkHumanOptions['extra']!,
            ));

  final skin = ink ? _white : inkfolkSkins[roll('skin', inkfolkSkins.length)];
  final h = ink ? _black : inkfolkHairs[roll('hairColor', inkfolkHairs.length)];
  final shirt = ink
      ? (roll('shirt', 2) != 0 ? _white : _black)
      : inkfolkAccents[roll('shirt', 8)];
  final trim = ink ? _black : inkfolkAccents[roll('hat', 7)];
  final w = ink ? 2.1 : 1.9;

  final bgHair = _buildBackgroundHair(hair, roll, h, trim, w);

  final body = _p('M12 176Q12 131 57 123L106 123Q149 131 148 176Z', shirt, w) +
      (roll('pattern', 3) == 1
          ? _repeat(
              3,
              (i) => _p(
                'M${26 - i * 5} ${143 + i * 9}h${108 + i * 10}',
                'none',
                3,
                shirt == _white ? _black : _cream,
              ),
            )
          : '') +
      _p(
        'M64 99L63 122Q60 128 51 129Q83 158 109 128Q97 126 96 120L96 101Z',
        skin,
        w,
      ) +
      _p('M65 103L95 101L95 115Q82 126 65 120Z', _black) +
      _p(
        'M46 131Q81 166 114 130M33 150L31 163M129 149L132 164',
        'none',
        w,
      );

  final ears = _reflect(
    _oval(43, 84, 10, 12, skin, w) + _p('M39 84q2-7 7 1', 'none', w),
  );

  final head = _p(
    'M43 68C43 42 60 31 82 31C110 31 120 49 118 78C117 102 111 117 87 119C62 121 47 109 45 89',
    skin,
    w,
  );

  final brows = _reflect(
    _g(
      'rotate(${roll('brow', 20) - 10} 63 69)',
      _p('M56 69Q62 66 68 68', 'none', ink ? 3.2 : 2.6,
          h == _black ? h : _black),
    ),
  );

  final eyes = _blink(_reflect(_oval(64, 80, 2.9, 4.6, _black)));

  final mouthArt = switch (mouth) {
    'smile' => _p('M74 101q8 7 17-2', 'none', 2.2),
    'calm' => _p('M77 102l9-1', 'none', 2.2),
    'grin' => _p('M70 99q11 3 23-1-3 10-12 10-7 0-11-9', _white, 1.8),
    'laugh' => _p('M72 98q10 3 20-1-1 13-10 13-9 0-10-12', _black, 1.7) +
        _p('M76 105q7-4 12 0-5 7-12 0', ink ? _white : '#ff847e'),
    'smirk' =>
      _p('M73 103q9 2 18-6', 'none', 2.2) + _p('M90 96l3 2', 'none', 1.6),
    'wow' => _oval(82, 104, 4, 5.2, _black),
    _ => '',
  };

  final face = brows +
      eyes +
      _p('M82 79q0 6 3 10q1 3-6 3', 'none', 1.8) +
      (ink
          ? _reflect(_p('M55 91l-2 3m6-2-2 3m6-3-2 3', 'none', 1))
          : _reflect(_oval(58, 92, 7, 3.5, '#fc8668'))) +
      (roll('freckle', 4) == 0
          ? _reflect(
              _dot(56, 89, 0.9, _black) +
                  _dot(61, 92, 0.9, _black) +
                  _dot(63, 89, 0.9, _black),
            )
          : '') +
      mouthArt;

  final specs = glasses == 'none'
      ? ''
      : _reflect(
            (glasses == 'round'
                    ? _dot(63, 81, 13, 'none', 2.4)
                    : _rect(
                        49,
                        71,
                        27,
                        19,
                        glasses == 'shades' ? _black : 'none',
                        6,
                        2.5,
                      )) +
                (glasses == 'shades'
                    ? _p('M56 82l5-6m0 8 6-8', 'none', 1.5, _white)
                    : '') +
                _p('M50 78l-8-3', 'none', 2.4),
          ) +
          _p('M76 79q4-3 8 0', 'none', 2.3);

  final locksArt = _buildLocks(hair, roll, h, trim, w, ink);

  final gender = traits['gender'];
  final hasEarring = gender == 'feminine'
      ? roll('ear', 2) == 0
      : gender == 'masculine'
          ? roll('ear', 6) == 0
          : roll('ear', 3) == 0;
  final earring = hasEarring
      ? _reflect(_dot(42, 96, 4.2, ink ? _white : '#ffd43f', 1.7))
      : '';

  const noBeardHair = {'scarf', 'bun', 'long', 'bob', 'ponytail'};
  final hasBeard = gender != 'feminine' &&
      (gender == 'masculine' ? roll('beard', 2) == 0 : roll('beard', 4) == 0) &&
      !noBeardHair.contains(hair);
  final beard = hasBeard
      ? _p(
          'M44 81Q52 107 66 102L69 111Q79 116 96 109L98 103Q112 107 118 80Q120 126 85 126Q46 126 44 81Z',
          h,
          1.6,
        )
      : '';

  final headExtra = switch (extra) {
    'headphones' => _p('M37 84Q28 6 80 8Q132 6 123 84', 'none', 6, _black) +
        _p('M37 84Q28 6 80 8Q132 6 123 84', 'none', 3, trim) +
        _reflect(
          _rect(27, 70, 17, 30, trim, 7, w) + _rect(33, 76, 5, 18, _black, 2),
        ),
    'flower' => _repeat(
          5,
          (i) => _dot(
            114 + 7 * math.cos((i * 2 * math.pi) / 5),
            40 + 7 * math.sin((i * 2 * math.pi) / 5),
            5.5,
            ink ? _white : '#ff8fc7',
            1.5,
          ),
        ) +
        _dot(114, 40, 4, ink ? _black : '#ffd43f', 1.5),
    _ => '',
  };

  final sparkle = extra == 'sparkle'
      ? _g(
            'translate(132 26) scale(1.2)',
            _p(
              'M0 -9Q1 -1 7 0Q1 1 0 9Q-1 1 -7 0Q-1 -1 0 -9',
              ink ? _black : '#ffd43f',
              1.6,
            ),
          ) +
          _g(
            'translate(24 46) scale(0.7)',
            _p(
              'M0 -9Q1 -1 7 0Q1 1 0 9Q-1 1 -7 0Q-1 -1 0 -9',
              ink ? _black : '#ff8fc7',
              1.6,
            ),
          )
      : '';

  return bgHair +
      body +
      _g(
        'rotate(${roll('angle', 13) - 6} 80 106)',
        ears +
            head +
            beard +
            _g('translate(2 0)', face + specs) +
            earring +
            locksArt +
            headExtra,
      ) +
      sparkle;
}

String _buildBackgroundHair(
  String hair,
  InkfolkDice roll,
  String h,
  String trim,
  double w,
) {
  return switch (hair) {
    'long' => _p(
        'M32 132Q33 103 34 72Q30 20 80 21Q130 18 126 75L135 137Z',
        h,
        w,
      ),
    'bob' => _rect(31, 24, 98, 97, h, 39, w),
    'bun' => _dot(66, 30, 24, h, w) + _dot(86, 24, 20, h, w),
    'coils' => _repeat(
        14,
        (i) => _dot(
          80 + 42 * math.cos(i * 0.45),
          66 + 36 * math.sin(i * 0.45),
          18 + roll('curl$i', 7),
          h,
          1,
        ),
      ),
    'scarf' => _p(
        'M29 145Q35 110 32 76C30 4 125 1 127 68Q127 113 137 145Z',
        trim,
        w,
      ),
    'ponytail' => _p(
        'M110 46Q146 52 140 98Q137 122 120 132Q130 98 112 74Z',
        h,
        w,
      ),
    'afro' => _dot(80, 54, 44, h, w) +
        _repeat(
          16,
          (i) => _dot(
            80 + 46 * math.cos((i * math.pi) / 8),
            54 + 40 * math.sin((i * math.pi) / 8),
            15 + roll('puff$i', 5),
            h,
            w,
          ),
        ) +
        _dot(80, 54, 46, h),
    _ => '',
  };
}

String _buildLocks(
  String hair,
  InkfolkDice roll,
  String h,
  String trim,
  double w,
  bool ink,
) {
  return switch (hair) {
    'waves' => _p(
          'M40 76Q21 42 47 36C43 20 65 9 85 20Q120 6 124 35Q140 49 119 76L113 73L107 45Q79 65 60 52Q56 65 48 65L47 79Z',
          h,
          w,
        ) +
        _p('M52 32Q58 22 70 26M95 29Q111 24 113 37', 'none', 1.6, _cream),
    'curls' => _repeat(
          9,
          (i) => _dot(
            43 + 9 * i,
            52 - math.sin(i * 0.39) * 18 + roll('x$i', 8),
            12 + roll('y$i', 6),
            h,
            w,
            h,
          ),
        ) +
        _repeat(
          4,
          (i) => _p(
            'M${47 + i * 17} ${inkfolkFormatNumber(48 - math.sin(i) * 14)}q-1-7 6-6',
            'none',
            1.5,
            _cream,
          ),
        ),
    'bob' => _p(
          'M42 78Q23 19 80 21Q135 19 120 83L111 56L92 58L88 45L86 58H54L45 84Z',
          h,
          w,
        ) +
        _p('M44 64Q46 42 54 39M64 51L66 40', 'none', 1.3, _white),
    'bun' => _p(
          'M40 76Q23 26 75 23Q124 20 122 75L112 68Q102 48 83 43Q70 60 52 62L46 80Z',
          h,
          w,
        ) +
        _p(
          'M56 48Q69 42 78 28M48 44l13-13M68 17q9-9 18-3',
          'none',
          1.4,
          _cream,
        ),
    'crop' => _p(
        'M43 78Q34 65 39 45Q38 31 58 29L56 20L79 23L96 14L95 22Q131 22 118 77L113 65Q114 54 102 46L63 53L53 50L48 78Z',
        h,
        w,
      ),
    'long' => _p(
          'M39 97C22 57 33 22 75 21Q117 15 123 68Q113 65 100 40Q84 60 55 61Q55 89 39 97Z',
          h,
          w,
        ) +
        _p('M45 74Q42 38 82 29', 'none', 1.4, _white),
    'coils' => _repeat(
          8,
          (i) => _dot(
            42 + i * 10,
            50 - math.sin(i * 0.45) * 13,
            10 + roll('coil$i', 8),
            h,
          ),
        ) +
        _p(
          'M38 48q-4-10 8-11m13-5q-1-7 8-5m29 6q6-6 10 0',
          'none',
          1.6,
          _cream,
        ),
    'beanie' => _p('M38 61Q26 13 78 13Q126 13 123 59Z', trim, w) +
        _repeat(
          5,
          (i) => _p(
            'M${49 + i * 16} 46q0-16 ${(2 - i) * 6} -23',
            'none',
            1.4,
            ink ? _white : _black,
          ),
        ) +
        _rect(34, 44, 93, 20, trim, 7, w) +
        _rect(86, 47, 22, 14, _cream, 2, 1.6) +
        _p('M91 55l4 2 7-5', 'none', 1.8),
    'scarf' => _p(
          'M54 116Q27 106 35 55C43 4 120 2 126 65Q137 109 114 128L102 122Q129 74 91 43Q42 51 54 116Z',
          trim,
          w,
        ) +
        _p('M43 111Q26 52 66 33', 'none', 1.6, _white),
    'spiky' => _p(
          'M43 76Q35 52 44 41L38 22L56 31L60 11L72 27L83 7L91 27L105 12L106 31L124 24L117 45Q125 60 119 77L112 60Q99 47 80 49Q61 47 50 59Z',
          h,
          w,
        ) +
        _p('M60 26l4-8M86 22l3-9', 'none', 1.4, _cream),
    'mohawk' => _p(
          'M64 42Q62 22 70 6Q77 15 82 4Q88 15 93 7Q99 24 97 42Q81 35 64 42Z',
          h,
          w,
        ) +
        _p('M75 14q2 8 1 18', 'none', 1.3, _cream),
    'ponytail' => _p(
          'M40 76Q23 26 75 23Q124 20 122 75L112 68Q104 50 84 45Q70 60 52 62L46 80Z',
          h,
          w,
        ) +
        _dot(117, 50, 5.5, trim, 1.6) +
        _p('M56 36Q66 28 80 29', 'none', 1.4, _cream),
    'afro' => _repeat(
          7,
          (i) => _dot(
            46 + i * 11.3,
            44 - math.sin((i / 6) * math.pi) * 10 + roll('fro$i', 5),
            11 + roll('froR$i', 4),
            h,
            w,
            h,
          ),
        ) +
        _repeat(
          4,
          (i) => _p(
            'M${50 + i * 18} ${inkfolkFormatNumber(36 - math.sin(i) * 8)}q2-6 8-4',
            'none',
            1.5,
            _cream,
          ),
        ),
    _ => '',
  };
}
