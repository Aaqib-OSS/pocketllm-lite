// ignore_for_file: deprecated_member_use

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../services/inference_service.dart';
import '../../../../services/compatibility_report.dart';
import '../../../../services/device_spec_service.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../chat/presentation/providers/models_provider.dart';

class BenchmarkRun {
  final String id;
  final String modelName;
  final DateTime timestamp;
  final int timeToFirstTokenMs;
  final double tokensPerSecond;
  final int totalTokens;
  final int totalTimeMs;
  final String promptType;
  final String backend;
  final String deviceArchitecture;
  final String? thermalState;
  final bool tokenCountsEstimated;

  BenchmarkRun({
    required this.id,
    required this.modelName,
    required this.timestamp,
    required this.timeToFirstTokenMs,
    required this.tokensPerSecond,
    required this.totalTokens,
    required this.totalTimeMs,
    required this.promptType,
    required this.backend,
    required this.deviceArchitecture,
    required this.thermalState,
    required this.tokenCountsEstimated,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'modelName': modelName,
        'timestamp': timestamp.toIso8601String(),
        'timeToFirstTokenMs': timeToFirstTokenMs,
        'tokensPerSecond': tokensPerSecond,
        'totalTokens': totalTokens,
        'totalTimeMs': totalTimeMs,
        'promptType': promptType,
        'backend': backend,
        'deviceArchitecture': deviceArchitecture,
        'thermalState': thermalState,
        'tokenCountsEstimated': tokenCountsEstimated,
      };

  factory BenchmarkRun.fromJson(Map<String, dynamic> json) => BenchmarkRun(
        id: json['id'] as String,
        modelName: json['modelName'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        timeToFirstTokenMs: (json['timeToFirstTokenMs'] as num).toInt(),
        tokensPerSecond: (json['tokensPerSecond'] as num).toDouble(),
        totalTokens: (json['totalTokens'] as num).toInt(),
        totalTimeMs: (json['totalTimeMs'] as num).toInt(),
        promptType: json['promptType'] as String? ?? 'Quick Test',
        backend: json['backend'] as String? ?? 'unknown',
        deviceArchitecture:
            json['deviceArchitecture'] as String? ?? 'not recorded',
        thermalState: json['thermalState'] as String?,
        tokenCountsEstimated: json['tokenCountsEstimated'] as bool? ?? true,
      );
}

class BenchmarkState {
  final bool isRunning;
  final String status;
  final int liveTokens;
  final int liveTimeMs;
  final double liveTokensPerSecond;
  final List<BenchmarkRun> history;
  final BenchmarkRun? latestResult;

  BenchmarkState({
    this.isRunning = false,
    this.status = '',
    this.liveTokens = 0,
    this.liveTimeMs = 0,
    this.liveTokensPerSecond = 0.0,
    this.history = const [],
    this.latestResult,
  });

  BenchmarkState copyWith({
    bool? isRunning,
    String? status,
    int? liveTokens,
    int? liveTimeMs,
    double? liveTokensPerSecond,
    List<BenchmarkRun>? history,
    BenchmarkRun? latestResult,
  }) {
    return BenchmarkState(
      isRunning: isRunning ?? this.isRunning,
      status: status ?? this.status,
      liveTokens: liveTokens ?? this.liveTokens,
      liveTimeMs: liveTimeMs ?? this.liveTimeMs,
      liveTokensPerSecond: liveTokensPerSecond ?? this.liveTokensPerSecond,
      history: history ?? this.history,
      latestResult: latestResult ?? this.latestResult,
    );
  }
}

class BenchmarkNotifier extends Notifier<BenchmarkState> {
  @override
  BenchmarkState build() {
    _loadHistory();
    return BenchmarkState();
  }

  void _loadHistory() {
    final storage = ref.read(storageServiceProvider);
    final rawList = storage.getSetting('benchmark_history_runs') as List?;
    if (rawList != null) {
      try {
        final list = rawList
            .map(
              (e) => BenchmarkRun.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList();
        list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        state = state.copyWith(history: list);
      } catch (e) {
        debugPrint('Error loading benchmark history: $e');
      }
    }
  }

  Future<void> runBenchmark({
    required String prompt,
    required String promptType,
    required String modelId,
    required String backend,
  }) async {
    if (state.isRunning) return;

    state = state.copyWith(
      isRunning: true,
      status: 'Connecting to model...',
      liveTokens: 0,
      liveTimeMs: 0,
      liveTokensPerSecond: 0.0,
      latestResult: null,
    );

    final stopwatch = Stopwatch()..start();
    final inferenceFactory = ref.read(inferenceServiceFactoryProvider);

    try {
      final service = await inferenceFactory.chooseForModel(modelId);
      state = state.copyWith(status: 'Running test prompt (measuring TTFT)...');

      final request = ChatRequest(
        modelId: modelId,
        messages: [ChatRequestMessage(role: 'user', content: prompt)],
        temperature: 0.2, // Low for consistency
        topP: 0.9,
        topK: 40,
        maxTokens: 128,
      );

      final stream = service.chatStream(request);

      int? timeToFirstTokenMs;
      final buffer = StringBuffer();
      DateTime? firstTokenTime;
      final startTime = DateTime.now();

      await for (final chunk in stream) {
        final now = DateTime.now();
        if (timeToFirstTokenMs == null) {
          firstTokenTime = now;
          timeToFirstTokenMs = now.difference(startTime).inMilliseconds;
          state = state.copyWith(status: 'Generating tokens...');
        }

        buffer.write(chunk.text);

        final elapsedSinceFirst =
            now.difference(firstTokenTime!).inMilliseconds;
        final words = RegExp(r'\S+').allMatches(buffer.toString()).length;
        final tokens = (words * 1.3).ceil();

        double tps = 0.0;
        if (elapsedSinceFirst > 0) {
          tps = (tokens / (elapsedSinceFirst / 1000.0));
        }

        state = state.copyWith(
          liveTokens: tokens,
          liveTimeMs: now.difference(startTime).inMilliseconds,
          liveTokensPerSecond: tps,
        );
      }

      stopwatch.stop();
      final totalTimeMs = stopwatch.elapsedMilliseconds;
      final words = RegExp(r'\S+').allMatches(buffer.toString()).length;
      final fallbackTokens = (words * 1.3).ceil();
      final metrics = await service.getMetrics();
      final totalTokens = metrics.completionTokens > 0
          ? metrics.completionTokens
          : fallbackTokens;

      final genTimeMs = totalTimeMs - (timeToFirstTokenMs ?? 0);
      final finalTps = metrics.tokensPerSecond > 0
          ? metrics.tokensPerSecond
          : genTimeMs > 0
              ? (totalTokens / (genTimeMs / 1000.0))
              : 0.0;
      final device = await DeviceSpecService().getHardwareProfile();

      final result = BenchmarkRun(
        id: const Uuid().v4(),
        modelName: modelId,
        timestamp: DateTime.now(),
        timeToFirstTokenMs: timeToFirstTokenMs ?? totalTimeMs,
        tokensPerSecond: finalTps,
        totalTokens: totalTokens,
        totalTimeMs: totalTimeMs,
        promptType: promptType,
        backend: backend,
        deviceArchitecture: device.cpuArchitecture,
        thermalState: device.thermalState,
        tokenCountsEstimated:
            metrics.completionTokens <= 0 || metrics.tokenCountsEstimated,
      );

      final updatedHistory = [result, ...state.history];

      final storage = ref.read(storageServiceProvider);
      await storage.saveSetting(
        'benchmark_history_runs',
        updatedHistory.map((e) => e.toJson()).toList(),
      );

      state = state.copyWith(
        isRunning: false,
        status: 'Completed!',
        history: updatedHistory,
        latestResult: result,
      );
    } catch (e) {
      state = state.copyWith(
        isRunning: false,
        status: 'Error: ${e.toString()}',
      );
    }
  }

  Future<void> clearHistory() async {
    final storage = ref.read(storageServiceProvider);
    await storage.saveSetting('benchmark_history_runs', []);
    state = state.copyWith(history: [], latestResult: null);
  }
}

final benchmarkProvider = NotifierProvider<BenchmarkNotifier, BenchmarkState>(
  BenchmarkNotifier.new,
);

class BenchmarkScreen extends ConsumerStatefulWidget {
  const BenchmarkScreen({super.key});

  @override
  ConsumerState<BenchmarkScreen> createState() => _BenchmarkScreenState();
}

class _BenchmarkScreenState extends ConsumerState<BenchmarkScreen> {
  String _selectedPromptType = 'Quick Test';
  String? _selectedModelId;
  final TextEditingController _customPromptController = TextEditingController(
    text: 'Briefly write a three-word motto for an AI program.',
  );

  final Map<String, String> _prompts = {
    'Quick Test': 'Briefly explain the word "Pocket" in one short sentence.',
    'Complex Reasoning':
        'A box contains 3 red balls and 7 blue balls. If you draw 2 balls without replacement, what is the probability that both are red? Explain step-by-step.',
  };

  @override
  void dispose() {
    _customPromptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(benchmarkProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final storage = ref.watch(storageServiceProvider);
    final currentModel =
        storage.getSetting(AppConstants.defaultModelKey) ?? 'llama3';

    final modelsAsync = ref.watch(unifiedModelsProvider);
    final availableModels = modelsAsync.value ?? [];
    if (_selectedModelId == null && availableModels.isNotEmpty) {
      final hasDefault = availableModels.any((m) => m.id == currentModel);
      _selectedModelId = hasDefault ? currentModel : availableModels.first.id;
    }

    // Calculate comparative metrics compared to average
    double averageTps = 0.0;
    if (state.history.isNotEmpty) {
      final total = state.history.fold<double>(
        0.0,
        (acc, run) => acc + run.tokensPerSecond,
      );
      averageTps = total / state.history.length;
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'Performance Benchmark',
        onBack: () => context.pop(),
        actions: [
          if ((state.latestResult != null || state.history.isNotEmpty) &&
              !state.isRunning)
            AppIconButton(
              icon: const AppIconSpec(LucideIcons.share2),
              size: 19,
              tooltip: 'Share Benchmark Result',
              onPressed: () {
                final run = state.latestResult ?? state.history.first;
                final summary = 'Blorple On-Device Benchmark\n'
                    'Model: ${run.modelName}\n'
                    'Backend: ${run.backend}\n'
                    'Decode speed: ${run.tokensPerSecond.toStringAsFixed(1)} tok/s\n'
                    'Time to first token: ${run.timeToFirstTokenMs} ms\n'
                    'Tokens: ${run.totalTokens} in ${(run.totalTimeMs / 1000).toStringAsFixed(2)}s\n'
                    'Architecture: ${run.deviceArchitecture}'
                    '${run.thermalState != null ? ' · Thermal: ${run.thermalState}' : ''}';
                SharePlus.instance.share(
                  ShareParams(
                    text: summary,
                    subject: 'Blorple Benchmark · ${run.modelName}',
                  ),
                );
              },
            ),
          if (state.history.isNotEmpty && !state.isRunning)
            AppIconButton(
              icon: AppIcons.deleteSweepOutlined,
              size: 19,
              tooltip: 'Clear History',
              onPressed: () async {
                final confirm = await showGlassDialog<bool>(
                  context: context,
                  builder: (ctx) => GlassDialog.alert(
                    title: const Text('Clear Benchmark History?'),
                    content: const Text(
                      'This will delete all past local performance logs.',
                    ),
                    actions: [
                      PocketActionButton(
                        label: 'Cancel',
                        variant: PocketButtonVariant.secondary,
                        onPressed: () => Navigator.pop(ctx, false),
                      ),
                      PocketActionButton(
                        label: 'Clear',
                        variant: PocketButtonVariant.danger,
                        onPressed: () => Navigator.pop(ctx, true),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  ref.read(benchmarkProvider.notifier).clearHistory();
                }
              },
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16.0,
          LiquidGlassDetachedAppBar.bodyInset(context) + 16.0,
          16.0,
          16.0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Model Selection card
            Text(
              'Benchmark Target Model',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            modelsAsync.when(
              data: (models) {
                if (models.isEmpty) {
                  return GlassPanel(
                    radius: 22,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          const LiquidGlassIconBadge(
                            icon: Icons.error_outline_rounded,
                            tone: GlassIconTone.destructive,
                            size: 38,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'No models downloaded or connected. Go to the Catalog to download a model or start Ollama to perform a benchmark.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                // Re-sync _selectedModelId if it's not valid
                if (_selectedModelId == null ||
                    !models.any((m) => m.id == _selectedModelId)) {
                  _selectedModelId = models.first.id;
                }

                final selectedModel =
                    models.firstWhere((m) => m.id == _selectedModelId);

                return GlassPanel(
                  radius: 22,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const LiquidGlassIconBadge(
                              icon: Icons.model_training,
                              tone: GlassIconTone.neutral,
                              size: 40,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: PocketGlassSelectRow(
                                value:
                                    '${selectedModel.isLocal ? '📁 ' : '☁️ '}${selectedModel.name}',
                                metaBadge: selectedModel.backend,
                                onTap: state.isRunning
                                    ? null
                                    : () async {
                                        final picked =
                                            await PocketGlassPickerSheet.show<
                                                String>(
                                          context: context,
                                          title: 'Benchmark Target Model',
                                          selectedValue: _selectedModelId,
                                          items: models
                                              .map(
                                                (m) => PocketPickerItem<String>(
                                                  value: m.id,
                                                  title: m.name,
                                                  trailingMeta: m.backend,
                                                  icon: m.isLocal
                                                      ? LucideIcons.hardDrive
                                                      : LucideIcons.cloud,
                                                ),
                                              )
                                              .toList(growable: false),
                                        );
                                        if (picked != null && mounted) {
                                          setState(
                                              () => _selectedModelId = picked);
                                        }
                                      },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Runtime: ${selectedModel.backend}. Network behavior follows the configured endpoint and Strict Offline policy.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(16.0),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (e, s) => Text('Error loading models: $e'),
            ),
            const SizedBox(height: 16),

            // Prompt Selector card
            Text(
              'Benchmark Scenario',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            GlassPanel(
              radius: 22,
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  children: [
                    PocketGlassSegmentedControl<String>(
                      height: 42,
                      selected: _selectedPromptType,
                      options: const [
                        PocketSegmentOption(
                          value: 'Quick Test',
                          label: 'Quick Test',
                        ),
                        PocketSegmentOption(
                          value: 'Complex Reasoning',
                          label: 'Complex Reasoning',
                        ),
                        PocketSegmentOption(
                          value: 'Custom Prompt',
                          label: 'Custom Prompt',
                        ),
                      ],
                      onChanged: state.isRunning
                          ? null
                          : (val) {
                              setState(() => _selectedPromptType = val);
                            },
                    ),
                    if (_selectedPromptType == 'Custom Prompt') ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _customPromptController,
                        enabled: !state.isRunning,
                        decoration: InputDecoration(
                          hintText: 'Enter custom test prompt...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Start Test Button
            if (!state.isRunning)
              SizedBox(
                width: double.infinity,
                child: PocketActionButton(
                  label: 'Start Performance Test',
                  icon: Icons.rocket_launch,
                  height: 50,
                  onPressed: () {
                    HapticFeedback.heavyImpact();
                    final p = _selectedPromptType == 'Custom Prompt'
                        ? _customPromptController.text
                        : _prompts[_selectedPromptType]!;
                    if (_selectedModelId == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text(
                                'Please select or download a model first.')),
                      );
                      return;
                    }
                    ref.read(benchmarkProvider.notifier).runBenchmark(
                          prompt: p,
                          promptType: _selectedPromptType,
                          modelId: _selectedModelId!,
                          backend: availableModels
                              .firstWhere(
                                (model) => model.id == _selectedModelId,
                              )
                              .backend,
                        );
                  },
                ),
              )
            else ...[
              // Live Progress Panel
              GlassPanel(
                radius: 22,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            state.status,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildLiveStatColumn(
                            theme,
                            '${state.liveTokensPerSecond.toStringAsFixed(1)} t/s',
                            'Live Speed',
                          ),
                          _buildLiveStatColumn(
                            theme,
                            '~${state.liveTokens} tokens',
                            'Approx. live tokens',
                          ),
                          _buildLiveStatColumn(
                            theme,
                            '${(state.liveTimeMs / 1000.0).toStringAsFixed(1)}s',
                            'Elapsed Time',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),

            // Latest Result Display
            if (state.latestResult != null) ...[
              Text(
                'Latest Results',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      theme,
                      Icons.bolt,
                      '${state.latestResult!.tokensPerSecond.toStringAsFixed(1)} t/s',
                      'Generation Speed',
                      colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      theme,
                      Icons.timer_outlined,
                      '${state.latestResult!.timeToFirstTokenMs} ms',
                      'Time to 1st Token',
                      state.latestResult!.timeToFirstTokenMs < 1000
                          ? colorScheme.onSurface
                          : colorScheme.error,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      theme,
                      Icons.format_align_left,
                      '${state.latestResult!.totalTokens} tokens',
                      state.latestResult!.tokenCountsEstimated
                          ? 'Estimated output size'
                          : 'Measured output size',
                      colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      theme,
                      Icons.hourglass_empty,
                      '${(state.latestResult!.totalTimeMs / 1000.0).toStringAsFixed(2)}s',
                      'Total Duration',
                      colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PocketActionButton(
                onPressed: () => _copyCompatibilityReport(state.latestResult!),
                icon: Icons.assignment_outlined,
                variant: PocketButtonVariant.secondary,
                label: 'Copy compatibility report',
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Copies hardware facts and these speed figures to the '
                  'clipboard. No prompts or outputs are included and nothing '
                  'is uploaded; paste it into a GitHub report if you choose.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // History Panel
            Text(
              'Benchmark History',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            state.history.isEmpty
                ? const M3EmptyState(
                    icon: Icons.history_toggle_off,
                    title: 'No past runs',
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: state.history.length,
                    itemBuilder: (context, index) {
                      final run = state.history[index];
                      final isFaster =
                          averageTps > 0 && run.tokensPerSecond > averageTps;
                      final percentDiff = averageTps > 0
                          ? (((run.tokensPerSecond - averageTps) / averageTps) *
                                  100)
                              .abs()
                          : 0.0;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassPanel(
                          radius: 20,
                          child: Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16.0,
                                vertical: 8.0,
                              ),
                              leading: const LiquidGlassIconBadge(
                                icon: Icons.offline_bolt_outlined,
                                tone: GlassIconTone.neutral,
                                size: 40,
                              ),
                              title: Text(
                                '${run.tokensPerSecond.toStringAsFixed(1)} t/s • ${run.timeToFirstTokenMs}ms TTFT',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(
                                    'Model: ${run.modelName} (${run.promptType})',
                                  ),
                                  Text(
                                    'Date: ${run.timestamp.toLocal().toString().split('.')[0]}',
                                  ),
                                  Text(
                                    'Backend: ${run.backend} · Device: ${run.deviceArchitecture}${run.thermalState == null ? '' : ' · Thermal: ${run.thermalState}'}',
                                  ),
                                  if (run.tokenCountsEstimated)
                                    const Text('Token count is estimated.'),
                                ],
                              ),
                              trailing: averageTps > 0 && percentDiff > 1.0
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isFaster
                                            ? colorScheme.onSurface
                                                .withValues(alpha: 0.08)
                                            : colorScheme.errorContainer
                                                .withValues(alpha: 0.55),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${isFaster ? '+' : '-'}${percentDiff.toStringAsFixed(0)}%',
                                        style: TextStyle(
                                          color: isFaster
                                              ? colorScheme.onSurface
                                              : colorScheme.onErrorContainer,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ],
        ),
      ),
    );
  }

  Future<void> _copyCompatibilityReport(BenchmarkRun run) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final profile = await ref.read(deviceHardwareProfileProvider.future);
      final info = await PackageInfo.fromPlatform();
      final report = CompatibilityReport(
        generatedAtUtc: DateTime.now().toUtc(),
        appVersion: info.version,
        cpuArchitecture: profile.cpuArchitecture,
        cpuCores: profile.cpuCores,
        totalRamGB: profile.totalRamGB,
        availableRamGB: profile.availableRamGB,
        freeStorageGB: profile.availableStorageGB,
        thermalState: run.thermalState ?? profile.thermalState,
        modelName: run.modelName,
        backend: run.backend,
        promptType: run.promptType,
        timeToFirstTokenMs: run.timeToFirstTokenMs,
        tokensPerSecond: run.tokensPerSecond,
        totalTokens: run.totalTokens,
        totalTimeMs: run.totalTimeMs,
        tokenCountsEstimated: run.tokenCountsEstimated,
      );
      await Clipboard.setData(ClipboardData(text: report.toMarkdown()));
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Report copied. Nothing was uploaded; paste it into a GitHub '
            'compatibility report if you want to share it.',
          ),
        ),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not build the report: $error')),
      );
    }
  }

  Widget _buildLiveStatColumn(ThemeData theme, String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildMetricCard(
    ThemeData theme,
    IconData icon,
    String value,
    String label,
    Color fg,
  ) {
    return GlassPanel(
      radius: 18,
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(height: 8),
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: fg,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
