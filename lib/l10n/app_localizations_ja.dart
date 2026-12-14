// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'Blorple';

  @override
  String get chatSettings => 'チャット設定';

  @override
  String get enableTools => 'ネイティブエージェントツール';

  @override
  String get enableRag => '知識ベース (RAG)';

  @override
  String get temperature => '温度';

  @override
  String get topP => 'トップP';

  @override
  String get systemPrompt => 'システムプロンプト';

  @override
  String get applyChanges => '変更を適用';

  @override
  String get cancel => 'キャンセル';

  @override
  String get deleteMessage => 'メッセージを削除';

  @override
  String get clearChat => '会話をクリア';

  @override
  String get settings => '設定';

  @override
  String get benchmarks => 'ベンチマーク';

  @override
  String get history => '履歴';

  @override
  String get chat => 'チャット';

  @override
  String get language => '言語';

  @override
  String get languageSystemDefault => 'デバイスの言語';

  @override
  String get languageUnreviewed => '翻訳はまだ確認されていません';

  @override
  String get languageCoverageNote => '現在、アプリの一部のみが翻訳されています。翻訳がない箇所は英語で表示されます。';

  @override
  String get modelSetupTitle => '最初のモデルを入手';

  @override
  String get chatInputAttachImageTitle => '画像を添付';

  @override
  String get chatInputCamera => 'カメラ';

  @override
  String get chatInputGallery => 'ギャラリー';

  @override
  String get chatInputFileTooLarge => 'ファイルが大きすぎます。200KB までにしてください。';

  @override
  String chatInputMessageTooLong(int maxLength) {
    return 'メッセージが長すぎます。$maxLength 文字以内にしてください。';
  }

  @override
  String get chatInputNoImageCapability => '選択中のモデルには画像入力機能が確認されていません。';

  @override
  String get chatInputOllamaNotConnectedTitle => 'Ollama に接続できません';

  @override
  String get chatInputOllamaNotConnectedBody =>
      'Ollama が起動し、接続されていることを確認してください。設定を見直して、もう一度お試しください。';

  @override
  String get chatInputSetupGuide => '設定ガイド';

  @override
  String get chatInputCannotEnhance => 'プロンプトを改善できません: Ollama に接続されていません';

  @override
  String get chatInputSelectEnhancer => '設定でプロンプト改善用モデルを選択してください。';

  @override
  String get chatInputPromptEnhanced => 'プロンプトを改善しました';

  @override
  String get chatInputEnhancementFailed => '改善に失敗しました。選択中のモデルと実行環境を確認してください。';

  @override
  String get chatInputTavilyKeyTitle => 'Tavily API キーが必要です';

  @override
  String get chatInputTavilyKeyBody =>
      'ウェブ検索には Tavily API キーが必要です。設定で登録してください。';

  @override
  String get chatInputWebSearchUnavailableTitle => 'ウェブ検索を利用できません';

  @override
  String get chatInputWebSearchUnavailableBody =>
      'すべてのウェブ検索プロバイダーがオフになっています。設定 › ウェブ検索 で無料のプロバイダーをオンにするか、キーを追加してください。';

  @override
  String get chatInputAddImage => '画像を追加';

  @override
  String get chatInputChooseImageSource => 'カメラまたはギャラリーから画像を選択';

  @override
  String get chatInputNoVisionSupport => '利用できません: 選択中のモデルは画像認識に対応していません';

  @override
  String get chatInputAttachTextFile => 'テキストファイルを添付';

  @override
  String get chatInputUsePromptTemplate => 'プロンプトテンプレートを使用';

  @override
  String get chatInputEnhancePrompt => 'プロンプトを改善';

  @override
  String get chatInputSelectEnhancerHint => '設定で改善用モデルを選択してください';

  @override
  String get chatInputEditingMessage => 'メッセージを編集中';

  @override
  String chatInputAttachedFile(String name) {
    return '添付ファイル $name';
  }

  @override
  String get chatInputHintEnhancing => 'プロンプトを改善中...';

  @override
  String get chatInputHintMessage => 'Blorple にメッセージを入力...';

  @override
  String get chatInputSelectPersona => 'ペルソナを選択';

  @override
  String chatInputActivePersona(String name) {
    return '現在のペルソナ: $name';
  }

  @override
  String get chatInputMoreActions => 'その他のメッセージ操作';

  @override
  String get chatInputAddImageTitle => '画像を追加';

  @override
  String get chatInputImageNotVerified => 'このモデルでは画像入力が確認されていません';

  @override
  String get chatInputAttachFile => 'ファイルを添付';

  @override
  String get chatInputTemplates => 'テンプレート';

  @override
  String get chatInputListening => '音声を聞き取り中...';

  @override
  String get chatInputVoiceInput => '音声入力';

  @override
  String get chatInputWebSearchEnabled => 'ウェブ検索を有効化';

  @override
  String get chatInputWebSearchDisabled => 'ウェブ検索を無効化';

  @override
  String get chatInputStopGenerating => '生成を停止';

  @override
  String get chatInputSendShortcut => '送信 (Ctrl/⌘ + Enter)';

  @override
  String get chatInputAiLimitationsLabel => 'AI の限界について';

  @override
  String get chatInputAiLimitationsTitle => 'AI の限界';

  @override
  String get chatInputAiLimitationsBody =>
      'Blorple は対応するモデルを端末上で動かすか、設定したエンドポイントを利用できます。モデルは誤った情報や事実ではない内容を出力することがあります。重要なことは確認してください。';

  @override
  String get chatInputGotIt => '了解';

  @override
  String get chatInputAiDisclaimer => 'AI は誤答することがあります。重要な情報は確認してください。';

  @override
  String get chatInputSelectAiPersona => 'AI ペルソナを選択';

  @override
  String get chatInputManage => '管理';

  @override
  String get chatMenuMoreOptions => 'その他の操作';

  @override
  String get chatMenuVoice => '音声会話';

  @override
  String get chatMenuChatSettings => 'チャット設定';

  @override
  String get chatMenuMedia => 'このチャットのメディア';

  @override
  String get chatMenuAppSettings => 'アプリ設定';

  @override
  String get chatMenuUnload => 'モデルをメモリから解放';

  @override
  String get chatBodyScrollToBottom => '一番下までスクロール';

  @override
  String get chatBodyNoModelReady => '利用可能なモデルがありません';

  @override
  String get chatBodyDisconnectedBody =>
      '端末用モデルをダウンロードするか、Ollama または OpenAI 互換サーバーに接続してください。';

  @override
  String get chatBodyGetModel => 'モデルを取得';

  @override
  String get chatBodyConnectServer => 'サーバーに接続';

  @override
  String get chatBodySetupGuide => '設定ガイド';

  @override
  String get chatBodyRemoteModel => 'リモートモデル';

  @override
  String chatBodyGreetingNamed(String name) {
    return 'こんにちは、$name さん。今日は何を話しましょうか？';
  }

  @override
  String get chatBodyGreeting => 'こんにちは。今日は何を話しましょうか？';

  @override
  String get chatBodyOnThisPhone => 'この端末';

  @override
  String get chatBodyYourServer => '自分のサーバー';

  @override
  String get chatBodyLoadingModel => '*モデルを読み込み中です。お待ちください...*';

  @override
  String get historySearchHint => 'チャットを検索...';

  @override
  String historySelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件選択中',
      one: '$count件選択中',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'チャット履歴';

  @override
  String get historyCancelSelection => '選択を解除';

  @override
  String get historyTagSelected => '選択したチャットにタグを付ける';

  @override
  String get historyArchiveSelected => '選択したチャットをアーカイブ';

  @override
  String get historyExportSelected => '選択したチャットを書き出す';

  @override
  String get historyDeleteSelected => '選択したチャットを削除';

  @override
  String get historySearchChats => 'チャットを検索';

  @override
  String get historyFilterChats => 'チャットを絞り込む';

  @override
  String get historyArchivedChats => 'アーカイブ済みのチャット';

  @override
  String get historyManageChats => 'チャットを管理';

  @override
  String get historyDeselectAll => 'すべて解除';

  @override
  String get historySelectAll => 'すべて選択';

  @override
  String historyModelFilter(String model) {
    return 'モデル: $model';
  }

  @override
  String historyTagFilter(String tag) {
    return 'タグ: $tag';
  }

  @override
  String historyAfterFilter(String date) {
    return '日付: $date 以降';
  }

  @override
  String get historyNoResultsTitle => '結果が見つかりません';

  @override
  String get historyNoResultsSubtitle => '検索条件や絞り込みを変更してください';

  @override
  String get historyNoChatTitle => 'チャット履歴がありません';

  @override
  String get historyNoChatSubtitle => '新しい会話を始めましょう';

  @override
  String get historyStartNewChat => '新しいチャットを開始';

  @override
  String get historyNoActiveTitle => '有効なチャットがありません';

  @override
  String get historyNoActiveSubtitle => 'すべてのチャットがアーカイブされています';

  @override
  String get historyViewArchived => 'アーカイブを表示';

  @override
  String get historyPinned => 'ピン留め';

  @override
  String get historyRecent => '最近';

  @override
  String get historyNewChat => '新しいチャット';

  @override
  String get historyFilterTitle => 'チャットを絞り込む';

  @override
  String get historyDateRange => '期間';

  @override
  String get historyAnytime => 'すべての期間';

  @override
  String get historyLast7Days => '過去 7 日間';

  @override
  String get historyLast30Days => '過去 30 日間';

  @override
  String get historyModelLabel => 'モデル';

  @override
  String get historyAllModels => 'すべてのモデル';

  @override
  String get historyTagLabel => 'タグ';

  @override
  String get historyAllTags => 'すべてのタグ';

  @override
  String get historyApply => '適用';

  @override
  String get historyChatOptions => 'チャットの操作';

  @override
  String get historyUnpinChat => 'ピン留めを解除';

  @override
  String get historyPinChat => 'ピン留め';

  @override
  String get historyChatUnpinned => 'ピン留めを解除しました';

  @override
  String get historyChatPinned => 'ピン留めしました';

  @override
  String get historyArchiveChat => 'チャットをアーカイブ';

  @override
  String get historyChatArchived => 'チャットをアーカイブしました';

  @override
  String get historyManageTags => 'タグを管理';

  @override
  String get historyRenameChat => 'チャット名を変更';

  @override
  String get historyDeleteChat => 'チャットを削除';

  @override
  String get historyChatTitleLabel => 'チャットタイトル';

  @override
  String get historySave => '保存';

  @override
  String get historyDeleteChatTitle => 'チャットを削除しますか？';

  @override
  String get historyDeleteChatBody => 'このチャットは完全に削除されます。';

  @override
  String get historyDelete => '削除';

  @override
  String get historyChatDeleted => 'チャットを削除しました';

  @override
  String get historyDeleteSelectedTitle => '選択したチャットを削除しますか？';

  @override
  String historyDeleteSelectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件のチャットを削除しますか？この操作は取り消せません。',
      one: '$count件のチャットを削除しますか？この操作は取り消せません。',
    );
    return '$_temp0';
  }

  @override
  String get historyDeleteAll => 'すべて削除';

  @override
  String get historyChatsDeleted => 'チャットを削除しました';

  @override
  String get historySelectedChatsArchived => '選択したチャットをアーカイブしました';

  @override
  String get historyTagSelectedTitle => '選択したチャットにタグを付ける';

  @override
  String get historyTagNameLabel => 'タグ名';

  @override
  String get historySuggestions => '候補';

  @override
  String get historyRemoveTag => 'タグを削除';

  @override
  String get historyAddTag => 'タグを追加';

  @override
  String historyTagAdded(String tag) {
    return 'チャットにタグ「$tag」を追加しました';
  }

  @override
  String historyTagRemoved(String tag) {
    return 'チャットからタグ「$tag」を削除しました';
  }

  @override
  String get historyOpenChat => 'チャットを開く';

  @override
  String get onboardingWelcomeTitle => 'Blorple へようこそ';

  @override
  String get onboardingWelcomeBody =>
      'ネットワークを自分で管理できる、ローカル優先のアシスタントです。\n\nこの端末でモデルを動かすか、任意の Ollama または OpenAI 互換サーバーに接続できます。オンライン機能は必要に応じて有効化できます。';

  @override
  String get onboardingSetupTitle => 'セットアップとチャット';

  @override
  String get onboardingSetupBody =>
      '動作確認済みの端末内モデルを選ぶか、信頼できるコンピューター上の Ollama サーバーに接続してください。Android/Termux ビルドは実験的で、Ollama の公式サポート対象外です。\n\nモデル、システムプロンプト、テーマを変更して自分好みにカスタマイズできます。';

  @override
  String get onboardingPrivacyTitle => 'プライバシーと接続の管理';

  @override
  String get onboardingPrivacyBody =>
      'プライバシーの方針に合わせてネットワークの許可設定を構成してください。設定は後からいつでも変更できます。';

  @override
  String get onboardingAutoUpdateTitle => 'GitHub で自動的に更新を確認しますか？';

  @override
  String get onboardingAutoUpdateBody =>
      '新しいリリースを api.github.com に確認します。（既定: オフ）';

  @override
  String get onboardingOnlineModelsTitle => '任意のオンラインモデル検索を許可しますか？';

  @override
  String get onboardingOnlineModelsBody =>
      'Hugging Face でダウンロード可能な GGUF モデルを検索できるようになります。';

  @override
  String get onboardingStrictOfflineTitle => '厳格オフラインモードを有効にする';

  @override
  String get onboardingStrictOfflineBody =>
      'ループバック以外のすべてのネットワーク呼び出しをアプリ内でブロックします。';

  @override
  String get onboardingGetStarted => 'はじめる';

  @override
  String get onboardingNext => '次へ';

  @override
  String get setupTitle => '最初のモデルを入手';

  @override
  String get setupIntro =>
      'モデルとは AI 本体です。この端末で動かすか、自分で管理するサーバーに接続します。設定はいつでも変更できます。';

  @override
  String get setupNoFitMessage =>
      'この端末のメモリとストレージでは動作するカタログモデルがありません。自分のサーバーを使用するか、GGUF ファイルを読み込むことはできます。';

  @override
  String setupCatalogError(String error) {
    return 'モデルカタログを読み込めませんでした: $error';
  }

  @override
  String setupDownloadTitle(String name) {
    return '$name をダウンロードしますか？';
  }

  @override
  String setupDownloadBody(int sizeMb, String license) {
    return 'Hugging Face から $sizeMb MB をダウンロードし、公開されているサイズと SHA-256 で確認のうえ、この端末内にプライベートに保存します。従量制の回線では Wi-Fi をご利用ください。\n\nライセンス: $license。';
  }

  @override
  String get setupLicenseNotSupplied => 'カタログのメタデータに記載なし';

  @override
  String get setupDiscoveryOffTitle => 'モデルの検索はオフです';

  @override
  String get setupDiscoveryOffBody =>
      '厳格オフラインモードまたはオンラインモデル検索のスイッチがオンのため、カタログには接続しません。1 つ戻って設定を変更するか、GGUF ファイルを読み込むか、下記で自分のサーバーを使用してください。';

  @override
  String get setupFindTitle => 'この端末に合うモデルを探す';

  @override
  String get setupFindBody =>
      'Blorple が空きメモリとストレージを確認し、動作しそうなモデルを表示します。選択すると Hugging Face からダウンロードされます。個人情報は送信されません。';

  @override
  String get setupFindModels => 'モデルを探す';

  @override
  String get setupCheckingDevice => '端末とカタログを確認中…';

  @override
  String get setupCouldNotLoad => 'モデルを読み込めませんでした';

  @override
  String get setupUnknownError => '不明なエラーです。';

  @override
  String get setupTryAgain => '再試行';

  @override
  String get setupHeadsUp => 'ご注意';

  @override
  String setupDownloading(String name) {
    return '$name をダウンロード中';
  }

  @override
  String get setupModelGeneric => 'モデル';

  @override
  String get setupProgressStarting => '開始中…';

  @override
  String setupProgress(
      String phase, String percent, String downloaded, String total) {
    return '$phase · $percent% · $downloaded / $total MB';
  }

  @override
  String get setupCancelDownload => 'ダウンロードをキャンセル';

  @override
  String setupInstalled(String name) {
    return '$name の準備ができました';
  }

  @override
  String get setupModelFallbackTitle => 'モデル';

  @override
  String get setupInstalledBody =>
      'インストールされ、既定のモデルとして設定されました。「はじめる」をタップするとチャットが開きます。最初の返信ではモデルの読み込みに時間がかかる場合があります。';

  @override
  String get setupUnknown => '不明';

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
    return '$size · $license · $badge · この端末では読み込み確認前';
  }

  @override
  String setupDownloadModelTooltip(String name) {
    return '$name をダウンロード';
  }

  @override
  String get setupOtherWays => '他の開始方法';

  @override
  String get setupOwnServerTitle => '自分の Ollama または互換サーバーを使用';

  @override
  String get setupOwnServerSubtitle => 'プライバシーとネットワークでアドレスを設定';

  @override
  String get setupImportGguf => '手持ちの GGUF ファイルを読み込む';

  @override
  String get setupDecideLater => '後で決める';

  @override
  String get setupDecideLaterSubtitle => 'モデルが必要なときにチャットが案内します';

  @override
  String setupDownloadFailed(String error) {
    return 'ダウンロードが完了しませんでした: $error。インストールはされていません。再試行するか、別のモデルを選んでください。';
  }

  @override
  String get setupDownload => 'ダウンロード';

  @override
  String setupDeviceSummary(
      String totalRam, String freeRam, String freeStorage) {
    return 'この端末: RAM $totalRam（空き $freeRam）、ストレージ空き $freeStorage。';
  }

  @override
  String get setupPhaseDownloading => 'ダウンロード中';

  @override
  String get skillDetailsTitle => 'スキルの詳細';

  @override
  String get skillNotFound => 'スキルが見つかりません';

  @override
  String get skillDescription => '説明';

  @override
  String get skillSource => 'ソース';

  @override
  String get skillActive => '有効・実行中';

  @override
  String get skillDisabled => '無効／一時停止';

  @override
  String get skillInstructions => 'スキルの手順';

  @override
  String get cloudAgentEngineTitle => 'コーディングエンジン';

  @override
  String get cloudAgentLeavesPhone => '端末外へ送信';

  @override
  String get cloudAgentLocalTitle => 'ローカル（オンデバイス）';

  @override
  String get cloudAgentBridgeUpdateTitle => 'ブリッジを v1.1.0+ に更新';

  @override
  String get cloudAgentEgressFilterTitle => 'ベストエフォート送信フィルター';

  @override
  String get cloudAgentConsentConfirm => '同意して続行';

  @override
  String get cloudAgentKeepLocal => 'ローカルのみ';

  @override
  String get chatGptContinueButton => 'ChatGPT で続行';

  @override
  String get chatGptUsingPlanBadge => 'ChatGPT プランを使用中';

  @override
  String get chatGptManageUsage => '利用状況を管理';

  @override
  String get chatGptSignOut => 'サインアウト';

  @override
  String get backgroundTasksAgentCommands => 'エージェントコマンド';

  @override
  String get backgroundTasksStop => '停止';

  @override
  String get backgroundTasksStopTurn => 'ターンを停止';

  @override
  String get backgroundTasksStopTurnTitle => 'エージェントのターンを停止しますか？';

  @override
  String backgroundTasksStopTurnBody(String agent) {
    return 'このコマンドだけでなく、$agent の現在のターンが停止されます。';
  }

  @override
  String get backgroundTasksManagedByClaude => 'バックグラウンド（Claude が管理）';

  @override
  String get backgroundTasksInterrupted => '中断されました';

  @override
  String get backgroundTasksUnknown => '状態不明';

  @override
  String get backgroundTasksOpenInChat => 'チャットで開く';

  @override
  String get backgroundTasksOutputTruncated => '出力の末尾 512 KiB を表示しています。';

  @override
  String get bridgeStartButton => 'ブリッジを起動';

  @override
  String get bridgeStartCopied => '`blorple start` をコピーしました';

  @override
  String get bridgeUpdateRunCommand => 'ブリッジを更新：`blorple update` を実行';

  @override
  String get bridgeUpdateUseSetup =>
      'ブリッジを更新：セットアップコマンドを実行（1.3.0 未満には `blorple update` がありません）';

  @override
  String get bridgeUpdateCopyButton => '更新コマンドをコピー';

  @override
  String get bridgeUpdateCopied => '更新コマンドをコピーしました';

  @override
  String get bridgeCommandsDocTitle => 'ブリッジコマンド (blorple)';

  @override
  String get liteModeTitle => 'ライトモード';

  @override
  String get liteSuggestionTitle => 'ライトモードを試す';

  @override
  String get liteSuggestionTurnOn => 'オンにする';

  @override
  String get liteSuggestionDismiss => '今はしない';

  @override
  String liteOfferSmallestModel(String model) {
    return 'ローカルモデルがありません。$model を入手しますか？';
  }

  @override
  String get liteOfferDownloadAction => '入手';

  @override
  String get handoffSnapshotTitle => 'スナップショット';

  @override
  String get handoffGoal => '目標';

  @override
  String get handoffConstraints => '制約';

  @override
  String get handoffDecisions => '決定事項';

  @override
  String get handoffProgress => '進捗';

  @override
  String get handoffOpenQuestions => '未解決の質問';

  @override
  String get handoffSave => '保存';

  @override
  String get loadToolsWhenNeededTitle => '必要なときだけツールを読み込む';

  @override
  String get mcpToolPinnedBadge => '固定済み';

  @override
  String contextToolTokensSaved(String tokens) {
    return 'ツールトークンを $tokens 節約';
  }

  @override
  String get projectsTitle => 'プロジェクト';

  @override
  String get projectNew => '新規プロジェクト';

  @override
  String get projectEdit => 'プロジェクトを編集';

  @override
  String get projectDelete => 'プロジェクトを削除';

  @override
  String get projectDeleteTitle => 'プロジェクトを削除しますか？';

  @override
  String get projectDeleteChats => 'チャットを削除';

  @override
  String get projectDeleteFiles => 'ファイルを削除';

  @override
  String get projectTabChats => 'チャット';

  @override
  String get projectTabFiles => 'ファイル';

  @override
  String get projectTabMemory => 'メモリ';

  @override
  String get projectNewChat => 'プロジェクトで新規チャット';

  @override
  String get projectMoveChat => 'プロジェクトへ移動';

  @override
  String get projectNoneOption => 'プロジェクトなし';

  @override
  String get projectNameLabel => 'プロジェクト名';

  @override
  String get projectPersonaLabel => 'ペルソナ';

  @override
  String get projectModelLabel => 'デフォルトモデル';

  @override
  String get projectNoDefault => 'デフォルト';

  @override
  String get projectRerollAvatar => 'アバターを変更';

  @override
  String get projectAddFile => 'ファイルを追加';

  @override
  String get projectAssignExistingFile => 'ファイルをリンク';

  @override
  String get projectRemoveFromProject => 'プロジェクトから外す';

  @override
  String get projectNoChats => 'チャットはありません';

  @override
  String get projectNoFiles => 'ファイルはありません';

  @override
  String get projectMemoryHint => 'プロジェクトメモリ…';

  @override
  String get projectSave => '保存';

  @override
  String get projectCreate => '作成';

  @override
  String get automationsTitle => 'オートメーション';

  @override
  String get automationNew => '新規オートメーション';

  @override
  String get automationEdit => 'オートメーションを編集';

  @override
  String get automationDelete => 'オートメーションを削除';

  @override
  String get automationDeleteTitle => 'オートメーションを削除しますか？';

  @override
  String get automationEmpty => 'オートメーションはありません';

  @override
  String get automationNameLabel => '名前';

  @override
  String get automationSourceLabel => 'ソース';

  @override
  String get automationSourceUrl => 'URL';

  @override
  String get automationSourceRss => 'フィード';

  @override
  String get automationSourceProjectFiles => 'プロジェクトファイル';

  @override
  String get automationSourceNotes => 'メモ';

  @override
  String get automationUrlLabel => 'URL';

  @override
  String get automationAllNotes => 'すべてのメモ';

  @override
  String get automationNoteLabel => 'メモ';

  @override
  String get automationPromptLabel => '指示';

  @override
  String get automationScheduleLabel => 'スケジュール';

  @override
  String get automationScheduleHourly => '1時間';

  @override
  String get automationScheduleSixHours => '6時間';

  @override
  String get automationScheduleDaily => '毎日';

  @override
  String get automationWifiOnly => 'Wi-Fi のみ';

  @override
  String get automationAutoRun => '起動時に実行';

  @override
  String get automationCheckNow => '今すぐ確認';

  @override
  String get automationRunNow => '今すぐ実行';

  @override
  String get automationOpenChat => 'チャットを開く';

  @override
  String get automationHistory => '履歴';

  @override
  String get automationNoHistory => '確認履歴はありません';

  @override
  String automationStatusQueued(int count) {
    return '$count 件待機中';
  }

  @override
  String get automationStatusUnchanged => '変更なし';

  @override
  String get automationStatusBlocked => 'オフライン';

  @override
  String get automationStatusError => 'エラー';

  @override
  String get automationStatusDone => '完了';
}
