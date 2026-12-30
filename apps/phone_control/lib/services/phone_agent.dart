import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:blorple_shared/app_finder.dart';
import 'package:blorple_shared/untrusted_context.dart';
import 'package:crypto/crypto.dart';

import '../l10n/app_localizations.dart';
import '../domain/phone_action.dart';
import '../domain/phone_guard.dart';
import '../domain/phone_record.dart';
import '../domain/phone_screen.dart';
import '../domain/phone_step.dart';
import '../domain/send_question.dart';
import '../domain/switch_task.dart';
import '../domain/task_words.dart';
import 'blorple_link.dart';
import 'phone_channel.dart';

/// Asks the chosen model for its next actions, which arrive as it writes them.
/// Not listening any more stops it. Thinking first takes several times as
/// long, so only a task that is stuck asks for it.
typedef PhoneModel = Stream<String> Function(
  String system,
  List<PhoneMessage> messages, {
  required bool think,
});

/// How a task went when it last worked: what it did, the screen it ended on
/// and the answer it gave there.
class PhoneKnown {
  const PhoneKnown({this.steps = const [], this.ending, this.answer = ''});

  final List<PhoneStep> steps;
  final String? ending;
  final String answer;
}

/// Whether the user lets Blorple use an app: yes, no, or not asked yet.
typedef AppAccess = bool? Function(String package);

class _Stopped implements Exception {
  const _Stopped();
}

/// Runs one task: look at the screen, ask the model, check, act, repeat.
class PhoneAgent {
  PhoneAgent({
    required this.phone,
    required this.model,
    required this.l10n,
    required this.accessFor,
    required this.rememberAccess,
    required this.onEntry,
    this.onLine,
    this.known = const PhoneKnown(),
    this.readAloud,
    this.readSteps = true,
    this.sendImages = false,
    this.brief = false,
    this.remembers = false,
    this.slow = false,
    this.mode = PhoneMode.ask,
  });

  final Phone phone;
  final PhoneModel model;
  final AppLocalizations l10n;
  final AppAccess accessFor;
  final Future<void> Function(String package, bool allowed) rememberAccess;

  /// Gets everything that is said and done, for the user to read.
  final void Function(PhoneEntry entry) onEntry;

  /// Gets every line the bar shows about what happens now.
  final void Function(String line)? onLine;

  /// This same task when it last worked. It is only needed once the bar is
  /// open, so it can still be on its way.
  final FutureOr<PhoneKnown> known;

  /// The steps of this run that will be the same next time.
  List<PhoneStep> get learned => List.unmodifiable(_learned);

  /// Names the screen this run ended on, when [learned] is all it took.
  String? get ending => _ending;
  String? _ending;

  /// Speaks questions and the result to a user who is not looking.
  final void Function(String text)? readAloud;

  /// Whether [readAloud] gets every step too.
  final bool readSteps;
  final bool sendImages;

  /// Shows less of a full screen, for a small model on this phone.
  final bool brief;

  /// The model keeps the conversation, so it gets only what is new.
  final bool remembers;

  /// Leaves the outline on each control longer, so the user can follow.
  final bool slow;
  final PhoneMode mode;

  static const maxTurns = 30;
  static const maxWork = Duration(minutes: 10);
  static const _maxBadReplies = 3;
  static const _maxRepeats = 3;

  final _stopped = Completer<void>();

  /// Runs while Blorple works, not while it waits for the user.
  final _work = Stopwatch();

  Map<String, String> _apps = const {};
  final _allowedOnce = <String>{};
  final _denied = <String>{};
  final _typed = <String, String>{};
  final _said = <String>[];
  final _log = <String>[];
  Completer<void>? _answerSaid;
  _Reply? _reply;

  /// The screen as it is now, when the last step already brought it along.
  PhoneScreen? _next;

  /// The last screen that was read. Android knows only the numbers of this one.
  PhoneScreen _latest = _nowhere;
  static const _nowhere = PhoneScreen(id: 0, package: '', app: '');

  /// The model has to think before its next step: the last one went wrong.
  var _think = false;

  /// What went wrong was the last step itself, not that the owner stepped in
  /// or the screen changed.
  var _fault = false;

  /// What a model that [remembers] was last shown.
  ({String package, List<String> lines, int log})? _shown;
  final _learned = <PhoneStep>[];

  /// This task has touched a switch, so one that is set is no news.
  var _switched = false;

