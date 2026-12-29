import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/tool_calling_service.dart';
import 'package:pocketllm_lite/services/tool_permission_store.dart';

class _MemStorage extends StorageService {
  final Map<String, dynamic> map = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      map[key] ?? defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async => map[key] = value;
}

void main() {
  test('runtime context defaults on and persists toggle', () async {
    final store = ToolPermissionStore(_MemStorage());
    expect(store.isRuntimeContextEnabled, isTrue);
    await store.setRuntimeContextEnabled(false);
    expect(store.isRuntimeContextEnabled, isFalse);
  });

  test('scopes tools by persona, execution policy, and Strict Offline',
      () async {
    final store = ToolPermissionStore(_MemStorage());
    await store.setPolicyFor('calculator', ToolExecutionPolicy.autoRun);
    await store.setAllowedPersonasFor('calculator', {'math_tutor'});
    await store.setToolEnabled('web_search', true);

    final forMath = store.allowedToolsForTurn(
      personaId: 'math_tutor',
      toolsEnabled: true,
      webSearchEnabled: true,
      strictOffline: false,
    );
    expect(forMath, contains('calculator'));
    expect(forMath, contains('web_search'));

    final forGeneralOffline = store.allowedToolsForTurn(
      personaId: 'general_assistant',
      toolsEnabled: true,
      webSearchEnabled: true,
      strictOffline: true,
    );
    expect(forGeneralOffline, isNot(contains('calculator')));
    expect(forGeneralOffline, isNot(contains('web_search')));
    expect(forGeneralOffline, isNot(contains('open_url')));
  });

  test('app capability switches synchronize linked tool toggles', () async {
    final store = ToolPermissionStore(_MemStorage());
    expect(store.isToolEnabled('read_sms'), isFalse);
    await store.setAppCapabilityEnabled(AppCapabilityKeys.smsRead, true);
    expect(store.isToolEnabled('read_sms'), isTrue);
    await store.setAppCapabilityEnabled(AppCapabilityKeys.smsRead, false);
    expect(store.isToolEnabled('read_sms'), isFalse);
  });

  test('a chat can ask always or never, but never revive a tool that is off',
      () async {
    final store = ToolPermissionStore(_MemStorage());
    ToolDefinition tool(String name, {bool asks = false}) => ToolDefinition(
          name: name,
          description: '',
          parameters: const {'type': 'object'},
          requiresConfirmation: asks,
          handler: (_) async => '',
        );
    final notes = tool('notes', asks: true);
    const auto = ToolExecutionPolicy.autoRun;
    const ask = ToolExecutionPolicy.askBeforeRunning;
    expect(store.policyForTool(notes), ask);
    expect(store.policyForTool(notes, mode: ToolApprovalMode.never), auto);

    await store.setPolicyFor('notes', auto);
    expect(store.policyForTool(notes), auto);
    expect(store.policyForTool(notes, mode: ToolApprovalMode.ask), ask);
    // A tool that only reads does not start asking.
    expect(
      store.policyForTool(tool('calculator'), mode: ToolApprovalMode.ask),
      auto,
    );

    await store.setPolicyFor('notes', ToolExecutionPolicy.disabled);
    for (final mode in ToolApprovalMode.values) {
      expect(
        store.policyForTool(notes, mode: mode),
        ToolExecutionPolicy.disabled,
      );
    }
  });
}
