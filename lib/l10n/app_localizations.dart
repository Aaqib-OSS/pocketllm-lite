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

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Blorple'**
  String get appTitle;

  /// No description provided for @chatSettings.
  ///
  /// In en, this message translates to:
  /// **'Chat Settings'**
  String get chatSettings;

  /// No description provided for @enableTools.
  ///
  /// In en, this message translates to:
  /// **'Native Agentic Tools'**
  String get enableTools;

  /// No description provided for @enableRag.
  ///
  /// In en, this message translates to:
  /// **'Knowledge Base (RAG)'**
  String get enableRag;

  /// No description provided for @temperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get temperature;

  /// No description provided for @topP.
  ///
  /// In en, this message translates to:
  /// **'Top P'**
  String get topP;

  /// No description provided for @systemPrompt.
  ///
  /// In en, this message translates to:
  /// **'System Prompt'**
  String get systemPrompt;

  /// No description provided for @applyChanges.
  ///
  /// In en, this message translates to:
  /// **'Apply Changes'**
  String get applyChanges;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @deleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete Message'**
  String get deleteMessage;

  /// No description provided for @clearChat.
  ///
  /// In en, this message translates to:
  /// **'Clear Conversation'**
  String get clearChat;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @benchmarks.
  ///
  /// In en, this message translates to:
  /// **'Benchmarks'**
  String get benchmarks;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'Device language'**
  String get languageSystemDefault;

  /// No description provided for @languageUnreviewed.
  ///
  /// In en, this message translates to:
  /// **'Translation not yet reviewed'**
  String get languageUnreviewed;

  /// No description provided for @languageCoverageNote.
  ///
  /// In en, this message translates to:
  /// **'Only part of the app is translated so far. Anything without a translation is shown in English.'**
  String get languageCoverageNote;

  /// No description provided for @modelSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Get your first model'**
  String get modelSetupTitle;

  /// No description provided for @chatInputAttachImageTitle.
  ///
  /// In en, this message translates to:
  /// **'Attach Image'**
  String get chatInputAttachImageTitle;

  /// No description provided for @chatInputCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get chatInputCamera;

  /// No description provided for @chatInputGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get chatInputGallery;

  /// No description provided for @chatInputFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'File too large. Limit to 200KB.'**
  String get chatInputFileTooLarge;

  /// No description provided for @chatInputMessageTooLong.
  ///
  /// In en, this message translates to:
  /// **'Message too long. Please limit to {maxLength} characters.'**
  String chatInputMessageTooLong(int maxLength);

  /// No description provided for @chatInputNoImageCapability.
  ///
  /// In en, this message translates to:
  /// **'The selected model has no verified image-input capability.'**
  String get chatInputNoImageCapability;

  /// No description provided for @chatInputOllamaNotConnectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Ollama Not Connected'**
  String get chatInputOllamaNotConnectedTitle;

  /// No description provided for @chatInputOllamaNotConnectedBody.
  ///
  /// In en, this message translates to:
  /// **'Please ensure Ollama is running and connected. Check your setup and try again.'**
  String get chatInputOllamaNotConnectedBody;

  /// No description provided for @chatInputSetupGuide.
  ///
  /// In en, this message translates to:
  /// **'Setup Guide'**
  String get chatInputSetupGuide;

  /// No description provided for @chatInputCannotEnhance.
  ///
  /// In en, this message translates to:
  /// **'Cannot enhance prompt: Ollama not connected'**
  String get chatInputCannotEnhance;

  /// No description provided for @chatInputSelectEnhancer.
  ///
  /// In en, this message translates to:
  /// **'Select a Prompt Enhancer model in Settings first.'**
  String get chatInputSelectEnhancer;

  /// No description provided for @chatInputPromptEnhanced.
  ///
  /// In en, this message translates to:
  /// **'Prompt enhanced!'**
  String get chatInputPromptEnhanced;

  /// No description provided for @chatInputEnhancementFailed.
  ///
  /// In en, this message translates to:
  /// **'Enhancement failed—check the selected model and runtime.'**
  String get chatInputEnhancementFailed;

  /// No description provided for @chatInputTavilyKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'Tavily API Key Required'**
  String get chatInputTavilyKeyTitle;

  /// No description provided for @chatInputTavilyKeyBody.
  ///
  /// In en, this message translates to:
  /// **'Web Search requires a Tavily API Key. Please go to Settings to configure it.'**
  String get chatInputTavilyKeyBody;

  /// No description provided for @chatInputWebSearchUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'No web search available'**
  String get chatInputWebSearchUnavailableTitle;

  /// No description provided for @chatInputWebSearchUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'Every web search provider is switched off. Open Settings › Connectors to turn on a free provider or add a key.'**
  String get chatInputWebSearchUnavailableBody;

  /// No description provided for @chatInputAddImage.
  ///
  /// In en, this message translates to:
  /// **'Add image'**
  String get chatInputAddImage;

  /// No description provided for @chatInputChooseImageSource.
  ///
  /// In en, this message translates to:
  /// **'Choose a camera or gallery image'**
  String get chatInputChooseImageSource;

  /// No description provided for @chatInputNoVisionSupport.
  ///
  /// In en, this message translates to:
  /// **'Unavailable: selected model has no verified vision support'**
  String get chatInputNoVisionSupport;

  /// No description provided for @chatInputAttachTextFile.
  ///
  /// In en, this message translates to:
  /// **'Attach text file'**
  String get chatInputAttachTextFile;

  /// No description provided for @chatInputUsePromptTemplate.
  ///
  /// In en, this message translates to:
  /// **'Use prompt template'**
  String get chatInputUsePromptTemplate;

  /// No description provided for @chatInputEnhancePrompt.
  ///
  /// In en, this message translates to:
  /// **'Enhance prompt'**
  String get chatInputEnhancePrompt;

  /// No description provided for @chatInputSelectEnhancerHint.
  ///
  /// In en, this message translates to:
  /// **'Select an enhancer model in Settings first'**
  String get chatInputSelectEnhancerHint;

  /// No description provided for @chatInputEditingMessage.
  ///
  /// In en, this message translates to:
  /// **'Editing message'**
  String get chatInputEditingMessage;

  /// No description provided for @chatInputAttachedFile.
  ///
  /// In en, this message translates to:
  /// **'Attached file {name}'**
  String chatInputAttachedFile(String name);

  /// No description provided for @chatInputHintEnhancing.
  ///
  /// In en, this message translates to:
  /// **'Enhancing your prompt...'**
  String get chatInputHintEnhancing;

  /// No description provided for @chatInputHintMessage.
  ///
  /// In en, this message translates to:
  /// **'Message Blorple...'**
  String get chatInputHintMessage;

  /// No description provided for @chatInputSelectPersona.
  ///
  /// In en, this message translates to:
  /// **'Select Persona'**
  String get chatInputSelectPersona;

  /// No description provided for @chatInputActivePersona.
  ///
  /// In en, this message translates to:
  /// **'Active Persona: {name}'**
  String chatInputActivePersona(String name);

  /// No description provided for @chatInputMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More message actions'**
  String get chatInputMoreActions;

  /// No description provided for @chatInputAddImageTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Image'**
  String get chatInputAddImageTitle;

  /// No description provided for @chatInputImageNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Image input is not verified for this model'**
  String get chatInputImageNotVerified;

  /// No description provided for @chatInputAttachFile.
  ///
  /// In en, this message translates to:
  /// **'Attach File'**
  String get chatInputAttachFile;

  /// No description provided for @chatInputTemplates.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get chatInputTemplates;

  /// No description provided for @chatInputListening.
  ///
  /// In en, this message translates to:
  /// **'Listening...'**
  String get chatInputListening;

  /// No description provided for @chatInputVoiceInput.
  ///
  /// In en, this message translates to:
  /// **'Voice Input'**
  String get chatInputVoiceInput;

  /// No description provided for @chatInputWebSearchEnabled.
  ///
  /// In en, this message translates to:
  /// **'Web Search Enabled'**
  String get chatInputWebSearchEnabled;

  /// No description provided for @chatInputWebSearchDisabled.
  ///
  /// In en, this message translates to:
  /// **'Web Search Disabled'**
  String get chatInputWebSearchDisabled;

  /// No description provided for @chatInputStopGenerating.
  ///
  /// In en, this message translates to:
  /// **'Stop generating'**
  String get chatInputStopGenerating;

  /// No description provided for @chatInputSendShortcut.
  ///
  /// In en, this message translates to:
  /// **'Send (Ctrl/⌘ + Enter)'**
  String get chatInputSendShortcut;

  /// No description provided for @chatInputAiLimitationsLabel.
  ///
  /// In en, this message translates to:
  /// **'About AI limitations'**
  String get chatInputAiLimitationsLabel;

  /// No description provided for @chatInputAiLimitationsTitle.
  ///
  /// In en, this message translates to:
  /// **'AI limitations'**
  String get chatInputAiLimitationsTitle;

  /// No description provided for @chatInputAiLimitationsBody.
  ///
  /// In en, this message translates to:
  /// **'Blorple can run compatible models on your device or use endpoints you configure. Models can make mistakes or invent facts. Check anything important.'**
  String get chatInputAiLimitationsBody;

  /// No description provided for @chatInputGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get chatInputGotIt;

  /// No description provided for @chatInputAiDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'AI can make mistakes. Check important info.'**
  String get chatInputAiDisclaimer;

  /// No description provided for @chatInputSelectAiPersona.
  ///
  /// In en, this message translates to:
  /// **'Select AI Persona'**
  String get chatInputSelectAiPersona;

  /// No description provided for @chatInputManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get chatInputManage;

  /// No description provided for @chatMenuMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get chatMenuMoreOptions;

  /// No description provided for @chatMenuVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice conversation'**
  String get chatMenuVoice;

  /// No description provided for @chatMenuChatSettings.
  ///
  /// In en, this message translates to:
  /// **'Chat settings'**
  String get chatMenuChatSettings;

  /// No description provided for @chatMenuMedia.
  ///
  /// In en, this message translates to:
  /// **'Media in this chat'**
  String get chatMenuMedia;

  /// No description provided for @chatMenuAppSettings.
  ///
  /// In en, this message translates to:
  /// **'App settings'**
  String get chatMenuAppSettings;

  /// No description provided for @chatMenuUnload.
  ///
  /// In en, this message translates to:
  /// **'Unload model from memory'**
  String get chatMenuUnload;

  /// No description provided for @chatBodyScrollToBottom.
  ///
  /// In en, this message translates to:
  /// **'Scroll to bottom'**
  String get chatBodyScrollToBottom;

  /// No description provided for @chatBodyNoModelReady.
  ///
  /// In en, this message translates to:
  /// **'No model ready'**
  String get chatBodyNoModelReady;

  /// No description provided for @chatBodyDisconnectedBody.
  ///
  /// In en, this message translates to:
  /// **'Download an on-device model, or connect an Ollama or OpenAI-compatible server.'**
  String get chatBodyDisconnectedBody;

  /// No description provided for @chatBodyGetModel.
  ///
  /// In en, this message translates to:
  /// **'Get a model'**
  String get chatBodyGetModel;

  /// No description provided for @chatBodyConnectServer.
  ///
  /// In en, this message translates to:
  /// **'Connect a server'**
  String get chatBodyConnectServer;

  /// No description provided for @chatBodySetupGuide.
  ///
  /// In en, this message translates to:
  /// **'Setup guide'**
  String get chatBodySetupGuide;

  /// No description provided for @chatBodyRemoteModel.
  ///
  /// In en, this message translates to:
  /// **'Remote model'**
  String get chatBodyRemoteModel;

  /// No description provided for @chatBodyGreetingNamed.
  ///
  /// In en, this message translates to:
  /// **'Hi {name}, what\'s on your mind?'**
  String chatBodyGreetingNamed(String name);

  /// No description provided for @chatBodyGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hi, what\'s on your mind?'**
  String get chatBodyGreeting;

  /// No description provided for @chatBodyOnThisPhone.
  ///
  /// In en, this message translates to:
  /// **'On this phone'**
  String get chatBodyOnThisPhone;

  /// No description provided for @chatBodyYourServer.
  ///
  /// In en, this message translates to:
  /// **'Your server'**
  String get chatBodyYourServer;

  /// No description provided for @chatBodyLoadingModel.
  ///
  /// In en, this message translates to:
  /// **'*Loading model, please wait...*'**
  String get chatBodyLoadingModel;

  /// No description provided for @historySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search chats...'**
  String get historySearchHint;

  /// No description provided for @historySelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} Selected} other{{count} Selected}}'**
  String historySelectedCount(int count);

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat History'**
  String get historyTitle;

  /// No description provided for @historyCancelSelection.
  ///
  /// In en, this message translates to:
  /// **'Cancel selection'**
  String get historyCancelSelection;

  /// No description provided for @historyTagSelected.
  ///
  /// In en, this message translates to:
  /// **'Tag selected chats'**
  String get historyTagSelected;

  /// No description provided for @historyArchiveSelected.
  ///
  /// In en, this message translates to:
  /// **'Archive selected chats'**
  String get historyArchiveSelected;

  /// No description provided for @historyExportSelected.
  ///
  /// In en, this message translates to:
  /// **'Export selected chats'**
  String get historyExportSelected;

  /// No description provided for @historyDeleteSelected.
  ///
  /// In en, this message translates to:
  /// **'Delete selected chats'**
  String get historyDeleteSelected;

  /// No description provided for @historySearchChats.
  ///
  /// In en, this message translates to:
  /// **'Search chats'**
  String get historySearchChats;

  /// No description provided for @historyFilterChats.
  ///
  /// In en, this message translates to:
  /// **'Filter chats'**
  String get historyFilterChats;

  /// No description provided for @historyArchivedChats.
  ///
  /// In en, this message translates to:
  /// **'Archived Chats'**
  String get historyArchivedChats;

  /// No description provided for @historyManageChats.
  ///
  /// In en, this message translates to:
  /// **'Manage Chats'**
  String get historyManageChats;

  /// No description provided for @historyDeselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect All'**
  String get historyDeselectAll;

  /// No description provided for @historySelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get historySelectAll;

  /// No description provided for @historyModelFilter.
  ///
  /// In en, this message translates to:
  /// **'Model: {model}'**
  String historyModelFilter(String model);

  /// No description provided for @historyTagFilter.
  ///
  /// In en, this message translates to:
  /// **'Tag: {tag}'**
  String historyTagFilter(String tag);

  /// No description provided for @historyAfterFilter.
  ///
  /// In en, this message translates to:
  /// **'After: {date}'**
  String historyAfterFilter(String date);

  /// No description provided for @historyNoResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get historyNoResultsTitle;

  /// No description provided for @historyNoResultsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your search or filters'**
  String get historyNoResultsSubtitle;

  /// No description provided for @historyNoChatTitle.
  ///
  /// In en, this message translates to:
  /// **'No chat history'**
  String get historyNoChatTitle;

  /// No description provided for @historyNoChatSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start a new conversation to begin'**
  String get historyNoChatSubtitle;

  /// No description provided for @historyStartNewChat.
  ///
  /// In en, this message translates to:
  /// **'Start New Chat'**
  String get historyStartNewChat;

  /// No description provided for @historyNoActiveTitle.
  ///
  /// In en, this message translates to:
  /// **'No active chats'**
  String get historyNoActiveTitle;

  /// No description provided for @historyNoActiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'All your chats are archived'**
  String get historyNoActiveSubtitle;

  /// No description provided for @historyViewArchived.
  ///
  /// In en, this message translates to:
  /// **'View Archived'**
  String get historyViewArchived;

  /// No description provided for @historyPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get historyPinned;

  /// No description provided for @historyRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get historyRecent;

  /// No description provided for @historyNewChat.
  ///
  /// In en, this message translates to:
  /// **'New Chat'**
  String get historyNewChat;

  /// No description provided for @historyFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter Chats'**
  String get historyFilterTitle;

  /// No description provided for @historyDateRange.
  ///
  /// In en, this message translates to:
  /// **'Date Range'**
  String get historyDateRange;

  /// No description provided for @historyAnytime.
  ///
  /// In en, this message translates to:
  /// **'Anytime'**
  String get historyAnytime;

  /// No description provided for @historyLast7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 Days'**
  String get historyLast7Days;

  /// No description provided for @historyLast30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 Days'**
  String get historyLast30Days;

  /// No description provided for @historyModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get historyModelLabel;

  /// No description provided for @historyAllModels.
  ///
  /// In en, this message translates to:
  /// **'All Models'**
  String get historyAllModels;

  /// No description provided for @historyTagLabel.
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get historyTagLabel;

  /// No description provided for @historyAllTags.
  ///
  /// In en, this message translates to:
  /// **'All Tags'**
  String get historyAllTags;

  /// No description provided for @historyApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get historyApply;

  /// No description provided for @historyChatOptions.
  ///
  /// In en, this message translates to:
  /// **'Chat Options'**
  String get historyChatOptions;

  /// No description provided for @historyUnpinChat.
  ///
  /// In en, this message translates to:
  /// **'Unpin Chat'**
  String get historyUnpinChat;

  /// No description provided for @historyPinChat.
  ///
  /// In en, this message translates to:
  /// **'Pin Chat'**
  String get historyPinChat;

  /// No description provided for @historyChatUnpinned.
  ///
  /// In en, this message translates to:
  /// **'Chat unpinned'**
  String get historyChatUnpinned;

  /// No description provided for @historyChatPinned.
  ///
  /// In en, this message translates to:
  /// **'Chat pinned'**
  String get historyChatPinned;

  /// No description provided for @historyArchiveChat.
  ///
  /// In en, this message translates to:
  /// **'Archive Chat'**
  String get historyArchiveChat;

  /// No description provided for @historyChatArchived.
  ///
  /// In en, this message translates to:
  /// **'Chat archived'**
  String get historyChatArchived;

  /// No description provided for @historyManageTags.
  ///
  /// In en, this message translates to:
  /// **'Manage Tags'**
  String get historyManageTags;

  /// No description provided for @historyRenameChat.
  ///
  /// In en, this message translates to:
  /// **'Rename Chat'**
  String get historyRenameChat;

  /// No description provided for @historyDeleteChat.
  ///
  /// In en, this message translates to:
  /// **'Delete Chat'**
  String get historyDeleteChat;

  /// No description provided for @historyChatTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Chat Title'**
  String get historyChatTitleLabel;

  /// No description provided for @historySave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get historySave;

  /// No description provided for @historyDeleteChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Chat?'**
  String get historyDeleteChatTitle;

  /// No description provided for @historyDeleteChatBody.
  ///
  /// In en, this message translates to:
  /// **'This chat will be permanently deleted.'**
  String get historyDeleteChatBody;

  /// No description provided for @historyDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get historyDelete;

  /// No description provided for @historyChatDeleted.
  ///
  /// In en, this message translates to:
  /// **'Chat deleted!'**
  String get historyChatDeleted;

  /// No description provided for @historyDeleteSelectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Selected?'**
  String get historyDeleteSelectedTitle;

  /// No description provided for @historyDeleteSelectedBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Delete {count} chat? This cannot be undone.} other{Delete {count} chats? This cannot be undone.}}'**
  String historyDeleteSelectedBody(int count);

  /// No description provided for @historyDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete All'**
  String get historyDeleteAll;

  /// No description provided for @historyChatsDeleted.
  ///
  /// In en, this message translates to:
  /// **'Chats deleted successfully!'**
  String get historyChatsDeleted;

  /// No description provided for @historySelectedChatsArchived.
  ///
  /// In en, this message translates to:
  /// **'Selected chats archived'**
  String get historySelectedChatsArchived;

  /// No description provided for @historyTagSelectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Tag Selected Chats'**
  String get historyTagSelectedTitle;

  /// No description provided for @historyTagNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Tag name'**
  String get historyTagNameLabel;

  /// No description provided for @historySuggestions.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get historySuggestions;

  /// No description provided for @historyRemoveTag.
  ///
  /// In en, this message translates to:
  /// **'Remove Tag'**
  String get historyRemoveTag;

  /// No description provided for @historyAddTag.
  ///
  /// In en, this message translates to:
  /// **'Add Tag'**
  String get historyAddTag;

  /// No description provided for @historyTagAdded.
  ///
  /// In en, this message translates to:
  /// **'Tag \"{tag}\" added to chats'**
  String historyTagAdded(String tag);

  /// No description provided for @historyTagRemoved.
  ///
  /// In en, this message translates to:
  /// **'Tag \"{tag}\" removed from chats'**
  String historyTagRemoved(String tag);

  /// No description provided for @historyOpenChat.
  ///
  /// In en, this message translates to:
  /// **'Open chat'**
  String get historyOpenChat;

  /// No description provided for @onboardingWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Blorple'**
  String get onboardingWelcomeTitle;

  /// No description provided for @onboardingWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'A local-first assistant with clear network controls.\n\nRun models on this phone, or connect an Ollama or OpenAI-compatible server you choose. Optional online features stay under your control.'**
  String get onboardingWelcomeBody;

  /// No description provided for @onboardingSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Setup & Chat'**
  String get onboardingSetupTitle;

  /// No description provided for @onboardingSetupBody.
  ///
  /// In en, this message translates to:
  /// **'Choose a verified on-device model, or connect to an Ollama server on a trusted computer. Android/Termux builds are experimental and not officially supported by Ollama.\n\nCustomize your experience with different models, system prompts, and themes.'**
  String get onboardingSetupBody;

  /// No description provided for @onboardingPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Connection Controls'**
  String get onboardingPrivacyTitle;

  /// No description provided for @onboardingPrivacyBody.
  ///
  /// In en, this message translates to:
  /// **'Configure network permissions according to your privacy standards. All settings can be adjusted later.'**
  String get onboardingPrivacyBody;

  /// No description provided for @onboardingAutoUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Check GitHub for updates automatically?'**
  String get onboardingAutoUpdateTitle;

  /// No description provided for @onboardingAutoUpdateBody.
  ///
  /// In en, this message translates to:
  /// **'Connects to api.github.com for new releases. (Default: Off)'**
  String get onboardingAutoUpdateBody;

  /// No description provided for @onboardingOnlineModelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow optional online model browsing?'**
  String get onboardingOnlineModelsTitle;

  /// No description provided for @onboardingOnlineModelsBody.
  ///
  /// In en, this message translates to:
  /// **'Enables searching Hugging Face for downloadable GGUF models.'**
  String get onboardingOnlineModelsBody;

  /// No description provided for @onboardingStrictOfflineTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Strict Offline Mode'**
  String get onboardingStrictOfflineTitle;

  /// No description provided for @onboardingStrictOfflineBody.
  ///
  /// In en, this message translates to:
  /// **'Blocks all non-loopback network calls at application level.'**
  String get onboardingStrictOfflineBody;

  /// No description provided for @onboardingGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get onboardingGetStarted;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Get your first model'**
  String get setupTitle;

  /// No description provided for @setupIntro.
  ///
  /// In en, this message translates to:
  /// **'A model is the AI itself. Run one on this phone, or connect a server you control. You can change this any time.'**
  String get setupIntro;

  /// No description provided for @setupNoFitMessage.
  ///
  /// In en, this message translates to:
  /// **'No catalog model fits the memory and storage measured on this device. You can still use your own server or import a GGUF file.'**
  String get setupNoFitMessage;

  /// No description provided for @setupCatalogError.
  ///
  /// In en, this message translates to:
  /// **'The model catalog could not be loaded: {error}'**
  String setupCatalogError(String error);

  /// No description provided for @setupDownloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Download {name}?'**
  String setupDownloadTitle(String name);

  /// No description provided for @setupDownloadBody.
  ///
  /// In en, this message translates to:
  /// **'{sizeMb} MB from Hugging Face, checked against its published size and SHA-256, then stored privately on this phone. Use Wi-Fi if you are on a metered connection.\n\nLicense: {license}.'**
  String setupDownloadBody(int sizeMb, String license);

  /// No description provided for @setupLicenseNotSupplied.
  ///
  /// In en, this message translates to:
  /// **'not supplied by catalog metadata'**
  String get setupLicenseNotSupplied;

  /// No description provided for @setupDiscoveryOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Model discovery is off'**
  String get setupDiscoveryOffTitle;

  /// No description provided for @setupDiscoveryOffBody.
  ///
  /// In en, this message translates to:
  /// **'Strict Offline Mode or the online model browsing switch is on, so the catalog will not be contacted. Go back one step to change that, or import a GGUF file or use your own server below.'**
  String get setupDiscoveryOffBody;

  /// No description provided for @setupFindTitle.
  ///
  /// In en, this message translates to:
  /// **'Find a model for this phone'**
  String get setupFindTitle;

  /// No description provided for @setupFindBody.
  ///
  /// In en, this message translates to:
  /// **'Blorple checks your free memory and storage, then lists models that should fit. Choosing one downloads it from Hugging Face; no personal data is sent.'**
  String get setupFindBody;

  /// No description provided for @setupFindModels.
  ///
  /// In en, this message translates to:
  /// **'Find models'**
  String get setupFindModels;

  /// No description provided for @setupCheckingDevice.
  ///
  /// In en, this message translates to:
  /// **'Checking your device and catalog…'**
  String get setupCheckingDevice;

  /// No description provided for @setupCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load models'**
  String get setupCouldNotLoad;

  /// No description provided for @setupUnknownError.
  ///
  /// In en, this message translates to:
  /// **'Unknown error.'**
  String get setupUnknownError;

  /// No description provided for @setupTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get setupTryAgain;

  /// No description provided for @setupHeadsUp.
  ///
  /// In en, this message translates to:
  /// **'Heads up'**
  String get setupHeadsUp;

  /// No description provided for @setupDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {name}'**
  String setupDownloading(String name);

  /// No description provided for @setupModelGeneric.
  ///
  /// In en, this message translates to:
  /// **'model'**
  String get setupModelGeneric;

  /// No description provided for @setupProgressStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get setupProgressStarting;

  /// No description provided for @setupProgress.
  ///
  /// In en, this message translates to:
  /// **'{phase} · {percent}% · {downloaded} of {total} MB'**
  String setupProgress(
      String phase, String percent, String downloaded, String total);

  /// No description provided for @setupCancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get setupCancelDownload;

  /// No description provided for @setupInstalled.
  ///
  /// In en, this message translates to:
  /// **'{name} is ready'**
  String setupInstalled(String name);

  /// No description provided for @setupModelFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get setupModelFallbackTitle;

  /// No description provided for @setupInstalledBody.
  ///
  /// In en, this message translates to:
  /// **'It is installed and set as your default. Tap Get Started to open chat. The first reply loads the model and can take a moment.'**
  String get setupInstalledBody;

  /// No description provided for @setupUnknown.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get setupUnknown;

  /// No description provided for @setupSizeMb.
  ///
  /// In en, this message translates to:
  /// **'{sizeMb} MB'**
  String setupSizeMb(String sizeMb);

  /// No description provided for @setupSizeGb.
  ///
  /// In en, this message translates to:
  /// **'{sizeGb} GB'**
  String setupSizeGb(String sizeGb);

  /// No description provided for @setupModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{size} · {license} · {badge}, not yet load-tested on this device'**
  String setupModelSubtitle(String size, String license, String badge);

  /// No description provided for @setupDownloadModelTooltip.
  ///
  /// In en, this message translates to:
  /// **'Download {name}'**
  String setupDownloadModelTooltip(String name);

  /// No description provided for @setupOtherWays.
  ///
  /// In en, this message translates to:
  /// **'Other ways to start'**
  String get setupOtherWays;

  /// No description provided for @setupOwnServerTitle.
  ///
  /// In en, this message translates to:
  /// **'Use my own Ollama or compatible server'**
  String get setupOwnServerTitle;

  /// No description provided for @setupOwnServerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set the address in Privacy and network'**
  String get setupOwnServerSubtitle;

  /// No description provided for @setupImportGguf.
  ///
  /// In en, this message translates to:
  /// **'Import a GGUF file I already have'**
  String get setupImportGguf;

  /// No description provided for @setupDecideLater.
  ///
  /// In en, this message translates to:
  /// **'Decide later'**
  String get setupDecideLater;

  /// No description provided for @setupDecideLaterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Chat will guide you when you need a model'**
  String get setupDecideLaterSubtitle;

  /// No description provided for @setupDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'The download did not finish: {error}. Nothing was installed; you can retry or pick another model.'**
  String setupDownloadFailed(String error);

  /// No description provided for @setupDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get setupDownload;

  /// No description provided for @setupDeviceSummary.
  ///
  /// In en, this message translates to:
  /// **'This device: {totalRam} RAM ({freeRam} free), {freeStorage} storage free.'**
  String setupDeviceSummary(
      String totalRam, String freeRam, String freeStorage);

  /// No description provided for @setupPhaseDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get setupPhaseDownloading;

  /// No description provided for @skillDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Skill Details'**
  String get skillDetailsTitle;

  /// No description provided for @skillNotFound.
  ///
  /// In en, this message translates to:
  /// **'Skill not found'**
  String get skillNotFound;

  /// No description provided for @skillDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get skillDescription;

  /// No description provided for @skillSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get skillSource;

  /// No description provided for @skillActive.
  ///
  /// In en, this message translates to:
  /// **'Active & Running'**
  String get skillActive;

  /// No description provided for @skillDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled / Paused'**
  String get skillDisabled;

  /// No description provided for @skillInstructions.
  ///
  /// In en, this message translates to:
  /// **'Skill Instructions'**
  String get skillInstructions;

  /// No description provided for @cloudAgentEngineTitle.
  ///
  /// In en, this message translates to:
  /// **'Coding engine'**
  String get cloudAgentEngineTitle;

  /// No description provided for @cloudAgentLeavesPhone.
  ///
  /// In en, this message translates to:
  /// **'Leaves this phone'**
  String get cloudAgentLeavesPhone;

  /// No description provided for @cloudAgentLocalTitle.
  ///
  /// In en, this message translates to:
  /// **'Local (On-device)'**
  String get cloudAgentLocalTitle;

  /// No description provided for @cloudAgentBridgeUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Update the bridge to v1.1.0+'**
  String get cloudAgentBridgeUpdateTitle;

  /// No description provided for @cloudAgentEgressFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Best-effort egress filter'**
  String get cloudAgentEgressFilterTitle;

  /// No description provided for @cloudAgentConsentConfirm.
  ///
  /// In en, this message translates to:
  /// **'I understand'**
  String get cloudAgentConsentConfirm;

  /// No description provided for @cloudAgentKeepLocal.
  ///
  /// In en, this message translates to:
  /// **'Keep local only'**
  String get cloudAgentKeepLocal;

  /// No description provided for @chatGptContinueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue with ChatGPT'**
  String get chatGptContinueButton;

  /// No description provided for @chatGptUsingPlanBadge.
  ///
  /// In en, this message translates to:
  /// **'Using ChatGPT plan'**
  String get chatGptUsingPlanBadge;

  /// No description provided for @chatGptManageUsage.
  ///
  /// In en, this message translates to:
  /// **'Manage usage'**
  String get chatGptManageUsage;

  /// No description provided for @chatGptSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get chatGptSignOut;

  /// No description provided for @backgroundTasksAgentCommands.
  ///
  /// In en, this message translates to:
  /// **'Agent commands'**
  String get backgroundTasksAgentCommands;

  /// No description provided for @backgroundTasksStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get backgroundTasksStop;

  /// No description provided for @backgroundTasksStopTurn.
  ///
  /// In en, this message translates to:
  /// **'Stop turn'**
  String get backgroundTasksStopTurn;

  /// No description provided for @backgroundTasksStopTurnTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop agent turn?'**
  String get backgroundTasksStopTurnTitle;

  /// No description provided for @backgroundTasksStopTurnBody.
  ///
  /// In en, this message translates to:
  /// **'This stops the current turn for {agent}, not only this command.'**
  String backgroundTasksStopTurnBody(String agent);

  /// No description provided for @backgroundTasksManagedByClaude.
  ///
  /// In en, this message translates to:
  /// **'Background (managed by Claude)'**
  String get backgroundTasksManagedByClaude;

  /// No description provided for @backgroundTasksInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Interrupted'**
  String get backgroundTasksInterrupted;

  /// No description provided for @backgroundTasksUnknown.
  ///
  /// In en, this message translates to:
  /// **'Status unknown'**
  String get backgroundTasksUnknown;

  /// No description provided for @backgroundTasksOpenInChat.
  ///
  /// In en, this message translates to:
  /// **'Open in chat'**
  String get backgroundTasksOpenInChat;

  /// No description provided for @backgroundTasksOutputTruncated.
  ///
  /// In en, this message translates to:
  /// **'Showing the last 512 KiB of output.'**
  String get backgroundTasksOutputTruncated;

  /// No description provided for @bridgeStartButton.
  ///
  /// In en, this message translates to:
  /// **'Start bridge'**
  String get bridgeStartButton;

  /// No description provided for @bridgeStartCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied `blorple start`'**
  String get bridgeStartCopied;

  /// No description provided for @bridgeUpdateRunCommand.
  ///
  /// In en, this message translates to:
  /// **'Update bridge: run `blorple update`'**
  String get bridgeUpdateRunCommand;

  /// No description provided for @bridgeUpdateUseSetup.
  ///
  /// In en, this message translates to:
  /// **'Update bridge: run the setup command (bridges before 1.3.0 do not have `blorple update`)'**
  String get bridgeUpdateUseSetup;

  /// No description provided for @bridgeUpdateCopyButton.
  ///
  /// In en, this message translates to:
  /// **'Copy update'**
  String get bridgeUpdateCopyButton;

  /// No description provided for @bridgeUpdateCopied.
  ///
  /// In en, this message translates to:
  /// **'Update command copied'**
  String get bridgeUpdateCopied;

  /// No description provided for @bridgeCommandsDocTitle.
  ///
  /// In en, this message translates to:
  /// **'Bridge commands (blorple)'**
  String get bridgeCommandsDocTitle;

  /// No description provided for @liteModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Lite mode'**
  String get liteModeTitle;

  /// No description provided for @liteSuggestionTitle.
  ///
  /// In en, this message translates to:
  /// **'Try Lite mode'**
  String get liteSuggestionTitle;

  /// No description provided for @liteSuggestionTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get liteSuggestionTurnOn;

  /// No description provided for @liteSuggestionDismiss.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get liteSuggestionDismiss;

  /// No description provided for @liteOfferSmallestModel.
  ///
  /// In en, this message translates to:
  /// **'No local model installed. Get {model}?'**
  String liteOfferSmallestModel(String model);

  /// No description provided for @liteOfferDownloadAction.
  ///
  /// In en, this message translates to:
  /// **'Get'**
  String get liteOfferDownloadAction;

  /// No description provided for @handoffSnapshotTitle.
  ///
  /// In en, this message translates to:
  /// **'Snapshot'**
  String get handoffSnapshotTitle;

  /// No description provided for @handoffGoal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get handoffGoal;

  /// No description provided for @handoffConstraints.
  ///
  /// In en, this message translates to:
  /// **'Constraints'**
  String get handoffConstraints;

  /// No description provided for @handoffDecisions.
  ///
  /// In en, this message translates to:
  /// **'Decisions'**
  String get handoffDecisions;

  /// No description provided for @handoffProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get handoffProgress;

  /// No description provided for @handoffOpenQuestions.
  ///
  /// In en, this message translates to:
  /// **'Open questions'**
  String get handoffOpenQuestions;

  /// No description provided for @handoffSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get handoffSave;

  /// No description provided for @loadToolsWhenNeededTitle.
  ///
  /// In en, this message translates to:
  /// **'Load tools when needed'**
  String get loadToolsWhenNeededTitle;

  /// No description provided for @mcpToolPinnedBadge.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get mcpToolPinnedBadge;

  /// No description provided for @contextToolTokensSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved {tokens} tool tokens'**
  String contextToolTokensSaved(String tokens);

  /// No description provided for @projectsTitle.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get projectsTitle;

  /// No description provided for @projectNew.
  ///
  /// In en, this message translates to:
  /// **'New project'**
  String get projectNew;

  /// No description provided for @projectEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit project'**
  String get projectEdit;

  /// No description provided for @projectDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete project'**
  String get projectDelete;

  /// No description provided for @projectDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete project?'**
  String get projectDeleteTitle;

  /// No description provided for @projectDeleteChats.
  ///
  /// In en, this message translates to:
  /// **'Delete chats'**
  String get projectDeleteChats;

  /// No description provided for @projectDeleteFiles.
  ///
  /// In en, this message translates to:
  /// **'Delete files'**
  String get projectDeleteFiles;

  /// No description provided for @projectTabChats.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get projectTabChats;

  /// No description provided for @projectTabFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get projectTabFiles;

  /// No description provided for @projectTabMemory.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get projectTabMemory;

  /// No description provided for @projectNewChat.
  ///
  /// In en, this message translates to:
  /// **'New chat in project'**
  String get projectNewChat;

  /// No description provided for @projectMoveChat.
  ///
  /// In en, this message translates to:
  /// **'Move to project'**
  String get projectMoveChat;

  /// No description provided for @projectNoneOption.
  ///
  /// In en, this message translates to:
  /// **'No project'**
  String get projectNoneOption;

  /// No description provided for @projectNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Project name'**
  String get projectNameLabel;

  /// No description provided for @projectPersonaLabel.
  ///
  /// In en, this message translates to:
  /// **'Persona'**
  String get projectPersonaLabel;

  /// No description provided for @projectModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Default model'**
  String get projectModelLabel;

  /// No description provided for @projectNoDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get projectNoDefault;

  /// No description provided for @projectRerollAvatar.
  ///
  /// In en, this message translates to:
  /// **'Reroll avatar'**
  String get projectRerollAvatar;

  /// No description provided for @projectAddFile.
  ///
  /// In en, this message translates to:
  /// **'Add file'**
  String get projectAddFile;

  /// No description provided for @projectAssignExistingFile.
  ///
  /// In en, this message translates to:
  /// **'Link file'**
  String get projectAssignExistingFile;

  /// No description provided for @projectRemoveFromProject.
  ///
  /// In en, this message translates to:
  /// **'Remove from project'**
  String get projectRemoveFromProject;

  /// No description provided for @projectNoChats.
  ///
  /// In en, this message translates to:
  /// **'No chats yet'**
  String get projectNoChats;

  /// No description provided for @projectNoFiles.
  ///
  /// In en, this message translates to:
  /// **'No files yet'**
  String get projectNoFiles;

  /// No description provided for @projectMemoryHint.
  ///
  /// In en, this message translates to:
  /// **'Project memory…'**
  String get projectMemoryHint;

  /// No description provided for @projectSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get projectSave;

  /// No description provided for @projectCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get projectCreate;

  /// No description provided for @automationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Automations'**
  String get automationsTitle;

  /// No description provided for @automationNew.
  ///
  /// In en, this message translates to:
  /// **'New automation'**
  String get automationNew;

  /// No description provided for @automationEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit automation'**
  String get automationEdit;

  /// No description provided for @automationDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete automation'**
  String get automationDelete;

  /// No description provided for @automationDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete automation?'**
  String get automationDeleteTitle;

  /// No description provided for @automationEmpty.
  ///
  /// In en, this message translates to:
  /// **'No automations yet'**
  String get automationEmpty;

  /// No description provided for @automationNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get automationNameLabel;

  /// No description provided for @automationSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get automationSourceLabel;

  /// No description provided for @automationSourceUrl.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get automationSourceUrl;

  /// No description provided for @automationSourceRss.
  ///
  /// In en, this message translates to:
  /// **'Feed'**
  String get automationSourceRss;

  /// No description provided for @automationSourceProjectFiles.
  ///
  /// In en, this message translates to:
  /// **'Project files'**
  String get automationSourceProjectFiles;

  /// No description provided for @automationSourceNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get automationSourceNotes;

  /// No description provided for @automationUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get automationUrlLabel;

  /// No description provided for @automationAllNotes.
  ///
  /// In en, this message translates to:
  /// **'All notes'**
  String get automationAllNotes;

  /// No description provided for @automationNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get automationNoteLabel;

  /// No description provided for @automationPromptLabel.
  ///
  /// In en, this message translates to:
  /// **'Instruction'**
  String get automationPromptLabel;

  /// No description provided for @automationScheduleLabel.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get automationScheduleLabel;

  /// No description provided for @automationScheduleHourly.
  ///
  /// In en, this message translates to:
  /// **'1h'**
  String get automationScheduleHourly;

  /// No description provided for @automationScheduleSixHours.
  ///
  /// In en, this message translates to:
  /// **'6h'**
  String get automationScheduleSixHours;

  /// No description provided for @automationScheduleDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get automationScheduleDaily;

  /// No description provided for @automationWifiOnly.
  ///
  /// In en, this message translates to:
  /// **'Only on Wi-Fi'**
  String get automationWifiOnly;

  /// No description provided for @automationAutoRun.
  ///
  /// In en, this message translates to:
  /// **'Run when open'**
  String get automationAutoRun;

  /// No description provided for @automationCheckNow.
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get automationCheckNow;

  /// No description provided for @automationRunNow.
  ///
  /// In en, this message translates to:
  /// **'Run now'**
  String get automationRunNow;

  /// No description provided for @automationOpenChat.
  ///
  /// In en, this message translates to:
  /// **'Open chat'**
  String get automationOpenChat;

  /// No description provided for @automationHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get automationHistory;

  /// No description provided for @automationNoHistory.
  ///
  /// In en, this message translates to:
  /// **'No checks yet'**
  String get automationNoHistory;

  /// No description provided for @automationStatusQueued.
  ///
  /// In en, this message translates to:
  /// **'{count} queued'**
  String automationStatusQueued(int count);

  /// No description provided for @automationStatusUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Unchanged'**
  String get automationStatusUnchanged;

  /// No description provided for @automationStatusBlocked.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get automationStatusBlocked;

  /// No description provided for @automationStatusError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get automationStatusError;

  /// No description provided for @automationStatusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get automationStatusDone;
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