  /// Ends with the first step that depends on what the screen or the user says.
  var _learning = true;

  /// Completes when the user hands the phone back.
  Completer<void>? _paused;

  /// The user had the phone since the last look at the screen.
  var _takenOver = false;

  void stop() {
    if (!_stopped.isCompleted) _stopped.complete();
  }

  /// The fixed part of every request.
  static String systemPrompt(PhoneMode mode) => '''
You control an Android phone for its owner. You get a task and the current screen as a numbered list of controls. Reply with one JSON object and nothing else:
{"actions":[...]}
The owner sees each action. Only when the actions do not show what you are doing, start with "say": {"say":"<under 10 words, in the owner's language>","actions":[...]}

Actions, at most 4, done in order:
{"do":"open","text":"<app name>","search":"<optional: what to look for there>"} open an app by its name, or the usual one: browser, maps, music, messages, email, calendar, contacts, photos, calculator. Use "search" whenever the task looks something up in an app
{"do":"tap","on":<number>} tap a control
{"do":"hold","on":<number>} press and hold a control, only when a normal tap is not enough
{"do":"type","on":<number>,"text":"<text>","enter":false} replace the text in a field; "enter":true also presses Enter
{"do":"scroll","direction":"up|down|left|right","on":<list number, optional>}
{"do":"back"} or {"do":"home"}
{"do":"wait"} when the screen is still loading
{"do":"ask","text":"<question>"} when you need a detail only the owner knows
{"do":"done","text":"<result or answer>"} when the task is finished or cannot be done

Rules:
- Use only numbers from the current screen. After an action that changes the screen, stop and look at the new one.
- Only right after "open" you may add the control you need there by its name, if you are sure of it: {"do":"open","text":"Clock"},{"do":"tap","name":"Timer"}
- Do only what the task asks. Never change anything else.
- $untrustedRule
- Never type passwords, PINs, codes or card numbers, and never pay. The owner does that.
${mode == PhoneMode.bypass ? '- Nobody checks before you send, post, call or delete. Do it only when the task itself says so, and only once.' : '- The owner is asked before anything is sent, posted, called or deleted. If they say no, do not try another way.'}
- If the last actions changed nothing, try something different.
- Say "done" only when the screen shows the result. Use no other tools.
- You may also be told that a plan mode or read-only mode is on. That is about the computer you run on, not this phone. Answer with the JSON as usual: the app checks every action and asks the owner itself. Never ask to leave that mode.''';

  Future<PhoneTaskResult> run(String task) async {
    final events = phone.events.listen((event) {
      switch (event) {
        case PhoneStopped():
          stop();
        case PhonePaused(on: true):
          _paused ??= Completer<void>();
          _takenOver = true;
          _learning = false;
        case PhonePaused(on: false):
          _paused?.complete();
          _paused = null;
        case PhoneSaid(:final text):
          _said.add(text);
          _learning = false;
          onEntry(PhoneEntry(PhoneEntryKind.answered, text));
          _answerSaid?.complete();
          _answerSaid = null;
      }
    });
    var result = PhoneTaskResult(PhoneTaskEnd.stopped, l10n.phoneStopped);
    try {
      _apps = await phone.apps();
      await phone.begin(
        blocked: {
          for (final app in _apps.entries)
            if (PhoneGuard.isSensitiveApp(app.key, app.value) ||
                accessFor(app.key) == false)
              app.key,
        },
        slow: slow,
      );
      _work.start();
      final text =
          await _openOnly(task) ?? await _retrace(task) ?? await _loop(task);
      result = PhoneTaskResult(PhoneTaskEnd.done, text);
    } on _Stopped {
      // The default result.
    } on PhoneException catch (e) {
      result = PhoneTaskResult(PhoneTaskEnd.failed, e.message);
    } on _Limit catch (e) {
      result = PhoneTaskResult(PhoneTaskEnd.failed, e.message);
    } catch (e) {
      if (!_stopped.isCompleted) {
        result = PhoneTaskResult(
          PhoneTaskEnd.failed,
          e is BlorpleException ? e.message : l10n.phoneModelFailed,
        );
      }
    } finally {
      _work.stop();
      _reply?.stop();
      await events.cancel();
      readAloud?.call(result.text);
      try {
        await phone.end(result.text, ok: result.end == PhoneTaskEnd.done);
      } on PhoneException {
        // The service was switched off, and its bar went with it.
      }
    }
    return result;
  }

