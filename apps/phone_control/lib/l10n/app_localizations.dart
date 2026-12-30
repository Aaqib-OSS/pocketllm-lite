import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('hi'),
    Locale('ja'),
    Locale('ko'),
    Locale('zh')
  ];

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @phoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Phone control'**
  String get phoneTitle;

  /// No description provided for @phoneIntro.
  ///
  /// In en, this message translates to:
  /// **'Reads the screen, taps, scrolls and types in your apps, only while a task you started is running.'**
  String get phoneIntro;

  /// No description provided for @phoneIntroModel.
  ///
  /// In en, this message translates to:
  /// **'Your model gets the text on the screen of apps you allow, and pictures if you turn that on. With an online model, this leaves your phone.'**
  String get phoneIntroModel;

  /// No description provided for @phoneIntroAsk.
  ///
  /// In en, this message translates to:
  /// **'Asks before it uses a new app, and before it sends, posts, calls or deletes.'**
  String get phoneIntroAsk;

  /// No description provided for @phoneIntroNever.
  ///
  /// In en, this message translates to:
  /// **'Never opens Settings, bank, payment or password apps. Never types passwords or pays. The Phone app stays closed unless you allow it.'**
  String get phoneIntroNever;

  /// No description provided for @phoneHero.
  ///
  /// In en, this message translates to:
  /// **'What should I do?'**
  String get phoneHero;

  /// No description provided for @phoneTapToTalk.
  ///
  /// In en, this message translates to:
  /// **'Tap to talk'**
  String get phoneTapToTalk;

  /// No description provided for @phoneListening.
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get phoneListening;

  /// No description provided for @phoneExamples.
  ///
  /// In en, this message translates to:
  /// **'Try one'**
  String get phoneExamples;

  /// No description provided for @phoneExampleMusic.
  ///
  /// In en, this message translates to:
  /// **'Play relaxing music on YouTube'**
  String get phoneExampleMusic;

  /// No description provided for @phoneExampleMaps.
  ///
  /// In en, this message translates to:
  /// **'Find a bakery near me in Maps'**
  String get phoneExampleMaps;

  /// No description provided for @phoneOptions.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get phoneOptions;

  /// No description provided for @phoneSlow.
  ///
  /// In en, this message translates to:
  /// **'Slower steps'**
  String get phoneSlow;

  /// No description provided for @phoneAloud.
  ///
  /// In en, this message translates to:
  /// **'Read steps aloud'**
  String get phoneAloud;

  /// No description provided for @phoneIntroTitle.
  ///
  /// In en, this message translates to:
  /// **'Blorple can use your phone for you'**
  String get phoneIntroTitle;

  /// No description provided for @phoneIntroStop.
  ///
  /// In en, this message translates to:
  /// **'Your touches are held back while it works. Tap pause to take over, or the cross to stop. A model can make mistakes, so watch what it does.'**
  String get phoneIntroStop;

  /// No description provided for @phoneGreyedHelp.
  ///
  /// In en, this message translates to:
  /// **'Android holds this switch back for apps from outside a store. On the next page, tap the three dots at the top, then Allow restricted settings.'**
  String get phoneGreyedHelp;

  /// No description provided for @phoneTurnOffConfirm.
  ///
  /// In en, this message translates to:
  /// **'This also turns the switch in Android settings off. To use phone control again, you turn it on there.'**
  String get phoneTurnOffConfirm;

  /// No description provided for @setupStart.
  ///
  /// In en, this message translates to:
  /// **'Set up'**
  String get setupStart;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Three steps and it is ready'**
  String get setupTitle;

  /// No description provided for @setupBlorple.
  ///
  /// In en, this message translates to:
  /// **'Install Blorple'**
  String get setupBlorple;

  /// No description provided for @setupModels.
  ///
  /// In en, this message translates to:
  /// **'Connect your models'**
  String get setupModels;

  /// No description provided for @setupSwitch.
  ///
  /// In en, this message translates to:
  /// **'Turn on the switch in Android'**
  String get setupSwitch;

  /// No description provided for @setupSwitchHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose {name}, switch it on and tap Allow. If you see a list first, look under Downloaded apps or Installed apps. This app opens again by itself.'**
  String setupSwitchHelp(String name);

  /// No description provided for @setupAppInfo.
  ///
  /// In en, this message translates to:
  /// **'Open App info'**
  String get setupAppInfo;

  /// No description provided for @phoneTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off phone control'**
  String get phoneTurnOff;

  /// No description provided for @phoneNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get phoneNotNow;

  /// No description provided for @phoneOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Android settings'**
  String get phoneOpenSettings;

  /// No description provided for @phoneGreyedOut.
  ///
  /// In en, this message translates to:
  /// **'Is the switch greyed out?'**
  String get phoneGreyedOut;

  /// No description provided for @phoneNoModel.
  ///
  /// In en, this message translates to:
  /// **'Add a model in Blorple first.'**
  String get phoneNoModel;

  /// No description provided for @phoneModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get phoneModel;

  /// No description provided for @phoneImages.
  ///
  /// In en, this message translates to:
  /// **'Send screenshots'**
  String get phoneImages;

  /// No description provided for @phoneApps.
  ///
  /// In en, this message translates to:
  /// **'Apps'**
  String get phoneApps;

  /// No description provided for @phoneAppAllowed.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get phoneAppAllowed;

  /// No description provided for @phoneAppNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get phoneAppNever;

  /// No description provided for @phoneAppAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask'**
  String get phoneAppAsk;

  /// No description provided for @phoneMode.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get phoneMode;

  /// No description provided for @phoneModeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get phoneModeAuto;

  /// No description provided for @phoneModeBypass.
  ///
  /// In en, this message translates to:
  /// **'Bypass all'**
  String get phoneModeBypass;

  /// No description provided for @phoneModeAskHelp.
  ///
  /// In en, this message translates to:
  /// **'Asks before it uses a new app, and before it sends, posts, calls or deletes.'**
  String get phoneModeAskHelp;

  /// No description provided for @phoneModeAutoHelp.
  ///
  /// In en, this message translates to:
  /// **'Uses apps without asking. Still asks before it sends, posts, calls or deletes.'**
  String get phoneModeAutoHelp;

  /// No description provided for @phoneModeBypassHelp.
  ///
  /// In en, this message translates to:
  /// **'Does everything without asking. Passwords, payments and bank apps stay yours.'**
  String get phoneModeBypassHelp;

  /// No description provided for @phoneBypassTitle.
  ///
  /// In en, this message translates to:
  /// **'Bypass all questions?'**
  String get phoneBypassTitle;

  /// No description provided for @phoneBypassConfirm.
  ///
  /// In en, this message translates to:
  /// **'It will use any app and send, post or delete without asking you. A model can make mistakes, and text in an app or on a web page can trick it. Watch what it does.'**
  String get phoneBypassConfirm;

  /// No description provided for @phoneTask.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get phoneTask;

  /// No description provided for @phoneTaskHint.
  ///
  /// In en, this message translates to:
  /// **'Set a 10 minute timer'**
  String get phoneTaskHint;

  /// No description provided for @phoneStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get phoneStart;

  /// No description provided for @phoneStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get phoneStop;

  /// No description provided for @phoneNotReady.
  ///
  /// In en, this message translates to:
  /// **'Open Phone control and connect to Blorple first.'**
  String get phoneNotReady;

  /// No description provided for @phoneStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting'**
  String get phoneStarting;

  /// No description provided for @phoneContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get phoneContinue;

  /// No description provided for @phoneOnce.
  ///
  /// In en, this message translates to:
  /// **'Allow once'**
  String get phoneOnce;

  /// No description provided for @phoneAlways.
  ///
  /// In en, this message translates to:
  /// **'Always allow'**
  String get phoneAlways;

  /// No description provided for @phoneAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get phoneAllow;

  /// No description provided for @phoneNo.
  ///
  /// In en, this message translates to:
  /// **'Don\'t allow'**
  String get phoneNo;

  /// No description provided for @phoneAskApp.
  ///
  /// In en, this message translates to:
  /// **'Let Blorple use {app}?'**
  String phoneAskApp(String app);

  /// No description provided for @phoneAskTap.
  ///
  /// In en, this message translates to:
  /// **'Tap \"{button}\" in {app}?'**
  String phoneAskTap(String button, String app);

  /// No description provided for @phoneAskEnter.
  ///
  /// In en, this message translates to:
  /// **'Press Enter in {app}? This may send the text.'**
  String phoneAskEnter(String app);

  /// No description provided for @phoneUnnamedButton.
  ///
  /// In en, this message translates to:
  /// **'a button without a name'**
  String get phoneUnnamedButton;

  /// No description provided for @phoneYourTurn.
  ///
  /// In en, this message translates to:
  /// **'Your turn: do this step in {app} yourself, then tap Continue.'**
  String phoneYourTurn(String app);

  /// No description provided for @phoneStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get phoneStopped;

  /// No description provided for @phoneDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get phoneDone;

  /// No description provided for @phoneStuck.
  ///
  /// In en, this message translates to:
  /// **'Stopped: the same step kept failing.'**
  String get phoneStuck;

  /// No description provided for @phoneTooLong.
  ///
  /// In en, this message translates to:
  /// **'Stopped: the task took too long.'**
  String get phoneTooLong;

  /// No description provided for @phoneModelConfused.
  ///
  /// In en, this message translates to:
  /// **'This model could not follow the steps. Try a larger one.'**
  String get phoneModelConfused;

  /// No description provided for @phoneModelFailed.
  ///
  /// In en, this message translates to:
  /// **'The model did not answer. Check it in Blorple and try again.'**
  String get phoneModelFailed;

  /// No description provided for @linkGet.
  ///
  /// In en, this message translates to:
  /// **'Phone control uses the models you set up in Blorple.'**
  String get linkGet;

  /// No description provided for @linkGetButton.
  ///
  /// In en, this message translates to:
  /// **'Get Blorple'**
  String get linkGetButton;

  /// No description provided for @linkOldTitle.
  ///
  /// In en, this message translates to:
  /// **'Update Blorple'**
  String get linkOldTitle;

  /// No description provided for @linkOld.
  ///
  /// In en, this message translates to:
  /// **'Phone control needs a newer version of Blorple.'**
  String get linkOld;

  /// No description provided for @linkConnect.
  ///
  /// In en, this message translates to:
  /// **'Blorple asks you once whether this app may use your models.'**
  String get linkConnect;

  /// No description provided for @linkConnectButton.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get linkConnectButton;

  /// No description provided for @linkConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to Blorple'**
  String get linkConnecting;

  /// No description provided for @linkOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Blorple'**
  String get linkOpen;

  /// No description provided for @updateTo.
  ///
  /// In en, this message translates to:
  /// **'Update to {version}'**
  String updateTo(String version);

  /// No description provided for @updateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get updateCheck;

  /// No description provided for @updateAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow installs from this app, then come back and tap Update again.'**
  String get updateAllow;

  /// No description provided for @updateFailed.
  ///
  /// In en, this message translates to:
  /// **'The update did not work. Try again later.'**
  String get updateFailed;

  /// No description provided for @wakeTitle.
  ///
  /// In en, this message translates to:
  /// **'Wake word'**
  String get wakeTitle;

  /// No description provided for @wakeSetUp.
  ///
  /// In en, this message translates to:
  /// **'Set up a wake word'**
  String get wakeSetUp;

  /// No description provided for @wakeName.
  ///
  /// In en, this message translates to:
  /// **'What do you want to call it?'**
  String get wakeName;

  /// No description provided for @wakeSay.
  ///
  /// In en, this message translates to:
  /// **'Say “{words}”'**
  String wakeSay(String words);

  /// No description provided for @wakeQuiet.
  ///
  /// In en, this message translates to:
  /// **'I couldn\'t hear you. Say it again.'**
  String get wakeQuiet;

  /// No description provided for @wakeShort.
  ///
  /// In en, this message translates to:
  /// **'That is too short. Use two words, like “Hello Blorple”.'**
  String get wakeShort;

  /// No description provided for @wakeDifferent.
  ///
  /// In en, this message translates to:
  /// **'That sounded different. Say it again.'**
  String get wakeDifferent;

  /// No description provided for @wakeBusy.
  ///
  /// In en, this message translates to:
  /// **'Another app is using the microphone.'**
  String get wakeBusy;

  /// No description provided for @wakeDone.
  ///
  /// In en, this message translates to:
  /// **'Try it: say “{words}” from across the room.'**
  String wakeDone(String words);

  /// No description provided for @wakeLocked.
  ///
  /// In en, this message translates to:
  /// **'Answer when locked'**
  String get wakeLocked;

  /// No description provided for @wakeEase.
  ///
  /// In en, this message translates to:
  /// **'Reacts'**
  String get wakeEase;

  /// No description provided for @wakeCareful.
  ///
  /// In en, this message translates to:
  /// **'Rarely'**
  String get wakeCareful;

  /// No description provided for @wakeNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get wakeNormal;

  /// No description provided for @wakeEasily.
  ///
  /// In en, this message translates to:
  /// **'Easily'**
  String get wakeEasily;

  /// No description provided for @wakeTeach.
  ///
  /// In en, this message translates to:
  /// **'Teach it again'**
  String get wakeTeach;

  /// No description provided for @wakeAbout.
  ///
  /// In en, this message translates to:
  /// **'It listens all the time, but only on this phone, and keeps no recordings. Android shows its microphone sign, and it uses some battery. Someone who sounds like you can wake it too.'**
  String get wakeAbout;

  /// No description provided for @wakeAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow the microphone for this app first.'**
  String get wakeAllow;

  /// No description provided for @wakeFinish.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get wakeFinish;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tasks yet'**
  String get historyEmpty;

  /// No description provided for @historyToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get historyToday;

  /// No description provided for @historyYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get historyYesterday;

  /// No description provided for @historyAgain.
  ///
  /// In en, this message translates to:
  /// **'Do it again'**
  String get historyAgain;

  /// No description provided for @historyDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get historyDelete;

  /// No description provided for @historyDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'This task and its steps are deleted from this phone. This cannot be undone.'**
  String get historyDeleteConfirm;

  /// No description provided for @historyClear.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get historyClear;

  /// No description provided for @historyClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'All tasks and their steps are deleted from this phone. This cannot be undone.'**
  String get historyClearConfirm;

  /// No description provided for @didOpen.
  ///
  /// In en, this message translates to:
  /// **'Opened {what}'**
  String didOpen(String what);

  /// No description provided for @didTap.
  ///
  /// In en, this message translates to:
  /// **'Tapped {what}'**
  String didTap(String what);

  /// No description provided for @didHold.
  ///
  /// In en, this message translates to:
  /// **'Held {what}'**
  String didHold(String what);

  /// No description provided for @didType.
  ///
  /// In en, this message translates to:
  /// **'Typed “{what}”'**
  String didType(String what);

  /// No description provided for @didScroll.
  ///
  /// In en, this message translates to:
  /// **'Scrolled'**
  String get didScroll;

  /// No description provided for @didBack.
  ///
  /// In en, this message translates to:
  /// **'Went back'**
  String get didBack;

  /// No description provided for @didHome.
  ///
  /// In en, this message translates to:
  /// **'Went to the home screen'**
  String get didHome;

  /// No description provided for @sideButton.
  ///
  /// In en, this message translates to:
  /// **'Side button'**
  String get sideButton;

  /// No description provided for @stepAside.
  ///
  /// In en, this message translates to:
  /// **'Switch off for banking apps'**
  String get stepAside;

  /// No description provided for @quickStart.
  ///
  /// In en, this message translates to:
  /// **'Start from anywhere'**
  String get quickStart;

  /// No description provided for @quickTile.
  ///
  /// In en, this message translates to:
  /// **'Add to Quick Settings'**
  String get quickTile;

  /// No description provided for @quickAssistant.
  ///
  /// In en, this message translates to:
  /// **'Set as assistant'**
  String get quickAssistant;

  /// No description provided for @volumeKeys.
  ///
  /// In en, this message translates to:
  /// **'Open with both volume buttons'**
  String get volumeKeys;

  /// No description provided for @nowOpen.
  ///
  /// In en, this message translates to:
  /// **'Opening {what}'**
  String nowOpen(String what);

  /// No description provided for @nowTap.
  ///
  /// In en, this message translates to:
  /// **'Tapping {what}'**
  String nowTap(String what);

  /// No description provided for @nowHold.
  ///
  /// In en, this message translates to:
  /// **'Holding {what}'**
  String nowHold(String what);

  /// No description provided for @nowType.
  ///
  /// In en, this message translates to:
  /// **'Typing “{what}”'**
  String nowType(String what);

  /// No description provided for @nowScroll.
  ///
  /// In en, this message translates to:
  /// **'Scrolling'**
  String get nowScroll;

  /// No description provided for @nowBack.
  ///
  /// In en, this message translates to:
  /// **'Going back'**
  String get nowBack;

  /// No description provided for @nowHome.
  ///
  /// In en, this message translates to:
  /// **'Going to the home screen'**
  String get nowHome;

  /// No description provided for @nowWait.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the screen'**
  String get nowWait;

  /// No description provided for @sendTo.
  ///
  /// In en, this message translates to:
  /// **'Send \"{text}\" to {name}?'**
  String sendTo(String text, String name);

  /// No description provided for @sendNow.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get sendNow;

  /// No description provided for @sendCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get sendCancel;

  /// No description provided for @alreadyOn.
  ///
  /// In en, this message translates to:
  /// **'{name} is already on'**
  String alreadyOn(String name);

  /// No description provided for @alreadyOff.
  ///
  /// In en, this message translates to:
  /// **'{name} is already off'**
  String alreadyOff(String name);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
        'en',
        'es',
        'hi',
        'ja',
        'ko',
        'zh'
      ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'hi':
      return AppLocalizationsHi();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
