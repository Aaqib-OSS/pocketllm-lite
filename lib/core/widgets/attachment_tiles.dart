import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../design_system/design_system.dart';
import '../utils/image_actions.dart';

/// Short, readable file size: `812 B`, `4.2 KB`, `1.3 MB`.
String formatAttachmentSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb < 10 ? kb.toStringAsFixed(1) : kb.round()} KB';
  final mb = kb / 1024;
  return '${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB';
}

/// The file's extension in capitals (`MD`, `JSON`), or `FILE` when it has none.
String attachmentExtension(String name) {
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return 'FILE';
  final ext = name.substring(dot + 1).toUpperCase();
  return ext.length > 5 ? ext.substring(0, 5) : ext;
}

const double _tileRadius = 14;

/// A square image thumbnail for the composer's attachment tray and for sent
/// messages: rounded, hairline edge, optional remove button tucked cleanly
/// inside the top-right corner.
class AttachmentImageTile extends StatelessWidget {
  const AttachmentImageTile({
    super.key,
    required this.bytes,
    this.size = 64,
    this.elevated = false,
    this.showMenu = false,
    this.onTap,
    this.onRemove,
    this.removeTooltip = 'Remove attachment',
    this.semanticLabel = 'Attached image',
  });

  final Uint8List bytes;
  final double size;
  final bool elevated;
  final bool showMenu;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final String removeTooltip;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(_tileRadius);
    final dpr = MediaQuery.devicePixelRatioOf(context);

    return Semantics(
      image: true,
      button: onTap != null,
      label: semanticLabel,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color: colors.outlineVariant.withValues(
                      alpha: isDark ? 0.45 : 0.55,
                    ),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: colors.surfaceContainerHighest),
                      Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        cacheWidth: (size * dpr).round(),
                        gaplessPlayback: true,
                      ),
                      if (onTap != null)
                        Material(
                          type: MaterialType.transparency,
                          child: InkWell(onTap: onTap),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (onRemove != null)
              Positioned(
                top: 0,
                right: 0,
                child: AttachmentRemoveButton(
                  onTap: onRemove!,
                  tooltip: removeTooltip,
                  overImage: true,
                ),
              ),
            if (showMenu)
              Positioned(
                right: 5,
                bottom: 5,
                child: ImageOverflowMenuButton(bytes: bytes),
              ),
          ],
        ),
      ),
    );
  }
}

enum _ImageMenuAction { download, copy }

/// Compact translucent 3-dot pill button placed in the corner of sent images
/// offering Download and Copy actions.
class ImageOverflowMenuButton extends StatelessWidget {
  const ImageOverflowMenuButton({super.key, required this.bytes});

  final Uint8List bytes;