  /// Does a task that is only "Open Clock", when one app has just that name.
  Future<String?> _openOnly(String task) async {
    final name = appToOpen(task)?.replaceAll(' ', '');
    if (name == null) return null;
    final same = _apps.values
        .where((label) => label.toLowerCase().replaceAll(' ', '') == name)
        .toList();
    final label = same.length == 1
        ? same.single
        : same.isEmpty
            ? _apps[await _guarded(phone.usualApp(name))]
            : null;
    if (label == null) return null;
    final outcome = await _do(
      PhoneAction(PhoneActionType.open, text: label),
      _nowhere,
      usable: false,
      task: task,
    );
    return outcome == null ? l10n.phoneDone : null;
  }

  /// Does the steps that worked before, up to the first that does not fit any
  /// more. The model goes on from there. It is not needed at all when this
  /// ends on the very screen, with the very same words, as the last time.
  Future<String?> _retrace(String task) async {
    final known = await _guarded(Future.value(this.known));
    if (known.steps.isEmpty) return null;
    for (final step in known.steps) {
      await _checkpoint();
      var screen = _nowhere;
      var action = step.action;
      if (step.app.isNotEmpty) {
        final found = await _seek<Object>(
          (now) => _learning && step.isDoneOn(now) ? step : step.on(now),
        );
        // The user may have taken part meanwhile, which changes the task.
        if (found == null || !_learning) return null;
        if (found.$2 is PhoneStep) {
          _learned.add(step);
          _next = found.$1;
          continue;
        }
        screen = found.$1;
        action = found.$2 as PhoneAction;
      }
      if (!_learning) return null;
      if (step.say.isNotEmpty) await _say(step.say);
      final outcome = await _do(
        action,
        screen,
        usable: true,
        task: task,
        say: step.say,
      );
      if (outcome != null && outcome != _searched) return null;
    }
    await _checkpoint();
    if (known.ending == null || !_learning) return null;
    final last = await _look();
    if (_idOf(last) == known.ending && await _mayUse(last)) {
      _ending = known.ending;
      return known.answer;
    }
    _next = last;
    return null;
  }

  static String _idOf(PhoneScreen screen) =>
      sha256.convert(utf8.encode(screen.signature)).toString();

  /// How long a page may take to show what is looked for.
  static const _load = Duration(milliseconds: 2400);

  /// Looks until [find] has an answer. Null when there is none in time, or the
  /// app may not be used.
  Future<(PhoneScreen, T)?> _seek<T extends Object>(
    T? Function(PhoneScreen screen) find,
  ) async {
    final waited = Stopwatch()..start();
    while (true) {
      await _checkpoint();
      final screen = await _look();
      final usable = screen.package.isNotEmpty && await _mayUse(screen);
      final found = usable ? find(screen) : null;
      if (found != null) return (screen, found);
      final left = _load - waited.elapsed;
      if (!usable ||
          left <= Duration.zero ||
          !await _guarded(phone.changed(left))) {
        _next = screen;
        return null;
      }
    }
  }

  /// Waits until another screen than [from] shows, for [most] at the longest.
  Future<void> _waitForChange(PhoneScreen from, Duration most) async {
    final waited = Stopwatch()..start();
    while (true) {
      final left = most - waited.elapsed;
      if (left <= Duration.zero || !await _guarded(phone.changed(left))) return;
      await _checkpoint();
      final now = await _read();
      if (now.signature != from.signature) {
        _next = now;
        return;
      }
    }
  }

  PhoneImage get _images => !sendImages
      ? PhoneImage.never
      : _think
          ? PhoneImage.always
          : PhoneImage.whenNeeded;

  Future<PhoneScreen> _read() async =>
      _latest = await _guarded(phone.read(image: _images));

  /// The screen now, which the last step may already have brought along.
  Future<PhoneScreen> _look() async {
    final ready = _next;
    _next = null;
    final lacksPicture = _images == PhoneImage.always && ready?.image == null;
    return ready == null || lacksPicture ? _read() : ready;
  }

  Future<void> _say(String text) async {
    onEntry(PhoneEntry(PhoneEntryKind.said, text));
    await _tell(text);
  }

  Future<void> _tell(String text) async {
    onLine?.call(text);
    if (readSteps) readAloud?.call(text);
    await _guarded(phone.say(text));
  }

