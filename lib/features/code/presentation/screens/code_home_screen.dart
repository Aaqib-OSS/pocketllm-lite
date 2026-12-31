import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/design_system/pocket_design_system.dart';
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
        targetObj is! RenderBox ||
        !targetObj.attached ||
        !targetObj.hasSize) {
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
    return ref
            .read(storageServiceProvider)
            .getSetting(AppConstants.hapticFeedbackKey, defaultValue: true) ==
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

    ref.watch(codeDevicesLiveProvider);
    ref.watch(
      codeDevicesProvider.select((s) => (s.devices, s.activeDeviceId)),
    );
    final devicesState = ref.read(codeDevicesProvider);
    final sessions = ref.watch(codeSessionsProvider.select((s) => s.sessions));
    final showAsciiAnimations = ref.watch(
      appearanceProvider.select((s) => s.asciiAnimations),
    );
    final runningJobs = ref.watch(runningCodeTasksCountProvider);

    final filteredSessions = sessions.where((s) {
      if (_query.isEmpty) return true;
      return s.title.toLowerCase().contains(_query);
    }).toList(growable: false);

    final hasSessions = sessions.isNotEmpty;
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
      // Read as one word, not letter by letter.
      return Semantics(
        label: 'Code',
        excludeSemantics: true,
        child: GestureDetector(
          key: _titleKey,
          behavior: HitTestBehavior.opaque,
          // Only plays with the animation.
          excludeFromSemantics: true,
          onTap: () {
            _puppyController.handleTitleTapped(
                enableHaptics: _hapticsEnabled());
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
              child: Icon(
                Icons.add_rounded,
                size: 28,
                semanticLabel: 'New session',
              ),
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
            icon: Icon(
              LucideIcons.alignLeft,
              size: 19,
              color: colors.onSurface,
            ),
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
            child: AppIconButton(
              key: _searchBtnKey,
              icon: _searching ? AppIcons.closeRounded : AppIcons.searchRounded,
              tooltip: _searching ? 'Close search' : 'Search sessions',
              size: 19,
              color: colors.onSurface,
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
              GlassMenuItem(
                value: 'usage',
                label: AppLocalizations.of(context).usageTitle,
                icon: LucideIcons.chartNoAxesColumn,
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
                case 'usage':
                  context.push('/code/usage');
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
                    fillColor: colors.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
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
                  child: ScrollFade(
                      child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 96),
                    children: [
                      // Devices section
                      Text(
                        'Devices',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Builder(
                        builder: (anchorCtx) {
                          final activeDevice = devicesState.activeDevice;
                          final row = _CodeDeviceSwitcherRow(
                            key: _pillKey,
                            name: activeDevice?.name ?? 'Add device',
                            icon: activeDevice == null
                                ? LucideIcons.laptop
                                : _deviceIcon(activeDevice.backend),
                            connected: activeDevice?.isConnected ?? false,
                            hasDevice: activeDevice != null,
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
                              _showCodeDevicePopover(anchorCtx);
                            },
                          );
                          if (!showPuppy) return row;
                          return AnimatedBuilder(
                            animation: _puppyController,
                            builder: (context, child) {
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
                            child: row,
                          );
                        },
                      ),
                      if (devicesState.activeDevice != null &&
                          !devicesState.activeDevice!.isConnected) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: PocketActionButton(
                            label: Localizations.of<AppLocalizations>(
                                  context,
                                  AppLocalizations,
                                )?.bridgeStartButton ??
                                'Start bridge',
                            icon: LucideIcons.play,
                            height: 40,
                            variant: PocketButtonVariant.primary,
                            onPressed: () => copyAndStartBridge(
                              context,
                              ref,
                              devicesState.activeDevice!,
                            ),
                          ),
                        ),
                      ],
                      if (devicesState.activeDevice != null &&
                          (devicesState.activeDevice!.mayFailToStart ||
                              devicesState.activeDevice!
                                  .hasBridgeUpdate())) ...[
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
                            PocketActionButton(
                              label: Localizations.of<AppLocalizations>(
                                    context,
                                    AppLocalizations,
                                  )?.bridgeUpdateCopyButton ??
                                  'Copy update',
                              height: 34,
                              variant: PocketButtonVariant.secondary,
                              onPressed: () => copyBridgeUpdateCommand(
                                context,
                                ref,
                                devicesState.activeDevice!,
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
                                  Semantics(
                                    label: 'No code sessions yet',
                                    excludeSemantics: true,
                                    child: AnimatedBuilder(
                                      key: _emptyPromptKey,
                                      animation: _puppyController,
                                      builder: (context, _) {
                                        const words = [
                                          'No',
                                          'code',
                                          'sessions',
                                          'yet',
                                        ];
                                        final wordStyle = theme
                                            .textTheme.titleSmall
                                            ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                        );
                                        return Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            for (var i = 0;
                                                i < words.length;
                                                i++) ...[
                                              if (i > 0)
                                                const SizedBox(width: 4),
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
                  )),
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

  IconData _deviceIcon(ShellBackendType backend) {
    return switch (backend) {
      ShellBackendType.termux => LucideIcons.smartphone,
      ShellBackendType.avfLinux => LucideIcons.cpu,
      ShellBackendType.custom => LucideIcons.laptop,
    };
  }

  Future<void> _showCodeDevicePopover(BuildContext anchorContext) async {
    final box = anchorContext.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final devicesState = ref.read(codeDevicesProvider);
    HapticFeedback.selectionClick();

    final action = await Navigator.of(context).push<_DevicePopoverAction>(
      _CodeDevicePopoverRoute(
        anchor: anchor,
        devices: devicesState.devices,
        activeDeviceId: devicesState.activeDevice?.id,
        barrierLabel: MaterialLocalizations.of(
          context,
        ).modalBarrierDismissLabel,
        capturedThemes: InheritedTheme.capture(
          from: context,
          to: Navigator.of(context).context,
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _SelectDeviceAction(:final deviceId):
        await ref
            .read(codeDevicesProvider.notifier)
            .selectActiveDevice(deviceId);
      case _ManageDeviceAction(:final deviceId):
        await showDevicePickerSheet(context, ref, selectedDeviceId: deviceId);
      case _AddDeviceAction():
        await showConnectDeviceSheet(context, ref);
    }
  }
}

sealed class _DevicePopoverAction {
  const _DevicePopoverAction();
}

class _SelectDeviceAction extends _DevicePopoverAction {
  const _SelectDeviceAction(this.deviceId);
  final String deviceId;
}

class _ManageDeviceAction extends _DevicePopoverAction {
  const _ManageDeviceAction(this.deviceId);
  final String deviceId;
}

class _AddDeviceAction extends _DevicePopoverAction {
  const _AddDeviceAction();
}

class _CodeDeviceSwitcherRow extends StatelessWidget {
  const _CodeDeviceSwitcherRow({
    super.key,
    required this.name,
    required this.icon,
    required this.connected,
    required this.hasDevice,
    required this.onTap,
  });

  final String name;
  final IconData icon;
  final bool connected;
  final bool hasDevice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);

    return Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
          child: Row(
            children: [
              _DeviceStatusIcon(
                icon: icon,
                connected: connected,
                showDot: hasDevice,
                connectedColor: tokens.success,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                LucideIcons.chevronsUpDown,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeviceStatusIcon extends StatelessWidget {
  const _DeviceStatusIcon({
    required this.icon,
    required this.connected,
    required this.showDot,
    required this.connectedColor,
    this.size = 20,
  });

  final IconData icon;
  final bool connected;
  final bool showDot;
  final Color connectedColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon, size: size, color: colors.onSurface),
        if (showDot)
          Positioned(
            right: -3,
            top: -3,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: connected
                    ? connectedColor
                    : colors.onSurfaceVariant.withValues(alpha: 0.45),
                shape: BoxShape.circle,
                border: Border.all(color: colors.surface, width: 1.2),
              ),
            ),
          ),
      ],
    );
  }
}

class _CodeDevicePopoverRoute extends PopupRoute<_DevicePopoverAction> {
  _CodeDevicePopoverRoute({
    required this.anchor,
    required this.devices,
    required this.activeDeviceId,
    required this.barrierLabel,
    required this.capturedThemes,
  });

  final Rect anchor;
  final List<BridgeDevice> devices;
  final String? activeDeviceId;
  final CapturedThemes capturedThemes;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 220);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 150);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return capturedThemes.wrap(
      _CodeDevicePopoverLayout(
        anchor: anchor,
        devices: devices,
        activeDeviceId: activeDeviceId,
        animation: animation,
      ),
    );
  }
}

class _CodeDevicePopoverLayout extends StatelessWidget {
  const _CodeDevicePopoverLayout({
    required this.anchor,
    required this.devices,
    required this.activeDeviceId,
    required this.animation,
  });

  final Rect anchor;
  final List<BridgeDevice> devices;
  final String? activeDeviceId;
  final Animation<double> animation;

  IconData _iconFor(ShellBackendType backend) {
    return switch (backend) {
      ShellBackendType.termux => LucideIcons.smartphone,
      ShellBackendType.avfLinux => LucideIcons.cpu,
      ShellBackendType.custom => LucideIcons.laptop,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final screen = media.size;
    final padding = media.padding;
    const margin = 14.0;
    const gap = 6.0;
    final width = math.min(276.0, screen.width - margin * 2);
    final left = (anchor.right - width).clamp(
      margin,
      screen.width - width - margin,
    );
    final maxHeight = math.max(
      140.0,
      screen.height - anchor.bottom - padding.bottom - margin - gap,
    );

    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return Stack(
      children: [
        Positioned(
          left: left.toDouble(),
          top: anchor.bottom + gap,
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
              alignment: Alignment.topRight,
              child: SizedBox(
                width: width,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  child: GlassPanel(
                    radius: 22,
                    density: GlassDensity.thick,
                    shadow: true,
                    child: Material(
                      type: MaterialType.transparency,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final device in devices) ...[
                              _PopoverDeviceTile(
                                name: device.name,
                                icon: _iconFor(device.backend),
                                connected: device.isConnected,
                                selected: device.id == activeDeviceId,
                                connectedColor: tokens.success,
                                isDark: isDark,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  Navigator.of(
                                    context,
                                  ).pop(_SelectDeviceAction(device.id));
                                },
                                onManage: () {
                                  HapticFeedback.selectionClick();
                                  Navigator.of(
                                    context,
                                  ).pop(_ManageDeviceAction(device.id));
                                },
                              ),
                            ],
                            if (devices.isNotEmpty) const SizedBox(height: 6),
                            Material(
                              type: MaterialType.transparency,
                              borderRadius: BorderRadius.circular(14),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  Navigator.of(
                                    context,
                                  ).pop(const _AddDeviceAction());
                                },
                                borderRadius: BorderRadius.circular(14),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        LucideIcons.plus,
                                        size: 18,
                                        color: colors.onSurface,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          'Add device',
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w500,
                                            color: colors.onSurface,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PopoverDeviceTile extends StatelessWidget {
  const _PopoverDeviceTile({
    required this.name,
    required this.icon,
    required this.connected,
    required this.selected,
    required this.connectedColor,
    required this.isDark,
    required this.onTap,
    required this.onManage,
  });

  final String name;
  final IconData icon;
  final bool connected;
  final bool selected;
  final Color connectedColor;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: selected
            ? colors.onSurface.withValues(alpha: isDark ? 0.12 : 0.07)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onManage,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                _DeviceStatusIcon(
                  icon: icon,
                  connected: connected,
                  showDot: true,
                  connectedColor: connectedColor,
                  size: 18,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                if (selected)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      LucideIcons.check,
                      size: 17,
                      color: colors.onSurface,
                    ),
                  ),
                AppIconButton(
                  icon: AppIcons.moreVertRounded,
                  tooltip: 'Device details',
                  size: 18,
                  color: colors.onSurfaceVariant,
                  onPressed: onManage,
                ),
              ],
            ),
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
    required this.onTap,
    required this.onDelete,
  });

  final CodeSession session;
  final BridgeDevice? device;
  final bool isDark;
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
                PocketActionButton(
                  label: 'Cancel',
                  variant: PocketButtonVariant.secondary,
                  onPressed: () => Navigator.pop(ctx),
                ),
                PocketActionButton(
                  label: 'Delete',
                  variant: PocketButtonVariant.danger,
                  onPressed: () {
                    Navigator.pop(ctx);
                    onDelete();
                  },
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
                    ? colors.onSurface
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
  const _TasksRingButton({required this.runningCount, required this.onTap});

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
              : Icon(LucideIcons.layers, size: 19, color: colors.onSurface),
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
                    color: colors.surface,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
