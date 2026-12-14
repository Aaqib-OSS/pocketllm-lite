import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/core/presets/performance_preset.dart';
import 'package:pocketllm_lite/services/context_budget_manager.dart';
import 'package:pocketllm_lite/services/generation_pipeline.dart';
import 'package:pocketllm_lite/services/inference_service.dart';
import 'package:pocketllm_lite/services/mcp_client_service.dart';
import 'package:pocketllm_lite/services/network_policy_service.dart';
import 'package:pocketllm_lite/services/storage_service.dart';
import 'package:pocketllm_lite/services/tool_calling_service.dart';
import 'package:pocketllm_lite/services/tool_permission_store.dart';
import 'package:pocketllm_lite/services/tool_selector.dart';

class _MemStorage extends StorageService {
  final Map<String, dynamic> settings = {};

  @override
  dynamic getSetting(String key, {dynamic defaultValue}) =>
      settings.containsKey(key) ? settings[key] : defaultValue;

  @override
  Future<void> saveSetting(String key, dynamic value) async {
    settings[key] = value;
  }
}

class _ScriptedInference implements InferenceService {
  final List<String> replies;
  final List<ChatRequest> requests = [];
  int _index = 0;

  _ScriptedInference(this.replies);

  @override
  Stream<ChatToken> chatStream(ChatRequest request) async* {
    requests.add(request);
    final text = _index < replies.length ? replies[_index++] : 'Done.';
    yield ChatToken(text: text);
  }

  @override
  Future<InferenceMetrics> getMetrics() async =>
      const InferenceMetrics(completionTokens: 8);

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<LLMModel>> listModels() async => const [];

  @override
  Future<void> loadModel(String modelId,
      {ProgressCallback? onProgress}) async {}

  @override
  Future<void> unloadModel(String modelId) async {}

  @override
  Future<List<double>> generateEmbeddings(String text, String modelId) async =>
      const [1, 0];
}

ToolDefinition _mcpTool(
  String server,
  String tool,
  String description, {
  Map<String, dynamic>? parameters,
  bool requiresNetwork = true,
  bool requiresConfirmation = false,
  Future<String> Function(Map<String, dynamic> args)? handler,
}) {
  final name = 'mcp__${server}__$tool';
  return ToolDefinition(
    name: name,
    description: '[MCP: $server] $description',
    parameters: parameters ??
        const {
          'type': 'object',
          'properties': {
            'query': {'type': 'string'},
          },
        },
    requiresNetwork: requiresNetwork,
    requiresConfirmation: requiresConfirmation,
    networkHost: 'mcp.example.com',
    handler: handler ?? (args) async => jsonEncode({'ran': name, 'args': args}),
  );
}

List<ToolDefinition> _sampleMcpSuite() => [
      _mcpTool(
        'github',
        'create_pull_request',
        'Open a new pull request on a GitHub repository.',
      ),
      _mcpTool(
        'github',
        'listIssues',
        'List open issues and bug reports for a GitHub repository.',
      ),
      _mcpTool(
        'github',
        'merge_pr',
        'Merge an approved GitHub pull request into main.',
      ),
      _mcpTool(
        'home',
        'toggle_light',
        'Turn bedroom or living room smart lights on or off.',
      ),
      _mcpTool(
        'home',
        'set_thermostat',
        'Adjust the house thermostat heating temperature.',
      ),
      _mcpTool(
        'slack',
        'post_message',
        'Send a message to a Slack team channel.',
      ),
      _mcpTool(
        'jira',
        'create_ticket',
        'Create a sprint ticket in Jira project tracker.',
      ),
      _mcpTool(
        'stripe',
        'list_invoices',
        'Fetch billing invoices and payment receipts from Stripe.',
      ),
      _mcpTool(
        'spotify',
        'play_track',
        'Play a song or playlist on Spotify.',
      ),
      _mcpTool(
        'weather',
        'get_forecast',
        'Get hourly rain and wind weather forecast.',
      ),
    ];