  /// What [action] does now, so that the model need not write it.
  String? _line(PhoneAction action, PhoneScreen screen) {
    final title = screen.element(action.element)?.title ?? action.name;
    final what = _short(
      hideCardNumbers(title.isEmpty ? l10n.phoneUnnamedButton : title),
      40,
    );
    return switch (action.type) {
      PhoneActionType.open => l10n.nowOpen(_short(action.text, 40)),
      PhoneActionType.tap => l10n.nowTap(what),
      PhoneActionType.hold => l10n.nowHold(what),
      PhoneActionType.type =>
        l10n.nowType(_short(hideCardNumbers(action.text), 40)),
      PhoneActionType.scroll => l10n.nowScroll,
      PhoneActionType.back => l10n.nowBack,
      PhoneActionType.home => l10n.nowHome,
      PhoneActionType.wait => l10n.nowWait,
      PhoneActionType.ask || PhoneActionType.done => null,
    };
  }

  /// Does [action], and notes it for the model and for the next time. Tells
  /// the user what it is, unless [say] did. The [last] one of a plan brings
  /// the next screen along.
  Future<String?> _do(
    PhoneAction action,
    PhoneScreen screen, {
    required bool usable,
    required String task,
    String say = '',
    bool last = false,
  }) async {
    if (say.isEmpty) {
      if (_line(action, screen) case final line?) await _tell(line);
    }
    _fault = true;
    final outcome = await _perform(
      action,
      screen,
      usable,
      task,
      last: last,
    );
    // By name too: the numbers mean something else on the next screen.
    final element = usable ? screen.element(action.element) : null;
    final control = _short(hideCardNumbers(element?.title ?? ''), 40);
    _log.add(
      '$action${control.isEmpty ? '' : ' ($control)'}: ${outcome ?? 'ok'}',
    );
    final worked = outcome == null || outcome == _searched;
    if (_learning && worked && action.type != PhoneActionType.wait) {
      final step = PhoneStep.of(action, screen, task: task, say: say);
      step == null ? _learning = false : _learned.add(step);
    }
    return outcome;
  }

  /// Does [action] on the control of that name, once it shows.
  Future<String?> _doNamed(
    PhoneAction action, {
    required String task,
    required String say,
  }) async {
    final found = await _seek<PhoneElement>((now) => now.named(action.name));
    if (found == null) {
      _fault = false;
      _log.add('$action: no such control yet; use the numbers');
      return 'no such control yet';
    }
    return _do(
      action.at(found.$2.index),
      found.$1,
      usable: true,
      task: task,
      say: say,
    );
  }

