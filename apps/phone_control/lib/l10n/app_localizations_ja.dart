// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get cancel => 'キャンセル';

  @override
  String get phoneTitle => 'スマホ操作';

  @override
  String get phoneIntro => '画面を読み取り、アプリでタップ、スクロール、入力をします。あなたが始めたタスクの実行中だけ動きます。';

  @override
  String get phoneIntroModel =>
      'モデルには、許可したアプリの画面の文字が送られ、オンにした場合は画像も送られます。オンラインのモデルでは、この内容がスマートフォンの外に出ます。';

  @override
  String get phoneIntroAsk => '新しいアプリを使う前と、送信、投稿、発信、削除の前に確認します。';

  @override
  String get phoneIntroNever =>
      '設定、銀行、決済、パスワードのアプリは開きません。パスワードの入力や支払いもしません。電話アプリは、許可するまで開きません。';

  @override
  String get phoneHero => '何をしましょうか？';

  @override
  String get phoneTapToTalk => 'タップして話す';

  @override
  String get phoneListening => '聞いています';

  @override
  String get phoneExamples => '試してみる';

  @override
  String get phoneExampleMusic => 'YouTube でリラックスできる音楽を流して';

  @override
  String get phoneExampleMaps => 'マップで近くのパン屋を探して';

  @override
  String get phoneOptions => 'オプション';

  @override
  String get phoneSlow => 'ゆっくり操作する';

  @override
  String get phoneAloud => '操作を読み上げる';

  @override
  String get phoneIntroTitle => 'Blorple がスマホを代わりに操作します';

  @override
  String get phoneIntroStop =>
      '動作中は、画面に触れてもアプリには届きません。一時停止で操作を代わり、×で停止します。モデルは間違えることがあるため、動作を見守ってください。';

  @override
  String get phoneGreyedHelp =>
      'ストア以外から入れたアプリでは、Android がこのスイッチを止めています。次のページで上部の3つの点をタップし、「制限付き設定を許可」を選んでください。';

  @override
  String get phoneTurnOffConfirm =>
      'Android の設定のスイッチもオフになります。もう一度使うには、そこでオンにします。';

  @override
  String get setupStart => '設定を始める';

  @override
  String get setupTitle => '3つの手順で準備完了';

  @override
  String get setupBlorple => 'Blorple をインストール';

  @override
  String get setupModels => 'モデルを接続';

  @override
  String get setupSwitch => 'Android のスイッチをオンにする';

  @override
  String setupSwitchHelp(String name) {
    return '「$name」を選んでオンにし、「許可」をタップします。先に一覧が出たら、「ダウンロードしたアプリ」か「インストール済みアプリ」の中にあります。このアプリは自動でまた開きます。';
  }

  @override
  String get setupAppInfo => 'アプリ情報を開く';

  @override
  String get phoneTurnOff => 'スマホ操作をオフにする';

  @override
  String get phoneNotNow => '後で';

  @override
  String get phoneOpenSettings => 'Android の設定を開く';

  @override
  String get phoneGreyedOut => 'スイッチがグレーですか？';

  @override
  String get phoneNoModel => '先に Blorple でモデルを追加してください。';

  @override
  String get phoneModel => 'モデル';

  @override
  String get phoneImages => 'スクリーンショットを送る';

  @override
  String get phoneApps => 'アプリ';

  @override
  String get phoneAppAllowed => '許可';

  @override
  String get phoneAppNever => '使わない';

  @override
  String get phoneAppAsk => '確認する';

  @override
  String get phoneMode => '権限';

  @override
  String get phoneModeAuto => '自動';

  @override
  String get phoneModeBypass => 'すべて省略';

  @override
  String get phoneModeAskHelp => '新しいアプリを使う前と、送信、投稿、発信、削除の前に確認します。';

  @override
  String get phoneModeAutoHelp => 'アプリは確認なしで使います。送信、投稿、発信、削除の前には確認します。';

  @override
  String get phoneModeBypassHelp => 'すべて確認なしで行います。パスワード、支払い、銀行アプリはご自身で操作します。';

  @override
  String get phoneBypassTitle => 'すべての確認を省略しますか？';

  @override
  String get phoneBypassConfirm =>
      'どのアプリも使い、確認なしで送信、投稿、削除を行います。モデルは間違えることがあり、アプリやウェブページの文章にだまされることもあります。動作を見守ってください。';

  @override
  String get phoneTask => 'タスク';

  @override
  String get phoneTaskHint => '10分のタイマーをセットして';

  @override
  String get phoneStart => '開始';

  @override
  String get phoneStop => '停止';

  @override
  String get phoneNotReady => '先にスマホ操作アプリを開き、Blorpleに接続してください。';

  @override
  String get phoneStarting => '開始しています';

  @override
  String get phoneContinue => '続ける';

  @override
  String get phoneOnce => '今回だけ許可';

  @override
  String get phoneAlways => '常に許可';

  @override
  String get phoneAllow => '許可';

  @override
  String get phoneNo => '許可しない';

  @override
  String phoneAskApp(String app) {
    return 'Blorple に $app の使用を許可しますか？';
  }

  @override
  String phoneAskTap(String button, String app) {
    return '$app で「$button」をタップしますか？';
  }

  @override
  String phoneAskEnter(String app) {
    return '$app で Enter を押しますか？文字が送信されることがあります。';
  }

  @override
  String get phoneUnnamedButton => '名前のないボタン';

  @override
  String phoneYourTurn(String app) {
    return 'あなたの番です。$app でこの操作を行い、「続ける」をタップしてください。';
  }

  @override
  String get phoneStopped => '停止しました';

  @override
  String get phoneDone => '完了';

  @override
  String get phoneStuck => '停止しました：同じ操作が何度も失敗しました。';

  @override
  String get phoneTooLong => '停止しました：時間がかかりすぎました。';

  @override
  String get phoneModelConfused => 'このモデルは手順に従えませんでした。より大きなモデルを試してください。';

  @override
  String get phoneModelFailed => 'モデルが応答しませんでした。Blorple で確認してからもう一度お試しください。';

  @override
  String get linkGet => 'スマホ操作は、Blorple で設定したモデルを使います。';

  @override
  String get linkGetButton => 'Blorple を入手';

  @override
  String get linkOldTitle => 'Blorple を更新してください';

  @override
  String get linkOld => 'スマホ操作には、より新しい Blorple が必要です。';

  @override
  String get linkConnect => 'このアプリがモデルを使ってよいか、Blorple が一度だけ確認します。';

  @override
  String get linkConnectButton => '接続';

  @override
  String get linkConnecting => 'Blorple に接続中';

  @override
  String get linkOpen => 'Blorple を開く';

  @override
  String updateTo(String version) {
    return '$version に更新';
  }

  @override
  String get updateCheck => '更新を確認';

  @override
  String get updateAllow => 'このアプリからのインストールを許可し、戻ってもう一度「更新」をタップしてください。';

  @override
  String get updateFailed => '更新できませんでした。後でもう一度お試しください。';

  @override
  String get wakeTitle => 'ウェイクワード';

  @override
  String get wakeSetUp => 'ウェイクワードを設定';

  @override
  String get wakeName => '何と呼びますか？';

  @override
  String wakeSay(String words) {
    return '「$words」と言ってください';
  }

  @override
  String get wakeQuiet => '聞こえませんでした。もう一度言ってください。';

  @override
  String get wakeShort => '短すぎます。「ハロー ブロープル」のように2語にしてください。';

  @override
  String get wakeDifferent => '違って聞こえました。もう一度言ってください。';

  @override
  String get wakeBusy => 'ほかのアプリがマイクを使用しています。';

  @override
  String wakeDone(String words) {
    return '離れた場所から「$words」と言って試してください。';
  }

  @override
  String get wakeLocked => 'ロック中も応答';

  @override
  String get wakeEase => '反応';

  @override
  String get wakeCareful => '控えめ';

  @override
  String get wakeNormal => '標準';

  @override
  String get wakeEasily => '敏感';

  @override
  String get wakeTeach => 'もう一度覚えさせる';

  @override
  String get wakeAbout =>
      '常に聞き取りますが、処理はこのスマートフォン内だけで、録音は残しません。Androidのマイク表示が出て、電池を少し使います。声が似ている人にも反応することがあります。';

  @override
  String get wakeAllow => '先にこのアプリのマイクを許可してください。';

  @override
  String get wakeFinish => '完了';

  @override
  String get historyTitle => '履歴';

  @override
  String get historyEmpty => 'タスクはまだありません';

  @override
  String get historyToday => '今日';

  @override
  String get historyYesterday => '昨日';

  @override
  String get historyAgain => 'もう一度実行';

  @override
  String get historyDelete => '削除';

  @override
  String get historyDeleteConfirm => 'このタスクと手順をこのスマートフォンから削除します。元に戻せません。';

  @override
  String get historyClear => '履歴を消去';

  @override
  String get historyClearConfirm => 'すべてのタスクと手順をこのスマートフォンから削除します。元に戻せません。';

  @override
  String didOpen(String what) {
    return '$whatを開きました';
  }

  @override
  String didTap(String what) {
    return '$whatをタップしました';
  }

  @override
  String didHold(String what) {
    return '$whatを長押ししました';
  }

  @override
  String didType(String what) {
    return '「$what」と入力しました';
  }

  @override
  String get didScroll => 'スクロールしました';

  @override
  String get didBack => '前の画面に戻りました';

  @override
  String get didHome => 'ホーム画面に戻りました';

  @override
  String get sideButton => 'サイドボタン';

  @override
  String get stepAside => '銀行アプリではオフにする';

  @override
  String get quickStart => 'どこからでも開始';

  @override
  String get quickTile => 'クイック設定に追加';

  @override
  String get quickAssistant => 'アシスタントに設定';

  @override
  String get volumeKeys => '音量ボタンの同時押しで開く';

  @override
  String nowOpen(String what) {
    return '$whatを開いています';
  }

  @override
  String nowTap(String what) {
    return '$whatをタップしています';
  }

  @override
  String nowHold(String what) {
    return '$whatを長押ししています';
  }

  @override
  String nowType(String what) {
    return '「$what」と入力しています';
  }

  @override
  String get nowScroll => 'スクロールしています';

  @override
  String get nowBack => '前の画面に戻っています';

  @override
  String get nowHome => 'ホーム画面に戻っています';

  @override
  String get nowWait => '画面を待っています';

  @override
  String sendTo(String text, String name) {
    return '$name に「$text」を送信しますか？';
  }

  @override
  String get sendNow => '送信';

  @override
  String get sendCancel => 'キャンセル';

  @override
  String alreadyOn(String name) {
    return '$name はすでにオンです';
  }

  @override
  String alreadyOff(String name) {
    return '$name はすでにオフです';
  }
}
