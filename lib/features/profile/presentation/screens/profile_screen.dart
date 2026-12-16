import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/avatar/inkfolk/inkfolk.dart';
import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import '../providers/profile_provider.dart';

/// Profile customization screen powered by offline deterministic Inkfolk
/// SVG portraits, paper backdrop picker, photo upload fallback, and instant
/// `profileProvider` sync.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _bioController;

  late String _savedName;
  late String _savedBio;
  String? _savedImageBase64;
  late ProfileInkfolkConfig _savedInkfolk;

  String? _avatarImageBase64;
  late ProfileInkfolkConfig _inkfolk;
  String _activeCategory = 'hair';

  final ImagePicker _picker = ImagePicker();
  final math.Random _rng = math.Random();

  static const List<({String key, String label})> _categories = [
    (key: 'hair', label: 'Hair'),
    (key: 'glasses', label: 'Glasses'),
    (key: 'mouth', label: 'Mouth'),
    (key: 'extra', label: 'Extras'),
    (key: 'gender', label: 'Style'),
  ];

  static const List<({String label, String? hex})> _paperOptions = [
    (label: 'Auto', hex: null),
    (label: 'Butter', hex: '#ffd77b'),
    (label: 'Peach', hex: '#ffbca6'),
    (label: 'Mint', hex: '#a1e1cf'),
    (label: 'Sky', hex: '#9fdcff'),
    (label: 'Sage', hex: '#cae992'),
    (label: 'Blush', hex: '#ffafd5'),
    (label: 'Paper', hex: '#f4f4f5'),
    (label: 'Stone', hex: '#e4e4e7'),
  ];

  @override
  void initState() {
    super.initState();
    final profile = ref.read(profileProvider);
    _savedName = profile.name.trim();
    _savedBio = profile.bio.trim();
    _savedImageBase64 = profile.avatarImageBase64;
    _savedInkfolk = profile.inkfolk;

    _nameController = TextEditingController(text: profile.name)
      ..addListener(_onFieldEdited);
    _bioController = TextEditingController(text: profile.bio)
      ..addListener(_onFieldEdited);
    _avatarImageBase64 = profile.avatarImageBase64;
    _inkfolk = profile.inkfolk;
  }

  void _onFieldEdited() {
    if (mounted) setState(() {});
  }

  bool get _hasChanges {
    if (_nameController.text.trim() != _savedName) return true;
    if (_bioController.text.trim() != _savedBio) return true;
    if (_avatarImageBase64 != _savedImageBase64) return true;
    if (_inkfolk != _savedInkfolk) return true;
    return false;
  }

  @override
  void dispose() {
    _nameController
      ..removeListener(_onFieldEdited)
      ..dispose();
    _bioController
      ..removeListener(_onFieldEdited)
      ..dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    HapticFeedback.selectionClick();
    final action = await showLiquidGlassSheet<String>(
      context: context,
      title: 'Profile photo',
      builder: (sheetCtx) => [
        LiquidGlassSheetTile(
          icon: LucideIcons.camera,
          iconTone: GlassIconTone.neutral,
          title: 'Take photo',
          onTap: () => Navigator.pop(sheetCtx, 'camera'),
        ),
        LiquidGlassSheetTile(
          icon: LucideIcons.image,
          iconTone: GlassIconTone.neutral,
          title: 'Choose from gallery',
          onTap: () => Navigator.pop(sheetCtx, 'gallery'),
        ),
        if (_avatarImageBase64 != null)
          LiquidGlassSheetTile(
            icon: LucideIcons.sparkles,
            iconTone: GlassIconTone.neutral,
            title: 'Use Inkfolk portrait',
            onTap: () => Navigator.pop(sheetCtx, 'remove'),
          ),
      ],
    );

    if (action == null) return;
    if (action == 'remove') {
      setState(() => _avatarImageBase64 = null);
      return;
    }

    final source =
        action == 'camera' ? ImageSource.camera : ImageSource.gallery;
    try {
      final image = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() => _avatarImageBase64 = base64Encode(bytes));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking image: $e')),
        );
      }
    }
  }

  void _showColorPicker() {
    HapticFeedback.selectionClick();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    showGlassSheet<void>(
      context: context,
      builder: (sheetCtx) => LiquidGlassSheetBody(
        title: 'Backdrop color',
        animateItems: false,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 12),
            child: Wrap(
              spacing: 14,
              runSpacing: 14,
              children: _paperOptions.map((option) {
                final isSelected = _inkfolk.background == option.hex;
                final swatchColor = option.hex == null
                    ? colors.surfaceContainerHighest
                    : _parseHex(option.hex!);
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _avatarImageBase64 = null;
                      _inkfolk = option.hex == null
                          ? _inkfolk.copyWith(clearBackground: true)
                          : _inkfolk.copyWith(background: option.hex);
                    });
                    Navigator.pop(sheetCtx);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: swatchColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? colors.onSurface
                                : colors.outlineVariant.withValues(alpha: 0.45),
                            width: isSelected ? 2.5 : 1.0,
                          ),
                        ),
                        child: isSelected
                            ? Icon(
                                LucideIcons.check,
                                color: ThemeData.estimateBrightnessForColor(
                                            swatchColor) ==
                                        Brightness.dark
                                    ? colors.surface
                                    : colors.onSurface,
                                size: 18,
                              )
                            : (option.hex == null
                                ? Icon(
                                    LucideIcons.sparkles,
                                    color: colors.onSurfaceVariant,
                                    size: 17,
                                  )
                                : null),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        option.label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  void _randomizeAvatar() {
    HapticFeedback.selectionClick();
    final nextSeed =
        'folk_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}_${_rng.nextInt(1 << 20).toRadixString(36)}';
    setState(() {
      _avatarImageBase64 = null;
      _inkfolk = ProfileInkfolkConfig(
        seed: nextSeed,
        style: _inkfolk.style,
        background: _inkfolk.background,
      );
    });
  }

  void _selectTrait(String key, String? value) {
    HapticFeedback.selectionClick();
    final nextTraits = Map<String, String>.from(_inkfolk.traits);
    if (value == null) {
      nextTraits.remove(key);
    } else {
      nextTraits[key] = value;
    }
    setState(() {
      _avatarImageBase64 = null;
      _inkfolk = _inkfolk.copyWith(traits: Map.unmodifiable(nextTraits));
    });
  }

  Future<void> _saveProfile() async {
    if (!_hasChanges) return;
    final trimmedName = _nameController.text.trim();
    final trimmedBio = _bioController.text.trim();
    final renderedSvg = _inkfolk.renderSvg(size: 160);
    final bgColor = _inkfolk.background != null
        ? _parseHex(_inkfolk.background!).toARGB32()
        : null;

    await ref.read(profileProvider.notifier).updateProfile(
          name: trimmedName,
          bio: trimmedBio,
          avatarColor: bgColor,
          avatarImageBase64: _avatarImageBase64,
          avatarSvg: renderedSvg,
          inkfolk: _inkfolk,
        );
    if (_avatarImageBase64 == null) {
      await ref.read(profileProvider.notifier).removeAvatarImage();
    }

    if (!mounted) return;
    setState(() {
      _savedName = trimmedName;
      _savedBio = trimmedBio;
      _savedImageBase64 = _avatarImageBase64;
      _savedInkfolk = _inkfolk;
    });
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profile saved'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static Color _parseHex(String hex) {
    final clean = hex.replaceFirst('#', '');
    final value = int.tryParse(clean, radix: 16);
    if (value == null) return const Color(0xFFF4F4F5);
    return Color(0xFF000000 | value);
  }

  static String _formatOptionLabel(String raw) {
    if (raw.isEmpty) return raw;
    return raw[0].toUpperCase() + raw.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final canSave = _hasChanges;
    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);
    final options = inkfolkHumanOptions[_activeCategory] ?? const <String>[];
    final currentTraitValue = _inkfolk.traits[_activeCategory];

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: colors.surface,
      appBar: LiquidGlassDetachedAppBar(
        title: 'Customize Profile',
        onBack: () => Navigator.maybePop(context),
        actions: [
          IconButton(
            tooltip: canSave ? 'Save profile' : 'No changes to save',
            onPressed: canSave ? _saveProfile : null,
            style: IconButton.styleFrom(
              backgroundColor: canSave ? colors.onSurface : Colors.transparent,
              disabledBackgroundColor: Colors.transparent,
              foregroundColor: colors.surface,
              disabledForegroundColor:
                  colors.onSurfaceVariant.withValues(alpha: 0.35),
            ),
            icon: const Icon(LucideIcons.check, size: 19),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: EdgeFade(
          top: topInset,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 32),
            children: [
              Center(
                child: _avatarImageBase64 != null
                    ? CircleAvatar(
                        radius: 68,
                        backgroundColor: colors.surfaceContainerHigh,
                        backgroundImage: MemoryImage(
                          base64Decode(_avatarImageBase64!),
                        ),
                      )
                    : RepaintBoundary(
                        child: ClipOval(
                          child: SvgPicture.string(
                            _inkfolk.renderSvg(size: 160),
                            width: 136,
                            height: 136,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _PreviewCircleButton(
                    icon: LucideIcons.shuffle,
                    tooltip: 'Randomize avatar',
                    onPressed: _randomizeAvatar,
                  ),
                  const SizedBox(width: 12),
                  _PreviewCircleButton(
                    icon: LucideIcons.camera,
                    tooltip: 'Upload photo',
                    onPressed: _pickImage,
                  ),
                  const SizedBox(width: 12),
                  _PreviewCircleButton(
                    icon: LucideIcons.palette,
                    tooltip: 'Change backdrop color',
                    onPressed: _showColorPicker,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              PocketMinimalField(
                label: 'Display name',
                controller: _nameController,
                hintText: 'Blorple User',
                maxLines: 1,
              ),
              const SizedBox(height: 12),
              PocketMinimalField(
                label: 'Bio',
                controller: _bioController,
                hintText: 'Optional',
                minLines: 1,
                maxLines: 2,
              ),
              const SizedBox(height: 20),
              PocketGlassSegmentedControl<InkfolkStyle>(
                selected: _inkfolk.style,
                onChanged: (style) {
                  setState(() {
                    _avatarImageBase64 = null;
                    _inkfolk = _inkfolk.copyWith(style: style);
                  });
                },
                options: const [
                  PocketSegmentOption(
                    value: InkfolkStyle.folk,
                    label: 'Folks',
                  ),
                  PocketSegmentOption(
                    value: InkfolkStyle.ink,
                    label: 'Ink',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    final selected = cat.key == _activeCategory;
                    return Material(
                      color: selected
                          ? colors.onSurface
                          : colors.onSurface
                              .withValues(alpha: isDark ? 0.08 : 0.055),
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: selected
                              ? colors.onSurface
                              : colors.outlineVariant
                                  .withValues(alpha: isDark ? 0.28 : 0.34),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _activeCategory = cat.key);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Center(
                            child: Text(
                              cat.label,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: selected
                                    ? colors.surface
                                    : colors.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              GridView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.96,
                ),
                itemCount: options.length + 1,
                itemBuilder: (context, index) {
                  final String? optionValue =
                      index == 0 ? null : options[index - 1];
                  final selected = currentTraitValue == optionValue;
                  final previewTraits =
                      Map<String, String>.from(_inkfolk.traits);
                  if (optionValue == null) {
                    previewTraits.remove(_activeCategory);
                  } else {
                    previewTraits[_activeCategory] = optionValue;
                  }
                  final previewConfig =
                      _inkfolk.copyWith(traits: previewTraits);
                  final tileLabel = optionValue == null
                      ? 'Auto'
                      : _formatOptionLabel(optionValue);

                  return InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _selectTrait(_activeCategory, optionValue),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? colors.onSurface
                                    : colors.outlineVariant.withValues(
                                        alpha: isDark ? 0.24 : 0.28,
                                      ),
                                width: selected ? 2.2 : 1.0,
                              ),
                            ),
                            child: RepaintBoundary(
                              child: ClipOval(
                                child: SvgPicture.string(
                                  previewConfig.renderSvg(size: 96),
                                  width: 68,
                                  height: 68,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tileLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: selected
                                  ? colors.onSurface
                                  : colors.onSurfaceVariant,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewCircleButton extends StatelessWidget {
  const _PreviewCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return SizedBox(
      width: 44,
      height: 44,
      child: Material(
        color: colors.onSurface.withValues(alpha: isDark ? 0.08 : 0.055),
        shape: CircleBorder(
          side: BorderSide(
            color:
                colors.outlineVariant.withValues(alpha: isDark ? 0.28 : 0.34),
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Tooltip(
            message: tooltip,
            child: Icon(icon, size: 19, color: colors.onSurface),
          ),
        ),
      ),
    );
  }
}
