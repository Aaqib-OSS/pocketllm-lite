// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get cancel => 'Cancel';

  @override
  String get phoneTitle => 'Phone control';

  @override
  String get phoneIntro =>
      'Reads the screen, taps, scrolls and types in your apps, only while a task you started is running.';

  @override
  String get phoneIntroModel =>
      'Your model gets the text on the screen of apps you allow, and pictures if you turn that on. With an online model, this leaves your phone.';

  @override
  String get phoneIntroAsk =>
      'Asks before it uses a new app, and before it sends, posts, calls or deletes.';

  @override
  String get phoneIntroNever =>
      'Never opens Settings, bank, payment or password apps. Never types passwords or pays. The Phone app stays closed unless you allow it.';

  @override
  String get phoneHero => 'What should I do?';

  @override
  String get phoneTapToTalk => 'Tap to talk';

  @override
  String get phoneListening => 'Listening';

  @override
  String get phoneExamples => 'Try one';

  @override
  String get phoneExampleMusic => 'Play relaxing music on YouTube';

  @override
  String get phoneExampleMaps => 'Find a bakery near me in Maps';

  @override
  String get phoneOptions => 'Options';

  @override
  String get phoneSlow => 'Slower steps';

  @override
  String get phoneAloud => 'Read steps aloud';

  @override
  String get phoneIntroTitle => 'Blorple can use your phone for you';

  @override
  String get phoneIntroStop =>
      'Your touches are held back while it works. Tap pause to take over, or the cross to stop. A model can make mistakes, so watch what it does.';

  @override
  String get phoneGreyedHelp =>
      'Android holds this switch back for apps from outside a store. On the next page, tap the three dots at the top, then Allow restricted settings.';

  @override
  String get phoneTurnOffConfirm =>
      'This also turns the switch in Android settings off. To use phone control again, you turn it on there.';

  @override
  String get setupStart => 'Set up';

  @override
  String get setupTitle => 'Three steps and it is ready';

  @override
  String get setupBlorple => 'Install Blorple';

  @override
  String get setupModels => 'Connect your models';

  @override
  String get setupSwitch => 'Turn on the switch in Android';

  @override
  String setupSwitchHelp(String name) {
    return 'Choose $name, switch it on and tap Allow. If you see a list first, look under Downloaded apps or Installed apps. This app opens again by itself.';
  }

  @override
  String get setupAppInfo => 'Open App info';

  @override
  String get phoneTurnOff => 'Turn off phone control';

  @override
  String get phoneNotNow => 'Not now';

  @override
  String get phoneOpenSettings => 'Open Android settings';

  @override
  String get phoneGreyedOut => 'Is the switch greyed out?';

  @override
  String get phoneNoModel => 'Add a model in Blorple first.';

  @override
  String get phoneModel => 'Model';

  @override
  String get phoneImages => 'Send screenshots';

  @override
  String get phoneApps => 'Apps';

  @override
  String get phoneAppAllowed => 'Allowed';

  @override
  String get phoneAppNever => 'Never';

  @override
  String get phoneAppAsk => 'Ask';

  @override
  String get phoneMode => 'Permissions';

  @override
  String get phoneModeAuto => 'Auto';

  @override
  String get phoneModeBypass => 'Bypass all';

  @override
  String get phoneModeAskHelp =>
      'Asks before it uses a new app, and before it sends, posts, calls or deletes.';

  @override
  String get phoneModeAutoHelp =>
      'Uses apps without asking. Still asks before it sends, posts, calls or deletes.';

  @override
  String get phoneModeBypassHelp =>
      'Does everything without asking. Passwords, payments and bank apps stay yours.';

  @override
  String get phoneBypassTitle => 'Bypass all questions?';

  @override
  String get phoneBypassConfirm =>
      'It will use any app and send, post or delete without asking you. A model can make mistakes, and text in an app or on a web page can trick it. Watch what it does.';

  @override
  String get phoneTask => 'Task';

  @override
  String get phoneTaskHint => 'Set a 10 minute timer';

  @override
  String get phoneStart => 'Start';

  @override
  String get phoneStop => 'Stop';

  @override
  String get phoneNotReady =>
      'Open Phone control and connect to Blorple first.';

  @override
  String get phoneStarting => 'Starting';

  @override
  String get phoneContinue => 'Continue';

  @override
  String get phoneOnce => 'Allow once';

  @override
  String get phoneAlways => 'Always allow';

  @override
  String get phoneAllow => 'Allow';

  @override
  String get phoneNo => 'Don\'t allow';

  @override
  String phoneAskApp(String app) {
    return 'Let Blorple use $app?';
  }

  @override
  String phoneAskTap(String button, String app) {
    return 'Tap \"$button\" in $app?';
  }

  @override
  String phoneAskEnter(String app) {
    return 'Press Enter in $app? This may send the text.';
  }

  @override
  String get phoneUnnamedButton => 'a button without a name';

  @override
  String phoneYourTurn(String app) {
    return 'Your turn: do this step in $app yourself, then tap Continue.';
  }

  @override
  String get phoneStopped => 'Stopped';

  @override
  String get phoneDone => 'Done';

  @override
  String get phoneStuck => 'Stopped: the same step kept failing.';

  @override
  String get phoneTooLong => 'Stopped: the task took too long.';

  @override
  String get phoneModelConfused =>
      'This model could not follow the steps. Try a larger one.';

  @override
  String get phoneModelFailed =>
      'The model did not answer. Check it in Blorple and try again.';

  @override
  String get linkGet => 'Phone control uses the models you set up in Blorple.';

  @override
  String get linkGetButton => 'Get Blorple';

  @override
  String get linkOldTitle => 'Update Blorple';

  @override
  String get linkOld => 'Phone control needs a newer version of Blorple.';

  @override
  String get linkConnect =>
      'Blorple asks you once whether this app may use your models.';

  @override
  String get linkConnectButton => 'Connect';

  @override
  String get linkConnecting => 'Connecting to Blorple';

  @override
  String get linkOpen => 'Open Blorple';

  @override
  String updateTo(String version) {
    return 'Update to $version';
  }

  @override
  String get updateCheck => 'Check for updates';

  @override
  String get updateAllow =>
      'Allow installs from this app, then come back and tap Update again.';

  @override
  String get updateFailed => 'The update did not work. Try again later.';

  @override
  String get wakeTitle => 'Wake word';

  @override
  String get wakeSetUp => 'Set up a wake word';

  @override
  String get wakeName => 'What do you want to call it?';

  @override
  String wakeSay(String words) {
    return 'Say “$words”';
  }

  @override
  String get wakeQuiet => 'I couldn\'t hear you. Say it again.';

  @override
  String get wakeShort =>
      'That is too short. Use two words, like “Hello Blorple”.';

  @override
  String get wakeDifferent => 'That sounded different. Say it again.';

  @override
  String get wakeBusy => 'Another app is using the microphone.';

  @override
  String wakeDone(String words) {
    return 'Try it: say “$words” from across the room.';
  }

  @override
  String get wakeLocked => 'Answer when locked';

  @override
  String get wakeEase => 'Reacts';

  @override
  String get wakeCareful => 'Rarely';

  @override
  String get wakeNormal => 'Normal';

  @override
  String get wakeEasily => 'Easily';

  @override
  String get wakeTeach => 'Teach it again';

  @override
  String get wakeAbout =>
      'It listens all the time, but only on this phone, and keeps no recordings. Android shows its microphone sign, and it uses some battery. Someone who sounds like you can wake it too.';

  @override
  String get wakeAllow => 'Allow the microphone for this app first.';

  @override
  String get wakeFinish => 'Done';

  @override
  String get historyTitle => 'History';

  @override
  String get historyEmpty => 'No tasks yet';

  @override
  String get historyToday => 'Today';

  @override
  String get historyYesterday => 'Yesterday';

  @override
  String get historyAgain => 'Do it again';

  @override
  String get historyDelete => 'Delete';

  @override
  String get historyDeleteConfirm =>
      'This task and its steps are deleted from this phone. This cannot be undone.';

  @override
  String get historyClear => 'Clear history';

  @override
  String get historyClearConfirm =>
      'All tasks and their steps are deleted from this phone. This cannot be undone.';

  @override
  String didOpen(String what) {
    return 'Opened $what';
  }

  @override
  String didTap(String what) {
    return 'Tapped $what';
  }

  @override
  String didHold(String what) {
    return 'Held $what';
  }

  @override
  String didType(String what) {
    return 'Typed “$what”';
  }

  @override
  String get didScroll => 'Scrolled';

  @override
  String get didBack => 'Went back';

  @override
  String get didHome => 'Went to the home screen';

  @override
  String get sideButton => 'Side button';

  @override
  String get stepAside => 'Switch off for banking apps';

  @override
  String get quickStart => 'Start from anywhere';

  @override
  String get quickTile => 'Add to Quick Settings';

  @override
  String get quickAssistant => 'Set as assistant';

  @override
  String get volumeKeys => 'Open with both volume buttons';

  @override
  String nowOpen(String what) {
    return 'Opening $what';
  }

  @override
  String nowTap(String what) {
    return 'Tapping $what';
  }

  @override
  String nowHold(String what) {
    return 'Holding $what';
  }

  @override
  String nowType(String what) {
    return 'Typing “$what”';
  }

  @override
  String get nowScroll => 'Scrolling';

  @override
  String get nowBack => 'Going back';

  @override
  String get nowHome => 'Going to the home screen';

  @override
  String get nowWait => 'Waiting for the screen';

  @override
  String sendTo(String text, String name) {
    return 'Send \"$text\" to $name?';
  }

  @override
  String get sendNow => 'Send';

  @override
  String get sendCancel => 'Cancel';

  @override
  String alreadyOn(String name) {
    return '$name is already on';
  }

  @override
  String alreadyOff(String name) {
    return '$name is already off';
  }
}
