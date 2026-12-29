import 'dart:async';

import 'package:blorple_shared/agent_orb.dart';
import 'package:blorple_shared/app_group.dart';
import 'package:blorple_shared/app_icon.dart';
import 'package:blorple_shared/app_icons.dart';
import 'package:blorple_shared/app_list_tile.dart';
import 'package:blorple_shared/app_overlays.dart';
import 'package:blorple_shared/app_section_label.dart';
import 'package:blorple_shared/edge_fade.dart';
import 'package:blorple_shared/glass.dart';
import 'package:blorple_shared/glass_app_bar.dart';
import 'package:blorple_shared/liquid_glass_toggle.dart';
import 'package:blorple_shared/pocket_controls.dart';
import 'package:blorple_shared/pocket_modals_and_sheets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import 'blorple_provider.dart';
import 'connect_globe.dart';
import 'domain/phone_guard.dart';
import 'history_page.dart';
import 'l10n/app_localizations.dart';
import 'phone_control_provider.dart';
import 'services/blorple_link.dart';
import 'services/phone_channel.dart';
import 'services/updater.dart';
import 'services/voice.dart';
import 'services/wake_word.dart';
import 'wake_word_page.dart';

/// Labels of the installed apps, for the list of remembered decisions.
final _appNamesProvider = FutureProvider.autoDispose<Map<String, String>>(
  (ref) => ref.watch(phoneChannelProvider).apps(),
);

final _sideButtonProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(phoneChannelProvider).sideButton(),
);

final _stepAsideProvider = FutureProvider.autoDispose<bool>((ref) async {
  final phone = ref.watch(phoneChannelProvider);
  if (!await phone.stepAside()) return false;
  // A banking app installed since then counts too.
  return phone.stepAside(on: true, apps: await _moneyApps(phone));
});

Future<List<String>> _moneyApps(PhoneChannel phone) async => [
      for (final app in (await phone.apps()).entries)
        if (PhoneGuard.isMoneyApp(app.key, app.value)) app.key,
    ];

final _canOfferTileProvider = FutureProvider<bool>(
  (ref) => ref.watch(phoneChannelProvider).canOfferTile(),
);

final _isAssistantProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(phoneChannelProvider).isAssistant(),
);

/// The app's one page: set it up, then give it a task.
class PhoneControlScreen extends ConsumerStatefulWidget {
  const PhoneControlScreen({super.key});

  @override
  ConsumerState<PhoneControlScreen> createState() => _PhoneControlScreenState();
}

