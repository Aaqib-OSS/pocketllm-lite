// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'पॉकेट एलएलएम लाइट';

  @override
  String get enableTools => 'मूल एजेंट उपकरण';

  @override
  String get enableRag => 'ज्ञान का आधार (RAG)';

  @override
  String get temperature => 'तापमान';

  @override
  String get topP => 'टॉप पी';

  @override
  String get systemPrompt => 'सिस्टम प्रॉम्प्ट';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get deleteMessage => 'संदेश हटाएं';

  @override
  String get clearChat => 'चैट इतिहास मिटाएं';

  @override
  String get settings => 'सेटिंग्स';

  @override
  String get benchmarks => 'प्रदर्शन परीक्षण';

  @override
  String get history => 'इतिहास';

  @override
  String get chat => 'चैट';

  @override
  String get language => 'भाषा';

  @override
  String get languageSystemDefault => 'डिवाइस की भाषा';

  @override
  String get languageUnreviewed => 'अनुवाद अभी समीक्षित नहीं है';

  @override
  String get languageCoverageNote =>
      'फ़िलहाल ऐप का केवल कुछ हिस्सा ही अनुवादित है। जिस हिस्से का अनुवाद नहीं है, वह अंग्रेज़ी में दिखता है।';

  @override
  String get modelSetupTitle => 'अपना पहला मॉडल पाएं';

  @override
  String get chatInputAttachImageTitle => 'चित्र संलग्न करें';

  @override
  String get chatInputCamera => 'कैमरा';

  @override
  String get chatInputGallery => 'गैलरी';

  @override
  String get chatInputFileTooLarge => 'फ़ाइल बहुत बड़ी है। 200KB की सीमा है।';

  @override
  String chatInputMessageTooLong(int maxLength) {
    return 'संदेश बहुत लंबा है। कृपया $maxLength अक्षरों तक सीमित करें।';
  }

  @override
  String get chatInputNoImageCapability =>
      'चुने गए मॉडल में चित्र इनपुट की पुष्टि नहीं हुई है।';

  @override
  String get chatInputOllamaNotConnectedTitle => 'Ollama से कनेक्ट नहीं है';

  @override
  String get chatInputOllamaNotConnectedBody =>
      'कृपया सुनिश्चित करें कि Ollama चल रहा है और कनेक्टेड है। अपनी सेटअप जाँचें और फिर प्रयास करें।';

  @override
  String get chatInputSetupGuide => 'सेटअप गाइड';

  @override
  String get chatInputCannotEnhance =>
      'प्रॉम्प्ट बेहतर नहीं किया जा सकता: Ollama कनेक्ट नहीं है';

  @override
  String get chatInputSelectEnhancer =>
      'पहले सेटिंग्स में प्रॉम्प्ट एन्हांसर मॉडल चुनें।';

  @override
  String get chatInputPromptEnhanced => 'प्रॉम्प्ट बेहतर हो गया!';

  @override
  String get chatInputEnhancementFailed =>
      'सुधार विफल रहा—चुना गया मॉडल और रनटाइम जाँचें।';

  @override
  String get chatInputTavilyKeyTitle => 'Tavily API कुंजी आवश्यक है';

  @override
  String get chatInputTavilyKeyBody =>
      'वेब खोज के लिए Tavily API कुंजी आवश्यक है। इसे कॉन्फ़िगर करने के लिए सेटिंग्स पर जाएँ।';

  @override
  String get chatInputWebSearchUnavailableTitle => 'वेब खोज उपलब्ध नहीं है';

  @override
  String get chatInputWebSearchUnavailableBody =>
      'सभी वेब खोज प्रदाता बंद हैं। मुफ़्त प्रदाता चालू करने या कुंजी जोड़ने के लिए सेटिंग्स › वेब खोज खोलें।';

  @override
  String get chatInputAddImage => 'चित्र जोड़ें';

  @override
  String get chatInputChooseImageSource => 'कैमरा या गैलरी से चित्र चुनें';

  @override
  String get chatInputNoVisionSupport =>
      'उपलब्ध नहीं: चुने गए मॉडल में दृष्टि समर्थन की पुष्टि नहीं हुई है';

  @override
  String get chatInputAttachTextFile => 'टेक्स्ट फ़ाइल संलग्न करें';

  @override
  String get chatInputUsePromptTemplate => 'प्रॉम्प्ट टेम्पलेट इस्तेमाल करें';

  @override
  String get chatInputEnhancePrompt => 'प्रॉम्प्ट बेहतर करें';

  @override
  String get chatInputSelectEnhancerHint =>
      'पहले सेटिंग्स में एन्हांसर मॉडल चुनें';

  @override
  String get chatInputEditingMessage => 'संदेश संपादित हो रहा है';

  @override
  String chatInputAttachedFile(String name) {
    return 'संलग्न फ़ाइल $name';
  }

  @override
  String get chatInputHintEnhancing => 'आपका प्रॉम्प्ट बेहतर किया जा रहा है...';

  @override
  String get chatInputHintMessage => 'Blorple को संदेश लिखें...';

  @override
  String get chatInputSelectPersona => 'पर्सोना चुनें';

  @override
  String chatInputActivePersona(String name) {
    return 'सक्रिय पर्सोना: $name';
  }

  @override
  String get chatInputMoreActions => 'अधिक संदेश विकल्प';

  @override
  String get chatInputAddImageTitle => 'चित्र जोड़ें';

  @override
  String get chatInputImageNotVerified =>
      'इस मॉडल के लिए चित्र इनपुट की पुष्टि नहीं हुई है';

  @override
  String get chatInputAttachFile => 'फ़ाइल संलग्न करें';

  @override
  String get chatInputTemplates => 'टेम्पलेट';

  @override
  String get chatInputListening => 'सुन रहा हूँ...';

  @override
  String get chatInputVoiceInput => 'आवाज़ इनपुट';

  @override
  String get chatInputWebSearchEnabled => 'वेब खोज सक्षम है';

  @override
  String get chatInputWebSearchDisabled => 'वेब खोज अक्षम है';

  @override
  String get chatInputStopGenerating => 'जनरेशन रोकें';

  @override
  String get chatInputSendShortcut => 'भेजें (Ctrl/⌘ + Enter)';

  @override
  String get chatInputAiLimitationsLabel => 'AI की सीमाओं के बारे में';

  @override
  String get chatInputAiLimitationsTitle => 'AI की सीमाएँ';

  @override
  String get chatInputAiLimitationsBody =>
      'Blorple आपके डिवाइस पर समर्थित मॉडल चला सकता है या आपके द्वारा कॉन्फ़िगर किए गए एंडपॉइंट इस्तेमाल कर सकता है। मॉडल गलती कर सकते हैं या तथ्य गढ़ सकते हैं। महत्वपूर्ण जानकारी की जाँच करें।';

  @override
  String get chatInputGotIt => 'समझ गया';

  @override
  String get chatInputAiDisclaimer =>
      'AI गलती कर सकता है। महत्वपूर्ण जानकारी जाँचें।';

  @override
  String get chatInputSelectAiPersona => 'AI पर्सोना चुनें';

  @override
  String get chatInputManage => 'प्रबंधित करें';

  @override
  String get chatMenuMoreOptions => 'अधिक विकल्प';

  @override
  String get chatMenuVoice => 'आवाज़ बातचीत';

  @override
  String get chatMenuMedia => 'इस चैट के मीडिया';

  @override
  String get chatMenuAppSettings => 'ऐप सेटिंग्स';

  @override
  String get chatMenuUnload => 'मॉडल को मेमोरी से हटाएँ';

  @override
  String get chatBodyScrollToBottom => 'नीचे तक स्क्रॉल करें';

  @override
  String get chatBodyNoModelReady => 'कोई मॉडल तैयार नहीं है';

  @override
  String get chatBodyDisconnectedBody =>
      'डिवाइस पर मॉडल डाउनलोड करें, या Ollama या OpenAI-संगत सर्वर कनेक्ट करें।';

  @override
  String get chatBodyGetModel => 'मॉडल प्राप्त करें';

  @override
  String get chatBodyConnectServer => 'सर्वर कनेक्ट करें';

  @override
  String get chatBodySetupGuide => 'सेटअप गाइड';

  @override
  String get chatBodyRemoteModel => 'रिमोट मॉडल';

  @override
  String chatBodyGreetingNamed(String name) {
    return 'नमस्ते $name, आपके मन में क्या है?';
  }

  @override
  String get chatBodyGreeting => 'नमस्ते, आपके मन में क्या है?';

  @override
  String get chatBodyOnThisPhone => 'इस फ़ोन पर';

  @override
  String get chatBodyYourServer => 'आपका सर्वर';

  @override
  String get chatBodyLoadingModel =>
      '*मॉडल लोड हो रहा है, कृपया प्रतीक्षा करें...*';

  @override
  String get historySearchHint => 'चैट खोजें...';

  @override
  String historySelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count चयनित',
      one: '$count चयनित',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'चैट इतिहास';

  @override
  String get historyCancelSelection => 'चयन रद्द करें';

  @override
  String get historyTagSelected => 'चुनी हुई चैट को टैग करें';

  @override
  String get historyArchiveSelected => 'चुनी हुई चैट आर्काइव करें';

  @override
  String get historyExportSelected => 'चुनी हुई चैट निर्यात करें';

  @override
  String get historyDeleteSelected => 'चुनी हुई चैट हटाएँ';

  @override
  String get historySearchChats => 'चैट खोजें';

  @override
  String get historyFilterChats => 'चैट फ़िल्टर करें';

  @override
  String get historyArchivedChats => 'आर्काइव की गई चैट';

  @override
  String get historyManageChats => 'चैट प्रबंधित करें';

  @override
  String get historyDeselectAll => 'सभी का चयन हटाएँ';

  @override
  String get historySelectAll => 'सभी चुनें';

  @override
  String historyModelFilter(String model) {
    return 'मॉडल: $model';
  }

  @override
  String historyTagFilter(String tag) {
    return 'टैग: $tag';
  }

  @override
  String historyAfterFilter(String date) {
    return 'इसके बाद: $date';
  }

  @override
  String get historyNoResultsTitle => 'कोई परिणाम नहीं मिला';

  @override
  String get historyNoResultsSubtitle => 'खोज या फ़िल्टर बदलकर देखें';

  @override
  String get historyNoChatTitle => 'कोई चैट इतिहास नहीं है';

  @override
  String get historyNoChatSubtitle => 'शुरू करने के लिए नई चैट शुरू करें';

  @override
  String get historyStartNewChat => 'नई चैट शुरू करें';

  @override
  String get historyNoActiveTitle => 'कोई सक्रिय चैट नहीं है';

  @override
  String get historyNoActiveSubtitle => 'आपकी सभी चैट आर्काइव हैं';

  @override
  String get historyViewArchived => 'आर्काइव देखें';

  @override
  String get historyPinned => 'पिन किया हुआ';

  @override
  String get historyRecent => 'हाल की';

  @override
  String get historyNewChat => 'नई चैट';

  @override
  String get historyFilterTitle => 'चैट फ़िल्टर करें';

  @override
  String get historyDateRange => 'तारीख सीमा';

  @override
  String get historyAnytime => 'कभी भी';

  @override
  String get historyLast7Days => 'पिछले 7 दिन';

  @override
  String get historyLast30Days => 'पिछले 30 दिन';

  @override
  String get historyModelLabel => 'मॉडल';

  @override
  String get historyAllModels => 'सभी मॉडल';

  @override
  String get historyTagLabel => 'टैग';

  @override
  String get historyAllTags => 'सभी टैग';

  @override
  String get historyApply => 'लागू करें';

  @override
  String get historyChatOptions => 'चैट विकल्प';

  @override
  String get historyUnpinChat => 'चैट अनपिन करें';

  @override
  String get historyPinChat => 'चैट पिन करें';

  @override
  String get historyChatUnpinned => 'चैट अनपिन हो गई';

  @override
  String get historyChatPinned => 'चैट पिन हो गई';

  @override
  String get historyArchiveChat => 'चैट आर्काइव करें';

  @override
  String get historyChatArchived => 'चैट आर्काइव हो गई';

  @override
  String get historyManageTags => 'टैग प्रबंधित करें';

  @override
  String get historyRenameChat => 'चैट का नाम बदलें';

  @override
  String get historyDeleteChat => 'चैट हटाएँ';

  @override
  String get historyChatTitleLabel => 'चैट शीर्षक';

  @override
  String get historySave => 'सहेजें';

  @override
  String get historyDeleteChatTitle => 'चैट हटाएँ?';

  @override
  String get historyDeleteChatBody => 'यह चैट हमेशा के लिए हटा दी जाएगी।';

  @override
  String get historyDelete => 'हटाएँ';

  @override
  String get historyChatDeleted => 'चैट हटा दी गई!';

  @override
  String get historyDeleteSelectedTitle => 'चुनी हुई चैट हटाएँ?';

  @override
  String historyDeleteSelectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count चैटें हटाएँ? यह वापस नहीं हो सकता।',
      one: '$count चैट हटाएँ? यह वापस नहीं हो सकता।',
    );
    return '$_temp0';
  }

  @override
  String get historyDeleteAll => 'सभी हटाएँ';

  @override
  String get historyChatsDeleted => 'चैटें सफलतापूर्वक हटा दी गईं!';

  @override
  String get historySelectedChatsArchived => 'चुनी हुई चैटें आर्काइव हो गईं';

  @override
  String get historyTagSelectedTitle => 'चुनी हुई चैट को टैग करें';

  @override
  String get historyTagNameLabel => 'टैग का नाम';

  @override
  String get historySuggestions => 'सुझाव';

  @override
  String get historyRemoveTag => 'टैग हटाएँ';

  @override
  String get historyAddTag => 'टैग जोड़ें';

  @override
  String historyTagAdded(String tag) {
    return 'टैग \"$tag\" चैट में जोड़ा गया';
  }

  @override
  String historyTagRemoved(String tag) {
    return 'टैग \"$tag\" चैट से हटाया गया';
  }

  @override
  String get historyOpenChat => 'चैट खोलें';

  @override
  String get onboardingWelcomeTitle => 'Blorple में आपका स्वागत है';

  @override
  String get onboardingWelcomeBody =>
      'स्थानीय-प्रथम सहायक, जिसमें नेटवर्क नियंत्रण स्पष्ट है।\n\nइस फ़ोन पर मॉडल चलाएँ, या अपनी पसंद के Ollama या OpenAI-संगत सर्वर से जुड़ें। वैकल्पिक ऑनलाइन सुविधाएँ आपके नियंत्रण में रहती हैं।';

  @override
  String get onboardingSetupTitle => 'सेटअप और चैट';

  @override
  String get onboardingSetupBody =>
      'विश्वसनीय डिवाइस-आधारित मॉडल चुनें, या विश्वसनीय कंप्यूटर पर Ollama सर्वर से जुड़ें। Android/Termux बिल्ड प्रयोगात्मक हैं और Ollama द्वारा आधिकारिक रूप से समर्थित नहीं हैं।\n\nअलग-अलग मॉडल, सिस्टम प्रॉम्प्ट और थीम से अपने अनुभव को निजीकृत करें।';

  @override
  String get onboardingPrivacyTitle => 'गोपनीयता और कनेक्शन नियंत्रण';

  @override
  String get onboardingPrivacyBody =>
      'अपनी गोपनीयता मानकों के अनुसार नेटवर्क अनुमतियाँ कॉन्फ़िगर करें। सभी सेटिंग्स बाद में बदली जा सकती हैं।';

  @override
  String get onboardingAutoUpdateTitle => 'GitHub पर अपडेट स्वतः जाँचें?';

  @override
  String get onboardingAutoUpdateBody =>
      'नए रिलीज़ के लिए api.github.com से जुड़ता है। (डिफ़ॉल्ट: बंद)';

  @override
  String get onboardingOnlineModelsTitle =>
      'वैकल्पिक ऑनलाइन मॉडल ब्राउज़िंग की अनुमति दें?';

  @override
  String get onboardingOnlineModelsBody =>
      'डाउनलोड करने योग्य GGUF मॉडल के लिए Hugging Face पर खोज सक्षम करता है।';

  @override
  String get onboardingStrictOfflineTitle => 'सख़्त ऑफ़लाइन मोड सक्षम करें';

  @override
  String get onboardingStrictOfflineBody =>
      'ऐप स्तर पर सभी गैर-लूपबैक नेटवर्क कॉल ब्लॉक करता है।';

  @override
  String get onboardingGetStarted => 'शुरू करें';

  @override
  String get onboardingNext => 'आगे';

  @override
  String get setupTitle => 'अपना पहला मॉडल प्राप्त करें';

  @override
  String get setupIntro =>
      'मॉडल ही AI है। इस फ़ोन पर एक चलाएँ, या अपने नियंत्रण वाला सर्वर जोड़ें। आप इसे कभी भी बदल सकते हैं।';

  @override
  String get setupNoFitMessage =>
      'इस डिवाइस की मेमोरी और स्टोरेज में कोई कैटलॉग मॉडल फ़िट नहीं होता। आप अपना सर्वर इस्तेमाल कर सकते हैं या GGUF फ़ाइल आयात कर सकते हैं।';

  @override
  String setupCatalogError(String error) {
    return 'मॉडल कैटलॉग लोड नहीं हो सका: $error';
  }

  @override
  String setupDownloadTitle(String name) {
    return 'डाउनलोड करें: $name?';
  }

  @override
  String setupDownloadBody(int sizeMb, String license) {
    return '$sizeMb MB Hugging Face से, इसके प्रकाशित आकार और SHA-256 से जाँचकर, फिर इस फ़ोन पर निजी रूप से संग्रहीत किया जाएगा। मीटर वाले कनेक्शन पर Wi-Fi इस्तेमाल करें।\n\nलाइसेंस: $license।';
  }

  @override
  String get setupLicenseNotSupplied => 'कैटलॉग मेटाडेटा में उपलब्ध नहीं';

  @override
  String get setupDiscoveryOffTitle => 'मॉडल खोज बंद है';

  @override
  String get setupDiscoveryOffBody =>
      'सख़्त ऑफ़लाइन मोड या ऑनलाइन मॉडल ब्राउज़िंग चालू है, इसलिए कैटलॉग से संपर्क नहीं होगा। इसे बदलने के लिए एक कदम पीछे जाएँ, या GGUF फ़ाइल आयात करें या नीचे अपना सर्वर इस्तेमाल करें।';

  @override
  String get setupFindTitle => 'इस फ़ोन के लिए मॉडल खोजें';

  @override
  String get setupFindBody =>
      'Blorple आपकी खाली मेमोरी और स्टोरेज जाँचता है, फिर फ़िट होने वाले मॉडल दिखाता है। चुनने पर वह Hugging Face से डाउनलोड होता है; कोई व्यक्तिगत डेटा नहीं भेजा जाता।';

  @override
  String get setupFindModels => 'मॉडल खोजें';

  @override
  String get setupCheckingDevice => 'आपका डिवाइस और कैटलॉग जाँचा जा रहा है…';

  @override
  String get setupCouldNotLoad => 'मॉडल लोड नहीं हो सके';

  @override
  String get setupUnknownError => 'अज्ञात त्रुटि।';

  @override
  String get setupTryAgain => 'फिर प्रयास करें';

  @override
  String get setupHeadsUp => 'ध्यान दें';

  @override
  String setupDownloading(String name) {
    return 'डाउनलोड हो रहा है: $name';
  }

  @override
  String get setupModelGeneric => 'मॉडल';

  @override
  String get setupProgressStarting => 'शुरू हो रहा है…';

  @override
  String setupProgress(
      String phase, String percent, String downloaded, String total) {
    return '$phase · $percent% · $downloaded / $total MB';
  }

  @override
  String get setupCancelDownload => 'डाउनलोड रद्द करें';

  @override
  String setupInstalled(String name) {
    return '$name तैयार है';
  }

  @override
  String get setupModelFallbackTitle => 'मॉडल';

  @override
  String get setupInstalledBody =>
      'यह इंस्टॉल है और डिफ़ॉल्ट सेट है। चैट खोलने के लिए शुरू करें दबाएँ। पहला उत्तर मॉडल लोड करता है और कुछ समय ले सकता है।';

  @override
  String get setupUnknown => 'अज्ञात';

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
    return '$size · $license · $badge, इस डिवाइस पर अभी लोड-टेस्ट नहीं हुआ';
  }

  @override
  String setupDownloadModelTooltip(String name) {
    return 'डाउनलोड करें: $name';
  }

  @override
  String get setupOtherWays => 'शुरू करने के अन्य तरीके';

  @override
  String get setupOwnServerTitle => 'अपना Ollama या संगत सर्वर इस्तेमाल करें';

  @override
  String get setupOwnServerSubtitle => 'गोपनीयता और नेटवर्क में पता सेट करें';

  @override
  String get setupImportGguf => 'पहले से मौजूद GGUF फ़ाइल आयात करें';

  @override
  String get setupDecideLater => 'बाद में तय करें';

  @override
  String get setupDecideLaterSubtitle =>
      'जब मॉडल की ज़रूरत होगी, चैट आपका मार्गदर्शन करेगी';

  @override
  String setupDownloadFailed(String error) {
    return 'डाउनलोड पूरा नहीं हुआ: $error। कुछ भी इंस्टॉल नहीं हुआ; आप फिर प्रयास कर सकते हैं या दूसरा मॉडल चुन सकते हैं।';
  }

  @override
  String get setupDownload => 'डाउनलोड';

  @override
  String setupDeviceSummary(
      String totalRam, String freeRam, String freeStorage) {
    return 'यह डिवाइस: $totalRam RAM ($freeRam खाली), $freeStorage स्टोरेज खाली।';
  }

  @override
  String get setupPhaseDownloading => 'डाउनलोड हो रहा है';

  @override
  String get skillDetailsTitle => 'स्किल विवरण';

  @override
  String get skillNotFound => 'स्किल नहीं मिला';

  @override
  String get skillDescription => 'विवरण';

  @override
  String get skillSource => 'स्रोत';

  @override
  String get skillActive => 'सक्रिय और चल रहा है';

  @override
  String get skillDisabled => 'अक्षम / रुका हुआ';

  @override
  String get skillInstructions => 'स्किल निर्देश';

  @override
  String get cloudAgentEngineTitle => 'कोडिंग इंजन';

  @override
  String get cloudAgentLeavesPhone => 'इस फ़ोन से बाहर जाता है';

  @override
  String get cloudAgentLocalTitle => 'लोकल (ऑन-डिवाइस)';

  @override
  String get cloudAgentBridgeUpdateTitle => 'ब्रिज को v1.1.0+ पर अपडेट करें';

  @override
  String get cloudAgentEgressFilterTitle => 'बेस्ट-एफ़र्ट इग्रेस फ़िल्टर';

  @override
  String get cloudAgentConsentConfirm => 'मैं समझता हूँ';

  @override
  String get cloudAgentKeepLocal => 'केवल लोकल रखें';

  @override
  String get chatGptContinueButton => 'ChatGPT के साथ जारी रखें';

  @override
  String get chatGptUsingPlanBadge => 'ChatGPT प्लान उपयोग में';

  @override
  String get chatGptManageUsage => 'उपयोग प्रबंधित करें';

  @override
  String get chatGptSignOut => 'साइन आउट';

  @override
  String get backgroundTasksAgentCommands => 'एजेंट कमांड';

  @override
  String get backgroundTasksStop => 'रोकें';

  @override
  String get backgroundTasksStopTurn => 'टर्न रोकें';

  @override
  String get backgroundTasksStopTurnTitle => 'एजेंट टर्न रोकें?';

  @override
  String backgroundTasksStopTurnBody(String agent) {
    return 'इससे केवल यह कमांड ही नहीं, बल्कि $agent का मौजूदा टर्न रुक जाएगा।';
  }

  @override
  String get backgroundTasksManagedByClaude =>
      'बैकग्राउंड (Claude द्वारा प्रबंधित)';

  @override
  String get backgroundTasksInterrupted => 'बाधित';

  @override
  String get backgroundTasksUnknown => 'स्थिति अज्ञात';

  @override
  String get backgroundTasksOpenInChat => 'चैट में खोलें';

  @override
  String get backgroundTasksOutputTruncated =>
      'आउटपुट का अंतिम 512 KiB दिखाया जा रहा है।';

  @override
  String get bridgeStartButton => 'ब्रिज शुरू करें';

  @override
  String get bridgeStartCopied => '`blorple start` कॉपी किया गया';

  @override
  String get bridgeUpdateRunCommand =>
      'ब्रिज अपडेट करें: `blorple update` चलाएं';

  @override
  String get bridgeUpdateUseSetup =>
      'ब्रिज अपडेट करें: सेटअप कमांड एक बार फिर चलाएं (इस संस्करण पर `blorple update` काम नहीं करता)';

  @override
  String get bridgeUpdateCopyButton => 'अपडेट कॉपी करें';

  @override
  String get bridgeUpdateCopied => 'अपडेट कमांड कॉपी किया गया';

  @override
  String get bridgeCommandsDocTitle => 'ब्रिज कमांड (blorple)';

  @override
  String get liteModeTitle => 'लाइट मोड';

  @override
  String get liteSuggestionTitle => 'लाइट मोड आज़माएं';

  @override
  String get liteSuggestionTurnOn => 'चालू करें';

  @override
  String get liteSuggestionDismiss => 'अभी नहीं';

  @override
  String liteOfferSmallestModel(String model) {
    return 'कोई स्थानीय मॉडल इंस्टॉल नहीं है। $model प्राप्त करें?';
  }

  @override
  String get liteOfferDownloadAction => 'प्राप्त करें';

  @override
  String get handoffSnapshotTitle => 'स्नैपशॉट';

  @override
  String get handoffGoal => 'लक्ष्य';

  @override
  String get handoffConstraints => 'प्रतिबंध';

  @override
  String get handoffDecisions => 'निर्णय';

  @override
  String get handoffProgress => 'प्रगति';

  @override
  String get handoffOpenQuestions => 'खुले प्रश्न';

  @override
  String get handoffSave => 'सहेजें';

  @override
  String get loadToolsWhenNeededTitle => 'जरूरत पड़ने पर टूल लोड करें';

  @override
  String get mcpToolPinnedBadge => 'पिन किया गया';

  @override
  String contextToolTokensSaved(String tokens) {
    return '$tokens टूल टोकन बचाए गए';
  }

  @override
  String get projectsTitle => 'प्रोजेक्ट्स';

  @override
  String get projectNew => 'नया प्रोजेक्ट';

  @override
  String get projectEdit => 'प्रोजेक्ट संपादित करें';

  @override
  String get projectDelete => 'प्रोजेक्ट हटाएं';

  @override
  String get projectDeleteTitle => 'प्रोजेक्ट हटाएं?';

  @override
  String get projectDeleteChats => 'चैट हटाएं';

  @override
  String get projectDeleteFiles => 'फ़ाइलें हटाएं';

  @override
  String get projectTabChats => 'चैट';

  @override
  String get projectTabFiles => 'फ़ाइलें';

  @override
  String get projectTabMemory => 'मेमोरी';

  @override
  String get projectNewChat => 'प्रोजेक्ट में नई चैट';

  @override
  String get projectMoveChat => 'प्रोजेक्ट में ले जाएं';

  @override
  String get projectNoneOption => 'कोई प्रोजेक्ट नहीं';

  @override
  String get projectNameLabel => 'प्रोजेक्ट का नाम';

  @override
  String get projectPersonaLabel => 'पर्सोना';

  @override
  String get projectModelLabel => 'डिफ़ॉल्ट मॉडल';

  @override
  String get projectNoDefault => 'डिफ़ॉल्ट';

  @override
  String get projectRerollAvatar => 'अवतार बदलें';

  @override
  String get projectAddFile => 'फ़ाइल जोड़ें';

  @override
  String get projectAssignExistingFile => 'फ़ाइल लिंक करें';

  @override
  String get projectRemoveFromProject => 'प्रोजेक्ट से हटाएं';

  @override
  String get projectNoChats => 'अभी कोई चैट नहीं';

  @override
  String get projectNoFiles => 'अभी कोई फ़ाइल नहीं';

  @override
  String get projectMemoryHint => 'प्रोजेक्ट मेमोरी…';

  @override
  String get projectSave => 'सहेजें';

  @override
  String get projectCreate => 'बनाएं';

  @override
  String get automationsTitle => 'ऑटोमेशन';

  @override
  String get automationNew => 'नया ऑटोमेशन';

  @override
  String get automationEdit => 'ऑटोमेशन संपादित करें';

  @override
  String get automationDelete => 'ऑटोमेशन हटाएं';

  @override
  String get automationDeleteTitle => 'ऑटोमेशन हटाएं?';

  @override
  String get automationEmpty => 'अभी कोई ऑटोमेशन नहीं';

  @override
  String get automationNameLabel => 'नाम';

  @override
  String get automationSourceLabel => 'स्रोत';

  @override
  String get automationSourceUrl => 'URL';

  @override
  String get automationSourceRss => 'फ़ीड';

  @override
  String get automationSourceProjectFiles => 'प्रोजेक्ट फ़ाइलें';

  @override
  String get automationSourceNotes => 'नोट्स';

  @override
  String get automationUrlLabel => 'URL';

  @override
  String get automationAllNotes => 'सभी नोट्स';

  @override
  String get automationNoteLabel => 'नोट';

  @override
  String get automationPromptLabel => 'निर्देश';

  @override
  String get automationScheduleLabel => 'शेड्यूल';

  @override
  String get automationScheduleHourly => '1 घंटा';

  @override
  String get automationScheduleSixHours => '6 घंटे';

  @override
  String get automationScheduleDaily => 'दैनिक';

  @override
  String get automationWifiOnly => 'केवल Wi-Fi पर';

  @override
  String get automationAutoRun => 'ऐप खुलने पर चलाएं';

  @override
  String get automationCheckNow => 'अभी जांचें';

  @override
  String get automationRunNow => 'अभी चलाएं';

  @override
  String get automationOpenChat => 'चैट खोलें';

  @override
  String get automationHistory => 'इतिहास';

  @override
  String get automationNoHistory => 'अभी कोई जांच नहीं';

  @override
  String automationStatusQueued(int count) {
    return '$count कतार में';
  }

  @override
  String get automationStatusUnchanged => 'कोई बदलाव नहीं';

  @override
  String get automationStatusBlocked => 'ऑफ़लाइन';

  @override
  String get automationStatusError => 'त्रुटि';

  @override
  String get automationStatusDone => 'पूर्ण';

  @override
  String get errorLogTitle => 'गड़बड़ी का लॉग';

  @override
  String get errorLogExport => 'लॉग एक्सपोर्ट करें';

  @override
  String get errorLogClearTooltip => 'लॉग साफ़ करें';

  @override
  String get errorLogClearTitle => 'गड़बड़ी का लॉग साफ़ करें?';

  @override
  String get errorLogClearDescription =>
      'इससे सेव की गई सभी जाँच प्रविष्टियाँ हट जाएँगी।';

  @override
  String get errorLogClear => 'साफ़ करें';

  @override
  String get errorLogCleared => 'गड़बड़ी का लॉग साफ़ कर दिया गया';

  @override
  String get errorLogSeverity => 'गंभीरता';

  @override
  String get errorLogCategory => 'श्रेणी';

  @override
  String get errorLogAllSeverities => 'सभी स्तर';

  @override
  String get errorLogAllCategories => 'सभी श्रेणियाँ';

  @override
  String get errorLogEmpty => 'कोई गड़बड़ी दर्ज नहीं हुई';

  @override
  String get errorLogEmptyHint =>
      'अगर किसी समस्या पर ध्यान देने की ज़रूरत होगी, तो यहाँ जाँच की जानकारी दिखेगी।';

  @override
  String get errorLogAll => 'सभी';

  @override
  String get errorLogTime => 'समय';

  @override
  String get errorLogDetails => 'विवरण';

  @override
  String get errorLogSuggestedFix => 'सुझाया गया समाधान';

  @override
  String get errorLogStackTrace => 'स्टैक ट्रेस';

  @override
  String get errorLogClose => 'बंद करें';

  @override
  String get errorLogInfo => 'जानकारी';

  @override
  String get errorLogWarning => 'चेतावनी';

  @override
  String get errorLogError => 'गड़बड़ी';

  @override
  String get errorLogCritical => 'गंभीर';

  @override
  String get errorLogConnection => 'कनेक्शन';

  @override
  String get errorLogModelLoading => 'मॉडल लोड करना';

  @override
  String get errorLogInference => 'इन्फ़रेंस';

  @override
  String get errorLogStorage => 'स्टोरेज';

  @override
  String get errorLogNetwork => 'नेटवर्क';

  @override
  String get errorLogPermission => 'अनुमति';

  @override
  String get reportBugTitle => 'बग की रिपोर्ट करें';

  @override
  String get reportBugPrompt => 'क्या हुआ?';

  @override
  String get reportBugOpenGithub => 'GitHub पर इश्यू खोलें';

  @override
  String get reportBugShareLog => 'गड़बड़ी के लॉग के साथ शेयर करें';

  @override
  String get cloudTitle => 'Supabase बैकअप';

  @override
  String get cloudQuestion => 'क्या आपका Supabase प्रोजेक्ट है?';

  @override
  String get cloudYesConnect => 'हाँ, इसे जोड़ें';

  @override
  String get cloudCreateProject => 'मुफ़्त प्रोजेक्ट बनाएँ';

  @override
  String get cloudAutomatic => 'अपने आप';

  @override
  String get cloudByHand => 'ख़ुद से';

  @override
  String get cloudProjectUrl => 'प्रोजेक्ट URL';

  @override
  String get cloudPublishableKey => 'पब्लिशेबल की';

  @override
  String get cloudCopySql => 'SQL कॉपी करें';

  @override
  String get cloudSqlCopied => 'SQL कॉपी हो गया';

  @override
  String get cloudOpenSqlEditor => 'SQL एडिटर खोलें';

  @override
  String get cloudAccessToken => 'एक्सेस टोकन';

  @override
  String get cloudTokenNote =>
      'सेटअप में एक बार इस्तेमाल होता है। कभी सेव नहीं होता।';

  @override
  String get cloudCreateToken => 'टोकन बनाएँ';

  @override
  String get cloudSkipConfirmation => 'ईमेल पुष्टि छोड़ें';

  @override
  String get cloudConnect => 'जोड़ें';

  @override
  String get cloudLogIn => 'लॉग इन';

  @override
  String get cloudSignUp => 'साइन अप';

  @override
  String get cloudEmail => 'ईमेल';

  @override
  String get cloudPassword => 'पासवर्ड';

  @override
  String get cloudOtherProject => 'दूसरा प्रोजेक्ट इस्तेमाल करें';

  @override
  String get cloudChecking => 'बदलाव देखे जा रहे हैं';

  @override
  String cloudRestoring(String what) {
    return 'वापस ला रहे हैं: $what';
  }

  @override
  String cloudBackingUp(String what) {
    return 'बैकअप हो रहा है: $what';
  }

  @override
  String get cloudStopped => 'रुका हुआ';

  @override
  String get cloudStoppedNotice => 'आपका Supabase बैकअप रुक गया है।';

  @override
  String get cloudStoppedOpen => 'खोलें';

  @override
  String get cloudNotYet => 'अभी तक बैकअप नहीं हुआ';

  @override
  String cloudBackedUp(String when) {
    return 'बैकअप हुआ $when';
  }

  @override
  String get cloudBringBack => 'इन्हें वापस लाएँ';

  @override
  String get cloudDeleteToo => 'बैकअप से भी हटाएँ';

  @override
  String cloudFilesTooLarge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count फ़ाइलें बैकअप के लिए बहुत बड़ी हैं',
      one: '1 फ़ाइल बैकअप के लिए बहुत बड़ी है',
    );
    return '$_temp0';
  }

  @override
  String get cloudContinue => 'जारी रखें';

  @override
  String get cloudBackUpNow => 'अभी बैकअप लें';

  @override
  String get cloudAutomaticBackup => 'अपने आप बैकअप';

  @override
  String get cloudUnlockKeys => 'सेव की गई API कुंजियाँ खोलें';

  @override
  String get cloudViewData => 'Supabase में अपना डेटा देखें';

  @override
  String get cloudSignOut => 'साइन आउट';

  @override
  String get cloudSignOutMessage =>
      'आपकी चैट इस फ़ोन पर रहेंगी। Supabase प्रोजेक्ट भी सेव रहेगा, इसलिए दोबारा लॉग इन के लिए सिर्फ़ पासवर्ड चाहिए।';

  @override
  String get cloudDisconnect => 'प्रोजेक्ट हटाएँ';

  @override
  String get cloudDisconnectMessage =>
      'यह फ़ोन प्रोजेक्ट को भूल जाएगा। आपका बैकअप और फ़ोन की हर चीज़ बनी रहेगी।';

  @override
  String get cloudCancel => 'रद्द करें';

  @override
  String get cloudDelete => 'हटाएँ';

  @override
  String cloudMassDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'बैकअप से $count आइटम हटाएँ?',
      one: 'बैकअप से 1 आइटम हटाएँ?',
    );
    return '$_temp0';
  }

  @override
  String get cloudMassDeleteMessage =>
      'ये इस फ़ोन से पहले ही हट चुके हैं। इसके बाद इन्हें वापस नहीं लाया जा सकता।';

  @override
  String get cloudOtherAccountTitle => 'दूसरा खाता';

  @override
  String get cloudOtherAccountMessage =>
      'इस फ़ोन का बैकअप किसी और खाते में था। जारी रखने पर इस फ़ोन की हर चीज़ अभी इस्तेमाल किए खाते में जुड़ जाएगी।';

  @override
  String get cloudUnlock => 'खोलें';

  @override
  String get cloudOldPassword => 'पुराना पासवर्ड';

  @override
  String get cloudReplaceKeys => 'नई कुंजियों से शुरू करें';

  @override
  String get cloudReplaceKeysMessage =>
      'पुराने पासवर्ड से बैकअप में सेव API कुंजियाँ हट जाएँगी। इस फ़ोन की कुंजियाँ फिर से सेव होंगी।';

  @override
  String get cloudStepChats => 'चैट';

  @override
  String get cloudStepCode => 'Code सेशन';

  @override
  String get cloudStepDocuments => 'दस्तावेज़';

  @override
  String get cloudStepFiles => 'फ़ाइलें';

  @override
  String get cloudStepSettings => 'सेटिंग';

  @override
  String get cloudStepOther => 'बाकी सब';

  @override
  String get cloudErrorUrl => 'यह Supabase प्रोजेक्ट का पता नहीं है।';

  @override
  String get cloudErrorKey =>
      'यह कुंजी इस प्रोजेक्ट की नहीं है। पब्लिशेबल की इस्तेमाल करें।';

  @override
  String get cloudErrorSecretKey =>
      'यह सीक्रेट की है। इससे आपके प्रोजेक्ट पर पूरा नियंत्रण मिलता है, इसलिए Blorple इसे नहीं लेता। पब्लिशेबल की इस्तेमाल करें।';

  @override
  String get cloudErrorUnreachable =>
      'आपके Supabase प्रोजेक्ट ने जवाब नहीं दिया। अपना कनेक्शन देखें।';

  @override
  String get cloudErrorBlocked =>
      'सख़्त ऑफ़लाइन मोड इसे रोक रहा है। इसे प्राइवेसी और नेटवर्क में बंद करें।';

  @override
  String get cloudErrorPaused =>
      'आपका Supabase प्रोजेक्ट रुका हुआ है। इसे Supabase डैशबोर्ड में फिर से चालू करें।';

  @override
  String get cloudErrorSetup =>
      'Blorple की टेबल नहीं मिलीं। अपने प्रोजेक्ट में SQL चलाएँ, फिर कोशिश करें।';

  @override
  String get cloudErrorUpdate =>
      'यह बैकअप नए वर्शन से बना है। Blorple अपडेट करें।';

  @override
  String get cloudErrorToken =>
      'Supabase ने यह टोकन नहीं माना। इसे इस प्रोजेक्ट के डेटाबेस, ऑथ सेटिंग और API कुंजियों की अनुमति चाहिए।';

  @override
  String get cloudErrorPassword => 'ईमेल या पासवर्ड गलत है।';

  @override
  String get cloudErrorEmailTaken => 'इस ईमेल का खाता पहले से है। लॉग इन करें।';

  @override
  String get cloudErrorEmail => 'ईमेल पता जाँचें।';

  @override
  String get cloudErrorConfirm =>
      'पहले अपना ईमेल पुष्ट करें, फिर लॉग इन करें। इसे छोड़ने के लिए प्रोजेक्ट की ऑथ सेटिंग में “Confirm email” बंद करें।';

  @override
  String get cloudErrorWeak => 'थोड़ा लंबा पासवर्ड चुनें।';

  @override
  String get cloudErrorSignups => 'प्रोजेक्ट की ऑथ सेटिंग में साइन अप बंद है।';

  @override
  String get cloudErrorSession => 'कृपया फिर से लॉग इन करें।';

  @override
  String get cloudErrorFull => 'आपके Supabase प्रोजेक्ट में जगह नहीं बची।';

  @override
  String get cloudErrorRate =>
      'Supabase व्यस्त है। Blorple थोड़ी देर में फिर कोशिश करेगा।';

  @override
  String get cloudErrorVault => 'ये कुंजियाँ पुराने पासवर्ड से बंद हैं।';

  @override
  String get cloudErrorMassDelete =>
      'इस फ़ोन से कई चीज़ें हट गई हैं। बैकअप से अभी कुछ नहीं हटाया गया।';

  @override
  String get cloudErrorServer =>
      'आपके Supabase प्रोजेक्ट में कुछ गड़बड़ हुई। जानकारी एरर लॉग और Supabase में है।';

  @override
  String get showPassword => 'दिखाएँ';

  @override
  String get hidePassword => 'छिपाएँ';

  @override
  String get connectorsSheetTitle => 'कनेक्टर';

  @override
  String get connectorsAdd => 'जोड़ें';

  @override
  String get connectorsOffline => 'सख़्त ऑफ़लाइन चालू है।';

  @override
  String get connectorOther => 'कोई और MCP सर्वर';

  @override
  String get connectorSignIn => 'साइन इन करें';

  @override
  String get connectorSignOut => 'साइन आउट करें';

  @override
  String get connectorConnect => 'कनेक्ट करें';

  @override
  String get connectorDismiss => 'हटाएं';

  @override
  String get connectorGetToken => 'टोकन लें';

  @override
  String get connectorReads => 'बिना पूछे पढ़ें';

  @override
  String connectorNeedsSignIn(String name) {
    return '$name में साइन इन करना होगा';
  }

  @override
  String connectorNotConnected(String name) {
    return '$name कनेक्ट नहीं है';
  }

  @override
  String connectorToolCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count टूल',
      one: '1 टूल',
    );
    return '$_temp0';
  }

  @override
  String get connectorsConnectService => 'सेवा कनेक्ट करें';

  @override
  String get connectorFolders => 'फ़ोन के फ़ोल्डर';

  @override
  String get connectorFolderAdd => 'फ़ोन फ़ोल्डर';

  @override
  String get connectorFolderRemove => 'फ़ोल्डर हटाएँ';

  @override
  String get connectorFolderMissing => 'नहीं मिला';

  @override
  String get mcpProgramTitle => 'डिवाइस पर प्रोग्राम';

  @override
  String get mcpProgramCommand => 'कमांड या JSON कॉन्फ़िग';

  @override
  String get mcpProgramName => 'नाम';

  @override
  String get mcpProgramVariables => 'वेरिएबल';

  @override
  String get mcpProgramDevice => 'डिवाइस';

  @override
  String get mcpProgramReview => 'जाँचें';

  @override
  String get mcpProgramRemove => 'हटाएँ';

  @override
  String get mcpProgramBack => 'वापस';

  @override
  String get mcpProgramRun => 'मंज़ूर करके चलाएँ';

  @override
  String get mcpProgramStarting => 'शुरू हो रहा है…';

  @override
  String get mcpProgramDone => 'हो गया';

  @override
  String get mcpProgramPair => 'डिवाइस कनेक्ट करें';

  @override
  String get mcpProgramNeedsDevice =>
      'इसके लिए Code में Termux या कंप्यूटर कनेक्ट होना चाहिए।';

  @override
  String mcpProgramRunTitle(String device) {
    return 'इसे $device पर चलाएँ?';
  }

  @override
  String mcpProgramWarning(String device) {
    return 'यह $device पर आपके यूज़र के तौर पर फ़ाइलें पढ़ सकता है और ऑनलाइन जा सकता है। सिर्फ़ भरोसेमंद प्रोग्राम चलाएँ।';
  }

  @override
  String get usageTitle => 'उपयोग';

  @override
  String get usageRefresh => 'उपयोग रीफ़्रेश करें';

  @override
  String get usageLimitsTab => 'सीमाएँ';

  @override
  String get usageModelsTab => 'मॉडल के अनुसार';

  @override
  String get usageNoDevice => 'कोई डिवाइस कनेक्ट नहीं है';

  @override
  String get usageConnectDevice => 'डिवाइस कनेक्ट करें';

  @override
  String get usageNoAgents => 'इस डिवाइस पर कोई कोडिंग एजेंट नहीं है';

  @override
  String get usageNoTokens => 'इस अवधि में कोई टोकन उपयोग नहीं हुआ';

  @override
  String get usageToday => 'आज';

  @override
  String usageDays(int count) {
    return '$count दिन';
  }

  @override
  String usageHours(int count) {
    return '$count घंटे';
  }

  @override
  String get usageDaily => 'दैनिक';

  @override
  String get usageWeekly => 'साप्ताहिक';

  @override
  String get usageMonthly => 'मासिक';

  @override
  String get usageLimit => 'सीमा';

  @override
  String usageLeft(int percent) {
    return '$percent% बाकी';
  }

  @override
  String usageResetsIn(String time) {
    return '$time में रीसेट होगा';
  }

  @override
  String get usageHasReset => 'रीसेट हो चुका है। देखने के लिए रीफ़्रेश करें।';

  @override
  String usageChecked(String time) {
    return 'जाँचा गया: $time';
  }

  @override
  String get usageJustNow => 'अभी';

  @override
  String usageAgo(String time) {
    return '$time पहले';
  }

  @override
  String usageSpanDaysHours(int days, int hours) {
    return '$days दिन $hours घं';
  }

  @override
  String usageSpanDays(int days) {
    return '$days दिन';
  }

  @override
  String usageSpanHoursMinutes(int hours, int minutes) {
    return '$hours घं $minutes मि';
  }

  @override
  String usageSpanHours(int hours) {
    return '$hours घं';
  }

  @override
  String usageSpanMinutes(int minutes) {
    return '$minutes मि';
  }

  @override
  String usageTokens(String count) {
    return '$count टोकन';
  }

  @override
  String usageInput(String count) {
    return '$count इनपुट';
  }

  @override
  String usageOutput(String count) {
    return '$count आउटपुट';
  }

  @override
  String usageCached(String count) {
    return '$count कैश';
  }

  @override
  String get usageNoPlan => 'इस साइन-इन पर कोई प्लान सीमा नहीं है';

  @override
  String get usageNotReported => 'सीमाएँ नहीं बताता';

  @override
  String get usageSignIn => 'सीमाएँ देखने के लिए इस एजेंट में साइन इन करें';

  @override
  String usageNoModelCounts(String name) {
    return '$name मॉडल के अनुसार टोकन नहीं बताता';
  }

  @override
  String get usageStrictOffline =>
      'सख़्त ऑफ़लाइन मोड चालू है, इसलिए सीमाएँ नहीं जाँची गईं';

  @override
  String usageUnreachable(String name) {
    return '$name से कनेक्ट नहीं हो सका';
  }

  @override
  String get usageUpdateBridge => 'उपयोग देखने के लिए ब्रिज अपडेट करें';

  @override
  String get serverAllowedDevices => 'अनुमति वाले डिवाइस';

  @override
  String get connectDeviceTitle => 'डिवाइस कनेक्ट करें';

  @override
  String get connectDeviceScanHint =>
      'दूसरे डिवाइस के ब्राउज़र में चैट करने के लिए स्कैन करें';

  @override
  String get connectDeviceNotEncrypted =>
      'आपके नेटवर्क पर ट्रैफ़िक एन्क्रिप्ट नहीं होता';

  @override
  String get connectDeviceQrLabel => 'पते और कुंजी वाला QR कोड';

  @override
  String get connectDeviceAddress => 'पता';

  @override
  String get connectDeviceKey => 'API कुंजी';

  @override
  String get connectDeviceVariables => 'वेरिएबल';

  @override
  String get connectDeviceCopySettings => 'सेटिंग कॉपी करें';

  @override
  String get connectDeviceCopied => 'कॉपी हो गया';

  @override
  String get connectDeviceRecent => 'हाल के डिवाइस';

  @override
  String get connectDeviceBlocked => 'ब्लॉक किया गया';

  @override
  String get connectDeviceNoNetwork => 'पहले वाई-फ़ाई से कनेक्ट करें';

  @override
  String get replySettingsTitle => 'उत्तर सेटिंग्स';

  @override
  String get replySettingsAdvanced => 'उन्नत';

  @override
  String get replySettingsReset => 'रीसेट';

  @override
  String get replySettingsMinP => 'Min-P';

  @override
  String get replySettingsTopK => 'Top-K';

  @override
  String get replySettingsRepeatPenalty => 'दोहराव दंड';

  @override
  String get replySettingsPresencePenalty => 'उपस्थिति दंड';

  @override
  String get replySettingsFrequencyPenalty => 'आवृत्ति दंड';

  @override
  String get replySettingsSeed => 'सीड';

  @override
  String get replySettingsMaxTokens => 'अधिकतम टोकन';

  @override
  String get replySettingsApply => 'लागू करें';

  @override
  String get chatTemplateLabel => 'चैट टेम्पलेट';

  @override
  String get chatTemplateFromFile => 'फ़ाइल से';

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
  String get chatTemplatePlain => 'सादा पूर्णता';

  @override
  String get chatTemplateOverrideWarning =>
      'गलत टेम्पलेट से उत्तर खराब हो सकते हैं।';

  @override
  String get lorebooksTitle => 'लोरबुक';

  @override
  String get lorebooksEmpty => 'अभी कोई लोरबुक नहीं है';

  @override
  String get lorebooksCreate => 'लोरबुक बनाएँ';

  @override
  String get lorebooksImport => 'लोरबुक आयात करें';

  @override
  String get lorebooksEdit => 'लोरबुक संपादित करें';

  @override
  String get lorebooksDelete => 'लोरबुक हटाएँ';

  @override
  String get lorebooksDeleteTitle => 'लोरबुक हटाएँ?';

  @override
  String lorebooksDeleteMessage(String name) {
    return '\"$name\" और उसकी सभी प्रविष्टियाँ हटाएँ?';
  }

  @override
  String get lorebooksNameLabel => 'नाम';

  @override
  String get lorebooksScanDepth => 'स्कैन गहराई';

  @override
  String get lorebooksBudgetPercent => 'टोकन बजट';

  @override
  String get lorebooksRecursive => 'पुनरावर्ती स्कैन';

  @override
  String lorebooksEntryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count प्रविष्टियाँ',
      one: '1 प्रविष्टि',
    );
    return '$_temp0';
  }

  @override
  String get lorebooksEntriesEmpty => 'अभी कोई प्रविष्टि नहीं है';

  @override
  String get lorebooksAddEntry => 'प्रविष्टि जोड़ें';

  @override
  String get lorebooksEditEntry => 'प्रविष्टि संपादित करें';

  @override
  String get lorebooksDeleteEntryTitle => 'प्रविष्टि हटाएँ?';

  @override
  String get lorebooksDeleteEntryMessage =>
      'क्या इस लोरबुक प्रविष्टि को हटाना है?';

  @override
  String get lorebooksEntryKeys => 'कुंजियाँ';

  @override
  String get lorebooksEntryContent => 'पाठ';

  @override
  String get lorebooksEntryConstant => 'हमेशा चालू';

  @override
  String get lorebooksEntryOrder => 'क्रम';

  @override
  String get lorebooksEntryTitle => 'शीर्षक';

  @override
  String get lorebooksEntrySecondaryKeys => 'द्वितीयक कुंजियाँ';

  @override
  String get lorebooksEntrySelectiveLogic => 'द्वितीयक तर्क';

  @override
  String get lorebooksEntryCaseSensitive => 'अक्षर-संवेदी';

  @override
  String get lorebooksEntryMatchWholeWords => 'पूरे शब्द मिलाएँ';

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
    return '\"$name\" आयात किया गया';
  }

  @override
  String get lorebooksLinkedSection => 'जुड़ी हुई लोरबुक';

  @override
  String get lorebooksManage => 'लोरबुक प्रबंधित करें';

  @override
  String get lorebooksSave => 'सहेजें';

  @override
  String get lorebooksDeleteAction => 'हटाएँ';

  @override
  String get ragSearchOptionsTitle => 'खोज विकल्प';

  @override
  String get ragSearchSourcesLabel => 'खोज स्रोत';

  @override
  String get ragSourceDocuments => 'दस्तावेज़';

  @override
  String get ragSourceMemories => 'स्मृतियाँ';

  @override
  String get ragSourceBoth => 'दोनों';

  @override
  String get ragQueryRewriteTitle => 'क्वेरी पुनर्लेखन';

  @override
  String get ragHydeTitle => 'काल्पनिक उत्तर (HyDE)';

  @override
  String get ragListwiseRerankTitle => 'सूची-आधारित पुनर्रैंकिंग';

  @override
  String get ragReindexDocuments => 'दस्तावेज़ फिर से इंडेक्स करें';

  @override
  String get ragReindexDocument => 'फिर से इंडेक्स करें';

  @override
  String ragReindexDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count दस्तावेज़ फिर से इंडेक्स हुए',
      one: '1 दस्तावेज़ फिर से इंडेक्स हुआ',
      zero: 'सभी दस्तावेज़ अद्यतन हैं',
    );
    return '$_temp0';
  }

  @override
  String get ragNeedsReview => 'समीक्षा आवश्यक';

  @override
  String get ragOcrConfidenceSection => 'पृष्ठ OCR विश्वास स्तर';

  @override
  String ragOcrPageConfidence(int page, int percent) {
    return 'पृष्ठ $page: $percent%';
  }

  @override
  String get ragOcrConfidenceUnavailable =>
      'प्रति-पृष्ठ OCR विश्वास स्तर उपलब्ध नहीं था।';

  @override
  String ragPagesWithoutTextCount(int count) {
    return '$count बिना टेक्स्ट';
  }

  @override
  String get personaGreeting => 'अभिवादन';

  @override
  String get characterCardTooLarge => 'यह कार्ड 8 MB से बड़ा है।';

  @override
  String get characterCardNotInPicture =>
      'इस चित्र में कोई पात्र नहीं है। स्क्रीनशॉट या छोटी की गई प्रति नहीं, मूल PNG चुनें।';

  @override
  String get characterCardNotACard => 'यह फ़ाइल कैरेक्टर कार्ड नहीं है।';

  @override
  String get characterCardNoName => 'इस कार्ड में पात्र का नाम नहीं है।';

  @override
  String ragPagesWithoutText(String pages) {
    return 'बिना टेक्स्ट वाले पृष्ठ: $pages';
  }

  @override
  String get ragIndexingCancelled => 'दस्तावेज़ इंडेक्सिंग रद्द की गई।';

  @override
  String get ragFileAdded =>
      'फ़ाइल जोड़ी गई। खुली चैट एक प्रोजेक्ट में है। वहाँ इस्तेमाल करने के लिए प्रोजेक्ट में “फ़ाइल लिंक करें” पर टैप करें।';

  @override
  String get ragFileAddedToProject =>
      'फ़ाइल जोड़ी गई। इस प्रोजेक्ट की नई चैट इसका इस्तेमाल करेंगी।';

  @override
  String get ragFileAddedToChat =>
      'फ़ाइल जोड़ी गई। खुली चैट इसका उपयोग करती है।';

  @override
  String get ragCancelIndexing => 'रद्द करें';

  @override
  String get ragEditMemoryTitle => 'स्मृति संपादित करें';

  @override
  String get ragSaveChanges => 'सहेजें';

  @override
  String get replyVersionPrevious => 'पिछला संस्करण';

  @override
  String get replyVersionNext => 'अगला संस्करण';

  @override
  String replyVersionCounter(int current, int total) {
    return 'संस्करण $current / $total';
  }

  @override
  String get replyRegenerate => 'फिर से बनाएँ';

  @override
  String get replyDeleteVersion => 'यह संस्करण हटाएँ';

  @override
  String get replyMoreActions => 'जवाब के अन्य विकल्प';

  @override
  String get temporaryChat => 'अस्थायी चैट';

  @override
  String get temporaryChatBadge => 'अस्थायी';

  @override
  String get temporaryChatTurnOff => 'अस्थायी चैट बंद करें';

  @override
  String get temporaryChatEmptyHint => 'इतिहास या मेमोरी में सहेजा नहीं जाता।';

  @override
  String get temporaryChatKeep => 'चैट सहेजें';

  @override
  String get temporaryChatLeaveTitle => 'अस्थायी चैट छोड़ें?';

  @override
  String get temporaryChatLeaveBody =>
      'यह चैट सहेजी नहीं गई है। इसे इतिहास में रखें या हटा दें?';

  @override
  String get temporaryChatDelete => 'हटाएँ';

  @override
  String get modelFitFilterChip => 'आपके फ़ोन के लिए उपयुक्त';

  @override
  String get modelFitSortOption => 'आपके फ़ोन के लिए उपयुक्त';

  @override
  String get modelFitBadgeFits => 'उपयुक्त (अनुमान)';

  @override
  String get modelFitBadgeTight => 'कसा हुआ (अनुमान)';

  @override
  String get modelFitBadgeTooLarge => 'बहुत बड़ा (अनुमान)';

  @override
  String get modelFitBadgeUnknown => 'अज्ञात';

  @override
  String get modelFitEstimateNote =>
      'फ़ाइल के आकार और फ़ोन की RAM के आधार पर अनुमान।';

  @override
  String get storageTitle => 'स्टोरेज';

  @override
  String get storageFreeSpace => 'खाली स्थान';

  @override
  String get storageFreeSpaceUnknown => 'अज्ञात';

  @override
  String get storageModelsUsed => 'मॉडल';

  @override
  String get storageLeftoversSection => 'बचे हुए अधूरे डाउनलोड';

  @override
  String get storageInstalledSection => 'इंस्टॉल किए गए मॉडल';

  @override
  String get storageNoModels => 'कोई मॉडल संग्रहीत नहीं है';

  @override
  String get storageQuantUnknown => 'अज्ञात क्वांटाइज़ेशन';

  @override
  String get storageVerified => 'सत्यापित';

  @override
  String get storageHashAvailable => 'जाँचा नहीं गया';

  @override
  String get storageNoHashKnown => 'कोई हैश ज्ञात नहीं';

  @override
  String get storageChecksumMismatch => 'चेकसम मेल नहीं खाता';

  @override
  String get storageVerifyFile => 'फ़ाइल सत्यापित करें';

  @override
  String get storageVerifying => 'सत्यापित किया जा रहा है…';

  @override
  String get storageVerifyPassed => 'SHA-256 सत्यापित';

  @override
  String get storageVerifyFailed =>
      'SHA-256 मेल नहीं खाया — फ़ाइल अधूरी या ख़राब हो सकती है';

  @override
  String get storageVerifyNoHash =>
      'इस फ़ाइल के लिए कोई विश्वसनीय SHA-256 हैश ज्ञात नहीं है';

  @override
  String storageVerifyError(String error) {
    return 'सत्यापन विफल रहा: $error';
  }

  @override
  String storageDeleteModelTitle(String name) {
    return '$name हटाएँ?';
  }

  @override
  String storageDeleteModelBody(String size) {
    return 'डिवाइस स्टोरेज से $size हटाता है।';
  }

  @override
  String get storageDeleteLeftoverTitle => 'अधूरी फ़ाइल हटाएँ?';

  @override
  String storageDeleteLeftoverBody(String name, String size) {
    return 'बची हुई फ़ाइल $name ($size) हटाता है।';
  }

  @override
  String get storageDeleteAllLeftovers => 'सब साफ़ करें';

  @override
  String get storageDeleteAllLeftoversTitle =>
      'सभी बची हुई अधूरी फ़ाइलें हटाएँ?';

  @override
  String storageDeleteAllLeftoversBody(int count, String size) {
    return '$count बची हुई अधूरी फ़ाइलें ($size) हटाता है।';
  }

  @override
  String get storageDeleteAction => 'हटाएँ';

  @override
  String storageDeletedMessage(String name) {
    return '$name हटाया गया';
  }

  @override
  String get abiUnsupportedTitle => 'ऑन-डिवाइस मॉडल उपलब्ध नहीं';

  @override
  String abiUnsupportedBody(String abi) {
    return 'इस फ़ोन ($abi) में ऑन-डिवाइस मॉडल रनटाइम नहीं है। इसके बजाय Ollama या OpenAI-संगत सर्वर जैसे रिमोट प्रोवाइडर का उपयोग करें।';
  }

  @override
  String get abiOpenProvidersAction => 'प्रोवाइडर खोलें';

  @override
  String get ollamaTreatAsVisionTitle => 'विज़न मॉडल मानें';

  @override
  String get ollamaVisionSetByYou => 'आपके द्वारा सेट';

  @override
  String get ollamaVisionSetByYouNotice =>
      'विज़न आपके द्वारा सक्षम किया गया है (Ollama द्वारा सत्यापित नहीं)।';

  @override
  String get ollamaVisionBadge => 'विज़न · आपके द्वारा सेट';

  @override
  String get ragIndexAgain => 'फिर से इंडेक्स करें';

  @override
  String ragDocumentsNeedReindex(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count दस्तावेज़ों को फिर से इंडेक्स करना होगा',
      one: '1 दस्तावेज़ को फिर से इंडेक्स करना होगा',
    );
    return '$_temp0';
  }

  @override
  String get ragEmbedderMissingNotice =>
      'एम्बेडिंग मॉडल इंस्टॉल नहीं है। डाउनलोड होने तक कीवर्ड से खोज की जा रही है।';

  @override
  String ragEmbedderBrokenNotice(String error) {
    return 'एम्बेडिंग मॉडल चल नहीं सका ($error)। इसके बजाय कीवर्ड से खोज की जा रही है।';
  }

  @override
  String get ragConnectionsTitle => 'कनेक्शन';

  @override
  String ragConnectionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count कनेक्शन',
      one: '1 कनेक्शन',
    );
    return '$_temp0';
  }

  @override
  String ragConnectionsFull(int count) {
    return '$count कनेक्शन (सीमा पूरी)';
  }

  @override
  String get ragConnectionsWaiting => 'अगले जवाब के बाद शुरू होगा';

  @override
  String get ragConnectionsNeedModel => 'इस डिवाइस पर मौजूद चैट मॉडल चाहिए';

  @override
  String get voiceTitle => 'आवाज़';

  @override
  String get voiceReadRepliesAloud => 'जवाब ज़ोर से पढ़ें';

  @override
  String get voicePickerLabel => 'आवाज़';

  @override
  String get voiceAutomatic => 'स्वचालित';

  @override
  String get voiceNeedsInternet => 'इंटरनेट आवश्यक है';

  @override
  String get voiceNeuralGroup => 'न्यूरल आवाज़ें';

  @override
  String get voiceSpeedLabel => 'गति';

  @override
  String get voiceListen => 'सुनें';

  @override
  String get voiceStop => 'रोकें';

  @override
  String get voiceReadAloudTooltip => 'ज़ोर से पढ़ें';

  @override
  String get voiceStopReadingTooltip => 'पढ़ना रोकें';

  @override
  String get voiceSampleSentence =>
      'Blorple जवाबों को इस तरह ज़ोर से पढ़ता है।';

  @override
  String get providerInputPriceLabel =>
      'प्रति 10 लाख इनपुट टोकन कीमत (USD, वैकल्पिक)';

  @override
  String get providerOutputPriceLabel =>
      'प्रति 10 लाख आउटपुट टोकन कीमत (USD, वैकल्पिक)';

  @override
  String get providerPriceInvalidError => 'मान्य गैर-ऋणात्मक कीमत दर्ज करें।';

  @override
  String get usageRemoteProviders => 'रिमोट प्रोवाइडर';

  @override
  String get usageMonthLabel => 'महीना';

  @override
  String usageTokensInOut(String input, String output) {
    return '$input इन · $output आउट';
  }

  @override
  String usageAboutCost(String amount) {
    return 'लगभग $amount';
  }

  @override
  String usageRepliesWithoutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count जवाब बिना गिनती के',
      one: '1 जवाब बिना गिनती के',
    );
    return '$_temp0';
  }

  @override
  String get usageClearAction => 'साफ़ करें';

  @override
  String get usageClearTitle => 'रिमोट उपयोग साफ़ करें?';

  @override
  String get usageClearBody =>
      'इस फ़ोन से रिमोट प्रोवाइडर की दर्ज टोकन गिनती और लागत हटाता है।';

  @override
  String get audioWorkspace => 'ऑडियो वर्कस्पेस';

  @override
  String get audioSource => 'रिकॉर्डिंग';

  @override
  String get audioRecord => 'रिकॉर्ड करें';

  @override
  String get audioUpload => 'फ़ाइल चुनें';

  @override
  String get audioResume => 'फिर शुरू करें';

  @override
  String get audioPause => 'रोकें';

  @override
  String get audioPlay => 'चलाएँ';

  @override
  String get audioStopSave => 'रोकें और सहेजें';

  @override
  String get audioDiscard => 'रद्द करें और हटाएँ';

  @override
  String get audioRename => 'नाम बदलें';

  @override
  String get audioReplace => 'दूसरा चुनें';

  @override
  String get transcribe => 'लिखित रूप दें';

  @override
  String get transcriptLanguage => 'बोली जाने वाली भाषा';

  @override
  String get transcriptLanguageAuto => 'अपने आप पहचानें';

  @override
  String get transcriptModel => 'वाक् मॉडल';

  @override
  String get transcriptModelSetup => 'वाक् मॉडल डाउनलोड करें';

  @override
  String transcriptModelWhy(String model) {
    return '$model इसी फ़ोन पर आवाज़ को टेक्स्ट में बदलता है। रिकॉर्डिंग कभी अपलोड नहीं होती।';
  }

  @override
  String get transcripts => 'ट्रांसक्रिप्ट';

  @override
  String get transcriptGone => 'यह ट्रांसक्रिप्ट हटा दी गई है।';

  @override
  String get transcriptReading => 'रिकॉर्डिंग पढ़ी जा रही है';

  @override
  String transcriptProgress(String done, String total) {
    return '$total में से $done';
  }

  @override
  String transcriptStoppedAt(String time) {
    return '$time पर रुका';
  }

  @override
  String get transcriptContinue => 'जारी रखें';

  @override
  String get transcriptBusy => 'दूसरी रिकॉर्डिंग का ट्रांसक्रिप्ट बन रहा है।';

  @override
  String get transcriptProblemMissing =>
      'रिकॉर्डिंग अब इस फ़ोन पर नहीं है। टेक्स्ट बना रहेगा।';

  @override
  String get transcriptProblemNoSound => 'इस फ़ाइल में आवाज़ नहीं है।';

  @override
  String get transcriptProblemUnsupported =>
      'यह फ़ोन इस तरह की ऑडियो फ़ाइल नहीं पढ़ सकता।';

  @override
  String get transcriptProblemTooLong =>
      'रिकॉर्डिंग अधिकतम 4 घंटे की हो सकती है।';

  @override
  String get transcriptProblemBroken => 'यह ऑडियो फ़ाइल खराब है।';

  @override
  String get transcriptProblemNoSpeech =>
      'इस रिकॉर्डिंग में कोई बोली नहीं मिली।';

  @override
  String get transcriptProblemNoModel => 'वाक् मॉडल इस फ़ोन पर नहीं है।';

  @override
  String get transcriptProblemReplyRunning =>
      'चैट का जवाब पूरा होने दें, फिर जारी रखें।';

  @override
  String get transcriptProblemLowMemory =>
      'इस वाक् मॉडल के लिए पर्याप्त खाली मेमोरी नहीं है। दूसरे ऐप बंद करें या छोटा मॉडल चुनें।';

  @override
  String get transcriptProblemEngine =>
      'वाक् मॉडल विफल हुआ। अब तक पढ़ा गया हिस्सा सुरक्षित है।';

  @override
  String get transcriptNotUnderstood => 'समझ नहीं आया';

  @override
  String get transcriptSpeakerChange => 'बोलने वाला बदला (अनुमान)';

  @override
  String get transcriptGuessSpeakers => 'बोलने वाले के बदलाव का अनुमान';

  @override
  String get transcriptHideSpeakers => 'बोलने वाले के बदलाव छिपाएँ';

  @override
  String get transcriptSearch => 'टेक्स्ट में खोजें';

  @override
  String get transcriptEdit => 'टेक्स्ट संपादित करें';

  @override
  String get transcriptEditDone => 'संपादन समाप्त करें';

  @override
  String get transcriptMore => 'और';

  @override
  String get transcriptCopy => 'कॉपी करें';

  @override
  String get transcriptCopied => 'कॉपी हो गया';

  @override
  String get transcriptShare => 'साझा करें';

  @override
  String get transcriptSaveFile => 'फ़ाइल के रूप में सहेजें';

  @override
  String get transcriptFormatText => 'टेक्स्ट';

  @override
  String get transcriptFormatSubtitles => 'सबटाइटल (SRT)';

  @override
  String get transcriptAgain => 'फिर से ट्रांसक्राइब करें';

  @override
  String get transcriptAgainMessage =>
      'टेक्स्ट फिर से लिखा जाएगा और आपके बदलाव खो जाएँगे।';

  @override
  String get transcriptDelete => 'हटाएँ';

  @override
  String get transcriptDeleteMessage =>
      'टेक्स्ट और रिकॉर्डिंग इस फ़ोन से हटा दी जाएँगी।';

  @override
  String get transcriptDeleteKnowledge => 'क्या इसे नॉलेज बेस से भी हटाएँ?';

  @override
  String get transcriptKeep => 'रखें';

  @override
  String get transcriptNotes => 'नोट्स';

  @override
  String get transcriptNotesCreate => 'नोट्स बनाएँ';

  @override
  String get transcriptNotesAgain => 'नोट्स फिर से लिखें';

  @override
  String get transcriptNotesActions => 'करने के काम';

  @override
  String transcriptNotesPart(int part, int parts) {
    return 'नोट्स लिखे जा रहे हैं, भाग $part/$parts';
  }

  @override
  String get transcriptNotesFailed => 'नोट्स नहीं लिखे जा सके।';

  @override
  String get transcriptNotesNoModel => 'पहले चैट मॉडल चुनें।';

  @override
  String transcriptNotesRemote(String model) {
    return 'टेक्स्ट $model को भेजें?';
  }

  @override
  String get transcriptNotesRemoteMessage =>
      'यह मॉडल इस फ़ोन पर नहीं चलता। पूरी ट्रांसक्रिप्ट फ़ोन से बाहर जाएगी।';

  @override
  String get transcriptNotesSend => 'भेजें';

  @override
  String get transcriptKnowledgeAdd => 'नॉलेज में जोड़ें';

  @override
  String get transcriptKnowledgeUpdate => 'नॉलेज में अपडेट करें';

  @override
  String get transcriptKnowledgeAdded => 'नॉलेज बेस में जोड़ दिया गया';

  @override
  String get transcriptBack10 => '10 सेकंड पीछे';

  @override
  String get transcriptForward10 => '10 सेकंड आगे';

  @override
  String transcriptOpenAt(String time) {
    return 'रिकॉर्डिंग $time पर खोलें';
  }

  @override
  String get transcriptSave => 'सहेजें';

  @override
  String get computersTitle => 'कंप्यूटर';

  @override
  String get computersEmpty => 'अभी कोई कंप्यूटर नहीं';

  @override
  String get computersEmptyHint =>
      'अपने कंप्यूटर पर “blorple share-models” चलाएँ और उसका कोड स्कैन करें';

  @override
  String get computersScan => 'कोड स्कैन करें';

  @override
  String get computersPaste => 'लिंक पेस्ट करें';

  @override
  String get computersFind => 'इस नेटवर्क पर खोजें';

  @override
  String get computersStop => 'रोकें';

  @override
  String get computersFound => 'इस नेटवर्क पर';

  @override
  String get computersNoneFound => 'कोई मॉडल सर्वर नहीं मिला';

  @override
  String get computersConnected => 'कनेक्टेड';

  @override
  String get computersUnreachable => 'संपर्क नहीं हो पा रहा';

  @override
  String get computersPairAgain => 'फिर से पेयर करें';

  @override
  String get computersPair => 'पेयर करें';

  @override
  String get computersPaired => 'पेयर किया गया';

  @override
  String get computersNoCode => 'इस फ़ोटो में कोई QR कोड नहीं है';

  @override
  String get computersWrongCode => 'यह किसी कंप्यूटर का कोड नहीं है';

  @override
  String get computersOtherCode => 'यह कोड किसी दूसरे कंप्यूटर का है';

  @override
  String get computersLink => 'लिंक';

  @override
  String computersEncrypted(String fingerprint) {
    return 'एन्क्रिप्टेड · $fingerprint';
  }

  @override
  String get computersNotEncrypted =>
      'एन्क्रिप्टेड नहीं: इस नेटवर्क पर दूसरे लोग आपके संदेश पढ़ सकते हैं';

  @override
  String computersModelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count मॉडल',
      zero: 'कोई मॉडल नहीं',
    );
    return '$_temp0';
  }

  @override
  String get computersName => 'नाम';

  @override
  String get computersFallback => 'अगर वह जवाब न दे';

  @override
  String get computersFallbackNone => 'संदेश दिखाएँ';

  @override
  String get computersVision => 'चित्र समझने का समर्थन';

  @override
  String get computersTools => 'टूल का समर्थन';

  @override
  String get computersRemove => 'हटाएँ';

  @override
  String computersRemoveTitle(String name) {
    return '$name को हटाएँ?';
  }

  @override
  String get computersRemoveBody =>
      'इससे इस फ़ोन से उसकी कुंजी मिट जाएगी। दोबारा इस्तेमाल के लिए फिर से पेयर करें।';

  @override
  String computersAnsweredHere(String computer, String model) {
    return '$computer उपलब्ध नहीं था। इस फ़ोन पर $model ने जवाब दिया।';
  }

  @override
  String get computersConnect => 'कनेक्ट करें';

  @override
  String get computersRefused =>
      'अस्वीकार किया गया। इस कंप्यूटर से नया कोड लें।';

  @override
  String get computersRetry => 'फिर कोशिश करें';

  @override
  String get settingsCopy => 'कॉपी करें';

  @override
  String get settingsNone => 'कोई नहीं';

  @override
  String settingsErrorPrefix(String error) {
    return 'त्रुटि: $error';
  }

  @override
  String get settingsProvidersTitle => 'प्रोवाइडर';

  @override
  String get settingsProvidersAddTooltip => 'प्रोवाइडर जोड़ें';

  @override
  String get settingsProvidersRefreshTooltip => 'प्रोवाइडर रीफ़्रेश करें';

  @override
  String get settingsProvidersInvalidUrl =>
      'मान्य HTTP या HTTPS URL दर्ज करें।';

  @override
  String get settingsProvidersRemoteWarningTitle => 'रिमोट एंडपॉइंट चेतावनी';

  @override
  String settingsProvidersRemoteWarningBody(String url) {
    return 'चैट संदेश और प्रॉम्प्ट $url पर भेजे जाएँगे। तभी आगे बढ़ें जब आप इस सर्वर पर भरोसा करते हों।';
  }

  @override
  String get settingsProvidersTrustAndSave => 'भरोसा करें और सहेजें';

  @override
  String settingsProvidersOllamaUpdated(String url) {
    return 'Ollama एंडपॉइंट $url पर अपडेट हो गया';
  }

  @override
  String get settingsProvidersAddOpenAiCompatible =>
      'OpenAI-संगत प्रोवाइडर जोड़ें';

  @override
  String get settingsProvidersEditProvider => 'प्रोवाइडर संपादित करें';

  @override
  String get settingsProvidersNameLabel => 'प्रोवाइडर का नाम';

  @override
  String get settingsProvidersBaseUrlLabel => 'बेस URL';

  @override
  String get settingsProvidersApiKeyOptional => 'API कुंजी (वैकल्पिक)';

  @override
  String get settingsProvidersModelIdLabel => 'मॉडल ID';

  @override
  String get settingsProvidersContextLengthOptional =>
      'कॉन्टेक्स्ट लंबाई (वैकल्पिक)';

  @override
  String get settingsProvidersCustomHeadersOptional =>
      'कस्टम हेडर (JSON, वैकल्पिक)';

  @override
  String get settingsProvidersStreaming => 'स्ट्रीमिंग';

  @override
  String get settingsProvidersTestAndSave => 'जाँचें और सहेजें';

  @override
  String get settingsProvidersRequiredFieldsError =>
      'नाम, HTTP(S) बेस URL और मॉडल ID आवश्यक हैं।';

  @override
  String get settingsProvidersContextMinError =>
      'कॉन्टेक्स्ट लंबाई कम से कम 512 होनी चाहिए।';

  @override
  String get settingsProvidersConfirmTransferTitle =>
      'रिमोट डेटा ट्रांसफ़र की पुष्टि करें';

  @override
  String settingsProvidersConfirmTransferBody(String host) {
    return 'प्रॉम्प्ट, अटैचमेंट और मॉडल पैरामीटर $host पर भेजे जा सकते हैं। तभी आगे बढ़ें जब आप इस ऑपरेटर पर भरोसा करते हों।';
  }

  @override
  String get settingsProvidersTrustAndTest => 'भरोसा करें और जाँचें';

  @override
  String settingsProvidersModelNotReported(String modelId) {
    return 'एंडपॉइंट ने मॉडल $modelId की रिपोर्ट नहीं की।';
  }

  @override
  String settingsProvidersValidationFailed(String error) {
    return 'प्रोवाइडर सत्यापन विफल रहा: $error';
  }

  @override
  String get settingsProvidersInvalidPort =>
      'मान्य TCP पोर्ट (0-65535) दर्ज करें।';

  @override
  String get settingsProvidersExposeApiTitle => 'लोकल नेटवर्क पर API खोलें?';

  @override
  String get settingsProvidersExposeApiBody =>
      'इस नेटवर्क के अन्य डिवाइस सादे HTTP से इस पोर्ट पर Blorple तक पहुँच सकते हैं। केवल विश्वसनीय नेटवर्क पर इस्तेमाल करें और अपनी API कुंजी गोपनीय रखें।';

  @override
  String get settingsProvidersExposeWithKey => 'API कुंजी के साथ खोलें';

  @override
  String settingsProvidersLocalApiStartFailed(String error) {
    return 'लोकल API सर्वर शुरू नहीं हो सका: $error';
  }

  @override
  String settingsProvidersAgentFolderTitle(String agent) {
    return '$agent फ़ोल्डर';
  }

  @override
  String get settingsProvidersWorkingFolderLabel => 'कार्य फ़ोल्डर';

  @override
  String settingsProvidersNoModelsReported(String agent) {
    return '$agent द्वारा अभी तक कोई मॉडल रिपोर्ट नहीं किया गया।';
  }

  @override
  String settingsProvidersConnectedCount(int count) {
    return 'कनेक्टेड ($count)';
  }

  @override
  String settingsProvidersNotConnectedCount(int count) {
    return 'कनेक्ट नहीं ($count)';
  }

  @override
  String get settingsProvidersCodingAgents => 'कोडिंग एजेंट';

  @override
  String get settingsProvidersLoadingAgents => 'कोडिंग एजेंट लोड हो रहे हैं';

  @override
  String get settingsProvidersOpenAiCompatible => 'OpenAI-संगत';

  @override
  String get settingsProvidersDeleteTooltip => 'प्रोवाइडर हटाएँ';

  @override
  String get settingsProvidersConnectBridge => 'ब्रिज कनेक्ट करें';

  @override
  String get settingsProvidersLocalApiSection => 'OpenAI-संगत लोकल API';

  @override
  String get settingsProvidersOnDevice => 'डिवाइस पर';

  @override
  String get settingsProvidersNetworkHost => 'नेटवर्क होस्ट';

  @override
  String get settingsProvidersDisconnected => 'डिस्कनेक्टेड';

  @override
  String get settingsProvidersModelStore => 'मॉडल स्टोर';

  @override
  String get settingsProvidersRetryConnection => 'कनेक्शन फिर कोशिश करें';

  @override
  String get settingsProvidersNoOllamaModels => 'कोई Ollama मॉडल नहीं मिला।';

  @override
  String get settingsProvidersModelSettingsTooltip => 'मॉडल सेटिंग्स';

  @override
  String get settingsProvidersDeleteModelTooltip => 'मॉडल हटाएँ';

  @override
  String get connectedApps => 'जुड़े हुए ऐप';

  @override
  String connectedAppRemove(String app) {
    return '$app हटाएँ';
  }

  @override
  String get settingsProvidersLocalApiServer => 'लोकल API सर्वर';

  @override
  String get settingsProvidersPortLabel => 'पोर्ट';

  @override
  String get settingsProvidersLocalhostOnly => 'केवल लोकलहोस्ट';

  @override
  String get settingsProvidersAllowedOrigins => 'अनुमत ब्राउज़र ऑरिजिन';

  @override
  String get settingsProvidersServerApiKey => 'सर्वर API कुंजी';

  @override
  String get settingsProvidersApiKeyCopied => 'API कुंजी कॉपी की गई';

  @override
  String get settingsProvidersModelAuto => 'स्वचालित';

  @override
  String get settingsProvidersSyncModelsTooltip => 'बैकएंड से मॉडल सिंक करें';

  @override
  String get settingsProvidersFolderLabel => 'फ़ोल्डर';

  @override
  String get settingsProvidersReasoningEffort => 'रीज़निंग स्तर';

  @override
  String get settingsProvidersBridgeOffline => 'ब्रिज ऑफ़लाइन';

  @override
  String get settingsProvidersNotInstalled => 'इंस्टॉल नहीं है';

  @override
  String get settingsProvidersSetup => 'सेटअप';

  @override
  String get settingsProvidersChatGptSignedIn =>
      'साइन इन · ChatGPT प्लान उपयोग में';

  @override
  String settingsProvidersChatGptSignInFailed(String error) {
    return 'ChatGPT साइन-इन विफल रहा: $error';
  }

  @override
  String get settingsProvidersChatGptSignedOut => 'ChatGPT से साइन आउट हो गया';

  @override
  String get settingsProvidersSignedIn => 'साइन इन है';

  @override
  String settingsProvidersReasoningLevels(String levels) {
    return 'रीज़निंग: $levels';
  }

  @override
  String get settingsPromptsTemplatesTitle => 'प्रॉम्प्ट और टेम्पलेट';

  @override
  String get settingsManageAiPersonas => 'AI पर्सोना प्रबंधित करें';

  @override
  String get settingsManageAgentSkills => 'एजेंट स्किल प्रबंधित करें';

  @override
  String get settingsManageSystemPrompts => 'सिस्टम प्रॉम्प्ट प्रबंधित करें';

  @override
  String get settingsMessageTemplates => 'संदेश टेम्पलेट';

  @override
  String get settingsPromptEnhancer => 'प्रॉम्प्ट एन्हांसर';

  @override
  String get settingsEnhancerModel => 'एन्हांसर मॉडल';

  @override
  String get settingsViewEnhancerPrompt => 'एन्हांसर प्रॉम्प्ट देखें';

  @override
  String get settingsNoVerifiedModelsAvailable =>
      'कोई सत्यापित लोकल, Ollama या कॉन्फ़िगर किया गया रिमोट मॉडल उपलब्ध नहीं है।';

  @override
  String get settingsNoneDisabled => 'कोई नहीं (अक्षम)';

  @override
  String get settingsEnhancerSystemPromptTitle => 'एन्हांसर सिस्टम प्रॉम्प्ट';

  @override
  String get settingsEnhancerPromptIntro =>
      'यह प्रॉम्प्ट AI को बताता है कि आपके प्रॉम्प्ट को कैसे बेहतर बनाया जाए:';

  @override
  String get settingsEnhancerPromptNote =>
      'यह प्रॉम्प्ट सर्वोत्तम परिणामों के लिए अनुकूलित है। लगातार गुणवत्ता बनाए रखने के लिए संपादन अक्षम है।';

  @override
  String get settingsKnowledgeBase => 'ज्ञान आधार';

  @override
  String get settingsWebSearchProviders => 'वेब खोज प्रोवाइडर';

  @override
  String get settingsChatsDataTitle => 'चैट और डेटा';

  @override
  String get settingsAutoSaveChats => 'चैट स्वतः सहेजें';

  @override
  String get settingsExportData => 'डेटा निर्यात करें';

  @override
  String get settingsImportData => 'डेटा आयात करें';

  @override
  String get settingsStarredMessages => 'स्टार किए गए संदेश';

  @override
  String get settingsMediaGallery => 'मीडिया गैलरी';

  @override
  String get settingsTagManagement => 'टैग प्रबंधन';

  @override
  String get settingsClearAllHistory => 'सारा इतिहास साफ़ करें';

  @override
  String get settingsClearAllHistoryTitle => 'सारा इतिहास साफ़ करें?';

  @override
  String get settingsClearAllHistoryBody =>
      'सभी स्थानीय चैट हमेशा के लिए हटा दी जाएँगी। इसे वापस नहीं किया जा सकता।';

  @override
  String get settingsClearPermanently => 'हमेशा के लिए साफ़ करें';

  @override
  String get settingsHistoryCleared => 'इतिहास साफ़ हो गया';

  @override
  String get settingsTurnOffAutoUpdatesTitle => 'स्वचालित अपडेट बंद करें?';

  @override
  String get settingsTurnOffAutoUpdatesBody =>
      'Blorple नए GitHub अपडेट अपने-आप जाँचना बंद कर देगा। आपको अपडेट मैन्युअल रूप से जाँचने होंगे।';

  @override
  String get settingsTurnOff => 'बंद करें';

  @override
  String get settingsKeepOn => 'चालू रखें';

  @override
  String settingsUpdateCheckError(String error) {
    return 'अपडेट जाँचने में त्रुटि: $error';
  }

  @override
  String settingsVersion(String version) {
    return 'संस्करण $version';
  }

  @override
  String get settingsLatestVersion => 'आप नवीनतम संस्करण पर हैं।';

  @override
  String get settingsSystemUpdatesTitle => 'सिस्टम और अपडेट';

  @override
  String get settingsInferenceBenchmark => 'इंफ़रेंस बेंचमार्क';

  @override
  String get settingsDiagnostics => 'डायग्नोस्टिक्स';

  @override
  String get settingsUserDisplayProfile => 'उपयोगकर्ता डिस्प्ले प्रोफ़ाइल';

  @override
  String get settingsActivityHistoryLog => 'गतिविधि इतिहास लॉग';

  @override
  String get settingsUsageStatistics => 'उपयोग आँकड़े';

  @override
  String get settingsDebugErrorLog => 'डीबग त्रुटि लॉग';

  @override
  String get settingsUpdatesSection => 'अपडेट';

  @override
  String get settingsAutoCheckUpdates => 'अपडेट स्वतः जाँचें';

  @override
  String get settingsCheckUpdatesNow => 'अभी अपडेट जाँचें';

  @override
  String get settingsViewReleasesGithub => 'GitHub पर रिलीज़ देखें';

  @override
  String get settingsBenchmarkTitle => 'प्रदर्शन बेंचमार्क';

  @override
  String get settingsBenchmarkShareTooltip => 'बेंचमार्क परिणाम साझा करें';

  @override
  String get settingsBenchmarkClearHistoryTooltip => 'इतिहास साफ़ करें';

  @override
  String get settingsBenchmarkClearHistoryTitle =>
      'बेंचमार्क इतिहास साफ़ करें?';

  @override
  String get settingsBenchmarkClearHistoryBody =>
      'इससे पिछले सभी स्थानीय प्रदर्शन लॉग हट जाएँगे।';

  @override
  String get settingsBenchmarkTargetModel => 'बेंचमार्क लक्ष्य मॉडल';

  @override
  String get settingsBenchmarkNoModels =>
      'कोई मॉडल डाउनलोड या कनेक्ट नहीं है। बेंचमार्क चलाने के लिए कैटलॉग से मॉडल डाउनलोड करें या Ollama शुरू करें।';

  @override
  String settingsBenchmarkRuntimeNote(String backend) {
    return 'रनटाइम: $backend। नेटवर्क व्यवहार कॉन्फ़िगर किए गए एंडपॉइंट और सख़्त ऑफ़लाइन नीति का पालन करता है।';
  }

  @override
  String settingsBenchmarkLoadModelsError(String error) {
    return 'मॉडल लोड करने में त्रुटि: $error';
  }

  @override
  String get settingsBenchmarkScenario => 'बेंचमार्क परिदृश्य';

  @override
  String get settingsBenchmarkQuickTest => 'त्वरित परीक्षण';

  @override
  String get settingsBenchmarkComplexReasoning => 'जटिल तर्क';

  @override
  String get settingsBenchmarkCustomPrompt => 'कस्टम प्रॉम्प्ट';

  @override
  String get settingsBenchmarkCustomPromptHint =>
      'कस्टम परीक्षण प्रॉम्प्ट दर्ज करें...';

  @override
  String get settingsBenchmarkStartTest => 'प्रदर्शन परीक्षण शुरू करें';

  @override
  String get settingsBenchmarkCompare => 'CPU और GPU की तुलना करें';

  @override
  String get settingsBenchmarkProcessorTest => 'प्रोसेसर';

  @override
  String settingsBenchmarkProcessorDetail(
      String firstWord, String ready, String memory) {
    return 'पहला शब्द $firstWord सेकंड · $ready सेकंड में तैयार · $memory GB';
  }

  @override
  String settingsBenchmarkRanOn(String processor) {
    return '$processor पर चला';
  }

  @override
  String get settingsBenchmarkWrongAnswer => 'गलत उत्तर';

  @override
  String get settingsBenchmarkDidNotRun => 'नहीं चला';

  @override
  String get settingsBenchmarkSelectModelFirst =>
      'कृपया पहले कोई मॉडल चुनें या डाउनलोड करें।';

  @override
  String get settingsBenchmarkConnecting => 'मॉडल से कनेक्ट हो रहा है...';

  @override
  String get settingsBenchmarkMeasuringTtft =>
      'परीक्षण प्रॉम्प्ट चल रहा है (TTFT मापा जा रहा है)...';

  @override
  String get settingsBenchmarkGenerating => 'टोकन बन रहे हैं...';

  @override
  String get settingsBenchmarkCompleted => 'पूरा हुआ!';

  @override
  String get settingsBenchmarkLiveSpeed => 'लाइव गति';

  @override
  String settingsBenchmarkApproxTokens(int count) {
    return '~$count टोकन';
  }

  @override
  String get settingsBenchmarkApproxLiveTokens => 'अनुमानित लाइव टोकन';

  @override
  String get settingsBenchmarkElapsedTime => 'बीता समय';

  @override
  String get settingsBenchmarkLatestResults => 'नवीनतम परिणाम';

  @override
  String get settingsBenchmarkGenerationSpeed => 'जनरेशन गति';

  @override
  String get settingsBenchmarkTimeToFirstToken => 'पहले टोकन का समय';

  @override
  String get settingsBenchmarkEstimatedOutput => 'अनुमानित आउटपुट आकार';

  @override
  String get settingsBenchmarkMeasuredOutput => 'मापा गया आउटपुट आकार';

  @override
  String get settingsBenchmarkTotalDuration => 'कुल अवधि';

  @override
  String get settingsBenchmarkCopyReport => 'संगतता रिपोर्ट कॉपी करें';

  @override
  String get settingsBenchmarkCopyReportNote =>
      'हार्डवेयर जानकारी और इन गति आँकड़ों को क्लिपबोर्ड पर कॉपी करता है। कोई प्रॉम्प्ट या आउटपुट शामिल नहीं है और कुछ भी अपलोड नहीं होता; चाहें तो इसे GitHub रिपोर्ट में पेस्ट करें।';

  @override
  String get settingsBenchmarkHistory => 'बेंचमार्क इतिहास';

  @override
  String get settingsBenchmarkNoPastRuns => 'कोई पिछला परीक्षण नहीं';

  @override
  String settingsBenchmarkHistoryModel(String model, String promptType) {
    return 'मॉडल: $model ($promptType)';
  }

  @override
  String settingsBenchmarkHistoryDate(String date) {
    return 'तारीख: $date';
  }

  @override
  String settingsBenchmarkHistoryBackend(String backend, String device) {
    return 'बैकएंड: $backend · डिवाइस: $device';
  }

  @override
  String settingsBenchmarkHistoryThermal(
      String backend, String device, String thermal) {
    return 'बैकएंड: $backend · डिवाइस: $device · थर्मल: $thermal';
  }

  @override
  String get settingsBenchmarkTokenCountEstimated => 'टोकन गिनती अनुमानित है।';

  @override
  String get settingsBenchmarkReportCopied =>
      'रिपोर्ट कॉपी की गई। कुछ भी अपलोड नहीं हुआ; साझा करना चाहें तो इसे GitHub संगतता रिपोर्ट में पेस्ट करें।';

  @override
  String settingsBenchmarkReportFailed(String error) {
    return 'रिपोर्ट नहीं बन सकी: $error';
  }

  @override
  String get settingsSystem => 'सिस्टम';

  @override
  String get settingsFormatCsv => 'CSV (Excel/शीट्स)';

  @override
  String settingsExportFailed(String error) {
    return 'निर्यात विफल रहा: $error';
  }

  @override
  String get settingsTopK => 'Top K';

  @override
  String get settingsTopPHint =>
      'न्यूक्लियस सैंपलिंग द्वारा विविधता नियंत्रित करता है।';

  @override
  String get settingsActivityTitle => 'गतिविधि ऑडिट ट्रेल';

  @override
  String get settingsActivityExportTitle => 'गतिविधि लॉग निर्यात करें';

  @override
  String get settingsActivityFormatJson => 'JSON (कच्चा डेटा)';

  @override
  String get settingsActivityExportCsvSubject => 'गतिविधि लॉग (CSV)';

  @override
  String get settingsActivityExportJsonSubject => 'गतिविधि लॉग (JSON)';

  @override
  String get settingsActivityExportShareText => 'Blorple गतिविधि लॉग';

  @override
  String get settingsActivityExportTooltip => 'लॉग निर्यात करें';

  @override
  String get settingsActivityClearTooltip => 'लॉग साफ़ करें';

  @override
  String get settingsActivitySearchHint => 'लॉग खोजें...';

  @override
  String get settingsActivityFilterPrompts => 'प्रॉम्प्ट';

  @override
  String get settingsActivityEmpty => 'अभी कोई गतिविधि लॉग नहीं है';

  @override
  String get settingsActivityNoMatches => 'कोई मिलता-जुलता लॉग नहीं मिला';

  @override
  String get settingsActivityCopied => 'लॉग विवरण क्लिपबोर्ड पर कॉपी हो गया';

  @override
  String get settingsActivityYesterday => 'कल';

  @override
  String get settingsActivityClearTitle => 'ऑडिट ट्रेल साफ़ करें?';

  @override
  String get settingsActivityClearBody =>
      'यह आपका पूरा गतिविधि इतिहास हमेशा के लिए हटा देगा। इसे वापस नहीं किया जा सकता।';

  @override
  String get settingsPromptLabTitle => 'प्रॉम्प्ट लैब';

  @override
  String settingsPromptLabTokensEstimated(int count) {
    return '$count अनुमानित आउटपुट टोकन';
  }

  @override
  String settingsPromptLabTokensMeasured(int count) {
    return '$count मापे गए आउटपुट टोकन';
  }

  @override
  String get settingsPromptLabTokensUnavailable =>
      'आउटपुट टोकन गिनती उपलब्ध नहीं';

  @override
  String settingsPromptLabRateEstimated(String rate) {
    return '$rate टोकन/सेकंड (अनुमानित टोकन गिनती)';
  }

  @override
  String settingsPromptLabRate(String rate) {
    return '$rate टोकन/सेकंड';
  }

  @override
  String get settingsPromptLabSpeedUnavailable => 'टोकन गति उपलब्ध नहीं';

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
    return 'मॉडल: $model\nविलंबता: $latencyMs ms\nमाप: $tokens · $rate\nलागू पैरामीटर: temperature $temperature, top_p $topP, top_k $topK, max_tokens $maxTokens';
  }

  @override
  String settingsPromptLabFailed(String error) {
    return 'प्रयोग विफल रहा: $error';
  }

  @override
  String settingsPromptLabLoadError(String error) {
    return 'मॉडल लोड नहीं हो सके: $error';
  }

  @override
  String get settingsPromptLabNoModel => 'कोई चलाने योग्य मॉडल नहीं';

  @override
  String get settingsPromptLabModelHeader => 'मॉडल';

  @override
  String get settingsPromptLabSelectModel => 'मॉडल चुनें';

  @override
  String get settingsPromptLabSystemPrompt => 'सिस्टम प्रॉम्प्ट';

  @override
  String get settingsPromptLabUserPrompt => 'उपयोगकर्ता प्रॉम्प्ट टेम्पलेट';

  @override
  String settingsPromptLabTopicHelper(String placeholder) {
    return 'नीचे का वेरिएबल डालने के लिए $placeholder इस्तेमाल करें।';
  }

  @override
  String get settingsPromptLabVariableValue => 'वेरिएबल मान';

  @override
  String get settingsPromptLabTempHint =>
      'अधिक मान रचनात्मकता और विविधता बढ़ाते हैं।';

  @override
  String get settingsPromptLabTopKHint =>
      'टोकन चयन को शीर्ष K विकल्पों तक सीमित करता है।';

  @override
  String get settingsPromptLabRunning => 'चल रहा है…';

  @override
  String get settingsPromptLabRun => 'प्रयोग चलाएँ';

  @override
  String get settingsPromptLabOutput => 'प्रयोग का आउटपुट';

  @override
  String get settingsAppearanceTitle => 'रूप और थीम';

  @override
  String get settingsAppearanceTheme => 'थीम';

  @override
  String get settingsAppearanceUserBubbleColor => 'उपयोगकर्ता बबल का रंग';

  @override
  String get settingsAppearanceTypographyLayout => 'टाइपोग्राफी और लेआउट';

  @override
  String get settingsAppearanceFontSize => 'फ़ॉन्ट आकार';

  @override
  String get settingsAppearanceBubbleRadius => 'बबल गोलाई';

  @override
  String get settingsAppearancePadding => 'पैडिंग';

  @override
  String get settingsAppearanceBehavior => 'व्यवहार';

  @override
  String get settingsAppearanceHapticFeedback => 'हैप्टिक फ़ीडबैक';

  @override
  String get settingsAppearanceShowAvatars => 'अवतार दिखाएँ';

  @override
  String get settingsAppearanceAnimatedIcons => 'एनिमेटेड आइकन';

  @override
  String get settingsAppearanceAsciiAnimations => 'ASCII एनिमेशन';

  @override
  String get settingsAppearancePreviewUser =>
      'नमस्ते! नया डिज़ाइन कैसा लग रहा है?';

  @override
  String get settingsAppearancePreviewAi =>
      'तुरंत लाइव प्रीव्यू के साथ साफ़ Liquid Glass।';

  @override
  String settingsAppearancePresetSemantic(String name) {
    return '$name प्रीसेट';
  }

  @override
  String get settingsAppearanceLight => 'हल्का';

  @override
  String get settingsAppearanceDark => 'गहरा';

  @override
  String settingsAppearanceThemeSemantic(String theme) {
    return '$theme थीम';
  }

  @override
  String get settingsPresetOceanMist => 'ओशन मिस्ट';

  @override
  String get settingsPresetSageStone => 'सेज और स्टोन';

  @override
  String get settingsPresetSandstone => 'सैंडस्टोन';

  @override
  String get settingsPresetArcticBlue => 'आर्कटिक ब्लू';

  @override
  String get settingsPresetButtercream => 'बटरक्रीम';

  @override
  String get settingsPresetEucalyptus => 'यूकेलिप्टस';

  @override
  String get settingsPresetTerracotta => 'टेराकोटा';

  @override
  String get settingsPresetWarmLinen => 'वॉर्म लिनन';

  @override
  String get settingsPresetSeafoam => 'सीफ़ोम';

  @override
  String get settingsPresetSoftGraphite => 'सॉफ़्ट ग्रेफ़ाइट';

  @override
  String get settingsBadgeLan => 'LAN';

  @override
  String get settingsBadgeApp => 'ऐप';

  @override
  String get settingsBadgeInternet => 'इंटरनेट';

  @override
  String get settingsConnectorsToolsTab => 'टूल';

  @override
  String get settingsConnectorsAppPermissionsTab => 'ऐप अनुमतियाँ';

  @override
  String get settingsToolsContextDevice => 'कॉन्टेक्स्ट और डिवाइस';

  @override
  String get settingsToolsProductivityKnowledge => 'उत्पादकता और ज्ञान';

  @override
  String get settingsToolsLocalFolderVault => 'लोकल फ़ोल्डर / ज्ञान वॉल्ट';

  @override
  String get settingsToolsAgentsAutomation => 'एजेंट और ऑटोमेशन';

  @override
  String get settingsToolsLinksLocalNetwork => 'लिंक और लोकल नेटवर्क';

  @override
  String get settingsToolsLocalApiLan => 'लोकल API / LAN एंडपॉइंट';

  @override
  String get settingsToolsLoopbackBlocked =>
      'केवल लूपबैक · सख़्त ऑफ़लाइन द्वारा अवरुद्ध';

  @override
  String get settingsToolsAlwaysOnTelemetry =>
      'हमेशा चालू तारीख, समय और टेलीमेट्री';

  @override
  String settingsToolsTelemetryPreview(
      String date, String time, String battery, String thermal) {
    return '$date · $time · $battery% बैटरी · $thermal';
  }

  @override
  String settingsToolsScopedPersonas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count पर्सोना',
      one: '1 पर्सोना',
    );
    return '$_temp0';
  }

  @override
  String get settingsAppPermsBanner =>
      'Blorple आपके फ़ोन के वास्तविक डिफ़ॉल्ट ऐप्स पहचानता है। पढ़ने/लिखने की क्षमताएँ कॉन्फ़िगर करने, OS अनुमतियाँ देने या Android प्रतिबंधित सेटिंग्स अनलॉक करने के लिए किसी भी ऐप पर टैप करें।';

  @override
  String get settingsAppPermsDefaultApp => 'डिफ़ॉल्ट ऐप';

  @override
  String settingsAppPermsNotFound(String appType) {
    return '$appType के लिए कोई ऐप नहीं मिला';
  }

  @override
  String get settingsPromptCreated => 'प्रॉम्प्ट बनाया गया';

  @override
  String get settingsPromptUpdated => 'प्रॉम्प्ट अपडेट किया गया';

  @override
  String get settingsPromptDeleteTitle => 'प्रॉम्प्ट हटाएँ?';

  @override
  String settingsPromptDeleteBody(String title) {
    return 'क्या आप वाकई \"$title\" को हटाना चाहते हैं?';
  }

  @override
  String get settingsPromptNewTitle => 'नया सिस्टम प्रॉम्प्ट';

  @override
  String get settingsPromptEditTitle => 'प्रॉम्प्ट संपादित करें';

  @override
  String get settingsPromptDeleteTooltip => 'प्रॉम्प्ट हटाएँ';

  @override
  String get settingsPromptDetailsHeader => 'प्रॉम्प्ट विवरण';

  @override
  String get settingsPromptTitleHint => 'जैसे, Python विशेषज्ञ, रचनात्मक लेखक';

  @override
  String get settingsPromptTitleRequired => 'कृपया शीर्षक दर्ज करें';

  @override
  String get settingsPromptInstructionsHeader => 'निर्देश';

  @override
  String get settingsPromptInstructionsSubtitle =>
      'AI मॉडल के लिए पर्सोना और नियम तय करें।';

  @override
  String get settingsPromptContentHint => 'आप एक मददगार सहायक हैं जो...';

  @override
  String get settingsPromptContentRequired =>
      'कृपया प्रॉम्प्ट सामग्री दर्ज करें';

  @override
  String get settingsPrivacyTitle => 'गोपनीयता और नेटवर्क केंद्र';

  @override
  String get settingsPrivacyStrictOfflineActive => 'सख़्त ऑफ़लाइन मोड सक्रिय';

  @override
  String get settingsPrivacyLocalFirstActive => 'लोकल-फ़र्स्ट इंफ़रेंस सक्रिय';

  @override
  String get settingsPrivacyStrictOffline => 'सख़्त ऑफ़लाइन मोड';

  @override
  String get settingsPrivacyExternalSection => 'बाहरी कनेक्शन और सेवाएँ';

  @override
  String get settingsPrivacyAutoGithubUpdate => 'स्वचालित GitHub अपडेट जाँच';

  @override
  String get settingsPrivacyTurnOffUpdatesBody =>
      'Blorple नए GitHub रिलीज़ अपने-आप जाँचना बंद कर देगा। आपको अपडेट मैन्युअल रूप से जाँचने होंगे।';

  @override
  String get settingsPrivacyHfDiscovery => 'Hugging Face मॉडल खोज';

  @override
  String get settingsPrivacyWebSearch => 'वेब खोज';

  @override
  String get settingsPrivacyGithubSkills => 'GitHub स्किल इंस्टॉलेशन';

  @override
  String get settingsPrivacyBundledFonts => 'बंडल किए गए लोकल फ़ॉन्ट';

  @override
  String get settingsPrivacyOfflineOnly => 'केवल ऑफ़लाइन';

  @override
  String get settingsNetworkAuditTitle => 'नेटवर्क ऑडिट लॉग';

  @override
  String get settingsShare => 'साझा करें';

  @override
  String get settingsCopiedToClipboard => 'क्लिपबोर्ड पर कॉपी हो गया';

  @override
  String get settingsDiagnosticsCopied => 'डायग्नोस्टिक्स कॉपी हो गए';

  @override
  String get settingsDiagnosticsShareSubject => 'Blorple डायग्नोस्टिक्स';

  @override
  String get settingsDiagnosticsClearTitle => 'डायग्नोस्टिक्स साफ़ करें?';

  @override
  String get settingsDiagnosticsClearBody =>
      'इस डिवाइस से सहेजे गए सभी टर्न डायग्नोस्टिक्स हटाएँ।';

  @override
  String get settingsDiagnosticsCleared => 'डायग्नोस्टिक्स साफ़ हो गए';

  @override
  String get settingsDiagnosticsEmpty => 'अभी कोई डायग्नोस्टिक्स नहीं';

  @override
  String settingsDiagnosticsTokensInOut(String input, String output) {
    return '$input इन / $output आउट';
  }

  @override
  String settingsDiagnosticsMsgCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count संदेश',
      one: '1 संदेश',
    );
    return '$_temp0';
  }

  @override
  String get settingsDiagnosticsDropped => 'हटाए गए';

  @override
  String get settingsDiagnosticsCompacted => 'संक्षिप्त किए गए';

  @override
  String settingsDiagnosticsDroppedCount(int count) {
    return 'हटाए गए $count';
  }

  @override
  String settingsDiagnosticsCompactedCount(int count) {
    return 'संक्षिप्त $count';
  }

  @override
  String settingsDiagnosticsTemplate(String template) {
    return 'टेम्पलेट $template';
  }

  @override
  String settingsDiagnosticsThermal(String thermal) {
    return 'थर्मल $thermal';
  }

  @override
  String get settingsNotesDeleteTitle => 'नोट हटाएँ?';

  @override
  String settingsNotesDeleteBody(String title) {
    return '\"$title\" इस डिवाइस से हटा दिया जाएगा।';
  }

  @override
  String get settingsNotesEmpty => 'अभी कोई नोट नहीं';

  @override
  String get settingsNotesActionsTooltip => 'नोट विकल्प';

  @override
  String get settingsNotesCopied => 'नोट कॉपी हो गया।';

  @override
  String get settingsNotesCopyText => 'टेक्स्ट कॉपी करें';

  @override
  String get settingsNotesRequiredError =>
      'नोट के लिए शीर्षक और कुछ टेक्स्ट दोनों ज़रूरी हैं।';

  @override
  String get settingsNotesEditTitle => 'नोट संपादित करें';

  @override
  String get settingsPromptsLibraryTitle => 'सिस्टम प्रॉम्प्ट लाइब्रेरी';

  @override
  String get settingsPromptsAddTooltip => 'नया प्रॉम्प्ट जोड़ें';

  @override
  String get settingsPromptsEmptyTitle => 'अभी कोई सहेजा गया प्रॉम्प्ट नहीं';

  @override
  String get settingsPromptsEmptyBody =>
      'अपनी चैट में दोबारा इस्तेमाल करने के लिए\nकस्टम सिस्टम प्रॉम्प्ट बनाएँ।';

  @override
  String get settingsPromptsCreateButton => 'प्रॉम्प्ट बनाएँ';

  @override
  String get settingsStrictOfflineShort => 'सख़्त ऑफ़लाइन';

  @override
  String get settingsRefresh => 'रीफ़्रेश करें';

  @override
  String get settingsDocsTitle => 'दस्तावेज़';

  @override
  String get settingsDocsTermuxMarkdown =>
      '# Termux सेटअप गाइड\n\n## Termux क्या है\nTermux बिना रूट के Android टर्मिनल और Linux पैकेज वातावरण प्रदान करता है। यह एक अलग से प्रबंधित उन्नत ऐप है; Blorple इसे इंस्टॉल, अपडेट या नियंत्रित नहीं करता।\n\n## आधिकारिक स्रोत से इंस्टॉल करें\n\n- [Termux F-Droid पेज](https://f-droid.org/packages/com.termux/) या [आधिकारिक GitHub रिलीज़](https://github.com/termux/termux-app/releases) का उपयोग करें।\n- इस गाइड से कॉपी किए गए APK नाम के बजाय वर्तमान रिलीज़ नोट्स का पालन करें।\n- Termux और इसके सभी प्लगइन एक ही स्रोत से इंस्टॉल करें। अलग-अलग स्रोतों की साइनिंग कुंजियाँ भिन्न होती हैं और मिश्रित इंस्टॉल काम नहीं करते।\n- वर्तमान पैकेज समर्थन के लिए Android 7 या नया संस्करण आवश्यक है।\n\n## प्रारंभिक सेटअप\n\nइंस्टॉल के बाद पैकेज इंडेक्स अपडेट करें:\n\n```bash\npkg update\npkg upgrade\n```\n\nसाझा स्टोरेज एक्सेस तभी माँगें जब आपको इसकी ज़रूरत हो:\n\n```bash\ntermux-setup-storage\n```\n\nयह Termux को साझा डिवाइस स्टोरेज की अनुमति देता है; केवल Blorple को सर्वर से जोड़ने के लिए यह आवश्यक नहीं है।\n\n## उपयोगी कमांड\n\n- पैकेज इंस्टॉल करें: `pkg install <package-name>`\n- पैकेज खोजें: `pkg search <query>`\n- इंस्टॉल किए गए पैकेज अपडेट करें: `pkg upgrade`\n- स्टोरेज जाँचें: `df -h`\n- रिपॉज़िटरी विफल होने पर मिरर बदलें: `termux-change-repo`\n\n## महत्वपूर्ण सीमा\n\nOllama के आधिकारिक दस्तावेज़ macOS, Windows और Linux का समर्थन करते हैं। Android या Termux आधिकारिक रूप से समर्थित नहीं हैं। इसलिए कोई भी Termux बिल्ड सामुदायिक या प्रयोगात्मक है और इसके कमांड व संगतता बदल सकते हैं। Blorple काम करने वाले HTTP एंडपॉइंट से जुड़ सकता है, लेकिन Termux Ollama बिल्ड को प्रमाणित नहीं करता।\n\n## अधिक जानकारी\n\n- [आधिकारिक Termux ऐप रिपॉज़िटरी](https://github.com/termux/termux-app)\n- [Termux पैकेज रिपॉज़िटरी](https://github.com/termux/termux-packages)\n';

  @override
  String get settingsDocsOllamaMarkdown =>
      '# Ollama से कनेक्ट करें\n\n## समर्थित होस्ट प्लेटफ़ॉर्म\n\nOllama का आधिकारिक क्विकस्टार्ट macOS, Windows और Linux का समर्थन करता है। [आधिकारिक Ollama दस्तावेज़](https://docs.ollama.com/quickstart) से इसे किसी विश्वसनीय कंप्यूटर पर इंस्टॉल करें, शुरू करें और जाँचें कि होस्ट इंस्टॉल किए गए मॉडल दिखाता है:\n\n```bash\nollama list\n```\n\nBlorple आपके चुने हुए एंडपॉइंट द्वारा वास्तव में लौटाए गए मॉडल खोजता है। यह कोई स्थिर अनुशंसित सूची तय नहीं करता क्योंकि मॉडल उपलब्धता, मेमोरी आवश्यकताएँ, फ़ॉर्मैट और क्षमताएँ बदलती रहती हैं।\n\n## Blorple कनेक्ट करें\n\n1. **सेटिंग्स > प्रोवाइडर > Ollama** खोलें।\n2. बेस URL दर्ज करें, सामान्यतः `http://HOST_IP:11434`।\n3. चैट शुरू करने से पहले कनेक्शन जाँचें।\n4. मॉडल रीफ़्रेश करें और एंडपॉइंट द्वारा दिखाया गया कोई मॉडल चुनें।\n\n`localhost` और `127.0.0.1` स्वयं Android डिवाइस को दर्शाते हैं। जब Ollama किसी अन्य मशीन पर चल रहा हो तो उस कंप्यूटर का निजी LAN पता इस्तेमाल करें।\n\n## LAN एक्सेस सावधानी से दें\n\nOllama डिफ़ॉल्ट रूप से `127.0.0.1:11434` से जुड़ा होता है। इसके आधिकारिक FAQ में नेटवर्क एक्सेस के लिए `OLLAMA_HOST` बताया गया है। अपने ऑपरेटिंग सिस्टम फ़ायरवॉल से एक्सेस सीमित रखें और केवल विश्वसनीय नेटवर्क पर इस्तेमाल करें; सादा HTTP एंडपॉइंट इंटरनेट के लिए सुरक्षित प्रमाणीकरण सीमा नहीं है।\n\nBlorple आपके कॉन्फ़िगर किए गए एंडपॉइंट पर प्रॉम्प्ट, बातचीत का संदर्भ और अनुरोधित एम्बेडिंग टेक्स्ट भेजता है। ये अनुरोध ऐप के नेटवर्क ऑडिट में दिखाई देते हैं। **सख़्त ऑफ़लाइन मोड निजी LAN होस्ट सहित सभी गैर-लूपबैक Ollama एंडपॉइंट को ब्लॉक करता है।**\n\n## मॉडल और संसाधन मार्गदर्शन\n\n- `ollama list` से इंस्टॉल मॉडल देखें; वर्तमान Ollama दस्तावेज़ के अनुसार मॉडल जोड़ें या हटाएँ।\n- केवल मॉडल का आकार यह तय नहीं करता कि वह अच्छा चलेगा या नहीं। कॉन्टेक्स्ट लंबाई, क्वांटाइज़ेशन, उपलब्ध RAM, बैकएंड समर्थन और थर्मल सीमाएँ भी मायने रखती हैं।\n- होस्ट में फ़िट होने वाले छोटे क्वांटाइज़्ड मॉडल से शुरुआत करें, फिर अपने हार्डवेयर पर गुणवत्ता और गति जाँचें।\n- Ollama क्लाउड सुविधाएँ दे सकता है। यदि आपको पूरी तरह लोकल होस्ट चाहिए तो उसकी वर्तमान गोपनीयता और लोकल-ओनली सेटिंग्स देखें।\n\n## समस्या निवारण\n\n- पुष्टि करें कि होस्ट पर Ollama चल रहा है।\n- पुष्टि करें कि फ़ोन और होस्ट चुने गए नेटवर्क पर एक-दूसरे तक पहुँच सकते हैं।\n- होस्ट फ़ायरवॉल और बाइंड पता जाँचें।\n- किसी अन्य डिवाइस पर चल रहे सर्वर के लिए `localhost` का उपयोग न करें।\n- सख़्त ऑफ़लाइन मोड और नेटवर्क ऑडिट की समीक्षा करें; कनेक्शन को समझे बिना इसे बंद न करें।\n\n## अधिक जानकारी\n\n- [Ollama क्विकस्टार्ट](https://docs.ollama.com/quickstart)\n- [Ollama API संदर्भ](https://docs.ollama.com/api/introduction)\n- [Ollama नेटवर्किंग FAQ](https://docs.ollama.com/faq)\n';

  @override
  String settingsStatsLoadError(String error) {
    return 'आँकड़े लोड करने में त्रुटि: $error';
  }

  @override
  String get settingsStatsTotalChats => 'कुल चैट';

  @override
  String get settingsStatsMessages => 'संदेश';

  @override
  String get settingsStatsThisWeek => 'इस सप्ताह';

  @override
  String get settingsStatsNever => 'कभी नहीं';

  @override
  String get settingsStatsLastActivity => 'पिछली गतिविधि';

  @override
  String get settingsStatsLastActiveSession => 'पिछला सक्रिय सत्र';

  @override
  String get settingsStatsModelPreference => 'मॉडल प्राथमिकता';

  @override
  String get settingsStatsNoModelUsage => 'अभी मॉडल उपयोग का कोई डेटा नहीं है।';

  @override
  String get settingsNetworkAuditEmpty =>
      'इस सत्र में कोई बाहरी कनेक्शन दर्ज नहीं हुआ।';

  @override
  String get settingsNetworkAuditPurposePaired => 'पेयर किया गया कंप्यूटर';

  @override
  String get settingsNetworkAuditPurposeDiscovery => 'कंप्यूटर खोजे जा रहे हैं';

  @override
  String get settingsStateOn => 'चालू';

  @override
  String get settingsStateOff => 'बंद';

  @override
  String get settingsStateActive => 'सक्रिय';

  @override
  String get settingsLoadingEllipsis => 'लोड हो रहा है…';

  @override
  String get settingsChange => 'बदलें';

  @override
  String get settingsOptionalLower => 'वैकल्पिक';

  @override
  String get settingsMcpServerUrlLabel => 'सर्वर URL';

  @override
  String settingsWebSearchPaused(String reason) {
    return 'रुका हुआ · $reason';
  }

  @override
  String get settingsWebSearchCoolingDown => 'प्रतीक्षा में';

  @override
  String get settingsWebSearchKeySaved => 'कुंजी सहेजी गई';

  @override
  String get settingsWebSearchAddYourKey => 'अपनी कुंजी जोड़ें';

  @override
  String get settingsWebSearchServerSet => 'सर्वर सेट है';

  @override
  String get settingsWebSearchAddYourServer => 'अपना सर्वर जोड़ें';

  @override
  String get settingsWebSearchReadyKeySaved => 'तैयार · कुंजी सहेजी गई';

  @override
  String get settingsWebSearchReadyNoKey => 'तैयार · कुंजी नहीं चाहिए';

  @override
  String get settingsWebSearchSectionTitle => 'वेब खोज और शोध';

  @override
  String get settingsWebSearchActiveSearch => 'सक्रिय खोज';

  @override
  String settingsWebSearchAutoFirst(String provider) {
    return 'स्वचालित · $provider पहले';
  }

  @override
  String get settingsWebSearchNothingSetUp => 'अभी कुछ भी सेट नहीं है';

  @override
  String get settingsWebSearchBehaviour => 'खोज व्यवहार';

  @override
  String get settingsWebSearchGroupFree => 'मुफ़्त और सेल्फ़-होस्टेड';

  @override
  String get settingsWebSearchGroupAi => 'AI खोज · आपकी कुंजी';

  @override
  String get settingsWebSearchGroupGoogle =>
      'Google परिणाम और ग्राउंडिंग · आपकी कुंजी';

  @override
  String get settingsWebSearchNativeGrounding => 'मॉडल की अपनी वेब खोज';

  @override
  String get settingsWebSearchGroupEnterprise => 'एंटरप्राइज़ · आपकी कुंजी';

  @override
  String get settingsWebSearchGroupReaders => 'पेज रीडर';

  @override
  String get settingsWebSearchGroupMcp => 'MCP सर्वर';

  @override
  String get settingsWebSearchAddMcpServer => 'MCP खोज सर्वर जोड़ें';

  @override
  String settingsWebSearchReadError(String error) {
    return 'वेब खोज सेटिंग्स नहीं पढ़ी जा सकीं: $error';
  }

  @override
  String settingsWebSearchProviderSaved(String name) {
    return '$name सहेजा गया';
  }

  @override
  String settingsWebSearchTestReaderOk(int count) {
    return 'परीक्षण पेज पढ़ा गया: $count अक्षर।';
  }

  @override
  String get settingsWebSearchTestNoResults =>
      'कनेक्ट हो गया, लेकिन कोई परिणाम नहीं मिला।';

  @override
  String settingsWebSearchTestResults(int count, int ms, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$ms ms में $count परिणाम · $title',
      one: '$ms ms में 1 परिणाम · $title',
    );
    return '$_temp0';
  }

  @override
  String get settingsWebSearchPageReader => 'पेज रीडर';

  @override
  String get settingsWebSearchUseForPages => 'पेज पढ़ने के लिए उपयोग करें';

  @override
  String get settingsWebSearchUseForSearch => 'वेब खोज के लिए उपयोग करें';

  @override
  String get settingsWebSearchServerAddress => 'सर्वर पता';

  @override
  String get settingsWebSearchSearxngHelp =>
      'खाली छोड़ने पर http://localhost:8080 उपयोग होता है। सर्वर सेटिंग्स में JSON आउटपुट चालू होना चाहिए।';

  @override
  String get settingsWebSearchCrawl4aiHelp =>
      'Crawl4AI Docker सर्वर (डिफ़ॉल्ट पोर्ट 11235)।';

  @override
  String settingsWebSearchKeySavedHint(String suffix) {
    return 'सहेजी गई ••••$suffix · बदलने के लिए लिखें';
  }

  @override
  String get settingsWebSearchShowKey => 'कुंजी दिखाएँ';

  @override
  String get settingsWebSearchHideKey => 'कुंजी छिपाएँ';

  @override
  String settingsWebSearchKeyStorageNote(String host) {
    return 'इस फ़ोन के सुरक्षित स्टोरेज में संग्रहीत। केवल $host को भेजी जाती है।';
  }

  @override
  String get settingsWebSearchSerpZoneLabel => 'SERP ज़ोन नाम';

  @override
  String get settingsWebSearchProjectIdLabel => 'प्रोजेक्ट ID (वैकल्पिक)';

  @override
  String get settingsWebSearchTesting => 'जाँच हो रही है…';

  @override
  String get settingsWebSearchTest => 'जाँचें';

  @override
  String get settingsWebSearchUseAsActive => 'सक्रिय खोज के रूप में उपयोग करें';

  @override
  String get settingsWebSearchAddKeyToUse =>
      'इस खोज का उपयोग करने के लिए कुंजी जोड़ें';

  @override
  String get settingsWebSearchGetKey => 'कुंजी प्राप्त करें';

  @override
  String get settingsWebSearchDocs => 'दस्तावेज़';

  @override
  String get settingsWebSearchRemoveKey => 'कुंजी हटाएँ';

  @override
  String get settingsWebSearchOrderFreeOnly => 'केवल मुफ़्त';

  @override
  String get settingsWebSearchOrderKeysFirst => 'कुंजी पहले';

  @override
  String get settingsWebSearchOrderAutoDesc =>
      'पहले आपकी सक्रिय खोज, फिर आपकी कुंजियाँ, आपका अपना सर्वर और मुफ़्त विकल्प।';

  @override
  String get settingsWebSearchOrderFreeDesc =>
      'केवल आपका अपना सर्वर और बिना कुंजी वाली सेवाएँ। कुंजियों का उपयोग कभी नहीं होता।';

  @override
  String get settingsWebSearchOrderKeysDesc =>
      'किसी भी मुफ़्त सेवा से पहले आपकी कुंजी वाले सभी प्रोवाइडर।';

  @override
  String get settingsWebSearchReadPages => 'परिणाम पेज पढ़ें';

  @override
  String get settingsWebSearchOnePage => '1 पेज';

  @override
  String get settingsWebSearchFreeFallbacks => 'मुफ़्त विकल्प';

  @override
  String get settingsWebSearchBudgetPerTurn => 'प्रति टर्न खोज सीमा';

  @override
  String get settingsWebSearchOneCall => '1 कॉल';

  @override
  String get settingsWebSearchAllowlistLabel =>
      'पेज रीडर अनुमत डोमेन (वैकल्पिक)';

  @override
  String get settingsWebSearchAllowlistHint =>
      'wikipedia.org, docs.flutter.dev (खाली = कोई भी)';

  @override
  String get settingsWebSearchRegionLabel => 'क्षेत्र (वैकल्पिक)';

  @override
  String get settingsWebSearchTryIt => 'आज़माएँ';

  @override
  String get settingsWebSearchTestQueryLabel => 'परीक्षण खोज';

  @override
  String get settingsWebSearchSearching => 'खोज हो रही है…';

  @override
  String get settingsWebSearchRunTest => 'परीक्षण खोज चलाएँ';

  @override
  String get settingsWebSearchNoResults => 'कोई परिणाम नहीं।';

  @override
  String settingsWebSearchTestAnswered(int count, String provider) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$provider ने $count परिणामों के साथ उत्तर दिया।',
      one: '$provider ने 1 परिणाम के साथ उत्तर दिया।',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpFound(int count, String tool) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'कनेक्टेड · $count टूल · \"$tool\" मिला।',
      one: 'कनेक्टेड · 1 टूल · \"$tool\" मिला।',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpMissing(String tool, String tools) {
    return 'कनेक्टेड, लेकिन \"$tool\" उपलब्ध नहीं है। टूल: $tools';
  }

  @override
  String get settingsWebSearchAddMcpTitle => 'MCP सर्वर जोड़ें';

  @override
  String get settingsWebSearchMcpServer => 'MCP सर्वर';

  @override
  String get settingsWebSearchToolNameLabel => 'खोज टूल का नाम';

  @override
  String get settingsWebSearchAccessTokenLabel => 'एक्सेस टोकन (वैकल्पिक)';

  @override
  String settingsWebSearchSentAsHint(String header) {
    return '$header के रूप में भेजा जाता है';
  }

  @override
  String get settingsWebSearchQueryArgLabel => 'क्वेरी आर्ग्यूमेंट';

  @override
  String get settingsWebSearchCountArgLabel => 'गिनती आर्ग्यूमेंट';

  @override
  String get settingsWebSearchTokenHeaderLabel => 'टोकन हेडर नाम';

  @override
  String get settingsWebSearchChecking => 'जाँच हो रही है…';

  @override
  String get settingsWebSearchCheck => 'जाँचें';

  @override
  String get settingsWebSearchRemoveServer => 'सर्वर हटाएँ';

  @override
  String settingsWebSearchPickerYourKey(String tier) {
    return 'आपकी कुंजी · $tier';
  }

  @override
  String get settingsWebSearchPickerFree => 'मुफ़्त · कुंजी की ज़रूरत नहीं';

  @override
  String get settingsWebSearchTitle => 'वेब खोज';

  @override
  String get settingsWebSearchOffTitle => 'वेब खोज बंद है';

  @override
  String get settingsWebSearchOpenPrivacy => 'गोपनीयता और नेटवर्क खोलें';

  @override
  String get settingsWebSearchNoneSetUpTitle => 'अभी कोई वेब खोज सेट नहीं है';

  @override
  String get settingsWebSearchNoneSetUpEmpty =>
      'मॉडल को खोजने देने के लिए नीचे कोई प्रोवाइडर सेट करें।';

  @override
  String get settingsWebSearchNoneSetUpPick =>
      'नीचे कोई चुनें। मुफ़्त विकल्प तुरंत काम करते हैं; बेहतर परिणामों के लिए कुंजी जोड़ें।';

  @override
  String get settingsWebSearchSetUpAnother => 'दूसरा सेट करें';

  @override
  String get settingsWebSearchAddKeyShort => 'कुंजी जोड़ें';

  @override
  String get settingsWebSearchAddServerShort => 'सर्वर जोड़ें';

  @override
  String get settingsWebSearchUseWebSearch => 'वेब खोज उपयोग करें';

  @override
  String get settingsWebSearchAllConnectors => 'सभी कनेक्टर';

  @override
  String get settingsToolPolicyAutoRun => 'स्वतः चलाएँ';

  @override
  String get settingsAppConnCapabilities => 'क्षमताएँ';

  @override
  String get settingsAppConnDefaultPolicy => 'डिफ़ॉल्ट निष्पादन नीति';

  @override
  String get settingsAppConnConfirmCard => 'पुष्टि कार्ड';

  @override
  String get settingsAppConnRequesting => 'अनुरोध किया जा रहा है...';

  @override
  String get settingsAppConnGrantPermission => 'अनुमति दें';

  @override
  String get settingsAppConnAndroidAppInfo => 'Android ऐप जानकारी';

  @override
  String get settingsAppConnRestrictedTitle =>
      'Android प्रतिबंधित सेटिंग्स (साइडलोड APK)';

  @override
  String get settingsAppConnRestrictedSteps =>
      '1. नीचे \"ऐप जानकारी खोलें\" पर टैप करें\n2. ⋮ मेनू पर टैप करें (या HyperOS/MIUI पर नीचे स्क्रॉल करें)\n3. \"प्रतिबंधित सेटिंग्स की अनुमति दें\" पर टैप करें, फिर यहाँ लौटें';

  @override
  String get settingsAppConnOpenAppInfo => 'ऐप जानकारी खोलें';

  @override
  String get settingsCapCalendarReadTitle => 'इवेंट पढ़ें';

  @override
  String get settingsCapCalendarReadSub => 'आगामी कैलेंडर इवेंट ऑफ़लाइन देखें';

  @override
  String get settingsCapCalendarWriteTitle => 'इवेंट बनाएँ और संपादित करें';

  @override
  String get settingsCapCalendarWriteSub => 'पुष्टि के बाद इवेंट जोड़ें';

  @override
  String get settingsCapSmsDraftTitle => 'SMS ऐप से ड्राफ़्ट (बिना अनुमति)';

  @override
  String get settingsCapSmsDraftSub => 'ड्राफ़्ट के साथ आपका संदेश ऐप खोलता है';

  @override
  String get settingsCapSmsReadTitle => 'सीधे SMS पढ़ें (वैकल्पिक)';

  @override
  String get settingsCapSmsReadSub =>
      'इनबॉक्स के हाल के 5 संदेश पढ़ें (READ_SMS आवश्यक)';

  @override
  String get settingsCapSmsSendTitle => 'सीधे SMS भेजें (वैकल्पिक)';

  @override
  String get settingsCapSmsSendSub =>
      'इनलाइन पुष्टि के बाद भेजें (SEND_SMS आवश्यक)';

  @override
  String get settingsCapClockAlarmTitle => 'अलार्म सेट करें';

  @override
  String get settingsCapClockAlarmSub => 'अलार्म विवरण के साथ घड़ी ऐप खोलें';

  @override
  String get settingsCapClockTimerTitle => 'टाइमर सेट करें';

  @override
  String get settingsCapClockTimerSub => 'काउंटडाउन टाइमर के साथ घड़ी ऐप खोलें';

  @override
  String get settingsCapContactsReadTitle => 'संपर्क खोजें';

  @override
  String get settingsCapContactsReadSub =>
      'अधिकतम 5 मिलते-जुलते संपर्कों की रीड-ओनली खोज';

  @override
  String get settingsCapEmailDraftTitle => 'ईमेल ड्राफ़्ट लिखें';

  @override
  String get settingsCapEmailDraftSub =>
      'आपका ईमेल ऐप खोलता है; कभी चुपचाप नहीं भेजता';

  @override
  String get settingsCapMapsSearchTitle => 'मैप्स खोजें';

  @override
  String get settingsCapMapsSearchSub =>
      'किसी स्थान या पते के लिए मैप्स ऐप खोलता है';

  @override
  String get settingsCapPhoneDialTitle => 'डायलर खोलें';

  @override
  String get settingsCapPhoneDialSub => 'कॉल किए बिना नंबर भरता है';

  @override
  String get settingsCapRemindersTitle => 'लोकल रिमाइंडर शेड्यूल करें';

  @override
  String get settingsCapRemindersSub => 'ऑफ़लाइन रिमाइंडर सूचनाएँ बनाएँ';

  @override
  String get settingsMcpNameOptional => 'नाम (वैकल्पिक)';

  @override
  String get settingsMcpBearerTokenOptional => 'Bearer टोकन (वैकल्पिक)';

  @override
  String get settingsMcpBearerTokenHint => 'Bearer टोकन';

  @override
  String get settingsMcpToolServersTitle => 'MCP टूल सर्वर';

  @override
  String get settingsMcpDiscoveredZero =>
      'कनेक्ट हो गया, लेकिन इस सर्वर ने 0 टूल उपलब्ध कराए।';

  @override
  String settingsMcpDiscoveredTools(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'उपयोग के लिए तैयार $count टूल मिले।',
      one: 'उपयोग के लिए तैयार 1 टूल मिला।',
    );
    return '$_temp0';
  }

  @override
  String get settingsMcpConnectTitle => 'MCP सर्वर कनेक्ट करें';

  @override
  String get settingsMcpEditTitle => 'MCP सर्वर संपादित करें';

  @override
  String get settingsMcpSaveServer => 'सर्वर सहेजें';

  @override
  String get settingsMcpServerNameLabel => 'सर्वर नाम';

  @override
  String get settingsMcpServerUrlLanLabel => 'सर्वर URL (HTTPS या LAN)';

  @override
  String get settingsMcpAuthTokenOptional =>
      'प्रमाणीकरण टोकन (वैकल्पिक, सुरक्षित रूप से संग्रहीत)';

  @override
  String get settingsMcpAuthTokenHint => 'Bearer टोकन या API कुंजी';

  @override
  String get settingsMcpTransportHeader => 'ट्रांसपोर्ट';

  @override
  String get settingsMcpAuthHeaderLabel => 'प्रमाणीकरण हेडर';

  @override
  String get settingsMcpDiscoveringTools => 'टूल खोजे जा रहे हैं…';

  @override
  String get settingsMcpTestDiscoverTools => 'जाँचें और टूल खोजें';

  @override
  String settingsMcpDiscoveredToolsHeader(int count) {
    return 'मिले टूल ($count)';
  }

  @override
  String get settingsMcpTokenSecurityNote =>
      'टोकन डिवाइस के सुरक्षित स्टोरेज में एन्क्रिप्ट रहते हैं और ऊपर दिए गए URL के अलावा कभी इस डिवाइस से बाहर नहीं जाते।';

  @override
  String get settingsExportPasswordError =>
      'पासवर्ड मेल खाने चाहिए और कम से कम 8 अक्षरों के होने चाहिए।';

  @override
  String get settingsExportShareText => 'Blorple निर्यात';

  @override
  String get settingsExportSelectedTitle => 'चयनित निर्यात करें';

  @override
  String settingsExportingChatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count चैट निर्यात की जा रही हैं',
      one: '1 चैट निर्यात की जा रही है',
    );
    return '$_temp0';
  }

  @override
  String get settingsExportFormatLabel => 'फ़ॉर्मैट';

  @override
  String get settingsExportContentHeader => 'सामग्री';

  @override
  String get settingsExportChats => 'चैट निर्यात करें';

  @override
  String get settingsExportPrompts => 'प्रॉम्प्ट निर्यात करें';

  @override
  String get settingsExportSettings => 'सेटिंग्स निर्यात करें';

  @override
  String get settingsExportSelectOneError =>
      'कृपया निर्यात करने के लिए कम से कम एक आइटम चुनें।';

  @override
  String get settingsExportBackupPassword => 'बैकअप पासवर्ड';

  @override
  String get settingsExportPasswordHelper =>
      'कम से कम 8 अक्षर। यह पासवर्ड वापस नहीं पाया जा सकता।';

  @override
  String get settingsExportConfirmPassword => 'पासवर्ड की पुष्टि करें';

  @override
  String get settingsExportCsvInfo =>
      'स्प्रेडशीट के लिए उपयुक्त सभी चैट का सारांश (ID, शीर्षक, मॉडल, तारीख) निर्यात करता है।';

  @override
  String get settingsExportReadableInfo =>
      'पढ़ने या साझा करने के लिए फ़ॉर्मैट किए गए पूर्ण बातचीत लॉग निर्यात करता है।';

  @override
  String get settingsExportButton => 'निर्यात करें';

  @override
  String get settingsFormatEncryptedBackup => 'एन्क्रिप्टेड बैकअप (.pllm)';

  @override
  String get settingsFormatMarkdown => 'Markdown (पठनीय)';

  @override
  String get settingsFormatPdf => 'PDF (दस्तावेज़)';

  @override
  String get settingsImportPasswordFirst =>
      '.pllm फ़ाइल चुनने से पहले बैकअप पासवर्ड दर्ज करें।';

  @override
  String get settingsImportInvalidFormat => 'अमान्य बैकअप फ़ॉर्मैट';

  @override
  String settingsImportReadError(String error) {
    return 'फ़ाइल पढ़ने में त्रुटि: $error';
  }

  @override
  String settingsImportSuccessSummary(int chats, int prompts, int settings,
      int personas, int skills, int memories) {
    return '$chats चैट, $prompts प्रॉम्प्ट, $settings सेटिंग्स, $personas पर्सोना, $skills स्किल और $memories मेमोरी आयात की गईं।';
  }

  @override
  String settingsImportFailed(String error) {
    return 'आयात विफल रहा: $error';
  }

  @override
  String get settingsImportDescription =>
      'एन्क्रिप्टेड .pllm बैकअप पुनर्स्थापित करें, या पुराना प्लेनटेक्स्ट JSON निर्यात आयात करें।';

  @override
  String get settingsImportOverwriteNote =>
      'इस फ़ोन की नई चैट और नोट्स बनी रहती हैं। बैकअप के बाद हटाई गई चैट वापस आ जाती हैं। सेटिंग्स, पर्सोना और प्रॉम्प्ट बैकअप से लिए जाते हैं।';

  @override
  String get settingsImportPasswordLabel =>
      '.pllm फ़ाइलों के लिए बैकअप पासवर्ड';

  @override
  String get settingsImportFileFound => 'बैकअप फ़ाइल मिली:';

  @override
  String get settingsImportSystemPrompts => 'सिस्टम प्रॉम्प्ट';

  @override
  String get settingsImportReadyQuestion => 'आयात करने के लिए तैयार?';

  @override
  String get settingsImportSelectFile => 'फ़ाइल चुनें';

  @override
  String get settingsImportButton => 'आयात करें';

  @override
  String settingsModelSaved(String model) {
    return '$model की सेटिंग्स सहेजी गईं';
  }

  @override
  String get settingsModelSelectPromptTitle => 'सिस्टम प्रॉम्प्ट चुनें';

  @override
  String get settingsModelNoPresets =>
      'कोई प्रीसेट नहीं मिला। सेटिंग्स > प्रॉम्प्ट में एक बनाएँ।';

  @override
  String settingsModelDialogTitle(String model) {
    return 'सेटिंग्स: $model';
  }

  @override
  String get settingsModelLoadPreset => 'प्रीसेट लोड करें';

  @override
  String get settingsModelPromptHint => 'सिस्टम प्रॉम्प्ट दर्ज करें...';

  @override
  String get settingsModelAdvancedParams => 'उन्नत पैरामीटर';

  @override
  String get settingsModelChatGptManagedNote =>
      'ChatGPT प्लान उपयोग में है। ChatGPT प्लान मॉडल के लिए सैंपलिंग स्लाइडर (तापमान, Top P, Top K) OpenAI Responses API द्वारा स्वतः प्रबंधित होते हैं।';

  @override
  String get settingsModelTempHint =>
      'अधिक मान आउटपुट को ज़्यादा विविध और रचनात्मक बनाते हैं।';

  @override
  String get settingsModelTopKHint =>
      'अगले टोकन चयन को सबसे संभावित शीर्ष K टोकन तक सीमित करता है।';

  @override
  String get settingsToolExecutionPolicy => 'निष्पादन नीति';

  @override
  String get settingsToolPolicyAskFirst => 'पहले पूछें';

  @override
  String get settingsToolPolicyDisabled => 'अक्षम';

  @override
  String get settingsToolPersonaAccess => 'पर्सोना पहुँच';

  @override
  String get settingsToolPersonaScopeHint =>
      'छोटे लोकल मॉडल को सटीक रखने के लिए प्रति पर्सोना 3 से 5 टूल सीमित रखें।';

  @override
  String get settingsToolAllPersonasNote =>
      'सभी पर्सोना के लिए उपलब्ध। विशिष्ट पर्सोना तक सीमित करने के लिए इसे बंद करें।';

  @override
  String get settingsToolNoCustomPersonas =>
      'अभी कोई कस्टम पर्सोना कॉन्फ़िगर नहीं है।';

  @override
  String get settingsToolBadgeAppHandoff => 'ऐप हैंडऑफ़';

  @override
  String get settingsTinyRouterSheetTitle => 'तेज़ टूल राउटर (270M)';

  @override
  String get settingsTinyRouterUseActive => 'सक्रिय चैट मॉडल उपयोग करें';

  @override
  String get settingsTinyRouterNoModels => 'कोई छोटा मॉडल इंस्टॉल नहीं है।';

  @override
  String get settingsTinyRouterRecommended => 'अनुशंसित';

  @override
  String get settingsTinyRouterSectionTitle => 'तेज़ टूल राउटर';

  @override
  String get settingsStatsWeeklyActivity => 'साप्ताहिक गतिविधि';

  @override
  String replyNothingSaved(String service) {
    return '$service में कुछ भी सहेजा नहीं गया।';
  }

  @override
  String get replyNothingSavedFolder => 'फ़ोल्डर में कुछ भी सहेजा नहीं गया।';

  @override
  String get settingsManageProfile => 'प्रोफ़ाइल प्रबंधित करें';

  @override
  String get settingsDefaultUserName => 'Blorple उपयोगकर्ता';

  @override
  String get settingsCustomizeExperience => 'मेरा अनुभव कस्टमाइज़ करें';

  @override
  String get settingsThinkingToolsDisplay => 'सोच और टूल का प्रदर्शन';

  @override
  String get settingsNotesTitle => 'नोट्स';

  @override
  String get settingsAudioSpeech => 'ऑडियो और स्पीच';

  @override
  String get settingsAllRecordings => 'सभी रिकॉर्डिंग';

  @override
  String get settingsSoonBadge => 'जल्द';

  @override
  String get settingsChatsLocalData => 'चैट और लोकल डेटा';

  @override
  String get settingsSystemTitle => 'सिस्टम, बेंचमार्क और अपडेट';

  @override
  String get settingsSystemPlayTitle => 'सिस्टम और बेंचमार्क';

  @override
  String get settingsBuyCoffee => 'मुझे एक कॉफ़ी पिलाएँ';

  @override
  String get settingsSponsor => 'प्रायोजित करें';

  @override
  String get settingsFaqGuide => 'सामान्य प्रश्न और सेटअप गाइड';

  @override
  String get settingsReplayOnboarding => 'ऑनबोर्डिंग फिर से देखें';

  @override
  String get settingsPrivacyPolicy => 'गोपनीयता नीति';

  @override
  String get settingsTerms => 'सेवा की शर्तें';

  @override
  String get settingsAbout => 'Blorple के बारे में';

  @override
  String get settingsLicenses => 'ओपन-सोर्स लाइसेंस';

  @override
  String get chatMenuContext => 'कॉन्टेक्स्ट';

  @override
  String get settingsBadgeOffline => 'ऑफ़लाइन';

  @override
  String get modelRetiredTitle => 'यह मॉडल अब नहीं चलता';

  @override
  String get modelRetiredBody =>
      'यह पुराने फ़ॉर्मैट में है। इसे हटाएँ और नया मॉडल डाउनलोड करें।';

  @override
  String get modelRetiredFormat => 'पुराना फ़ॉर्मैट';

  @override
  String get memoriesTitle => 'स्मृतियाँ';

  @override
  String get memoriesAuto => 'चैट से तथ्य याद रखें';

  @override
  String get memoriesAdd => 'स्मृति जोड़ें';

  @override
  String get memoriesEmpty => 'अभी कोई स्मृति नहीं';

  @override
  String get memoriesFact => 'क्या याद रखना है';

  @override
  String get memoriesCategory => 'श्रेणी';

  @override
  String get memoriesAll => 'सभी';

  @override
  String get memoriesTypeFact => 'निजी तथ्य';

  @override
  String get memoriesTypePreference => 'पसंद';

  @override
  String get memoriesTypeProject => 'प्रोजेक्ट';

  @override
  String get memoriesTypePerson => 'व्यक्ति';

  @override
  String get memoriesTypeGoal => 'लक्ष्य';

  @override
  String get memoriesTypeStyle => 'लेखन शैली';

  @override
  String get memoriesTypeInstruction => 'निर्देश';

  @override
  String get memoriesDelete => 'हटाएँ';

  @override
  String get compareModelsTitle => 'मॉडलों की तुलना करें';

  @override
  String get compareModelsNeedTwo => 'तुलना के लिए दूसरा मॉडल जोड़ें';

  @override
  String get compareModelsPrompt => 'दोनों के लिए सवाल';

  @override
  String get compareModelsFirst => 'पहला मॉडल';

  @override
  String get compareModelsSecond => 'दूसरा मॉडल';

  @override
  String get compareModelsRun => 'तुलना करें';

  @override
  String get compareModelsUse => 'चैट में इस्तेमाल करें';

  @override
  String get compareModelsNoText => 'कोई जवाब नहीं';

  @override
  String compareModelsSeconds(String seconds) {
    return '$seconds से.';
  }

  @override
  String compareModelsSpeed(String speed) {
    return '$speed टोकन/से.';
  }

  @override
  String compareModelsTokens(int count) {
    return '$count टोकन';
  }

  @override
  String compareModelsFailed(String error) {
    return 'काम नहीं किया: $error';
  }

  @override
  String get phoneControlSetUp => 'फ़ोन कंट्रोल सेट अप करें';

  @override
  String get phoneControlStepInstall => 'ऐप इंस्टॉल करें';

  @override
  String get phoneControlStepConnect => 'उसे अपने मॉडल से कनेक्ट करें';

  @override
  String get phoneControlStepSwitch => 'Android में स्विच चालू करें';

  @override
  String get phoneControlSwitchHelp =>
      'फ़ोन कंट्रोल खुलेगा और दिखाएगा कि वह कहां है।';

  @override
  String get phoneControlInstall => 'इंस्टॉल करें';

  @override
  String get phoneControlTurnOn => 'चालू करें';

  @override
  String get phoneControlInstallAllow =>
      'Blorple से इंस्टॉल की अनुमति दें, फिर वापस आएं। आगे का काम अपने आप होगा।';

  @override
  String get phoneControlInstallFailed =>
      'यह नहीं हो पाया। फिर कोशिश करें या GitHub से लें।';

  @override
  String get phoneControlGithub => 'GitHub खोलें';

  @override
  String get phoneControlTitle => 'फ़ोन कंट्रोल';

  @override
  String get phoneControlAbout =>
      'यह GitHub पर मिलने वाला अलग ऐप है, Android 11 या नए के लिए। यह आपके यहां के मॉडल से आपके दूसरे ऐप में काम करता है।';

  @override
  String get remindersTitle => 'रिमाइंडर';

  @override
  String get remindersEmpty => 'कोई रिमाइंडर नहीं';

  @override
  String get reminderNew => 'नया रिमाइंडर';

  @override
  String get reminderEdit => 'रिमाइंडर बदलें';

  @override
  String get reminderDate => 'तारीख';

  @override
  String get reminderDeleteTitle => 'रिमाइंडर मिटाएं?';

  @override
  String get reminderNeedsTitle => 'शीर्षक लिखें।';

  @override
  String get reminderPast => 'आने वाला समय चुनें।';

  @override
  String get reminderNotAllowed =>
      'पहले Android सेटिंग में Blorple की सूचनाओं की अनुमति दें।';

  @override
  String get replySettingsPersona => 'पर्सोना का डिफ़ॉल्ट';

  @override
  String get phoneControlOpen => 'फ़ोन कंट्रोल खोलें';

  @override
  String get phoneControlConnect =>
      'फ़ोन कंट्रोल यहां एक बार पूछेगा कि क्या वह आपके मॉडल इस्तेमाल कर सकता है।';

  @override
  String get phoneControlRemoveConfirm =>
      'दोबारा जोड़ने तक यह आपके मॉडल इस्तेमाल नहीं कर पाएगा।';

  @override
  String get composerRequestApproval => 'मंज़ूरी माँगें';

  @override
  String get composerCustomApproval => 'कस्टम मंज़ूरी';

  @override
  String get composerApprovalTooltip => 'टूल की मंज़ूरी';

  @override
  String get composerWorkInFolder => 'फ़ोल्डर में काम करें';

  @override
  String get composerWorkInProject => 'प्रोजेक्ट में काम करें';

  @override
  String get composerRunWithoutAsking => 'बिना पूछे चलाएँ';

  @override
  String get composerRunWithoutAskingTitle => 'टूल को बिना पूछे चलने दें?';

  @override
  String get composerRunWithoutAskingBody =>
      'इस चैट में टूल बिना पहले पूछे नोट्स, फ़ाइलें, आपका कैलेंडर और जुड़े ऐप बदल सकते हैं। लिंक खोलने, कॉल करने और मैसेज पढ़ने या भेजने से पहले फिर भी पूछा जाएगा।';

  @override
  String get composerRunWithoutAskingAllow => 'अनुमति दें';

  @override
  String get composerConnectApps => 'ऐप जोड़ें';

  @override
  String get composerReasoning => 'रीज़निंग';

  @override
  String picturesLoadFrom(String host) {
    return '$host से तस्वीरें लोड करें';
  }

  @override
  String get comingSoonBadge => 'जल्द';

  @override
  String get imageStudioSoonTitle => 'विकास जारी है';

  @override
  String get imageStudioSoonBody =>
      'Image Studio Blorple के किसी आने वाले वर्शन में मिलेगा।';
}
