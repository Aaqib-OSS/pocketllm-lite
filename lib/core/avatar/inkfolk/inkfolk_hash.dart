import '../pixel_orb_seed.dart';

/// Deterministic 32-bit FNV-1a hash matching Inkfolk's `hash.ts` (`hashSeed`).
///
/// Uses UTF-16 code units ([String.codeUnitAt]) and 32-bit unsigned
/// multiplication ([Mulberry32.mul32]) so every seed hashes identically to
/// JavaScript's `Math.imul` and `>>> 0`.
int inkfolkHashSeed(String input) {
  var hash = 2166136261;
  for (var i = 0; i < input.length; i++) {
    hash ^= input.codeUnitAt(i);
    hash = Mulberry32.mul32(hash, 16777619);
  }
  return hash & 0xFFFFFFFF;
}

/// Stateless key-addressed RNG function produced by [inkfolkDice].
typedef InkfolkDice = int Function(String key, int max);

/// Derives an independent roll function for [seed], matching Inkfolk's
/// `dice(seed)` in `illustrations.ts`.
InkfolkDice inkfolkDice(String seed) {
  return (String key, int max) {
    var n = inkfolkHashSeed('$seed|$key');
    n = Mulberry32.mul32(n ^ (n >>> 16), 0x7feb352d);
    n = Mulberry32.mul32(n ^ (n >>> 15), 0x846ca68b);
    return ((n ^ (n >>> 16)) & 0xFFFFFFFF) % max;
  };
}
