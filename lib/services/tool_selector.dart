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
    final corpusByName = <String, List<String>>{
      for (final tool in corpusTools)
        tool.name: _tokenizeForSearch(searchableText(tool)),
    };
    final corpusDocs = corpusByName.values.toList(growable: false);
    final averageLength = corpusDocs.fold<int>(
          0,
          (sum, terms) => sum + terms.length,
        ) /
        math.max(1, corpusDocs.length);

    final scored = <({ToolDefinition tool, double score})>[];
    for (final tool in candidates) {
      final docTerms =
          corpusByName[tool.name] ?? _tokenizeForSearch(searchableText(tool));
      final score = Bm25Scorer.normalizedScore(
        queryTerms: queryTerms,
        documentTerms: docTerms,
        corpus: corpusDocs,
        averageDocumentLength: averageLength,
      );
      if (score > 0) {
        scored.add((tool: tool, score: score));
      }
    }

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
