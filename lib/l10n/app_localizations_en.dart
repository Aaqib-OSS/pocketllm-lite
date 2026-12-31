// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Blorple';

  @override
  String get enableTools => 'Native Agentic Tools';

  @override
  String get enableRag => 'Knowledge Base (RAG)';

  @override
  String get temperature => 'Temperature';

  @override
  String get topP => 'Top P';

  @override
  String get systemPrompt => 'System Prompt';

  @override
  String get cancel => 'Cancel';

  @override
  String get deleteMessage => 'Delete Message';

  @override
  String get clearChat => 'Clear Conversation';

  @override
  String get settings => 'Settings';

  @override
  String get benchmarks => 'Benchmarks';

  @override
  String get history => 'History';

  @override
  String get chat => 'Chat';

  @override
  String get language => 'Language';

  @override
  String get languageSystemDefault => 'Device language';

  @override
  String get languageUnreviewed => 'Translation not yet reviewed';

  @override
  String get languageCoverageNote =>
      'Only part of the app is translated so far. Anything without a translation is shown in English.';

  @override
  String get modelSetupTitle => 'Get your first model';

  @override
  String get chatInputAttachImageTitle => 'Attach Image';

  @override
  String get chatInputCamera => 'Camera';

  @override
  String get chatInputGallery => 'Gallery';

  @override
  String get chatInputFileTooLarge => 'File too large. Limit to 200KB.';

  @override
  String chatInputMessageTooLong(int maxLength) {
    return 'Message too long. Please limit to $maxLength characters.';
  }

  @override
  String get chatInputNoImageCapability =>
      'The selected model has no verified image-input capability.';

  @override
  String get chatInputOllamaNotConnectedTitle => 'Ollama Not Connected';

  @override
  String get chatInputOllamaNotConnectedBody =>
      'Please ensure Ollama is running and connected. Check your setup and try again.';

  @override
  String get chatInputSetupGuide => 'Setup Guide';

  @override
  String get chatInputCannotEnhance =>
      'Cannot enhance prompt: Ollama not connected';

  @override
  String get chatInputSelectEnhancer =>
      'Select a Prompt Enhancer model in Settings first.';

  @override
  String get chatInputPromptEnhanced => 'Prompt enhanced!';

  @override
  String get chatInputEnhancementFailed =>
      'Enhancement failed—check the selected model and runtime.';

  @override
  String get chatInputTavilyKeyTitle => 'Tavily API Key Required';

  @override
  String get chatInputTavilyKeyBody =>
      'Web Search requires a Tavily API Key. Please go to Settings to configure it.';

  @override
  String get chatInputWebSearchUnavailableTitle => 'No web search available';

  @override
  String get chatInputWebSearchUnavailableBody =>
      'Every web search provider is switched off. Open Settings › Connectors to turn on a free provider or add a key.';

  @override
  String get chatInputAddImage => 'Add image';

  @override
  String get chatInputChooseImageSource => 'Choose a camera or gallery image';

  @override
  String get chatInputNoVisionSupport =>
      'Unavailable: selected model has no verified vision support';

  @override
  String get chatInputAttachTextFile => 'Attach text file';

  @override
  String get chatInputUsePromptTemplate => 'Use prompt template';

  @override
  String get chatInputEnhancePrompt => 'Enhance prompt';

  @override
  String get chatInputSelectEnhancerHint =>
      'Select an enhancer model in Settings first';

  @override
  String get chatInputEditingMessage => 'Editing message';

  @override
  String chatInputAttachedFile(String name) {
    return 'Attached file $name';
  }

  @override
  String get chatInputHintEnhancing => 'Enhancing your prompt...';

  @override
  String get chatInputHintMessage => 'Message Blorple...';

  @override
  String get chatInputSelectPersona => 'Select Persona';

  @override
  String chatInputActivePersona(String name) {
    return 'Active Persona: $name';
  }

  @override
  String get chatInputMoreActions => 'More message actions';

  @override
  String get chatInputAddImageTitle => 'Add Image';

  @override
  String get chatInputImageNotVerified =>
      'Image input is not verified for this model';

  @override
  String get chatInputAttachFile => 'Attach File';

  @override
  String get chatInputTemplates => 'Templates';

  @override
  String get chatInputListening => 'Listening...';

  @override
  String get chatInputVoiceInput => 'Voice Input';

  @override
  String get chatInputWebSearchEnabled => 'Web Search Enabled';

  @override
  String get chatInputWebSearchDisabled => 'Web Search Disabled';

  @override
  String get chatInputStopGenerating => 'Stop generating';

  @override
  String get chatInputSendShortcut => 'Send (Ctrl/⌘ + Enter)';

  @override
  String get chatInputAiLimitationsLabel => 'About AI limitations';

  @override
  String get chatInputAiLimitationsTitle => 'AI limitations';

  @override
  String get chatInputAiLimitationsBody =>
      'Blorple can run compatible models on your device or use endpoints you configure. Models can make mistakes or invent facts. Check anything important.';

  @override
  String get chatInputGotIt => 'Got it';

  @override
  String get chatInputAiDisclaimer =>
      'AI can make mistakes. Check important info.';

  @override
  String get chatInputSelectAiPersona => 'Select AI Persona';

  @override
  String get chatInputManage => 'Manage';

  @override
  String get chatMenuMoreOptions => 'More options';

  @override
  String get chatMenuVoice => 'Voice conversation';

  @override
  String get chatMenuMedia => 'Media in this chat';

  @override
  String get chatMenuAppSettings => 'App settings';

  @override
  String get chatMenuUnload => 'Unload model from memory';

  @override
  String get chatBodyScrollToBottom => 'Scroll to bottom';

  @override
  String get chatBodyNoModelReady => 'No model ready';

  @override
  String get chatBodyDisconnectedBody =>
      'Download an on-device model, or connect an Ollama or OpenAI-compatible server.';

  @override
  String get chatBodyGetModel => 'Get a model';

  @override
  String get chatBodyConnectServer => 'Connect a server';

  @override
  String get chatBodySetupGuide => 'Setup guide';

  @override
  String get chatBodyRemoteModel => 'Remote model';

  @override
  String chatBodyGreetingNamed(String name) {
    return 'Hi $name, what\'s on your mind?';
  }

  @override
  String get chatBodyGreeting => 'Hi, what\'s on your mind?';

  @override
  String get chatBodyOnThisPhone => 'On this phone';

  @override
  String get chatBodyYourServer => 'Your server';

  @override
  String get chatBodyLoadingModel => '*Loading model, please wait...*';

  @override
  String get historySearchHint => 'Search chats...';

  @override
  String historySelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Selected',
      one: '$count Selected',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Chat History';

  @override
  String get historyCancelSelection => 'Cancel selection';

  @override
  String get historyTagSelected => 'Tag selected chats';

  @override
  String get historyArchiveSelected => 'Archive selected chats';

  @override
  String get historyExportSelected => 'Export selected chats';

  @override
  String get historyDeleteSelected => 'Delete selected chats';

  @override
  String get historySearchChats => 'Search chats';

  @override
  String get historyFilterChats => 'Filter chats';

  @override
  String get historyArchivedChats => 'Archived Chats';

  @override
  String get historyManageChats => 'Manage Chats';

  @override
  String get historyDeselectAll => 'Deselect All';

  @override
  String get historySelectAll => 'Select All';

  @override
  String historyModelFilter(String model) {
    return 'Model: $model';
  }

  @override
  String historyTagFilter(String tag) {
    return 'Tag: $tag';
  }

  @override
  String historyAfterFilter(String date) {
    return 'After: $date';
  }

  @override
  String get historyNoResultsTitle => 'No results found';

  @override
  String get historyNoResultsSubtitle => 'Try adjusting your search or filters';

  @override
  String get historyNoChatTitle => 'No chat history';

  @override
  String get historyNoChatSubtitle => 'Start a new conversation to begin';

  @override
  String get historyStartNewChat => 'Start New Chat';

  @override
  String get historyNoActiveTitle => 'No active chats';

  @override
  String get historyNoActiveSubtitle => 'All your chats are archived';

  @override
  String get historyViewArchived => 'View Archived';

  @override
  String get historyPinned => 'Pinned';

  @override
  String get historyRecent => 'Recent';

  @override
  String get historyNewChat => 'New Chat';

  @override
  String get historyFilterTitle => 'Filter Chats';

  @override
  String get historyDateRange => 'Date Range';

  @override
  String get historyAnytime => 'Anytime';

  @override
  String get historyLast7Days => 'Last 7 Days';

  @override
  String get historyLast30Days => 'Last 30 Days';

  @override
  String get historyModelLabel => 'Model';

  @override
  String get historyAllModels => 'All Models';

  @override
  String get historyTagLabel => 'Tag';

  @override
  String get historyAllTags => 'All Tags';

  @override
  String get historyApply => 'Apply';

  @override
  String get historyChatOptions => 'Chat Options';

  @override
  String get historyUnpinChat => 'Unpin Chat';

  @override
  String get historyPinChat => 'Pin Chat';

  @override
  String get historyChatUnpinned => 'Chat unpinned';

  @override
  String get historyChatPinned => 'Chat pinned';

  @override
  String get historyArchiveChat => 'Archive Chat';

  @override
  String get historyChatArchived => 'Chat archived';

  @override
  String get historyManageTags => 'Manage Tags';

  @override
  String get historyRenameChat => 'Rename Chat';

  @override
  String get historyDeleteChat => 'Delete Chat';

  @override
  String get historyChatTitleLabel => 'Chat Title';

  @override
  String get historySave => 'Save';

  @override
  String get historyDeleteChatTitle => 'Delete Chat?';

  @override
  String get historyDeleteChatBody => 'This chat will be permanently deleted.';

  @override
  String get historyDelete => 'Delete';

  @override
  String get historyChatDeleted => 'Chat deleted!';

  @override
  String get historyDeleteSelectedTitle => 'Delete Selected?';

  @override
  String historyDeleteSelectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count chats? This cannot be undone.',
      one: 'Delete $count chat? This cannot be undone.',
    );
    return '$_temp0';
  }

  @override
  String get historyDeleteAll => 'Delete All';

  @override
  String get historyChatsDeleted => 'Chats deleted successfully!';

  @override
  String get historySelectedChatsArchived => 'Selected chats archived';

  @override
  String get historyTagSelectedTitle => 'Tag Selected Chats';

  @override
  String get historyTagNameLabel => 'Tag name';

  @override
  String get historySuggestions => 'Suggestions';

  @override
  String get historyRemoveTag => 'Remove Tag';

  @override
  String get historyAddTag => 'Add Tag';

  @override
  String historyTagAdded(String tag) {
    return 'Tag \"$tag\" added to chats';
  }

  @override
  String historyTagRemoved(String tag) {
    return 'Tag \"$tag\" removed from chats';
  }

  @override
  String get historyOpenChat => 'Open chat';

  @override
  String get onboardingWelcomeTitle => 'Welcome to Blorple';

  @override
  String get onboardingWelcomeBody =>
      'A local-first assistant with clear network controls.\n\nRun models on this phone, or connect an Ollama or OpenAI-compatible server you choose. Optional online features stay under your control.';

  @override
  String get onboardingSetupTitle => 'Setup & Chat';

  @override
  String get onboardingSetupBody =>
      'Choose a verified on-device model, or connect to an Ollama server on a trusted computer. Android/Termux builds are experimental and not officially supported by Ollama.\n\nCustomize your experience with different models, system prompts, and themes.';

  @override
  String get onboardingPrivacyTitle => 'Privacy & Connection Controls';

  @override
  String get onboardingPrivacyBody =>
      'Configure network permissions according to your privacy standards. All settings can be adjusted later.';

  @override
  String get onboardingAutoUpdateTitle =>
      'Check GitHub for updates automatically?';

  @override
  String get onboardingAutoUpdateBody =>
      'Connects to api.github.com for new releases. (Default: Off)';

  @override
  String get onboardingOnlineModelsTitle =>
      'Allow optional online model browsing?';

  @override
  String get onboardingOnlineModelsBody =>
      'Enables searching Hugging Face for downloadable GGUF models.';

  @override
  String get onboardingStrictOfflineTitle => 'Enable Strict Offline Mode';

  @override
  String get onboardingStrictOfflineBody =>
      'Blocks all non-loopback network calls at application level.';

  @override
  String get onboardingGetStarted => 'Get Started';

  @override
  String get onboardingNext => 'Next';

  @override
  String get setupTitle => 'Get your first model';

  @override
  String get setupIntro =>
      'A model is the AI itself. Run one on this phone, or connect a server you control. You can change this any time.';

  @override
  String get setupNoFitMessage =>
      'No catalog model fits the memory and storage measured on this device. You can still use your own server or import a GGUF file.';

  @override
  String setupCatalogError(String error) {
    return 'The model catalog could not be loaded: $error';
  }

  @override
  String setupDownloadTitle(String name) {
    return 'Download $name?';
  }

  @override
  String setupDownloadBody(int sizeMb, String license) {
    return '$sizeMb MB from Hugging Face, checked against its published size and SHA-256, then stored privately on this phone. Use Wi-Fi if you are on a metered connection.\n\nLicense: $license.';
  }

  @override
  String get setupLicenseNotSupplied => 'not supplied by catalog metadata';

  @override
  String get setupDiscoveryOffTitle => 'Model discovery is off';

  @override
  String get setupDiscoveryOffBody =>
      'Strict Offline Mode or the online model browsing switch is on, so the catalog will not be contacted. Go back one step to change that, or import a GGUF file or use your own server below.';

  @override
  String get setupFindTitle => 'Find a model for this phone';

  @override
  String get setupFindBody =>
      'Blorple checks your free memory and storage, then lists models that should fit. Choosing one downloads it from Hugging Face; no personal data is sent.';

  @override
  String get setupFindModels => 'Find models';

  @override
  String get setupCheckingDevice => 'Checking your device and catalog…';

  @override
  String get setupCouldNotLoad => 'Could not load models';

  @override
  String get setupUnknownError => 'Unknown error.';

  @override
  String get setupTryAgain => 'Try again';

  @override
  String get setupHeadsUp => 'Heads up';

  @override
  String setupDownloading(String name) {
    return 'Downloading $name';
  }

  @override
  String get setupModelGeneric => 'model';

  @override
  String get setupProgressStarting => 'Starting…';

  @override
  String setupProgress(
      String phase, String percent, String downloaded, String total) {
    return '$phase · $percent% · $downloaded of $total MB';
  }

  @override
  String get setupCancelDownload => 'Cancel download';

  @override
  String setupInstalled(String name) {
    return '$name is ready';
  }

  @override
  String get setupModelFallbackTitle => 'Model';

  @override
  String get setupInstalledBody =>
      'It is installed and set as your default. Tap Get Started to open chat. The first reply loads the model and can take a moment.';

  @override
  String get setupUnknown => 'unknown';

  @override
  String setupSizeMb(String sizeMb) {
    return '$sizeMb MB';
  }

  @override
  String setupSizeGb(String sizeGb) {
    return '$sizeGb GB';
  }

  @override
  String setupModelSubtitle(String size, String license, String badge) {
    return '$size · $license · $badge, not yet load-tested on this device';
  }

  @override
  String setupDownloadModelTooltip(String name) {
    return 'Download $name';
  }

  @override
  String get setupOtherWays => 'Other ways to start';

  @override
  String get setupOwnServerTitle => 'Use my own Ollama or compatible server';

  @override
  String get setupOwnServerSubtitle => 'Set the address in Privacy and network';

  @override
  String get setupImportGguf => 'Import a GGUF file I already have';

  @override
  String get setupDecideLater => 'Decide later';

  @override
  String get setupDecideLaterSubtitle =>
      'Chat will guide you when you need a model';

  @override
  String setupDownloadFailed(String error) {
    return 'The download did not finish: $error. Nothing was installed; you can retry or pick another model.';
  }

  @override
  String get setupDownload => 'Download';

  @override
  String setupDeviceSummary(
      String totalRam, String freeRam, String freeStorage) {
    return 'This device: $totalRam RAM ($freeRam free), $freeStorage storage free.';
  }

  @override
  String get setupPhaseDownloading => 'Downloading';

  @override
  String get skillDetailsTitle => 'Skill Details';

  @override
  String get skillNotFound => 'Skill not found';

  @override
  String get skillDescription => 'Description';

  @override
  String get skillSource => 'Source';

  @override
  String get skillActive => 'Active & Running';

  @override
  String get skillDisabled => 'Disabled / Paused';

  @override
  String get skillInstructions => 'Skill Instructions';

  @override
  String get cloudAgentEngineTitle => 'Coding engine';

  @override
  String get cloudAgentLeavesPhone => 'Leaves this phone';

  @override
  String get cloudAgentLocalTitle => 'Local (On-device)';

  @override
  String get cloudAgentBridgeUpdateTitle => 'Update the bridge to v1.1.0+';

  @override
  String get cloudAgentEgressFilterTitle => 'Best-effort egress filter';

  @override
  String get cloudAgentConsentConfirm => 'I understand';

  @override
  String get cloudAgentKeepLocal => 'Keep local only';

  @override
  String get chatGptContinueButton => 'Continue with ChatGPT';

  @override
  String get chatGptUsingPlanBadge => 'Using ChatGPT plan';

  @override
  String get chatGptManageUsage => 'Manage usage';

  @override
  String get chatGptSignOut => 'Sign out';

  @override
  String get backgroundTasksAgentCommands => 'Agent commands';

  @override
  String get backgroundTasksStop => 'Stop';

  @override
  String get backgroundTasksStopTurn => 'Stop turn';

  @override
  String get backgroundTasksStopTurnTitle => 'Stop agent turn?';

  @override
  String backgroundTasksStopTurnBody(String agent) {
    return 'This stops the current turn for $agent, not only this command.';
  }

  @override
  String get backgroundTasksManagedByClaude => 'Background (managed by Claude)';

  @override
  String get backgroundTasksInterrupted => 'Interrupted';

  @override
  String get backgroundTasksUnknown => 'Status unknown';

  @override
  String get backgroundTasksOpenInChat => 'Open in chat';

  @override
  String get backgroundTasksOutputTruncated =>
      'Showing the last 512 KiB of output.';

  @override
  String get bridgeStartButton => 'Start bridge';

  @override
  String get bridgeStartCopied => 'Copied `blorple start`';

  @override
  String get bridgeUpdateRunCommand => 'Update bridge: run `blorple update`';

  @override
  String get bridgeUpdateUseSetup =>
      'Update bridge: run the setup command once more (`blorple update` does not work on this version)';

  @override
  String get bridgeUpdateCopyButton => 'Copy update';

  @override
  String get bridgeUpdateCopied => 'Update command copied';

  @override
  String get bridgeCommandsDocTitle => 'Bridge commands (blorple)';

  @override
  String get liteModeTitle => 'Lite mode';

  @override
  String get liteSuggestionTitle => 'Try Lite mode';

  @override
  String get liteSuggestionTurnOn => 'Turn on';

  @override
  String get liteSuggestionDismiss => 'Not now';

  @override
  String liteOfferSmallestModel(String model) {
    return 'No local model installed. Get $model?';
  }

  @override
  String get liteOfferDownloadAction => 'Get';

  @override
  String get handoffSnapshotTitle => 'Snapshot';

  @override
  String get handoffGoal => 'Goal';

  @override
  String get handoffConstraints => 'Constraints';

  @override
  String get handoffDecisions => 'Decisions';

  @override
  String get handoffProgress => 'Progress';

  @override
  String get handoffOpenQuestions => 'Open questions';

  @override
  String get handoffSave => 'Save';

  @override
  String get loadToolsWhenNeededTitle => 'Load tools when needed';

  @override
  String get mcpToolPinnedBadge => 'Pinned';

  @override
  String contextToolTokensSaved(String tokens) {
    return 'Saved $tokens tool tokens';
  }

  @override
  String get projectsTitle => 'Projects';

  @override
  String get projectNew => 'New project';

  @override
  String get projectEdit => 'Edit project';

  @override
  String get projectDelete => 'Delete project';

  @override
  String get projectDeleteTitle => 'Delete project?';

  @override
  String get projectDeleteChats => 'Delete chats';

  @override
  String get projectDeleteFiles => 'Delete files';

  @override
  String get projectTabChats => 'Chats';

  @override
  String get projectTabFiles => 'Files';

  @override
  String get projectTabMemory => 'Memory';

  @override
  String get projectNewChat => 'New chat in project';

  @override
  String get projectMoveChat => 'Move to project';

  @override
  String get projectNoneOption => 'No project';

  @override
  String get projectNameLabel => 'Project name';

  @override
  String get projectPersonaLabel => 'Persona';

  @override
  String get projectModelLabel => 'Default model';

  @override
  String get projectNoDefault => 'Default';

  @override
  String get projectRerollAvatar => 'Reroll avatar';

  @override
  String get projectAddFile => 'Add file';

  @override
  String get projectAssignExistingFile => 'Link file';

  @override
  String get projectRemoveFromProject => 'Remove from project';

  @override
  String get projectNoChats => 'No chats yet';

  @override
  String get projectNoFiles => 'No files yet';

  @override
  String get projectMemoryHint => 'Project memory…';

  @override
  String get projectSave => 'Save';

  @override
  String get projectCreate => 'Create';

  @override
  String get automationsTitle => 'Automations';

  @override
  String get automationNew => 'New automation';

  @override
  String get automationEdit => 'Edit automation';

  @override
  String get automationDelete => 'Delete automation';

  @override
  String get automationDeleteTitle => 'Delete automation?';

  @override
  String get automationEmpty => 'No automations yet';

  @override
  String get automationNameLabel => 'Name';

  @override
  String get automationSourceLabel => 'Source';

  @override
  String get automationSourceUrl => 'URL';

  @override
  String get automationSourceRss => 'Feed';

  @override
  String get automationSourceProjectFiles => 'Project files';

  @override
  String get automationSourceNotes => 'Notes';

  @override
  String get automationUrlLabel => 'URL';

  @override
  String get automationAllNotes => 'All notes';

  @override
  String get automationNoteLabel => 'Note';

  @override
  String get automationPromptLabel => 'Instruction';

  @override
  String get automationScheduleLabel => 'Schedule';

  @override
  String get automationScheduleHourly => '1h';

  @override
  String get automationScheduleSixHours => '6h';

  @override
  String get automationScheduleDaily => 'Daily';

  @override
  String get automationWifiOnly => 'Only on Wi-Fi';

  @override
  String get automationAutoRun => 'Run when open';

  @override
  String get automationCheckNow => 'Check now';

  @override
  String get automationRunNow => 'Run now';

  @override
  String get automationOpenChat => 'Open chat';

  @override
  String get automationHistory => 'History';

  @override
  String get automationNoHistory => 'No checks yet';

  @override
  String automationStatusQueued(int count) {
    return '$count queued';
  }

  @override
  String get automationStatusUnchanged => 'Unchanged';

  @override
  String get automationStatusBlocked => 'Offline';

  @override
  String get automationStatusError => 'Error';

  @override
  String get automationStatusDone => 'Done';

  @override
  String get errorLogTitle => 'Error Log';

  @override
  String get errorLogExport => 'Export log';

  @override
  String get errorLogClearTooltip => 'Clear log';

  @override
  String get errorLogClearTitle => 'Clear Error Log?';

  @override
  String get errorLogClearDescription =>
      'This removes all saved diagnostic entries.';

  @override
  String get errorLogClear => 'Clear';

  @override
  String get errorLogCleared => 'Error log cleared';

  @override
  String get errorLogSeverity => 'Severity';

  @override
  String get errorLogCategory => 'Category';

  @override
  String get errorLogAllSeverities => 'All Severities';

  @override
  String get errorLogAllCategories => 'All Categories';

  @override
  String get errorLogEmpty => 'No errors logged';

  @override
  String get errorLogEmptyHint =>
      'Diagnostics will appear here if something needs attention.';

  @override
  String get errorLogAll => 'All';

  @override
  String get errorLogTime => 'Time';

  @override
  String get errorLogDetails => 'Details';

  @override
  String get errorLogSuggestedFix => 'Suggested Fix';

  @override
  String get errorLogStackTrace => 'Stack Trace';

  @override
  String get errorLogClose => 'Close';

  @override
  String get errorLogInfo => 'Info';

  @override
  String get errorLogWarning => 'Warning';

  @override
  String get errorLogError => 'Error';

  @override
  String get errorLogCritical => 'Critical';

  @override
  String get errorLogConnection => 'Connection';

  @override
  String get errorLogModelLoading => 'Model loading';

  @override
  String get errorLogInference => 'Inference';

  @override
  String get errorLogStorage => 'Storage';

  @override
  String get errorLogNetwork => 'Network';

  @override
  String get errorLogPermission => 'Permission';

  @override
  String get reportBugTitle => 'Report a bug';

  @override
  String get reportBugPrompt => 'What happened?';

  @override
  String get reportBugOpenGithub => 'Open GitHub issue';

  @override
  String get reportBugShareLog => 'Share with error log';

  @override
  String get cloudTitle => 'Supabase backup';

  @override
  String get cloudQuestion => 'Do you have a Supabase project?';

  @override
  String get cloudYesConnect => 'Yes, connect it';

  @override
  String get cloudCreateProject => 'Create a free project';

  @override
  String get cloudAutomatic => 'Automatic';

  @override
  String get cloudByHand => 'By hand';

  @override
  String get cloudProjectUrl => 'Project URL';

  @override
  String get cloudPublishableKey => 'Publishable key';

  @override
  String get cloudCopySql => 'Copy the SQL';

  @override
  String get cloudSqlCopied => 'SQL copied';

  @override
  String get cloudOpenSqlEditor => 'Open the SQL editor';

  @override
  String get cloudAccessToken => 'Access token';

  @override
  String get cloudTokenNote => 'Used once for setup. Never saved.';

  @override
  String get cloudCreateToken => 'Create a token';

  @override
  String get cloudSkipConfirmation => 'Skip email confirmation';

  @override
  String get cloudConnect => 'Connect';

  @override
  String get cloudLogIn => 'Log in';

  @override
  String get cloudSignUp => 'Sign up';

  @override
  String get cloudEmail => 'Email';

  @override
  String get cloudPassword => 'Password';

  @override
  String get cloudOtherProject => 'Use another project';

  @override
  String get cloudChecking => 'Checking for changes';

  @override
  String cloudRestoring(String what) {
    return 'Restoring: $what';
  }

  @override
  String cloudBackingUp(String what) {
    return 'Backing up: $what';
  }

  @override
  String get cloudStopped => 'Stopped';

  @override
  String get cloudStoppedNotice => 'Your Supabase backup has stopped.';

  @override
  String get cloudStoppedOpen => 'Open';

  @override
  String get cloudNotYet => 'Not backed up yet';

  @override
  String cloudBackedUp(String when) {
    return 'Backed up $when';
  }

  @override
  String get cloudBringBack => 'Bring them back';

  @override
  String get cloudDeleteToo => 'Delete them from the backup too';

  @override
  String cloudFilesTooLarge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files are too large to back up',
      one: '1 file is too large to back up',
    );
    return '$_temp0';
  }

  @override
  String get cloudContinue => 'Continue';

  @override
  String get cloudBackUpNow => 'Back up now';

  @override
  String get cloudAutomaticBackup => 'Automatic backup';

  @override
  String get cloudUnlockKeys => 'Unlock saved API keys';

  @override
  String get cloudViewData => 'View your data in Supabase';

  @override
  String get cloudSignOut => 'Sign out';

  @override
  String get cloudSignOutMessage =>
      'Your chats stay on this phone. This Supabase project stays saved, so you only need your password to log in again.';

  @override
  String get cloudDisconnect => 'Disconnect project';

  @override
  String get cloudDisconnectMessage =>
      'This phone forgets the project. Your backup and everything on this phone stay.';

  @override
  String get cloudCancel => 'Cancel';

  @override
  String get cloudDelete => 'Delete';

  @override
  String cloudMassDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count items from the backup?',
      one: 'Delete 1 item from the backup?',
    );
    return '$_temp0';
  }

  @override
  String get cloudMassDeleteMessage =>
      'They are already gone from this phone. After this they cannot be brought back.';

  @override
  String get cloudOtherAccountTitle => 'Different account';

  @override
  String get cloudOtherAccountMessage =>
      'This phone was backed up to another account. Continue to add everything on this phone to the account you just used.';

  @override
  String get cloudUnlock => 'Unlock';

  @override
  String get cloudOldPassword => 'Earlier password';

  @override
  String get cloudReplaceKeys => 'Start with new keys';

  @override
  String get cloudReplaceKeysMessage =>
      'API keys saved in the backup with the earlier password are deleted. Keys on this phone are saved again.';

  @override
  String get cloudStepChats => 'Chats';

  @override
  String get cloudStepCode => 'Code sessions';

  @override
  String get cloudStepDocuments => 'Documents';

  @override
  String get cloudStepFiles => 'Files';

  @override
  String get cloudStepSettings => 'Settings';

  @override
  String get cloudStepOther => 'Everything else';

  @override
  String get cloudErrorUrl => 'That is not a Supabase project address.';

  @override
  String get cloudErrorKey =>
      'That key does not belong to this project. Use the publishable key.';

  @override
  String get cloudErrorSecretKey =>
      'That is a secret key. It gives full access to your project, so Blorple does not accept it. Use the publishable key.';

  @override
  String get cloudErrorUnreachable =>
      'Your Supabase project did not answer. Check your connection.';

  @override
  String get cloudErrorBlocked =>
      'Strict Offline Mode is blocking this. Turn it off in Privacy & Network Centre.';

  @override
  String get cloudErrorPaused =>
      'Your Supabase project is paused. Open it in the Supabase dashboard to start it again.';

  @override
  String get cloudErrorSetup =>
      'The Blorple tables are missing. Run the SQL in your project, then try again.';

  @override
  String get cloudErrorUpdate =>
      'This backup was made by a newer version. Update Blorple.';

  @override
  String get cloudErrorToken =>
      'Supabase refused that access token. It needs access to this project’s database, auth settings and API keys.';

  @override
  String get cloudErrorPassword => 'Wrong email or password.';

  @override
  String get cloudErrorEmailTaken =>
      'This email already has an account. Log in instead.';

  @override
  String get cloudErrorEmail => 'Check the email address.';

  @override
  String get cloudErrorConfirm =>
      'Confirm your email first, then log in. To skip this, turn off “Confirm email” in your project’s auth settings.';

  @override
  String get cloudErrorWeak => 'Choose a longer password.';

  @override
  String get cloudErrorSignups =>
      'Sign-ups are turned off in your project’s auth settings.';

  @override
  String get cloudErrorSession => 'Please log in again.';

  @override
  String get cloudErrorFull => 'Your Supabase project is out of space.';

  @override
  String get cloudErrorRate =>
      'Supabase is busy. Blorple will try again shortly.';

  @override
  String get cloudErrorVault =>
      'These keys were locked with an earlier password.';

  @override
  String get cloudErrorMassDelete =>
      'Many items are gone from this phone. Nothing was deleted from the backup yet.';

  @override
  String get cloudErrorServer =>
      'Something went wrong in your Supabase project. The details are in the Error Log and in Supabase.';

  @override
  String get showPassword => 'Show';

  @override
  String get hidePassword => 'Hide';

  @override
  String get connectorsSheetTitle => 'Connectors';

  @override
  String get connectorsAdd => 'Add';

  @override
  String get connectorsOffline => 'Strict Offline is on.';

  @override
  String get connectorOther => 'Another MCP server';

  @override
  String get connectorSignIn => 'Sign in';

  @override
  String get connectorSignOut => 'Sign out';

  @override
  String get connectorConnect => 'Connect';

  @override
  String get connectorDismiss => 'Dismiss';

  @override
  String get connectorGetToken => 'Get a token';

  @override
  String get connectorReads => 'Read without asking';

  @override
  String connectorNeedsSignIn(String name) {
    return '$name needs you to sign in';
  }

  @override
  String connectorNotConnected(String name) {
    return '$name is not connected';
  }

  @override
  String connectorToolCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tools',
      one: '1 tool',
    );
    return '$_temp0';
  }

  @override
  String get connectorsConnectService => 'Connect a service';

  @override
  String get connectorFolders => 'Phone folders';

  @override
  String get connectorFolderAdd => 'Phone folder';

  @override
  String get connectorFolderRemove => 'Remove folder';

  @override
  String get connectorFolderMissing => 'Not found';

  @override
  String get mcpProgramTitle => 'Program on your device';

  @override
  String get mcpProgramCommand => 'Command or JSON config';

  @override
  String get mcpProgramName => 'Name';

  @override
  String get mcpProgramVariables => 'Variables';

  @override
  String get mcpProgramDevice => 'Device';

  @override
  String get mcpProgramReview => 'Review';

  @override
  String get mcpProgramRemove => 'Remove';

  @override
  String get mcpProgramBack => 'Back';

  @override
  String get mcpProgramRun => 'Approve and run';

  @override
  String get mcpProgramStarting => 'Starting…';

  @override
  String get mcpProgramDone => 'Done';

  @override
  String get mcpProgramPair => 'Connect a device';

  @override
  String get mcpProgramNeedsDevice =>
      'This needs Termux or a computer connected in Code.';

  @override
  String mcpProgramRunTitle(String device) {
    return 'Run this on $device?';
  }

  @override
  String mcpProgramWarning(String device) {
    return 'It can read files and go online as your user on $device. Run only programs you trust.';
  }

  @override
  String get usageTitle => 'Usage';

  @override
  String get usageRefresh => 'Refresh usage';

  @override
  String get usageLimitsTab => 'Limits';

  @override
  String get usageModelsTab => 'By model';

  @override
  String get usageNoDevice => 'No device connected';

  @override
  String get usageConnectDevice => 'Connect device';

  @override
  String get usageNoAgents => 'No coding agents on this device';

  @override
  String get usageNoTokens => 'No tokens used in this period';

  @override
  String get usageToday => 'Today';

  @override
  String usageDays(int count) {
    return '$count days';
  }

  @override
  String usageHours(int count) {
    return '$count hours';
  }

  @override
  String get usageDaily => 'Daily';

  @override
  String get usageWeekly => 'Weekly';

  @override
  String get usageMonthly => 'Monthly';

  @override
  String get usageLimit => 'Limit';

  @override
  String usageLeft(int percent) {
    return '$percent% left';
  }

  @override
  String usageResetsIn(String time) {
    return 'Resets in $time';
  }

  @override
  String get usageHasReset => 'Has reset. Refresh to check.';

  @override
  String usageChecked(String time) {
    return 'Checked $time';
  }

  @override
  String get usageJustNow => 'just now';

  @override
  String usageAgo(String time) {
    return '$time ago';
  }

  @override
  String usageSpanDaysHours(int days, int hours) {
    return '${days}d ${hours}h';
  }

  @override
  String usageSpanDays(int days) {
    return '${days}d';
  }

  @override
  String usageSpanHoursMinutes(int hours, int minutes) {
    return '${hours}h ${minutes}m';
  }

  @override
  String usageSpanHours(int hours) {
    return '${hours}h';
  }

  @override
  String usageSpanMinutes(int minutes) {
    return '${minutes}m';
  }

  @override
  String usageTokens(String count) {
    return '$count tokens';
  }

  @override
  String usageInput(String count) {
    return '$count in';
  }

  @override
  String usageOutput(String count) {
    return '$count out';
  }

  @override
  String usageCached(String count) {
    return '$count cached';
  }

  @override
  String get usageNoPlan => 'No plan limits on this sign-in';

  @override
  String get usageNotReported => 'Does not report limits';

  @override
  String get usageSignIn => 'Sign in to this agent to see its limits';

  @override
  String usageNoModelCounts(String name) {
    return '$name does not report tokens by model';
  }

  @override
  String get usageStrictOffline =>
      'Strict Offline Mode is on, so limits are not checked';

  @override
  String usageUnreachable(String name) {
    return 'Could not reach $name';
  }

  @override
  String get usageUpdateBridge => 'Update the bridge to see usage';

  @override
  String get serverAllowedDevices => 'Allowed devices';

  @override
  String get connectDeviceTitle => 'Connect a device';

  @override
  String get connectDeviceScanHint =>
      'Scan to chat from another device’s browser';

  @override
  String get connectDeviceNotEncrypted =>
      'Traffic on your network isn’t encrypted';

  @override
  String get connectDeviceQrLabel => 'QR code with the address and key';

  @override
  String get connectDeviceAddress => 'Address';

  @override
  String get connectDeviceKey => 'API key';

  @override
  String get connectDeviceVariables => 'Variables';

  @override
  String get connectDeviceCopySettings => 'Copy settings';

  @override
  String get connectDeviceCopied => 'Copied';

  @override
  String get connectDeviceRecent => 'Recent devices';

  @override
  String get connectDeviceBlocked => 'Blocked';

  @override
  String get connectDeviceNoNetwork => 'Connect to Wi-Fi first';

  @override
  String get replySettingsTitle => 'Reply settings';

  @override
  String get replySettingsAdvanced => 'Advanced';

  @override
  String get replySettingsReset => 'Reset';

  @override
  String get replySettingsMinP => 'Min-P';

  @override
  String get replySettingsTopK => 'Top-K';

  @override
  String get replySettingsRepeatPenalty => 'Repeat penalty';

  @override
  String get replySettingsPresencePenalty => 'Presence penalty';

  @override
  String get replySettingsFrequencyPenalty => 'Frequency penalty';

  @override
  String get replySettingsSeed => 'Seed';

  @override
  String get replySettingsMaxTokens => 'Max tokens';

  @override
  String get replySettingsApply => 'Apply';

  @override
  String get chatTemplateLabel => 'Chat template';

  @override
  String get chatTemplateFromFile => 'From the file';

  @override
  String get chatTemplateChatMl => 'ChatML';

  @override
  String get chatTemplateLlama3 => 'Llama 3';

  @override
  String get chatTemplateMistral => 'Mistral';

  @override
  String get chatTemplateGemma => 'Gemma';

  @override
  String get chatTemplatePhi => 'Phi';

  @override
  String get chatTemplateAlpaca => 'Alpaca';

  @override
  String get chatTemplatePlain => 'Plain completion';

  @override
  String get chatTemplateOverrideWarning => 'Wrong template, worse replies.';

  @override
  String get lorebooksTitle => 'Lorebooks';

  @override
  String get lorebooksEmpty => 'No lorebooks yet';

  @override
  String get lorebooksCreate => 'Create lorebook';

  @override
  String get lorebooksImport => 'Import lorebook';

  @override
  String get lorebooksEdit => 'Edit lorebook';

  @override
  String get lorebooksDelete => 'Delete lorebook';

  @override
  String get lorebooksDeleteTitle => 'Delete lorebook?';

  @override
  String lorebooksDeleteMessage(String name) {
    return 'Delete \"$name\" and all of its entries?';
  }

  @override
  String get lorebooksNameLabel => 'Name';

  @override
  String get lorebooksScanDepth => 'Scan depth';

  @override
  String get lorebooksBudgetPercent => 'Token budget';

  @override
  String get lorebooksRecursive => 'Recursive scan';

  @override
  String lorebooksEntryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
    );
    return '$_temp0';
  }

  @override
  String get lorebooksEntriesEmpty => 'No entries yet';

  @override
  String get lorebooksAddEntry => 'Add entry';

  @override
  String get lorebooksEditEntry => 'Edit entry';

  @override
  String get lorebooksDeleteEntryTitle => 'Delete entry?';

  @override
  String get lorebooksDeleteEntryMessage => 'Remove this lorebook entry?';

  @override
  String get lorebooksEntryKeys => 'Keys';

  @override
  String get lorebooksEntryContent => 'Text';

  @override
  String get lorebooksEntryConstant => 'Always on';

  @override
  String get lorebooksEntryOrder => 'Order';

  @override
  String get lorebooksEntryTitle => 'Title';

  @override
  String get lorebooksEntrySecondaryKeys => 'Secondary keys';

  @override
  String get lorebooksEntrySelectiveLogic => 'Secondary logic';

  @override
  String get lorebooksEntryCaseSensitive => 'Case sensitive';

  @override
  String get lorebooksEntryMatchWholeWords => 'Match whole words';

  @override
  String get lorebooksLogicAndAny => 'AND ANY';

  @override
  String get lorebooksLogicAndAll => 'AND ALL';

  @override
  String get lorebooksLogicNotAny => 'NOT ANY';

  @override
  String get lorebooksLogicNotAll => 'NOT ALL';

  @override
  String lorebooksImported(String name) {
    return 'Imported \"$name\"';
  }

  @override
  String get lorebooksLinkedSection => 'Linked lorebooks';

  @override
  String get lorebooksManage => 'Manage lorebooks';

  @override
  String get lorebooksSave => 'Save';

  @override
  String get lorebooksDeleteAction => 'Delete';

  @override
  String get ragSearchOptionsTitle => 'Search options';

  @override
  String get ragSearchSourcesLabel => 'Search sources';

  @override
  String get ragSourceDocuments => 'Documents';

  @override
  String get ragSourceMemories => 'Memories';

  @override
  String get ragSourceBoth => 'Both';

  @override
  String get ragQueryRewriteTitle => 'Query rewriting';

  @override
  String get ragHydeTitle => 'Sample answer (HyDE)';

  @override
  String get ragListwiseRerankTitle => 'Reranking';

  @override
  String get ragReindexDocuments => 'Re-index documents';

  @override
  String get ragReindexDocument => 'Re-index';

  @override
  String ragReindexDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Re-indexed $count documents',
      one: 'Re-indexed 1 document',
      zero: 'All documents up to date',
    );
    return '$_temp0';
  }

  @override
  String get ragNeedsReview => 'Needs review';

  @override
  String get ragOcrConfidenceSection => 'OCR page confidence';

  @override
  String ragOcrPageConfidence(int page, int percent) {
    return 'Page $page: $percent%';
  }

  @override
  String get ragOcrConfidenceUnavailable =>
      'Per-page OCR confidence was not reported.';

  @override
  String ragPagesWithoutTextCount(int count) {
    return '$count without text';
  }

  @override
  String get personaGreeting => 'Greeting';

  @override
  String get characterCardTooLarge => 'This card is larger than 8 MB.';

  @override
  String get characterCardNotInPicture =>
      'This picture has no character in it. Use the original PNG, not a screenshot or a compressed copy.';

  @override
  String get characterCardNotACard => 'This file is not a character card.';

  @override
  String get characterCardNoName => 'This card has no character name.';

  @override
  String ragPagesWithoutText(String pages) {
    return 'Pages without text: $pages';
  }

  @override
  String get ragIndexingCancelled => 'Document indexing cancelled.';

  @override
  String get ragFileAdded =>
      'File added. The open chat is in a project. To use the file there, tap “Link file” in the project.';

  @override
  String get ragFileAddedToProject =>
      'File added. New chats in this project use it.';

  @override
  String get ragFileAddedToChat => 'File added. The open chat uses it.';

  @override
  String get ragCancelIndexing => 'Cancel';

  @override
  String get ragEditMemoryTitle => 'Edit Memory Entry';

  @override
  String get ragSaveChanges => 'Save';

  @override
  String get replyVersionPrevious => 'Previous version';

  @override
  String get replyVersionNext => 'Next version';

  @override
  String replyVersionCounter(int current, int total) {
    return 'Version $current of $total';
  }

  @override
  String get replyRegenerate => 'Regenerate';

  @override
  String get replyDeleteVersion => 'Delete this version';

  @override
  String get replyMoreActions => 'More reply actions';

  @override
  String get temporaryChat => 'Temporary chat';

  @override
  String get temporaryChatBadge => 'Temporary';

  @override
  String get temporaryChatTurnOff => 'Exit temporary chat';

  @override
  String get temporaryChatEmptyHint => 'Not saved to history or memory.';

  @override
  String get temporaryChatKeep => 'Keep chat';

  @override
  String get temporaryChatLeaveTitle => 'Leave temporary chat?';

  @override
  String get temporaryChatLeaveBody =>
      'This chat is not saved. Keep it in your history or delete it?';

  @override
  String get temporaryChatDelete => 'Delete';

  @override
  String get modelFitFilterChip => 'Fits your phone';

  @override
  String get modelFitSortOption => 'Fits your phone';

  @override
  String get modelFitBadgeFits => 'Fits (est.)';

  @override
  String get modelFitBadgeTight => 'Tight (est.)';

  @override
  String get modelFitBadgeTooLarge => 'Too large (est.)';

  @override
  String get modelFitBadgeUnknown => 'Unknown';

  @override
  String get modelFitEstimateNote =>
      'Estimate based on file size and phone RAM.';

  @override
  String get storageTitle => 'Storage';

  @override
  String get storageFreeSpace => 'Free space';

  @override
  String get storageFreeSpaceUnknown => 'Unknown';

  @override
  String get storageModelsUsed => 'Models';

  @override
  String get storageLeftoversSection => 'Leftover partial downloads';

  @override
  String get storageInstalledSection => 'Installed models';

  @override
  String get storageNoModels => 'No models stored';

  @override
  String get storageQuantUnknown => 'Unknown quant';

  @override
  String get storageVerified => 'Verified';

  @override
  String get storageHashAvailable => 'Not checked';

  @override
  String get storageNoHashKnown => 'No hash known';

  @override
  String get storageChecksumMismatch => 'Checksum mismatch';

  @override
  String get storageVerifyFile => 'Verify file';

  @override
  String get storageVerifying => 'Verifying…';

  @override
  String get storageVerifyPassed => 'SHA-256 verified';

  @override
  String get storageVerifyFailed =>
      'SHA-256 mismatch — file may be incomplete or corrupted';

  @override
  String get storageVerifyNoHash =>
      'No trusted SHA-256 hash is known for this file';

  @override
  String storageVerifyError(String error) {
    return 'Verification failed: $error';
  }

  @override
  String storageDeleteModelTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String storageDeleteModelBody(String size) {
    return 'Removes $size from device storage.';
  }

  @override
  String get storageDeleteLeftoverTitle => 'Delete partial file?';

  @override
  String storageDeleteLeftoverBody(String name, String size) {
    return 'Removes leftover file $name ($size).';
  }

  @override
  String get storageDeleteAllLeftovers => 'Clean up all';

  @override
  String get storageDeleteAllLeftoversTitle => 'Delete all leftover partials?';

  @override
  String storageDeleteAllLeftoversBody(int count, String size) {
    return 'Removes $count leftover partial files ($size).';
  }

  @override
  String get storageDeleteAction => 'Delete';

  @override
  String storageDeletedMessage(String name) {
    return '$name deleted';
  }

  @override
  String get abiUnsupportedTitle => 'On-device models unavailable';

  @override
  String abiUnsupportedBody(String abi) {
    return 'This phone ($abi) has no on-device model runtime. Use a remote provider such as Ollama or an OpenAI-compatible server instead.';
  }

  @override
  String get abiOpenProvidersAction => 'Open Providers';

  @override
  String get ollamaTreatAsVisionTitle => 'Treat as vision model';

  @override
  String get ollamaVisionSetByYou => 'Set by you';

  @override
  String get ollamaVisionSetByYouNotice =>
      'Vision enabled by you (not verified by Ollama).';

  @override
  String get ollamaVisionBadge => 'Vision · Set by you';

  @override
  String get ragIndexAgain => 'Index again';

  @override
  String ragDocumentsNeedReindex(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents need indexing again',
      one: '1 document needs indexing again',
    );
    return '$_temp0';
  }

  @override
  String get ragEmbedderMissingNotice =>
      'Embedding model is not installed. Searching by keywords until it is downloaded.';

  @override
  String ragEmbedderBrokenNotice(String error) {
    return 'Embedding model could not run ($error). Searching by keywords instead.';
  }

  @override
  String get ragConnectionsTitle => 'Connections';

  @override
  String ragConnectionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count connections',
      one: '1 connection',
    );
    return '$_temp0';
  }

  @override
  String ragConnectionsFull(int count) {
    return '$count connections (limit reached)';
  }

  @override
  String get ragConnectionsWaiting => 'Starts after the next reply';

  @override
  String get ragConnectionsNeedModel => 'Needs a chat model on this device';

  @override
  String get voiceTitle => 'Voice';

  @override
  String get voiceReadRepliesAloud => 'Read replies aloud';

  @override
  String get voicePickerLabel => 'Voice';

  @override
  String get voiceAutomatic => 'Automatic';

  @override
  String get voiceNeedsInternet => 'Needs internet';

  @override
  String get voiceNeuralGroup => 'Neural voices';

  @override
  String get voiceSpeedLabel => 'Speed';

  @override
  String get voiceListen => 'Listen';

  @override
  String get voiceStop => 'Stop';

  @override
  String get voiceReadAloudTooltip => 'Read aloud';

  @override
  String get voiceStopReadingTooltip => 'Stop reading';

  @override
  String get voiceSampleSentence => 'This is how Blorple reads replies aloud.';

  @override
  String get providerInputPriceLabel => 'Input price per 1M tokens (USD)';

  @override
  String get providerOutputPriceLabel => 'Output price per 1M tokens (USD)';

  @override
  String get providerPriceInvalidError => 'Enter a valid non-negative price.';

  @override
  String get usageRemoteProviders => 'Remote providers';

  @override
  String get usageMonthLabel => 'Month';

  @override
  String usageTokensInOut(String input, String output) {
    return '$input in · $output out';
  }

  @override
  String usageAboutCost(String amount) {
    return 'about $amount';
  }

  @override
  String usageRepliesWithoutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count replies without a count',
      one: '1 reply without a count',
    );
    return '$_temp0';
  }

  @override
  String get usageClearAction => 'Clear';

  @override
  String get usageClearTitle => 'Clear remote usage?';

  @override
  String get usageClearBody =>
      'Removes recorded remote provider token counts and costs from this phone.';

  @override
  String get audioWorkspace => 'Audio Workspace';

  @override
  String get audioSource => 'Recording';

  @override
  String get audioRecord => 'Record';

  @override
  String get audioUpload => 'Choose a file';

  @override
  String get audioResume => 'Resume';

  @override
  String get audioPause => 'Pause';

  @override
  String get audioPlay => 'Play';

  @override
  String get audioStopSave => 'Stop and save';

  @override
  String get audioDiscard => 'Cancel and delete';

  @override
  String get audioRename => 'Rename';

  @override
  String get audioReplace => 'Choose another';

  @override
  String get transcribe => 'Transcribe';

  @override
  String get transcriptLanguage => 'Spoken language';

  @override
  String get transcriptLanguageAuto => 'Detect automatically';

  @override
  String get transcriptModel => 'Speech model';

  @override
  String get transcriptModelSetup => 'Download a speech model';

  @override
  String transcriptModelWhy(String model) {
    return '$model turns speech into text on this phone. The recording is never uploaded.';
  }

  @override
  String get transcripts => 'Transcripts';

  @override
  String get transcriptGone => 'This transcript was deleted.';

  @override
  String get transcriptReading => 'Reading the recording';

  @override
  String transcriptProgress(String done, String total) {
    return '$done of $total';
  }

  @override
  String transcriptStoppedAt(String time) {
    return 'Stopped at $time';
  }

  @override
  String get transcriptContinue => 'Continue';

  @override
  String get transcriptBusy => 'Another recording is being transcribed.';

  @override
  String get transcriptProblemMissing =>
      'The recording is no longer on this phone. The text stays.';

  @override
  String get transcriptProblemNoSound => 'This file has no sound.';

  @override
  String get transcriptProblemUnsupported =>
      'This phone cannot read this kind of audio file.';

  @override
  String get transcriptProblemTooLong =>
      'Recordings can be up to 4 hours long.';

  @override
  String get transcriptProblemBroken => 'This audio file is damaged.';

  @override
  String get transcriptProblemNoSpeech =>
      'No speech was found in this recording.';

  @override
  String get transcriptProblemNoModel =>
      'The speech model is not on this phone.';

  @override
  String get transcriptProblemReplyRunning =>
      'Wait for the reply in the chat to end, then continue.';

  @override
  String get transcriptProblemLowMemory =>
      'There is not enough free memory for this speech model. Close other apps or choose a smaller one.';

  @override
  String get transcriptProblemEngine =>
      'The speech model failed. What was read so far is kept.';

  @override
  String get transcriptNotUnderstood => 'Not understood';

  @override
  String get transcriptSpeakerChange => 'Speaker change (guess)';

  @override
  String get transcriptGuessSpeakers => 'Guess speaker changes';

  @override
  String get transcriptHideSpeakers => 'Hide speaker changes';

  @override
  String get transcriptSearch => 'Search in the text';

  @override
  String get transcriptEdit => 'Edit text';

  @override
  String get transcriptEditDone => 'Stop editing';

  @override
  String get transcriptMore => 'More';

  @override
  String get transcriptCopy => 'Copy';

  @override
  String get transcriptCopied => 'Copied';

  @override
  String get transcriptShare => 'Share';

  @override
  String get transcriptSaveFile => 'Save as a file';

  @override
  String get transcriptFormatText => 'Text';

  @override
  String get transcriptFormatSubtitles => 'Subtitles (SRT)';

  @override
  String get transcriptAgain => 'Transcribe again';

  @override
  String get transcriptAgainMessage =>
      'The text is written again and your edits are lost.';

  @override
  String get transcriptDelete => 'Delete';

  @override
  String get transcriptDeleteMessage =>
      'The text and the recording are deleted from this phone.';

  @override
  String get transcriptDeleteKnowledge =>
      'Delete it from the knowledge base too?';

  @override
  String get transcriptKeep => 'Keep';

  @override
  String get transcriptNotes => 'Notes';

  @override
  String get transcriptNotesCreate => 'Create notes';

  @override
  String get transcriptNotesAgain => 'Write the notes again';

  @override
  String get transcriptNotesActions => 'Action items';

  @override
  String transcriptNotesPart(int part, int parts) {
    return 'Writing notes, part $part of $parts';
  }

  @override
  String get transcriptNotesFailed => 'The notes could not be written.';

  @override
  String get transcriptNotesNoModel => 'Choose a chat model first.';

  @override
  String transcriptNotesRemote(String model) {
    return 'Send the text to $model?';
  }

  @override
  String get transcriptNotesRemoteMessage =>
      'This model does not run on this phone. The whole transcript leaves it.';

  @override
  String get transcriptNotesSend => 'Send';

  @override
  String get transcriptKnowledgeAdd => 'Add to knowledge';

  @override
  String get transcriptKnowledgeUpdate => 'Update in knowledge';

  @override
  String get transcriptKnowledgeAdded => 'Added to the knowledge base';

  @override
  String get transcriptBack10 => 'Back 10 seconds';

  @override
  String get transcriptForward10 => 'Forward 10 seconds';

  @override
  String transcriptOpenAt(String time) {
    return 'Open the recording at $time';
  }

  @override
  String get transcriptSave => 'Save';

  @override
  String get computersTitle => 'Computers';

  @override
  String get computersEmpty => 'No computers yet';

  @override
  String get computersEmptyHint =>
      'Run “blorple share-models” on your computer and scan its code';

  @override
  String get computersScan => 'Scan a code';

  @override
  String get computersPaste => 'Paste a link';

  @override
  String get computersFind => 'Find on this network';

  @override
  String get computersStop => 'Stop';

  @override
  String get computersFound => 'On this network';

  @override
  String get computersNoneFound => 'No model server found';

  @override
  String get computersConnected => 'Connected';

  @override
  String get computersUnreachable => 'Not reachable';

  @override
  String get computersPairAgain => 'Pair again';

  @override
  String get computersPair => 'Pair';

  @override
  String get computersPaired => 'Paired';

  @override
  String get computersNoCode => 'No QR code in this photo';

  @override
  String get computersWrongCode => 'This is not a code for a computer';

  @override
  String get computersOtherCode => 'This code belongs to another computer';

  @override
  String get computersLink => 'Link';

  @override
  String computersEncrypted(String fingerprint) {
    return 'Encrypted · $fingerprint';
  }

  @override
  String get computersNotEncrypted =>
      'Not encrypted: others on this network could read your messages';

  @override
  String computersModelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count models',
      one: '1 model',
      zero: 'No models',
    );
    return '$_temp0';
  }

  @override
  String get computersName => 'Name';

  @override
  String get computersFallback => 'If it does not answer';

  @override
  String get computersFallbackNone => 'Show a message';

  @override
  String get computersVision => 'Vision support';

  @override
  String get computersTools => 'Tool support';

  @override
  String get computersRemove => 'Remove';

  @override
  String computersRemoveTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get computersRemoveBody =>
      'This deletes its key from this phone. To use it again, pair it again.';

  @override
  String computersAnsweredHere(String computer, String model) {
    return '$computer was not available. Answered by $model on this phone.';
  }

  @override
  String get computersConnect => 'Connect';

  @override
  String get computersRefused => 'Refused. Get a new code from this computer.';

  @override
  String get computersRetry => 'Try again';

  @override
  String get settingsCopy => 'Copy';

  @override
  String get settingsNone => 'None';

  @override
  String settingsErrorPrefix(String error) {
    return 'Error: $error';
  }

  @override
  String get settingsProvidersTitle => 'Providers';

  @override
  String get settingsProvidersAddTooltip => 'Add provider';

  @override
  String get settingsProvidersRefreshTooltip => 'Refresh providers';

  @override
  String get settingsProvidersInvalidUrl => 'Enter a valid HTTP or HTTPS URL.';

  @override
  String get settingsProvidersRemoteWarningTitle => 'Remote Endpoint Warning';

  @override
  String settingsProvidersRemoteWarningBody(String url) {
    return 'Chat messages and prompts will be sent to $url. Continue only if you trust this server.';
  }

  @override
  String get settingsProvidersTrustAndSave => 'Trust & Save';

  @override
  String settingsProvidersOllamaUpdated(String url) {
    return 'Ollama endpoint updated to $url';
  }

  @override
  String get settingsProvidersAddOpenAiCompatible =>
      'Add OpenAI-compatible provider';

  @override
  String get settingsProvidersEditProvider => 'Edit provider';

  @override
  String get settingsProvidersNameLabel => 'Provider name';

  @override
  String get settingsProvidersBaseUrlLabel => 'Base URL';

  @override
  String get settingsProvidersApiKeyOptional => 'API key (optional)';

  @override
  String get settingsProvidersModelIdLabel => 'Model ID';

  @override
  String get settingsProvidersContextLengthOptional =>
      'Context length (optional)';

  @override
  String get settingsProvidersCustomHeadersOptional =>
      'Custom headers (JSON, optional)';

  @override
  String get settingsProvidersStreaming => 'Streaming';

  @override
  String get settingsProvidersTestAndSave => 'Test and save';

  @override
  String get settingsProvidersRequiredFieldsError =>
      'Name, HTTP(S) Base URL, and Model ID are required.';

  @override
  String get settingsProvidersContextMinError =>
      'Context length must be at least 512.';

  @override
  String get settingsProvidersConfirmTransferTitle =>
      'Confirm remote data transfer';

  @override
  String settingsProvidersConfirmTransferBody(String host) {
    return 'Prompts, attachments, and model parameters may be sent to $host. Continue only if you trust this operator.';
  }

  @override
  String get settingsProvidersTrustAndTest => 'Trust and test';

  @override
  String settingsProvidersModelNotReported(String modelId) {
    return 'The endpoint did not report model $modelId.';
  }

  @override
  String settingsProvidersValidationFailed(String error) {
    return 'Provider validation failed: $error';
  }

  @override
  String get settingsProvidersInvalidPort =>
      'Enter a valid TCP port (0–65535).';

  @override
  String get settingsProvidersExposeApiTitle =>
      'Expose API on the local network?';

  @override
  String get settingsProvidersExposeApiBody =>
      'Other devices on this network may reach Blorple on this port over plain HTTP. Use only on a trusted network and keep your API key private.';

  @override
  String get settingsProvidersExposeWithKey => 'Expose with API key';

  @override
  String settingsProvidersLocalApiStartFailed(String error) {
    return 'Local API server could not start: $error';
  }

  @override
  String settingsProvidersAgentFolderTitle(String agent) {
    return '$agent folder';
  }

  @override
  String get settingsProvidersWorkingFolderLabel => 'Working folder';

  @override
  String settingsProvidersNoModelsReported(String agent) {
    return 'No models reported by $agent yet.';
  }

  @override
  String settingsProvidersConnectedCount(int count) {
    return 'Connected ($count)';
  }

  @override
  String settingsProvidersNotConnectedCount(int count) {
    return 'Not connected ($count)';
  }

  @override
  String get settingsProvidersCodingAgents => 'Coding Agents';

  @override
  String get settingsProvidersLoadingAgents => 'Loading coding agents';

  @override
  String get settingsProvidersOpenAiCompatible => 'OpenAI-compatible';

  @override
  String get settingsProvidersDeleteTooltip => 'Delete provider';

  @override
  String get settingsProvidersConnectBridge => 'Connect Bridge';

  @override
  String get settingsProvidersLocalApiSection => 'OpenAI-compatible Local API';

  @override
  String get settingsProvidersOnDevice => 'On device';

  @override
  String get settingsProvidersNetworkHost => 'Network host';

  @override
  String get settingsProvidersDisconnected => 'Disconnected';

  @override
  String get settingsProvidersModelStore => 'Model Store';

  @override
  String get settingsProvidersRetryConnection => 'Retry connection';

  @override
  String get settingsProvidersNoOllamaModels => 'No Ollama models found.';

  @override
  String get settingsProvidersModelSettingsTooltip => 'Model settings';

  @override
  String get settingsProvidersDeleteModelTooltip => 'Delete model';

  @override
  String get connectedApps => 'Connected apps';

  @override
  String connectedAppRemove(String app) {
    return 'Remove $app';
  }

  @override
  String get settingsProvidersLocalApiServer => 'Local API server';

  @override
  String get settingsProvidersPortLabel => 'Port';

  @override
  String get settingsProvidersLocalhostOnly => 'Localhost only';

  @override
  String get settingsProvidersAllowedOrigins => 'Allowed browser origins';

  @override
  String get settingsProvidersServerApiKey => 'Server API key';

  @override
  String get settingsProvidersApiKeyCopied => 'API key copied';

  @override
  String get settingsProvidersModelAuto => 'Auto';

  @override
  String get settingsProvidersSyncModelsTooltip => 'Sync models from backend';

  @override
  String get settingsProvidersFolderLabel => 'Folder';

  @override
  String get settingsProvidersReasoningEffort => 'Reasoning effort';

  @override
  String get settingsProvidersBridgeOffline => 'Bridge offline';

  @override
  String get settingsProvidersNotInstalled => 'Not installed';

  @override
  String get settingsProvidersSetup => 'Setup';

  @override
  String get settingsProvidersChatGptSignedIn =>
      'Signed in — Using ChatGPT plan';

  @override
  String settingsProvidersChatGptSignInFailed(String error) {
    return 'ChatGPT sign-in failed: $error';
  }

  @override
  String get settingsProvidersChatGptSignedOut => 'Signed out of ChatGPT';

  @override
  String get settingsProvidersSignedIn => 'Signed in';

  @override
  String settingsProvidersReasoningLevels(String levels) {
    return 'Reasoning: $levels';
  }

  @override
  String get settingsPromptsTemplatesTitle => 'Prompts & Templates';

  @override
  String get settingsManageAiPersonas => 'Manage AI Personas';

  @override
  String get settingsManageAgentSkills => 'Manage Agent Skills';

  @override
  String get settingsManageSystemPrompts => 'Manage System Prompts';

  @override
  String get settingsMessageTemplates => 'Message Templates';

  @override
  String get settingsPromptEnhancer => 'Prompt Enhancer';

  @override
  String get settingsEnhancerModel => 'Enhancer Model';

  @override
  String get settingsViewEnhancerPrompt => 'View Enhancer Prompt';

  @override
  String get settingsNoVerifiedModelsAvailable =>
      'No verified local, Ollama, or configured remote models are available.';

  @override
  String get settingsNoneDisabled => 'None (Disabled)';

  @override
  String get settingsEnhancerSystemPromptTitle => 'Enhancer System Prompt';

  @override
  String get settingsEnhancerPromptIntro =>
      'This prompt instructs the AI how to enhance your prompts:';

  @override
  String get settingsEnhancerPromptNote =>
      'This prompt is optimized for best results. Editing is disabled to ensure consistent enhancement quality.';

  @override
  String get settingsKnowledgeBase => 'Knowledge Base';

  @override
  String get settingsWebSearchProviders => 'Web Search Providers';

  @override
  String get settingsChatsDataTitle => 'Chats & Data';

  @override
  String get settingsAutoSaveChats => 'Auto-save chats';

  @override
  String get settingsExportData => 'Export Data';

  @override
  String get settingsImportData => 'Import Data';

  @override
  String get settingsStarredMessages => 'Starred Messages';

  @override
  String get settingsMediaGallery => 'Media Gallery';

  @override
  String get settingsTagManagement => 'Tag Management';

  @override
  String get settingsClearAllHistory => 'Clear All History';

  @override
  String get settingsClearAllHistoryTitle => 'Clear All History?';

  @override
  String get settingsClearAllHistoryBody =>
      'All local chats will be permanently deleted. This cannot be undone.';

  @override
  String get settingsClearPermanently => 'Clear permanently';

  @override
  String get settingsHistoryCleared => 'History cleared';

  @override
  String get settingsTurnOffAutoUpdatesTitle => 'Turn Off Automatic Updates?';

  @override
  String get settingsTurnOffAutoUpdatesBody =>
      'Blorple will stop automatically detecting new GitHub updates. You will need to check for updates manually.';

  @override
  String get settingsTurnOff => 'Turn Off';

  @override
  String get settingsKeepOn => 'Keep On';

  @override
  String settingsUpdateCheckError(String error) {
    return 'Error checking for updates: $error';
  }

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsLatestVersion => 'You are on the latest version.';

  @override
  String get settingsSystemUpdatesTitle => 'System & Updates';

  @override
  String get settingsInferenceBenchmark => 'Inference Benchmark';

  @override
  String get settingsDiagnostics => 'Diagnostics';

  @override
  String get settingsUserDisplayProfile => 'User Display Profile';

  @override
  String get settingsActivityHistoryLog => 'Activity History Log';

  @override
  String get settingsUsageStatistics => 'Usage Statistics';

  @override
  String get settingsDebugErrorLog => 'Debug Error Log';

  @override
  String get settingsUpdatesSection => 'Updates';

  @override
  String get settingsAutoCheckUpdates => 'Auto-check for Updates';

  @override
  String get settingsCheckUpdatesNow => 'Check for Updates Now';

  @override
  String get settingsViewReleasesGithub => 'View Releases on GitHub';

  @override
  String get settingsBenchmarkTitle => 'Performance Benchmark';

  @override
  String get settingsBenchmarkShareTooltip => 'Share Benchmark Result';

  @override
  String get settingsBenchmarkClearHistoryTooltip => 'Clear History';

  @override
  String get settingsBenchmarkClearHistoryTitle => 'Clear Benchmark History?';

  @override
  String get settingsBenchmarkClearHistoryBody =>
      'This will delete all past local performance logs.';

  @override
  String get settingsBenchmarkTargetModel => 'Benchmark Target Model';

  @override
  String get settingsBenchmarkNoModels =>
      'No models downloaded or connected. Go to the Catalog to download a model or start Ollama to perform a benchmark.';

  @override
  String settingsBenchmarkRuntimeNote(String backend) {
    return 'Runtime: $backend. Network behavior follows the configured endpoint and Strict Offline policy.';
  }

  @override
  String settingsBenchmarkLoadModelsError(String error) {
    return 'Error loading models: $error';
  }

  @override
  String get settingsBenchmarkScenario => 'Benchmark Scenario';

  @override
  String get settingsBenchmarkQuickTest => 'Quick Test';

  @override
  String get settingsBenchmarkComplexReasoning => 'Complex Reasoning';

  @override
  String get settingsBenchmarkCustomPrompt => 'Custom Prompt';

  @override
  String get settingsBenchmarkCustomPromptHint => 'Enter custom test prompt...';

  @override
  String get settingsBenchmarkStartTest => 'Start Performance Test';

  @override
  String get settingsBenchmarkCompare => 'Compare CPU and GPU';

  @override
  String get settingsBenchmarkProcessorTest => 'Processors';

  @override
  String settingsBenchmarkProcessorDetail(
      String firstWord, String ready, String memory) {
    return 'First word $firstWord s · ready in $ready s · $memory GB';
  }

  @override
  String settingsBenchmarkRanOn(String processor) {
    return 'Ran on the $processor';
  }

  @override
  String get settingsBenchmarkWrongAnswer => 'Wrong answer';

  @override
  String get settingsBenchmarkDidNotRun => 'Did not run';

  @override
  String get settingsBenchmarkSelectModelFirst =>
      'Please select or download a model first.';

  @override
  String get settingsBenchmarkConnecting => 'Connecting to model...';

  @override
  String get settingsBenchmarkMeasuringTtft =>
      'Running test prompt (measuring TTFT)...';

  @override
  String get settingsBenchmarkGenerating => 'Generating tokens...';

  @override
  String get settingsBenchmarkCompleted => 'Completed!';

  @override
  String get settingsBenchmarkLiveSpeed => 'Live Speed';

  @override
  String settingsBenchmarkApproxTokens(int count) {
    return '~$count tokens';
  }

  @override
  String get settingsBenchmarkApproxLiveTokens => 'Approx. live tokens';

  @override
  String get settingsBenchmarkElapsedTime => 'Elapsed Time';

  @override
  String get settingsBenchmarkLatestResults => 'Latest Results';

  @override
  String get settingsBenchmarkGenerationSpeed => 'Generation Speed';

  @override
  String get settingsBenchmarkTimeToFirstToken => 'Time to 1st Token';

  @override
  String get settingsBenchmarkEstimatedOutput => 'Estimated output size';

  @override
  String get settingsBenchmarkMeasuredOutput => 'Measured output size';

  @override
  String get settingsBenchmarkTotalDuration => 'Total Duration';

  @override
  String get settingsBenchmarkCopyReport => 'Copy compatibility report';

  @override
  String get settingsBenchmarkCopyReportNote =>
      'Copies hardware facts and these speed figures to the clipboard. No prompts or outputs are included and nothing is uploaded; paste it into a GitHub report if you choose.';

  @override
  String get settingsBenchmarkHistory => 'Benchmark History';

  @override
  String get settingsBenchmarkNoPastRuns => 'No past runs';

  @override
  String settingsBenchmarkHistoryModel(String model, String promptType) {
    return 'Model: $model ($promptType)';
  }

  @override
  String settingsBenchmarkHistoryDate(String date) {
    return 'Date: $date';
  }

  @override
  String settingsBenchmarkHistoryBackend(String backend, String device) {
    return 'Backend: $backend · Device: $device';
  }

  @override
  String settingsBenchmarkHistoryThermal(
      String backend, String device, String thermal) {
    return 'Backend: $backend · Device: $device · Thermal: $thermal';
  }

  @override
  String get settingsBenchmarkTokenCountEstimated =>
      'Token count is estimated.';

  @override
  String get settingsBenchmarkReportCopied =>
      'Report copied. Nothing was uploaded; paste it into a GitHub compatibility report if you want to share it.';

  @override
  String settingsBenchmarkReportFailed(String error) {
    return 'Could not build the report: $error';
  }

  @override
  String get settingsSystem => 'System';

  @override
  String get settingsFormatCsv => 'CSV (Excel/Sheets)';

  @override
  String settingsExportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String get settingsTopK => 'Top K';

  @override
  String get settingsTopPHint => 'Controls diversity via nucleus sampling.';

  @override
  String get settingsActivityTitle => 'Activity Audit Trail';

  @override
  String get settingsActivityExportTitle => 'Export Activity Logs';

  @override
  String get settingsActivityFormatJson => 'JSON (Raw Data)';

  @override
  String get settingsActivityExportCsvSubject => 'Activity Logs (CSV)';

  @override
  String get settingsActivityExportJsonSubject => 'Activity Logs (JSON)';

  @override
  String get settingsActivityExportShareText => 'Blorple Activity Logs';

  @override
  String get settingsActivityExportTooltip => 'Export Logs';

  @override
  String get settingsActivityClearTooltip => 'Clear Logs';

  @override
  String get settingsActivitySearchHint => 'Search logs...';

  @override
  String get settingsActivityFilterPrompts => 'Prompts';

  @override
  String get settingsActivityEmpty => 'No activity logs yet';

  @override
  String get settingsActivityNoMatches => 'No matching logs found';

  @override
  String get settingsActivityCopied => 'Log details copied to clipboard';

  @override
  String get settingsActivityYesterday => 'Yesterday';

  @override
  String get settingsActivityClearTitle => 'Clear Audit Trail?';

  @override
  String get settingsActivityClearBody =>
      'This will permanently delete your entire activity history. This action cannot be undone.';

  @override
  String get settingsPromptLabTitle => 'Prompt Lab';

  @override
  String settingsPromptLabTokensEstimated(int count) {
    return '$count estimated output tokens';
  }

  @override
  String settingsPromptLabTokensMeasured(int count) {
    return '$count measured output tokens';
  }

  @override
  String get settingsPromptLabTokensUnavailable =>
      'output token count unavailable';

  @override
  String settingsPromptLabRateEstimated(String rate) {
    return '$rate tokens/sec (estimated token count)';
  }

  @override
  String settingsPromptLabRate(String rate) {
    return '$rate tokens/sec';
  }

  @override
  String get settingsPromptLabSpeedUnavailable => 'token speed unavailable';

  @override
  String settingsPromptLabResultHeader(
      String model,
      int latencyMs,
      String tokens,
      String rate,
      String temperature,
      String topP,
      int topK,
      int maxTokens) {
    return 'Model: $model\nLatency: $latencyMs ms\nMetrics: $tokens · $rate\nParameters applied: temperature $temperature, top_p $topP, top_k $topK, max_tokens $maxTokens';
  }

  @override
  String settingsPromptLabFailed(String error) {
    return 'Experiment failed: $error';
  }

  @override
  String settingsPromptLabLoadError(String error) {
    return 'Could not load models: $error';
  }

  @override
  String get settingsPromptLabNoModel => 'No runnable model';

  @override
  String get settingsPromptLabModelHeader => 'MODEL';

  @override
  String get settingsPromptLabSelectModel => 'Select Model';

  @override
  String get settingsPromptLabSystemPrompt => 'System prompt';

  @override
  String get settingsPromptLabUserPrompt => 'User prompt template';

  @override
  String settingsPromptLabTopicHelper(String placeholder) {
    return 'Use $placeholder to insert the variable below.';
  }

  @override
  String get settingsPromptLabVariableValue => 'Variable value';

  @override
  String get settingsPromptLabTempHint =>
      'Higher values increase creativity and variety.';

  @override
  String get settingsPromptLabTopKHint =>
      'Limits token selection to top K candidates.';

  @override
  String get settingsPromptLabRunning => 'Running…';

  @override
  String get settingsPromptLabRun => 'Run experiment';

  @override
  String get settingsPromptLabOutput => 'Experiment output';

  @override
  String get settingsAppearanceTitle => 'Appearance & Themes';

  @override
  String get settingsAppearanceTheme => 'Theme';

  @override
  String get settingsAppearanceUserBubbleColor => 'User Bubble Color';

  @override
  String get settingsAppearanceTypographyLayout => 'Typography & Layout';

  @override
  String get settingsAppearanceFontSize => 'Font Size';

  @override
  String get settingsAppearanceBubbleRadius => 'Bubble Radius';

  @override
  String get settingsAppearancePadding => 'Padding';

  @override
  String get settingsAppearanceBehavior => 'Behavior';

  @override
  String get settingsAppearanceHapticFeedback => 'Haptic Feedback';

  @override
  String get settingsAppearanceShowAvatars => 'Show Avatars';

  @override
  String get settingsAppearanceAnimatedIcons => 'Animated icons';

  @override
  String get settingsAppearanceAsciiAnimations => 'ASCII animations';

  @override
  String get settingsAppearancePreviewUser =>
      'Hey! How does the new design look?';

  @override
  String get settingsAppearancePreviewAi =>
      'Clean Liquid Glass with instant live preview.';

  @override
  String settingsAppearancePresetSemantic(String name) {
    return '$name preset';
  }

  @override
  String get settingsAppearanceLight => 'Light';

  @override
  String get settingsAppearanceDark => 'Dark';

  @override
  String settingsAppearanceThemeSemantic(String theme) {
    return '$theme theme';
  }

  @override
  String get settingsPresetOceanMist => 'Ocean Mist';

  @override
  String get settingsPresetSageStone => 'Sage & Stone';

  @override
  String get settingsPresetSandstone => 'Sandstone';

  @override
  String get settingsPresetArcticBlue => 'Arctic Blue';

  @override
  String get settingsPresetButtercream => 'Buttercream';

  @override
  String get settingsPresetEucalyptus => 'Eucalyptus';

  @override
  String get settingsPresetTerracotta => 'Terracotta';

  @override
  String get settingsPresetWarmLinen => 'Warm Linen';

  @override
  String get settingsPresetSeafoam => 'Seafoam';

  @override
  String get settingsPresetSoftGraphite => 'Soft Graphite';

  @override
  String get settingsBadgeLan => 'LAN';

  @override
  String get settingsBadgeApp => 'App';

  @override
  String get settingsBadgeInternet => 'Internet';

  @override
  String get settingsConnectorsToolsTab => 'Tools';

  @override
  String get settingsConnectorsAppPermissionsTab => 'App permissions';

  @override
  String get settingsToolsContextDevice => 'Context & Device';

  @override
  String get settingsToolsProductivityKnowledge => 'Productivity & Knowledge';

  @override
  String get settingsToolsLocalFolderVault => 'Local Folder / Knowledge Vault';

  @override
  String get settingsToolsAgentsAutomation => 'Agents & Automation';

  @override
  String get settingsToolsLinksLocalNetwork => 'Links & Local Network';

  @override
  String get settingsToolsLocalApiLan => 'Local API / LAN Endpoints';

  @override
  String get settingsToolsLoopbackBlocked =>
      'Loopback only · blocked by Strict Offline';

  @override
  String get settingsToolsAlwaysOnTelemetry =>
      'Always-On Date, Time & Telemetry';

  @override
  String settingsToolsTelemetryPreview(
      String date, String time, String battery, String thermal) {
    return '$date · $time · $battery% battery · $thermal';
  }

  @override
  String settingsToolsScopedPersonas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get settingsAppPermsBanner =>
      'Blorple detects your phone\'s real default apps. Tap any app to configure read/write capabilities, grant OS permissions, or unlock Android Restricted Settings.';

  @override
  String get settingsAppPermsDefaultApp => 'Default app';

  @override
  String settingsAppPermsNotFound(String appType) {
    return 'No app found for $appType';
  }

  @override
  String get settingsPromptCreated => 'Prompt created';

  @override
  String get settingsPromptUpdated => 'Prompt updated';

  @override
  String get settingsPromptDeleteTitle => 'Delete Prompt?';

  @override
  String settingsPromptDeleteBody(String title) {
    return 'Are you sure you want to delete \"$title\"?';
  }

  @override
  String get settingsPromptNewTitle => 'New System Prompt';

  @override
  String get settingsPromptEditTitle => 'Edit Prompt';

  @override
  String get settingsPromptDeleteTooltip => 'Delete Prompt';

  @override
  String get settingsPromptDetailsHeader => 'Prompt Details';

  @override
  String get settingsPromptTitleHint => 'e.g., Python Expert, Creative Writer';

  @override
  String get settingsPromptTitleRequired => 'Please enter a title';

  @override
  String get settingsPromptInstructionsHeader => 'Instructions';

  @override
  String get settingsPromptInstructionsSubtitle =>
      'Define the persona and rules for the AI model.';

  @override
  String get settingsPromptContentHint => 'You are a helpful assistant who...';

  @override
  String get settingsPromptContentRequired => 'Please enter the prompt content';

  @override
  String get settingsPrivacyTitle => 'Privacy & Network Centre';

  @override
  String get settingsPrivacyStrictOfflineActive => 'Strict Offline Mode Active';

  @override
  String get settingsPrivacyLocalFirstActive => 'Local-First Inference Active';

  @override
  String get settingsPrivacyStrictOffline => 'Strict Offline Mode';

  @override
  String get settingsPrivacyExternalSection =>
      'External Connections & Services';

  @override
  String get settingsPrivacyAutoGithubUpdate => 'Automatic GitHub Update Check';

  @override
  String get settingsPrivacyTurnOffUpdatesBody =>
      'Blorple will stop automatically detecting new GitHub releases. You will need to check for updates manually.';

  @override
  String get settingsPrivacyHfDiscovery => 'Hugging Face Model Discovery';

  @override
  String get settingsPrivacyWebSearch => 'Web Search';

  @override
  String get settingsPrivacyGithubSkills => 'GitHub Skill Installation';

  @override
  String get settingsPrivacyBundledFonts => 'Bundled Local Fonts';

  @override
  String get settingsPrivacyOfflineOnly => 'Offline Only';

  @override
  String get settingsNetworkAuditTitle => 'Network Audit Log';

  @override
  String get settingsShare => 'Share';

  @override
  String get settingsCopiedToClipboard => 'Copied to clipboard';

  @override
  String get settingsDiagnosticsCopied => 'Diagnostics copied';

  @override
  String get settingsDiagnosticsShareSubject => 'Blorple Diagnostics';

  @override
  String get settingsDiagnosticsClearTitle => 'Clear diagnostics?';

  @override
  String get settingsDiagnosticsClearBody =>
      'Remove all saved turn diagnostics from this device.';

  @override
  String get settingsDiagnosticsCleared => 'Diagnostics cleared';

  @override
  String get settingsDiagnosticsEmpty => 'No diagnostics yet';

  @override
  String settingsDiagnosticsTokensInOut(String input, String output) {
    return '$input in / $output out';
  }

  @override
  String settingsDiagnosticsMsgCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count msgs',
      one: '1 msg',
    );
    return '$_temp0';
  }

  @override
  String get settingsDiagnosticsDropped => 'Dropped';

  @override
  String get settingsDiagnosticsCompacted => 'Compacted';

  @override
  String settingsDiagnosticsDroppedCount(int count) {
    return 'Dropped $count';
  }

  @override
  String settingsDiagnosticsCompactedCount(int count) {
    return 'Compacted $count';
  }

  @override
  String settingsDiagnosticsTemplate(String template) {
    return 'Template $template';
  }

  @override
  String settingsDiagnosticsThermal(String thermal) {
    return 'Thermal $thermal';
  }

  @override
  String get settingsNotesDeleteTitle => 'Delete note?';

  @override
  String settingsNotesDeleteBody(String title) {
    return '\"$title\" will be removed from this device.';
  }

  @override
  String get settingsNotesEmpty => 'No notes yet';

  @override
  String get settingsNotesActionsTooltip => 'Note actions';

  @override
  String get settingsNotesCopied => 'Note copied.';

  @override
  String get settingsNotesCopyText => 'Copy text';

  @override
  String get settingsNotesRequiredError =>
      'A note needs both a title and some text.';

  @override
  String get settingsNotesEditTitle => 'Edit note';

  @override
  String get settingsPromptsLibraryTitle => 'System Prompts Library';

  @override
  String get settingsPromptsAddTooltip => 'Add new prompt';

  @override
  String get settingsPromptsEmptyTitle => 'No saved prompts yet';

  @override
  String get settingsPromptsEmptyBody =>
      'Create custom system prompts to\nreuse across your chats.';

  @override
  String get settingsPromptsCreateButton => 'Create Prompt';

  @override
  String get settingsStrictOfflineShort => 'Strict Offline';

  @override
  String get settingsRefresh => 'Refresh';

  @override
  String get settingsDocsTitle => 'Documentation';

  @override
  String get settingsDocsTermuxMarkdown =>
      '# Termux Setup Guide\n\n## What Termux Is\nTermux provides an Android terminal and Linux package environment without requiring root. It is an advanced, separately maintained app; Blorple does not install, update, or control it.\n\n## Install from an Official Source\n\n- Use the [Termux F-Droid listing](https://f-droid.org/packages/com.termux/) or [official GitHub releases](https://github.com/termux/termux-app/releases).\n- Follow the current release notes instead of an APK filename copied from this guide.\n- Install Termux and every Termux plugin from the same source. Their signing keys differ across sources and mixed installations are incompatible.\n- Android 7 or newer is required for current package support.\n\n## Initial Setup\n\nUpdate the package index after installation:\n\n```bash\npkg update\npkg upgrade\n```\n\nOnly request shared-storage access if you need it:\n\n```bash\ntermux-setup-storage\n```\n\nThis grants Termux access to shared device storage; it is not required merely to connect Blorple to a server.\n\n## Useful Commands\n\n- Install a package: `pkg install <package-name>`\n- Search packages: `pkg search <query>`\n- Update installed packages: `pkg upgrade`\n- Check storage: `df -h`\n- Change mirrors if repository access fails: `termux-change-repo`\n\n## Important Boundary\n\nOllama\'s official documentation lists macOS, Windows, and Linux. It does not document Android or Termux as a supported platform. Any Termux build is therefore a community or experimental setup whose commands and compatibility may change. Blorple can connect to a working HTTP endpoint, but it does not certify a Termux Ollama build.\n\n## More Information\n\n- [Official Termux app repository](https://github.com/termux/termux-app)\n- [Termux packages repository](https://github.com/termux/termux-packages)\n';

  @override
  String get settingsDocsOllamaMarkdown =>
      '# Connect to Ollama\n\n## Supported Host Platforms\n\nOllama\'s official quickstart supports macOS, Windows, and Linux. Install it on a trusted computer from the [official Ollama documentation](https://docs.ollama.com/quickstart), start it, and verify the host can list its installed models:\n\n```bash\nollama list\n```\n\nBlorple discovers the models actually returned by your chosen endpoint. It does not hardcode a recommended catalog because model availability, memory needs, formats, and capabilities change.\n\n## Connect Blorple\n\n1. Open **Settings > Providers > Ollama**.\n2. Enter the base URL, normally `http://HOST_IP:11434`.\n3. Use the connection test before starting a chat.\n4. Refresh models and choose one returned by the endpoint.\n\n`localhost` and `127.0.0.1` refer to the Android device itself. Use the computer\'s private LAN address when Ollama runs on another machine.\n\n## Allow LAN Access Carefully\n\nOllama binds to `127.0.0.1:11434` by default. Its official FAQ documents `OLLAMA_HOST` for network exposure. Restrict access with your operating-system firewall and use only a trusted network; the plain HTTP endpoint is not an Internet-safe authentication boundary.\n\nBlorple sends prompts, conversation context, and requested embedding text to the endpoint you configure. These requests appear in the app\'s network audit. **Strict Offline Mode blocks non-loopback Ollama endpoints**, including private LAN hosts.\n\n## Model and Resource Guidance\n\n- Inspect installed models with `ollama list`; add or remove models using current Ollama documentation.\n- Model size alone does not predict whether a model will run well. Context length, quantization, available RAM, backend support, and thermal limits all matter.\n- Begin with a small quantized model that fits the host, then verify output quality and latency on your own hardware.\n- Ollama may offer cloud features. Consult its current privacy and local-only settings if you require a local-only host.\n\n## Troubleshooting\n\n- Confirm Ollama is running on the host.\n- Confirm the phone and host can reach each other on the selected network.\n- Check the host firewall and bind address.\n- Do not use `localhost` for a server running on another device.\n- Temporarily review Strict Offline Mode and the network audit; do not disable it without understanding the connection.\n\n## More Information\n\n- [Ollama quickstart](https://docs.ollama.com/quickstart)\n- [Ollama API reference](https://docs.ollama.com/api/introduction)\n- [Ollama networking FAQ](https://docs.ollama.com/faq)\n';

  @override
  String settingsStatsLoadError(String error) {
    return 'Error loading stats: $error';
  }

  @override
  String get settingsStatsTotalChats => 'Total Chats';

  @override
  String get settingsStatsMessages => 'Messages';

  @override
  String get settingsStatsThisWeek => 'This Week';

  @override
  String get settingsStatsNever => 'Never';

  @override
  String get settingsStatsLastActivity => 'Last Activity';

  @override
  String get settingsStatsLastActiveSession => 'Last Active Session';

  @override
  String get settingsStatsModelPreference => 'Model Preference';

  @override
  String get settingsStatsNoModelUsage => 'No model usage data yet.';

  @override
  String get settingsNetworkAuditEmpty =>
      'No external connections recorded in this session.';

  @override
  String get settingsNetworkAuditPurposePaired => 'Paired computer';

  @override
  String get settingsNetworkAuditPurposeDiscovery => 'Looking for computers';

  @override
  String get settingsStateOn => 'On';

  @override
  String get settingsStateOff => 'Off';

  @override
  String get settingsStateActive => 'Active';

  @override
  String get settingsLoadingEllipsis => 'Loading…';

  @override
  String get settingsChange => 'Change';

  @override
  String get settingsOptionalLower => 'optional';

  @override
  String get settingsMcpServerUrlLabel => 'Server URL';

  @override
  String settingsWebSearchPaused(String reason) {
    return 'Paused · $reason';
  }

  @override
  String get settingsWebSearchCoolingDown => 'cooling down';

  @override
  String get settingsWebSearchKeySaved => 'Key saved';

  @override
  String get settingsWebSearchAddYourKey => 'Add your key';

  @override
  String get settingsWebSearchServerSet => 'Server set';

  @override
  String get settingsWebSearchAddYourServer => 'Add your server';

  @override
  String get settingsWebSearchReadyKeySaved => 'Ready · key saved';

  @override
  String get settingsWebSearchReadyNoKey => 'Ready · no key';

  @override
  String get settingsWebSearchSectionTitle => 'Web Search & Research';

  @override
  String get settingsWebSearchActiveSearch => 'Active search';

  @override
  String settingsWebSearchAutoFirst(String provider) {
    return 'Automatic · $provider first';
  }

  @override
  String get settingsWebSearchNothingSetUp => 'Nothing set up yet';

  @override
  String get settingsWebSearchBehaviour => 'Search behaviour';

  @override
  String get settingsWebSearchGroupFree => 'Free & self-hosted';

  @override
  String get settingsWebSearchGroupAi => 'AI search · your key';

  @override
  String get settingsWebSearchGroupGoogle =>
      'Google results & grounding · your key';

  @override
  String get settingsWebSearchNativeGrounding => 'Model\'s own web search';

  @override
  String get settingsWebSearchGroupEnterprise => 'Enterprise · your key';

  @override
  String get settingsWebSearchGroupReaders => 'Page readers';

  @override
  String get settingsWebSearchGroupMcp => 'MCP servers';

  @override
  String get settingsWebSearchAddMcpServer => 'Add MCP search server';

  @override
  String settingsWebSearchReadError(String error) {
    return 'Could not read web search settings: $error';
  }

  @override
  String settingsWebSearchProviderSaved(String name) {
    return '$name saved';
  }

  @override
  String settingsWebSearchTestReaderOk(int count) {
    return 'Read a test page: $count characters.';
  }

  @override
  String get settingsWebSearchTestNoResults =>
      'Connected, but no results came back.';

  @override
  String settingsWebSearchTestResults(int count, int ms, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results in $ms ms · $title',
      one: '1 result in $ms ms · $title',
    );
    return '$_temp0';
  }

  @override
  String get settingsWebSearchPageReader => 'Page reader';

  @override
  String get settingsWebSearchUseForPages => 'Use to read pages';

  @override
  String get settingsWebSearchUseForSearch => 'Use for web search';

  @override
  String get settingsWebSearchServerAddress => 'Server address';

  @override
  String get settingsWebSearchSearxngHelp =>
      'Empty uses http://localhost:8080. JSON output must be on in the server settings.';

  @override
  String get settingsWebSearchCrawl4aiHelp =>
      'The Crawl4AI Docker server (port 11235 by default).';

  @override
  String settingsWebSearchKeySavedHint(String suffix) {
    return 'Saved ••••$suffix · type to replace';
  }

  @override
  String get settingsWebSearchShowKey => 'Show key';

  @override
  String get settingsWebSearchHideKey => 'Hide key';

  @override
  String settingsWebSearchKeyStorageNote(String host) {
    return 'Stored in this phone\'s secure storage. Sent only to $host.';
  }

  @override
  String get settingsWebSearchSerpZoneLabel => 'SERP zone name';

  @override
  String get settingsWebSearchProjectIdLabel => 'Project ID (optional)';

  @override
  String get settingsWebSearchTesting => 'Testing…';

  @override
  String get settingsWebSearchTest => 'Test';

  @override
  String get settingsWebSearchUseAsActive => 'Use as active search';

  @override
  String get settingsWebSearchAddKeyToUse => 'Add a key to use this search';

  @override
  String get settingsWebSearchGetKey => 'Get a key';

  @override
  String get settingsWebSearchDocs => 'Docs';

  @override
  String get settingsWebSearchRemoveKey => 'Remove key';

  @override
  String get settingsWebSearchOrderFreeOnly => 'Free only';

  @override
  String get settingsWebSearchOrderKeysFirst => 'Keys first';

  @override
  String get settingsWebSearchOrderAutoDesc =>
      'Your active search first, then your keys, your own server, and free fallbacks.';

  @override
  String get settingsWebSearchOrderFreeDesc =>
      'Only your own server and keyless services. Keys are never used.';

  @override
  String get settingsWebSearchOrderKeysDesc =>
      'Every provider with your key before any free service.';

  @override
  String get settingsWebSearchReadPages => 'Read result pages';

  @override
  String get settingsWebSearchOnePage => '1 page';

  @override
  String get settingsWebSearchFreeFallbacks => 'Free fallbacks';

  @override
  String get settingsWebSearchBudgetPerTurn => 'Search budget per turn';

  @override
  String get settingsWebSearchOneCall => '1 call';

  @override
  String get settingsWebSearchAllowlistLabel =>
      'Page reader domain allowlist (optional)';

  @override
  String get settingsWebSearchAllowlistHint =>
      'wikipedia.org, docs.flutter.dev (empty = any)';

  @override
  String get settingsWebSearchRegionLabel => 'Region (optional)';

  @override
  String get settingsWebSearchTryIt => 'Try it';

  @override
  String get settingsWebSearchTestQueryLabel => 'Test search';

  @override
  String get settingsWebSearchSearching => 'Searching…';

  @override
  String get settingsWebSearchRunTest => 'Run test search';

  @override
  String get settingsWebSearchNoResults => 'No results.';

  @override
  String settingsWebSearchTestAnswered(int count, String provider) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Answered by $provider with $count results.',
      one: 'Answered by $provider with 1 result.',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpFound(int count, String tool) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Connected · $count tools · \"$tool\" found.',
      one: 'Connected · 1 tool · \"$tool\" found.',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpMissing(String tool, String tools) {
    return 'Connected, but \"$tool\" is not offered. Tools: $tools';
  }

  @override
  String get settingsWebSearchAddMcpTitle => 'Add MCP server';

  @override
  String get settingsWebSearchMcpServer => 'MCP server';

  @override
  String get settingsWebSearchToolNameLabel => 'Search tool name';

  @override
  String get settingsWebSearchAccessTokenLabel => 'Access token (optional)';

  @override
  String settingsWebSearchSentAsHint(String header) {
    return 'Sent as $header';
  }

  @override
  String get settingsWebSearchQueryArgLabel => 'Query argument';

  @override
  String get settingsWebSearchCountArgLabel => 'Count argument';

  @override
  String get settingsWebSearchTokenHeaderLabel => 'Token header name';

  @override
  String get settingsWebSearchChecking => 'Checking…';

  @override
  String get settingsWebSearchCheck => 'Check';

  @override
  String get settingsWebSearchRemoveServer => 'Remove server';

  @override
  String settingsWebSearchPickerYourKey(String tier) {
    return 'Your key · $tier';
  }

  @override
  String get settingsWebSearchPickerFree => 'Free · no key needed';

  @override
  String get settingsWebSearchTitle => 'Web search';

  @override
  String get settingsWebSearchOffTitle => 'Web search is off';

  @override
  String get settingsWebSearchOpenPrivacy => 'Open Privacy & Network';

  @override
  String get settingsWebSearchNoneSetUpTitle => 'No web search is set up yet';

  @override
  String get settingsWebSearchNoneSetUpEmpty =>
      'Set up a provider below to let the model search.';

  @override
  String get settingsWebSearchNoneSetUpPick =>
      'Pick one below. Free options work right away; add a key for better results.';

  @override
  String get settingsWebSearchSetUpAnother => 'Set up another';

  @override
  String get settingsWebSearchAddKeyShort => 'Add key';

  @override
  String get settingsWebSearchAddServerShort => 'Add server';

  @override
  String get settingsWebSearchUseWebSearch => 'Use web search';

  @override
  String get settingsWebSearchAllConnectors => 'All connectors';

  @override
  String get settingsToolPolicyAutoRun => 'Auto-run';

  @override
  String get settingsAppConnCapabilities => 'Capabilities';

  @override
  String get settingsAppConnDefaultPolicy => 'Default execution policy';

  @override
  String get settingsAppConnConfirmCard => 'Confirm card';

  @override
  String get settingsAppConnRequesting => 'Requesting...';

  @override
  String get settingsAppConnGrantPermission => 'Grant Permission';

  @override
  String get settingsAppConnAndroidAppInfo => 'Android App Info';

  @override
  String get settingsAppConnRestrictedTitle =>
      'Android Restricted Settings (Sideloaded APK)';

  @override
  String get settingsAppConnRestrictedSteps =>
      '1. Tap \"Open App Info\" below\n2. Tap the ⋮ menu (or scroll to the bottom on HyperOS/MIUI)\n3. Tap \"Allow restricted settings\", then return here';

  @override
  String get settingsAppConnOpenAppInfo => 'Open App Info';

  @override
  String get settingsCapCalendarReadTitle => 'Read Events';

  @override
  String get settingsCapCalendarReadSub =>
      'Query upcoming calendar events offline';

  @override
  String get settingsCapCalendarWriteTitle => 'Create & Edit Events';

  @override
  String get settingsCapCalendarWriteSub => 'Insert events after confirmation';

  @override
  String get settingsCapSmsDraftTitle => 'Draft via SMS App (Zero Permissions)';

  @override
  String get settingsCapSmsDraftSub =>
      'Opens your Messages app with draft filled in';

  @override
  String get settingsCapSmsReadTitle => 'Direct Read SMS (Opt-In)';

  @override
  String get settingsCapSmsReadSub =>
      'Read top 5 recent inbox texts (requires READ_SMS)';

  @override
  String get settingsCapSmsSendTitle => 'Direct Send SMS (Opt-In)';

  @override
  String get settingsCapSmsSendSub =>
      'Send after inline confirmation (requires SEND_SMS)';

  @override
  String get settingsCapClockAlarmTitle => 'Set Alarms';

  @override
  String get settingsCapClockAlarmSub =>
      'Open Clock with alarm details pre-filled';

  @override
  String get settingsCapClockTimerTitle => 'Set Timers';

  @override
  String get settingsCapClockTimerSub =>
      'Open Clock with countdown timer ready';

  @override
  String get settingsCapContactsReadTitle => 'Search Contacts';

  @override
  String get settingsCapContactsReadSub =>
      'Read-only lookup capped at 5 matching contacts';

  @override
  String get settingsCapEmailDraftTitle => 'Compose Email Draft';

  @override
  String get settingsCapEmailDraftSub =>
      'Opens your email client; never sends silently';

  @override
  String get settingsCapMapsSearchTitle => 'Search Maps';

  @override
  String get settingsCapMapsSearchSub =>
      'Opens your maps app for a place or address';

  @override
  String get settingsCapPhoneDialTitle => 'Open Dialer';

  @override
  String get settingsCapPhoneDialSub =>
      'Fills in a number without placing the call';

  @override
  String get settingsCapRemindersTitle => 'Schedule Local Reminders';

  @override
  String get settingsCapRemindersSub => 'Create offline reminder notifications';

  @override
  String get settingsMcpNameOptional => 'Name (optional)';

  @override
  String get settingsMcpBearerTokenOptional => 'Bearer token (optional)';

  @override
  String get settingsMcpBearerTokenHint => 'Bearer token';

  @override
  String get settingsMcpToolServersTitle => 'MCP Tool Servers';

  @override
  String get settingsMcpDiscoveredZero =>
      'Connected, but this server exposed 0 tools.';

  @override
  String settingsMcpDiscoveredTools(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Discovered $count tools ready to use.',
      one: 'Discovered 1 tool ready to use.',
    );
    return '$_temp0';
  }

  @override
  String get settingsMcpConnectTitle => 'Connect MCP server';

  @override
  String get settingsMcpEditTitle => 'Edit MCP server';

  @override
  String get settingsMcpSaveServer => 'Save server';

  @override
  String get settingsMcpServerNameLabel => 'Server name';

  @override
  String get settingsMcpServerUrlLanLabel => 'Server URL (HTTPS or LAN)';

  @override
  String get settingsMcpAuthTokenOptional =>
      'Auth token (optional, stored securely)';

  @override
  String get settingsMcpAuthTokenHint => 'Bearer token or API key';

  @override
  String get settingsMcpTransportHeader => 'TRANSPORT';

  @override
  String get settingsMcpAuthHeaderLabel => 'Auth header';

  @override
  String get settingsMcpDiscoveringTools => 'Discovering tools…';

  @override
  String get settingsMcpTestDiscoverTools => 'Test & discover tools';

  @override
  String settingsMcpDiscoveredToolsHeader(int count) {
    return 'DISCOVERED TOOLS ($count)';
  }

  @override
  String get settingsMcpTokenSecurityNote =>
      'Tokens are encrypted in device secure storage and never leave this device except to the URL above.';

  @override
  String get settingsExportPasswordError =>
      'Passwords must match and contain at least 8 characters.';

  @override
  String get settingsExportShareText => 'Blorple Export';

  @override
  String get settingsExportSelectedTitle => 'Export Selected';

  @override
  String settingsExportingChatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Exporting $count chats',
      one: 'Exporting 1 chat',
    );
    return '$_temp0';
  }

  @override
  String get settingsExportFormatLabel => 'Format';

  @override
  String get settingsExportContentHeader => 'Content';

  @override
  String get settingsExportChats => 'Export Chats';

  @override
  String get settingsExportPrompts => 'Export Prompts';

  @override
  String get settingsExportSettings => 'Export Settings';

  @override
  String get settingsExportSelectOneError =>
      'Please select at least one item to export.';

  @override
  String get settingsExportBackupPassword => 'Backup password';

  @override
  String get settingsExportPasswordHelper =>
      'At least 8 characters. This password cannot be recovered.';

  @override
  String get settingsExportConfirmPassword => 'Confirm password';

  @override
  String get settingsExportCsvInfo =>
      'Exports a summary of all chats (ID, Title, Model, Date) suitable for spreadsheets.';

  @override
  String get settingsExportReadableInfo =>
      'Exports full conversation logs formatted for reading or sharing.';

  @override
  String get settingsExportButton => 'Export';

  @override
  String get settingsFormatEncryptedBackup => 'Encrypted backup (.pllm)';

  @override
  String get settingsFormatMarkdown => 'Markdown (Readable)';

  @override
  String get settingsFormatPdf => 'PDF (Document)';

  @override
  String get settingsImportPasswordFirst =>
      'Enter the backup password before selecting the .pllm file.';

  @override
  String get settingsImportInvalidFormat => 'Invalid backup format';

  @override
  String settingsImportReadError(String error) {
    return 'Error reading file: $error';
  }

  @override
  String settingsImportSuccessSummary(int chats, int prompts, int settings,
      int personas, int skills, int memories) {
    return 'Imported $chats chats, $prompts prompts, $settings settings, $personas personas, $skills skills, and $memories memories.';
  }

  @override
  String settingsImportFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String get settingsImportDescription =>
      'Restore an encrypted .pllm backup, or import a legacy plaintext JSON export.';

  @override
  String get settingsImportOverwriteNote =>
      'Newer chats and notes on this phone stay. Chats you deleted after the backup come back. Settings, personas and prompts come from the backup.';

  @override
  String get settingsImportPasswordLabel => 'Backup password for .pllm files';

  @override
  String get settingsImportFileFound => 'Backup file found:';

  @override
  String get settingsImportSystemPrompts => 'System Prompts';

  @override
  String get settingsImportReadyQuestion => 'Ready to import?';

  @override
  String get settingsImportSelectFile => 'Select File';

  @override
  String get settingsImportButton => 'Import';

  @override
  String settingsModelSaved(String model) {
    return 'Settings saved for $model';
  }

  @override
  String get settingsModelSelectPromptTitle => 'Select System Prompt';

  @override
  String get settingsModelNoPresets =>
      'No presets found. Create one in Settings > Prompts.';

  @override
  String settingsModelDialogTitle(String model) {
    return 'Settings: $model';
  }

  @override
  String get settingsModelLoadPreset => 'Load Preset';

  @override
  String get settingsModelPromptHint => 'Enter system prompt...';

  @override
  String get settingsModelAdvancedParams => 'Advanced Parameters';

  @override
  String get settingsModelChatGptManagedNote =>
      'Using ChatGPT plan. Sampling sliders (Temperature, Top P, Top K) are managed automatically by the OpenAI Responses API for ChatGPT plan models.';

  @override
  String get settingsModelTempHint =>
      'Higher values make output more random/creative.';

  @override
  String get settingsModelTopKHint =>
      'Limits the next token selection to K most likely tokens.';

  @override
  String get settingsToolExecutionPolicy => 'Execution policy';

  @override
  String get settingsToolPolicyAskFirst => 'Ask first';

  @override
  String get settingsToolPolicyDisabled => 'Disabled';

  @override
  String get settingsToolPersonaAccess => 'Persona access';

  @override
  String get settingsToolPersonaScopeHint =>
      'Scope 3–5 tools per persona to keep small local models accurate.';

  @override
  String get settingsToolAllPersonasNote =>
      'Available to all personas. Toggle off to restrict to specific personas.';

  @override
  String get settingsToolNoCustomPersonas =>
      'No custom personas configured yet.';

  @override
  String get settingsToolBadgeAppHandoff => 'App Handoff';

  @override
  String get settingsTinyRouterSheetTitle => 'Fast Tool Router (270M)';

  @override
  String get settingsTinyRouterUseActive => 'Use active chat model';

  @override
  String get settingsTinyRouterNoModels => 'No small models installed.';

  @override
  String get settingsTinyRouterRecommended => 'Recommended';

  @override
  String get settingsTinyRouterSectionTitle => 'Fast Tool Router';

  @override
  String get settingsStatsWeeklyActivity => 'Weekly Activity';

  @override
  String replyNothingSaved(String service) {
    return 'Nothing was saved in $service.';
  }

  @override
  String get replyNothingSavedFolder => 'Nothing was saved in the folder.';

  @override
  String get settingsManageProfile => 'Manage profile';

  @override
  String get settingsDefaultUserName => 'Blorple User';

  @override
  String get settingsCustomizeExperience => 'Customize my experience';

  @override
  String get settingsThinkingToolsDisplay => 'Thinking & tools display';

  @override
  String get settingsNotesTitle => 'Notes';

  @override
  String get settingsAudioSpeech => 'Audio & Speech';

  @override
  String get settingsAllRecordings => 'All Recordings';

  @override
  String get settingsSoonBadge => 'Soon';

  @override
  String get settingsChatsLocalData => 'Chats & Local Data';

  @override
  String get settingsSystemTitle => 'System, Benchmark & Updates';

  @override
  String get settingsSystemPlayTitle => 'System & Benchmark';

  @override
  String get settingsBuyCoffee => 'Buy me a coffee';

  @override
  String get settingsSponsor => 'Sponsor';

  @override
  String get settingsFaqGuide => 'FAQ & Setup Guide';

  @override
  String get settingsReplayOnboarding => 'Replay Onboarding';

  @override
  String get settingsPrivacyPolicy => 'Privacy Policy';

  @override
  String get settingsTerms => 'Terms of Service';

  @override
  String get settingsAbout => 'About Blorple';

  @override
  String get settingsLicenses => 'Open-source licenses';

  @override
  String get chatMenuContext => 'Context';

  @override
  String get settingsBadgeOffline => 'Offline';

  @override
  String get modelRetiredTitle => 'This model no longer runs';

  @override
  String get modelRetiredBody =>
      'It uses an old format. Delete it and download a current model.';

  @override
  String get modelRetiredFormat => 'Old format';

  @override
  String get memoriesTitle => 'Memories';

  @override
  String get memoriesAuto => 'Remember facts from chats';

  @override
  String get memoriesAdd => 'Add memory';

  @override
  String get memoriesEmpty => 'No memories yet';

  @override
  String get memoriesFact => 'What to remember';

  @override
  String get memoriesCategory => 'Category';

  @override
  String get memoriesAll => 'All';

  @override
  String get memoriesTypeFact => 'Personal fact';

  @override
  String get memoriesTypePreference => 'Preference';

  @override
  String get memoriesTypeProject => 'Project';

  @override
  String get memoriesTypePerson => 'Person';

  @override
  String get memoriesTypeGoal => 'Goal';

  @override
  String get memoriesTypeStyle => 'Writing style';

  @override
  String get memoriesTypeInstruction => 'Instruction';

  @override
  String get memoriesDelete => 'Delete';

  @override
  String get compareModelsTitle => 'Compare models';

  @override
  String get compareModelsNeedTwo => 'Add a second model to compare';

  @override
  String get compareModelsPrompt => 'Question for both';

  @override
  String get compareModelsFirst => 'First model';

  @override
  String get compareModelsSecond => 'Second model';

  @override
  String get compareModelsRun => 'Compare';

  @override
  String get compareModelsUse => 'Use in chat';

  @override
  String get compareModelsNoText => 'No reply';

  @override
  String compareModelsSeconds(String seconds) {
    return '$seconds s';
  }

  @override
  String compareModelsSpeed(String speed) {
    return '$speed tokens/s';
  }

  @override
  String compareModelsTokens(int count) {
    return '$count tokens';
  }

  @override
  String compareModelsFailed(String error) {
    return 'Did not work: $error';
  }

  @override
  String get phoneControlSetUp => 'Set up Phone control';

  @override
  String get phoneControlStepInstall => 'Install the app';

  @override
  String get phoneControlStepConnect => 'Connect it to your models';

  @override
  String get phoneControlStepSwitch => 'Turn on the switch in Android';

  @override
  String get phoneControlSwitchHelp =>
      'Phone control opens and shows you where it is.';

  @override
  String get phoneControlInstall => 'Install';

  @override
  String get phoneControlTurnOn => 'Turn on';

  @override
  String get phoneControlInstallAllow =>
      'Allow installs from Blorple, then come back. It goes on by itself.';

  @override
  String get phoneControlInstallFailed =>
      'That did not work. Try again, or get it from GitHub.';

  @override
  String get phoneControlGithub => 'Open GitHub';

  @override
  String get phoneControlTitle => 'Phone control';

  @override
  String get phoneControlAbout =>
      'This is a separate app from GitHub for Android 11 or newer. It uses your models from here to do tasks in your other apps.';

  @override
  String get remindersTitle => 'Reminders';

  @override
  String get remindersEmpty => 'No reminders';

  @override
  String get reminderNew => 'New reminder';

  @override
  String get reminderEdit => 'Edit reminder';

  @override
  String get reminderDate => 'Date';

  @override
  String get reminderDeleteTitle => 'Delete reminder?';

  @override
  String get reminderNeedsTitle => 'Enter a title.';

  @override
  String get reminderPast => 'Choose a time in the future.';

  @override
  String get reminderNotAllowed =>
      'Allow notifications for Blorple in Android settings first.';

  @override
  String get replySettingsPersona => 'Persona default';

  @override
  String get phoneControlOpen => 'Open Phone control';

  @override
  String get phoneControlConnect =>
      'Phone control asks here once whether it may use your models.';

  @override
  String get phoneControlRemoveConfirm =>
      'It can no longer use your models until you connect it again.';

  @override
  String get composerRequestApproval => 'Request approval';

  @override
  String get composerCustomApproval => 'Custom approval';

  @override
  String get composerApprovalTooltip => 'Tool approval';

  @override
  String get composerWorkInFolder => 'Work in a folder';

  @override
  String get composerWorkInProject => 'Work in a project';

  @override
  String get composerRunWithoutAsking => 'Run without asking';

  @override
  String get composerRunWithoutAskingTitle => 'Let tools run without asking?';

  @override
  String get composerRunWithoutAskingBody =>
      'In this chat, tools can change notes, files, your calendar and connected apps without asking first. Opening links, calls, and reading or sending messages still ask.';

  @override
  String get composerRunWithoutAskingAllow => 'Allow';

  @override
  String get composerConnectApps => 'Connect apps';

  @override
  String get composerReasoning => 'Reasoning';

  @override
  String picturesLoadFrom(String host) {
    return 'Load pictures from $host';
  }

  @override
  String get comingSoonBadge => 'Soon';

  @override
  String get imageStudioSoonTitle => 'In development';

  @override
  String get imageStudioSoonBody =>
      'Image Studio is coming in a later version of Blorple.';
}
