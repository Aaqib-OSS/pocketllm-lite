import 'dart:collection';

import '../pixel_orb_seed.dart';
import 'inkfolk_hash.dart';
import 'inkfolk_portrait.dart';
import 'inkfolk_traits.dart';

/// Pure-Dart offline Inkfolk portrait renderer (`folk` and `ink` styles).
///
/// Ported from mdanassaif/Inkfolk (MIT License) with static output
/// (`motion: false`, no `<style>` tags) and memoized SVG caching.
class InkfolkRenderer {
  InkfolkRenderer._();

  static final RegExp _validHexColor = RegExp(r'^#[0-9a-fA-F]{6}$');
  static final RegExp _decimalPattern = RegExp(r'-?\d+\.\d+');

  /// Maximum cached SVG strings kept in memory.
  static const int maxCacheEntries = 256;

  static final LinkedHashMap<String, String> _cache =
      LinkedHashMap<String, String>();

  /// Normalizes any UI-provided seed or fallback into a valid non-empty
  /// Inkfolk seed (`<= 128` chars). Never returns an empty string.
  static String normalizeSeed(String? seed, {String fallbackKey = 'agent'}) {
    final trimmed = seed?.trim() ?? '';
    final effective = trimmed.isNotEmpty
        ? trimmed
        : (fallbackKey.trim().isNotEmpty ? fallbackKey.trim() : 'agent');
    if (effective.length <= 128) return effective;
    return PixelOrbSeedGenerator.fromLegacyKey(effective);
  }

  /// Renders a static Inkfolk SVG string (`motion: false`, no `<style>`) for
  /// [settings], matching Inkfolk's `createAvatar` output with decimals
  /// rounded to 4 places.
  static String createAvatar(InkfolkSettings settings) {
    final seed = settings.seed.trim();
    if (seed.isEmpty || seed.length > 128) {
      throw ArgumentError.value(
        settings.seed,
        'seed',
        'Use a non-empty seed up to 128 characters.',
      );
    }
    if (settings.size < 16 || settings.size > 2048) {
      throw RangeError.range(settings.size, 16, 2048, 'size');
    }
    if (settings.rotate < -180 || settings.rotate > 180) {
      throw RangeError.range(settings.rotate, -180, 180, 'rotate');
    }
    if (settings.scale < 50 || settings.scale > 150) {
      throw RangeError.range(settings.scale, 50, 150, 'scale');
    }

    final background = settings.background;
    if (background != null &&
        !(_validHexColor.hasMatch(background) || background == 'transparent')) {
      throw ArgumentError.value(
        background,
        'background',
        'Use a supported background color (#RRGGBB or transparent).',
      );
    }

    for (final entry in settings.traits.entries) {
      final allowed = inkfolkHumanOptions[entry.key];
      if (allowed == null || !allowed.contains(entry.value)) {
        throw ArgumentError(
          'Invalid ${entry.key} (${entry.value}) for ${settings.style.id}.',
        );
      }
    }

    final query = _queryFor(
      seed: seed,
      size: settings.size,
      shape: settings.shape,
      background: background,
      flip: settings.flip,
      rotate: settings.rotate,
      scale: settings.scale,
      traits: settings.traits,
    );

    final styleId = settings.style.id;
    final cacheKey = '$styleId|$query';
    final cached = _cache.remove(cacheKey);
    if (cached != null) {
      _cache[cacheKey] = cached;
      return cached;
    }

    final r = inkfolkDice(seed);
    final id = 'odd${inkfolkHashSeed('$query$styleId').toRadixString(36)}';
    final bg =
        background ?? inkfolkPaper[r('paper/$styleId', inkfolkPaper.length)];
    final inkFill = bg == 'transparent' ? 'none' : bg;
    final radius = settings.shape.radius;
    final art = inkfolkPortrait(
      r,
      settings.traits,
      ink: settings.style == InkfolkStyle.ink,
    );
    final scaleX = inkfolkFormatNumber(
      ((settings.flip ? -1 : 1) * settings.scale) / 100,
    );
    final scaleY = inkfolkFormatNumber(settings.scale / 100);
    final matrix =
        'translate(80 80) rotate(${settings.rotate}) scale($scaleX $scaleY) translate(-80 -80)';

    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 160" '
        'width="${settings.size}" height="${settings.size}" '
        'role="img" aria-label="${settings.style.displayName} avatar">'
        '<defs><clipPath id="$id"><rect width="160" height="160" rx="$radius"/>'
        '</clipPath></defs>'
        '<g clip-path="url(#$id)" stroke-linecap="round" stroke-linejoin="round">'
        '<rect width="160" height="160" fill="$inkFill"/>'
        '<g transform="$matrix"><g id="${id}head">$art</g></g></g></svg>';

    if (_cache.length >= maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[cacheKey] = svg;
    return svg;
  }

  /// Convenience wrapper that normalizes nullable/long seeds before rendering.
  static String render({
    required String? seed,
    String fallbackKey = 'agent',
    InkfolkStyle style = InkfolkStyle.folk,
    InkfolkShape shape = InkfolkShape.circle,
    int size = 128,
    String? background,
  }) {
    return createAvatar(
      InkfolkSettings(
        seed: normalizeSeed(seed, fallbackKey: fallbackKey),
        style: style,
        shape: shape,
        size: size,
        background: background,
      ),
    );
  }

  /// Rounds every decimal number in [svg] to 4 places with trailing zeros
  /// dropped. Used by parity tests against Node-generated fixtures.
  static String roundSvgDecimals(String svg) {
    return svg.replaceAllMapped(_decimalPattern, (match) {
      final parsed = double.tryParse(match.group(0)!);
      if (parsed == null) return match.group(0)!;
      return inkfolkFormatNumber(parsed);
    });
  }

  /// Clears the in-memory SVG cache (for tests).
  static void clearCache() => _cache.clear();

  /// Current cache occupancy (for tests).
  static int get cacheLength => _cache.length;

  /// Matches `queryFor` in Inkfolk's `generate.ts` for `motion: false`.
  static String _queryFor({
    required String seed,
    required int size,
    required InkfolkShape shape,
    required String? background,
    required bool flip,
    required int rotate,
    required int scale,
    required Map<String, String> traits,
  }) {
    final parts = <String>[
      'seed=${Uri.encodeQueryComponent(seed)}',
    ];
    if (size != 512) parts.add('size=$size');
    if (shape != InkfolkShape.circle) parts.add('shape=${shape.id}');
    if (background != null && background.isNotEmpty) {
      parts.add('background=${Uri.encodeQueryComponent(background)}');
    }
    if (flip) parts.add('flip=true');
    if (rotate != 0) parts.add('rotate=$rotate');
    if (scale != 100) parts.add('scale=$scale');
    // Both `folk` and `ink` have `animated: true`, so `motion: false` is always
    // serialized by Inkfolk's `queryFor`.
    parts.add('motion=false');
    if (traits.isNotEmpty) {
      final keys = traits.keys.toList()..sort();
      for (final k in keys) {
        parts.add(
          '${Uri.encodeQueryComponent(k)}=${Uri.encodeQueryComponent(traits[k]!)}',
        );
      }
    }
    return parts.join('&');
  }
}
