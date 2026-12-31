import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/onboarding/release_tour_engine.dart';
import '../../../core/providers.dart';
import '../../../core/router.dart';
import '../../../core/widgets/ascii_art_engine/ascii_art_engine.dart';
import '../../../core/widgets/context_window_packer.dart';
import '../../../core/widgets/keyboard_open_builder.dart';
import '../../../core/widgets/liquid_glass_chat/liquid_glass_sidebar.dart';
import '../../../core/widgets/model_fit_dialog.dart';
import '../../../design_system/design_system.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/model_manager_provider.dart';
import '../../../services/device_model_fit_service.dart';
import '../../../services/storage_service.dart';
import '../../media/presentation/screens/media_gallery_screen.dart';
import '../../settings/presentation/providers/appearance_provider.dart';
import 'dialogs/temporary_chat_dialog.dart';
import 'providers/audio_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/models_provider.dart';
import 'widgets/active_persona_orb.dart';
import 'widgets/chat_body.dart';
import 'widgets/chat_input.dart';
import '../../projects/presentation/widgets/project_sheets.dart';
import '../../lorebooks/presentation/chat_lorebooks_sheet.dart';
import 'widgets/chat_overflow_menu.dart';
import 'widgets/increase_context_sheet.dart';
import 'widgets/model_picker_chip.dart';
import 'widgets/model_setup_sheet.dart';
import 'widgets/pocket_glass_sidebar.dart';
import 'widgets/reply_settings_sheet.dart';
import '../../code/presentation/widgets/agent_consent_sheet.dart';
import '../../code/providers/code_providers.dart';
import '../../code/services/agent_chat_inference_service.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    this.animateChromeEntrance = false,
  });

  /// When `true` (arriving straight from the onboarding shark dive), the
  /// foreground chrome gently fades in while the shark continues swimming
  /// seamlessly underneath without a route cross-fade freeze.
  final bool animateChromeEntrance;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen>
    with WidgetsBindingObserver {
  final LiquidGlassSidebarController _sidebarController =
      LiquidGlassSidebarController();
  final PocketSidebarFilterController _sidebarFilterController =
      PocketSidebarFilterController();
  late final ReleaseTourController _tourController;
  String? _replayableTourVersion;
  GoRouterDelegate? _routerDelegate;
  TtsNotifier? _ttsNotifier;
  bool _wasOnChatRoute = true;

  final GlobalKey _menuBtnKey = GlobalKey(debugLabel: 'tour_menu_btn');
  final GlobalKey _composerKey = GlobalKey(debugLabel: 'tour_composer');
  final GlobalKey _automationsKey = GlobalKey(debugLabel: 'tour_automations');
  final GlobalKey _projectsKey = GlobalKey(debugLabel: 'tour_projects');
  final GlobalKey _sidebarToolsKey =
      GlobalKey(debugLabel: 'tour_sidebar_tools');
  final GlobalKey _modelPickerKey = GlobalKey(debugLabel: 'tour_model_picker');
  final GlobalKey _codeKey = GlobalKey(debugLabel: 'tour_code');
  final GlobalKey _chatMenuKey = GlobalKey(debugLabel: 'tour_chat_menu');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tourController = ReleaseTourController(
      storage: StorageReleaseTourStorage(ref.read(storageServiceProvider)),
      releases: ReleaseTourRegistry.buildReleases(
        composerKey: _composerKey,
        menuButtonKey: _menuBtnKey,
        sidebarToolsKey: _sidebarToolsKey,
        automationsKey: _automationsKey,
        projectsKey: _projectsKey,
        modelPickerKey: _modelPickerKey,
        codeKey: _codeKey,
        chatMenuKey: _chatMenuKey,
        onOpenSidebar: _sidebarController.open,
        onCloseSidebar: _sidebarController.close,
      ),
      onCompleteOrSkip: _sidebarController.close,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_maybeStartReleaseTour());
        _attachRouteListener();
      }
    });
  }

  void _attachRouteListener() {
    try {
      _ttsNotifier = ref.read(ttsProvider.notifier);
      final router = ref.read(routerProvider);
      _routerDelegate = router.routerDelegate;
      _wasOnChatRoute = _isChatLocation(router);
      _routerDelegate?.addListener(_onRouteChanged);
    } catch (_) {
      // Widget tests without GoRouter.
    }
  }

  bool _isChatLocation(GoRouter router) {
    final loc = router.routerDelegate.currentConfiguration.uri.path;
    return loc == '/chat';
  }

  void _onRouteChanged() {
    if (!mounted) return;
    try {
      final router = ref.read(routerProvider);
      final onChat = _isChatLocation(router);
      if (_wasOnChatRoute && !onChat) {
        unawaited(_ttsNotifier?.stop());
      }
      _wasOnChatRoute = onChat;
    } catch (_) {}
  }

  @override
  void dispose() {
    _routerDelegate?.removeListener(_onRouteChanged);
    unawaited(_ttsNotifier?.stop());
    WidgetsBinding.instance.removeObserver(this);
    _sidebarController.dispose();
    _sidebarFilterController.dispose();
    _tourController.dispose();
    super.dispose();
  }

  Future<void> _maybeStartReleaseTour() async {
    try {
      if (widget.animateChromeEntrance) {
        await Future<void>.delayed(const Duration(milliseconds: 650));
        if (!mounted) return;
      }
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      if (_tourController.hasTour(info.version)) {
        setState(() => _replayableTourVersion = info.version);
      }
      await _tourController.maybeStartForVersion(info.version);
    } catch (_) {
      // Ignore in widget tests / environments without platform package info.
    }
  }

  /// The title shown in the top bar: the saved chat's title (it follows
  /// renames), else the first line of the first message, else "New chat".
  static String _resolveTitle(
    StorageService storage,
    String? sessionId,
    String? firstUserLine,
  ) {
    if (sessionId != null) {
      final title = storage.getChatSession(sessionId)?.title.trim();
      if (title != null && title.isNotEmpty) return title;
    }
    return firstUserLine ?? 'New chat';
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      chatProvider.select((s) => s.replyNotice),
      (previous, next) {
        if (next == null) return;
        ref.read(chatProvider.notifier).clearReplyNotice();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next),
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
    );
    ref.listen<ModelFitAssessment?>(
      chatProvider.select((s) => s.modelFitAlert),
      (previous, next) {
        if (next == null || identical(previous, next)) return;
        ref.read(chatProvider.notifier).clearModelFitAlert();
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          final messenger = ScaffoldMessenger.of(context);
          final router = GoRouter.of(context);
          final action = await showModelFitDialog(
            context: context,
            assessment: next,
          );
          if (!mounted) return;
          switch (action) {
            case ModelFitPickSuggestion(:final suggestion):
              if (suggestion.isInstalled) {
                ref.read(chatProvider.notifier).setModel(suggestion.id);
                ref.read(modelManagerProvider.notifier).unloadActiveModel();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Switched to ${suggestion.name}.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              } else {
                router.push('/settings/model-catalog');
              }
            case ModelFitOpenStore():
              router.push('/settings/model-catalog');
            case ModelFitCancelled():
            case ModelFitProceedAnyway():
              break;
          }
        });
      },
    );

    final selectedModel = ref.watch(
      chatProvider.select((s) => s.selectedModel),
    );
    final hasConversation = ref.watch(
      chatProvider.select((s) => s.messages.isNotEmpty || s.isGenerating),
    );
    final hasMessages = ref.watch(
      chatProvider.select((s) => s.messages.isNotEmpty),
    );
    final isTemporary = ref.watch(
      chatProvider.select((s) => s.isTemporary),
    );
    final showAsciiAnimations = ref.watch(
      appearanceProvider.select((s) => s.asciiAnimations),
    );
    final modelsAsync = ref.watch(unifiedModelsProvider);
    final activeLoadedId = ref.watch(
      modelManagerProvider.select((s) => s.activeLoadedId),
    );

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final sessionId = ref.watch(chatProvider.select((s) => s.currentSessionId));
    final firstUserLine = ref.watch(
      chatProvider.select((s) {
        for (final m in s.messages) {
          if (m.role == 'user' && m.content.trim().isNotEmpty) {
            return m.content.trim().split('\n').first;
          }
        }
        return null;
      }),
    );
    final storage = ref.watch(storageServiceProvider);
    final pageColor = isDark
        ? AsciiEnginePalette.dark.frameBg
        : AsciiEnginePalette.light.frameBg;

    void haptic() {
      if (ref.read(storageServiceProvider).getSetting(
            AppConstants.hapticFeedbackKey,
            defaultValue: true,
          )) {
        HapticFeedback.selectionClick();
      }
    }

    return AnimatedBuilder(
      animation: _tourController,
      builder: (context, child) {
        return PopScope(
          canPop: !_tourController.isBlockingOverlay,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _tourController.isBlockingOverlay) {
              unawaited(_tourController.skip());
            }
          },
          child: child!,
        );
      },
      child: ReleaseTourOverlay(
        controller: _tourController,
        child: LiquidGlassSidebarScaffold(
          controller: _sidebarController,
          pageColor: pageColor,
          sidebarHeader: PocketGlassSidebarHeader(
            controller: _sidebarController,
            filterController: _sidebarFilterController,
          ),
          sidebarBody: PocketGlassSidebarBody(
            controller: _sidebarController,
            filterController: _sidebarFilterController,
            toolsTileKey: _sidebarToolsKey,
            codeTileKey: _codeKey,
            automationsTileKey: _automationsKey,
            projectsHeaderKey: _projectsKey,
            onReplayTour: _replayableTourVersion == null
                ? null
                : () => unawaited(
                      _tourController.startTour(
                        _replayableTourVersion!,
                        force: true,
                      ),
                    ),
          ),
          body: Scaffold(
            backgroundColor: pageColor,
            body: Stack(
              fit: StackFit.expand,
              children: [
                // Full-bleed autonomous + touch-reactive ASCII & Halftone Bitmap Shark.
                // Crisp & interactive in the empty stage; smoothly dims to 0.13
                // opacity and ignores pointer hits during active conversations.
                if (showAsciiAnimations)
                  Positioned.fill(
                    // The keyboard pushes the welcome text onto the shark.
                    child: KeyboardOpenBuilder(
                      builder: (context, keyboardOpen) =>
                          InteractiveSharkCanvas(
                        dimmedForActiveChat: hasConversation || keyboardOpen,
                        interactive: !hasConversation,
                      ),
                    ),
                  ),

                // Foreground Chat UI (fades smoothly over the live swimming
                // shark when arriving directly from the onboarding dive).
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: widget.animateChromeEntrance ? 0.0 : 1.0,
                    end: 1.0,
                  ),
                  duration: widget.animateChromeEntrance
                      ? const Duration(milliseconds: 360)
                      : Duration.zero,
                  curve: Curves.easeOutCubic,
                  builder: (context, t, child) {
                    if (t >= 0.999) return child!;
                    return Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, (1.0 - t) * 14.0),
                        child: child,
                      ),
                    );
                  },
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        // Minimal sleek top bar
                        Padding(
                          // The tiles are 42 dp with a 48 dp touch area.
                          padding: const EdgeInsets.fromLTRB(11, 5, 7, 3),
                          child: Row(
                            children: [
                              LiquidGlassSquareButton(
                                key: _menuBtnKey,
                                icon: LucideIcons.alignLeft,
                                tooltip: AppLocalizations.of(context).history,
                                onTap: () {
                                  haptic();
                                  _sidebarController.toggle();
                                },
                              ),
                              const SizedBox(width: 5),
                              const ActivePersonaOrb(size: 32),
                              const SizedBox(width: 8),
                              Expanded(
                                key: _modelPickerKey,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: modelsAsync.when(
                                    skipLoadingOnReload: true,
                                    data: (models) {
                                      if (models.isNotEmpty &&
                                          !models.any(
                                              (m) => m.id == selectedModel)) {
                                        final fallback = models.first.id;
                                        Future.microtask(
                                          () => ref
                                              .read(chatProvider.notifier)
                                              .setModel(fallback),
                                        );
                                      }
                                      return ValueListenableBuilder(
                                        valueListenable:
                                            storage.chatBoxListenable,
                                        builder: (context, _, __) =>
                                            ModelPickerChip(
                                          title: hasConversation
                                              ? _resolveTitle(
                                                  storage,
                                                  sessionId,
                                                  firstUserLine,
                                                )
                                              : null,
                                          temporaryLabel: isTemporary
                                              ? AppLocalizations.of(context)
                                                  .temporaryChatBadge
                                              : null,
                                          models: models,
                                          selectedId: selectedModel,
                                          activeLoadedId: activeLoadedId,
                                          onGetModels: () =>
                                              showModelSetupSheet(context),
                                          onSelected: (newModel) async {
                                            if (newModel == selectedModel) {
                                              return;
                                            }
                                            final agent =
                                                AgentChatInferenceService.parse(
                                              newModel,
                                            );
                                            if (agent != null) {
                                              final consents = ref.read(
                                                cloudAgentConsentsProvider
                                                    .notifier,
                                              );
                                              if (!consents
                                                  .hasConsent(agent.kind)) {
                                                // The picker may rebuild while
                                                // the sheet is open; use the
                                                // screen's own context.
                                                final ok =
                                                    await showAgentConsentSheet(
                                                  this.context,
                                                  engine: agent.kind,
                                                );
                                                if (!ok || !mounted) {
                                                  return;
                                                }
                                                await consents.setConsent(
                                                  agent.kind,
                                                  true,
                                                );
                                              }
                                            }
                                            ref
                                                .read(chatProvider.notifier)
                                                .setModel(newModel);
                                            final activeId = ref
                                                .read(modelManagerProvider)
                                                .activeLoadedId;
                                            if (activeId != null &&
                                                activeId != newModel) {
                                              ref
                                                  .read(modelManagerProvider
                                                      .notifier)
                                                  .unloadActiveModel();
                                            }
                                          },
                                        ),
                                      );
                                    },
                                    loading: () => const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                    error: (e, s) => ActionChip(
                                      avatar: AppIcon(
                                        AppIcons.errorOutlineRounded,
                                        color: colorScheme.error,
                                      ),
                                      label: const Text('Models unavailable'),
                                      onPressed: () =>
                                          showModelSetupSheet(context),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 1),
                              LiquidGlassSquareButton(
                                icon: LucideIcons.squarePen,
                                tooltip: 'New chat',
                                onTap: () async {
                                  haptic();
                                  if (!await confirmLeaveTemporaryChat(
                                    context,
                                    ref,
                                  )) {
                                    return;
                                  }
                                  // A new chat stays in the open chat's project.
                                  ref.read(chatProvider.notifier).newChat(
                                        projectId: ref
                                            .read(chatProvider)
                                            .currentProjectId,
                                      );
                                },
                              ),
                              ChatOverflowMenu(
                                key: _chatMenuKey,
                                modelLoaded: activeLoadedId != null,
                                isTemporary: isTemporary,
                                hasConversation: hasConversation,
                                hasMessages: hasMessages,
                                onSelected: (action) async {
                                  haptic();
                                  switch (action) {
                                    case ChatMenuAction.temporaryChat:
                                      ref
                                          .read(chatProvider.notifier)
                                          .setTemporaryMode(!isTemporary);
                                    case ChatMenuAction.keepTemporaryChat:
                                      await ref
                                          .read(chatProvider.notifier)
                                          .keepTemporaryChat();
                                    case ChatMenuAction.replySettings:
                                      showReplySettingsSheet(context);
                                    case ChatMenuAction.lorebooks:
                                      showChatLorebooksSheet(context);
                                    case ChatMenuAction.contextWindow:
                                      final chatState = ref.read(chatProvider);
                                      final lorebookTokens =
                                          chatState.lastLorebookTokens > 0
                                              ? chatState.lastLorebookTokens
                                              : ref
                                                  .read(chatProvider.notifier)
                                                  .evaluateLorebooksForMessages(
                                                    chatState.messages,
                                                    contextWindow: chatState
                                                        .activeContextLength,
                                                  )
                                                  .totalTokens;
                                      showIncreaseContextSheet(
                                        context,
                                        toolTokensSaved:
                                            chatState.lastToolTokensSaved,
                                        liveItems: buildLiveContextBlocks(
                                          systemPrompt: chatState.systemPrompt,
                                          messages: chatState.messages,
                                          toolSchemaTokens: chatState
                                                  .lastSelectedToolTokens ??
                                              (chatState.useTools ? 420 : 0),
                                          lorebookTokens: lorebookTokens,
                                        ),
                                      );
                                    case ChatMenuAction.moveToProject:
                                      final sessionId = ref
                                          .read(chatProvider)
                                          .currentSessionId;
                                      final session = sessionId == null
                                          ? null
                                          : ref
                                              .read(storageServiceProvider)
                                              .getChatSession(sessionId);
                                      showMoveToProjectSheet(
                                        context,
                                        ref,
                                        session: session,
                                      );
                                    case ChatMenuAction.mediaGallery:
                                      final sessionId = ref
                                          .read(chatProvider)
                                          .currentSessionId;
                                      if (sessionId == null) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                                'No media yet for this chat.'),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                        return;
                                      }
                                      final session = ref
                                          .read(storageServiceProvider)
                                          .getChatSession(sessionId);
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              MediaGalleryScreen(
                                            chatId: sessionId,
                                            chatTitle: session?.title ?? 'Chat',
                                          ),
                                        ),
                                      );
                                    case ChatMenuAction.appSettings:
                                      context.push('/settings');
                                    case ChatMenuAction.unloadModel:
                                      ref
                                          .read(modelManagerProvider.notifier)
                                          .unloadActiveModel();
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Local model unloaded from memory.',
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ComposerStage(
                            body: const ChatBody(),
                            composer: ChatInput(composerKey: _composerKey),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
