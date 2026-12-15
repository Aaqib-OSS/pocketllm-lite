import '../../../core/design_system/pocket_design_system.dart';
import '../../../design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'dart:async';
import '../../../core/widgets/download_progress_button.dart';
import '../../../models/local_model.dart';
import '../../../models/model_manifest.dart';
import '../../../providers/model_manager_provider.dart';
import '../../../core/providers.dart';
import '../../../services/inference_service.dart';
import '../../../services/model_storage_service.dart';
import '../../../services/model_recommendation_engine.dart';

class ModelCatalogScreen extends ConsumerStatefulWidget {
  const ModelCatalogScreen({super.key});

  @override
  ConsumerState<ModelCatalogScreen> createState() => _ModelCatalogScreenState();
}

class _ModelCatalogScreenState extends ConsumerState<ModelCatalogScreen> {
  // The active model stays in memory until the user unloads or switches it.
  // Android reports memory pressure whenever another app (for example
  // Termux) is opened, and unloading on that signal forced a full reload on
  // the next message.

  /// Picker and scoped URI importer for custom offline GGUFs
  Future<void> _handleCustomImport() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType
            .any, // GGUF isn't a standard extension type on all mobile platforms, pick general
      );

      if (result == null) return;
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Validating and copying custom GGUF file...'),
          behavior: SnackBarBehavior.floating,
        ),
      );

      final importedFile =
          await ModelStorageService.instance.importExternalGGUF(result);
      if (!mounted) return;

      if (importedFile != null) {
        final String name = result.files.first.name;
        ref
            .read(modelManagerProvider.notifier)
            .addCustomImport(importedFile.path, name);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Imported "$name" successfully!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      showGlassDialog(
        context: context,
        builder: (context) => GlassDialog.alert(
          icon: AppIcon(AppIcons.errorOutlineRounded,
              color: Theme.of(context).colorScheme.error),
          title: const Text('Import Failed'),
          content: Text(e.toString()),
          actions: [
            PocketActionButton(
              label: 'OK',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(modelManagerProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    ref.listen<String?>(
      modelManagerProvider.select((s) => s.error),
      (previous, next) {
        if (next != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  AppIcon(AppIcons.errorOutlineRounded,
                      color: colorScheme.onError),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Operation failed: $next',
                      style: TextStyle(color: colorScheme.onError),
                    ),
                  ),
                ],
              ),
              backgroundColor: colorScheme.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      },
    );

    // Separate pre-configured catalog models from custom imported models
    final catalogModels =
        state.models.values.where((m) => !m.isCustomImport).toList();
    final customModels =
        state.models.values.where((m) => m.isCustomImport).toList();

    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'Local Files',
        onBack: () => context.pop(),
        actions: [
          AppIconButton(
            icon: AppIcons.fileOpenRounded,
            tooltip: 'Import model',
            size: 19,
            onPressed: () {
              HapticFeedback.lightImpact();
              _handleCustomImport();
            },
          ),
          if (state.models.isNotEmpty)
            AppIconButton(
              icon: AppIcons.deleteOutlineRounded,
              tooltip: 'Delete all',
              size: 19,
              onPressed: () async {
                final confirmed = await showAppConfirm(
                  context: context,
                  title: 'Delete all local models?',
                  message:
                      'Removes all ${state.models.length} installed models from device storage.',
                  confirmLabel: 'Delete all',
                  destructive: true,
                  icon: AppIcons.deleteOutlineRounded,
                );
                if (confirmed && mounted) {
                  await ref
                      .read(modelManagerProvider.notifier)
                      .purgeAllModels();
                }
              },
            ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(padding: EdgeInsets.only(top: topInset + 8)),
          // Compact neutral import row (no giant card or paragraph clutter)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: GlassPanel(
                radius: 22,
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    leading: const LiquidGlassIconBadge(
                      icon: Icons.folder_open_rounded,
                      tone: GlassIconTone.neutral,
                      size: 36,
                    ),
                    title: const Text(
                      'Import Local Model',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: PocketActionButton(
                      label: 'Browse',
                      variant: PocketButtonVariant.secondary,
                      height: 34,
                      onPressed: _handleCustomImport,
                    ),
                    onTap: _handleCustomImport,
                  ),
                ),
              ),
            ),
          ),

          if (catalogModels.isEmpty && customModels.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: M3EmptyState(
                icon: Icons.folder_off_outlined,
                title: 'No local models',
              ),
            ),

          if (catalogModels.isNotEmpty) ...[
            const SliverToBoxAdapter(
              child: M3SectionHeader(title: 'Installed'),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final model = catalogModels[index];
                  return _buildModelCatalogRow(context, model, state);
                },
                childCount: catalogModels.length,
              ),
            ),
          ],

          if (customModels.isNotEmpty) ...[
            const SliverToBoxAdapter(
              child: M3SectionHeader(title: 'Imported'),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final model = customModels[index];
                  return _buildModelCatalogRow(context, model, state);
                },
                childCount: customModels.length,
              ),
            ),
          ],

          const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
        ],
      ),
    );
  }

  /// Builds a modern Material 3 list card for GGUF model controls
  Widget _buildModelCatalogRow(
      BuildContext context, LocalModel model, ModelManagerState state) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDownloading = state.activeDownloadId == model.id;
    final isLoaded = state.activeLoadedId == model.id;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
      child: GlassPanel(
        radius: 22,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () {
              HapticFeedback.lightImpact();
              _showModelDetailsSheet(context, model);
            },
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              model.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                if (model.isCustomImport) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: colorScheme.onSurface
                                          .withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'Imported',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: colorScheme.onSurface,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Text(
                                  model.formattedSize,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _buildActionWidget(context, model, state),
                    ],
                  ),

                  // Download progress bar
                  if (isDownloading) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: model.downloadProgress,
                            borderRadius: BorderRadius.circular(4),
                            backgroundColor:
                                colorScheme.surfaceContainerHighest,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${(model.downloadProgress * 100).toStringAsFixed(0)}%',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text('Downloading components...',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurface,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                              ),
                            ],
                          ),
                        ),
                        PocketActionButton(
                          label: 'Cancel',
                          icon: Icons.cancel_rounded,
                          variant: PocketButtonVariant.danger,
                          height: 32,
                          onPressed: model.isCustomImport
                              ? () {
                                  HapticFeedback.selectionClick();
                                  ref
                                      .read(modelManagerProvider.notifier)
                                      .cancelActiveDownload();
                                }
                              : null,
                        ),
                      ],
                    ),
                  ],

                  // Active loading status chip
                  if (isLoaded) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        AppIcon(
                          AppIcons.boltRounded,
                          color: colorScheme.onSurface,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Loaded in the active local runtime',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Interactive detailed description bottom sheet for model metadata
  void _showModelDetailsSheet(BuildContext context, LocalModel model) {
    showGlassSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.0)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return _ModelDetailsSheetContent(
              modelId: model.id,
              scrollController: scrollController,
            );
          },
        );
      },
    );
  }

  /// Builds appropriate action button (download, loading memory, unload or purge)
  Widget _buildActionWidget(
      BuildContext context, LocalModel model, ModelManagerState state) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLoaded = state.activeLoadedId == model.id;
    final isAnyDownloading = state.activeDownloadId != null;

    if (model.status == DownloadStatus.notDownloaded) {
      return AppIconButton(
        onPressed: isAnyDownloading
            ? null
            : () {
                HapticFeedback.selectionClick();
                ref
                    .read(modelManagerProvider.notifier)
                    .triggerDownload(model.id);
              },
        icon: AppIcons.downloadRounded,
        color: colorScheme.onSurface,
        tooltip: 'Download GGUF model',
      );
    }

    if (model.status == DownloadStatus.downloading) {
      return SizedBox(
        width: 40,
        height: 40,
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: colorScheme.onSurface,
          ),
        ),
      );
    }

    // Downloaded or Imported: Show Load/Unload, Test and Delete actions
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIconButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            _showTestModelDialog(context, model);
          },
          icon: AppIcons.offlineBoltOutlined,
          color: colorScheme.onSurface,
          tooltip: 'Test model speed & completion',
        ),
        const SizedBox(width: 4),
        if (isLoaded)
          AppIconButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(modelManagerProvider.notifier).unloadActiveModel();
            },
            icon: AppIcons.powerSettingsNewRounded,
            color: colorScheme.onSurface,
            tooltip: 'Unload from memory',
          )
        else
          AppIconButton(
            onPressed: () async {
              HapticFeedback.selectionClick();
              final success = await ref
                  .read(modelManagerProvider.notifier)
                  .loadModelToRAM(model.id);
              if (!context.mounted) return;
              if (success) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content:
                        Text('"${model.name}" loaded in RAM successfully!'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            icon: AppIcons.powerRounded,
            color: colorScheme.onSurface,
            tooltip: 'Load into memory',
          ),
        const SizedBox(width: 4),
        AppIconButton(
          onPressed: () {
            HapticFeedback.selectionClick();
            _showDeleteConfirmDialog(context, model);
          },
          icon: AppIcons.deleteForeverRounded,
          color: colorScheme.error,
          tooltip: 'Purge model from device',
        ),
      ],
    );
  }

  /// Double check safety warning dialogue before deleting gigabyte models
  Future<void> _showDeleteConfirmDialog(
      BuildContext context, LocalModel model) async {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    await showGlassDialog(
      context: context,
      builder: (context) => GlassDialog.alert(
        icon: AppIcon(AppIcons.deleteSweepRounded,
            color: colorScheme.error, size: 28),
        title: const Text('Purge Model File?'),
        content: Text(
          'This will permanently delete "${model.name}" and release ${model.formattedSize} of disk space. You will have to redownload or re-import the file if needed again.',
        ),
        actions: [
          PocketActionButton(
            label: 'Keep File',
            variant: PocketButtonVariant.secondary,
            onPressed: () => Navigator.pop(context),
          ),
          PocketActionButton(
            label: 'Purge permanently',
            variant: PocketButtonVariant.danger,
            onPressed: () {
              Navigator.pop(context);
              ref.read(modelManagerProvider.notifier).purgeModel(model.id);
            },
          ),
        ],
      ),
    );
  }

  /// Interactive modal dialog executing live offline FFI token generation tests
  Future<void> _showTestModelDialog(
      BuildContext context, LocalModel model) async {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    await showGlassDialog(
      context: context,
      builder: (context) {
        String testPrompt =
            'Say Hello and introduce yourself in one short sentence.';
        String generatedText = '';
        bool isTesting = false;
        double tps = 0.0;
        int ttftMs = 0;
        bool speedEstimated = true;
        StreamSubscription<ChatToken>? subscription;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            void startTest() {
              setDialogState(() {
                isTesting = true;
                generatedText = 'Preparing cactus inference...';
                tps = 0.0;
                ttftMs = 0;
                speedEstimated = true;
              });

              final startTime = DateTime.now();
              DateTime? firstTokenTime;
              int tokenCount = 0;

              final localService =
                  ref.read(inferenceServiceFactoryProvider).local();
              final request = ChatRequest(
                modelId: model.id,
                messages: [
                  ChatRequestMessage(role: 'user', content: testPrompt),
                ],
                temperature: 0.7,
              );

              subscription = localService.chatStream(request).listen(
                (token) {
                  final now = DateTime.now();
                  if (firstTokenTime == null) {
                    firstTokenTime = now;
                    ttftMs = now.difference(startTime).inMilliseconds;
                    setDialogState(() {
                      generatedText = ''; // Clear loading text
                    });
                  }

                  tokenCount++;
                  final elapsed = now.difference(startTime).inSeconds;
                  if (elapsed > 0) {
                    tps = tokenCount / elapsed;
                  } else {
                    tps = tokenCount * 10.0;
                  }

                  setDialogState(() {
                    generatedText += token.text;
                  });
                },
                onError: (err) {
                  setDialogState(() {
                    generatedText = 'Error during native execution: $err';
                    isTesting = false;
                  });
                },
                onDone: () async {
                  try {
                    final metrics = await localService.getMetrics();
                    setDialogState(() {
                      if (metrics.tokensPerSecond > 0) {
                        tps = metrics.tokensPerSecond;
                        speedEstimated = metrics.tokenCountsEstimated;
                      }
                      isTesting = false;
                    });
                  } catch (_) {
                    setDialogState(() {
                      isTesting = false;
                    });
                  }
                },
              );
            }

            return GlassDialog.alert(
              icon: AppIcon(AppIcons.offlineBoltRounded,
                  color: colorScheme.onSurface, size: 32),
              title: Text('Test "${model.name}"'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Prompt:',
                    style: theme.textTheme.labelMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      testPrompt,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontStyle: FontStyle.italic),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Offline Response Stream:',
                        style: theme.textTheme.labelMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (isTesting)
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.onSurface,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    height: 120,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        generatedText.isEmpty
                            ? 'Tap "Run Inference Test" to begin.'
                            : generatedText,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: generatedText.startsWith('Error')
                              ? colorScheme.error
                              : null,
                        ),
                      ),
                    ),
                  ),
                  if (tps > 0 || ttftMs > 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Latency: ${ttftMs}ms',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            'Speed: ${speedEstimated ? '≈' : ''}${tps.toStringAsFixed(1)} tokens/s',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                PocketActionButton(
                  label: 'Close',
                  variant: PocketButtonVariant.secondary,
                  onPressed: () {
                    subscription?.cancel();
                    Navigator.pop(context);
                  },
                ),
                PocketActionButton(
                  label: 'Run Inference Test',
                  icon: Icons.play_arrow_rounded,
                  loading: isTesting,
                  onPressed: isTesting ? null : startTest,
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _ModelDetailsSheetContent extends ConsumerWidget {
  final String modelId;
  final ScrollController scrollController;

  const _ModelDetailsSheetContent({
    required this.modelId,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(modelManagerProvider);
    final model = state.models[modelId];
    if (model == null) {
      return const Center(child: Text('Model not found'));
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLoaded = state.activeLoadedId == model.id;

    // Determine an appropriate avatar emoji for the model based on its provider
    String providerEmoji = '🤖';
    if (model.provider?.toLowerCase().contains('meta') ?? false) {
      providerEmoji = '♾️';
    } else if (model.provider?.toLowerCase().contains('google') ?? false) {
      providerEmoji = '🌌';
    } else if (model.provider?.toLowerCase().contains('microsoft') ?? false) {
      providerEmoji = '❖';
    } else if (model.provider?.toLowerCase().contains('alibaba') ?? false) {
      providerEmoji = '🐉';
    } else if (model.isCustomImport) {
      providerEmoji = '💾';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        children: [
          const SizedBox(height: 12),
          // Content
          Expanded(
            child: ListView(
              controller: scrollController,
              children: [
                // Title and Provider Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: colorScheme.onSurface.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        providerEmoji,
                        style: const TextStyle(fontSize: 28),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            model.name,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (model.provider != null) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    model.provider!,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onSurface,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Text(
                                model.family ?? 'GGUF Model',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Size and Status
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FILE SIZE',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            letterSpacing: 1.0,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          model.formattedSize,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'STATUS',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            letterSpacing: 1.0,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _buildStatusBadge(context, model, isLoaded),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                _buildCompatibilityEvidence(context, ref, model),
                const SizedBox(height: 24),

                // Description
                Text(
                  'About Model',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  model.description ??
                      'This GGUF file is registered in Blorple but cannot be loaded by the on-device runtime in this build, which only runs Cactus bundles from the Model Store. Serve it with Ollama or an OpenAI-compatible server to use it.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),

                // Capabilities
                if (model.capabilities != null &&
                    model.capabilities!.isNotEmpty) ...[
                  Text(
                    'Key Capabilities',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: model.capabilities!.map((cap) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIcon(
                              AppIcons.checkCircleOutlineRounded,
                              size: 14,
                              color: colorScheme.onSurface,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              cap,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                ],
              ],
            ),
          ),

          // Footer Action Area
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: _buildFooterAction(context, ref, model, state),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(
      BuildContext context, LocalModel model, bool isLoaded) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (isLoaded) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: colorScheme.onSurface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'Active in RAM',
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.surface,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    switch (model.status) {
      case DownloadStatus.notDownloaded:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Not Downloaded',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      case DownloadStatus.downloading:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: colorScheme.onSurface.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Downloading',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      case DownloadStatus.downloaded:
        final statusLabel = model.manifest?.status.label ?? 'Installed';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: colorScheme.onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            statusLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
    }
  }

  Widget _buildCompatibilityEvidence(
    BuildContext context,
    WidgetRef ref,
    LocalModel model,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final manifest = model.manifest;
    if (manifest == null) {
      return const Text('Compatibility evidence is unavailable.');
    }
    final profile = ref.watch(deviceHardwareProfileProvider);
    return profile.when(
      loading: () => GlassPanel(
        radius: 20,
        shadow: false,
        child: Material(
          type: MaterialType.transparency,
          child: ListTile(
            leading: SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colorScheme.onSurface,
              ),
            ),
            title: const Text('Measuring device compatibility…'),
          ),
        ),
      ),
      error: (error, stackTrace) => const GlassPanel(
        radius: 20,
        shadow: false,
        child: Material(
          type: MaterialType.transparency,
          child: ListTile(
            leading: AppIcon(AppIcons.helpOutlineRounded),
            title: Text('Experimental'),
          ),
        ),
      ),
      data: (hardware) {
        final result = const ModelRecommendationEngine().evaluate(
          profile: hardware,
          manifest: manifest,
        );
        return GlassPanel(
          radius: 20,
          shadow: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppIcon(AppIcons.memoryRounded,
                        color: colorScheme.onSurface),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        result.badge.label,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Evidence-based device check — not a speed or quality benchmark.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                ...result.evidence.map(
                  (line) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• $line', style: theme.textTheme.bodySmall),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFooterAction(BuildContext context, WidgetRef ref,
      LocalModel model, ModelManagerState state) {
    final isDownloading = state.activeDownloadId == model.id;
    final isLoaded = state.activeLoadedId == model.id;
    final isAnyDownloading = state.activeDownloadId != null;

    if (model.status == DownloadStatus.notDownloaded || isDownloading) {
      final pct = (model.downloadProgress * 100).round();
      return DownloadProgressButton(
        isDownloading: isDownloading,
        progress: model.downloadProgress > 0 ? model.downloadProgress : null,
        idleLabel: 'Download Model File',
        downloadingLabel: 'Downloading… $pct%',
        height: 48,
        borderRadius: 16,
        onPressed: isAnyDownloading
            ? null
            : () {
                HapticFeedback.selectionClick();
                ref
                    .read(modelManagerProvider.notifier)
                    .triggerDownload(model.id);
              },
        onCancel: isDownloading && model.isCustomImport
            ? () {
                HapticFeedback.selectionClick();
                ref.read(modelManagerProvider.notifier).cancelActiveDownload();
              }
            : null,
      );
    }

    // Downloaded or Imported: Show Load/Unload controls
    return Row(
      children: [
        if (isLoaded)
          Expanded(
            child: PocketActionButton(
              height: 48,
              variant: PocketButtonVariant.secondary,
              icon: Icons.power_settings_new_rounded,
              label: 'Unload from RAM',
              onPressed: () {
                HapticFeedback.selectionClick();
                ref.read(modelManagerProvider.notifier).unloadActiveModel();
              },
            ),
          )
        else
          Expanded(
            child: PocketActionButton(
              height: 48,
              icon: Icons.power_rounded,
              label: 'Load into RAM',
              onPressed: () async {
                HapticFeedback.selectionClick();
                final success = await ref
                    .read(modelManagerProvider.notifier)
                    .loadModelToRAM(model.id);
                if (!context.mounted) return;
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content:
                          Text('"${model.name}" loaded in RAM successfully!'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  Navigator.pop(
                      context); // Close details sheet upon successful load
                }
              },
            ),
          ),
      ],
    );
  }
}
