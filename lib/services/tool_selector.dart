import 'dart:convert';
import 'dart:math' as math;

import '../core/presets/performance_preset.dart';
import 'bm25_scorer.dart';
import 'context_budget_manager.dart';
import 'tool_calling_service.dart';
import 'tool_permission_store.dart';

/// Result of per-turn tool selection for on-demand MCP tool discovery.
class ToolSelectionResult {
  /// Deterministic (sorted by name) tool names exposed at the start of the
  /// turn: core built-in tools + pinned MCP tools + BM25-matched MCP tools +
  /// optional `find_tools` meta-tool.
  final List<String> selectedTools;

  /// Permitted MCP tools deferred from the initial schema payload; these can
  /// be revealed mid-turn via `find_tools`.
  final List<String> deferredMcpTools;

  /// All MCP tools permitted in this session/turn (selected + deferred).
  /// `find_tools` may only search and reveal tools from this pool.
  final List<String> eligibleMcpTools;

  /// True when on-demand discovery narrowed or gated at least one permitted
  /// MCP tool in this turn.
  final bool onDemandActive;

  /// True when `find_tools` was included in [selectedTools].
  final bool includesFindTools;

  /// Estimated tokens if all permitted tools were sent without deferral.
  final int fullToolTokens;

  /// Estimated tokens for [selectedTools].
  final int selectedToolTokens;

  const ToolSelectionResult({
    required this.selectedTools,
    required this.deferredMcpTools,
    required this.eligibleMcpTools,
    required this.onDemandActive,
    required this.includesFindTools,
    this.fullToolTokens = 0,
    this.selectedToolTokens = 0,
  });

  /// Tool schema tokens saved by deferring unused MCP tools.
  int get tokensSaved => math.max(0, fullToolTokens - selectedToolTokens);

  Set<String> get selectedToolSet => selectedTools.toSet();

  ToolSelectionResult withTokenStats({
    required int fullToolTokens,
    required int selectedToolTokens,
  }) =>
      ToolSelectionResult(
        selectedTools: selectedTools,
        deferredMcpTools: deferredMcpTools,
        eligibleMcpTools: eligibleMcpTools,
        onDemandActive: onDemandActive,
        includesFindTools: includesFindTools,
        fullToolTokens: fullToolTokens,
        selectedToolTokens: selectedToolTokens,
      );
}

/// Selects a compact, deterministic set of tools per turn using the shared
/// RAG BM25 keyword scorer so small models only pay schema tokens for the MCP
/// tools the turn actually needs.
class ToolSelector {
  const ToolSelector();

  static const String findToolsName = 'find_tools';
  static const String mcpPrefix = 'mcp__';
  static const int defaultMaxMcpTools =
      PerformancePreset.standardMaxOnDemandMcpTools;
  static const int liteMaxMcpTools = PerformancePreset.liteMaxOnDemandMcpTools;

  static final RegExp _camelBoundary = RegExp(r'([a-z0-9])([A-Z])');

  /// Common English function words excluded from BM25 tool matching so prompts
  /// containing words like "a", "and", "the", or "for" do not pull in
  /// unrelated MCP tools whose descriptions share those glue words.
  static const Set<String> _stopWords = {
    'a',
    'an',
    'and',
    'are',
    'as',
    'at',
    'be',
    'by',
    'can',
    'do',
    'for',
    'from',
    'get',
    'has',
    'have',
    'how',
    'i',
    'in',
    'into',
    'is',
    'it',
    'its',
    'me',
    'my',
    'of',
    'on',
    'or',
    'our',
    'please',
    'some',
    'that',
    'the',
    'their',
    'this',
    'to',
    'up',
    'use',
    'using',
    'was',
    'we',
    'what',
    'when',
    'where',
    'which',
    'who',
    'will',
    'with',
    'you',
    'your',
  };

