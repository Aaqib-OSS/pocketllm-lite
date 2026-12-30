import 'package:pocketllm_lite/design_system/design_system.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import '../../../../core/utils/image_decoder.dart';
import '../../../../core/providers.dart';
import '../../../chat/domain/models/chat_session.dart';

class MediaGalleryScreen extends ConsumerWidget {
  final String? chatId;
  final String? chatTitle;

  const MediaGalleryScreen({super.key, this.chatId, this.chatTitle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage = ref.watch(storageServiceProvider);

    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'Media Gallery',
      ),
      body: AppBarFade(
          child: ValueListenableBuilder<Box<ChatSession>>(
        valueListenable: storage.chatBoxListenable,
        builder: (context, box, _) {
          final sessions = storage.getChatSessions();
          final mediaItems = <_MediaItem>[];

          for (final session in sessions) {
            if (chatId != null && session.id != chatId) continue;
            for (final message in session.messages) {
              final images = message.images;
              if (images == null || images.isEmpty) continue;
              for (final image in images) {
                mediaItems.add(
                  _MediaItem(
                    chatId: session.id,
                    chatTitle: session.title,
                    timestamp: message.timestamp,
                    image: image,
                  ),
                );
              }
            }
          }

          if (mediaItems.isEmpty) {
            return Padding(
              padding: EdgeInsets.only(top: topInset),
              child: Center(
                child: Text(
                  'No images yet.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            );
          }

          return GridView.builder(
            padding: EdgeInsets.fromLTRB(16, topInset + 16, 16, 16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: mediaItems.length,
            itemBuilder: (context, index) {
              final item = mediaItems[index];
              return _GalleryPicture(
                key: ValueKey((item.timestamp, item.image)),
                image: item.image,
                onOpen: (bytes) => _showViewer(context, bytes, item),
              );
            },
          );
        },
      )),
    );
  }

  void _showViewer(BuildContext context, Uint8List bytes, _MediaItem item) {
    final height = MediaQuery.of(context).size.height * 0.72;
    showGlassDialog<void>(
      context: context,
      builder: (context) => GlassDialog(
        title: item.chatTitle,
        showCloseButton: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: height * 0.8,
                child: InteractiveViewer(
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              item.timestamp.toLocal().toString(),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MediaItem {
  final String chatId;
  final String chatTitle;
  final DateTime timestamp;
  final String image;

  const _MediaItem({
    required this.chatId,
    required this.chatTitle,
    required this.timestamp,
    required this.image,
  });
}

class _GalleryPicture extends StatefulWidget {
  const _GalleryPicture({super.key, required this.image, required this.onOpen});

  final String image;
  final void Function(Uint8List bytes) onOpen;

  @override
  State<_GalleryPicture> createState() => _GalleryPictureState();
}

class _GalleryPictureState extends State<_GalleryPicture> {
  late final _bytes = IsolateImageDecoder.decodeImages([widget.image]);

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _bytes,
        builder: (context, snapshot) {
          final bytes = snapshot.data?.first;
          return GestureDetector(
            onTap: bytes == null || bytes.isEmpty
                ? null
                : () => widget.onOpen(bytes),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: bytes == null
                  ? ColoredBox(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    )
                  : Image.memory(bytes, fit: BoxFit.cover, cacheWidth: 300),
            ),
          );
        },
      );
}
