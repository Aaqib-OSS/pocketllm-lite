import 'core/build_config.dart';
import 'features/model_browser/providers/download_resume_provider.dart';
import 'core/localization/app_locale.dart';
import 'l10n/app_localizations.dart';
import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry, kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show SystemChrome, SystemUiMode, SystemUiOverlayStyle, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_constants.dart';
import 'core/navigation.dart';
import 'core/theme/app_theme.dart';
import 'design_system/design_system.dart';
import 'core/recent_closes.dart';
import 'core/router.dart';
import 'features/connected_apps/connected_apps_provider.dart';
import 'features/launcher/launcher_provider.dart';
import 'features/cloud_backup/cloud_backup_controller.dart';
import 'features/sharing/providers/share_provider.dart';
import 'features/code/providers/code_providers.dart';
import 'core/providers.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/update_dialog.dart';
import 'services/interrupted_reply_store.dart';
import 'services/storage_service.dart';
import 'services/error_log_service.dart';
import 'services/update_service.dart';

import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'services/model_storage_service.dart';
import 'services/network_policy_service.dart';
import 'services/local_memory_service.dart';
import 'services/app_secret_service.dart';
import 'services/automation_isolate_bridge.dart';
import 'services/automation_scheduler.dart';
import 'services/background_task_service.dart';

bool _isUpdateDialogOpen = false;

void main() async {
  // Keeps the unused weights of the icon font out of the app.
  LucideIcons.forceCompileTimeTreeShaking();
  // Release builds write nothing to logcat: prompts, file paths and model
  // output must not leak through `adb logcat`. Errors still reach the local
  // error log.
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  // PulsoIcon's licence asks to be shipped with the app. Registering it here
  // makes it appear on the Open-source licenses page.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['PulsoIcon (animated icons) and the icon sets it builds on'],
      await rootBundle.loadString('third_party/pulsoicon/LICENSE'),
    );
  });

  // Inkfolk's MIT licence asks to be shipped with the app. Registering it here
  // makes it appear on the Open-source licenses page.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Inkfolk (deterministic SVG portraits)'],
      await rootBundle.loadString('third_party/inkfolk/LICENSE'),
    );
  });

  // A background automation check may be using the boxes; wait for it.
  await AutomationIsolateBridge.claimForApp();
  final storageService = StorageService();
  await storageService.init();
  final backgroundTaskService = BackgroundTaskService();
  final errorLogService = ErrorLogService();
  await (
    LocalMemoryService().init(storageService),
    errorLogService.init(),
    // A reply that was being written when the app last stopped is saved to its
    // chat, before that chat can be opened.
    InterruptedReplyStore(storageService).recover(),
  ).wait;
  _installErrorLogging(errorLogService);

  AppIconStyleSetting.value = storageService.getSetting(
            AppConstants.animatedIconsKey,
            defaultValue: true,
          ) ==
          false
      ? AppIconStyle.classic
      : AppIconStyle.animated;

  NetworkPolicyService().init(storageService);

  final automationScheduler = AutomationScheduler();

  runApp(
    ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storageService),
        backgroundTaskServiceProvider.overrideWithValue(backgroundTaskService),
        errorLogServiceProvider.overrideWithValue(errorLogService),
        automationSchedulerProvider.overrideWithValue(automationScheduler),
      ],
      child: const PocketLLMApp(),
    ),
  );

  // Keep the native splash up until Flutter has actually painted its first
  // frame. Removing it before runApp leaves a blank frame while the router and
  // theme are built.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    FlutterNativeSplash.remove();
    unawaited(_afterFirstFrame(
      storageService,
      backgroundTaskService,
      automationScheduler,
    ));
  });

  // Check for updates only if explicitly allowed and not in Strict Offline Mode.
  if (BuildConfig.updaterAvailable &&
      !NetworkPolicyService().isStrictOfflineMode &&
      NetworkPolicyService().isAutoUpdateCheckEnabled) {
    Future.delayed(const Duration(seconds: 3), () {
      _checkForUpdates();
    });
  }
}

/// What the first screen does not need.
Future<void> _afterFirstFrame(
  StorageService storage,
  BackgroundTaskService tasks,
  AutomationScheduler automations,
) async {
  Future<void> step(String name, Future<void> Function() run) async {
    try {
      await run();
    } catch (e) {
      debugPrint('$name skipped: $e');
    }
  }

  await Future.wait([
    step('Background tasks', tasks.init),
    step('Key move',
        () => const AppSecretService().migrateLegacySecrets(storage)),
    step('Automation scheduler',
        () => automations.syncAll(storage.getAutomations())),
  ]);
  // Later still, so it does not compete with the first taps.
  await Future<void>.delayed(const Duration(seconds: 2));
  await step('Chat tidy-up', () async {
    int? free;
    try {
      free = await ModelStorageService.instance.getAvailableDiskSpace();
    } catch (_) {
      // Unknown on this system.
    }
    await storage.tidyUp(freeBytes: free);
  });
}

