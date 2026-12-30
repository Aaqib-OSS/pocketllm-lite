// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get cancel => 'रद्द करें';

  @override
  String get phoneTitle => 'फ़ोन कंट्रोल';

  @override
  String get phoneIntro =>
      'स्क्रीन पढ़ता है और आपके ऐप में टैप, स्क्रॉल और टाइप करता है, सिर्फ़ तब तक जब आपका शुरू किया काम चल रहा हो।';

  @override
  String get phoneIntroModel =>
      'आपके मॉडल को उन ऐप की स्क्रीन का टेक्स्ट मिलता है जिन्हें आप अनुमति देते हैं, और चालू करने पर तस्वीरें भी। ऑनलाइन मॉडल के साथ यह आपके फ़ोन से बाहर जाता है।';

  @override
  String get phoneIntroAsk =>
      'नया ऐप इस्तेमाल करने से पहले, और भेजने, पोस्ट करने, कॉल करने या मिटाने से पहले पूछता है।';

  @override
  String get phoneIntroNever =>
      'सेटिंग, बैंक, पेमेंट या पासवर्ड ऐप कभी नहीं खोलता। पासवर्ड कभी टाइप नहीं करता और भुगतान नहीं करता। फ़ोन ऐप आपकी अनुमति के बिना बंद रहता है।';

  @override
  String get phoneHero => 'मैं क्या करूं?';

  @override
  String get phoneTapToTalk => 'बोलने के लिए टैप करें';

  @override
  String get phoneListening => 'सुन रहा है';

  @override
  String get phoneExamples => 'आज़माएं';

  @override
  String get phoneExampleMusic => 'YouTube पर सुकून देने वाला संगीत चलाओ';

  @override
  String get phoneExampleMaps => 'Maps में पास की बेकरी ढूंढो';

  @override
  String get phoneOptions => 'विकल्प';

  @override
  String get phoneSlow => 'धीमे चरण';

  @override
  String get phoneAloud => 'चरण बोलकर सुनाएं';

  @override
  String get phoneIntroTitle => 'Blorple आपके लिए फ़ोन चला सकता है';

  @override
  String get phoneIntroStop =>
      'काम के दौरान आपका टच ऐप तक नहीं पहुंचता। खुद चलाने के लिए पॉज़ पर, बंद करने के लिए क्रॉस पर टैप करें। मॉडल गलती कर सकता है, इसलिए देखते रहें कि वह क्या करता है।';

  @override
  String get phoneGreyedHelp =>
      'स्टोर के बाहर से आए ऐप के लिए Android यह स्विच रोक देता है। अगले पेज पर ऊपर तीन बिंदुओं पर टैप करें, फिर प्रतिबंधित सेटिंग की अनुमति दें चुनें।';

  @override
  String get phoneTurnOffConfirm =>
      'इससे Android सेटिंग का स्विच भी बंद हो जाता है। फिर इस्तेमाल करने के लिए उसे वहीं चालू करना होगा।';

  @override
  String get setupStart => 'सेट अप करें';

  @override
  String get setupTitle => 'बस तीन कदम और यह तैयार है';

  @override
  String get setupBlorple => 'Blorple इंस्टॉल करें';

  @override
  String get setupModels => 'अपने मॉडल कनेक्ट करें';

  @override
  String get setupSwitch => 'Android में स्विच चालू करें';

  @override
  String setupSwitchHelp(String name) {
    return '$name चुनें, उसे चालू करें और अनुमति दें पर टैप करें। अगर पहले सूची दिखे, तो डाउनलोड किए गए ऐप या इंस्टॉल किए गए ऐप में देखें। यह ऐप अपने आप फिर खुल जाएगा।';
  }

  @override
  String get setupAppInfo => 'ऐप की जानकारी खोलें';

  @override
  String get phoneTurnOff => 'फ़ोन कंट्रोल बंद करें';

  @override
  String get phoneNotNow => 'अभी नहीं';

  @override
  String get phoneOpenSettings => 'Android सेटिंग खोलें';

  @override
  String get phoneGreyedOut => 'क्या स्विच धूसर है?';

  @override
  String get phoneNoModel => 'पहले Blorple में एक मॉडल जोड़ें।';

  @override
  String get phoneModel => 'मॉडल';

  @override
  String get phoneImages => 'स्क्रीनशॉट भेजें';

  @override
  String get phoneApps => 'ऐप';

  @override
  String get phoneAppAllowed => 'अनुमति है';

  @override
  String get phoneAppNever => 'कभी नहीं';

  @override
  String get phoneAppAsk => 'पूछें';

  @override
  String get phoneMode => 'अनुमतियां';

  @override
  String get phoneModeAuto => 'ऑटो';

  @override
  String get phoneModeBypass => 'सब छोड़ें';

  @override
  String get phoneModeAskHelp =>
      'नया ऐप इस्तेमाल करने से पहले, और भेजने, पोस्ट करने, कॉल करने या मिटाने से पहले पूछता है।';

  @override
  String get phoneModeAutoHelp =>
      'ऐप बिना पूछे इस्तेमाल करता है। भेजने, पोस्ट करने, कॉल करने या मिटाने से पहले फिर भी पूछता है।';

  @override
  String get phoneModeBypassHelp =>
      'सब कुछ बिना पूछे करता है। पासवर्ड, भुगतान और बैंक ऐप आपके ही हाथ में रहते हैं।';

  @override
  String get phoneBypassTitle => 'सभी सवाल छोड़ें?';

  @override
  String get phoneBypassConfirm =>
      'यह कोई भी ऐप इस्तेमाल करेगा और बिना पूछे भेजेगा, पोस्ट करेगा या मिटाएगा। मॉडल गलती कर सकता है, और ऐप या वेब पेज का टेक्स्ट उसे धोखा दे सकता है। देखते रहें कि यह क्या करता है।';

  @override
  String get phoneTask => 'काम';

  @override
  String get phoneTaskHint => '10 मिनट का टाइमर लगाओ';

  @override
  String get phoneStart => 'शुरू करें';

  @override
  String get phoneStop => 'रोकें';

  @override
  String get phoneNotReady => 'पहले फ़ोन कंट्रोल खोलें और Blorple से जोड़ें।';

  @override
  String get phoneStarting => 'शुरू हो रहा है';

  @override
  String get phoneContinue => 'जारी रखें';

  @override
  String get phoneOnce => 'एक बार अनुमति दें';

  @override
  String get phoneAlways => 'हमेशा अनुमति दें';

  @override
  String get phoneAllow => 'अनुमति दें';

  @override
  String get phoneNo => 'अनुमति न दें';

  @override
  String phoneAskApp(String app) {
    return 'क्या Blorple को $app इस्तेमाल करने दें?';
  }

  @override
  String phoneAskTap(String button, String app) {
    return '$app में \"$button\" पर टैप करें?';
  }

  @override
  String phoneAskEnter(String app) {
    return '$app में Enter दबाएं? इससे टेक्स्ट भेजा जा सकता है।';
  }

  @override
  String get phoneUnnamedButton => 'बिना नाम का बटन';

  @override
  String phoneYourTurn(String app) {
    return 'आपकी बारी: $app में यह चरण खुद पूरा करें, फिर जारी रखें पर टैप करें।';
  }

  @override
  String get phoneStopped => 'रोका गया';

  @override
  String get phoneDone => 'हो गया';

  @override
  String get phoneStuck => 'रोका गया: वही चरण बार-बार विफल हुआ।';

  @override
  String get phoneTooLong => 'रोका गया: काम में बहुत समय लगा।';

  @override
  String get phoneModelConfused =>
      'यह मॉडल चरणों का पालन नहीं कर सका। कोई बड़ा मॉडल आज़माएं।';

  @override
  String get phoneModelFailed =>
      'मॉडल ने जवाब नहीं दिया। Blorple में जांचें और फिर कोशिश करें।';

  @override
  String get linkGet =>
      'फ़ोन कंट्रोल उन्हीं मॉडल का इस्तेमाल करता है जो आपने Blorple में सेट किए हैं।';

  @override
  String get linkGetButton => 'Blorple पाएं';

  @override
  String get linkOldTitle => 'Blorple अपडेट करें';

  @override
  String get linkOld => 'फ़ोन कंट्रोल के लिए Blorple का नया वर्शन चाहिए।';

  @override
  String get linkConnect =>
      'Blorple आपसे एक बार पूछता है कि यह ऐप आपके मॉडल इस्तेमाल कर सकता है या नहीं।';

  @override
  String get linkConnectButton => 'कनेक्ट करें';

  @override
  String get linkConnecting => 'Blorple से कनेक्ट हो रहा है';

  @override
  String get linkOpen => 'Blorple खोलें';

  @override
  String updateTo(String version) {
    return '$version पर अपडेट करें';
  }

  @override
  String get updateCheck => 'अपडेट देखें';

  @override
  String get updateAllow =>
      'इस ऐप से इंस्टॉल की अनुमति दें, फिर वापस आकर दोबारा अपडेट पर टैप करें।';

  @override
  String get updateFailed => 'अपडेट नहीं हुआ। बाद में फिर कोशिश करें।';

  @override
  String get wakeTitle => 'वेक वर्ड';

  @override
  String get wakeSetUp => 'वेक वर्ड सेट करें';

  @override
  String get wakeName => 'आप इसे क्या बुलाना चाहते हैं?';

  @override
  String wakeSay(String words) {
    return '“$words” बोलें';
  }

  @override
  String get wakeQuiet => 'सुनाई नहीं दिया। फिर से बोलें।';

  @override
  String get wakeShort =>
      'यह बहुत छोटा है। दो शब्द रखें, जैसे “हेलो ब्लॉर्पल”।';

  @override
  String get wakeDifferent => 'यह अलग सुनाई दिया। फिर से बोलें।';

  @override
  String get wakeBusy => 'कोई दूसरा ऐप माइक्रोफ़ोन इस्तेमाल कर रहा है।';

  @override
  String wakeDone(String words) {
    return 'आज़माएं: कमरे के दूसरे कोने से “$words” बोलें।';
  }

  @override
  String get wakeLocked => 'लॉक होने पर जवाब दें';

  @override
  String get wakeEase => 'प्रतिक्रिया';

  @override
  String get wakeCareful => 'कम';

  @override
  String get wakeNormal => 'सामान्य';

  @override
  String get wakeEasily => 'आसानी से';

  @override
  String get wakeTeach => 'फिर से सिखाएं';

  @override
  String get wakeAbout =>
      'यह हर समय सुनता है, लेकिन सिर्फ़ इसी फ़ोन पर, और कोई रिकॉर्डिंग नहीं रखता। Android माइक्रोफ़ोन का निशान दिखाता है और थोड़ी बैटरी खर्च होती है। आपके जैसी आवाज़ वाला कोई और भी इसे जगा सकता है।';

  @override
  String get wakeAllow => 'पहले इस ऐप को माइक्रोफ़ोन की अनुमति दें।';

  @override
  String get wakeFinish => 'हो गया';

  @override
  String get historyTitle => 'इतिहास';

  @override
  String get historyEmpty => 'अभी कोई काम नहीं';

  @override
  String get historyToday => 'आज';

  @override
  String get historyYesterday => 'कल';

  @override
  String get historyAgain => 'फिर से करें';

  @override
  String get historyDelete => 'मिटाएं';

  @override
  String get historyDeleteConfirm =>
      'यह काम और इसके चरण इस फ़ोन से मिट जाएंगे। इसे वापस नहीं लाया जा सकता।';

  @override
  String get historyClear => 'इतिहास मिटाएं';

  @override
  String get historyClearConfirm =>
      'सभी काम और उनके चरण इस फ़ोन से मिट जाएंगे। इन्हें वापस नहीं लाया जा सकता।';

  @override
  String didOpen(String what) {
    return '$what खोला';
  }

  @override
  String didTap(String what) {
    return '$what पर टैप किया';
  }

  @override
  String didHold(String what) {
    return '$what को दबाए रखा';
  }

  @override
  String didType(String what) {
    return '“$what” टाइप किया';
  }

  @override
  String get didScroll => 'स्क्रॉल किया';

  @override
  String get didBack => 'वापस गया';

  @override
  String get didHome => 'होम स्क्रीन पर गया';

  @override
  String get sideButton => 'साइड बटन';

  @override
  String get stepAside => 'बैंकिंग ऐप के लिए बंद करें';

  @override
  String get quickStart => 'कहीं से भी शुरू करें';

  @override
  String get quickTile => 'क्विक सेटिंग में जोड़ें';

  @override
  String get quickAssistant => 'असिस्टेंट बनाएं';

  @override
  String get volumeKeys => 'दोनों वॉल्यूम बटन से खोलें';

  @override
  String nowOpen(String what) {
    return '$what खोल रहा है';
  }

  @override
  String nowTap(String what) {
    return '$what पर टैप कर रहा है';
  }

  @override
  String nowHold(String what) {
    return '$what को दबाए रख रहा है';
  }

  @override
  String nowType(String what) {
    return '“$what” टाइप कर रहा है';
  }

  @override
  String get nowScroll => 'स्क्रॉल कर रहा है';

  @override
  String get nowBack => 'वापस जा रहा है';

  @override
  String get nowHome => 'होम स्क्रीन पर जा रहा है';

  @override
  String get nowWait => 'स्क्रीन का इंतज़ार कर रहा है';

  @override
  String sendTo(String text, String name) {
    return '$name को \"$text\" भेजें?';
  }

  @override
  String get sendNow => 'भेजें';

  @override
  String get sendCancel => 'रद्द करें';

  @override
  String alreadyOn(String name) {
    return '$name पहले से चालू है';
  }

  @override
  String alreadyOff(String name) {
    return '$name पहले से बंद है';
  }
}
