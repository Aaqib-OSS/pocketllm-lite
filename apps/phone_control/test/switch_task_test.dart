import 'package:blorple_phone_control/domain/phone_screen.dart';
import 'package:blorple_phone_control/domain/switch_task.dart';
import 'package:flutter_test/flutter_test.dart';

PhoneScreen page(Map<String, bool?> switches, {String app = 'WhatsApp'}) =>
    PhoneScreen(
      id: 1,
      package: 'com.app',
      app: app,
      elements: [
        for (final (i, MapEntry(:key, :value)) in switches.entries.indexed)
          PhoneElement(
            index: i,
            role: value == null ? 'text' : 'switch',
            label: key,
            checked: value,
          ),
      ],
    );

void main() {
  test('knows a switch that is already as asked', () {
    final off = page({'Read receipts, Others see it': false, 'Sounds': true});
    for (final task in [
      'Turn off read receipts',
      'turn read receipts off, please',
      'Please disable the read receipts in WhatsApp',
      'switch off read receipts on WhatsApp.',
    ]) {
      expect(alreadySet(task, off)?.index, 0, reason: task);
    }
    expect(alreadySet('turn on sounds', off)?.index, 1);
    expect(switchName(off.elements.first), 'Read receipts');
  });

  test('knows it in every language of the app', () {
    for (final (task, name, on) in [
      ('Desactiva el modo oscuro', 'Modo oscuro', false),
      ('activa los sonidos por favor', 'Sonidos', true),
      ('डार्क मोड बंद करो', 'डार्क मोड', false),
      ('कृपया सूचना को चालू करें', 'सूचना', true),
      ('ダークモードをオフにしてください', 'ダークモード', false),
      ('WhatsAppの通知をオンにして', '通知', true),
      ('다크 모드를 꺼 주세요', '다크 모드', false),
      ('알림 켜 줘', '알림', true),
      ('关闭深色模式', '深色模式', false),
      ('请把通知打开', '通知', true),
    ]) {
      expect(alreadySet(task, page({name: on})), isNotNull, reason: task);
      expect(alreadySet(task, page({name: !on})), isNull, reason: task);
    }
  });

  test('leaves everything else to the model', () {
    final screen = page({'Bluetooth': false, 'Location': false, 'Sound': null});
    for (final task in [
      'turn on Bluetooth',
      'turn off Bluetooth and open Maps',
      'turn off sound',
      'turn off notifications',
      'turn off Bluetooth in Slack',
      'is Bluetooth off',
      'turn off',
      '',
    ]) {
      expect(alreadySet(task, screen), isNull, reason: task);
    }
    expect(alreadySet('turn off location', screen), isNotNull);
  });

  test('needs one switch of that name', () {
    final screen = page({'Sounds, Calls': false, 'Sounds, Chats': false});
    expect(alreadySet('turn off sounds', screen), isNull);
    expect(alreadySet('turn off', page({'': false})), isNull);
  });
}
