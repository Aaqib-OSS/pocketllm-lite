import 'phone_action.dart';
import 'phone_screen.dart';

/// What has to happen before an action may run.
enum PhoneVerdict {
  allow,

  /// The user taps Allow first.
  confirm,

  /// Only the user may do this: passwords, codes and payments.
  userOnly,
}

/// How much Blorple asks. Every other rule holds in all of them: passwords,
/// payments, blocked apps and Android's own questions stay the user's.
enum PhoneMode {
  /// Before a new app, and before it sends, posts, calls or deletes.
  ask,

  /// Only before it sends, posts, calls or deletes.
  auto,

  /// Never.
  bypass,
}

/// The rules that hold whatever the model says. They look at the real control
/// on the screen, never at the model's description of it.
abstract final class PhoneGuard {
  /// Apps Blorple never acts in. Settings, installers and the Play Store are
  /// refused again in the Android service, which this list cannot loosen.
  static bool isSensitiveApp(String package, String label) =>
      _sensitive[(package, label)] ??= isOwnersStep(package) ||
          isMoneyApp(package, label) ||
          _secretPackage.hasMatch(package.toLowerCase()) ||
          _secretLabel.hasMatch(label.toLowerCase());

  /// The answers so far. They depend on nothing but the two names.
  static final _sensitive = <(String, String), bool>{};
  static final _money = <(String, String), bool>{};

  /// Banks, brokers, wallets and payment apps.
  static bool isMoneyApp(String package, String label) =>
      _money[(package, label)] ??= _looksLikeMoney(package, label);

  static bool _looksLikeMoney(String package, String label) =>
      _moneyPackage.hasMatch(package.toLowerCase()) ||
      _moneyLabel.hasMatch(label.toLowerCase()) ||
      _bankPackage.hasMatch(package.toLowerCase()) ||
      _bankLabel.hasMatch(label.toLowerCase());

  /// Sheets Android puts over an app: permissions, saved passwords, and Google
  /// sign-in and payment. The user answers them, then the task goes on.
  static bool isOwnersStep(String package) => const {
        'com.android.permissioncontroller',
        'com.google.android.permissioncontroller',
        'com.android.credentialmanager',
        'com.google.android.gms',
      }.contains(package);

  /// Apps that stay closed until the user allows them under Apps: a call costs
  /// money and reaches a person at once.
  static bool isBlockedByDefault(String package) =>
      _dialer.hasMatch(package.toLowerCase());

  static final _dialer = RegExp(
    r'(^|[._])(dialer|incallui|telecom|truecaller|phone)($|[._])',
  );

  static final _moneyPackage = RegExp(
    r'(^|[._])(\w*bank\w*|\w*wallet\w*|paisa|'
    r'payments?|paypal\w*|venmo|cashapp|squareup|revolut|n26|number26|klarna|'
    r'transferwise|wise|phonepe|paytm|paytmbank|sparkasse|starfinanz\w*|alipay\w*|'
    r'coinbase|binance|kraken|metamask|trustwallet|crypto\w*|robinhood|etoro|'
    r'traderepublic)($|[._])',
  );
  static final _secretPackage = RegExp(
    r'(^|[._])(authenticator\w*|\w*authenticator|authy|onepassword\w*|'
    r'agilebits|bitwarden|lastpass|dashlane|keepass\w*|keepassdroid|enpass|'
    r'protonpass|password\w*|settings|packageinstaller|permissioncontroller)'
    r'($|[._])',
  );
  static final _moneyLabel = RegExp(
    r'\b(bank|banking|banco|banque|sparkasse|wallet|paypal|google pay|gpay|'
    r'samsung pay|paytm|phonepe|alipay|venmo|cash app|revolut|n26|klarna|wise|'
    r'trade republic|crypto|coinbase|binance)\b'
    r'|支付宝|银行|銀行|은행|बैंक',
  );
  static final _secretLabel = RegExp(
    r'\b(authenticator|password|passwords|1password|bitwarden|lastpass|dashlane|'
    r'keepass\w*|settings)\b',
  );

  // Banks, brokers and payment apps that do not say so in their name.
  static final _bankPackage = RegExp(
    r'(^|[._])(chase|wf|wellsfargo\w*|bofa|capitalone|citi|citimobile|zelle\w*|'
    r'americanexpress|discoverfinancial|sofi|onedebit|schwab\w*|fidelity|vanguard|'
    r'dkb\w*|ing|ingdiba|comdirect|pwcc|consors\w*|fiducia|vrnetworld|targo\w*|'
    r'santander\w*|scalable|bunq|getmondo|starling\w*|hsbc\w*|barclays\w*|'
    r'grppl|natwest|nationwide|monese|sbi|sbifreedomplus|lotusintouch|hdfc\w*|'
    r'icici\w*|axis|kotak\w*|npci|upiapp|dreamplug|mobikwik\w*|zerodha|groww|'
    r'bbva\w*|lacaixa|bizum|boursorama|bnpparibas|creditagricole|societegenerale|'
    r'lydia|swedbank|swish|bankid|unicredit|intesasanpaolo|satispay|mufg\w*|smbc\w*|'
    r'paypay|kbstar|shinhan\w*|wooribank|republica|icbc\w*|chinamworld|cmb|nubank|'
    r'itau\w*|bradesco\w*|mercadopago|picpay|wealthsimple|commbank|anz|westpac)'
    r'($|[._])',
  );
  static final _bankLabel = RegExp(
    r'\b(chase|wells fargo|bofa|capital one|citi|citibank|zelle|amex|american express|'
    r'chime|sofi|schwab|dkb|ing|comdirect|consorsbank|vr ?banking\w*|targobank|'
    r'santander|scalable|bunq|monzo|starling|hsbc|barclays|natwest|yono|sbi|hdfc|'
    r'icici|imobile|axis mobile|kotak|bhim|cred|mobikwik|zerodha|groww|'
    r'bbva|caixabank\w*|bizum|boursorama|boursobank|bnp|unicredit|satispay|swish|'
    r'nubank|ita[uú]|bradesco|mercado pago|commbank|westpac|broker|brokerage)\b'
    r'|토스|신한|국민은행|微信支付',
  );

