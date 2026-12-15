import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../services/local_memory_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/providers.dart';

class MemoryInspectorScreen extends ConsumerStatefulWidget {
  const MemoryInspectorScreen({super.key});

  @override
  ConsumerState<MemoryInspectorScreen> createState() =>
      _MemoryInspectorScreenState();
}

class _MemoryInspectorScreenState extends ConsumerState<MemoryInspectorScreen> {
  MemoryType? _selectedCategory;

  void _showAddMemoryDialog() {
    final controller = TextEditingController();
    MemoryType category = MemoryType.personalFact;

    showGlassDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => GlassDialog.alert(
          title: const Text('Add Memory Entry'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PocketGlassSelectRow(
                label: 'Category',
                value: category.displayName,
                onTap: () async {
                  final picked = await PocketGlassPickerSheet.show<MemoryType>(
                    context: dialogContext,
                    title: 'Category',
                    selectedValue: category,
                    items: MemoryType.values
                        .map(
                          (t) => PocketPickerItem<MemoryType>(
                            value: t,
                            title: t.displayName,
                            icon: Icons.label_outline,
                          ),
                        )
                        .toList(growable: false),
                  );
                  if (picked != null) {
                    setDialogState(() => category = picked);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Fact / Instruction',
                  hintText:
                      'e.g. Prefers Python code examples with typing hints',
                ),
              ),
            ],
          ),
          actions: [
            PocketActionButton(
              label: 'Cancel',
              variant: PocketButtonVariant.secondary,
              onPressed: () => Navigator.pop(dialogContext),
            ),
            PocketActionButton(
              label: 'Save Memory',
              onPressed: () async {
                if (controller.text.trim().isNotEmpty) {
                  final mem = UserMemoryEntry(
                    id: 'mem_${DateTime.now().millisecondsSinceEpoch}',
                    type: category,
                    subject: 'user',
                    fact: controller.text.trim(),
                    confidence: 1.0,
                    createdAt: DateTime.now(),
                  );
                  await LocalMemoryService().saveMemory(mem);
                  if (mounted) setState(() {});
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final toggleStyle = LiquidGlassToggleStyle.compact.copyWith(
      activeColor: colors.onSurface,
      thumbColor: colors.surface,
      glyphOnColor: colors.surface,
    );
    final memoryService = LocalMemoryService();
    final memories = memoryService.getMemories(type: _selectedCategory);
    final storage = ref.watch(storageServiceProvider);
    final autoExtraction = storage.getSetting(
          AppConstants.autoMemoryExtractionKey,
          defaultValue: false,
        ) ==
        true;

    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'Local Memory Inspector',
        actions: [
          AppIconButton(
            icon: AppIcons.addRounded,
            tooltip: 'Add Memory Entry',
            size: 19,
            onPressed: _showAddMemoryDialog,
          ),
        ],
      ),
      body: Padding(
        padding: EdgeInsets.only(top: topInset),
        child: Column(
          children: [
            const M3SectionHeader(
              title: 'Memory controls',
              icon: Icons.shield_outlined,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GlassPanel(
                radius: 22,
                child: Material(
                  type: MaterialType.transparency,
                  child: LiquidGlassToggleListTile(
                    style: toggleStyle,
                    title: const Text('Automatic local extraction'),
                    value: autoExtraction,
                    onChanged: (value) async {
                      await storage.saveSetting(
                        AppConstants.autoMemoryExtractionKey,
                        value,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              ),
            ),
            const M3SectionHeader(
              title: 'Saved memories',
              icon: Icons.memory_rounded,
            ),
            // Category filter pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Semantics(
                      selected: _selectedCategory == null,
                      child: PocketActionButton(
                        label: 'All Categories',
                        height: 36,
                        variant: _selectedCategory == null
                            ? PocketButtonVariant.primary
                            : PocketButtonVariant.secondary,
                        onPressed: () =>
                            setState(() => _selectedCategory = null),
                      )),
                  const SizedBox(width: 8),
                  ...MemoryType.values.map((cat) {
                    final selected = _selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Semantics(
                          selected: selected,
                          child: PocketActionButton(
                            label: cat.displayName,
                            height: 36,
                            variant: selected
                                ? PocketButtonVariant.primary
                                : PocketButtonVariant.secondary,
                            onPressed: () {
                              setState(() {
                                _selectedCategory = selected ? null : cat;
                              });
                            },
                          )),
                    );
                  }),
                ],
              ),
            ),
            Expanded(
              child: memories.isEmpty
                  ? const M3EmptyState(
                      icon: Icons.memory_outlined,
                      title: 'No saved memories',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: memories.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final mem = memories[index];
                        return GlassPanel(
                          radius: 20,
                          child: Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                              title: Text(mem.fact),
                              subtitle: Text(
                                '${mem.type.displayName} • Confidence: ${(mem.confidence * 100).toInt()}% • Created: ${mem.createdAt.day}/${mem.createdAt.month}/${mem.createdAt.year}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  LiquidGlassToggle(
                                    value: mem.enabled,
                                    style: toggleStyle,
                                    onChanged: (val) async {
                                      await memoryService.toggleMemory(
                                          mem.id, val);
                                      if (!mounted) return;
                                      setState(() {});
                                    },
                                  ),
                                  AppIconButton(
                                    icon: AppIcons.deleteOutlineRounded,
                                    tooltip: 'Delete memory',
                                    color: colors.error,
                                    onPressed: () async {
                                      await memoryService.deleteMemory(mem.id);
                                      if (!mounted) return;
                                      setState(() {});
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
