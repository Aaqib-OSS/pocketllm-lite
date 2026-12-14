import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/design_system/pocket_design_tokens.dart';
import '../../../../core/providers.dart';
import '../../../../core/widgets/ascii_art_engine/ascii_art_engine.dart';
import '../../../../core/widgets/liquid_glass_chat/liquid_glass_sidebar.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../chat/presentation/widgets/pocket_glass_sidebar.dart';
import '../../../settings/presentation/providers/appearance_provider.dart';
import '../../domain/code_models.dart';
import '../../providers/code_providers.dart';
import '../widgets/background_tasks_sheet.dart';
import '../widgets/device_setup_sheet.dart';
import '../widgets/multi_terminal_sheet.dart';

/// Dedicated Code Mode landing page (`/code`), completely separate from normal
/// chat, styled with Blorple's Liquid Glass design system.
class CodeHomeScreen extends ConsumerStatefulWidget {
  const CodeHomeScreen({super.key});

  @override
  ConsumerState<CodeHomeScreen> createState() => _CodeHomeScreenState();
}

class _CodeHomeScreenState extends ConsumerState<CodeHomeScreen> {
  final LiquidGlassSidebarController _sidebarController =
      LiquidGlassSidebarController();
  final PocketSidebarFilterController _sidebarFilterController =
      PocketSidebarFilterController();
  final TextEditingController _searchCtrl = TextEditingController();
  late final InteractivePuppyController _puppyController;

  final GlobalKey _stageKey = GlobalKey(debugLabel: 'code_puppy_stage');
  final GlobalKey _titleKey = GlobalKey(debugLabel: 'code_puppy_title');
  final GlobalKey _searchBtnKey = GlobalKey(debugLabel: 'code_puppy_search');
  final GlobalKey _menuBtnKey = GlobalKey(debugLabel: 'code_puppy_menu');
  final GlobalKey _pillKey = GlobalKey(debugLabel: 'code_puppy_pill');
  final GlobalKey _emptyPromptKey = GlobalKey(debugLabel: 'code_puppy_empty');
  final GlobalKey _cardKey = GlobalKey(debugLabel: 'code_puppy_card');
  final GlobalKey _fabKey = GlobalKey(debugLabel: 'code_puppy_fab');

  bool _searching = false;
  String _query = '';
  bool _pointerDown = false;
  Offset? _pointerDownPos;
  DateTime? _pointerDownAt;
  bool _wasShowingPuppy = false;

  @override
  void initState() {
    super.initState();
    _puppyController = InteractivePuppyController(
      anchorResolver: _resolvePuppyAnchors,
    );
  }

