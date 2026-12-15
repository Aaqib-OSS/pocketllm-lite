import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/avatar/avatar_identity_service.dart';
import '../../../../core/avatar/pixel_orb_avatar.dart';
import '../../../../core/avatar/pixel_orb_engine.dart';
import '../../../../core/providers.dart';
import '../../../../services/character_card_parser.dart';
import '../../domain/models/chat_persona.dart';
import '../providers/models_provider.dart';

class PersonaManagementScreen extends ConsumerStatefulWidget {
  const PersonaManagementScreen({super.key});

  @override
  ConsumerState<PersonaManagementScreen> createState() =>
      _PersonaManagementScreenState();
}

class _PersonaManagementScreenState
    extends ConsumerState<PersonaManagementScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final storage = ref.watch(storageServiceProvider);

    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'AI Personas',
        onBack: () => context.pop(),
        actions: [
          AppIconButton(
            icon: AppIcons.downloadRounded,
            tooltip: 'Import Character Card (PNG / JSON)',
            onPressed: () => _importCharacterCard(context),
          ),
          AppIconButton(
            icon: AppIcons.addRounded,
            tooltip: 'Create Persona',
            onPressed: () => _showPersonaDialog(context, null),
          ),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: storage.personaBoxListenable,
        builder: (context, box, child) {
          final personas = storage.getPersonas();

          if (personas.isEmpty) {
            return Padding(
              padding: EdgeInsets.only(top: topInset),
              child: const M3EmptyState(
                icon: Icons.face_retouching_natural,
                title: 'No Personas Available',
              ),
            );
          }

          return ListView.builder(
            padding: EdgeInsets.fromLTRB(16.0, topInset + 16.0, 16.0, 16.0),
            itemCount: personas.length,
            itemBuilder: (context, index) {
              final persona = personas[index];
              final isSystem = [
                'general_assistant',
                'python_coder',
                'socratic_tutor',
                'creative_writer',
              ].contains(persona.id);

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlassPanel(
                  radius: 22,
                  density: GlassDensity.regular,
                  shadow: false,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        children: [
                          PixelOrbAvatar(
                            seed: persona.avatarSeed,
                            fallbackKey: persona.id,
                            size: 48,
                            semanticLabel: '${persona.name} avatar',
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      persona.name,
                                      style:
                                          theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    if (isSystem) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colorScheme.onSurface
                                              .withValues(alpha: 0.08),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          'SYSTEM',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: colorScheme.onSurface,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  persona.systemPrompt,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    AppIcon(
                                      AppIcons.thermostatOutlined,
                                      size: 14,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Temp: ${persona.temperature.toStringAsFixed(1)}',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    if (persona.modelId != null) ...[
                                      const SizedBox(width: 12),
                                      AppIcon(
                                        AppIcons.smartToyOutlined,
                                        size: 14,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        persona.modelId!,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            children: [
                              AppIconButton(
                                icon: AppIcons.editOutlined,
                                tooltip: 'Edit Persona',
                                onPressed: () =>
                                    _showPersonaDialog(context, persona),
                              ),
                              if (!isSystem)
                                AppIconButton(
                                  icon: AppIcons.deleteOutlineRounded,
                                  tooltip: 'Delete Persona',
                                  color: colorScheme.error,
                                  onPressed: () async {
                                    final confirm = await showGlassDialog<bool>(
                                      context: context,
                                      builder: (ctx) => GlassDialog.alert(
                                        title: const Text('Delete Persona?'),
                                        content: Text(
                                          'Are you sure you want to delete "${persona.name}"?',
                                        ),
                                        actions: [
                                          PocketActionButton(
                                            label: 'Cancel',
                                            variant:
                                                PocketButtonVariant.secondary,
                                            onPressed: () =>
                                                Navigator.pop(ctx, false),
                                          ),
                                          PocketActionButton(
                                            label: 'Delete',
                                            variant: PocketButtonVariant.danger,
                                            onPressed: () =>
                                                Navigator.pop(ctx, true),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirm == true) {
                                      HapticFeedback.mediumImpact();
                                      storage.deletePersona(persona.id);
                                    }
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _importCharacterCard(BuildContext context) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'json'],
      withData: true,
    );
    final file = picked?.files.single;
    if (file == null) return;
    final bytes = file.bytes ??
        (file.path != null ? await File(file.path!).readAsBytes() : null);
    if (bytes == null || !context.mounted) return;

    final parsed = const CharacterCardParser().parseBytes(bytes);
    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Could not read a valid Character Card V1/V2 from this file.',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final storage = ref.read(storageServiceProvider);
    final existingSeeds = [
      for (final p in storage.getPersonas())
        if (p.avatarSeed != null) p.avatarSeed!,
    ];
    final previewPersona = parsed.toPersona(existingSeeds: existingSeeds);

    final confirmed = await showGlassSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final colors = theme.colorScheme;
        return LiquidGlassSheetBody(
          title: 'Import Character Card',
          subtitle: parsed.creator != null
              ? 'By ${parsed.creator}'
              : 'Character Card V2',
          footer: Row(
            children: [
              Expanded(
                child: LiquidGlassPrimaryButton(
                  label: 'Cancel',
                  secondary: true,
                  onPressed: () => Navigator.pop(sheetCtx, false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: LiquidGlassPrimaryButton(
                  label: 'Add Persona',
                  icon: LucideIcons.userPlus,
                  onPressed: () => Navigator.pop(sheetCtx, true),
                ),
              ),
            ],
          ),
          children: [
            LiquidGlassSheetTile(
              title: previewPersona.name,
              subtitle: parsed.tags.isEmpty
                  ? 'System prompt · ${previewPersona.systemPrompt.length} chars'
                  : parsed.tags.take(4).join(' · '),
              leading: PixelOrbAvatar(
                seed: previewPersona.avatarSeed,
                fallbackKey: previewPersona.id,
                size: 44,
              ),
              showChevron: false,
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.28),
                ),
              ),
              child: Text(
                previewPersona.systemPrompt.length > 600
                    ? '${previewPersona.systemPrompt.substring(0, 600)}…'
                    : previewPersona.systemPrompt,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurface,
                  height: 1.4,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      HapticFeedback.heavyImpact();
      await storage.savePersona(previewPersona);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Imported persona "${previewPersona.name}".'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showPersonaDialog(BuildContext context, ChatPersona? persona) {
    final isEdit = persona != null;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final modelsAsync = ref.read(unifiedModelsProvider);

    final nameController = TextEditingController(text: persona?.name ?? '');
    final promptController = TextEditingController(
      text: persona?.systemPrompt ?? '',
    );
    double temp = persona?.temperature ?? 0.7;
    const avatars = AvatarIdentityService();
    final storage = ref.read(storageServiceProvider);
    final otherSeeds = [
      for (final p in storage.getPersonas())
        if (p.id != persona?.id) p.avatarSeed,
    ];
    // An existing persona keeps its stored seed; a new one previews the exact
    // seed it will be saved with, so what you see is what you get.
    String avatarSeed = persona != null
        ? avatars.ensureSeed(persona).avatarSeed!
        : avatars.mintSeed(existingSeeds: otherSeeds);
    String? selectedModelId = persona?.modelId;

    showGlassSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              10,
              20,
              MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEdit ? 'Edit AI Persona' : 'Create AI Persona',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Pixel orb avatar: preview and Reroll
                  Row(
                    children: [
                      PixelOrbAvatar(
                        seed: avatarSeed,
                        size: 72,
                        motion: PixelOrbMotion.calm,
                        semanticLabel: 'Persona avatar preview',
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Avatar',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Made for this persona. Renaming keeps it.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      PocketActionButton(
                        label: 'Reroll',
                        icon: AppIcons.refresh.material,
                        height: 40,
                        variant: PocketButtonVariant.secondary,
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setModalState(() {
                            avatarSeed = avatars.reroll(
                              current: avatarSeed,
                              existingSeeds: otherSeeds,
                            );
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Name Field
                  TextField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Persona Name',
                      hintText: 'e.g. Creative Scholar',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // System Prompt Field
                  TextField(
                    controller: promptController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLines: 4,
                    minLines: 2,
                    decoration: InputDecoration(
                      labelText: 'System Instructions (Prompt)',
                      hintText:
                          'Describe how this persona should behave and answer...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Temperature Slider
                  PocketPrecisionBarSlider(
                    label: 'Temperature',
                    hint:
                        'Higher values produce more creative output, lower values are more precise.',
                    value: temp,
                    min: 0.0,
                    max: 1.2,
                    step: 0.1,
                    decimals: 1,
                    onChanged: (val) => setModalState(() => temp = val),
                  ),
                  const SizedBox(height: 16),

                  // Default Associated Model
                  modelsAsync.when(
                    data: (models) {
                      const defaultSentinel = '__default_model__';
                      UnifiedModel? currentModel;
                      if (selectedModelId != null) {
                        for (final m in models) {
                          if (m.id == selectedModelId) {
                            currentModel = m;
                            break;
                          }
                        }
                      }
                      final currentLabel = currentModel == null
                          ? 'No preference (use default)'
                          : '${currentModel.isLocal ? "📁 " : "☁️ "}${currentModel.name}';
                      return PocketGlassSelectRow(
                        label: 'Associated Model (Optional)',
                        value: currentLabel,
                        onTap: () async {
                          final picked =
                              await PocketGlassPickerSheet.show<String>(
                            context: sheetContext,
                            title: 'Associated Model (Optional)',
                            selectedValue: selectedModelId ?? defaultSentinel,
                            items: [
                              PocketPickerItem<String>(
                                value: defaultSentinel,
                                title: 'No preference (use default)',
                                icon: AppIcons.autoAwesomeRounded.material,
                                iconTone: GlassIconTone.neutral,
                              ),
                              ...models.map(
                                (m) => PocketPickerItem<String>(
                                  value: m.id,
                                  title:
                                      '${m.isLocal ? "📁 " : "☁️ "}${m.name}',
                                  icon: m.isLocal
                                      ? AppIcons.phoneAndroid.material
                                      : AppIcons.cloudOutlined.material,
                                  iconTone: GlassIconTone.neutral,
                                ),
                              ),
                            ],
                          );
                          if (picked != null) {
                            setModalState(() {
                              selectedModelId =
                                  picked == defaultSentinel ? null : picked;
                            });
                          }
                        },
                      );
                    },
                    loading: () => const CircularProgressIndicator(),
                    error: (_, __) => const Text('Error loading models'),
                  ),
                  const SizedBox(height: 24),

                  // Save Action
                  SizedBox(
                    width: double.infinity,
                    child: PocketActionButton(
                      label: isEdit ? 'Save Changes' : 'Create Persona',
                      height: 52,
                      variant: PocketButtonVariant.primary,
                      onPressed: () {
                        if (nameController.text.trim().isEmpty ||
                            promptController.text.trim().isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Please fill in both Name and System Instructions.',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          return;
                        }

                        final updated = ChatPersona(
                          id: persona?.id ?? const Uuid().v4(),
                          name: nameController.text.trim(),
                          systemPrompt: promptController.text.trim(),
                          temperature: temp,
                          avatarIcon: persona?.avatarIcon ?? '🤖',
                          modelId: selectedModelId,
                          avatarSeed: avatarSeed,
                        );

                        HapticFeedback.heavyImpact();
                        ref.read(storageServiceProvider).savePersona(updated);
                        Navigator.pop(sheetContext);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
