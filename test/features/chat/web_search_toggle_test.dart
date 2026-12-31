import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/providers.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_persona.dart';
import 'package:pocketllm_lite/features/chat/domain/models/chat_session.dart';
import 'package:pocketllm_lite/features/chat/domain/models/skill.dart';
import 'package:pocketllm_lite/features/chat/presentation/providers/chat_provider.dart';
import 'package:pocketllm_lite/services/storage_service.dart';

class _Storage extends StorageService {
  final values = <String, dynamic>{};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      values[key] ?? defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async =>
      values[key] = value;

  @override
  Future<void> deleteSetting(String key) async => values.remove(key);

  @override
  List<Skill> getSkills() => const [];

  @override
  List<ChatPersona> getPersonas() => const [];

  @override
  List<ChatSession> getChatSessions() => const [];

  @override
  ChatSession? getChatSession(String id) => null;

  @override
  Future<void> saveChatSession(ChatSession session, {bool log = true}) async {}

  @override
  Future<void> deleteChatSession(String id, {bool log = true}) async {}
}

void main() {
  test('web search toggle persists and carries into a new chat', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final storage = _Storage();
    final container = ProviderContainer(
      overrides: [storageServiceProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);

    var chat = container.read(chatProvider.notifier);
    expect(container.read(chatProvider).useWebSearch, isFalse);

    chat.toggleWebSearch();
    expect(container.read(chatProvider).useWebSearch, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(storage.values[AppConstants.webSearchEnabledKey], isTrue);

    container.invalidate(chatProvider);
    chat = container.read(chatProvider.notifier);
    expect(container.read(chatProvider).useWebSearch, isTrue);

    chat.newChat();
    expect(container.read(chatProvider).useWebSearch, isTrue);

    // A temporary chat starts without it and changes nothing for later chats.
    chat.newChat(temporary: true);
    expect(container.read(chatProvider).useWebSearch, isFalse);
    chat.toggleWebSearch();
    chat.toggleWebSearch();
    chat.newChat();
    expect(container.read(chatProvider).useWebSearch, isTrue);

    // The same when the menu turns the empty chat into a temporary one.
    chat.setTemporaryMode(true);
    expect(container.read(chatProvider).useWebSearch, isFalse);
    chat.setTemporaryMode(false);
    expect(container.read(chatProvider).useWebSearch, isTrue);
  });
}