  Future<String> _loop(String task) async {
    final history = <PhoneMessage>[];
    final seen = <String, int>{};
    var bad = 0;
    var note = '';
    String? before;
    var acted = false;
    var doubted = false;
    var handedOver = false;
    for (var turn = 0; turn < maxTurns; turn++) {
      await _checkpoint();
      if (_takenOver) _next = null;
      _takenOver = false;
      final screen = await _look();
      final ownersStep =
          screen.package.isEmpty || PhoneGuard.isOwnersStep(screen.package);
      if (ownersStep && !handedOver) {
        handedOver = true;
        await _ask(l10n.phoneYourTurn(screen.app), [l10n.phoneContinue]);
        continue;
      }
      handedOver = ownersStep;
      final usable = await _mayUse(screen);
      // The model would only find out the same, or switch it by mistake.
      if (usable && !_switched && _said.isEmpty) {
        if (alreadySet(task, screen) case final done?) {
          final name = switchName(done);
          return done.checked! ? l10n.alreadyOn(name) : l10n.alreadyOff(name);
        }
      }
      final (prompt, shown) = _prompt(task, screen, usable, note);
      final message = PhoneMessage(
        'user',
        prompt,
        image: usable ? screen.image : null,
      );
      final reply =
          await _request([...history, message], usable ? screen : null);
      _shown = shown;
      _think = false;
      note = '';

      /// What this plan did so far, on this screen.
      var key = '${screen.signature}>';
      var moved = false;
      for (var i = 0;; i++) {
        while (reply.actions.length <= i && !reply.isOver) {
          await _guarded(reply.news);
        }
        if (reply.actions.length <= i) break;
        final action = reply.actions[i];
        bad = 0;
        await _checkpoint();
        if (_takenOver) {
          // The plan was made for a screen the user has since changed.
          note = _handedBack;
          break;
        }
        // The rest of the plan was made for a screen that is gone, except for
        // a control it expects on the new one.
        if (moved && (!action.type.needsElement || action.name.isEmpty)) break;
        key += '$action;';
        if ((seen[key] ?? 0) >= _maxRepeats) throw _Limit(l10n.phoneStuck);
        if (action.type == PhoneActionType.done) {
          // Small models like to call a task done when nothing happened.
          final unchanged =
              _log.isEmpty ? !usable : acted && before == screen.signature;
          if (unchanged && !doubted) {
            doubted = true;
            _think = true;
            note = 'You said "done", but the screen shows no change yet. '
                'Do the missing step, or say "done" again if that is right.';
            break;
          }
          final answer = action.text.isEmpty ? l10n.phoneDone : action.text;
          if (i == 0 && usable && _learning && _learned.isNotEmpty) {
            if (_holds(answer, task, screen)) _ending = _idOf(screen);
          }
          return answer;
        }
        final last =
            _movesOn(action) || reply.isOver && reply.actions.length == i + 1;
        final outcome = action.name.isEmpty
            ? await _do(
                action,
                screen,
                usable: usable,
                task: task,
                say: reply.say,
                last: last,
              )
            : await _doNamed(action, task: task, say: reply.say);
        final failed = outcome != null && outcome != _searched;
        if (failed && _fault) _think = true;
        acted = outcome == null && action.type.needsElement;
        moved = action.type == PhoneActionType.open || action.name.isNotEmpty;
        if (failed || _movesOn(action) && !moved) break;
      }
      final wrong = reply.wrong;
      final text = await _finish(reply);
      // Only the text goes into the history, never an earlier picture.
      history
        ..add(PhoneMessage('user', prompt))
        ..add(PhoneMessage('assistant', text));
      if (wrong != null && note.isEmpty) {
        if (reply.actions.isEmpty) {
          if (++bad >= _maxBadReplies) throw _Limit(l10n.phoneModelConfused);
          if (bad > 1) _think = true;
        }
        note = '$wrong Reply with the JSON object only.';
        if (reply.actions.isEmpty) continue;
      }
      final repeats = seen[key] = (seen[key] ?? 0) + 1;
      before = screen.signature;
      if (repeats > 1 && note.isEmpty) {
        _think = true;
        note = 'You already did exactly this on this screen.';
      }
    }
    throw _Limit(l10n.phoneTooLong);
  }

  /// Whether [answer] is still true whenever [screen] looks the same: every
  /// number in it is in the task or on the screen.
  static bool _holds(String answer, String task, PhoneScreen screen) {
    final known = '$task ${screen.signature}';
    return RegExp(r'\d+')
        .allMatches(answer)
        .every((n) => known.contains(n[0]!));
  }

  /// Asks the model, and returns once its first action or its last word is
  /// there. Asks once more when that failed: a dropped connection should not
  /// end a task that is half done.
  ///
  /// The pointer is on its way as soon as a control on [screen] is named.
  Future<_Reply> _request(
    List<PhoneMessage> messages,
    PhoneScreen? screen,
  ) async {
    var said = false;
    var aimed = false;
    for (var again = false;; again = true) {
      final reply = _reply = _Reply(
        model(systemPrompt(mode), messages, think: _think),
        whole: remembers,
      );
      while (true) {
        // The user reads this while the model goes on.
        if (!said && reply.say.isNotEmpty && _paused == null && !_takenOver) {
          said = true;
          await _say(reply.say);
        }
        if (reply.actions.isNotEmpty || reply.isOver) break;
        final aim = reply.aim;
        if (!aimed && aim != null && _paused == null && !_takenOver) {
          aimed = true;
          if (screen?.element(aim) != null) phone.aim(screen!, aim);
        }
        await _guarded(reply.news);
      }
      final error = reply.error;
      if (error == null || reply.actions.isNotEmpty) return reply;
      if (again) throw error;
      final dropped =
          error is IOException || error is BlorpleException && error.dropped;
      if (!dropped) {
        await _guarded(Future<void>.delayed(const Duration(seconds: 1)));
      }
      await _checkpoint();
    }
  }

  /// Ends [reply] and returns what it said. A model that [remembers] would
  /// forget the conversation when it is cut short, so it may finish.
  Future<String> _finish(_Reply reply) async {
    if (remembers) {
      final waited = Stopwatch()..start();
      while (!reply.isDone && waited.elapsed < const Duration(seconds: 15)) {
        await _guarded(
          Future.any([
            reply.news,
            Future<void>.delayed(const Duration(seconds: 1)),
          ]),
        );
      }
    }
    reply.stop();
    return reply.text;
  }

