import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/core/theme/app_theme.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_message.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_persona.dart';
import 'package:pocketllm_lite/features/chat/domain/models/skill.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/chat_provider.dart';
import 'package:pocketllm_lite/features/chat/presentation/widgets/chat_bubble.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _StubBox<T> implements Box<T> {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MemoryStorage extends StorageService {
  final ValueNotifier<Box<dynamic>> _starred =
      ValueNotifier<Box<dynamic>>(_StubBox<dynamic>());
  final Map<String, dynamic> _settings = <String, dynamic>{};

  @override
  ValueListenable<Box<dynamic>> get starredMessagesListenable => _starred;

  @override
  bool isMessageStarred(ChatMessage message) => false;

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      _settings.containsKey(key) ? _settings[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    _settings[key] = value;
  }

  @override
  List<Skill> getSkills() => [
        Skill(id: 'cook', title: 'Cook', description: '', body: ''),
      ];

  @override
  List<ChatPersona> getPersonas() => const [];
}

class _StubChatNotifier extends ChatNotifier {
  @override
  ChatState build() => ChatState(
        messages: const [],
        isGenerating: false,
        selectedModel: 'test-model',
        currentSessionId: 'sess_1',
      );
}

void main() {
  String longPrompt(int lines) => List.generate(
        lines,
        (i) => 'Line ${i + 1}: Detailed context paragraph for prompt testing.',
      ).join('\n');

  Widget buildApp(Widget child) {
    final storage = _MemoryStorage();
    return ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        chatProvider.overrideWith(_StubChatNotifier.new),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('a picture address next to a skill in your message is not loaded',
      (
    tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        ListView(
          children: [
            ChatBubble(
              message: ChatMessage(
                role: 'user',
                content: '/cook\n\n![a cat](https://tracker.example/cat.png)',
                timestamp: DateTime(2026, 12, 16, 12, 0),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<Image>(find.byType(Image))
          .where((image) => image.image is NetworkImage),
      isEmpty,
    );
    expect(find.text('Image blocked'), findsOneWidget);
  });

  testWidgets('short user messages render without Show more toggle', (
    tester,
  ) async {
    final msg = ChatMessage(
      role: 'user',
      content: 'Short question across\ntwo lines.',
      timestamp: DateTime(2026, 12, 16, 12, 0),
    );

    await tester.pumpWidget(
      buildApp(ListView(children: [ChatBubble(message: msg)])),
    );
    await tester.pumpAndSettle();

    expect(find.text('Short question across\ntwo lines.'), findsOneWidget);
    expect(find.text('Show more'), findsNothing);
    expect(find.text('Show less'), findsNothing);
  });

  testWidgets(
    'long user message starts collapsed with fade + Show more, toggles to Show less, and keeps Copy/Star/Edit reachable both collapsed and expanded',
    (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      final fullText = longPrompt(45);
      final msg = ChatMessage(
        role: 'user',
        content: fullText,
        timestamp: DateTime(2026, 12, 16, 12, 0),
      );

      await tester.pumpWidget(
        buildApp(ListView(children: [ChatBubble(message: msg)])),
      );
      await tester.pumpAndSettle();

      // Collapsed initially with fade mask and "Show more".
      expect(find.text('Show more'), findsOneWidget);
      expect(find.byType(ShaderMask), findsOneWidget);
      final collapsedHeight = tester.getSize(find.byType(ChatBubble)).height;
      expect(collapsedHeight, lessThan(420));

      // Tap collapsed bubble -> focus overlay shows Copy/Star/Edit on-screen
      // and Copy copies full text.
      await tester.tapAt(
        tester.getTopLeft(find.byType(ChatBubble)) + const Offset(120, 40),
      );
      await tester.pumpAndSettle();

      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Star'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      final collapsedCopyRect = tester.getRect(find.text('Copy'));
      expect(collapsedCopyRect.bottom, lessThanOrEqualTo(700));

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(copiedText, fullText);

      // Expand the bubble via "Show more" -> height grows and label flips to "Show less".
      await tester.tap(find.text('Show more'));
      await tester.pumpAndSettle();

      expect(find.text('Show less'), findsOneWidget);
      expect(find.text('Show more'), findsNothing);
      final expandedHeight = tester.getSize(find.byType(ChatBubble)).height;
      expect(expandedHeight, greaterThan(collapsedHeight + 400));

      // Tap the expanded (taller-than-screen) bubble -> action row must STILL
      // stay completely on-screen and copy the full text.
      copiedText = null;
      await tester.tapAt(const Offset(200, 120));
      await tester.pumpAndSettle();

      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Star'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      final expandedCopyRect = tester.getRect(find.text('Copy'));
      expect(expandedCopyRect.top, greaterThanOrEqualTo(0));
      expect(expandedCopyRect.bottom, lessThanOrEqualTo(700));

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(copiedText, fullText);

      // Dismiss the "Copied to clipboard" snackbar, then scroll to "Show less".
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Show less'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show less'));
      await tester.pumpAndSettle();
      expect(find.text('Show more'), findsOneWidget);
    },
  );
}