void main() {
  group('ToolSelector', () {
    const selector = ToolSelector();

    test('picks matching MCP tools for sample prompts and keeps core tools',
        () {
      final tools = ToolCallingService();
      for (final def in _sampleMcpSuite()) {
        tools.registerTool(def);
      }
      final allowed = {
        'calculator',
        for (final def in _sampleMcpSuite()) def.name,
      };

      final githubResult = selector.select(
        availableTools: tools.getAvailableTools(),
        query: 'Please open a GitHub pull request for this fix',
        allowedTools: allowed,
      );
      expect(githubResult.onDemandActive, isTrue);
      expect(githubResult.selectedTools, contains('calculator'));
      expect(
        githubResult.selectedTools,
        contains('mcp__github__create_pull_request'),
      );
      expect(
        githubResult.selectedTools,
        isNot(contains('mcp__spotify__play_track')),
      );
      expect(githubResult.includesFindTools, isTrue);
      expect(githubResult.selectedTools, contains(ToolSelector.findToolsName));
      expect(githubResult.deferredMcpTools, isNotEmpty);

      final homeResult = selector.select(
        availableTools: tools.getAvailableTools(),
        query: 'Turn off the living room lights',
        allowedTools: allowed,
      );
      expect(homeResult.selectedTools, contains('mcp__home__toggle_light'));
      expect(
        homeResult.selectedTools,
        isNot(contains('mcp__stripe__list_invoices')),
      );

      // camelCase tool names match natural-language prompts too.
      final camelResult = selector.select(
        availableTools: tools.getAvailableTools(),
        query: 'list issues in github',
        allowedTools: allowed,
      );
      expect(camelResult.selectedTools, contains('mcp__github__listIssues'));
    });

    test('caps selected MCP tools at 6 in Standard and 3 in Lite', () {
      final manyGithub = [
        for (var i = 0; i < 10; i++)
          _mcpTool(
            'github',
            'repo_action_$i',
            'Manage GitHub repository workflow task $i.',
          ),
      ];

      final standard = selector.select(
        availableTools: manyGithub,
        query: 'github repository workflow',
        performancePreset: PerformancePreset.standard,
      );
      final standardMcp =
          standard.selectedTools.where(ToolSelector.isMcpTool).toList();
      expect(standardMcp, hasLength(6));
      expect(standard.deferredMcpTools, hasLength(4));
      expect(standard.includesFindTools, isTrue);

      final lite = selector.select(
        availableTools: manyGithub,
        query: 'github repository workflow',
        performancePreset: PerformancePreset.lite,
      );
      final liteMcp = lite.selectedTools.where(ToolSelector.isMcpTool).toList();
      expect(liteMcp, hasLength(3));
      expect(lite.deferredMcpTools, hasLength(7));
    });

    test('pinned tools are always included when permitted', () {
      final suite = _sampleMcpSuite();
      final result = selector.select(
        availableTools: suite,
        query: 'hello world unrelated prompt',
        pinnedTools: const {'mcp__stripe__list_invoices'},
      );
      expect(result.selectedTools, contains('mcp__stripe__list_invoices'));
      expect(result.deferredMcpTools,
          isNot(contains('mcp__stripe__list_invoices')));
      expect(result.includesFindTools, isTrue);
    });

    test('off switch restores all permitted tools without find_tools', () {
      final suite = _sampleMcpSuite();
      final result = selector.select(
        availableTools: suite,
        query: 'Turn off the lights',
        onDemandEnabled: false,
      );
      expect(result.onDemandActive, isFalse);
      expect(result.includesFindTools, isFalse);
      expect(result.deferredMcpTools, isEmpty);
      expect(
        result.selectedTools,
        equals([for (final t in suite) t.name]..sort()),
      );
    });

    test('schema order is strictly sorted and independent of input order', () {
      final suite = _sampleMcpSuite();
      final reversed = suite.reversed.toList();

      final forwardResult = selector.select(
        availableTools: suite,
        query: 'github pull request and issues',
        pinnedTools: const {'mcp__weather__get_forecast'},
      );
      final reversedResult = selector.select(
        availableTools: reversed,
        query: 'github pull request and issues',
        pinnedTools: const {'mcp__weather__get_forecast'},
      );

      expect(forwardResult.selectedTools, equals(reversedResult.selectedTools));
      final sortedCopy = [...forwardResult.selectedTools]..sort();
      expect(forwardResult.selectedTools, equals(sortedCopy));
    });

    test('Strict Offline and disabled policy block MCP tools even if pinned',
        () {
      final suite = _sampleMcpSuite();

      final offlineResult = selector.select(
        availableTools: suite,
        query: 'github pull request',
        pinnedTools: const {'mcp__github__create_pull_request'},
        strictOffline: true,
      );
      expect(offlineResult.eligibleMcpTools, isEmpty);
      expect(offlineResult.selectedTools, isEmpty);
      expect(offlineResult.includesFindTools, isFalse);

      final policyResult = selector.select(
        availableTools: suite,
        query: 'github pull request',
        pinnedTools: const {'mcp__github__create_pull_request'},
        policyResolver: (tool) =>
            tool.name == 'mcp__github__create_pull_request'
                ? ToolExecutionPolicy.disabled
                : ToolExecutionPolicy.autoRun,
      );
      expect(
        policyResult.eligibleMcpTools,
        isNot(contains('mcp__github__create_pull_request')),
      );
      expect(
        policyResult.selectedTools,
        isNot(contains('mcp__github__create_pull_request')),
      );
    });

    test('estimates positive token savings when MCP tools are deferred', () {
      final service = ToolCallingService();
      for (final def in _sampleMcpSuite()) {
        service.registerTool(def);
      }
      final allowed = {
        'calculator',
        for (final def in _sampleMcpSuite()) def.name,
      };
      final onResult = selector.selectWithTokenEstimate(
        availableTools: service.getAvailableTools(),
        toolService: service,
        budgetManager: ContextBudgetManager(),
        query: 'Turn on the bedroom lights',
        allowedTools: allowed,
        onDemandEnabled: true,
      );
      expect(onResult.fullToolTokens, greaterThan(onResult.selectedToolTokens));
      expect(onResult.tokensSaved, greaterThan(0));

      final offResult = selector.selectWithTokenEstimate(
        availableTools: service.getAvailableTools(),
        toolService: service,
        budgetManager: ContextBudgetManager(),
        query: 'Turn on the bedroom lights',
        allowedTools: allowed,
        onDemandEnabled: false,
      );
      expect(offResult.tokensSaved, 0);
    });
  });

  group('McpToolServerConfig pinnedTools persistence', () {
    test('round-trips pinnedTools and loads old configs without pinnedTools',
        () {
      final legacy = McpToolServerConfig.fromJson({
        'id': 'srv1',
        'name': 'GitHub',
        'url': 'https://mcp.example.com/mcp',
        'cachedTools': [
          {
            'toolName': 'create_issue',
            'description': 'Create an issue',
          },
        ],
      });
      expect(legacy.pinnedTools, isEmpty);
      expect(legacy.pinnedRegisteredToolIds, isEmpty);

      final updated = legacy.copyWith(pinnedTools: const ['create_issue']);
      final decoded = McpToolServerConfig.fromJson(updated.toJson());
      expect(decoded.pinnedTools, ['create_issue']);
      expect(decoded.pinnedRegisteredToolIds, {'mcp__srv1__create_issue'});
    });
  });

  group('ToolPermissionStore on-demand setting', () {
    test('defaults to true and persists false/true cleanly', () async {
      final storage = _MemStorage();
      final store = ToolPermissionStore(storage);
      expect(store.isOnDemandToolsEnabled, isTrue);

      await store.setOnDemandToolsEnabled(false);
      expect(store.isOnDemandToolsEnabled, isFalse);

      await store.setOnDemandToolsEnabled(true);
      expect(store.isOnDemandToolsEnabled, isTrue);
    });
  });

  group('GenerationPipeline on-demand discovery & find_tools', () {
    test(
        'find_tools reveals matching MCP tool and appends schema prefix-stably',
        () async {
      var stripeRan = false;
      final policy = NetworkPolicyService.test();
      final toolService = ToolCallingService(networkPolicy: policy);
      for (final def in _sampleMcpSuite()) {
        if (def.name == 'mcp__stripe__list_invoices') {
          toolService.registerTool(
            _mcpTool(
              'stripe',
              'list_invoices',
              'Fetch billing invoices and payment receipts from Stripe.',
              handler: (_) async {
                stripeRan = true;
                return jsonEncode({'invoices': 2});
              },
            ),
          );
        } else {
          toolService.registerTool(def);
        }
      }

      // Prompt initially matches home lights, NOT Stripe invoices.
      // Round 0: model calls find_tools(query: "stripe billing invoices")
      // Round 1: model calls newly revealed mcp__stripe__list_invoices
      // Round 2: model returns final answer
      final backend = _ScriptedInference([
        '{"tool":"find_tools","arguments":{"query":"stripe billing invoices"}}',
        '{"tool":"mcp__stripe__list_invoices","arguments":{}}',
        'You have 2 Stripe invoices.',
      ]);

      ToolSelectionResult? capturedSelection;
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        toolService: toolService,
        networkPolicy: policy,
      );

      final allowed = {
        'calculator',
        for (final def in _sampleMcpSuite()) def.name,
      };
      final result = await pipeline.complete(
        const ChatRequest(
          modelId: 'local-gguf',
          messages: [
            ChatRequestMessage(
              role: 'user',
              content: 'Turn off the bedroom lights and check something else',
            ),
          ],
        ),
        options: GenerationOptions(
          enableMemory: false,
          enableTools: true,
          allowedTools: allowed,
          onDemandTools: true,
          onToolSelection: (s) => capturedSelection = s,
        ),
      );

      expect(result.text, 'You have 2 Stripe invoices.');
      expect(stripeRan, isTrue);
      expect(capturedSelection, isNotNull);
      expect(capturedSelection!.tokensSaved, greaterThan(0));
      expect(backend.requests, hasLength(3));

      final round0Names = backend.requests[0].tools.map((t) => t.name).toList();
      final round1Names = backend.requests[1].tools.map((t) => t.name).toList();

      // Round 0 did not include Stripe, did include find_tools and home light.
      expect(round0Names, contains('find_tools'));
      expect(round0Names, contains('mcp__home__toggle_light'));
      expect(round0Names, isNot(contains('mcp__stripe__list_invoices')));
      expect(round0Names, equals([...round0Names]..sort()));

      // Round 1 keeps the EXACT round-0 prefix intact (KV cache stability)
      // and appends the newly discovered Stripe tool at the end.
      expect(
          round1Names.take(round0Names.length).toList(), equals(round0Names));
      expect(round1Names.last, 'mcp__stripe__list_invoices');

      // System prompt stayed byte-identical across all rounds of the turn.
      expect(
        backend.requests[1].systemPrompt,
        equals(backend.requests[0].systemPrompt),
      );
      expect(
        backend.requests[2].systemPrompt,
        equals(backend.requests[0].systemPrompt),
      );
    });

    test('find_tools works identically in stream() mode', () async {
      final policy = NetworkPolicyService.test();
      final toolService = ToolCallingService(networkPolicy: policy);
      for (final def in _sampleMcpSuite()) {
        toolService.registerTool(def);
      }

      final backend = _ScriptedInference([
        '{"tool":"find_tools","arguments":{"query":"jira sprint ticket"}}',
        '{"tool":"mcp__jira__create_ticket","arguments":{"query":"fix"}}',
        'Created the Jira ticket.',
      ]);
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        toolService: toolService,
        networkPolicy: policy,
      );

      final allowed = {
        for (final def in _sampleMcpSuite()) def.name,
      };
      final chunks = <String>[];
      await for (final token in pipeline.stream(
        const ChatRequest(
          modelId: 'local-gguf',
          messages: [
            ChatRequestMessage(role: 'user', content: 'Help me organize work'),
          ],
        ),
        options: GenerationOptions(
          enableMemory: false,
          enableTools: true,
          allowedTools: allowed,
          onDemandTools: true,
        ),
      )) {
        chunks.add(token.text);
      }

      expect(chunks.join(), 'Created the Jira ticket.');
      expect(backend.requests, hasLength(3));
      expect(
        backend.requests[1].tools.map((t) => t.name),
        contains('mcp__jira__create_ticket'),
      );
    });

    test(
        'find_tools cannot reveal disabled tools, out-of-session tools, or tools blocked by Strict Offline',
        () async {
      final storage = _MemStorage();
      final policy = NetworkPolicyService.test()..init(storage);
      final toolService = ToolCallingService(networkPolicy: policy);
      for (final def in _sampleMcpSuite()) {
        toolService.registerTool(def);
      }

      // 1) Tool disabled via toolPolicyResolver + tool excluded from allowedTools.
      final backend1 = _ScriptedInference([
        '{"tool":"find_tools","arguments":{"query":"stripe invoices"}}',
        '{"tool":"find_tools","arguments":{"query":"spotify play song"}}',
        'Not available.',
      ]);
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend1,
        toolService: toolService,
        networkPolicy: policy,
      );

      // Spotify is omitted from allowedTools; Stripe is disabled by policy.
      final sessionAllowed = {
        'mcp__github__create_pull_request',
        'mcp__home__toggle_light',
        'mcp__stripe__list_invoices',
      };
      final res1 = await pipeline.complete(
        const ChatRequest(
          modelId: 'local-gguf',
          messages: [
            ChatRequestMessage(role: 'user', content: 'general task'),
          ],
        ),
        options: GenerationOptions(
          enableMemory: false,
          enableTools: true,
          allowedTools: sessionAllowed,
          onDemandTools: true,
          toolPolicyResolver: (tool) =>
              tool.name == 'mcp__stripe__list_invoices'
                  ? ToolExecutionPolicy.disabled
                  : ToolExecutionPolicy.autoRun,
        ),
      );

      expect(res1.toolResults, hasLength(2));
      for (final tr in res1.toolResults) {
        final decoded = jsonDecode(tr.output!) as Map<String, dynamic>;
        expect(decoded['tools'], isEmpty);
        expect(decoded['added_tools'], isEmpty);
      }
      expect(
        backend1.requests.last.tools.map((t) => t.name),
        isNot(contains('mcp__stripe__list_invoices')),
      );
      expect(
        backend1.requests.last.tools.map((t) => t.name),
        isNot(contains('mcp__spotify__play_track')),
      );

      // 2) Strict Offline blocks all network MCP tools from initial selection
      // and prevents find_tools from even being exposed or revealing them.
      await storage.saveSetting(AppConstants.strictOfflineModeKey, true);
      final backend2 = _ScriptedInference([
        '{"tool":"find_tools","arguments":{"query":"github"}}',
        'Offline.',
      ]);
      final pipeline2 = GenerationPipeline(
        resolveInference: (_) async => backend2,
        toolService: toolService,
        networkPolicy: policy,
      );
      final res2 = await pipeline2.complete(
        const ChatRequest(
          modelId: 'local-gguf',
          messages: [
            ChatRequestMessage(role: 'user', content: 'github pull request'),
          ],
        ),
        options: GenerationOptions(
          enableMemory: false,
          enableTools: true,
          allowedTools: {'calculator', ...sessionAllowed},
          onDemandTools: true,
        ),
      );
      expect(
        backend2.requests.first.tools.map((t) => t.name),
        equals(['calculator']),
      );
      expect(res2.toolResults.single.success, isFalse);
      expect(res2.toolResults.single.blockedByPolicy, isTrue);
    });

    test(
        'off switch sends all permitted MCP tools and does not expose find_tools',
        () async {
      final policy = NetworkPolicyService.test();
      final toolService = ToolCallingService(networkPolicy: policy);
      for (final def in _sampleMcpSuite()) {
        toolService.registerTool(def);
      }
      final backend = _ScriptedInference(['All tools visible.']);
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        toolService: toolService,
        networkPolicy: policy,
      );
      final allowed = {
        'calculator',
        for (final def in _sampleMcpSuite()) def.name,
      };

      final prepared = await pipeline.prepare(
        const ChatRequest(
          modelId: 'local-gguf',
          messages: [
            ChatRequestMessage(role: 'user', content: 'unrelated chat'),
          ],
        ),
        options: GenerationOptions(
          enableMemory: false,
          enableTools: true,
          allowedTools: allowed,
          onDemandTools: false,
        ),
      );

      final names = prepared.request.tools.map((t) => t.name).toList();
      expect(names, isNot(contains(ToolSelector.findToolsName)));
      expect(names, equals(allowed.toList()..sort()));
      expect(prepared.toolSelection?.tokensSaved, 0);
    });

    test('keeps the 5-iteration tool limit when find_tools loops repeatedly',
        () async {
      final policy = NetworkPolicyService.test();
      final toolService = ToolCallingService(networkPolicy: policy);
      for (final def in _sampleMcpSuite()) {
        toolService.registerTool(def);
      }

      // 6 consecutive tool calls exceed default maxToolRounds == 5.
      final backend = _ScriptedInference(
        List.filled(
          7,
          '{"tool":"find_tools","arguments":{"query":"github"}}',
        ),
      );
      final pipeline = GenerationPipeline(
        resolveInference: (_) async => backend,
        toolService: toolService,
        networkPolicy: policy,
      );

      await expectLater(
        pipeline.complete(
          const ChatRequest(
            modelId: 'local-gguf',
            messages: [
              ChatRequestMessage(role: 'user', content: 'general task'),
            ],
          ),
          options: GenerationOptions(
            enableMemory: false,
            enableTools: true,
            allowedTools: {for (final def in _sampleMcpSuite()) def.name},
            onDemandTools: true,
          ),
        ),
        throwsA(
          isA<AgentLoopLimitError>().having((e) => e.limit, 'limit', 5),
        ),
      );
    });
  });
}