// Check for updates from GitHub releases
Future<void> _checkForUpdates() async {
  if (_isUpdateDialogOpen || NetworkPolicyService().isStrictOfflineMode) return;
  try {
    final updateService = UpdateService();
    final result = await updateService.checkForUpdates();

    if (result.updateAvailable && result.release != null) {
      unawaited(updateService.notifyUpdateAvailable(result.release!));
      final context = rootNavigatorKey.currentContext;
      if (context != null && context.mounted && !_isUpdateDialogOpen) {
        _isUpdateDialogOpen = true;
        try {
          await UpdateDialog.show(context, result.release!);
        } finally {
          _isUpdateDialogOpen = false;
        }
      }
    }
  } catch (e) {
    // Silently fail - don't interrupt user experience for update check failures
    debugPrint('Update check failed: $e');
  }
}

void _installErrorLogging(ErrorLogService errorLogService) {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    errorLogService.logFlutterError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    errorLogService.logCritical(
      category: ErrorCategory.unknown,
      message: 'Unexpected app error',
      details: recentCloses.addTo(error.toString()),
      stackTrace: stack.toString(),
      suggestedFix: 'Restart the app. If this repeats, export the error log.',
    );
    return false;
  };
}

class PocketLLMApp extends ConsumerStatefulWidget {
  const PocketLLMApp({super.key});

  @override
  ConsumerState<PocketLLMApp> createState() => _PocketLLMAppState();
}

class _PocketLLMAppState extends ConsumerState<PocketLLMApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initForegroundAutomations());
      unawaited(ref.read(cloudBackupProvider.notifier).load());
    });
  }

  void _tellBackupStopped() {
    final context = rootNavigatorKey.currentContext;
    if (context == null ||
        !ref.read(cloudBackupProvider.notifier).takeStopNotice()) {
      return;
    }
    // The backup page itself already says what is wrong.
    final page = ref.read(routerProvider).routerDelegate.currentConfiguration;
    if (page.last.matchedLocation == '/cloud-backup') return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.cloudStoppedNotice),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 10),
        // Flutter keeps a message with a button until it is tapped otherwise.
        persist: false,
        action: SnackBarAction(
          label: l10n.cloudStoppedOpen,
          onPressed: () => ref.read(routerProvider).push('/cloud-backup'),
        ),
      ),
    );
  }

  Future<void> _initForegroundAutomations() async {
    AutomationIsolateBridge.listen(_runHandedOffCheck);
    try {
      final launchAutomationId =
          await ref.read(automationNotifierProvider).initializeForForeground(
        onSelectAutomation: (id) {
          ref.read(routerProvider).push('/automations/$id');
        },
      );
      if (launchAutomationId != null && mounted) {
        ref.read(routerProvider).push('/automations/$launchAutomationId');
      }
      Future.delayed(const Duration(seconds: 4), () {
        if (!mounted) return;
        unawaited(ref.read(automationServiceProvider).runPendingWhenOpen());
      });
    } catch (e) {
      debugPrint('Automation foreground setup skipped: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didHaveMemoryPressure() {
    // Only release the dedicated embedding runner; the active chat model stays
    // loaded until the user unloads or switches it.
    unawaited(
      ref
          .read(inferenceServiceFactoryProvider)
          .embeddingRunner()
          .onMemoryPressure(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final cloud = ref.read(cloudBackupProvider.notifier);
    if (state == AppLifecycleState.paused) cloud.onAppPaused();
    if (state != AppLifecycleState.resumed) return;
    cloud.onAppResumed();
    unawaited(_syncAutomationsOnResume());
    if (!BuildConfig.updaterAvailable ||
        NetworkPolicyService().isStrictOfflineMode ||
        !NetworkPolicyService().isAutoUpdateCheckEnabled) {
      return;
    }
    unawaited(_maybeRecheckOnResume());
  }

  Future<void> _runHandedOffCheck(String? automationId) async {
    if (!mounted) return;
    try {
      final service = ref.read(automationServiceProvider);
      if (automationId == null) {
        await service.checkAllEnabled();
      } else {
        await service.checkNow(automationId, notifyIfChanged: true);
      }
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        await service.runPendingWhenOpen();
      }
    } catch (e) {
      debugPrint('Automation check skipped: $e');
    }
  }

  Future<void> _syncAutomationsOnResume() async {
    try {
      await ref.read(automationServiceProvider).runPendingWhenOpen();
    } catch (e) {
      debugPrint('Automation resume sync skipped: $e');
    }
  }

  Future<void> _maybeRecheckOnResume() async {
    final last = await UpdateService().getLastUpdateCheck();
    if (last != null && DateTime.now().difference(last).inHours < 6) {
      return;
    }
    await _checkForUpdates();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    ref.watch(shareCoordinatorProvider);
    ref.watch(launcherCoordinatorProvider);
    ref.watch(bridgePairingCoordinatorProvider);
    ref.listen(connectedAppsProvider, (_, __) {});
    ref.watch(downloadResumeProvider);
    ref.listen(cloudBackupProvider, (_, __) => _tellBackupStopped());
    final themeMode = ref.watch(themeProvider);
    final locale = ref.watch(appLocaleProvider);

    return ThemeTransitionScope(
      child: Builder(
        builder: (context) => MaterialApp.router(
          title: 'Blorple',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          themeAnimationDuration:
              ThemeTransitionScope.maybeOf(context)?.isTransitioning == true
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppTheme.systemUiOverlayStyle(Theme.of(context).brightness),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