  Future<void> _handleAction(
    BuildContext context,
    _ImageMenuAction action,
  ) async {
    HapticFeedback.selectionClick();
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      switch (action) {
        case _ImageMenuAction.download:
          await ImageActions.saveImage(bytes);
          messenger?.showSnackBar(
            const SnackBar(
              content: Text('Image saved'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        case _ImageMenuAction.copy:
          await ImageActions.copyImage(bytes);
          messenger?.showSnackBar(
            const SnackBar(
              content: Text('Image copied'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
      }
    } catch (e) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text('Could not complete action: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GlassMenuButton<_ImageMenuAction>(
      tooltip: 'Image options',
      onSelected: (action) => _handleAction(context, action),
      itemBuilder: (_) => const [
        GlassMenuItem(
          value: _ImageMenuAction.download,
          label: 'Download',
          icon: LucideIcons.download,
        ),
        GlassMenuItem(
          value: _ImageMenuAction.copy,
          label: 'Copy',
          icon: LucideIcons.copy,
        ),
      ],
      child: Container(
        width: 28,
        height: 24,
        decoration: BoxDecoration(
          color: colors.inverseSurface.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(99),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.more_horiz_rounded,
          size: 16,
          color: colors.onInverseSurface,
        ),
      ),
    );
  }
}

/// A file card: icon block, file name, and type badge with size underneath.
/// Used in the composer tray (with [onRemove]) and in sent messages
/// (with [glass] enabled so it matches the liquid-glass user bubble).
class AttachmentFileTile extends StatelessWidget {
  const AttachmentFileTile({
    super.key,
    required this.name,
    required this.sizeBytes,
    this.width = 196,
    this.height = 64,
    this.glass = false,
    this.onTap,
    this.onRemove,
    this.removeTooltip = 'Remove attachment',
  });

  final String name;
  final int sizeBytes;
  final double width;
  final double height;
  final bool glass;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final String removeTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final ext = attachmentExtension(name);
    final radius = BorderRadius.circular(_tileRadius);

    final content = InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          10,
          8,
          onRemove != null ? 30 : 12,
          8,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: isDark ? 0.09 : 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: AppIcon(
                AppIcons.descriptionOutlined,
                size: 19,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: colors.onSurface.withValues(
                            alpha: isDark ? 0.10 : 0.07,
                          ),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          ext,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          formatAttachmentSize(sizeBytes),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final Widget surface;
    if (glass) {
      final topTint = Color.lerp(
        colors.surfaceContainerHigh,
        isDark ? colors.onSurface : colors.surfaceBright,
        isDark ? 0.05 : 0.38,
      )!;
      surface = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: colors.shadow.withValues(alpha: isDark ? 0.28 : 0.06),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    topTint.withValues(alpha: isDark ? 0.72 : 0.84),
                    colors.surfaceContainerHigh.withValues(
                      alpha: isDark ? 0.60 : 0.70,
                    ),
                  ],
                ),
                border: Border.all(
                  color: colors.outlineVariant.withValues(
                    alpha: isDark ? 0.38 : 0.48,
                  ),
                ),
              ),
              child: Material(type: MaterialType.transparency, child: content),
            ),
          ),
        ),
      );
    } else {
      surface = Material(
        color: isDark
            ? colors.onSurface.withValues(alpha: 0.06)
            : colors.surfaceBright.withValues(alpha: 0.76),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: colors.outlineVariant.withValues(
              alpha: isDark ? 0.38 : 0.50,
            ),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      );
    }

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: surface),
          if (onRemove != null)
            Positioned(
              top: 0,
              right: 0,
              child: AttachmentRemoveButton(
                onTap: onRemove!,
                tooltip: removeTooltip,
              ),
            ),
        ],
      ),
    );
  }
}

/// Small round × in a tile's corner. Dark disc over images, a soft neutral
/// disc on file cards. The hit area is larger than the visible disc.
class AttachmentRemoveButton extends StatelessWidget {
  const AttachmentRemoveButton({
    super.key,
    required this.onTap,
    this.tooltip = 'Remove attachment',
    this.overImage = false,
  });

  final VoidCallback onTap;
  final String tooltip;
  final bool overImage;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bg = overImage
        ? colors.inverseSurface.withValues(alpha: 0.72)
        : colors.onSurface.withValues(alpha: 0.08);
    final fg = overImage ? colors.onInverseSurface : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      label: tooltip,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Icon(Icons.close_rounded, size: 14, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens an image full screen over a dimmed page; pinch to zoom, plus a 3-dot
/// Download / Copy menu in the corner.
Future<void> showAttachmentImageViewer(BuildContext context, Uint8List bytes) {
  return showGlassDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Stack(
        alignment: Alignment.center,
        children: [
          InteractiveViewer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
          Positioned(
            right: 10,
            bottom: 10,
            child: ImageOverflowMenuButton(bytes: bytes),
          ),
        ],
      ),
    ),
  );
}

/// Opens a text file attachment in a liquid-glass dialog with copy support.
Future<void> showAttachmentTextViewer(
  BuildContext context, {
  required String title,
  required String content,
}) {
  final theme = Theme.of(context);
  return showGlassDialog(
    context: context,
    builder: (context) => GlassDialog.alert(
      icon: AppIcon(
        AppIcons.descriptionOutlined,
        color: theme.colorScheme.onSurface,
      ),
      title: Text(title),
      content: SingleChildScrollView(
        child: SelectableText(
          content,
          style: TextStyle(
            fontFamily: 'CascadiaMono',
            fontSize: 13,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton.tonal(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: content));
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('File content copied'),
                duration: Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
          child: const Text('Copy'),
        ),
      ],
    ),
  );
}
