/// Supported Inkfolk portrait styles ported for Blorple.
enum InkfolkStyle {
  /// Full-colour portraits with mix-and-match hair, expressions, and eyewear.
  folk(id: 'folk', displayName: 'Folks'),

  /// Black ink portraits on soft coloured paper.
  ink(id: 'ink', displayName: 'Ink');

  const InkfolkStyle({
    required this.id,
    required this.displayName,
  });

  final String id;
  final String displayName;

  static InkfolkStyle fromId(String id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'style', 'Unknown Inkfolk style.');
  }
}

/// Outer clipping frame shape for an Inkfolk SVG portrait.
enum InkfolkShape {
  circle(id: 'circle', radius: 80),
  rounded(id: 'rounded', radius: 32),
  square(id: 'square', radius: 0);

  const InkfolkShape({
    required this.id,
    required this.radius,
  });

  final String id;
  final int radius;

  static InkfolkShape fromId(String id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'shape', 'Invalid Inkfolk shape.');
  }
}

/// Paper backdrop palette used when no explicit background is supplied.
const List<String> inkfolkPaper = [
  '#ffd77b',
  '#ffbca6',
  '#abbaff',
  '#a1e1cf',
  '#ffafd5',
  '#c8afff',
  '#9fdcff',
  '#cae992',
];

/// Accent palette for shirts, beanies, scarves, and accessories.
const List<String> inkfolkAccents = [
  '#5544d8',
  '#ff6049',
  '#ffb724',
  '#147c76',
  '#f778af',
  '#216dda',
  '#e34554',
  '#262438',
];

/// Skin tone palette for `folk` portraits.
const List<String> inkfolkSkins = [
  '#ffd3ac',
  '#ac6040',
  '#ffbd8d',
  '#754334',
  '#e89962',
  '#c67c50',
  '#ffdfc5',
  '#8d5038',
  '#f2b48a',
];

/// Hair colour palette for `folk` portraits.
const List<String> inkfolkHairs = [
  '#231c28',
  '#442938',
  '#221f2d',
  '#c14f2f',
  '#713c28',
  '#252238',
  '#ffbb44',
  '#161624',
  '#ff8fc7',
  '#5b8cff',
  '#9c7bff',
  '#3fbfa3',
  '#9a9aa8',
];

/// Allowed trait keys and option lists for `folk` and `ink` portraits.
const Map<String, List<String>> inkfolkHumanOptions = {
  'gender': ['feminine', 'masculine'],
  'hair': [
    'waves',
    'curls',
    'bob',
    'bun',
    'crop',
    'long',
    'beanie',
    'coils',
    'bald',
    'scarf',
    'spiky',
    'mohawk',
    'ponytail',
    'afro',
  ],
  'glasses': ['none', 'round', 'square', 'shades'],
  'mouth': ['smile', 'grin', 'calm', 'laugh', 'smirk', 'wow'],
  'extra': ['none', 'headphones', 'flower', 'sparkle'],
};

/// Narrowed hair and extra pools when `gender` is explicitly specified.
const Map<String, ({List<String> hair, List<String> extra})> inkfolkByGender = {
  'feminine': (
    hair: ['waves', 'bob', 'bun', 'long', 'coils', 'scarf', 'ponytail', 'afro'],
    extra: ['none', 'headphones', 'flower', 'sparkle'],
  ),
  'masculine': (
    hair: ['crop', 'spiky', 'mohawk', 'bald', 'beanie', 'curls'],
    extra: ['none', 'headphones', 'sparkle'],
  ),
};

/// Render settings for [InkfolkRenderer.createAvatar].
class InkfolkSettings {
  const InkfolkSettings({
    required this.seed,
    this.style = InkfolkStyle.folk,
    this.shape = InkfolkShape.circle,
    this.size = 128,
    this.background,
    this.flip = false,
    this.rotate = 0,
    this.scale = 100,
    this.traits = const {},
  });

  final String seed;
  final InkfolkStyle style;
  final InkfolkShape shape;
  final int size;
  final String? background;
  final bool flip;
  final int rotate;
  final int scale;
  final Map<String, String> traits;
}
