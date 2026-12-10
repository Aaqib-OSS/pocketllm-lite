import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/core/widgets/attachment_tiles.dart';
import 'package:pocketllm_lite/core/widgets/glass_message_bubble.dart';
import 'package:pocketllm_lite/core/widgets/pulso/pulso_icon.dart';
import 'package:pocketllm_lite/core/widgets/pulso/pulso_icon_data.g.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/skill.dart';
import 'package:pocketllm_lite/features/chat/domain/models/text_file_attachment.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/chat_bubble.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/composer_plus_sheet.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

/// 1x1 transparent PNG bytes.
final Uint8List _samplePngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _StubBox<T> implements Box<T> {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _BubbleTestStorage extends StorageService {
  final ValueNotifier<Box<dynamic>> _starred =
      ValueNotifier<Box<dynamic>>(_StubBox<dynamic>());
  final Map<String, dynamic> _settings = <String, dynamic>{};

  @override
  ValueListenable<Box<dynamic>> get starredMessagesListenable => _starred;

  @override
  bool isMessageStarred(ChatMessage message) => false;

  @override
  List<Skill> getSkills() => const <Skill>[];

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      _settings.containsKey(key) ? _settings[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    _settings[key] = value;
  }
}

void main() {
  test('formatAttachmentSize and attachmentExtension format metadata cleanly',
      () {
    expect(formatAttachmentSize(512), '512 B');
    expect(formatAttachmentSize(4300), '4.2 KB');
    expect(formatAttachmentSize(24 * 1024), '24 KB');
    expect(formatAttachmentSize(15 * 1024 * 1024), '15 MB');

    expect(attachmentExtension('Blorple-SEO-Agents.md'), 'MD');
    expect(attachmentExtension('config.json'), 'JSON');
    expect(attachmentExtension('README'), 'FILE');
    expect(attachmentExtension('archive.tarball'), 'TARBA');
  });

  testWidgets('AttachmentFileTile renders badge, size, tap and remove',
      (tester) async {
    var tapped = false;
    var removed = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Center(
            child: AttachmentFileTile(
              name: 'cloud-agents-notes.md',
              sizeBytes: 4300,
              onTap: () => tapped = true,
              onRemove: () => removed = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('cloud-agents-notes.md'), findsOneWidget);
    expect(find.text('MD'), findsOneWidget);
    expect(find.text('4.2 KB'), findsOneWidget);

    await tester.tap(find.text('cloud-agents-notes.md'));
    expect(tapped, isTrue);

    await tester.tap(find.byType(AttachmentRemoveButton));
    expect(removed, isTrue);
  });

  testWidgets('AttachmentImageTile renders thumbnail and invokes callbacks',
      (tester) async {
    var tapped = false;
    var removed = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Center(
            child: AttachmentImageTile(
              bytes: _samplePngBytes,
              onTap: () => tapped = true,
              onRemove: () => removed = true,
            ),
          ),
        ),
      ),
    );

    expect(find.byType(Image), findsOneWidget);
    await tester.tap(find.byType(AttachmentRemoveButton));
    expect(removed, isTrue);

    await tester.tap(find.byType(InkWell));
    expect(tapped, isTrue);
  });

  testWidgets('showImageSourceSheet renders compact Camera & Gallery tiles',
      (tester) async {
    ImageSource? picked;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                picked = await showImageSourceSheet(
                  context: context,
                  title: 'Attach Image',
                  cameraLabel: 'Camera',
                  galleryLabel: 'Gallery',
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Attach Image'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Gallery'), findsOneWidget);

    // Side-by-side layout: Camera and Gallery share the same vertical band.
    final cameraCenter = tester.getCenter(find.text('Camera'));
    final galleryCenter = tester.getCenter(find.text('Gallery'));
    expect((cameraCenter.dy - galleryCenter.dy).abs(), lessThan(4));
    expect(cameraCenter.dx, lessThan(galleryCenter.dx));

    await tester.tap(find.text('Gallery'));
    await tester.pumpAndSettle();
    expect(picked, ImageSource.gallery);
  });

  testWidgets(
      'ChatBubble places sent images and files outside the GlassMessageBubble',
      (tester) async {
    final storage = _BubbleTestStorage();
    final msg = ChatMessage(
      role: 'user',
      content: "What's on the image?",
      timestamp: DateTime(2026, 12, 10, 15, 30),
      images: [base64Encode(_samplePngBytes)],
      attachments: [
        TextFileAttachment(
          name: 'notes.md',
          content: '# Notes',
          sizeBytes: 1024,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ChatBubble(message: msg),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpAndSettle();

    // Text sits inside the liquid-glass bubble.
    expect(find.byType(GlassMessageBubble), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(GlassMessageBubble),
        matching: find.text("What's on the image?"),
      ),
      findsOneWidget,
    );

    // File tile and image sit outside the text bubble, above it.
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(AttachmentFileTile), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(GlassMessageBubble),
        matching: find.byType(AttachmentFileTile),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(GlassMessageBubble),
        matching: find.byType(Image),
      ),
      findsNothing,
    );

    final fileTop = tester.getTopLeft(find.byType(AttachmentFileTile)).dy;
    final bubbleTop = tester.getTopLeft(find.byType(GlassMessageBubble)).dy;
    expect(fileTop, lessThan(bubbleTop));

    // Sent single image stays compact (<= 156x156) and has 3-dot Download/Copy menu.
    final imageSize = tester.getSize(find.byType(Image));
    expect(imageSize.width, lessThanOrEqualTo(156));
    expect(imageSize.height, lessThanOrEqualTo(156));
    expect(find.byType(ImageOverflowMenuButton), findsOneWidget);

    await tester.tap(find.byType(ImageOverflowMenuButton));
    await tester.pumpAndSettle();
    expect(find.text('Download'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
  });

  testWidgets(
      'PulsoIcon replays cleanly across icon name changes without ticker crash',
      (tester) async {
    final controller = PulsoIconController();
    final iconName = ValueNotifier<String>(PulsoIcons.plus);
    addTearDown(iconName.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<String>(
            valueListenable: iconName,
            builder: (_, name, __) => PulsoIcon(name, controller: controller),
          ),
        ),
      ),
    );

    controller.play();
    await tester.pump(const Duration(milliseconds: 50));

    iconName.value = PulsoIcons.send;
    await tester.pump();

    controller.play();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ChatBubble omits GlassMessageBubble when user sends attachment without text',
      (tester) async {
    final storage = _BubbleTestStorage();
    final msg = ChatMessage(
      role: 'user',
      content: '',
      timestamp: DateTime(2026, 12, 10, 15, 31),
      attachments: [
        TextFileAttachment(
          name: 'report.json',
          content: '{}',
          sizeBytes: 256,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: ChatBubble(message: msg),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AttachmentFileTile), findsOneWidget);
    expect(find.byType(GlassMessageBubble), findsNothing);
  });
}
