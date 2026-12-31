import 'package:pocketllm_lite/design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../core/providers.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers/model_manager_provider.dart';
import '../../../../services/chat_template_presets.dart';
import '../../../../services/inference_service_factory.dart';
import '../../../../services/ollama_service.dart';
import '../../../chat/presentation/providers/models_provider.dart';

class ModelSettingsDialog extends ConsumerStatefulWidget {
  final String modelName;

  /// True when configuring a remote Ollama model, which enables the
  /// user-asserted "Treat as vision model" override. On-device models always
  /// follow their local manifest truth.
  final bool isOllamaModel;

  const ModelSettingsDialog({
    super.key,
    required this.modelName,
    this.isOllamaModel = false,
  });

  @override
  ConsumerState<ModelSettingsDialog> createState() =>
      _ModelSettingsDialogState();
}

class _ModelSettingsDialogState extends ConsumerState<ModelSettingsDialog> {
  late TextEditingController _systemPromptController;
  double _temperature = 0.7;
  double _topP = 0.9;
  int _topK = 40;
  ChatTemplatePreset _chatTemplate = ChatTemplatePreset.fromFile;
  bool _isLlamaCppGguf = false;
  bool _treatAsVisionModel = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _systemPromptController = TextEditingController();
    _loadSettings();
  }

  @override
  void dispose() {
    _systemPromptController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final storage = ref.read(storageServiceProvider);
    final key = '${AppConstants.modelSettingsPrefixKey}${widget.modelName}';
    final settings = storage.getSetting(key);

    var isGguf = false;
    if (!InferenceServiceFactory.isCloudSelection(widget.modelName)) {
      try {
        final location = await ref
            .read(inferenceServiceFactoryProvider)
            .llamaCpp()
            .findLocation(widget.modelName);
        if (location != null && !location.isLiteRtLm) {
          isGguf = true;
        }
      } catch (_) {
        // Fall back to model manager inspection.
      }
      if (!isGguf) {
        try {
          final local = ref.read(modelManagerProvider).models[widget.modelName];
          if (local?.localPath?.toLowerCase().endsWith('.gguf') == true) {
            isGguf = true;
          }
        } catch (_) {}
      }
    }

    if (settings != null && settings is Map) {
      if (mounted) {
        setState(() {
          _systemPromptController.text = settings['systemPrompt'] ?? '';
          _temperature = (settings['temperature'] as num?)?.toDouble() ?? 0.7;
          _topP = (settings['topP'] as num?)?.toDouble() ?? 0.9;
          _topK = (settings['topK'] as num?)?.toInt() ?? 40;
          _chatTemplate = ChatTemplatePreset.fromId(settings['chatTemplate']);
          _isLlamaCppGguf = isGguf;
          _treatAsVisionModel = widget.isOllamaModel &&
              settings[OllamaVisionOverride.settingField] == true;
          _isLoading = false;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _isLlamaCppGguf = isGguf;
          _isLoading = false;
        });
      }
    }
  }

  String _templateLabel(AppLocalizations l10n, ChatTemplatePreset preset) {
    return switch (preset) {
      ChatTemplatePreset.fromFile => l10n.chatTemplateFromFile,
      ChatTemplatePreset.chatml => l10n.chatTemplateChatMl,
      ChatTemplatePreset.llama3 => l10n.chatTemplateLlama3,
      ChatTemplatePreset.mistral => l10n.chatTemplateMistral,
      ChatTemplatePreset.gemma => l10n.chatTemplateGemma,
      ChatTemplatePreset.phi => l10n.chatTemplatePhi,
      ChatTemplatePreset.alpaca => l10n.chatTemplateAlpaca,
      ChatTemplatePreset.plain => l10n.chatTemplatePlain,
    };
  }

  Future<void> _saveSettings() async {
    final l10n = AppLocalizations.of(context);
    final storage = ref.read(storageServiceProvider);
    final key = '${AppConstants.modelSettingsPrefixKey}${widget.modelName}';
    final existing = storage.getSetting(key);
    final settings = <String, dynamic>{
      if (existing is Map) ...Map<String, dynamic>.from(existing),
      'systemPrompt': _systemPromptController.text,
      'temperature': _temperature,
      'topP': _topP,
      'topK': _topK,
    };
    if (_isLlamaCppGguf) {
      if (_chatTemplate.isOverride) {
        settings['chatTemplate'] = _chatTemplate.id;
      } else {
        settings.remove('chatTemplate');
      }
    }
    if (widget.isOllamaModel) {
      if (_treatAsVisionModel) {
        settings[OllamaVisionOverride.settingField] = true;
      } else {
        settings.remove(OllamaVisionOverride.settingField);
      }
    }

    await storage.saveSetting(key, settings);
    if (widget.isOllamaModel) {
      ref.invalidate(networkModelsProvider);
      ref.invalidate(unifiedModelsProvider);
    }

    if (mounted) {
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsModelSaved(widget.modelName))),
      );
    }
  }

  void _showPresetsDialog() {
    final l10n = AppLocalizations.of(context);
    final storage = ref.read(storageServiceProvider);
    final presets = storage.getSystemPrompts();

    showGlassDialog(
      context: context,
      builder: (context) => GlassDialog.alert(
        title: Text(l10n.settingsModelSelectPromptTitle),
        content: SizedBox(
          width: double.maxFinite,
          child: presets.isEmpty
              ? Text(l10n.settingsModelNoPresets)
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: presets.length,
                  itemBuilder: (context, index) {
                    final preset = presets[index];
                    return ListTile(
                      title: Text(preset.title),
                      subtitle: Text(
                        preset.content,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      onTap: () {
                        setState(() {
                          _systemPromptController.text = preset.content;
                        });
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const GlassDialog.alert(
        content: SizedBox(
          height: 100,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return GlassDialog.alert(
      title: Text(l10n.settingsModelDialogTitle(widget.modelName)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.systemPrompt,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: _showPresetsDialog,
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.onSurface,
                  ),
                  child: Text(l10n.settingsModelLoadPreset),
                ),
              ],
            ),
            TextField(
              controller: _systemPromptController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: l10n.settingsModelPromptHint,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
            if (_isLlamaCppGguf) ...[
              const SizedBox(height: 14),
              PocketGlassSelectRow(
                label: l10n.chatTemplateLabel,
                value: _templateLabel(l10n, _chatTemplate),
                onTap: () async {
                  final picked =
                      await PocketGlassPickerSheet.show<ChatTemplatePreset>(
                    context: context,
                    title: l10n.chatTemplateLabel,
                    selectedValue: _chatTemplate,
                    items: [
                      for (final preset in ChatTemplatePreset.values)
                        PocketPickerItem<ChatTemplatePreset>(
                          value: preset,
                          title: _templateLabel(l10n, preset),
                          icon: Icons.code_rounded,
                        ),
                    ],
                  );
                  if (picked != null && mounted) {
                    HapticFeedback.selectionClick();
                    setState(() => _chatTemplate = picked);
                  }
                },
              ),
              if (_chatTemplate.isOverride) ...[
                const SizedBox(height: 6),
                Text(
                  l10n.chatTemplateOverrideWarning,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ],
            const SizedBox(height: 12),
            if (widget.isOllamaModel) ...[
              LiquidGlassToggleListTile(
                contentPadding: EdgeInsets.zero,
                style: LiquidGlassToggleStyle.compact.copyWith(
                  activeColor: theme.colorScheme.onSurface,
                  thumbColor: theme.colorScheme.surface,
                  glyphOnColor: theme.colorScheme.surface,
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        AppLocalizations.of(context).ollamaTreatAsVisionTitle,
                      ),
                    ),
                    if (_treatAsVisionModel) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          AppLocalizations.of(context).ollamaVisionSetByYou,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                value: _treatAsVisionModel,
                onChanged: (val) {
                  HapticFeedback.selectionClick();
                  setState(() => _treatAsVisionModel = val);
                },
              ),
              const SizedBox(height: 4),
            ],
            Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                title: Text(l10n.settingsModelAdvancedParams),
                childrenPadding: const EdgeInsets.symmetric(
                  horizontal: 0,
                  vertical: 8,
                ),
                children: widget.modelName.startsWith('chatgpt_plan::')
                    ? [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            l10n.settingsModelChatGptManagedNote,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ]
                    : [
                        PocketPrecisionBarSlider(
                          label: l10n.temperature,
                          hint: l10n.settingsModelTempHint,
                          value: _temperature,
                          min: 0.0,
                          max: 1.0,
                          step: 0.1,
                          decimals: 1,
                          onChanged: (val) =>
                              setState(() => _temperature = val),
                        ),
                        const SizedBox(height: 14),
                        PocketPrecisionBarSlider(
                          label: l10n.topP,
                          hint: l10n.settingsTopPHint,
                          value: _topP,
                          min: 0.0,
                          max: 1.0,
                          step: 0.05,
                          decimals: 2,
                          onChanged: (val) => setState(() => _topP = val),
                        ),
                        const SizedBox(height: 14),
                        PocketPrecisionBarSlider(
                          label: l10n.settingsTopK,
                          hint: l10n.settingsModelTopKHint,
                          value: _topK.toDouble(),
                          min: 1,
                          max: 100,
                          step: 1,
                          decimals: 0,
                          onChanged: (val) =>
                              setState(() => _topK = val.round()),
                        ),
                      ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        PocketActionButton(
          label: l10n.cancel,
          variant: PocketButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        PocketActionButton(
          label: l10n.projectSave,
          variant: PocketButtonVariant.primary,
          onPressed: _saveSettings,
        ),
      ],
    );
  }
}
