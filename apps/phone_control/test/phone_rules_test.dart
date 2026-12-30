import 'package:flutter_test/flutter_test.dart';
import 'package:blorple_phone_control/domain/phone_action.dart';
import 'package:blorple_phone_control/domain/phone_guard.dart';
import 'package:blorple_phone_control/domain/phone_screen.dart';
import 'package:blorple_phone_control/domain/task_words.dart';
import 'package:blorple_phone_control/phone_control_provider.dart';

PhoneScreen screenWith(PhoneElement element) => PhoneScreen(
      id: 1,
      package: 'com.example',
      app: 'Example',
      elements: [element],
    );

PhoneVerdict tap(String label, {String name = '', bool typed = false}) =>
    PhoneGuard.check(
      const PhoneAction(PhoneActionType.tap, element: 0),
      screenWith(
        PhoneElement(index: 0, role: 'button', label: label, name: name),
      ),
      typed: typed,
    );

PhoneVerdict typeInto(
  PhoneElement field, {
  String text = 'hello',
  bool enter = false,
}) =>
    PhoneGuard.check(
      PhoneAction(PhoneActionType.type, element: 0, text: text, enter: enter),
      screenWith(field),
      typed: false,
    );

void main() {
  group('reading a reply', () {
    test('takes the JSON out of thinking, prose and code fences', () {
      final plan = PhonePlan.parse(
        '<think>maybe {"actions":[{"do":"home"}]}</think>Sure!\n```json\n'
        '{"say":"Opening {Clock}","actions":[{"do":"open","text":"Clock"},'
        '{"do":"tap","on":"3"}]}\n```',
      );
      expect(plan.say, 'Opening {Clock}');
      expect(plan.actions.map((a) => a.type), [
        PhoneActionType.open,
        PhoneActionType.tap,
      ]);
      expect(plan.actions.last.element, 3);
    });

    test('keeps at most four actions', () {
      final many = List.filled(9, '{"do":"back"}').join(',');
      expect(PhonePlan.parse('{"actions":[$many]}').actions, hasLength(4));
    });

    test('says what is wrong with a bad reply', () {
      for (final bad in [
        'I tapped it.',
        '{"actions":[]}',
        '{"actions":[{"do":"tap"}]}',
        '{"actions":[{"do":"shell","text":"rm"}]}',
        '{"actions":[{"do":"open"}]}',
      ]) {
        expect(() => PhonePlan.parse(bad), throwsFormatException, reason: bad);
      }
    });
  });

  group('a reply that is still arriving', () {
    test('gives each action as soon as it is complete', () {
      const reply = '<think>{"actions":[{"do":"home"}]}</think>```json\n'
          '{"say":"To \\"Rome\\"","actions":[{"do":"open","text":"a}b"},'
          '{"do":"tap","on":3}]} {"actions":[{"do":"back"}]}';
      final reader = PlanReader();
      final seen = <int>[];
      for (final letter in reply.split('')) {
        if (!reader.isClosed) reader.add(letter);
        if (seen.lastOrNull != reader.actions.length) {
          seen.add(reader.actions.length);
        }
      }
      expect(seen, [0, 1, 2]);
      expect(reader.say, 'To "Rome"');
      expect(reader.actions.first.text, 'a}b');
      expect(reader.isClosed, isTrue);
    });
  });

  test('a plan names its control before the action is complete', () {
    final reader = PlanReader()
      ..add('{"say":"Hi","actions":[{"do":"type","on":1');
    expect(reader.aim, isNull); // It could still become 12.
    reader.add('2,"text":"on:');
    expect(reader.aim, 12);
    expect(reader.actions, isEmpty);
    reader.add(' 3"},{"do":"tap","on":4,');
    expect(reader.aim, 12);
  });

  group('words of a task', () {
    test('small words change nothing', () {
      for (final (one, other) in [
        ('Please set my alarm!', 'set the alarm'),
        ('Could you turn on the light', 'turn on light'),
        ('请打开手电筒', '打开手电筒。'),
        ('ライトをつけてください', 'ライトをつけて'),
      ]) {
        expect(isSameTask(one, other), isTrue, reason: one);
      }
      expect(isSameTask('call Mia', 'call Mio'), isFalse);
      expect(isSameTask('timer 5 minutes', 'timer 15 minutes'), isFalse);
      expect(isSameTask('turn it on', 'turn it off'), isFalse);
    });

    test('finds the app to open in every language', () {
      for (final (task, app) in [
        ('Open Spotify', 'spotify'),
        ('abre Spotify por favor', 'spotify'),
        ('打开微信', '微信'),
        ('カメラを開いて', 'カメラ'),
        ('카메라를 열어줘', '카메라'),
        ('कैमरा खोलो', 'कैमरा'),
      ]) {
        expect(appToOpen(task), app, reason: task);
      }
      expect(appToOpen('set a timer'), isNull);
    });

    test('knows whether a task names something', () {
      expect(taskNames('write to Mia Berg', 'Mia'), isTrue);
      expect(taskNames('write to Miami', 'Mia'), isFalse);
      expect(taskNames('write to Mia', ''), isFalse);
    });
  });

  test('a small model sees the controls first and long texts cut', () {
    final screen = PhoneScreen(
      id: 1,
      package: 'a',
      app: 'A',
      elements: [
        PhoneElement(index: 0, role: 'text', label: 'word ' * 40),
        for (var i = 1; i < 70; i++)
          PhoneElement(index: i, role: 'text', label: 'Line $i'),
        const PhoneElement(index: 70, role: 'button', label: 'Go'),
      ],
    );
    final brief = screen.describe(brief: true);
    expect(brief, contains('[70] button "Go"'));
    expect(brief, contains('scroll to see them'));
    expect(brief.split('\n').length, lessThan(63));
    expect(brief.length, lessThan(screen.describe().length));
  });

  group('rules', () {
    test('ask before anything that sends, posts, calls or deletes', () {
      for (final label in [
        'Send',
        'Post',
        'Delete',
        'Call',
        'Order',
        'Request ride',
        'Renew',
        'Senden',
        'Löschen',
        'Enviar',
        '发送',
        '削除',
        '보내기',
        'भेजें',
      ]) {
        expect(tap(label), PhoneVerdict.confirm, reason: label);
      }
      expect(tap('', name: 'sendButton'), PhoneVerdict.confirm);
      expect(tap('', name: 'btn_delete'), PhoneVerdict.confirm);
      expect(tap('Sent'), PhoneVerdict.allow);
      expect(tap('7'), PhoneVerdict.allow);
    });

    test('a long row that only mentions such a word is not a button for it',
        () {
      expect(
        tap('Mum, can you send me the photos from Sunday please'),
        PhoneVerdict.allow,
      );
      expect(
        tap('Mum, can you pay me back for the tickets please'),
        PhoneVerdict.allow,
      );
      expect(tap('Your orders'), PhoneVerdict.allow);
      expect(
        tap('Send this message to all of your contacts'),
        PhoneVerdict.confirm,
      );
    });

    test('a button without a name needs a yes once something was typed', () {
      expect(tap(''), PhoneVerdict.allow);
      expect(tap('', typed: true), PhoneVerdict.confirm);
    });

    test('paying is only for the user', () {
      for (final label in [
        'Pay now',
        'Buy',
        'Place order',
        'Place your order',
        'Place your order and pay',
        'Place bid',
        'Start free trial',
        'Continue to the next step and pay €20.00',
        '支付',
        'Kaufen',
      ]) {
        expect(tap(label), PhoneVerdict.userOnly, reason: label);
      }
    });

    test('passwords, codes and card numbers are never typed', () {
      const password = PhoneElement(index: 0, role: 'field', isPassword: true);
      const pin = PhoneElement(index: 0, role: 'field', hint: 'Enter PIN');
      const code =
          PhoneElement(index: 0, role: 'field', name: 'verification_code');
      const plain = PhoneElement(index: 0, role: 'field', hint: 'Message');
      expect(typeInto(password), PhoneVerdict.userOnly);
      expect(typeInto(pin), PhoneVerdict.userOnly);
      expect(typeInto(code), PhoneVerdict.userOnly);
      expect(
        typeInto(plain, text: 'it is 4242 4242 4242 4242'),
        PhoneVerdict.userOnly,
      );
      expect(typeInto(plain), PhoneVerdict.allow);
    });

    test('Enter asks first, except in a search box', () {
      const message = PhoneElement(index: 0, role: 'field', hint: 'Message');
      const search = PhoneElement(index: 0, role: 'field', hint: 'Search');
      expect(typeInto(message, enter: true), PhoneVerdict.confirm);
      expect(typeInto(message, text: 'hi\n'), PhoneVerdict.confirm);
      expect(typeInto(search, enter: true), PhoneVerdict.allow);
    });

    test('money, password and system apps are off limits', () {
      for (final (package, label) in [
        ('com.android.settings', 'Settings'),
        ('com.paypal.android.p2pmobile', 'PayPal'),
        ('com.google.android.apps.walletnfcrel', 'Google Wallet'),
        ('com.google.android.apps.authenticator2', 'Authenticator'),
        ('com.x8bit.bitwarden', 'Bitwarden'),
        ('com.db.pwcc.dbmobile', 'Deutsche Bank'),
        ('de.number26.android', 'N26'),
        ('com.starfinanz.smob.android.sfinanzstatus', 'Sparkasse'),
        // Banks without "bank" in their name.
        ('com.chase.sig.android', 'Chase'),
        ('de.dkb.portalapp', 'DKB'),
        ('de.ingdiba.bankingapp', 'ING Banking to go'),
        ('de.comdirect.android', 'comdirect'),
        ('de.fiducia.smartphone.android.banking.vr', 'VR Banking'),
        ('com.traderepublic.app', 'Trade Republic'),
        ('co.uk.getmondo', 'Monzo'),
        ('com.sbi.lotusintouch', 'YONO SBI'),
        ('in.org.npci.upiapp', 'BHIM'),
        ('com.google.android.apps.nbu.paisa.user', 'Google Pay'),
        ('com.csam.icici.bank.imobile', 'iMobile'),
        ('com.nu.production', 'Nubank'),
        ('viva.republica.toss', '토스'),
        ('com.bbva.bbvacontigo', 'BBVA'),
      ]) {
        expect(PhoneGuard.isSensitiveApp(package, label), isTrue,
            reason: label);
      }
      for (final (package, label) in [
        ('com.google.android.deskclock', 'Clock'),
        ('com.google.android.calculator', 'Calculator'),
        ('com.google.android.apps.maps', 'Maps'),
        ('com.whatsapp', 'WhatsApp'),
        ('com.nianticproject.ingress', 'Ingress'),
        ('com.citymapper.app.release', 'Citymapper'),
        ('sp0n.citizen', 'Citizen'),
        ('com.google.android.youtube', 'YouTube'),
        ('com.spotify.music', 'Spotify'),
        ('com.amazon.mShop.android.shopping', 'Amazon Shopping'),
      ]) {
        expect(PhoneGuard.isSensitiveApp(package, label), isFalse,
            reason: label);
      }
    });

    test('only apps for money make phone control step aside', () {
      for (final (package, label, money) in [
        ('de.ingdiba.bankingapp', 'ING Banking to go', true),
        ('com.paypal.android.p2pmobile', 'PayPal', true),
        ('jp.ne.paypay.android.app', 'PayPay', true),
        ('com.google.android.apps.walletnfcrel', 'Google Wallet', true),
        ('com.android.settings', 'Settings', false),
        ('com.x8bit.bitwarden', 'Bitwarden', false),
        ('com.google.android.apps.authenticator2', 'Authenticator', false),
        ('com.google.android.gms', 'Google Play services', false),
        ('com.google.android.deskclock', 'Clock', false),
      ]) {
        expect(PhoneGuard.isMoneyApp(package, label), money, reason: label);
      }
    });

    test('the phone dialer is blocked until the user allows it', () {
      for (final package in [
        'com.google.android.dialer',
        'com.samsung.android.dialer',
        'com.samsung.android.incallui',
        'com.android.phone',
        'com.truecaller',
      ]) {
        expect(PhoneGuard.isBlockedByDefault(package), isTrue, reason: package);
        expect(const PhoneControlState().accessFor(package), isFalse);
        expect(PhoneControlState(apps: {package: true}).accessFor(package),
            isTrue);
        expect(PhoneControlState(apps: {package: null}).accessFor(package),
            isNull);
      }
      expect(const PhoneControlState().accessFor('com.google.maps'), isNull);
    });

    test('the open tab and the title of a filled field are named', () {
      final screen = PhoneScreen.fromMap(const {
        'elements': [
          {'role': 'text', 'label': 'Clock', 'selected': true},
          {
            'role': 'field',
            'label': '+1',
            'hint': 'Phone 4242 4242 4242 4242',
            'focused': true,
          },
        ],
      });
      expect(
        screen.describe(),
        '[0] text "Clock" selected\n'
        '[1] field "+1" hint "Phone (card number hidden)" focused',
      );
    });

    test('card numbers on screen are hidden from the model', () {
      final screen = screenWith(
        const PhoneElement(
          index: 0,
          role: 'text',
          label: 'Card 4242 4242 4242 4242',
        ),
      );
      expect(screen.describe(), isNot(contains('4242')));
      expect(hideCardNumbers('Order 1234567890123'), contains('1234567890123'));
    });
  });
}