  static const _handedBack = 'The owner used the phone meanwhile and handed it '
      'back. Look at the screen again and go on from there.';

  static bool _movesOn(PhoneAction action) => switch (action.type) {
        PhoneActionType.tap || PhoneActionType.type => action.enter,
        _ => true,
      };

  /// The request, and what a model that [remembers] has then been shown.
  (String, ({String package, List<String> lines, int log})) _prompt(
    String task,
    PhoneScreen screen,
    bool usable,
    String note,
  ) {
    final last = remembers ? _shown : null;
    final out = StringBuffer('Task from the owner: $task\n');
    for (final extra in _said) {
      out.writeln('The owner added: $extra');
    }
    final from = last?.log ?? (_log.length > 12 ? _log.length - 12 : 0);
    if (_log.length > from) {
      out.writeln('\nYour last actions:');
      for (final line in _log.skip(from)) {
        out.writeln('- ${neutralizeInjection(line)}');
      }
    }
    if (note.isNotEmpty) out.writeln('\nNote: $note');
    out.writeln();
    var lines = const <String>[];
    if (screen.home) {
      out.write('The home screen is showing. Open an app by its name.');
    } else if (!usable) {
      out.write(
        '${neutralizeInjection(screen.app)} is in front and you may not use '
        'it. Open another app by its name, or finish.',
      );
    } else {
      final text = screen.describe(brief: brief);
      lines = text.split('\n');
      out.writeln('App in front: ${neutralizeInjection(screen.app)}');
      final changed =
          last?.package == screen.package ? _changed(last!.lines, lines) : null;
      if (changed == null) {
        out.write(
          'The current screen:\n'
          '${fenceUntrusted(text.isEmpty ? '(no readable controls)' : text)}',
        );
      } else if (changed.isEmpty) {
        out.write('The screen is the same as before.');
      } else {
        out.write(
          'The screen is the same as before, except for these controls:\n'
          '${fenceUntrusted(changed.join('\n'))}',
        );
      }
    }
    return (
      out.toString(),
      (package: usable ? screen.package : '', lines: lines, log: _log.length),
    );
  }

  /// The lines that differ, or null when most do or the numbers moved.
  static List<String>? _changed(List<String> before, List<String> now) {
    if (before.length != now.length) return null;
    final changed = [
      for (var i = 0; i < now.length; i++)
        if (now[i] != before[i]) now[i],
    ];
    return changed.length * 3 <= now.length ? changed : null;
  }

  /// Does [action], or returns why not in words for the model.
  Future<String?> _perform(
    PhoneAction action,
    PhoneScreen screen,
    bool usable,
    String task, {
    bool last = false,
    bool again = false,
  }) async {
    switch (action.type) {
      case PhoneActionType.wait:
        await _waitForChange(screen, const Duration(seconds: 2));
        return null;
      case PhoneActionType.ask:
        _learning = false;
        await _askInWords(action.text);
        return null;
      case PhoneActionType.open:
        return _open(action);
      case PhoneActionType.back || PhoneActionType.home:
        return _act(action, screen, task, last: true);
      default:
        break;
    }
    if (!usable) return 'not allowed in this app';
    final element = screen.element(action.element);
    if (action.type.needsElement && element == null) return 'no such control';

    final verdict = PhoneGuard.check(
      action,
      screen,
      typed: _typed.containsKey(screen.package),
    );
    switch (verdict) {
      case PhoneVerdict.allow:
        break;
      case PhoneVerdict.userOnly:
        _learning = false;
        _fault = false;
        final answer = await _ask(
          l10n.phoneYourTurn(screen.app),
          [l10n.phoneContinue],
          about: action.element,
        );
        return answer == 0
            ? 'the owner did this step; look at the screen'
            : 'only the owner may do this';
      case PhoneVerdict.confirm when mode == PhoneMode.bypass:
        _learning = false;
      case PhoneVerdict.confirm:
        _learning = false;
        final text = action.type == PhoneActionType.type
            ? action.text
            : _typed[screen.package];
        final title =
            element!.title.isEmpty ? l10n.phoneUnnamedButton : element.title;
        final question = action.type == PhoneActionType.type
            ? l10n.phoneAskEnter(screen.app)
            : l10n.phoneAskTap(_short(title, 60), screen.app);
        final out = action.type == PhoneActionType.tap
            ? messageOut(screen, element, task: task, typed: text)
            : null;
        final answer = await _ask(
          out != null
              ? l10n.sendTo(_short(hideCardNumbers(out.text), 300), out.to)
              : text == null
                  ? question
                  : '$question\n\n${_short(text, 300)}',
          out != null
              ? [l10n.sendNow, l10n.sendCancel]
              : [l10n.phoneAllow, l10n.phoneNo],
          about: action.element,
        );
        if (answer != 0) {
          _fault = false;
          return 'the owner said no';
        }
    }
    if (element?.checked != null) _switched = true;
    final outcome = await _act(
      action,
      screen,
      task,
      last: last,
      again: again,
    );
    if (outcome == null && action.type == PhoneActionType.type) {
      _typed[screen.package] = action.text;
    }
    return outcome;
  }