  @override
  void dispose() {
    _puppyController.dispose();
    _sidebarController.dispose();
    _sidebarFilterController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Rect? _rectInStage(GlobalKey key) {
    final stageObj = _stageKey.currentContext?.findRenderObject();
    final targetObj = key.currentContext?.findRenderObject();
    if (stageObj is! RenderBox ||
        !stageObj.attached ||
        !stageObj.hasSize ||
        stageObj.debugNeedsLayout ||
        targetObj is! RenderBox ||
        !targetObj.attached ||
        !targetObj.hasSize ||
        targetObj.debugNeedsLayout) {
      return null;
    }
    try {
      final topLeft = targetObj.localToGlobal(Offset.zero, ancestor: stageObj);
      return topLeft & targetObj.size;
    } catch (_) {
      return null;
    }
  }

  CodeScreenAnchors _resolvePuppyAnchors() {
    return CodeScreenAnchors(
      titleRect: _rectInStage(_titleKey),
      searchRect: _rectInStage(_searchBtnKey),
      menuRect: _rectInStage(_menuBtnKey),
      pillRect: _rectInStage(_pillKey),
      emptyPromptRect: _rectInStage(_emptyPromptKey),
      cardRect: _rectInStage(_cardKey),
      fabRect: _rectInStage(_fabKey),
    );
  }

  bool _hapticsEnabled() {
    return ref.read(storageServiceProvider).getSetting(
              AppConstants.hapticFeedbackKey,
              defaultValue: true,
            ) ==
        true;
  }

  bool _hitsInteractiveControl(Offset localPos, CodeScreenAnchors anchors) {
    final appBarLimit = LiquidGlassDetachedAppBar.bodyInset(context);
    if (localPos.dy <= appBarLimit) return true;
    final rects = <Rect?>[
      anchors.titleRect,
      anchors.searchRect,
      anchors.menuRect,
      anchors.pillRect,
      anchors.fabRect,
    ];
    for (final rect in rects) {
      if (rect != null && rect.inflate(10).contains(localPos)) {
        return true;
      }
    }
    return false;
  }

  void _startNewSession() {
    HapticFeedback.selectionClick();
    final created = ref.read(codeSessionsProvider.notifier).createNewSession();
    context.push('/code/session/${created.id}');
  }

  void _openTerminalForActiveDevice() {
    final device = ref.read(codeDevicesProvider).activeDevice;
    if (device == null) {
      showConnectDeviceSheet(context, ref);
      return;
    }
    showMultiTerminalSheet(context, device: device);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final devicesState = ref.watch(codeDevicesProvider);
    final sessionsState = ref.watch(codeSessionsProvider);
    final showAsciiAnimations = ref.watch(
      appearanceProvider.select((s) => s.asciiAnimations),
    );
    final runningJobs = ref.watch(runningCodeTasksCountProvider);

    final filteredSessions = sessionsState.sessions.where((s) {
      if (_query.isEmpty) return true;
      return s.title.toLowerCase().contains(_query);
    }).toList(growable: false);

    final hasSessions = sessionsState.sessions.isNotEmpty;
    final showPuppy = showAsciiAnimations && !hasSessions && !_searching;
    if (_wasShowingPuppy && !showPuppy) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _puppyController.resetUiSprings();
      });
    }
    _wasShowingPuppy = showPuppy;

    Widget buildAppBarTitle() {
      const letters = ['C', 'o', 'd', 'e'];
      final baseStyle = theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: colors.onSurface,
      );
      if (!showPuppy) {
        return Text(
          'Code',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: baseStyle,
        );
      }
      return GestureDetector(
        key: _titleKey,
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _puppyController.handleTitleTapped(
            enableHaptics: _hapticsEnabled(),
          );
        },
        child: AnimatedBuilder(
          animation: _puppyController,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < letters.length; i++)
                  Builder(
                    builder: (context) {
                      final dy = _puppyController.titleY[i].x;
                      final rotDeg = _puppyController.titleRot[i].x;
                      final sy = (1.0 - dy * 0.032).clamp(0.78, 1.18);
                      final sx = (1.0 + dy * 0.022).clamp(0.90, 1.14);
                      return Transform(
                        alignment: Alignment.bottomCenter,
                        transform: Matrix4.identity()
                          ..translateByDouble(0.0, dy, 0.0, 1.0)
                          ..rotateZ(rotDeg * math.pi / 180.0)
                          ..scaleByDouble(sx, sy, 1.0, 1.0),
                        child: Text(letters[i], style: baseStyle),
                      );
                    },
                  ),
              ],
            );
          },
        ),
      );
    }

    Widget buildFab() {
      final baseFab = GlassPanel(
        key: _fabKey,
        radius: 999,
        density: GlassDensity.regular,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              if (showPuppy) {
                _puppyController.fabScale.v -= 1.2;
                final fabRect = _rectInStage(_fabKey);
                if (fabRect != null) {
                  _puppyController.notifyControlTapped(
                    fabRect.center,
                    enableHaptics: _hapticsEnabled(),
                  );
                }
              }
              _startNewSession();
            },
            child: const SizedBox(
              width: 58,
              height: 58,
              child: Icon(Icons.add_rounded, size: 28),
            ),
          ),
        ),
      );

      if (!showPuppy) return baseFab;

      return AnimatedBuilder(
        animation: _puppyController,
        builder: (context, child) {
          final dy = _puppyController.fabY.x;
          final rotRad = _puppyController.fabRot.x * math.pi / 180.0;
          final sc = (1.0 + _puppyController.fabScale.x).clamp(0.84, 1.18);
          final peed = _puppyController.fabPeedOn;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..translateByDouble(0.0, dy, 0.0, 1.0)
              ..rotateZ(rotRad)
              ..scaleByDouble(sc, sc, 1.0, 1.0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: peed
                    ? tokens.warning.withValues(alpha: isDark ? 0.22 : 0.24)
                    : colors.surface.withValues(alpha: 0.0),
                border: peed
                    ? Border.all(
                        color: tokens.warning.withValues(alpha: 0.65),
                        width: 1.4,
                      )
                    : null,
              ),
              child: child,
            ),
          );
        },
        child: baseFab,
      );
    }

    final scaffold = Scaffold(
      backgroundColor: colors.surface,
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: 'Code',
        titleWidget: buildAppBarTitle(),
        centerTitle: false,
        bareTitle: true,
        groupActions: false,
        actionSpacing: 6,
        leading: AnimatedBuilder(
          animation: _puppyController,
          builder: (context, child) {
            final dy = showPuppy ? _puppyController.menuY.x : 0.0;
            return Transform.translate(offset: Offset(0, dy), child: child);
          },
          child: IconButton(
            key: _menuBtnKey,
            tooltip: 'Sidebar',
            onPressed: () {
              HapticFeedback.selectionClick();
              if (showPuppy) {
                _puppyController.menuY.v -= 70.0;
                final r = _rectInStage(_menuBtnKey);
                if (r != null) {
                  _puppyController.notifyControlTapped(
                    r.center,
                    enableHaptics: _hapticsEnabled(),
                  );
                }
              }
              _sidebarController.toggle();
            },
            icon:
                Icon(LucideIcons.alignLeft, size: 19, color: colors.onSurface),
          ),
        ),
        actions: [
          AnimatedBuilder(
            animation: _puppyController,
            builder: (context, child) {
              if (!showPuppy) return child!;
              final dy = _puppyController.searchY.x;
              final rotRad = _puppyController.searchRot.x * math.pi / 180.0;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..translateByDouble(0.0, dy, 0.0, 1.0)
                  ..rotateZ(rotRad),
                child: child,
              );
            },
            child: IconButton(
              key: _searchBtnKey,
              tooltip: _searching ? 'Close search' : 'Search sessions',
              onPressed: () {
                HapticFeedback.selectionClick();
                if (showPuppy) {
                  _puppyController.searchY.v -= 75.0;
                  final r = _rectInStage(_searchBtnKey);
                  if (r != null) {
                    _puppyController.notifyControlTapped(
                      r.center,
                      enableHaptics: _hapticsEnabled(),
                    );
                  }
                }
                setState(() {
                  _searching = !_searching;
                  if (!_searching) {
                    _searchCtrl.clear();
                    _query = '';
                  }
                });
              },
              icon: Icon(
                _searching ? LucideIcons.x : LucideIcons.search,
                size: 19,
                color: colors.onSurface,
              ),
            ),
          ),
          _TasksRingButton(
            runningCount: runningJobs,
            onTap: () => showBackgroundTasksSheet(
              context,
              onJumpToTerminal: (job) {
                final dev = devicesState.devices
                    .where((d) => d.id == job.deviceId)
                    .firstOrNull;
                if (dev != null) {
                  showMultiTerminalSheet(
                    context,
                    device: dev,
                    initialSessionId: job.sessionId,
                  );
                }
              },
              onOpenAgentSession: (task) {
                if (task.sessionId.isEmpty || task.sessionId == 'chat') return;
                final query = task.toolCallId != null
                    ? '?toolCallId=${Uri.encodeQueryComponent(task.toolCallId!)}'
                    : '';
                context.push('/code/session/${task.sessionId}$query');
              },
            ),
          ),
          GlassMenuButton<String>(
            tooltip: 'More',
            icon: Icon(LucideIcons.ellipsis, size: 19, color: colors.onSurface),
            itemBuilder: (_) => [
              const GlassMenuItem(
                value: 'tasks',
                label: 'Background tasks',
                icon: LucideIcons.layers,
              ),
              const GlassMenuItem(
                value: 'terminal',
                label: 'Terminals',
                icon: LucideIcons.terminal,
              ),
              const GlassMenuItem(
                value: 'refresh',
                label: 'Refresh devices',
                icon: LucideIcons.refreshCw,
              ),
              const GlassMenuItem(
                value: 'guide',
                label: 'Code Mode Guide',
                icon: LucideIcons.info,
              ),
              const GlassMenuItem.divider(),
              const GlassMenuItem(
                value: 'settings',
                label: 'Settings',
                icon: LucideIcons.settings,
              ),
            ],
            onSelected: (value) {
              switch (value) {
                case 'tasks':
                  showBackgroundTasksSheet(
                    context,
                    onJumpToTerminal: (job) {
                      final dev = devicesState.devices
                          .where((d) => d.id == job.deviceId)
                          .firstOrNull;
                      if (dev != null) {
                        showMultiTerminalSheet(
                          context,
                          device: dev,
                          initialSessionId: job.sessionId,
                        );
                      }
                    },
                    onOpenAgentSession: (task) {
                      if (task.sessionId.isEmpty || task.sessionId == 'chat') {
                        return;
                      }
                      final query = task.toolCallId != null
                          ? '?toolCallId=${Uri.encodeQueryComponent(task.toolCallId!)}'
                          : '';
                      context.push('/code/session/${task.sessionId}$query');
                    },
                  );
                case 'terminal':
                  _openTerminalForActiveDevice();
                case 'refresh':
                  ref.read(codeDevicesProvider.notifier).refreshAll();
                case 'guide':
                  context.push('/code/docs');
                case 'settings':
                  context.push('/settings');
              }
            },
          ),
        ],
      ),
      floatingActionButton: buildFab(),
      body: Padding(
        padding: EdgeInsets.only(
          top: LiquidGlassDetachedAppBar.bodyInset(context) + 6,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_searching)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search sessions…',
                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                    filled: true,
                    fillColor:
                        colors.surfaceContainerHighest.withValues(alpha: 0.5),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                child: GlassPanel(
                  key: _cardKey,
                  radius: 28,
                  density: GlassDensity.thin,
                  shadow: false,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 96),
                    children: [
                      // Devices section
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Devices',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Connect device',
                            onPressed: () =>
                                showConnectDeviceSheet(context, ref),
                            icon: const Icon(Icons.add_rounded, size: 22),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (devicesState.devices.isEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: AnimatedBuilder(
                            animation: _puppyController,
                            builder: (context, child) {
                              if (!showPuppy) return child!;
                              final dy = _puppyController.pillY.x;
                              final rotRad =
                                  _puppyController.pillRot.x * math.pi / 180.0;
                              return Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..translateByDouble(0.0, dy, 0.0, 1.0)
                                  ..rotateZ(rotRad),
                                child: child,
                              );
                            },
                            child: _DevicePill(
                              key: _pillKey,
                              name: 'Connect Termux / Linux',
                              connected: false,
                              icon: LucideIcons.plus,
                              onTap: () {
                                if (showPuppy) {
                                  _puppyController.pillY.v -= 60.0;
                                  final r = _rectInStage(_pillKey);
                                  if (r != null) {
                                    _puppyController.notifyControlTapped(
                                      r.center,
                                      enableHaptics: _hapticsEnabled(),
                                    );
                                  }
                                }
                                showConnectDeviceSheet(context, ref);
                              },
                            ),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0;
                                i < devicesState.devices.length;
                                i++)
                              Builder(
                                builder: (context) {
                                  final device = devicesState.devices[i];
                                  final pill = _DevicePill(
                                    key: i == 0 ? _pillKey : null,
                                    name: device.name,
                                    connected: device.isConnected,
                                    selected: device.id ==
                                        devicesState.activeDevice?.id,
                                    icon: device.backend ==
                                            ShellBackendType.termux
                                        ? LucideIcons.smartphone
                                        : device.backend ==
                                                ShellBackendType.avfLinux
                                            ? LucideIcons.cpu
                                            : LucideIcons.laptop,
                                    onTap: () {
                                      if (i == 0 && showPuppy) {
                                        _puppyController.pillY.v -= 60.0;
                                        final r = _rectInStage(_pillKey);
                                        if (r != null) {
                                          _puppyController.notifyControlTapped(
                                            r.center,
                                            enableHaptics: _hapticsEnabled(),
                                          );
                                        }
                                      }
                                      showDevicePickerSheet(
                                        context,
                                        ref,
                                        selectedDeviceId: device.id,
                                      );
                                    },
                                  );
                                  if (i != 0 || !showPuppy) {
                                    return pill;
                                  }
                                  return AnimatedBuilder(
                                    animation: _puppyController,
                                    builder: (context, child) {
                                      final dy = _puppyController.pillY.x;
                                      final rotRad =
                                          _puppyController.pillRot.x *
                                              math.pi /
                                              180.0;
                                      return Transform(
                                        alignment: Alignment.center,
                                        transform: Matrix4.identity()
                                          ..translateByDouble(0.0, dy, 0.0, 1.0)
                                          ..rotateZ(rotRad),
                                        child: child,
                                      );
                                    },
                                    child: pill,
                                  );
                                },
                              ),
                            if (devicesState.activeDevice != null &&
                                !devicesState.activeDevice!.isConnected)
                              FilledButton.icon(
                                onPressed: () => copyAndStartBridge(
                                  context,
                                  ref,
                                  devicesState.activeDevice!,
                                ),
                                icon: const Icon(LucideIcons.play, size: 14),
                                label: Text(
                                  Localizations.of<AppLocalizations>(
                                        context,
                                        AppLocalizations,
                                      )?.bridgeStartButton ??
                                      'Start bridge',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.onSurface,
                                  foregroundColor: colors.surface,
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                              ),
                          ],
                        ),
                      if (devicesState.activeDevice != null &&
                          devicesState.activeDevice!.hasBridgeUpdate()) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(
                              LucideIcons.arrowUpCircle,
                              size: 16,
                              color: tokens.warning,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                bridgeUpdateHintFor(
                                  context,
                                  devicesState.activeDevice!,
                                ),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () => copyBridgeUpdateCommand(
                                context,
                                ref,
                                devicesState.activeDevice!,
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colors.onSurface,
                                side: BorderSide(color: colors.outlineVariant),
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                Localizations.of<AppLocalizations>(
                                      context,
                                      AppLocalizations,
                                    )?.bridgeUpdateCopyButton ??
                                    'Copy update',
                              ),
                            ),
                          ],
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Recent sessions section
                      Text(
                        'Recent sessions',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),

                      if (filteredSessions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(
                                  LucideIcons.codeXml,
                                  size: 30,
                                  color: colors.onSurfaceVariant,
                                ),
                                const SizedBox(height: 10),
                                if (_query.isNotEmpty || !showAsciiAnimations)
                                  Text(
                                    _query.isNotEmpty
                                        ? 'No matching sessions'
                                        : 'No code sessions yet',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  )
                                else
                                  AnimatedBuilder(
                                    key: _emptyPromptKey,
                                    animation: _puppyController,
                                    builder: (context, _) {
                                      const words = [
                                        'No',
                                        'code',
                                        'sessions',
                                        'yet',
                                      ];
                                      final wordStyle =
                                          theme.textTheme.titleSmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      );
                                      return Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (var i = 0;
                                              i < words.length;
                                              i++) ...[
                                            if (i > 0) const SizedBox(width: 4),
                                            Transform(
                                              alignment: Alignment.center,
                                              transform: Matrix4.identity()
                                                ..translateByDouble(
                                                  0.0,
                                                  _puppyController
                                                      .emptyWordY[i].x,
                                                  0.0,
                                                  1.0,
                                                )
                                                ..rotateZ(
                                                  _puppyController
                                                          .emptyWordRot[i].x *
                                                      math.pi /
                                                      180.0,
                                                ),
                                              child: Text(
                                                words[i],
                                                style: wordStyle,
                                              ),
                                            ),
                                          ],
                                        ],
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        )
                      else
                        for (final session in filteredSessions) ...[
                          _SessionListTile(
                            session: session,
                            device: devicesState.devices
                                .where((d) => d.id == session.deviceId)
                                .firstOrNull,
                            isDark: isDark,
                            tokens: tokens,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(codeSessionsProvider.notifier)
                                  .openSession(session.id);
                              context.push('/code/session/${session.id}');
                            },
                            onDelete: () {
                              ref
                                  .read(codeSessionsProvider.notifier)
                                  .deleteSession(session.id);
                            },
                          ),
                          const SizedBox(height: 8),
                        ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return LiquidGlassSidebarScaffold(
      controller: _sidebarController,
      sidebarHeader: PocketGlassSidebarHeader(
        controller: _sidebarController,
        filterController: _sidebarFilterController,
      ),
      sidebarBody: PocketGlassSidebarBody(
        controller: _sidebarController,
        filterController: _sidebarFilterController,
        isCodeActive: true,
      ),
      body: showPuppy
          ? Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (event) {
                _pointerDown = true;
                _pointerDownPos = event.localPosition;
                _pointerDownAt = DateTime.now();
                _puppyController.handlePointerDown(
                  event.localPosition,
                  interactive: true,
                  enableHaptics: _hapticsEnabled(),
                );
              },
              onPointerMove: (event) {
                _puppyController.handlePointerMove(
                  event.localPosition,
                  isDown: _pointerDown,
                  interactive: true,
                  enableHaptics: _hapticsEnabled(),
                );
              },
              onPointerUp: (event) {
                final downPos = _pointerDownPos;
                final downAt = _pointerDownAt;
                _pointerDown = false;
                _pointerDownPos = null;
                _pointerDownAt = null;
                if (downPos != null && downAt != null) {
                  final moved = (event.localPosition - downPos).distance;
                  final elapsedMs =
                      DateTime.now().difference(downAt).inMilliseconds;
                  if (moved < 12.0 && elapsedMs < 350) {
                    final anchors = _resolvePuppyAnchors();
                    if (!_hitsInteractiveControl(
                      event.localPosition,
                      anchors,
                    )) {
                      _puppyController.handleOpenSpaceTap(
                        event.localPosition,
                        enableHaptics: _hapticsEnabled(),
                      );
                    }
                  }
                }
              },
              onPointerCancel: (_) {
                _pointerDown = false;
                _pointerDownPos = null;
                _pointerDownAt = null;
                _puppyController.handlePointerExit();
              },
              child: Stack(
                key: _stageKey,
                fit: StackFit.expand,
                children: [
                  scaffold,
                  Positioned.fill(
                    child: InteractivePuppyCanvas(
                      controller: _puppyController,
                      dimmedForSessions: false,
                    ),
                  ),
                ],
              ),
            )
          : scaffold,
    );
  }
}