class _PhoneControlScreenState extends ConsumerState<PhoneControlScreen>
    with WidgetsBindingObserver {
  final _task = TextEditingController();
  var _spoken = false;

  /// How often the user said no to Bypass.
  var _declined = 0;

  /// The globe stays until it has opened, a moment longer than connecting.
  var _globe = false;
  late final StreamSubscription<void> _calls;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _calls = ref
        .read(phoneChannelProvider)
        .calls
        .listen((_) => unawaited(_takeCalls()));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_takeCalls(orElse: ref.read(blorpleProvider.notifier).resume));
      unawaited(ref.read(updaterProvider.notifier).check());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_calls.cancel());
    _task.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // The switch is in Android settings and the models are in Blorple, so
    // look again on return.
    ref.invalidate(phoneIsOnProvider);
    ref.invalidate(_stepAsideProvider);
    ref.invalidate(_isAssistantProvider);
    if (ref.read(blorpleLinkProvider).isConnected &&
        !ref.read(phoneControlProvider).running) {
      unawaited(ref.read(blorpleProvider.notifier).connect());
    }
  }

  /// Starts the task the user gave outside this app, or opens the history.
  Future<void> _takeCalls({Future<void> Function()? orElse}) async {
    final phone = ref.read(phoneChannelProvider);
    final task = await phone.takeTask();
    final history = await phone.takeHistory();
    if (!mounted) return;
    if (task != null || history) {
      Navigator.popUntil(context, (route) => route.isFirst);
    }
    if (task != null) return _start(task.text, afar: task.afar);
    if (history) unawaited(_openHistory());
    await orElse?.call();
  }

  Future<void> _openHistory() async {
    final again = await HistoryPage.open(context);
    if (again != null && mounted) _start(again);
  }

  void _start(String task, {bool afar = false}) {
    if (task.trim().isEmpty) return;
    _task.text = task;
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    unawaited(
      ref.read(phoneControlProvider.notifier).start(
            task,
            Localizations.localeOf(context),
            afar: afar,
          ),
    );
  }

  Future<void> _speak() async {
    final speech = ref.read(listeningProvider.notifier);
    if (ref.read(listeningProvider)) return speech.stop();
    HapticFeedback.selectionClick();
    _task.clear();
    // The usual way asks for the microphone first, which only an app can.
    if (await ref.read(phoneChannelProvider).listen()) return;
    _spoken = true;
    await speech.start((words) {
      if (!mounted || !_spoken) return;
      _task.value = TextEditingValue(
        text: words,
        selection: TextSelection.collapsed(offset: words.length),
      );
    });
  }

  /// A spoken task starts by itself, so it needs one tap and no typing. The
  /// last words can arrive just after listening ended.
  Future<void> _afterSpeech() async {
    if (!_spoken) return;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted || !_spoken) return;
    _spoken = false;
    _start(_task.text);
  }

  Future<void> _pickModel(
    List<BlorpleModel> all,
    BlorpleModel? picked,
    AppLocalizations l10n,
  ) async {
    final id = await PocketGlassPickerSheet.show<String>(
      context: context,
      title: l10n.phoneModel,
      selectedValue: picked?.id,
      items: [
        for (final model in all)
          PocketPickerItem(
            value: model.id,
            title: model.name,
            group: model.provider,
          ),
      ],
    );
    if (id != null) await ref.read(phoneControlProvider.notifier).setModel(id);
  }

  Future<void> _editApp(
    String package,
    String name,
    bool? allowed,
    AppLocalizations l10n,
  ) async {
    final choice = await PocketGlassPickerSheet.show<String>(
      context: context,
      title: name,
      selectedValue: _access(allowed),
      items: [
        PocketPickerItem(value: 'yes', title: l10n.phoneAppAllowed),
        PocketPickerItem(value: 'ask', title: l10n.phoneAppAsk),
        PocketPickerItem(value: 'no', title: l10n.phoneAppNever),
      ],
    );
    if (choice == null) return;
    await ref.read(phoneControlProvider.notifier).setApp(
          package,
          switch (choice) { 'yes' => true, 'no' => false, _ => null },
        );
  }

  static String _access(bool? allowed) =>
      switch (allowed) { true => 'yes', false => 'no', null => 'ask' };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final topInset = LiquidGlassDetachedAppBar.bodyInset(context);
    final isOn = ref.watch(phoneIsOnProvider).asData?.value;
    final link = ref.watch(blorpleProvider);
    final agreed = ref.watch(phoneControlProvider.select((s) => s.agreed));
    ref.listen(listeningProvider, (was, listening) {
      if (was == true && !listening) unawaited(_afterSpeech());
    });

    final connecting = link.status == BlorpleStatus.connecting &&
        !ref.watch(phoneControlProvider.select((s) => s.running));
    ref.listen(blorpleProvider.select((s) => s.status), (_, status) {
      final running = ref.read(phoneControlProvider).running;
      if (status == BlorpleStatus.connecting && !running) {
        setState(() => _globe = true);
      } else if (status != BlorpleStatus.ready) {
        setState(() => _globe = false);
      }
    });

    return Scaffold(
      backgroundColor: colors.surface,
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: l10n.phoneTitle,
        showBack: false,
        actions: [
          if (agreed)
            IconButton(
              tooltip: l10n.historyTitle,
              icon: const Icon(LucideIcons.history),
              onPressed: _openHistory,
            ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedOpacity(
            opacity: connecting ? 0 : 1,
            // Comes in through the dots once they cover the page.
            duration: Duration(milliseconds: connecting ? 200 : 1200),
            curve: connecting ? Curves.easeOut : const Interval(.5, 1),
            child: _page(l10n, topInset, isOn, link, agreed),
          ),
          if (_globe)
            IgnorePointer(
              child: ConnectGlobe(
                label: l10n.linkConnecting,
                open: link.status == BlorpleStatus.ready,
                onOpened: () {
                  if (mounted) setState(() => _globe = false);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _page(
    AppLocalizations l10n,
    double topInset,
    bool? isOn,
    BlorpleState link,
    bool agreed,
  ) =>
      SafeArea(
        top: false,
        child: EdgeFade(
          top: topInset,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 36),
            children: [
              ..._update(l10n),
              if (isOn == null)
                const SizedBox.shrink()
              else if (!agreed)
                ..._introduction(l10n)
              else if (ref.watch(phoneControlProvider.select((s) => s.running)))
                ..._working(l10n)
              else if (link.status != BlorpleStatus.ready ||
                  link.models.isEmpty)
                ..._connect(l10n, link)
              else if (!isOn)
                ..._switchHelp(l10n)
              else ...[
                ..._ask(l10n),
                ..._options(l10n),
              ],
            ],
          ),
        ),
      );

  /// A new version of this app, when there is one.
  List<Widget> _update(AppLocalizations l10n) {
    final (:update, :step, :progress) = ref.watch(updaterProvider);
    if (update == null) return const [];
    final help = switch (step) {
      UpdateStep.needsPermission => l10n.updateAllow,
      UpdateStep.failed => l10n.updateFailed,
      _ => null,
    };
    return [
      LiquidGlassPrimaryButton(
        height: 56,
        secondary: true,
        icon: LucideIcons.download,
        label: step == UpdateStep.downloading
            ? '${l10n.updateTo(update.version)} · ${(progress * 100).round()}%'
            : l10n.updateTo(update.version),
        onPressed: step == UpdateStep.downloading
            ? null
            : ref.read(updaterProvider.notifier).install,
      ),
      if (help != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Semantics(
            liveRegion: true,
            child: Text(help, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ),
      const SizedBox(height: 20),
    ];
  }

  /// Everything that can be missing before there is a model to use.
  List<Widget> _connect(AppLocalizations l10n, BlorpleState link) {
    final (title, text, label, action) = switch (link.status) {
      BlorpleStatus.missing => (
          l10n.linkGetTitle,
          l10n.linkGet,
          l10n.linkGetButton,
          _getBlorple,
        ),
      BlorpleStatus.old => (
          l10n.linkOldTitle,
          l10n.linkOld,
          l10n.linkOldTitle,
          _getBlorple,
        ),
      BlorpleStatus.ready => (
          l10n.phoneNoModel,
          l10n.linkGet,
          l10n.linkOpen,
          ref.read(blorpleLinkProvider).openBlorple,
        ),
      BlorpleStatus.off || BlorpleStatus.connecting => (
          l10n.linkConnectTitle,
          l10n.linkConnect,
          l10n.linkConnectButton,
          ref.read(blorpleProvider.notifier).connect,
        ),
    };
    // The globe has the page to itself.
    if (link.status == BlorpleStatus.connecting) return const [];
    return [
      const SizedBox(height: 28),
      _orb(AgentOrbState.base),
      _bigWords(title),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 22),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
      LiquidGlassPrimaryButton(height: 64, label: label, onPressed: action),
      if (link.status case BlorpleStatus.missing || BlorpleStatus.old) ...[
        const SizedBox(height: 10),
        LiquidGlassPrimaryButton(
          height: 56,
          secondary: true,
          label: l10n.phoneContinue,
          onPressed: ref.read(blorpleProvider.notifier).connect,
        ),
      ],
    ];
  }

  Future<void> _getBlorple() => launchUrl(
        Uri.https('www.blorple.app', '/download'),
        mode: LaunchMode.externalApplication,
      );

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 20),
        child: Semantics(
          header: true,
          child: Text(
            text,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      );

  Widget _point(Widget mark, String text) => MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              mark,
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    text,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  /// Says what is read and where it goes before anything can be turned on.
  List<Widget> _introduction(AppLocalizations l10n) {
    Widget point(IconData icon, String text) =>
        _point(LiquidGlassIconBadge(icon: icon), text);
    return [
      _heading(l10n.phoneIntroTitle),
      point(LucideIcons.pointer, l10n.phoneIntro),
      point(LucideIcons.eye, l10n.phoneIntroModel),
      point(LucideIcons.messageCircleQuestionMark, l10n.phoneIntroAsk),
      point(LucideIcons.shieldCheck, l10n.phoneIntroNever),
      point(LucideIcons.hand, l10n.phoneIntroStop),
      const SizedBox(height: 8),
      LiquidGlassPrimaryButton(
        height: 56,
        label: l10n.phoneTurnOn,
        onPressed: () =>
            ref.read(phoneControlProvider.notifier).setAgreed(true),
      ),
      const SizedBox(height: 10),
      LiquidGlassPrimaryButton(
        height: 56,
        secondary: true,
        label: l10n.phoneNotNow,
        onPressed: SystemNavigator.pop,
      ),
    ];
  }

  /// The switch is in Android's settings, where only the user can turn it on.
  List<Widget> _switchHelp(AppLocalizations l10n) {
    final colors = Theme.of(context).colorScheme;
    final phone = ref.read(phoneChannelProvider);
    Widget number(int value) => Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.onSurface.withValues(alpha: 0.07),
          ),
          child: Text(
            '$value',
            textScaler: TextScaler.noScaling,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        );
    return [
      _heading(l10n.phoneSwitchTitle),
      _point(number(1), l10n.phoneSwitchStep1),
      _point(number(2), l10n.phoneSwitchStep2(l10n.phoneTitle)),
      _point(number(3), l10n.phoneSwitchStep3),
      const SizedBox(height: 8),
      LiquidGlassPrimaryButton(
        height: 56,
        label: l10n.phoneOpenSettings,
        onPressed: phone.openSettings,
      ),
      const SizedBox(height: 10),
      LiquidGlassPrimaryButton(
        height: 56,
        secondary: true,
        label: l10n.phoneGreyedOut,
        onPressed: () async {
          if (await showAppConfirm(
            context: context,
            title: l10n.phoneGreyedOut,
            message: l10n.phoneGreyedHelp,
            confirmLabel: l10n.phoneContinue,
            cancelLabel: l10n.cancel,
          )) {
            await phone.openAppInfo();
          }
        },
      ),
    ];
  }

  Future<void> _turnOff(AppLocalizations l10n) async {
    if (!await showAppConfirm(
      context: context,
      title: l10n.phoneTurnOff,
      message: l10n.phoneTurnOffConfirm,
      confirmLabel: l10n.phoneTurnOff,
      cancelLabel: l10n.cancel,
    )) {
      return;
    }
    await ref.read(phoneControlProvider.notifier).setAgreed(false);
    await ref.read(phoneChannelProvider).turnOff();
    if (mounted) ref.invalidate(phoneIsOnProvider);
  }

  Widget _orb(AgentOrbState state, {VoidCallback? onTap}) => Center(
        // The button below says and does the same.
        child: ExcludeSemantics(
          child: GestureDetector(
            onTap: onTap,
            child: AgentOrb(state: state, size: 112, density: 2, dotSize: .8),
          ),
        ),
      );

  Widget _bigWords(String text, {bool live = false}) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 18, 8, 22),
        child: Semantics(
          header: !live,
          liveRegion: live,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      );

  /// While a task runs there is one thing to do here: stop it.
  List<Widget> _working(AppLocalizations l10n) {
    final colors = Theme.of(context).colorScheme;
    final steps = ref.watch(phoneControlProvider.select((s) => s.steps));
    return [
      const SizedBox(height: 28),
      _orb(AgentOrbState.working),
      _bigWords(steps.lastOrNull ?? l10n.phoneStarting, live: true),
      LiquidGlassPrimaryButton(
        height: 64,
        icon: LucideIcons.square,
        label: l10n.phoneStop,
        onPressed: ref.read(phoneControlProvider.notifier).stop,
      ),
      const SizedBox(height: 22),
      for (final step in steps.reversed.skip(1))
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Text(
            step,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
    ];
  }

  List<Widget> _ask(AppLocalizations l10n) {
    final listening = ref.watch(listeningProvider);
    final result = ref.watch(phoneControlProvider.select((s) => s.result));
    return [
      if (result != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: TaskResult(result, live: true),
        )
      else
        const SizedBox(height: 12),
      _orb(
        listening ? AgentOrbState.searching : AgentOrbState.base,
        onTap: _speak,
      ),
      _bigWords(
        listening ? l10n.phoneListening : l10n.phoneHero,
        live: listening,
      ),
      LiquidGlassPrimaryButton(
        height: 64,
        icon: listening ? LucideIcons.square : LucideIcons.mic,
        label: listening ? l10n.phoneStop : l10n.phoneTapToTalk,
        onPressed: _speak,
      ),
      if (ref.watch(_isAssistantProvider).asData?.value == false) ...[
        const SizedBox(height: 14),
        LiquidGlassPrimaryButton(
          height: 56,
          secondary: true,
          icon: LucideIcons.power,
          label: l10n.quickAssistant,
          onPressed: _chooseAssistant,
        ),
      ],
      const SizedBox(height: 14),
      GlassPanel(
        radius: 22,
        shadow: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PocketMinimalField(
                label: l10n.phoneTask,
                controller: _task,
                hintText: l10n.phoneTaskHint,
                maxLines: 5,
              ),
              ValueListenableBuilder(
                valueListenable: _task,
                builder: (context, value, _) =>
                    value.text.trim().isEmpty || listening
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: LiquidGlassPrimaryButton(
                              height: 56,
                              icon: LucideIcons.play,
                              label: l10n.phoneStart,
                              onPressed: () => _start(value.text),
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      AppSectionLabel(l10n.phoneExamples),
      AppGroup(
        margin: EdgeInsets.zero,
        children: [
          for (final (icon, task) in [
            (AppIcons.timer, l10n.phoneTaskHint),
            (AppIcons.playArrowRounded, l10n.phoneExampleMusic),
            (AppIcons.searchRounded, l10n.phoneExampleMaps),
          ])
            AppListTile(icon: icon, title: task, onTap: () => _start(task)),
        ],
      ),
    ];
  }

  void _chooseAssistant() =>
      unawaited(ref.read(phoneChannelProvider).chooseAssistant());

  Widget _toggle(String title, bool value, ValueChanged<bool> onChanged) {
    final colors = Theme.of(context).colorScheme;
    return LiquidGlassToggleListTile(
      contentPadding: EdgeInsets.zero,
      style: LiquidGlassToggleStyle.compact.copyWith(
        activeColor: colors.onSurface,
        thumbColor: colors.surface,
        glyphOnColor: colors.surface,
      ),
      title: Text(title, style: Theme.of(context).textTheme.bodyLarge),
      value: value,
      onChanged: onChanged,
    );
  }

  void _teach(WakeState wake) => unawaited(
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => WakeWordPage(words: wake.words),
          ),
        ),
      );

  List<Widget> _wakeWord(AppLocalizations l10n) {
    final wake = ref.watch(wakeWordProvider).asData?.value;
    if (wake == null) return const [];
    final notifier = ref.read(wakeWordProvider.notifier);
    return [
      const SizedBox(height: 8),
      AppSectionLabel(l10n.wakeTitle),
      if (!wake.trained)
        AppGroup(
          margin: EdgeInsets.zero,
          children: [
            AppListTile(
              icon: AppIcons.mic,
              title: l10n.wakeSetUp,
              onTap: () => _teach(wake),
            ),
          ],
        )
      else
        GlassPanel(
          radius: 22,
          shadow: false,
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _toggle(l10n.wakeSay(wake.words), wake.on,
                      (on) => unawaited(notifier.change(on: on))),
                  _toggle(l10n.wakeLocked, wake.whenLocked,
                      (on) => unawaited(notifier.change(whenLocked: on))),
                  const SizedBox(height: 8),
                  Text(
                    l10n.wakeEase,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 8),
                  PocketGlassSegmentedControl<int>(
                    options: [
                      PocketSegmentOption(value: -1, label: l10n.wakeCareful),
                      PocketSegmentOption(value: 0, label: l10n.wakeNormal),
                      PocketSegmentOption(value: 1, label: l10n.wakeEasily),
                    ],
                    selected: wake.ease,
                    onChanged: (ease) => unawaited(notifier.change(ease: ease)),
                  ),
                  const SizedBox(height: 14),
                  LiquidGlassPrimaryButton(
                    height: 52,
                    secondary: true,
                    label: l10n.wakeTeach,
                    onPressed: () => _teach(wake),
                  ),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  List<Widget> _quickStart(AppLocalizations l10n) {
    final phone = ref.read(phoneChannelProvider);
    return [
      const SizedBox(height: 8),
      AppSectionLabel(l10n.quickStart),
      AppGroup(
        margin: EdgeInsets.zero,
        children: [
          if (ref.watch(_canOfferTileProvider).asData?.value ?? false)
            AppListTile(
              icon: AppIcons.tuneRounded,
              title: l10n.quickTile,
              onTap: () => unawaited(phone.offerTile()),
            ),
          // Until it is, a button at the top of the page offers it.
          if (ref.watch(_isAssistantProvider).asData?.value ?? false)
            AppListTile(
              icon: AppIcons.powerSettingsNewRounded,
              title: l10n.quickAssistant,
              trailing: const AppIcon(AppIcons.check),
              onTap: _chooseAssistant,
            ),
        ],
      ),
    ];
  }

  Future<void> _setStepAside(bool on) async {
    final phone = ref.read(phoneChannelProvider);
    await phone.stepAside(
        on: on, apps: on ? await _moneyApps(phone) : const []);
    if (on) await phone.allowNotes();
    ref.invalidate(_stepAsideProvider);
  }

  /// Only Bypass needs a second yes: nothing asks after it.
  Future<void> _setMode(PhoneMode mode, AppLocalizations l10n) async {
    if (mode == PhoneMode.bypass &&
        !await showAppConfirm(
          context: context,
          title: l10n.phoneBypassTitle,
          message: l10n.phoneBypassConfirm,
          confirmLabel: l10n.phoneModeBypass,
          cancelLabel: l10n.cancel,
          destructive: true,
        )) {
      // The control already slid there; a new one shows what is really on.
      if (mounted) setState(() => _declined++);
      return;
    }
    await ref.read(phoneControlProvider.notifier).setMode(mode);
  }

  List<Widget> _permissions(AppLocalizations l10n) {
    final mode = ref.watch(phoneControlProvider.select((s) => s.mode));
    return [
      const SizedBox(height: 8),
      AppSectionLabel(l10n.phoneMode),
      GlassPanel(
        radius: 22,
        shadow: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PocketGlassSegmentedControl<PhoneMode>(
                key: ValueKey(_declined),
                options: [
                  PocketSegmentOption(
                    value: PhoneMode.ask,
                    label: l10n.phoneAppAsk,
                  ),
                  PocketSegmentOption(
                    value: PhoneMode.auto,
                    label: l10n.phoneModeAuto,
                  ),
                  PocketSegmentOption(
                    value: PhoneMode.bypass,
                    label: l10n.phoneModeBypass,
                  ),
                ],
                selected: mode,
                onChanged: (mode) => unawaited(_setMode(mode, l10n)),
              ),
              const SizedBox(height: 12),
              // The names alone do not say what is still asked.
              Semantics(
                liveRegion: true,
                child: Text(
                  switch (mode) {
                    PhoneMode.ask => l10n.phoneModeAskHelp,
                    PhoneMode.auto => l10n.phoneModeAutoHelp,
                    PhoneMode.bypass => l10n.phoneModeBypassHelp,
                  },
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _options(AppLocalizations l10n) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final state = ref.watch(phoneControlProvider);
    final notifier = ref.read(phoneControlProvider.notifier);
    final all = ref.watch(blorpleProvider.select((s) => s.models));
    final picked = ref.watch(phoneModelProvider);
    final sideButton = ref.watch(_sideButtonProvider).asData?.value ?? false;
    final stepAside = ref.watch(_stepAsideProvider).asData?.value ?? false;
    final names = ref.watch(_appNamesProvider).asData?.value ?? const {};
    final apps = {
      ...names.keys.where(PhoneGuard.isBlockedByDefault),
      ...state.apps.keys,
    };

    return [
      ..._permissions(l10n),
      const SizedBox(height: 8),
      AppSectionLabel(l10n.phoneOptions),
      GlassPanel(
        radius: 22,
        shadow: false,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PocketGlassSelectRow(
                  label: l10n.phoneModel,
                  value: picked?.name ?? l10n.phoneNoModel,
                  metaBadge: picked?.provider,
                  onTap:
                      all.isEmpty ? null : () => _pickModel(all, picked, l10n),
                ),
                const SizedBox(height: 8),
                _toggle(l10n.sideButton, sideButton, (on) async {
                  await ref.read(phoneChannelProvider).sideButton(on);
                  ref.invalidate(_sideButtonProvider);
                }),
                _toggle(l10n.stepAside, stepAside,
                    (on) => unawaited(_setStepAside(on))),
                _toggle(l10n.phoneAloud, state.readAloud,
                    (on) => unawaited(notifier.setReadAloud(on))),
                _toggle(l10n.phoneSlow, state.slow,
                    (on) => unawaited(notifier.setSlow(on))),
                if (picked?.vision ?? false)
                  _toggle(l10n.phoneImages, state.sendImages,
                      (on) => unawaited(notifier.setSendImages(on))),
                _toggle(l10n.updateCheck, state.checkUpdates,
                    (on) => unawaited(notifier.setCheckUpdates(on))),
              ],
            ),
          ),
        ),
      ),
      ..._quickStart(l10n),
      ..._wakeWord(l10n),
      if (apps.isNotEmpty) ...[
        const SizedBox(height: 8),
        AppSectionLabel(l10n.phoneApps),
        AppGroup(
          margin: EdgeInsets.zero,
          children: [
            for (final app in apps)
              AppListTile(
                title: names[app] ?? app,
                trailing: Text(
                  switch (state.accessFor(app)) {
                    true => l10n.phoneAppAllowed,
                    false => l10n.phoneAppNever,
                    null => l10n.phoneAppAsk,
                  },
                  style:
                      text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
                ),
                onTap: () => _editApp(
                  app,
                  names[app] ?? app,
                  state.accessFor(app),
                  l10n,
                ),
              ),
          ],
        ),
      ],
      const SizedBox(height: 22),
      LiquidGlassPrimaryButton(
        height: 56,
        secondary: true,
        label: l10n.phoneTurnOff,
        onPressed: () => _turnOff(l10n),
      ),
      const SizedBox(height: 10),
      LiquidGlassPrimaryButton(
        height: 56,
        secondary: true,
        label: MaterialLocalizations.of(context).licensesPageTitle,
        onPressed: () => showLicensePage(
          context: context,
          applicationName: l10n.phoneTitle,
        ),
      ),
    ];
  }
}