  /// Words that name an action, not the thing it acts on.
  static const Set<String> _actionWords = {
    'add',
    'all',
    'create',
    'data',
    'delete',
    'fetch',
    'find',
    'list',
    'make',
    'mcp',
    'move',
    'name',
    'new',
    'query',
    'read',
    'remove',
    'search',
    'set',
    'show',
    'tell',
    'tool',
    'update',
    'write',
  };

  /// Words in connector tool names that also turn up in messages about
  /// anything else. "Which Android version" is not about Notion.
  static const Set<String> _vagueWords = {
    'access',
    'change',
    'content',
    'context',
    'detail',
    'guide',
    'info',
    'item',
    'limit',
    'number',
    'result',
    'self',
    'setup',
    'status',
    'text',
    'time',
    'type',
    'version',
    'view',
  };

  static Set<String> _topicWords(String text) => {
        for (final term in _tokenizeForSearch(text))
          term.length > 3 && term.endsWith('s')
              ? term.substring(0, term.length - 1)
              : term,
      }.difference(_actionWords);

  /// Whether [message] names something in [name] (a service, a page, an
  /// issue), or at least two things in [description].
  ///
  /// A small model calls whatever it is offered, so on-device models are only
  /// offered connector tools and skills the conversation asks for.
  static bool isAskedFor(
    String message, {
    required String name,
    String description = '',
  }) {
    final words = _topicWords(message);
    return words.any(_topicWords(name).contains) ||
        words.where(_topicWords(description).contains).length > 1;
  }

  static const Set<String> _readWords = {
    'fetch',
    'find',
    'get',
    'list',
    'look',
    'open',
    'query',
    'read',
    'search',
    'show',
    'view',
  };

  static const Set<String> _writeWords = {
    'add',
    'append',
    'archive',
    'assign',
    'book',
    'change',
    'close',
    'comment',
    'create',
    'delete',
    'duplicate',
    'edit',
    'insert',
    'make',
    'merge',
    'move',
    'post',
    'remove',
    'rename',
    'reply',
    'save',
    'send',
    'set',
    'update',
    'upload',
    'write',
  };

  static List<String> _words(String text) => Bm25Scorer.tokenize(
        text.replaceAll('_', ' ').replaceAllMapped(
              _camelBoundary,
              (m) => '${m.group(1)} ${m.group(2)}',
            ),
      );

  /// Different words for the same change, as people and connectors use them.
  static const List<Set<String>> _sameChange = [
    {'add', 'book', 'create', 'make', 'save', 'write'},
    {'append', 'change', 'close', 'edit', 'rename', 'set', 'update'},
    {'archive', 'delete', 'remove'},
    {'comment', 'post', 'reply', 'send'},
  ];