  static final _secretField = RegExp(
    r'\b(pass ?word|pass ?code|pass ?phrase|passwort|contrase\w*|mot de passe|'
    r'pin|pin code|otp|one[- ]time|verification code|security code|2fa|'
    r'cvv|cvc|card number|kartennummer|expiry|expiration|iban|account number|'
    r'routing number|ssn|social security)\b|密码|验证码|パスワード|暗証|認証コード|'
    r'비밀번호|인증번호|पासवर्ड|ओटीपी',
  );

  static final _cardField = RegExp(
    r'\b(cvv|cvc|card number|kartennummer|n[uú]mero de tarjeta|'
    r'num[eé]ro de carte|iban)\b|卡号|カード番号|카드 번호',
  );

  static final _pay = RegExp(
    r'\b(pay|pay now|buy|buy now|purchase|place (your |the |my |an )?order|order now|order and pay|'
    r'check ?out|place (your |a )?bid|bid now|start (your |my )?(free )?trial|'
    r'subscribe|donate|transfer|send money|top up|comprar|pagar|kaufen|bezahlen|'
    r'zahlungspflichtig|bestellen|acheter|payer|commander)\b'
    r'|支付|付款|购买|支払|購入|注文|결제|구매|भुगतान|खरीद',
  );

  static final _price = RegExp(
    r'[$€£¥₹₩]\s?\d|\d\s?([$€£¥₹₩]|(usd|eur|gbp|inr|jpy|krw)\b)',
  );

  static final _consequence = RegExp(
    r'\b(send|post|publish|share|reply|tweet|comment|call|dial|video call|'
    r'delete|remove|erase|clear all|reset|discard|trash|archive|unsend|submit|'
    r'order|request|renew|upgrade|confirm|accept|agree|allow|grant|install|uninstall|update|book|reserve|'
    r'invite|follow|unfollow|block|report|join|leave|sign out|log out|logout|'
    r'sign in|log in|login|sign up|register|apply|upload|save changes|turn off|'
    r'enviar|publicar|compartir|llamar|eliminar|borrar|aceptar|confirmar|instalar|'
    r'senden|teilen|anrufen|l[oö]schen|entfernen|best[aä]tigen|annehmen|'
    r'installieren|ver[oö]ffentlichen|absenden|envoyer|publier|partager|appeler|'
    r'supprimer|confirmer|accepter|installer)\b'
    r'|发送|發送|发布|分享|删除|拨打|呼叫|提交|确认|同意|安装|送信|投稿|共有|削除|'
    r'発信|確認|同意|インストール|보내기|전송|게시|공유|삭제|전화|확인|동의|설치|'
    r'भेजें|पोस्ट|साझा|हटाएं|कॉल|पुष्टि|स्वीकार|इंस्टॉल',
  );

  static final _search = RegExp(
    r'\b(search|find|look up|address bar|url|suche\w*|buscar|rechercher?)\b'
    r'|搜索|検索|검색|खोज',
  );

  static String _words(PhoneElement e) =>
      '${e.label} ${e.hint} ${_split(e.name)}'.toLowerCase();

  /// `sendButton` and `send_button` both become `send button`.
  static String _split(String name) => name
      .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll(RegExp(r'[_\-.]+'), ' ');

  static bool isSecretField(PhoneElement e) =>
      e.isPassword || (e.isField && _secretField.hasMatch(_words(e)));

  /// A screen that asks for card or account details.
  static bool isPaymentScreen(PhoneScreen screen) =>
      screen.elements.any((e) => e.isField && _cardField.hasMatch(_words(e)));

  /// Checks [action] against the control it would touch. [typed] is true when
  /// this task has typed something in the app that is open.
  static PhoneVerdict check(
    PhoneAction action,
    PhoneScreen screen, {
    required bool typed,
  }) {
    final element = screen.element(action.element);
    switch (action.type) {
      case PhoneActionType.type:
        if (element == null) return PhoneVerdict.allow;
        if (isSecretField(element) || hasCardNumber(action.text)) {
          return PhoneVerdict.userOnly;
        }
        // Enter sends the message in many apps; a search box is harmless.
        final sends = action.enter || action.text.contains('\n');
        return sends && !_search.hasMatch(_words(element))
            ? PhoneVerdict.confirm
            : PhoneVerdict.allow;
      case PhoneActionType.tap:
      case PhoneActionType.hold:
        if (element == null || element.isField) return PhoneVerdict.allow;
        // A whole message or news story mentions such words without being a
        // button for them. Its first words and its name still count.
        final label = element.label.toLowerCase();
        final words = label.split(RegExp(r'\s+'));
        final visible = words.length > 6 ? words.take(2).join(' ') : label;
        final text = '$visible ${_split(element.name)}'.toLowerCase();
        // A long label with a price is a pay button, not a message.
        if (_pay.hasMatch(text) ||
            (_pay.hasMatch(label) && _price.hasMatch(label))) {
          return PhoneVerdict.userOnly;
        }
        if (_consequence.hasMatch(text)) return PhoneVerdict.confirm;
        // After typing, a button without a name is often Send.
        if (typed && element.label.isEmpty) return PhoneVerdict.confirm;
        return PhoneVerdict.allow;
      default:
        return PhoneVerdict.allow;
    }
  }
}