class _DevicePill extends StatelessWidget {
  const _DevicePill({
    super.key,
    required this.name,
    required this.connected,
    required this.icon,
    required this.onTap,
    this.selected = false,
  });

  final String name;
  final bool connected;
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: selected
          ? colors.surfaceBright.withValues(alpha: isDark ? 0.14 : 0.92)
          : colors.surfaceBright.withValues(alpha: isDark ? 0.08 : 0.65),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? colors.onSurface.withValues(alpha: 0.28)
              : colors.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 17, color: colors.onSurface),
                  if (connected)
                    Positioned(
                      right: -3,
                      top: -3,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: tokens.success,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 9),
              Text(
                name,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionListTile extends StatelessWidget {
  const _SessionListTile({
    required this.session,
    required this.device,
    required this.isDark,
    required this.tokens,
    required this.onTap,
    required this.onDelete,
  });

  final CodeSession session;
  final BridgeDevice? device;
  final bool isDark;
  final PocketDesignTokens tokens;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final meta = <String>[
      if (session.isCloudAgent) '${session.engine.displayName} (Cloud)',
      if (session.status == 'running') 'Running',
      if (session.status == 'stopped') 'Stopped',
      if (device != null) device!.name else 'No device',
      session.permissionMode.title,
    ].join(' · ');

    return Material(
      color: colors.surfaceBright.withValues(alpha: isDark ? 0.06 : 0.55),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: () {
          HapticFeedback.mediumImpact();
          showGlassDialog<void>(
            context: context,
            builder: (ctx) => GlassDialog(
              icon: LucideIcons.trash2,
              iconTone: GlassIconTone.destructive,
              title: 'Delete session?',
              content: Text(session.title),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    onDelete();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.error,
                    foregroundColor: colors.onError,
                  ),
                  child: const Text('Delete'),
                ),
              ],
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                session.status == 'running'
                    ? LucideIcons.loader
                    : session.status == 'stopped'
                        ? LucideIcons.triangleAlert
                        : LucideIcons.circleDot,
                size: 16,
                color: session.status == 'running'
                    ? tokens.accent
                    : colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TasksRingButton extends StatelessWidget {
  const _TasksRingButton({
    required this.runningCount,
    required this.onTap,
  });

  final int runningCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = PocketDesignTokens.of(context);
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        IconButton(
          tooltip: 'Background tasks',
          onPressed: onTap,
          icon: runningCount > 0
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: colors.onSurface,
                  ),
                )
              : Icon(
                  LucideIcons.layers,
                  size: 19,
                  color: colors.onSurface,
                ),
        ),
        if (runningCount > 0)
          Positioned(
            right: 4,
            top: 4,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: tokens.success,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '$runningCount',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: colors.onPrimary,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