  /// The connector tools an on-device model is offered for [messages] (newest
  /// first), best first and at most [limit].
  ///
  /// A small model cannot search for a tool and then call it, and every schema
  /// it reads costs seconds, so the choice is made here. A tool that changes
  /// something is only offered when a message asks for a change.
  static List<String> forOnDevice(
    List<String> messages,
    Iterable<({String id, String server, String tool, bool readOnly})> tools, {
    int limit = 2,
  }) {
    // Whether [words] name the connector, or what the tool works on.
    bool names(Set<String> words, String server, String tool) {
      final service = _topicWords(server);
      return words.any(service.contains) ||
          words.any(
            _topicWords(tool)
                .difference(service)
                .difference(_vagueWords)
                .contains,
          );
    }

    final topic = messages.where((message) {
      final words = _topicWords(message);
      return tools.any((t) => names(words, t.server, t.tool));
    }).firstOrNull;
    if (topic == null) return const [];

    // The newest message that names an action decides it, so "now create one"
    // still works after a question about pages.
    final asks = messages.take(messages.indexOf(topic) + 1).map(_words);
    final verbs = asks
            .map((w) => w.where(
                (v) => _writeWords.contains(v) || _readWords.contains(v)))
            .where((v) => v.isNotEmpty)
            .firstOrNull
            ?.toSet() ??
        const <String>{};
    final writes = verbs.any(_writeWords.contains);
    final words = _topicWords(topic);
    final wanted = {
      ...verbs,
      for (final group in _sameChange)
        if (group.any(verbs.contains)) ...group,
    };

    final ranked = <({String id, int score})>[];
    for (final t in tools) {
      final server = _topicWords(t.server);
      final things = _topicWords(t.tool).difference(server);
      if (!names(words, t.server, t.tool)) continue;
      final actions = _words(t.tool).toSet();
      final changes = actions.any(_writeWords.contains) ||
          !(t.readOnly || actions.any(_readWords.contains));
      if (changes != writes) continue;
      // Asking for a new page must never put "delete page" within reach.
      if (writes && !actions.any(wanted.contains)) continue;
      ranked.add((
        id: t.id,
        score: 4 * words.where(server.contains).length +
            // Looking something up starts with a search, whatever it is for.
            (!writes && actions.contains('search') ? 5 : 0) +
            2 * actions.where(wanted.contains).length +
            2 * words.where(things.contains).length -
            // "search" over "search-users" when nobody mentioned users.
            things.difference(words).length,
      ));
    }
    ranked.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.id.compareTo(b.id);
    });
    return [for (final entry in ranked.take(limit)) entry.id];
  }

  /// [parameters] cut to what a call needs: the required arguments, or the
  /// first few when none is required, with short descriptions.
  static Map<String, dynamic> compactParameters(
    Map<String, dynamic> parameters,
  ) {
    final props = parameters['properties'];
    if (props is! Map) return parameters;
    final required =
        (parameters['required'] as List? ?? const []).whereType<String>();
    final keep = required.isNotEmpty
        ? required.where(props.containsKey)
        : props.keys.take(3);
    return {
      ...parameters,
      'properties': {
        for (final key in keep) '$key': _shortDescriptions(props[key]),
      },
    };
  }

  static Object? _shortDescriptions(Object? node) {
    if (node is List) {
      return [for (final item in node) _shortDescriptions(item)];
    }
    if (node is! Map) return node;
    return <String, dynamic>{
      for (final MapEntry(:key, :value) in node.entries)
        '$key': key == 'description' && value is String && value.length > 80
            ? '${value.substring(0, 77)}...'
            : _shortDescriptions(value),
    };
  }

  static bool isMcpTool(String name) => name.startsWith(mcpPrefix);

  /// Meta-tool definition exposed when permitted MCP tools were deferred.
  static ToolDefinition findToolsDefinition({
    Future<String> Function(Map<String, dynamic> args)? handler,
  }) =>
      ToolDefinition(
        name: findToolsName,
        description:
            'Search available MCP tools by keyword and enable matching tools for the next step. '
            'Input: {"query": "github pull request"}',
        parameters: const {
          'type': 'object',
          'properties': {
            'query': {
              'type': 'string',
              'description': 'Keywords describing the tool or action needed',
              'minLength': 1,
              'maxLength': 200,
            },
          },
          'required': ['query'],
        },
        requiresNetwork: false,
        requiresConfirmation: false,
        riskLevel: ToolRiskLevel.low,
        deviceScope: 'local-tool-discovery',
        handler: handler ??
            (_) async => jsonEncode(const {
                  'tools': <Map<String, dynamic>>[],
                  'note': 'No additional MCP tools are available in this turn.',
                }),
      );

  /// Returns true when [tool] is a permitted MCP tool allowed under the
  /// current policy and Strict Offline state.
  static bool isEligibleMcpTool(
    ToolDefinition tool, {
    required bool strictOffline,
    ToolExecutionPolicy Function(ToolDefinition tool)? policyResolver,
  }) {
    if (!isMcpTool(tool.name)) return false;
    if (policyResolver?.call(tool) == ToolExecutionPolicy.disabled) {
      return false;
    }
    if (strictOffline && (tool.requiresNetwork || tool.isExternalHandoff)) {
      return false;
    }
    return true;
  }

  /// Prepares searchable text from a tool's name and description, splitting
  /// underscores and camelCase so BM25 matches natural user prompts.
  static String searchableText(ToolDefinition tool) {
    final stripped = tool.name.startsWith(mcpPrefix)
        ? tool.name.substring(mcpPrefix.length)
        : tool.name;
    final normalizedName = stripped
        .replaceAll('__', ' ')
        .replaceAll('_', ' ')
        .replaceAllMapped(_camelBoundary, (m) => '${m.group(1)} ${m.group(2)}');
    final normalizedDescription = tool.description.replaceAllMapped(
      _camelBoundary,
      (m) => '${m.group(1)} ${m.group(2)}',
    );
    return '$normalizedName $normalizedDescription';
  }

  static List<String> _tokenizeForSearch(String text) {
    final normalized = text
        .replaceAll('__', ' ')
        .replaceAll('_', ' ')
        .replaceAllMapped(_camelBoundary, (m) => '${m.group(1)} ${m.group(2)}');
    final raw = Bm25Scorer.tokenize(normalized);
    final filtered = raw
        .where((term) => term.length > 1 && !_stopWords.contains(term))
        .toList(growable: false);
    return filtered;
  }

  /// Picks core tools + pinned MCP tools + top BM25-matching MCP tools for a
  /// single turn.
  ///
  /// When [onDemandEnabled] is `false`, returns every candidate tool in
  /// deterministic sorted-by-name order without `find_tools`, preserving
  /// legacy behaviour identically.
  ToolSelectionResult select({
    required Iterable<ToolDefinition> availableTools,
    required String query,
    Set<String>? allowedTools,
    Set<String> pinnedTools = const {},
    bool onDemandEnabled = true,
    PerformancePreset performancePreset = PerformancePreset.standard,
    int? maxMcpTools,
    bool strictOffline = false,
    ToolExecutionPolicy Function(ToolDefinition tool)? policyResolver,
  }) {
    final candidates = <ToolDefinition>[
      for (final tool in availableTools)
        if (tool.name != findToolsName &&
            (allowedTools == null || allowedTools.contains(tool.name)))
          tool,
    ]..sort((a, b) => a.name.compareTo(b.name));

    if (!onDemandEnabled) {
      return ToolSelectionResult(
        selectedTools: [for (final tool in candidates) tool.name],
        deferredMcpTools: const [],
        eligibleMcpTools: [
          for (final tool in candidates)
            if (isMcpTool(tool.name)) tool.name,
        ],
        onDemandActive: false,
        includesFindTools: false,
      );
    }

    final coreTools = <ToolDefinition>[];
    final eligibleMcp = <ToolDefinition>[];
    for (final tool in candidates) {
      if (!isMcpTool(tool.name)) {
        coreTools.add(tool);
      } else if (isEligibleMcpTool(
        tool,
        strictOffline: strictOffline,
        policyResolver: policyResolver,
      )) {
        eligibleMcp.add(tool);
      }
    }

    if (eligibleMcp.isEmpty) {
      return ToolSelectionResult(
        selectedTools: [for (final tool in coreTools) tool.name],
        deferredMcpTools: const [],
        eligibleMcpTools: const [],
        onDemandActive: false,
        includesFindTools: false,
      );
    }

    final cap = math.max(
      0,
      maxMcpTools ?? performancePreset.maxOnDemandMcpTools,
    );

    final pinnedEligible = <ToolDefinition>[];
    final unpinnedEligible = <ToolDefinition>[];
    for (final tool in eligibleMcp) {
      if (pinnedTools.contains(tool.name)) {
        pinnedEligible.add(tool);
      } else {
        unpinnedEligible.add(tool);
      }
    }

    final remainingSlots = math.max(0, cap - pinnedEligible.length);
    final matchedUnpinned = remainingSlots > 0 && unpinnedEligible.isNotEmpty
        ? _rankWithBm25(
            query: query,
            corpusTools: eligibleMcp,
            candidates: unpinnedEligible,
            limit: remainingSlots,
          )
        : const <ToolDefinition>[];

    final selectedMcpNames = <String>{
      for (final tool in pinnedEligible) tool.name,
      for (final tool in matchedUnpinned) tool.name,
    };
    final deferredMcpNames = <String>[
      for (final tool in eligibleMcp)
        if (!selectedMcpNames.contains(tool.name)) tool.name,
    ];
    final includesFindTools = deferredMcpNames.isNotEmpty;

    final selectedNames = <String>[
      for (final tool in coreTools) tool.name,
      ...selectedMcpNames,
      if (includesFindTools) findToolsName,
    ]..sort();

    return ToolSelectionResult(
      selectedTools: List.unmodifiable(selectedNames),
      deferredMcpTools: List.unmodifiable(deferredMcpNames),
      eligibleMcpTools: List.unmodifiable([
        for (final tool in eligibleMcp) tool.name,
      ]),
      onDemandActive: true,
      includesFindTools: includesFindTools,
    );
  }

  /// Runs [select] and estimates full vs selected schema token counts so the
  /// pipeline and Context Window Packer report identical savings.
  ToolSelectionResult selectWithTokenEstimate({
    required Iterable<ToolDefinition> availableTools,
    required ToolCallingService toolService,
    required ContextBudgetManager budgetManager,
    required String query,
    String? modelId,
    bool usesNativeToolSchemas = true,
    Set<String>? allowedTools,
    Set<String> pinnedTools = const {},
    bool onDemandEnabled = true,
    PerformancePreset performancePreset = PerformancePreset.standard,
    int? maxMcpTools,
    bool strictOffline = false,
    ToolExecutionPolicy Function(ToolDefinition tool)? policyResolver,
  }) {
    final selection = select(
      availableTools: availableTools,
      query: query,
      allowedTools: allowedTools,
      pinnedTools: pinnedTools,
      onDemandEnabled: onDemandEnabled,
      performancePreset: performancePreset,
      maxMcpTools: maxMcpTools,
      strictOffline: strictOffline,
      policyResolver: policyResolver,
    );

    final selectedSet = selection.selectedToolSet;
    final selectedTokens = estimateToolTokens(
      toolService: toolService,
      budgetManager: budgetManager,
      allowedTools: selectedSet,
      usesNativeToolSchemas: usesNativeToolSchemas,
      modelId: modelId,
    );

    if (!selection.onDemandActive || selection.deferredMcpTools.isEmpty) {
      return selection.withTokenStats(
        fullToolTokens: selectedTokens,
        selectedToolTokens: selectedTokens,
      );
    }

    final fullSet = <String>{
      for (final name in selection.selectedTools)
        if (name != findToolsName) name,
      ...selection.eligibleMcpTools,
    };
    final fullTokens = estimateToolTokens(
      toolService: toolService,
      budgetManager: budgetManager,
      allowedTools: fullSet,
      usesNativeToolSchemas: usesNativeToolSchemas,
      modelId: modelId,
    );

    return selection.withTokenStats(
      fullToolTokens: fullTokens,
      selectedToolTokens: selectedTokens,
    );
  }

  /// Searches ONLY [eligibleMcpTools] (already constrained by session
  /// permissions and Strict Offline) for matches to [query].
  List<ToolDefinition> findTools({
    required String query,
    required Iterable<ToolDefinition> eligibleMcpTools,
    int maxResults = defaultMaxMcpTools,
  }) {
    final pool = eligibleMcpTools.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    if (pool.isEmpty || maxResults <= 0) return const [];
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final lower = trimmed.toLowerCase();
    if (lower == '*' || lower == 'all') {
      return pool.take(maxResults).toList(growable: false);
    }
    return _rankWithBm25(
      query: trimmed,
      corpusTools: pool,
      candidates: pool,
      limit: maxResults,
    );
  }

  List<ToolDefinition> _rankWithBm25({
    required String query,
    required List<ToolDefinition> corpusTools,
    required List<ToolDefinition> candidates,
    required int limit,
  }) {
    final queryTerms = _tokenizeForSearch(query);
    if (queryTerms.isEmpty || candidates.isEmpty || limit <= 0) {
      return const [];
    }
    final documents = [
      for (final tool in corpusTools) _tokenizeForSearch(searchableText(tool)),
    ];
    final terms = queryTerms.toSet().toList(growable: false);
    final scores = Bm25Scorer.scoreAll(
      termCount: terms.length,
      documentLengths: [for (final words in documents) words.length],
      frequency: (term, at) =>
          documents[at].where((word) => word == terms[term]).length,
    );
    final wanted = {for (final tool in candidates) tool.name};
    final scored = <({ToolDefinition tool, double score})>[
      for (var i = 0; i < corpusTools.length; i++)
        if (scores[i] > 0 && wanted.contains(corpusTools[i].name))
          (tool: corpusTools[i], score: scores[i]),
    ];

    scored.sort((left, right) {
      final byScore = right.score.compareTo(left.score);
      return byScore != 0 ? byScore : left.tool.name.compareTo(right.tool.name);
    });
    return scored
        .take(limit)
        .map((entry) => entry.tool)
        .toList(growable: false);
  }

  /// Estimates the token cost of exposing [allowedTools] to the model.
  static int estimateToolTokens({
    required ToolCallingService toolService,
    required ContextBudgetManager budgetManager,
    required Set<String>? allowedTools,
    required bool usesNativeToolSchemas,
    String? modelId,
  }) {
    if (allowedTools != null && allowedTools.isEmpty) return 0;
    if (usesNativeToolSchemas) {
      final schemas = toolService.toolSchemas(allowedTools: allowedTools);
      if (schemas.isEmpty) return 0;
      return budgetManager.estimateTokens(
            jsonEncode([
              for (final schema in schemas)
                {
                  'name': schema.name,
                  'description': schema.description,
                  'parameters': schema.parameters,
                },
            ]),
            modelId: modelId,
          ) +
          64;
    }
    final instructions = toolService.getToolSystemInstructions(
      allowedTools: allowedTools,
    );
    if (instructions.trim().isEmpty) return 0;
    return budgetManager.estimateTokens(instructions, modelId: modelId);
  }

  /// One-line description suitable for `find_tools` responses.
  static String compactOneLineDescription(String raw) {
    var text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.length > 140) {
      text = '${text.substring(0, 137)}...';
    }
    return text;
  }

  /// Compact parameter signature (e.g. `repo*, title*, body`) for `find_tools`
  /// responses so models on non-native runtimes can immediately call revealed
  /// tools.
  static String compactParameterSummary(Map<String, dynamic> parameters) {
    final props = parameters['properties'];
    if (props is! Map) return '';
    final required = (parameters['required'] as List? ?? const [])
        .whereType<String>()
        .toSet();
    final keys = props.keys.whereType<String>().toList(growable: false);
    return [
      for (final key in keys) required.contains(key) ? '$key*' : key,
    ].join(', ');
  }

  /// Formats the JSON output returned by `find_tools`.
  static String formatFindToolsOutput({
    required String query,
    required List<ToolDefinition> matches,
    required List<String> newlyAddedNames,
  }) {
    return jsonEncode({
      'query': query,
      'tools': [
        for (final tool in matches)
          {
            'name': tool.name,
            'description': compactOneLineDescription(tool.description),
            'parameters': compactParameterSummary(tool.parameters),
          },
      ],
      'added_tools': newlyAddedNames,
      if (matches.isEmpty) 'note': 'No permitted MCP tools matched "$query".',
    });
  }
}
