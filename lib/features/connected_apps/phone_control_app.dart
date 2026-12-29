import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:blorple_shared/setup_steps.dart';

import '../../design_system/design_system.dart';
import '../../l10n/app_localizations.dart';
import '../../services/external_navigation_service.dart';
import '../../services/intent_action_service.dart';
import '../../services/update_service.dart';
import '../chat/presentation/providers/models_provider.dart';
import 'connected_apps_provider.dart';

const _package = 'app.blorple.control';

final phoneControlIntentsProvider = Provider<IntentActionService>(
  (ref) => PlatformIntentActionService(),
);

final phoneControlUpdatesProvider = Provider<UpdateService>(
  (ref) => UpdateService(),
);

final _isOnProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(phoneControlIntentsProvider).phoneControlIsOn(),
);

final _installedProvider = FutureProvider.autoDispose<bool>(
  (ref) async => (await ref.watch(phoneControlIntentsProvider).apps())
      .containsKey(_package),
);

/// Installs and connects the Phone Control app and shows the models it can use.
/// Tasks are given in that app only. It is an app of its own because Google Play does not
/// allow what it does, so nothing in the Google Play build may lead here.
class PhoneControlPage extends ConsumerStatefulWidget {
  const PhoneControlPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const PhoneControlPage()));

  @override
  ConsumerState<PhoneControlPage> createState() => _PhoneControlPageState();
}

class _PhoneControlPageState extends ConsumerState<PhoneControlPage> {
  /// The app may have been installed, removed or turned on meanwhile.
  late final _return = AppLifecycleListener(onResume: _look);

  /// How much of the app is downloaded, while it is being installed.
  double? _progress;
  var _needsAllow = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _return;
  }

  @override
  void dispose() {
    _return.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    ref.invalidate(_installedProvider);
    ref.invalidate(_isOnProvider);
    if (_needsAllow &&
        await ref
            .read(phoneControlUpdatesProvider)
            .canRequestPackageInstalls() &&
        mounted) {
      await _install();
    }
  }

  Future<void> _install() async {
    if (_progress != null) return;
    final updates = ref.read(phoneControlUpdatesProvider);
    setState(() {
      _progress = 0;
      _needsAllow = _failed = false;
    });
    try {
      final app = await updates.phoneControlApp();
      if (!mounted) return;
      final events = updates.downloadAndInstallUpdate(
        '${app.url}',
        sha256: app.sha256,
        filename: app.url.pathSegments.last,
      );
      await for (final event in events) {
        if (!mounted) return;
        setState(() {
          _progress = event.progress ?? _progress;
          _needsAllow = event.status == UpdateInstallStatus.permissionRequired;
          _failed = event.isError;
        });
      }
    } catch (_) {
      _failed = true;
    }
    if (!mounted) return;
    setState(() => _progress = null);
    ref.invalidate(_installedProvider);
    if (_needsAllow) await updates.openInstallUnknownAppsSettings();
  }

  Future<void> _openGithub() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ExternalNavigationService().openHttpUrl(
        Uri.https(
          'github.com',
          '/blorpleapp/blorple/releases/tag/phone-control',
        ),
        trigger: 'phone_control_app',
      );
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _remove(ConnectedApp app, AppLocalizations l10n) async {
    if (!await showAppConfirm(
      context: context,
      title: l10n.connectedAppRemove(app.label),
      message: l10n.phoneControlRemoveConfirm,
      confirmLabel: l10n.mcpProgramRemove,
      cancelLabel: l10n.cancel,
      destructive: true,
    )) {
      return;
    }
    await ref.read(connectedAppsProvider.notifier).remove(app.package);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final intents = ref.watch(phoneControlIntentsProvider);
    final installed = ref.watch(_installedProvider).asData?.value;
    final isOn = ref.watch(_isOnProvider).asData?.value;
    final connected = ref.watch(connectedAppsProvider).asData?.value;
    final app = connected?.where((app) => app.package == _package).firstOrNull;
    final isSetUp = installed == true && app != null && isOn == true;
    final progress = _progress;
    final models = [
      if (app != null && installed == true)
        for (final model
            in ref.watch(unifiedModelsProvider).asData?.value ?? const [])
          if (model.availabilityState == 'ready') model,
    ];

    final top = <Widget>[
      if (installed != null && isOn != null && connected != null) ...[
        Center(
          child: ExcludeSemantics(
            child: Image.asset(
              'assets/branding/app/phone-control.png',
              width: 96,
              height: 96,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 22),
          child: Text(
            isSetUp ? l10n.computersConnected : l10n.phoneControlSetUp,
            textAlign: TextAlign.center,
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (!isSetUp) ...[
          SetupSteps(
            help: !installed
                ? l10n.phoneControlAbout
                : app == null
                    ? l10n.phoneControlConnect
                    : l10n.phoneControlSwitchHelp,
            steps: [
              (title: l10n.phoneControlStepInstall, done: installed),
              (
                title: l10n.phoneControlStepConnect,
                done: installed && app != null,
              ),
              (title: l10n.phoneControlStepSwitch, done: installed && isOn),
            ],
          ),
          const SizedBox(height: 18),
        ],
        LiquidGlassPrimaryButton(
          height: 56,
          label: !installed
              ? progress == null
                  ? l10n.phoneControlInstall
                  : '${l10n.phoneControlInstall} · '
                      '${(progress * 100).round()}%'
              : app == null
                  ? l10n.computersConnect
                  : isOn
                      ? l10n.phoneControlOpen
                      : l10n.phoneControlTurnOn,
          // It asks for the connection itself, and Android says who asks.
          onPressed: installed
              ? () => unawaited(intents.openApp(_package))
              : progress == null
                  ? () => unawaited(_install())
                  : null,
        ),
        if (!installed && (_needsAllow || _failed)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _failed
                    ? l10n.phoneControlInstallFailed
                    : l10n.phoneControlInstallAllow,
                style: text.bodyLarge,
              ),
            ),
          ),
          if (_failed) ...[
            const SizedBox(height: 14),
            LiquidGlassPrimaryButton(
              height: 56,
              secondary: true,
              label: l10n.phoneControlGithub,
              onPressed: () => unawaited(_openGithub()),
            ),
          ],
        ],
      ],
      if (installed == true && app != null) ...[
        const SizedBox(height: 18),
        AppGroup(
          margin: EdgeInsets.zero,
          children: [
            AppListTile(
              icon: AppIcons.history,
              title: l10n.history,
              onTap: () => unawaited(intents.openPhoneHistory()),
            ),
            AppListTile(
              icon: AppIcons.close,
              title: l10n.connectedAppRemove(app.label),
              onTap: () => unawaited(_remove(app, l10n)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AppSectionLabel(l10n.storageModelsUsed),
      ],
    ];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(title: l10n.phoneControlTitle),
      body: AppBarFade(
        child: SafeArea(
          top: false,
          child: ListView.builder(
            padding: EdgeInsets.fromLTRB(
              16,
              LiquidGlassDetachedAppBar.bodyInset(context) + 24,
              16,
              32,
            ),
            // An online provider can have hundreds of models.
            itemCount: top.length + models.length,
            itemBuilder: (context, index) {
              if (index < top.length) return top[index];
              final model = models[index - top.length];
              const round = Radius.circular(AppRadii.xl);
              return Material(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.vertical(
                  top: index == top.length ? round : Radius.zero,
                  bottom: model == models.last ? round : Radius.zero,
                ),
                child: ListTile(
                  title: Text(model.name),
                  subtitle: Text(model.providerLabel),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
