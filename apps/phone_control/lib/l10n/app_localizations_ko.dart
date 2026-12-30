// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get cancel => '취소';

  @override
  String get phoneTitle => '휴대전화 제어';

  @override
  String get phoneIntro =>
      '화면을 읽고 앱에서 탭하고 스크롤하고 입력합니다. 사용자가 시작한 작업이 실행되는 동안에만 작동합니다.';

  @override
  String get phoneIntroModel =>
      '모델은 허용한 앱의 화면 텍스트를 받으며, 켜 두면 이미지도 받습니다. 온라인 모델을 쓰면 이 내용이 휴대전화 밖으로 나갑니다.';

  @override
  String get phoneIntroAsk => '새 앱을 사용하기 전과 보내기, 게시, 통화, 삭제 전에 물어봅니다.';

  @override
  String get phoneIntroNever =>
      '설정, 은행, 결제, 비밀번호 앱은 열지 않습니다. 비밀번호 입력이나 결제도 하지 않습니다. 전화 앱은 허용하기 전까지 열지 않습니다.';

  @override
  String get phoneHero => '무엇을 할까요?';

  @override
  String get phoneTapToTalk => '탭하여 말하기';

  @override
  String get phoneListening => '듣는 중';

  @override
  String get phoneExamples => '사용해 보기';

  @override
  String get phoneExampleMusic => 'YouTube에서 편안한 음악 틀어 줘';

  @override
  String get phoneExampleMaps => '지도에서 가까운 빵집 찾아 줘';

  @override
  String get phoneOptions => '옵션';

  @override
  String get phoneSlow => '천천히 진행';

  @override
  String get phoneAloud => '단계 소리 내어 읽기';

  @override
  String get phoneIntroTitle => 'Blorple이 휴대전화를 대신 사용합니다';

  @override
  String get phoneIntroStop =>
      '작동 중에는 화면을 터치해도 앱에 전달되지 않습니다. 직접 하려면 일시중지를, 끝내려면 X를 탭하세요. 모델은 실수할 수 있으니 동작을 지켜봐 주세요.';

  @override
  String get phoneGreyedHelp =>
      '스토어 밖에서 설치한 앱은 Android가 이 스위치를 막아 둡니다. 다음 페이지에서 위쪽의 점 세 개를 탭한 뒤 제한된 설정 허용을 탭하세요.';

  @override
  String get phoneTurnOffConfirm =>
      'Android 설정의 스위치도 꺼집니다. 다시 사용하려면 그곳에서 켜야 합니다.';

  @override
  String get setupStart => '설정하기';

  @override
  String get setupTitle => '세 단계면 준비가 끝납니다';

  @override
  String get setupBlorple => 'Blorple 설치';

  @override
  String get setupModels => '모델 연결';

  @override
  String get setupSwitch => 'Android에서 스위치 켜기';

  @override
  String setupSwitchHelp(String name) {
    return '$name을(를) 선택해 켜고 허용을 탭하세요. 목록이 먼저 보이면 다운로드한 앱이나 설치된 앱에서 찾으세요. 이 앱은 저절로 다시 열립니다.';
  }

  @override
  String get setupAppInfo => '앱 정보 열기';

  @override
  String get phoneTurnOff => '휴대전화 제어 끄기';

  @override
  String get phoneNotNow => '나중에';

  @override
  String get phoneOpenSettings => 'Android 설정 열기';

  @override
  String get phoneGreyedOut => '스위치가 회색인가요?';

  @override
  String get phoneNoModel => '먼저 Blorple에서 모델을 추가하세요.';

  @override
  String get phoneModel => '모델';

  @override
  String get phoneImages => '스크린샷 보내기';

  @override
  String get phoneApps => '앱';

  @override
  String get phoneAppAllowed => '허용';

  @override
  String get phoneAppNever => '사용 안 함';

  @override
  String get phoneAppAsk => '묻기';

  @override
  String get phoneMode => '권한';

  @override
  String get phoneModeAuto => '자동';

  @override
  String get phoneModeBypass => '모두 건너뛰기';

  @override
  String get phoneModeAskHelp => '새 앱을 사용하기 전과 보내기, 게시, 통화, 삭제 전에 물어봅니다.';

  @override
  String get phoneModeAutoHelp => '앱은 묻지 않고 사용합니다. 보내기, 게시, 통화, 삭제 전에는 물어봅니다.';

  @override
  String get phoneModeBypassHelp =>
      '모든 작업을 묻지 않고 합니다. 비밀번호, 결제, 은행 앱은 직접 처리합니다.';

  @override
  String get phoneBypassTitle => '모든 질문을 건너뛸까요?';

  @override
  String get phoneBypassConfirm =>
      '모든 앱을 사용하고, 묻지 않고 보내거나 게시하거나 삭제합니다. 모델은 실수할 수 있고, 앱이나 웹페이지의 글에 속을 수도 있습니다. 무엇을 하는지 지켜보세요.';

  @override
  String get phoneTask => '작업';

  @override
  String get phoneTaskHint => '10분 타이머 맞춰 줘';

  @override
  String get phoneStart => '시작';

  @override
  String get phoneStop => '중지';

  @override
  String get phoneNotReady => '먼저 휴대전화 제어 앱을 열고 Blorple에 연결하세요.';

  @override
  String get phoneStarting => '시작하는 중';

  @override
  String get phoneContinue => '계속';

  @override
  String get phoneOnce => '이번만 허용';

  @override
  String get phoneAlways => '항상 허용';

  @override
  String get phoneAllow => '허용';

  @override
  String get phoneNo => '허용 안 함';

  @override
  String phoneAskApp(String app) {
    return 'Blorple이 $app 앱을 사용하도록 허용할까요?';
  }

  @override
  String phoneAskTap(String button, String app) {
    return '$app에서 \"$button\" 버튼을 탭할까요?';
  }

  @override
  String phoneAskEnter(String app) {
    return '$app에서 Enter를 누를까요? 텍스트가 전송될 수 있습니다.';
  }

  @override
  String get phoneUnnamedButton => '이름 없는 버튼';

  @override
  String phoneYourTurn(String app) {
    return '직접 할 차례입니다. $app에서 이 단계를 마친 뒤 계속을 탭하세요.';
  }

  @override
  String get phoneStopped => '중지됨';

  @override
  String get phoneDone => '완료';

  @override
  String get phoneStuck => '중지됨: 같은 단계가 계속 실패했습니다.';

  @override
  String get phoneTooLong => '중지됨: 작업이 너무 오래 걸렸습니다.';

  @override
  String get phoneModelConfused => '이 모델은 단계를 따르지 못했습니다. 더 큰 모델을 사용해 보세요.';

  @override
  String get phoneModelFailed => '모델이 응답하지 않았습니다. Blorple에서 확인한 뒤 다시 시도하세요.';

  @override
  String get linkGet => '휴대전화 제어는 Blorple에서 설정한 모델을 사용합니다.';

  @override
  String get linkGetButton => 'Blorple 받기';

  @override
  String get linkOldTitle => 'Blorple을 업데이트하세요';

  @override
  String get linkOld => '휴대전화 제어에는 더 새로운 버전의 Blorple이 필요합니다.';

  @override
  String get linkConnect => '이 앱이 모델을 사용해도 되는지 Blorple이 한 번 물어봅니다.';

  @override
  String get linkConnectButton => '연결';

  @override
  String get linkConnecting => 'Blorple에 연결 중';

  @override
  String get linkOpen => 'Blorple 열기';

  @override
  String updateTo(String version) {
    return '$version(으)로 업데이트';
  }

  @override
  String get updateCheck => '업데이트 확인';

  @override
  String get updateAllow => '이 앱에서 설치를 허용한 뒤 돌아와 업데이트를 다시 탭하세요.';

  @override
  String get updateFailed => '업데이트하지 못했습니다. 나중에 다시 시도하세요.';

  @override
  String get wakeTitle => '호출어';

  @override
  String get wakeSetUp => '호출어 설정';

  @override
  String get wakeName => '뭐라고 부를까요?';

  @override
  String wakeSay(String words) {
    return '“$words”라고 말하세요';
  }

  @override
  String get wakeQuiet => '듣지 못했습니다. 다시 말해 주세요.';

  @override
  String get wakeShort => '너무 짧습니다. “헬로 블로플”처럼 두 단어로 정하세요.';

  @override
  String get wakeDifferent => '다르게 들렸습니다. 다시 말해 주세요.';

  @override
  String get wakeBusy => '다른 앱이 마이크를 사용 중입니다.';

  @override
  String wakeDone(String words) {
    return '멀리서 “$words”라고 말해 보세요.';
  }

  @override
  String get wakeLocked => '잠금 상태에서 응답';

  @override
  String get wakeEase => '반응';

  @override
  String get wakeCareful => '신중하게';

  @override
  String get wakeNormal => '보통';

  @override
  String get wakeEasily => '쉽게';

  @override
  String get wakeTeach => '다시 가르치기';

  @override
  String get wakeAbout =>
      '항상 듣지만 이 휴대전화 안에서만 처리하며 녹음을 보관하지 않습니다. Android에 마이크 표시가 나타나고 배터리를 조금 사용합니다. 목소리가 비슷한 사람도 깨울 수 있습니다.';

  @override
  String get wakeAllow => '먼저 이 앱에 마이크를 허용하세요.';

  @override
  String get wakeFinish => '완료';

  @override
  String get historyTitle => '기록';

  @override
  String get historyEmpty => '아직 작업이 없습니다';

  @override
  String get historyToday => '오늘';

  @override
  String get historyYesterday => '어제';

  @override
  String get historyAgain => '다시 하기';

  @override
  String get historyDelete => '삭제';

  @override
  String get historyDeleteConfirm => '이 작업과 단계가 이 휴대전화에서 삭제됩니다. 되돌릴 수 없습니다.';

  @override
  String get historyClear => '기록 지우기';

  @override
  String get historyClearConfirm => '모든 작업과 단계가 이 휴대전화에서 삭제됩니다. 되돌릴 수 없습니다.';

  @override
  String didOpen(String what) {
    return '$what 열기';
  }

  @override
  String didTap(String what) {
    return '$what 탭하기';
  }

  @override
  String didHold(String what) {
    return '$what 길게 누르기';
  }

  @override
  String didType(String what) {
    return '“$what” 입력하기';
  }

  @override
  String get didScroll => '스크롤하기';

  @override
  String get didBack => '뒤로 가기';

  @override
  String get didHome => '홈 화면으로 가기';

  @override
  String get sideButton => '측면 버튼';

  @override
  String get stepAside => '은행 앱에서는 끄기';

  @override
  String get quickStart => '어디서나 시작';

  @override
  String get quickTile => '빠른 설정에 추가';

  @override
  String get quickAssistant => '어시스턴트로 설정';

  @override
  String get volumeKeys => '볼륨 버튼 두 개를 함께 눌러 열기';

  @override
  String nowOpen(String what) {
    return '$what 여는 중';
  }

  @override
  String nowTap(String what) {
    return '$what 탭하는 중';
  }

  @override
  String nowHold(String what) {
    return '$what 길게 누르는 중';
  }

  @override
  String nowType(String what) {
    return '“$what” 입력하는 중';
  }

  @override
  String get nowScroll => '스크롤하는 중';

  @override
  String get nowBack => '뒤로 가는 중';

  @override
  String get nowHome => '홈 화면으로 가는 중';

  @override
  String get nowWait => '화면을 기다리는 중';

  @override
  String sendTo(String text, String name) {
    return '$name 님에게 \"$text\" 메시지를 보낼까요?';
  }

  @override
  String get sendNow => '보내기';

  @override
  String get sendCancel => '취소';

  @override
  String alreadyOn(String name) {
    return '이미 켜져 있어요: $name';
  }

  @override
  String alreadyOff(String name) {
    return '이미 꺼져 있어요: $name';
  }
}