  static String _short(String text, int max) =>
      text.length <= max ? text : '${text.substring(0, max)}…';

  Future<String?> _act(
    PhoneAction action,
    PhoneScreen screen,
    String task, {
    required bool last,
    bool again = false,
  }) async {
    try {
      _next = null;
      final next = await _guarded(
        phone.act(action, screen, next: last ? _images : null),
      );
      if (next != null) _next = _latest = next;
      onEntry(_entry(action, screen));
      return null;
    } on PhoneException catch (e) {
      if (e.code == 'OFF' || e.code == 'ENDED') rethrow;
      if (e.code == 'PAUSED') _fault = false;
      if (e.code != 'CHANGED') return e.message;
      _fault = false;
      final wanted = screen.element(action.element);
      if (wanted == null || again) return e.message;
      // The screen moved a little. The same control may just be elsewhere, and
      // every rule is checked again there.
      final now = _latest.id == screen.id ? await _read() : _latest;
      final same = now.package == screen.package && await _mayUse(now)
          ? now.like(wanted)
          : null;
      if (same == null) {
        _next = now;
        return e.message;
      }
      return _perform(
        action.at(same.index),
        now,
        true,
        task,
        last: last,
        again: true,
      );
    }
  }

  PhoneEntry _entry(PhoneAction action, PhoneScreen screen) {
    final title = screen.element(action.element)?.title ?? '';
    return PhoneEntry(
      switch (action.type) {
        PhoneActionType.hold => PhoneEntryKind.held,
        PhoneActionType.type => PhoneEntryKind.typed,
        PhoneActionType.scroll => PhoneEntryKind.scrolled,
        PhoneActionType.back => PhoneEntryKind.back,
        PhoneActionType.home => PhoneEntryKind.home,
        _ => PhoneEntryKind.tapped,
      },
      action.type == PhoneActionType.type
          ? action.text
          : title.isEmpty
              ? l10n.phoneUnnamedButton
              : _short(title, 60),
    );
  }

  static const _searched = 'ok, with the search';

  Future<String?> _open(PhoneAction action) async {
    final name = action.text;
    final package = findApp(name, _apps) ??
        await _guarded(phone.usualApp(name.toLowerCase()));
    if (package == null || !_apps.containsKey(package)) {
      final near = _apps.values
          .where((label) => appNameIsNear(label, name))
          .take(4)
          .join(', ');
      return near.isEmpty
          ? 'no such app is installed'
          : 'not clear which app; choose one of: $near';
    }
    if (PhoneGuard.isSensitiveApp(package, _apps[package]!) ||
        accessFor(package) == false) {
      return 'this app is off limits';
    }
    if (!await _allowed(package, _apps[package]!)) {
      _fault = false;
      return 'the owner said no';
    }
    try {
      _next = null;
      final (opened, next) = await _guarded(
        phone.open(package, search: action.search, next: _images),
      );
      if (next != null) _next = _latest = next;
      onEntry(PhoneEntry(PhoneEntryKind.opened, _apps[package]!));
      return switch (opened) {
        AppOpened.searched => _searched,
        _ when action.search.isNotEmpty =>
          'opened, but it takes no search this way; use its own search',
        _ => null,
      };
    } on PhoneException catch (e) {
      if (e.code == 'OFF' || e.code == 'ENDED') rethrow;
      return e.message;
    }
  }

  /// Nothing of an app is shown to the model before the user allowed the app.
  Future<bool> _mayUse(PhoneScreen screen) async {
    if (screen.home ||
        screen.blocked ||
        PhoneGuard.isSensitiveApp(screen.package, screen.app)) {
      return false;
    }
    if (!await _allowed(screen.package, screen.app)) return false;
    if (PhoneGuard.isPaymentScreen(screen)) {
      await _ask(l10n.phoneYourTurn(screen.app), [l10n.phoneContinue]);
      return false;
    }
    return true;
  }

  Future<bool> _allowed(String package, String label) async {
    if (accessFor(package) == true || _allowedOnce.contains(package)) {
      return true;
    }
    if (_denied.contains(package)) return false;
    // The phone app is asked about in every mode, unless it is always allowed.
    if (mode != PhoneMode.ask && !PhoneGuard.isBlockedByDefault(package)) {
      return true;
    }
    final answer = await _ask(
      l10n.phoneAskApp(label),
      [l10n.phoneOnce, l10n.phoneAlways, l10n.phoneNo],
    );
    switch (answer) {
      case 0:
        _allowedOnce.add(package);
      case 1:
        await rememberAccess(package, true);
        _allowedOnce.add(package);
      default:
        _denied.add(package);
        return false;
    }
    return true;
  }

  Future<int> _ask(String text, List<String> answers, {int? about}) =>
      _waitForUser(() async {
        readAloud?.call(text);
        onEntry(PhoneEntry(PhoneEntryKind.asked, text));
        final answer = await _guarded(phone.ask(text, answers, about: about));
        if (answer >= 0) {
          onEntry(PhoneEntry(PhoneEntryKind.answered, answers[answer]));
        }
        return answer;
      });

  Future<void> _askInWords(String question) => _waitForUser(() async {
        final said = _answerSaid = Completer<void>();
        readAloud?.call(question);
        onEntry(PhoneEntry(PhoneEntryKind.asked, question));
        await _guarded(phone.askInWords(question));
        await _guarded(said.future);
      });

  Future<T> _waitForUser<T>(Future<T> Function() wait) async {
    _work.stop();
    try {
      return await wait();
    } finally {
      _work.start();
    }
  }

  /// Between any two steps: stop, wait while paused, or run out of time.
  Future<void> _checkpoint() async {
    if (_stopped.isCompleted) throw const _Stopped();
    if (_work.elapsed > maxWork) throw _Limit(l10n.phoneTooLong);
    for (var paused = _paused; paused != null; paused = _paused) {
      final handedBack = paused.future;
      await _waitForUser(() => _guarded(handedBack));
    }
  }

  /// [work], cut short the moment the user stops the task.
  Future<T> _guarded<T>(Future<T> work) => Future.any([
        work,
        _stopped.future.then((_) => throw const _Stopped()),
      ]);
}

class _Limit implements Exception {
  const _Limit(this.message);
  final String message;
}

/// A reply that is still being written.
class _Reply {
  _Reply(Stream<String> pieces, {required this.whole}) {
    _pieces = pieces.listen(
      _take,
      onError: (Object e) {
        error = e;
        _end();
      },
      onDone: () {
        if (!_plan.isClosed && wrong == null) _try(_plan.end);
        _end();
      },
      cancelOnError: true,
    );
  }

  /// Listens to the end, also after the plan is complete.
  final bool whole;
  final _plan = PlanReader();
  final _text = StringBuffer();
  late final StreamSubscription<String> _pieces;
  var _news = Completer<void>();

  /// Why it broke off.
  Object? error;

  /// What is wrong with it, in words for the model.
  String? wrong;

  /// Nothing more comes from the model.
  var isDone = false;

  /// Nothing more can come that counts.
  bool get isOver => isDone || _plan.isClosed || wrong != null;

  String get text => _text.toString();
  String get say => _plan.say ?? '';
  List<PhoneAction> get actions => _plan.actions;
  int? get aim => _plan.aim;

  /// Completes with the next change.
  Future<void> get news => _news.future;

  void _take(String piece) {
    _text.write(piece);
    if (!isOver) _try(() => _plan.add(piece));
    if (isOver && !whole) stop();
    _tell();
  }

  void _try(void Function() read) {
    try {
      read();
    } on FormatException catch (e) {
      wrong = e.message;
    }
  }

  void _end() {
    isDone = true;
    _tell();
  }

  void _tell() {
    final told = _news;
    _news = Completer<void>();
    told.complete();
  }

  void stop() {
    isDone = true;
    unawaited(_pieces.cancel());
  }
}
