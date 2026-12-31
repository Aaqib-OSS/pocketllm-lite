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
      'ブリッジを更新：セットアップコマンドをもう一度実行（このバージョンでは `blorple update` は動作しません）';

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

  @override
  String get errorLogTitle => 'エラーログ';

  @override
  String get errorLogExport => 'ログをエクスポート';

  @override
  String get errorLogClearTooltip => 'ログを消去';

  @override
  String get errorLogClearTitle => 'エラーログを消去しますか？';

  @override
  String get errorLogClearDescription => '保存された診断記録がすべて削除されます。';

  @override
  String get errorLogClear => '消去';

  @override
  String get errorLogCleared => 'エラーログを消去しました';

  @override
  String get errorLogSeverity => '重大度';

  @override
  String get errorLogCategory => 'カテゴリ';

  @override
  String get errorLogAllSeverities => 'すべての重大度';

  @override
  String get errorLogAllCategories => 'すべてのカテゴリ';

  @override
  String get errorLogEmpty => 'エラーの記録はありません';

  @override
  String get errorLogEmptyHint => '対応が必要な場合は、ここに診断情報が表示されます。';

  @override
  String get errorLogAll => 'すべて';

  @override
  String get errorLogTime => '時刻';

  @override
  String get errorLogDetails => '詳細';

  @override
  String get errorLogSuggestedFix => '推奨される対処方法';

  @override
  String get errorLogStackTrace => 'スタックトレース';

  @override
  String get errorLogClose => '閉じる';

  @override
  String get errorLogInfo => '情報';

  @override
  String get errorLogWarning => '警告';

  @override
  String get errorLogError => 'エラー';

  @override
  String get errorLogCritical => '重大';

  @override
  String get errorLogConnection => '接続';

  @override
  String get errorLogModelLoading => 'モデルの読み込み';

  @override
  String get errorLogInference => '推論';

  @override
  String get errorLogStorage => 'ストレージ';

  @override
  String get errorLogNetwork => 'ネットワーク';

  @override
  String get errorLogPermission => '権限';

  @override
  String get reportBugTitle => 'バグを報告';

  @override
  String get reportBugPrompt => '何が起きましたか？';

  @override
  String get reportBugOpenGithub => 'GitHub で Issue を作成';

  @override
  String get reportBugShareLog => 'エラーログを付けて共有';

  @override
  String get cloudTitle => 'Supabase バックアップ';

  @override
  String get cloudQuestion => 'Supabase プロジェクトをお持ちですか？';

  @override
  String get cloudYesConnect => 'はい、接続する';

  @override
  String get cloudCreateProject => '無料プロジェクトを作成';

  @override
  String get cloudAutomatic => '自動';

  @override
  String get cloudByHand => '手動';

  @override
  String get cloudProjectUrl => 'プロジェクト URL';

  @override
  String get cloudPublishableKey => '公開可能キー';

  @override
  String get cloudCopySql => 'SQL をコピー';

  @override
  String get cloudSqlCopied => 'SQL をコピーしました';

  @override
  String get cloudOpenSqlEditor => 'SQL エディタを開く';

  @override
  String get cloudAccessToken => 'アクセストークン';

  @override
  String get cloudTokenNote => '設定時に一度だけ使用し、保存しません。';

  @override
  String get cloudCreateToken => 'トークンを作成';

  @override
  String get cloudSkipConfirmation => 'メール確認を省略';

  @override
  String get cloudConnect => '接続';

  @override
  String get cloudLogIn => 'ログイン';

  @override
  String get cloudSignUp => '新規登録';

  @override
  String get cloudEmail => 'メール';

  @override
  String get cloudPassword => 'パスワード';

  @override
  String get cloudOtherProject => '別のプロジェクトを使う';

  @override
  String get cloudChecking => '変更を確認中';

  @override
  String cloudRestoring(String what) {
    return '復元中：$what';
  }

  @override
  String cloudBackingUp(String what) {
    return 'バックアップ中：$what';
  }

  @override
  String get cloudStopped => '停止中';

  @override
  String get cloudStoppedNotice => 'Supabaseのバックアップが停止しています。';

  @override
  String get cloudStoppedOpen => '開く';

  @override
  String get cloudNotYet => 'まだバックアップなし';

  @override
  String cloudBackedUp(String when) {
    return 'バックアップ済み $when';
  }

  @override
  String get cloudBringBack => '元に戻す';

  @override
  String get cloudDeleteToo => 'バックアップからも削除';

  @override
  String cloudFilesTooLarge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個のファイルは大きすぎてバックアップできません',
    );
    return '$_temp0';
  }

  @override
  String get cloudContinue => '続ける';

  @override
  String get cloudBackUpNow => '今すぐバックアップ';

  @override
  String get cloudAutomaticBackup => '自動バックアップ';

  @override
  String get cloudUnlockKeys => '保存した API キーのロック解除';

  @override
  String get cloudViewData => 'Supabase でデータを見る';

  @override
  String get cloudSignOut => 'ログアウト';

  @override
  String get cloudSignOutMessage =>
      'チャットはこの端末に残ります。Supabase プロジェクトも保存されるので、次回はパスワードだけでログインできます。';

  @override
  String get cloudDisconnect => 'プロジェクトの接続を解除';

  @override
  String get cloudDisconnectMessage =>
      'この端末からプロジェクトの情報を消します。バックアップと端末内のデータは残ります。';

  @override
  String get cloudCancel => 'キャンセル';

  @override
  String get cloudDelete => '削除';

  @override
  String cloudMassDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'バックアップから $count 件を削除しますか？',
    );
    return '$_temp0';
  }

  @override
  String get cloudMassDeleteMessage => 'この端末からはすでに消えています。削除すると元に戻せません。';

  @override
  String get cloudOtherAccountTitle => '別のアカウント';

  @override
  String get cloudOtherAccountMessage =>
      'この端末は別のアカウントにバックアップされていました。続けると、端末内のすべてを今ログインしたアカウントに追加します。';

  @override
  String get cloudUnlock => 'ロック解除';

  @override
  String get cloudOldPassword => '以前のパスワード';

  @override
  String get cloudReplaceKeys => '新しいキーでやり直す';

  @override
  String get cloudReplaceKeysMessage =>
      '以前のパスワードで保存した API キーは削除されます。この端末のキーは保存し直します。';

  @override
  String get cloudStepChats => 'チャット';

  @override
  String get cloudStepCode => 'Code セッション';

  @override
  String get cloudStepDocuments => 'ドキュメント';

  @override
  String get cloudStepFiles => 'ファイル';

  @override
  String get cloudStepSettings => '設定';

  @override
  String get cloudStepOther => 'その他';

  @override
  String get cloudErrorUrl => 'Supabase プロジェクトのアドレスではありません。';

  @override
  String get cloudErrorKey => 'このプロジェクトのキーではありません。公開可能キーを使ってください。';

  @override
  String get cloudErrorSecretKey =>
      'これはシークレットキーです。プロジェクト全体にアクセスできるため、Blorple では使えません。公開可能キーを使ってください。';

  @override
  String get cloudErrorUnreachable => 'Supabase プロジェクトから応答がありません。接続を確認してください。';

  @override
  String get cloudErrorBlocked =>
      '厳格オフラインモードがブロックしています。プライバシーとネットワークでオフにしてください。';

  @override
  String get cloudErrorPaused =>
      'Supabase プロジェクトは一時停止中です。Supabase のダッシュボードで再開してください。';

  @override
  String get cloudErrorSetup =>
      'Blorple のテーブルがありません。プロジェクトで SQL を実行してから、もう一度お試しください。';

  @override
  String get cloudErrorUpdate => 'このバックアップは新しいバージョンで作られました。Blorple を更新してください。';

  @override
  String get cloudErrorToken =>
      'Supabase がこのトークンを拒否しました。このプロジェクトのデータベース、認証設定、API キーへのアクセスが必要です。';

  @override
  String get cloudErrorPassword => 'メールまたはパスワードが違います。';

  @override
  String get cloudErrorEmailTaken => 'このメールは登録済みです。ログインしてください。';

  @override
  String get cloudErrorEmail => 'メールアドレスを確認してください。';

  @override
  String get cloudErrorConfirm =>
      '先にメールを確認してからログインしてください。省略するには、プロジェクトの認証設定で「Confirm email」をオフにします。';

  @override
  String get cloudErrorWeak => 'もっと長いパスワードにしてください。';

  @override
  String get cloudErrorSignups => 'プロジェクトの認証設定で新規登録がオフになっています。';

  @override
  String get cloudErrorSession => 'もう一度ログインしてください。';

  @override
  String get cloudErrorFull => 'Supabase プロジェクトの容量がいっぱいです。';

  @override
  String get cloudErrorRate => 'Supabase が混み合っています。まもなく再試行します。';

  @override
  String get cloudErrorVault => 'これらのキーは以前のパスワードでロックされています。';

  @override
  String get cloudErrorMassDelete =>
      'この端末から多くの項目が消えています。バックアップからはまだ何も削除していません。';

  @override
  String get cloudErrorServer =>
      'Supabase プロジェクトで問題が発生しました。詳細はエラーログと Supabase にあります。';

  @override
  String get showPassword => '表示';

  @override
  String get hidePassword => '非表示';

  @override
  String get connectorsSheetTitle => 'コネクタ';

  @override
  String get connectorsAdd => '追加';

  @override
  String get connectorsOffline => '完全オフラインがオンです。';

  @override
  String get connectorOther => '別の MCP サーバー';

  @override
  String get connectorSignIn => 'ログイン';

  @override
  String get connectorSignOut => 'ログアウト';

  @override
  String get connectorConnect => '接続';

  @override
  String get connectorDismiss => '閉じる';

  @override
  String get connectorGetToken => 'トークンを取得';

  @override
  String get connectorReads => '確認なしで読み取る';

  @override
  String connectorNeedsSignIn(String name) {
    return '$name へのログインが必要です';
  }

  @override
  String connectorNotConnected(String name) {
    return '$name は接続されていません';
  }

  @override
  String connectorToolCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ツール $count 個',
    );
    return '$_temp0';
  }

  @override
  String get connectorsConnectService => 'サービスを接続';

  @override
  String get connectorFolders => 'スマホのフォルダ';

  @override
  String get connectorFolderAdd => 'スマホのフォルダ';

  @override
  String get connectorFolderRemove => 'フォルダを外す';

  @override
  String get connectorFolderMissing => '見つかりません';

  @override
  String get mcpProgramTitle => 'デバイス上のプログラム';

  @override
  String get mcpProgramCommand => 'コマンドまたはJSON設定';

  @override
  String get mcpProgramName => '名前';

  @override
  String get mcpProgramVariables => '環境変数';

  @override
  String get mcpProgramDevice => 'デバイス';

  @override
  String get mcpProgramReview => '確認';

  @override
  String get mcpProgramRemove => '削除';

  @override
  String get mcpProgramBack => '戻る';

  @override
  String get mcpProgramRun => '許可して実行';

  @override
  String get mcpProgramStarting => '起動中…';

  @override
  String get mcpProgramDone => '完了';

  @override
  String get mcpProgramPair => 'デバイスを接続';

  @override
  String get mcpProgramNeedsDevice => 'CodeでTermuxまたはパソコンを接続してください。';

  @override
  String mcpProgramRunTitle(String device) {
    return '$deviceで実行しますか?';
  }

  @override
  String mcpProgramWarning(String device) {
    return '$device上であなたのユーザーとしてファイルを読み、通信できます。信頼できるプログラムだけを実行してください。';
  }

  @override
  String get usageTitle => '使用量';

  @override
  String get usageRefresh => '使用量を更新';

  @override
  String get usageLimitsTab => '上限';

  @override
  String get usageModelsTab => 'モデル別';

  @override
  String get usageNoDevice => 'デバイスが接続されていません';

  @override
  String get usageConnectDevice => 'デバイスを接続';

  @override
  String get usageNoAgents => 'このデバイスにコーディングエージェントはありません';

  @override
  String get usageNoTokens => 'この期間に使用したトークンはありません';

  @override
  String get usageToday => '今日';

  @override
  String usageDays(int count) {
    return '$count日間';
  }

  @override
  String usageHours(int count) {
    return '$count時間';
  }

  @override
  String get usageDaily => '1日';

  @override
  String get usageWeekly => '1週間';

  @override
  String get usageMonthly => '1か月';

  @override
  String get usageLimit => '上限';

  @override
  String usageLeft(int percent) {
    return '残り$percent%';
  }

  @override
  String usageResetsIn(String time) {
    return '$time後にリセット';
  }

  @override
  String get usageHasReset => 'リセット済みです。更新して確認してください。';

  @override
  String usageChecked(String time) {
    return '確認: $time';
  }

  @override
  String get usageJustNow => 'たった今';

  @override
  String usageAgo(String time) {
    return '$time前';
  }

  @override
  String usageSpanDaysHours(int days, int hours) {
    return '$days日$hours時間';
  }

  @override
  String usageSpanDays(int days) {
    return '$days日';
  }

  @override
  String usageSpanHoursMinutes(int hours, int minutes) {
    return '$hours時間$minutes分';
  }

  @override
  String usageSpanHours(int hours) {
    return '$hours時間';
  }

  @override
  String usageSpanMinutes(int minutes) {
    return '$minutes分';
  }

  @override
  String usageTokens(String count) {
    return '$countトークン';
  }

  @override
  String usageInput(String count) {
    return '入力 $count';
  }

  @override
  String usageOutput(String count) {
    return '出力 $count';
  }

  @override
  String usageCached(String count) {
    return 'キャッシュ $count';
  }

  @override
  String get usageNoPlan => 'このサインインにはプランの上限がありません';

  @override
  String get usageNotReported => '上限を報告しません';

  @override
  String get usageSignIn => '上限を見るにはこのエージェントにサインインしてください';

  @override
  String usageNoModelCounts(String name) {
    return '$nameはモデル別のトークンを報告しません';
  }

  @override
  String get usageStrictOffline => '厳格オフラインモードがオンのため、上限は確認していません';

  @override
  String usageUnreachable(String name) {
    return '$nameに接続できませんでした';
  }

  @override
  String get usageUpdateBridge => '使用量を見るにはブリッジを更新してください';

  @override
  String get serverAllowedDevices => '許可するデバイス';

  @override
  String get connectDeviceTitle => 'デバイスを接続';

  @override
  String get connectDeviceScanHint => 'スキャンすると別のデバイスのブラウザでチャットできます';

  @override
  String get connectDeviceNotEncrypted => 'ネットワーク内の通信は暗号化されません';

  @override
  String get connectDeviceQrLabel => 'アドレスとキーの QR コード';

  @override
  String get connectDeviceAddress => 'アドレス';

  @override
  String get connectDeviceKey => 'API キー';

  @override
  String get connectDeviceVariables => '環境変数';

  @override
  String get connectDeviceCopySettings => '設定をコピー';

  @override
  String get connectDeviceCopied => 'コピーしました';

  @override
  String get connectDeviceRecent => '最近のデバイス';

  @override
  String get connectDeviceBlocked => 'ブロック済み';

  @override
  String get connectDeviceNoNetwork => '先に Wi-Fi に接続してください';

  @override
  String get replySettingsTitle => '応答設定';

  @override
  String get replySettingsAdvanced => '詳細設定';

  @override
  String get replySettingsReset => 'リセット';

  @override
  String get replySettingsMinP => 'Min-P';

  @override
  String get replySettingsTopK => 'Top-K';

  @override
  String get replySettingsRepeatPenalty => '繰り返しペナルティ';

  @override
  String get replySettingsPresencePenalty => '出現ペナルティ';

  @override
  String get replySettingsFrequencyPenalty => '頻度ペナルティ';

  @override
  String get replySettingsSeed => 'シード';

  @override
  String get replySettingsMaxTokens => '最大トークン数';

  @override
  String get replySettingsApply => '適用';

  @override
  String get chatTemplateLabel => 'チャットテンプレート';

  @override
  String get chatTemplateFromFile => 'ファイルから';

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
  String get chatTemplatePlain => 'プレーン補完';

  @override
  String get chatTemplateOverrideWarning => 'テンプレートが合わないと応答品質が下がります。';

  @override
  String get lorebooksTitle => 'ロアブック';

  @override
  String get lorebooksEmpty => 'ロアブックはまだありません';

  @override
  String get lorebooksCreate => 'ロアブックを作成';

  @override
  String get lorebooksImport => 'ロアブックをインポート';

  @override
  String get lorebooksEdit => 'ロアブックを編集';

  @override
  String get lorebooksDelete => 'ロアブックを削除';

  @override
  String get lorebooksDeleteTitle => 'ロアブックを削除しますか？';

  @override
  String lorebooksDeleteMessage(String name) {
    return '「$name」とすべての項目を削除しますか？';
  }

  @override
  String get lorebooksNameLabel => '名前';

  @override
  String get lorebooksScanDepth => 'スキャン深度';

  @override
  String get lorebooksBudgetPercent => 'トークン上限';

  @override
  String get lorebooksRecursive => '再帰スキャン';

  @override
  String lorebooksEntryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件の項目',
      one: '1件の項目',
    );
    return '$_temp0';
  }

  @override
  String get lorebooksEntriesEmpty => '項目はまだありません';

  @override
  String get lorebooksAddEntry => '項目を追加';

  @override
  String get lorebooksEditEntry => '項目を編集';

  @override
  String get lorebooksDeleteEntryTitle => '項目を削除しますか？';

  @override
  String get lorebooksDeleteEntryMessage => 'このロアブック項目を削除しますか？';

  @override
  String get lorebooksEntryKeys => 'キー';

  @override
  String get lorebooksEntryContent => 'テキスト';

  @override
  String get lorebooksEntryConstant => '常に有効';

  @override
  String get lorebooksEntryOrder => '順序';

  @override
  String get lorebooksEntryTitle => 'タイトル';

  @override
  String get lorebooksEntrySecondaryKeys => '補助キー';

  @override
  String get lorebooksEntrySelectiveLogic => '補助条件';

  @override
  String get lorebooksEntryCaseSensitive => '大文字小文字を区別';

  @override
  String get lorebooksEntryMatchWholeWords => '単語単位で一致';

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
    return '「$name」をインポートしました';
  }

  @override
  String get lorebooksLinkedSection => 'リンク済みのロアブック';

  @override
  String get lorebooksManage => 'ロアブックを管理';

  @override
  String get lorebooksSave => '保存';

  @override
  String get lorebooksDeleteAction => '削除';

  @override
  String get ragSearchOptionsTitle => '検索オプション';

  @override
  String get ragSearchSourcesLabel => '検索対象';

  @override
  String get ragSourceDocuments => 'ドキュメント';

  @override
  String get ragSourceMemories => 'メモリ';

  @override
  String get ragSourceBoth => '両方';

  @override
  String get ragQueryRewriteTitle => 'クエリ書き換え';

  @override
  String get ragHydeTitle => '仮想回答 (HyDE)';

  @override
  String get ragListwiseRerankTitle => 'リストワイズ再ランキング';

  @override
  String get ragReindexDocuments => 'ドキュメントを再インデックス';

  @override
  String get ragReindexDocument => '再インデックス';

  @override
  String ragReindexDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件のドキュメントを再インデックスしました',
      zero: 'すべてのドキュメントは最新です',
    );
    return '$_temp0';
  }

  @override
  String get ragNeedsReview => '要確認';

  @override
  String get ragOcrConfidenceSection => 'ページごとの OCR 信頼度';

  @override
  String ragOcrPageConfidence(int page, int percent) {
    return '$page ページ: $percent%';
  }

  @override
  String get ragOcrConfidenceUnavailable => 'ページごとの OCR 信頼度は報告されませんでした。';

  @override
  String ragPagesWithoutTextCount(int count) {
    return 'テキストなし $count ページ';
  }

  @override
  String get personaGreeting => '最初のあいさつ';

  @override
  String get characterCardTooLarge => 'このカードは 8 MB を超えています。';

  @override
  String get characterCardNotInPicture =>
      'この画像にはキャラクターが含まれていません。スクリーンショットや圧縮したコピーではなく、元の PNG を使ってください。';

  @override
  String get characterCardNotACard => 'このファイルはキャラクターカードではありません。';

  @override
  String get characterCardNoName => 'このカードにはキャラクター名がありません。';

  @override
  String ragPagesWithoutText(String pages) {
    return 'テキストのないページ: $pages';
  }

  @override
  String get ragIndexingCancelled => 'ドキュメントのインデックス作成をキャンセルしました。';

  @override
  String get ragFileAdded =>
      'ファイルを追加しました。開いているチャットはプロジェクト内にあります。そこで使うには、プロジェクトで「ファイルをリンク」をタップしてください。';

  @override
  String get ragFileAddedToProject => 'ファイルを追加しました。このプロジェクトの新しいチャットで使われます。';

  @override
  String get ragFileAddedToChat => 'ファイルを追加しました。開いているチャットで使われます。';

  @override
  String get ragCancelIndexing => 'キャンセル';

  @override
  String get ragEditMemoryTitle => 'メモリを編集';

  @override
  String get ragSaveChanges => '保存';

  @override
  String get replyVersionPrevious => '前のバージョン';

  @override
  String get replyVersionNext => '次のバージョン';

  @override
  String replyVersionCounter(int current, int total) {
    return 'バージョン $current / $total';
  }

  @override
  String get replyRegenerate => '再生成';

  @override
  String get replyDeleteVersion => 'このバージョンを削除';

  @override
  String get replyMoreActions => '返信のその他の操作';

  @override
  String get temporaryChat => '一時チャット';

  @override
  String get temporaryChatBadge => '一時';

  @override
  String get temporaryChatTurnOff => '一時チャットを終了';

  @override
  String get temporaryChatEmptyHint => '履歴にもメモリにも保存されません。';

  @override
  String get temporaryChatKeep => 'チャットを保存';

  @override
  String get temporaryChatLeaveTitle => '一時チャットを離れますか？';

  @override
  String get temporaryChatLeaveBody => 'このチャットは保存されていません。履歴に残すか削除するか選んでください。';

  @override
  String get temporaryChatDelete => '削除';

  @override
  String get modelFitFilterChip => 'この端末に合う';

  @override
  String get modelFitSortOption => 'この端末に合う順';

  @override
  String get modelFitBadgeFits => '適合（推定）';

  @override
  String get modelFitBadgeTight => 'ぎりぎり（推定）';

  @override
  String get modelFitBadgeTooLarge => '大きすぎ（推定）';

  @override
  String get modelFitBadgeUnknown => '不明';

  @override
  String get modelFitEstimateNote => 'ファイルサイズと端末のRAMに基づく推定です。';

  @override
  String get storageTitle => 'ストレージ';

  @override
  String get storageFreeSpace => '空き容量';

  @override
  String get storageFreeSpaceUnknown => '不明';

  @override
  String get storageModelsUsed => 'モデル';

  @override
  String get storageLeftoversSection => '残っている途中ダウンロード';

  @override
  String get storageInstalledSection => 'インストール済みモデル';

  @override
  String get storageNoModels => '保存されたモデルはありません';

  @override
  String get storageQuantUnknown => '量子化不明';

  @override
  String get storageVerified => '検証済み';

  @override
  String get storageHashAvailable => '未検証';

  @override
  String get storageNoHashKnown => 'ハッシュ不明';

  @override
  String get storageChecksumMismatch => 'チェックサム不一致';

  @override
  String get storageVerifyFile => 'ファイルを検証';

  @override
  String get storageVerifying => '検証中…';

  @override
  String get storageVerifyPassed => 'SHA-256を検証しました';

  @override
  String get storageVerifyFailed => 'SHA-256が一致しません — ファイルが不完全か破損している可能性があります';

  @override
  String get storageVerifyNoHash => 'このファイルの信頼できるSHA-256ハッシュは不明です';

  @override
  String storageVerifyError(String error) {
    return '検証に失敗しました: $error';
  }

  @override
  String storageDeleteModelTitle(String name) {
    return '$nameを削除しますか？';
  }

  @override
  String storageDeleteModelBody(String size) {
    return '端末ストレージから$sizeを削除します。';
  }

  @override
  String get storageDeleteLeftoverTitle => '途中ファイルを削除しますか？';

  @override
  String storageDeleteLeftoverBody(String name, String size) {
    return '残っているファイル $name（$size）を削除します。';
  }

  @override
  String get storageDeleteAllLeftovers => 'すべて整理';

  @override
  String get storageDeleteAllLeftoversTitle => '残っている途中ファイルをすべて削除しますか？';

  @override
  String storageDeleteAllLeftoversBody(int count, String size) {
    return '$count件の途中ファイル（$size）を削除します。';
  }

  @override
  String get storageDeleteAction => '削除';

  @override
  String storageDeletedMessage(String name) {
    return '$nameを削除しました';
  }

  @override
  String get abiUnsupportedTitle => '端末内モデルは利用できません';

  @override
  String abiUnsupportedBody(String abi) {
    return 'この端末（$abi）にはローカルモデル実行環境がありません。代わりにOllamaやOpenAI互換サーバーなどのリモートプロバイダーをご利用ください。';
  }

  @override
  String get abiOpenProvidersAction => 'プロバイダーを開く';

  @override
  String get ollamaTreatAsVisionTitle => 'ビジョンモデルとして扱う';

  @override
  String get ollamaVisionSetByYou => '手動設定';

  @override
  String get ollamaVisionSetByYouNotice => 'あなたがビジョンを有効にしました（Ollamaによる未検証）。';

  @override
  String get ollamaVisionBadge => 'ビジョン · 手動設定';

  @override
  String get ragIndexAgain => '再インデックス';

  @override
  String ragDocumentsNeedReindex(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件のドキュメントを再インデックスする必要があります',
    );
    return '$_temp0';
  }

  @override
  String get ragEmbedderMissingNotice =>
      '埋め込みモデルがインストールされていません。ダウンロードされるまでキーワード検索を使用します。';

  @override
  String ragEmbedderBrokenNotice(String error) {
    return '埋め込みモデルを実行できませんでした（$error）。代わりにキーワード検索を使用します。';
  }

  @override
  String get ragConnectionsTitle => 'つながり';

  @override
  String ragConnectionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件のつながり',
    );
    return '$_temp0';
  }

  @override
  String ragConnectionsFull(int count) {
    return '$count件のつながり（上限に達しました）';
  }

  @override
  String get ragConnectionsWaiting => '次の返信のあとに始まります';

  @override
  String get ragConnectionsNeedModel => 'この端末にあるチャットモデルが必要です';

  @override
  String get voiceTitle => '音声';

  @override
  String get voiceReadRepliesAloud => '返信を読み上げる';

  @override
  String get voicePickerLabel => '音声';

  @override
  String get voiceAutomatic => '自動';

  @override
  String get voiceNeedsInternet => 'インターネットが必要';

  @override
  String get voiceNeuralGroup => 'ニューラル音声';

  @override
  String get voiceSpeedLabel => '速度';

  @override
  String get voiceListen => '試聴';

  @override
  String get voiceStop => '停止';

  @override
  String get voiceReadAloudTooltip => '読み上げる';

  @override
  String get voiceStopReadingTooltip => '読み上げを停止';

  @override
  String get voiceSampleSentence => 'Blorpleはこのように返信を読み上げます。';

  @override
  String get providerInputPriceLabel => '入力 100万トークンの価格 (USD)';

  @override
  String get providerOutputPriceLabel => '出力 100万トークンの価格 (USD)';

  @override
  String get providerPriceInvalidError => '0以上の有効な価格を入力してください。';

  @override
  String get usageRemoteProviders => 'リモートプロバイダー';

  @override
  String get usageMonthLabel => '月';

  @override
  String usageTokensInOut(String input, String output) {
    return '入力 $input · 出力 $output';
  }

  @override
  String usageAboutCost(String amount) {
    return '約 $amount';
  }

  @override
  String usageRepliesWithoutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'カウントなしの返信 $count件',
    );
    return '$_temp0';
  }

  @override
  String get usageClearAction => '消去';

  @override
  String get usageClearTitle => 'リモート使用量を消去しますか？';

  @override
  String get usageClearBody => 'この端末に記録されたリモートプロバイダーのトークン数とコストを削除します。';

  @override
  String get audioWorkspace => 'オーディオワークスペース';

  @override
  String get audioSource => '録音';

  @override
  String get audioRecord => '録音する';

  @override
  String get audioUpload => 'ファイルを選ぶ';

  @override
  String get audioResume => '再開';

  @override
  String get audioPause => '一時停止';

  @override
  String get audioPlay => '再生';

  @override
  String get audioStopSave => '停止して保存';

  @override
  String get audioDiscard => 'キャンセルして削除';

  @override
  String get audioRename => '名前を変更';

  @override
  String get audioReplace => '別のものを選ぶ';

  @override
  String get transcribe => '文字起こし';

  @override
  String get transcriptLanguage => '話されている言語';

  @override
  String get transcriptLanguageAuto => '自動検出';

  @override
  String get transcriptModel => '音声認識モデル';

  @override
  String get transcriptModelSetup => '音声認識モデルをダウンロード';

  @override
  String transcriptModelWhy(String model) {
    return '$model はこのスマートフォン上で音声を文字にします。録音がアップロードされることはありません。';
  }

  @override
  String get transcripts => '文字起こし一覧';

  @override
  String get transcriptGone => 'この文字起こしは削除されました。';

  @override
  String get transcriptReading => '録音を読み込み中';

  @override
  String transcriptProgress(String done, String total) {
    return '$done / $total';
  }

  @override
  String transcriptStoppedAt(String time) {
    return '$time で停止';
  }

  @override
  String get transcriptContinue => '続ける';

  @override
  String get transcriptBusy => '別の録音を文字起こし中です。';

  @override
  String get transcriptProblemMissing => '録音はこのスマートフォンにもうありません。文字は残っています。';

  @override
  String get transcriptProblemNoSound => 'このファイルには音声がありません。';

  @override
  String get transcriptProblemUnsupported => 'このスマートフォンではこの種類の音声ファイルを読めません。';

  @override
  String get transcriptProblemTooLong => '録音は最長 4 時間までです。';

  @override
  String get transcriptProblemBroken => 'この音声ファイルは壊れています。';

  @override
  String get transcriptProblemNoSpeech => 'この録音に話し声は見つかりませんでした。';

  @override
  String get transcriptProblemNoModel => '音声認識モデルがこのスマートフォンにありません。';

  @override
  String get transcriptProblemReplyRunning => 'チャットの返信が終わってから続けてください。';

  @override
  String get transcriptProblemLowMemory =>
      'この音声認識モデルに必要な空きメモリがありません。他のアプリを閉じるか、小さいモデルを選んでください。';

  @override
  String get transcriptProblemEngine => '音声認識モデルが失敗しました。ここまでの内容は残っています。';

  @override
  String get transcriptNotUnderstood => '聞き取れませんでした';

  @override
  String get transcriptSpeakerChange => '話者の交代（推測）';

  @override
  String get transcriptGuessSpeakers => '話者の交代を推測';

  @override
  String get transcriptHideSpeakers => '話者の交代を隠す';

  @override
  String get transcriptSearch => '本文を検索';

  @override
  String get transcriptEdit => 'テキストを編集';

  @override
  String get transcriptEditDone => '編集を終える';

  @override
  String get transcriptMore => 'その他';

  @override
  String get transcriptCopy => 'コピー';

  @override
  String get transcriptCopied => 'コピーしました';

  @override
  String get transcriptShare => '共有';

  @override
  String get transcriptSaveFile => 'ファイルとして保存';

  @override
  String get transcriptFormatText => 'テキスト';

  @override
  String get transcriptFormatSubtitles => '字幕 (SRT)';

  @override
  String get transcriptAgain => 'もう一度文字起こし';

  @override
  String get transcriptAgainMessage => 'テキストは書き直され、編集内容は失われます。';

  @override
  String get transcriptDelete => '削除';

  @override
  String get transcriptDeleteMessage => '文字と録音がこのスマートフォンから削除されます。';

  @override
  String get transcriptDeleteKnowledge => 'ナレッジベースからも削除しますか？';

  @override
  String get transcriptKeep => '残す';

  @override
  String get transcriptNotes => 'メモ';

  @override
  String get transcriptNotesCreate => 'メモを作成';

  @override
  String get transcriptNotesAgain => 'メモを書き直す';

  @override
  String get transcriptNotesActions => 'やること';

  @override
  String transcriptNotesPart(int part, int parts) {
    return 'メモを作成中（$part/$parts）';
  }

  @override
  String get transcriptNotesFailed => 'メモを作成できませんでした。';

  @override
  String get transcriptNotesNoModel => '先にチャットモデルを選んでください。';

  @override
  String transcriptNotesRemote(String model) {
    return 'テキストを $model に送信しますか？';
  }

  @override
  String get transcriptNotesRemoteMessage =>
      'このモデルはこのスマートフォンでは動作しません。文字起こし全体が外部に送られます。';

  @override
  String get transcriptNotesSend => '送信';

  @override
  String get transcriptKnowledgeAdd => 'ナレッジに追加';

  @override
  String get transcriptKnowledgeUpdate => 'ナレッジを更新';

  @override
  String get transcriptKnowledgeAdded => 'ナレッジベースに追加しました';

  @override
  String get transcriptBack10 => '10 秒戻る';

  @override
  String get transcriptForward10 => '10 秒進む';

  @override
  String transcriptOpenAt(String time) {
    return '$time から録音を開く';
  }

  @override
  String get transcriptSave => '保存';

  @override
  String get computersTitle => 'コンピューター';

  @override
  String get computersEmpty => 'コンピューターはまだありません';

  @override
  String get computersEmptyHint =>
      'コンピューターで「blorple share-models」を実行し、表示されたコードをスキャンしてください';

  @override
  String get computersScan => 'コードをスキャン';

  @override
  String get computersPaste => 'リンクを貼り付け';

  @override
  String get computersFind => 'このネットワークで探す';

  @override
  String get computersStop => '停止';

  @override
  String get computersFound => 'このネットワーク上';

  @override
  String get computersNoneFound => 'モデルサーバーは見つかりませんでした';

  @override
  String get computersConnected => '接続済み';

  @override
  String get computersUnreachable => '応答なし';

  @override
  String get computersPairAgain => '再ペアリングが必要';

  @override
  String get computersPair => 'ペアリング';

  @override
  String get computersPaired => 'ペアリング済み';

  @override
  String get computersNoCode => 'この写真に QR コードがありません';

  @override
  String get computersWrongCode => 'コンピューター用のコードではありません';

  @override
  String get computersOtherCode => '別のコンピューターのコードです';

  @override
  String get computersLink => 'リンク';

  @override
  String computersEncrypted(String fingerprint) {
    return '暗号化 · $fingerprint';
  }

  @override
  String get computersNotEncrypted =>
      '暗号化されません。このネットワークの他の人にメッセージを読まれる可能性があります';

  @override
  String computersModelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'モデル $count 個',
      zero: 'モデルなし',
    );
    return '$_temp0';
  }

  @override
  String get computersName => '名前';

  @override
  String get computersFallback => '応答がないとき';

  @override
  String get computersFallbackNone => 'メッセージを表示';

  @override
  String get computersVision => '画像入力に対応';

  @override
  String get computersTools => 'ツールに対応';

  @override
  String get computersRemove => '削除';

  @override
  String computersRemoveTitle(String name) {
    return '$name を削除しますか？';
  }

  @override
  String get computersRemoveBody =>
      'このスマートフォンからキーを削除します。もう一度使うには、再びペアリングしてください。';

  @override
  String computersAnsweredHere(String computer, String model) {
    return '$computer を利用できなかったため、このスマートフォンの $model が回答しました。';
  }

  @override
  String get computersConnect => '接続';

  @override
  String get computersRefused => '拒否されました。このコンピューターで新しいコードを表示してください。';

  @override
  String get computersRetry => '再試行';

  @override
  String get settingsCopy => 'コピー';

  @override
  String get settingsNone => 'なし';

  @override
  String settingsErrorPrefix(String error) {
    return 'エラー: $error';
  }

  @override
  String get settingsProvidersTitle => 'プロバイダー';

  @override
  String get settingsProvidersAddTooltip => 'プロバイダーを追加';

  @override
  String get settingsProvidersRefreshTooltip => 'プロバイダーを更新';

  @override
  String get settingsProvidersInvalidUrl => '有効な HTTP または HTTPS URL を入力してください。';

  @override
  String get settingsProvidersRemoteWarningTitle => 'リモートエンドポイントの警告';

  @override
  String settingsProvidersRemoteWarningBody(String url) {
    return 'チャットメッセージとプロンプトは $url に送信されます。信頼できるサーバーの場合のみ続行してください。';
  }

  @override
  String get settingsProvidersTrustAndSave => '信頼して保存';

  @override
  String settingsProvidersOllamaUpdated(String url) {
    return 'Ollama エンドポイントを $url に更新しました';
  }

  @override
  String get settingsProvidersAddOpenAiCompatible => 'OpenAI 互換プロバイダーを追加';

  @override
  String get settingsProvidersEditProvider => 'プロバイダーを編集';

  @override
  String get settingsProvidersNameLabel => 'プロバイダー名';

  @override
  String get settingsProvidersBaseUrlLabel => 'ベース URL';

  @override
  String get settingsProvidersApiKeyOptional => 'API キー（任意）';

  @override
  String get settingsProvidersModelIdLabel => 'モデル ID';

  @override
  String get settingsProvidersContextLengthOptional => 'コンテキスト長（任意）';

  @override
  String get settingsProvidersCustomHeadersOptional => 'カスタムヘッダー（JSON・任意）';

  @override
  String get settingsProvidersStreaming => 'ストリーミング';

  @override
  String get settingsProvidersTestAndSave => 'テストして保存';

  @override
  String get settingsProvidersRequiredFieldsError =>
      '名前、HTTP(S) ベース URL、モデル ID は必須です。';

  @override
  String get settingsProvidersContextMinError => 'コンテキスト長は 512 以上である必要があります。';

  @override
  String get settingsProvidersConfirmTransferTitle => 'リモートデータ送信の確認';

  @override
  String settingsProvidersConfirmTransferBody(String host) {
    return 'プロンプト、添付ファイル、モデルパラメーターが $host に送信される場合があります。この運営者を信頼できる場合のみ続行してください。';
  }

  @override
  String get settingsProvidersTrustAndTest => '信頼してテスト';

  @override
  String settingsProvidersModelNotReported(String modelId) {
    return 'エンドポイントからモデル $modelId が報告されませんでした。';
  }

  @override
  String settingsProvidersValidationFailed(String error) {
    return 'プロバイダーの検証に失敗しました: $error';
  }

  @override
  String get settingsProvidersInvalidPort => '有効な TCP ポート（0-65535）を入力してください。';

  @override
  String get settingsProvidersExposeApiTitle => 'ローカルネットワークに API を公開しますか？';

  @override
  String get settingsProvidersExposeApiBody =>
      'このネットワーク上の他のデバイスから、暗号化されていない HTTP でこのポートの Blorple にアクセスできるようになります。信頼できるネットワークでのみ使用し、API キーを厳重に管理してください。';

  @override
  String get settingsProvidersExposeWithKey => 'API キー付きで公開';

  @override
  String settingsProvidersLocalApiStartFailed(String error) {
    return 'ローカル API サーバーを起動できませんでした: $error';
  }

  @override
  String settingsProvidersAgentFolderTitle(String agent) {
    return '$agent フォルダー';
  }

  @override
  String get settingsProvidersWorkingFolderLabel => '作業フォルダー';

  @override
  String settingsProvidersNoModelsReported(String agent) {
    return '$agent からまだモデルが報告されていません。';
  }

  @override
  String settingsProvidersConnectedCount(int count) {
    return '接続済み ($count)';
  }

  @override
  String settingsProvidersNotConnectedCount(int count) {
    return '未接続 ($count)';
  }

  @override
  String get settingsProvidersCodingAgents => 'コーディングエージェント';

  @override
  String get settingsProvidersLoadingAgents => 'コーディングエージェントを読み込み中';

  @override
  String get settingsProvidersOpenAiCompatible => 'OpenAI 互換';

  @override
  String get settingsProvidersDeleteTooltip => 'プロバイダーを削除';

  @override
  String get settingsProvidersConnectBridge => 'ブリッジを接続';

  @override
  String get settingsProvidersLocalApiSection => 'OpenAI 互換ローカル API';

  @override
  String get settingsProvidersOnDevice => '端末内';

  @override
  String get settingsProvidersNetworkHost => 'ネットワークホスト';

  @override
  String get settingsProvidersDisconnected => '未接続';

  @override
  String get settingsProvidersModelStore => 'モデルストア';

  @override
  String get settingsProvidersRetryConnection => '再接続';

  @override
  String get settingsProvidersNoOllamaModels => 'Ollama モデルが見つかりません。';

  @override
  String get settingsProvidersModelSettingsTooltip => 'モデル設定';

  @override
  String get settingsProvidersDeleteModelTooltip => 'モデルを削除';

  @override
  String get connectedApps => '接続中のアプリ';

  @override
  String connectedAppRemove(String app) {
    return '$app を解除';
  }

  @override
  String get settingsProvidersLocalApiServer => 'ローカル API サーバー';

  @override
  String get settingsProvidersPortLabel => 'ポート';

  @override
  String get settingsProvidersLocalhostOnly => 'ローカルホストのみ';

  @override
  String get settingsProvidersAllowedOrigins => '許可するブラウザーのオリジン';

  @override
  String get settingsProvidersServerApiKey => 'サーバー API キー';

  @override
  String get settingsProvidersApiKeyCopied => 'API キーをコピーしました';

  @override
  String get settingsProvidersModelAuto => '自動';

  @override
  String get settingsProvidersSyncModelsTooltip => 'バックエンドからモデルを同期';

  @override
  String get settingsProvidersFolderLabel => 'フォルダー';

  @override
  String get settingsProvidersReasoningEffort => '推論レベル';

  @override
  String get settingsProvidersBridgeOffline => 'ブリッジがオフライン';

  @override
  String get settingsProvidersNotInstalled => '未インストール';

  @override
  String get settingsProvidersSetup => '設定';

  @override
  String get settingsProvidersChatGptSignedIn => 'サインイン済み · ChatGPT プランを使用中';

  @override
  String settingsProvidersChatGptSignInFailed(String error) {
    return 'ChatGPT へのサインインに失敗しました: $error';
  }

  @override
  String get settingsProvidersChatGptSignedOut => 'ChatGPT からサインアウトしました';

  @override
  String get settingsProvidersSignedIn => 'サインイン済み';

  @override
  String settingsProvidersReasoningLevels(String levels) {
    return '推論: $levels';
  }

  @override
  String get settingsPromptsTemplatesTitle => 'プロンプトとテンプレート';

  @override
  String get settingsManageAiPersonas => 'AI ペルソナを管理';

  @override
  String get settingsManageAgentSkills => 'エージェントスキルを管理';

  @override
  String get settingsManageSystemPrompts => 'システムプロンプトを管理';

  @override
  String get settingsMessageTemplates => 'メッセージテンプレート';

  @override
  String get settingsPromptEnhancer => 'プロンプト改善';

  @override
  String get settingsEnhancerModel => '改善用モデル';

  @override
  String get settingsViewEnhancerPrompt => '改善用プロンプトを表示';

  @override
  String get settingsNoVerifiedModelsAvailable =>
      '確認済みのローカルモデル、Ollama、または設定済みリモートモデルがありません。';

  @override
  String get settingsNoneDisabled => 'なし（無効）';

  @override
  String get settingsEnhancerSystemPromptTitle => '改善用システムプロンプト';

  @override
  String get settingsEnhancerPromptIntro => 'このプロンプトは AI にプロンプトの改善方法を指示します:';

  @override
  String get settingsEnhancerPromptNote =>
      'このプロンプトは最適な結果になるよう調整されています。一定の品質を保つため編集は無効になっています。';

  @override
  String get settingsKnowledgeBase => '知識ベース';

  @override
  String get settingsWebSearchProviders => 'ウェブ検索プロバイダー';

  @override
  String get settingsChatsDataTitle => 'チャットとデータ';

  @override
  String get settingsAutoSaveChats => 'チャットを自動保存';

  @override
  String get settingsExportData => 'データをエクスポート';

  @override
  String get settingsImportData => 'データをインポート';

  @override
  String get settingsStarredMessages => 'スター付きメッセージ';

  @override
  String get settingsMediaGallery => 'メディアギャラリー';

  @override
  String get settingsTagManagement => 'タグ管理';

  @override
  String get settingsClearAllHistory => 'すべての履歴を消去';

  @override
  String get settingsClearAllHistoryTitle => 'すべての履歴を消去しますか？';

  @override
  String get settingsClearAllHistoryBody =>
      'ローカルのチャットがすべて完全に削除されます。この操作は取り消せません。';

  @override
  String get settingsClearPermanently => '完全に消去';

  @override
  String get settingsHistoryCleared => '履歴を消去しました';

  @override
  String get settingsTurnOffAutoUpdatesTitle => '自動更新をオフにしますか？';

  @override
  String get settingsTurnOffAutoUpdatesBody =>
      'Blorple は GitHub の新しいアップデートを自動検出しなくなります。手動で確認する必要があります。';

  @override
  String get settingsTurnOff => 'オフにする';

  @override
  String get settingsKeepOn => 'オンのままにする';

  @override
  String settingsUpdateCheckError(String error) {
    return '更新の確認中にエラーが発生しました: $error';
  }

  @override
  String settingsVersion(String version) {
    return 'バージョン $version';
  }

  @override
  String get settingsLatestVersion => '最新バージョンをご利用中です。';

  @override
  String get settingsSystemUpdatesTitle => 'システムと更新';

  @override
  String get settingsInferenceBenchmark => '推論ベンチマーク';

  @override
  String get settingsDiagnostics => '診断';

  @override
  String get settingsUserDisplayProfile => 'ユーザー表示プロフィール';

  @override
  String get settingsActivityHistoryLog => 'アクティビティ履歴ログ';

  @override
  String get settingsUsageStatistics => '使用統計';

  @override
  String get settingsDebugErrorLog => 'デバッグエラーログ';

  @override
  String get settingsUpdatesSection => '更新';

  @override
  String get settingsAutoCheckUpdates => '更新を自動確認';

  @override
  String get settingsCheckUpdatesNow => '今すぐ更新を確認';

  @override
  String get settingsViewReleasesGithub => 'GitHub でリリースを見る';

  @override
  String get settingsBenchmarkTitle => 'パフォーマンスベンチマーク';

  @override
  String get settingsBenchmarkShareTooltip => 'ベンチマーク結果を共有';

  @override
  String get settingsBenchmarkClearHistoryTooltip => '履歴を消去';

  @override
  String get settingsBenchmarkClearHistoryTitle => 'ベンチマーク履歴を消去しますか？';

  @override
  String get settingsBenchmarkClearHistoryBody => '過去のローカルパフォーマンス記録がすべて削除されます。';

  @override
  String get settingsBenchmarkTargetModel => '対象モデル';

  @override
  String get settingsBenchmarkNoModels =>
      'ダウンロード済みまたは接続済みのモデルがありません。ベンチマークを実行するには、カタログからモデルをダウンロードするか Ollama を起動してください。';

  @override
  String settingsBenchmarkRuntimeNote(String backend) {
    return 'ランタイム: $backend。ネットワーク動作は設定したエンドポイントと厳格オフライン方針に従います。';
  }

  @override
  String settingsBenchmarkLoadModelsError(String error) {
    return 'モデルの読み込みエラー: $error';
  }

  @override
  String get settingsBenchmarkScenario => 'ベンチマークシナリオ';

  @override
  String get settingsBenchmarkQuickTest => 'クイックテスト';

  @override
  String get settingsBenchmarkComplexReasoning => '高度な推論';

  @override
  String get settingsBenchmarkCustomPrompt => 'カスタムプロンプト';

  @override
  String get settingsBenchmarkCustomPromptHint => 'カスタムテストプロンプトを入力...';

  @override
  String get settingsBenchmarkStartTest => 'パフォーマンステストを開始';

  @override
  String get settingsBenchmarkCompare => 'CPU と GPU を比較';

  @override
  String get settingsBenchmarkProcessorTest => 'プロセッサ';

  @override
  String settingsBenchmarkProcessorDetail(
      String firstWord, String ready, String memory) {
    return '最初の語 $firstWord 秒 · 準備 $ready 秒 · $memory GB';
  }

  @override
  String settingsBenchmarkRanOn(String processor) {
    return '$processor で実行';
  }

  @override
  String get settingsBenchmarkWrongAnswer => '誤った回答';

  @override
  String get settingsBenchmarkDidNotRun => '実行できませんでした';

  @override
  String get settingsBenchmarkSelectModelFirst => '先にモデルを選択またはダウンロードしてください。';

  @override
  String get settingsBenchmarkConnecting => 'モデルに接続中...';

  @override
  String get settingsBenchmarkMeasuringTtft => 'テストプロンプトを実行中（TTFT を計測中）...';

  @override
  String get settingsBenchmarkGenerating => 'トークンを生成中...';

  @override
  String get settingsBenchmarkCompleted => '完了しました';

  @override
  String get settingsBenchmarkLiveSpeed => 'リアルタイム速度';

  @override
  String settingsBenchmarkApproxTokens(int count) {
    return '約 $count トークン';
  }

  @override
  String get settingsBenchmarkApproxLiveTokens => '推定トークン数';

  @override
  String get settingsBenchmarkElapsedTime => '経過時間';

  @override
  String get settingsBenchmarkLatestResults => '最新の結果';

  @override
  String get settingsBenchmarkGenerationSpeed => '生成速度';

  @override
  String get settingsBenchmarkTimeToFirstToken => '初回トークンまでの時間';

  @override
  String get settingsBenchmarkEstimatedOutput => '推定出力量';

  @override
  String get settingsBenchmarkMeasuredOutput => '実測出力量';

  @override
  String get settingsBenchmarkTotalDuration => '合計時間';

  @override
  String get settingsBenchmarkCopyReport => '互換性レポートをコピー';

  @override
  String get settingsBenchmarkCopyReportNote =>
      'ハードウェア情報と速度の数値をクリップボードにコピーします。プロンプトや出力は含まれず、アップロードもされません。必要に応じて GitHub レポートに貼り付けてください。';

  @override
  String get settingsBenchmarkHistory => 'ベンチマーク履歴';

  @override
  String get settingsBenchmarkNoPastRuns => '過去の実行履歴はありません';

  @override
  String settingsBenchmarkHistoryModel(String model, String promptType) {
    return 'モデル: $model ($promptType)';
  }

  @override
  String settingsBenchmarkHistoryDate(String date) {
    return '日時: $date';
  }

  @override
  String settingsBenchmarkHistoryBackend(String backend, String device) {
    return 'バックエンド: $backend · デバイス: $device';
  }

  @override
  String settingsBenchmarkHistoryThermal(
      String backend, String device, String thermal) {
    return 'バックエンド: $backend · デバイス: $device · 温度状態: $thermal';
  }

  @override
  String get settingsBenchmarkTokenCountEstimated => 'トークン数は推定値です。';

  @override
  String get settingsBenchmarkReportCopied =>
      'レポートをコピーしました。アップロードはされていません。共有する場合は GitHub の互換性レポートに貼り付けてください。';

  @override
  String settingsBenchmarkReportFailed(String error) {
    return 'レポートを作成できませんでした: $error';
  }

  @override
  String get settingsSystem => 'システム';

  @override
  String get settingsFormatCsv => 'CSV（Excel/スプレッドシート）';

  @override
  String settingsExportFailed(String error) {
    return 'エクスポートに失敗しました: $error';
  }

  @override
  String get settingsTopK => 'Top K';

  @override
  String get settingsTopPHint => '核サンプリングで多様性を調整します。';

  @override
  String get settingsActivityTitle => 'アクティビティ監査ログ';

  @override
  String get settingsActivityExportTitle => 'アクティビティログをエクスポート';

  @override
  String get settingsActivityFormatJson => 'JSON（生データ）';

  @override
  String get settingsActivityExportCsvSubject => 'アクティビティログ (CSV)';

  @override
  String get settingsActivityExportJsonSubject => 'アクティビティログ (JSON)';

  @override
  String get settingsActivityExportShareText => 'Blorple アクティビティログ';

  @override
  String get settingsActivityExportTooltip => 'ログをエクスポート';

  @override
  String get settingsActivityClearTooltip => 'ログを消去';

  @override
  String get settingsActivitySearchHint => 'ログを検索...';

  @override
  String get settingsActivityFilterPrompts => 'プロンプト';

  @override
  String get settingsActivityEmpty => 'アクティビティログはまだありません';

  @override
  String get settingsActivityNoMatches => '一致するログが見つかりません';

  @override
  String get settingsActivityCopied => 'ログの詳細をクリップボードにコピーしました';

  @override
  String get settingsActivityYesterday => '昨日';

  @override
  String get settingsActivityClearTitle => '監査ログを消去しますか？';

  @override
  String get settingsActivityClearBody =>
      'すべてのアクティビティ履歴が完全に削除されます。この操作は取り消せません。';

  @override
  String get settingsPromptLabTitle => 'プロンプトラボ';

  @override
  String settingsPromptLabTokensEstimated(int count) {
    return '推定出力 $count トークン';
  }

  @override
  String settingsPromptLabTokensMeasured(int count) {
    return '実測出力 $count トークン';
  }

  @override
  String get settingsPromptLabTokensUnavailable => '出力トークン数は取得できませんでした';

  @override
  String settingsPromptLabRateEstimated(String rate) {
    return '$rate トークン/秒（推定トークン数）';
  }

  @override
  String settingsPromptLabRate(String rate) {
    return '$rate トークン/秒';
  }

  @override
  String get settingsPromptLabSpeedUnavailable => 'トークン速度は取得できませんでした';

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
    return 'モデル: $model\nレイテンシ: $latencyMs ms\n指標: $tokens · $rate\n適用パラメーター: temperature $temperature, top_p $topP, top_k $topK, max_tokens $maxTokens';
  }

  @override
  String settingsPromptLabFailed(String error) {
    return '実験に失敗しました: $error';
  }

  @override
  String settingsPromptLabLoadError(String error) {
    return 'モデルを読み込めませんでした: $error';
  }

  @override
  String get settingsPromptLabNoModel => '実行可能なモデルがありません';

  @override
  String get settingsPromptLabModelHeader => 'モデル';

  @override
  String get settingsPromptLabSelectModel => 'モデルを選択';

  @override
  String get settingsPromptLabSystemPrompt => 'システムプロンプト';

  @override
  String get settingsPromptLabUserPrompt => 'ユーザープロンプトテンプレート';

  @override
  String settingsPromptLabTopicHelper(String placeholder) {
    return '$placeholder を使うと下の変数が挿入されます。';
  }

  @override
  String get settingsPromptLabVariableValue => '変数の値';

  @override
  String get settingsPromptLabTempHint => '値が大きいほど創造性と変化が増えます。';

  @override
  String get settingsPromptLabTopKHint => 'トークン候補を上位 K 件に制限します。';

  @override
  String get settingsPromptLabRunning => '実行中…';

  @override
  String get settingsPromptLabRun => '実験を実行';

  @override
  String get settingsPromptLabOutput => '実験の出力';

  @override
  String get settingsAppearanceTitle => '外観とテーマ';

  @override
  String get settingsAppearanceTheme => 'テーマ';

  @override
  String get settingsAppearanceUserBubbleColor => 'ユーザーの吹き出し色';

  @override
  String get settingsAppearanceTypographyLayout => '文字とレイアウト';

  @override
  String get settingsAppearanceFontSize => '文字サイズ';

  @override
  String get settingsAppearanceBubbleRadius => '吹き出しの角丸';

  @override
  String get settingsAppearancePadding => '余白';

  @override
  String get settingsAppearanceBehavior => '動作';

  @override
  String get settingsAppearanceHapticFeedback => '触覚フィードバック';

  @override
  String get settingsAppearanceShowAvatars => 'アバターを表示';

  @override
  String get settingsAppearanceAnimatedIcons => 'アニメーションアイコン';

  @override
  String get settingsAppearanceAsciiAnimations => 'ASCII アニメーション';

  @override
  String get settingsAppearancePreviewUser => '新しいデザインはどう見えますか？';

  @override
  String get settingsAppearancePreviewAi => '即時プレビュー付きのすっきりした Liquid Glass です。';

  @override
  String settingsAppearancePresetSemantic(String name) {
    return '$name プリセット';
  }

  @override
  String get settingsAppearanceLight => 'ライト';

  @override
  String get settingsAppearanceDark => 'ダーク';

  @override
  String settingsAppearanceThemeSemantic(String theme) {
    return '$theme テーマ';
  }

  @override
  String get settingsPresetOceanMist => 'オーシャンミスト';

  @override
  String get settingsPresetSageStone => 'セージ＆ストーン';

  @override
  String get settingsPresetSandstone => 'サンドストーン';

  @override
  String get settingsPresetArcticBlue => 'アークティックブルー';

  @override
  String get settingsPresetButtercream => 'バタークリーム';

  @override
  String get settingsPresetEucalyptus => 'ユーカリ';

  @override
  String get settingsPresetTerracotta => 'テラコッタ';

  @override
  String get settingsPresetWarmLinen => 'ウォームリネン';

  @override
  String get settingsPresetSeafoam => 'シーフォーム';

  @override
  String get settingsPresetSoftGraphite => 'ソフトグラファイト';

  @override
  String get settingsBadgeLan => 'LAN';

  @override
  String get settingsBadgeApp => 'アプリ';

  @override
  String get settingsBadgeInternet => 'インターネット';

  @override
  String get settingsConnectorsToolsTab => 'ツール';

  @override
  String get settingsConnectorsAppPermissionsTab => 'アプリの権限';

  @override
  String get settingsToolsContextDevice => 'コンテキストと端末';

  @override
  String get settingsToolsProductivityKnowledge => '生産性と知識';

  @override
  String get settingsToolsLocalFolderVault => 'ローカルフォルダー / 知識ベース';

  @override
  String get settingsToolsAgentsAutomation => 'エージェントと自動化';

  @override
  String get settingsToolsLinksLocalNetwork => 'リンクとローカルネットワーク';

  @override
  String get settingsToolsLocalApiLan => 'ローカル API / LAN エンドポイント';

  @override
  String get settingsToolsLoopbackBlocked => 'ループバックのみ · 厳格オフラインでブロック中';

  @override
  String get settingsToolsAlwaysOnTelemetry => '日付・時刻・端末情報の常時提供';

  @override
  String settingsToolsTelemetryPreview(
      String date, String time, String battery, String thermal) {
    return '$date · $time · バッテリー $battery% · $thermal';
  }

  @override
  String settingsToolsScopedPersonas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件のペルソナ',
    );
    return '$_temp0';
  }

  @override
  String get settingsAppPermsBanner =>
      'Blorple は端末の既定アプリを検出します。各アプリをタップして読み書き機能の設定、OS 権限の許可、または Android の制限付き設定の解除を行えます。';

  @override
  String get settingsAppPermsDefaultApp => '既定のアプリ';

  @override
  String settingsAppPermsNotFound(String appType) {
    return '$appType 用のアプリが見つかりません';
  }

  @override
  String get settingsPromptCreated => 'プロンプトを作成しました';

  @override
  String get settingsPromptUpdated => 'プロンプトを更新しました';

  @override
  String get settingsPromptDeleteTitle => 'プロンプトを削除しますか？';

  @override
  String settingsPromptDeleteBody(String title) {
    return '「$title」を削除してもよろしいですか？';
  }

  @override
  String get settingsPromptNewTitle => '新しいシステムプロンプト';

  @override
  String get settingsPromptEditTitle => 'プロンプトを編集';

  @override
  String get settingsPromptDeleteTooltip => 'プロンプトを削除';

  @override
  String get settingsPromptDetailsHeader => 'プロンプトの詳細';

  @override
  String get settingsPromptTitleHint => '例: Python の専門家、創作ライター';

  @override
  String get settingsPromptTitleRequired => 'タイトルを入力してください';

  @override
  String get settingsPromptInstructionsHeader => '指示内容';

  @override
  String get settingsPromptInstructionsSubtitle => 'AI モデルのペルソナとルールを定義します。';

  @override
  String get settingsPromptContentHint => 'あなたは親切なアシスタントです...';

  @override
  String get settingsPromptContentRequired => 'プロンプトの内容を入力してください';

  @override
  String get settingsPrivacyTitle => 'プライバシーとネットワーク';

  @override
  String get settingsPrivacyStrictOfflineActive => '厳格オフラインモードが有効';

  @override
  String get settingsPrivacyLocalFirstActive => 'ローカル優先推論が有効';

  @override
  String get settingsPrivacyStrictOffline => '厳格オフラインモード';

  @override
  String get settingsPrivacyExternalSection => '外部接続とサービス';

  @override
  String get settingsPrivacyAutoGithubUpdate => 'GitHub の自動更新確認';

  @override
  String get settingsPrivacyTurnOffUpdatesBody =>
      'Blorple は GitHub の新しいリリースを自動検出しなくなります。手動で確認する必要があります。';

  @override
  String get settingsPrivacyHfDiscovery => 'Hugging Face モデル検索';

  @override
  String get settingsPrivacyWebSearch => 'ウェブ検索';

  @override
  String get settingsPrivacyGithubSkills => 'GitHub スキルのインストール';

  @override
  String get settingsPrivacyBundledFonts => '同梱ローカルフォント';

  @override
  String get settingsPrivacyOfflineOnly => 'オフラインのみ';

  @override
  String get settingsNetworkAuditTitle => 'ネットワーク監査ログ';

  @override
  String get settingsShare => '共有';

  @override
  String get settingsCopiedToClipboard => 'クリップボードにコピーしました';

  @override
  String get settingsDiagnosticsCopied => '診断情報をコピーしました';

  @override
  String get settingsDiagnosticsShareSubject => 'Blorple 診断情報';

  @override
  String get settingsDiagnosticsClearTitle => '診断情報を消去しますか？';

  @override
  String get settingsDiagnosticsClearBody => 'この端末に保存されたすべてのターン診断情報を削除します。';

  @override
  String get settingsDiagnosticsCleared => '診断情報を消去しました';

  @override
  String get settingsDiagnosticsEmpty => '診断情報はまだありません';

  @override
  String settingsDiagnosticsTokensInOut(String input, String output) {
    return '入力 $input / 出力 $output';
  }

  @override
  String settingsDiagnosticsMsgCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'メッセージ $count件',
    );
    return '$_temp0';
  }

  @override
  String get settingsDiagnosticsDropped => '除外';

  @override
  String get settingsDiagnosticsCompacted => '圧縮';

  @override
  String settingsDiagnosticsDroppedCount(int count) {
    return '除外 $count';
  }

  @override
  String settingsDiagnosticsCompactedCount(int count) {
    return '圧縮 $count';
  }

  @override
  String settingsDiagnosticsTemplate(String template) {
    return 'テンプレート $template';
  }

  @override
  String settingsDiagnosticsThermal(String thermal) {
    return '温度 $thermal';
  }

  @override
  String get settingsNotesDeleteTitle => 'メモを削除しますか？';

  @override
  String settingsNotesDeleteBody(String title) {
    return '「$title」はこの端末から削除されます。';
  }

  @override
  String get settingsNotesEmpty => 'メモはまだありません';

  @override
  String get settingsNotesActionsTooltip => 'メモの操作';

  @override
  String get settingsNotesCopied => 'メモをコピーしました。';

  @override
  String get settingsNotesCopyText => 'テキストをコピー';

  @override
  String get settingsNotesRequiredError => 'メモにはタイトルと本文の両方が必要です。';

  @override
  String get settingsNotesEditTitle => 'メモを編集';

  @override
  String get settingsPromptsLibraryTitle => 'システムプロンプト一覧';

  @override
  String get settingsPromptsAddTooltip => '新しいプロンプトを追加';

  @override
  String get settingsPromptsEmptyTitle => '保存されたプロンプトはまだありません';

  @override
  String get settingsPromptsEmptyBody => 'カスタムのシステムプロンプトを作成して、\nチャットで再利用できます。';

  @override
  String get settingsPromptsCreateButton => 'プロンプトを作成';

  @override
  String get settingsStrictOfflineShort => '厳格オフライン';

  @override
  String get settingsRefresh => '更新';

  @override
  String get settingsDocsTitle => 'ドキュメント';

  @override
  String get settingsDocsTermuxMarkdown =>
      '# Termux セットアップガイド\n\n## Termux とは\nTermux は root 権限なしで Android 端末にターミナルと Linux パッケージ環境を提供するアプリです。個別にメンテナンスされている高度なアプリであり、Blorple がインストール・更新・制御することはありません。\n\n## 公式ソースからインストール\n\n- [Termux F-Droid ページ](https://f-droid.org/packages/com.termux/) または [公式 GitHub リリース](https://github.com/termux/termux-app/releases) を利用してください。\n- このガイドに記載された APK ファイル名ではなく、最新のリリースノートに従ってください。\n- Termux とすべての Termux プラグインは同じ配布元からインストールしてください。配布元ごとに署名キーが異なるため混在させると動作しません。\n- 現在のパッケージサポートには Android 7 以降が必要です。\n\n## 初期設定\n\nインストール後、パッケージ一覧を更新します:\n\n```bash\npkg update\npkg upgrade\n```\n\n共有ストレージへのアクセスが必要な場合のみ実行してください:\n\n```bash\ntermux-setup-storage\n```\n\nこれにより Termux に共有ストレージへのアクセス権が付与されます。Blorple をサーバーに接続するだけなら不要です。\n\n## よく使うコマンド\n\n- パッケージをインストール: `pkg install <package-name>`\n- パッケージを検索: `pkg search <query>`\n- インストール済みパッケージを更新: `pkg upgrade`\n- ストレージ容量を確認: `df -h`\n- リポジトリ接続に失敗した場合のミラー変更: `termux-change-repo`\n\n## 重要な前提\n\nOllama の公式ドキュメントが対応プラットフォームとして挙げているのは macOS、Windows、Linux です。Android や Termux は公式サポート対象外です。したがって Termux ビルドはコミュニティ製または実験的な構成となり、コマンドや互換性は変わる可能性があります。Blorple は動作中の HTTP エンドポイントに接続できますが、Termux 版 Ollama ビルドの動作を保証するものではありません。\n\n## 詳細情報\n\n- [Termux 公式アプリリポジトリ](https://github.com/termux/termux-app)\n- [Termux パッケージリポジトリ](https://github.com/termux/termux-packages)\n';

  @override
  String get settingsDocsOllamaMarkdown =>
      '# Ollama に接続する\n\n## 対応ホストプラットフォーム\n\nOllama の公式クイックスタートは macOS、Windows、Linux に対応しています。[Ollama 公式ドキュメント](https://docs.ollama.com/quickstart)から信頼できるコンピューターにインストールして起動し、ホストでモデル一覧が表示されることを確認してください:\n\n```bash\nollama list\n```\n\nBlorple は選択したエンドポイントから実際に返されるモデルを検出します。モデルの提供状況、必要メモリ、形式、機能は変化するため、固定の推奨カタログは組み込んでいません。\n\n## Blorple を接続する\n\n1. **設定 > プロバイダー > Ollama** を開きます。\n2. ベース URL（通常は `http://HOST_IP:11434`）を入力します。\n3. チャットを始める前に接続テストを行ってください。\n4. モデル一覧を更新し、エンドポイントから返されたモデルを選びます。\n\n`localhost` と `127.0.0.1` は Android 端末自身を指します。別のコンピューターで Ollama を動かしている場合は、そのコンピューターのプライベート LAN アドレスを指定してください。\n\n## LAN 公開時の注意\n\nOllama は既定で `127.0.0.1:11434` にバインドされます。ネットワーク公開には公式 FAQ に記載の `OLLAMA_HOST` を使用します。OS のファイアウォールでアクセスを制限し、信頼できるネットワークでのみ使用してください。暗号化されていない HTTP エンドポイントはインターネット公開向けの認証境界ではありません。\n\nBlorple は設定したエンドポイントへプロンプト、会話の文脈、要求された埋め込み用テキストを送信します。これらの通信はアプリ内のネットワーク監査ログに記録されます。**厳格オフラインモードは、プライベート LAN ホストを含むループバック以外の Ollama エンドポイントをブロックします。**\n\n## モデルとリソースの目安\n\n- インストール済みモデルは `ollama list` で確認し、追加・削除は最新の Ollama ドキュメントに従ってください。\n- モデルサイズだけで快適さは判断できません。コンテキスト長、量子化、空き RAM、バックエンド対応、発熱制限も影響します。\n- まずはホストに収まる小さめの量子化モデルから試し、ご自身の環境で品質と応答速度を確認してください。\n- Ollama にはクラウド機能が提供される場合があります。完全ローカル運用が必要な場合は、最新のプライバシーおよびローカル専用設定を確認してください。\n\n## トラブルシューティング\n\n- ホストで Ollama が起動しているか確認してください。\n- スマートフォンとホストが同じネットワーク上で通信できるか確認してください。\n- ホストのファイアウォールとバインドアドレスを確認してください。\n- 別の端末で動くサーバーに `localhost` を指定しないでください。\n- 厳格オフラインモードとネットワーク監査ログを確認し、接続先を理解せずに無効化しないでください。\n\n## 詳細情報\n\n- [Ollama クイックスタート](https://docs.ollama.com/quickstart)\n- [Ollama API リファレンス](https://docs.ollama.com/api/introduction)\n- [Ollama ネットワーク FAQ](https://docs.ollama.com/faq)\n';

  @override
  String settingsStatsLoadError(String error) {
    return '統計の読み込みエラー: $error';
  }

  @override
  String get settingsStatsTotalChats => '合計チャット数';

  @override
  String get settingsStatsMessages => 'メッセージ数';

  @override
  String get settingsStatsThisWeek => '今週';

  @override
  String get settingsStatsNever => 'なし';

  @override
  String get settingsStatsLastActivity => '最近のアクティビティ';

  @override
  String get settingsStatsLastActiveSession => '最終アクティブセッション';

  @override
  String get settingsStatsModelPreference => 'モデルの使用傾向';

  @override
  String get settingsStatsNoModelUsage => 'モデルの使用データはまだありません。';

  @override
  String get settingsNetworkAuditEmpty => 'このセッションで記録された外部接続はありません。';

  @override
  String get settingsNetworkAuditPurposePaired => 'ペアリング済みコンピューター';

  @override
  String get settingsNetworkAuditPurposeDiscovery => 'コンピューターを検索中';

  @override
  String get settingsStateOn => 'オン';

  @override
  String get settingsStateOff => 'オフ';

  @override
  String get settingsStateActive => '有効';

  @override
  String get settingsLoadingEllipsis => '読み込み中…';

  @override
  String get settingsChange => '変更';

  @override
  String get settingsOptionalLower => '任意';

  @override
  String get settingsMcpServerUrlLabel => 'サーバー URL';

  @override
  String settingsWebSearchPaused(String reason) {
    return '一時停止 · $reason';
  }

  @override
  String get settingsWebSearchCoolingDown => '待機中';

  @override
  String get settingsWebSearchKeySaved => 'キー保存済み';

  @override
  String get settingsWebSearchAddYourKey => 'キーを追加';

  @override
  String get settingsWebSearchServerSet => 'サーバー設定済み';

  @override
  String get settingsWebSearchAddYourServer => 'サーバーを追加';

  @override
  String get settingsWebSearchReadyKeySaved => '利用可能 · キー保存済み';

  @override
  String get settingsWebSearchReadyNoKey => '利用可能 · キー不要';

  @override
  String get settingsWebSearchSectionTitle => 'ウェブ検索とリサーチ';

  @override
  String get settingsWebSearchActiveSearch => '使用中の検索';

  @override
  String settingsWebSearchAutoFirst(String provider) {
    return '自動 · $provider を優先';
  }

  @override
  String get settingsWebSearchNothingSetUp => 'まだ設定されていません';

  @override
  String get settingsWebSearchBehaviour => '検索の動作';

  @override
  String get settingsWebSearchGroupFree => '無料・セルフホスト';

  @override
  String get settingsWebSearchGroupAi => 'AI 検索 · 自分のキー';

  @override
  String get settingsWebSearchGroupGoogle => 'Google 検索結果・グラウンディング · 自分のキー';

  @override
  String get settingsWebSearchNativeGrounding => 'モデル内蔵のウェブ検索';

  @override
  String get settingsWebSearchGroupEnterprise => 'エンタープライズ · 自分のキー';

  @override
  String get settingsWebSearchGroupReaders => 'ページリーダー';

  @override
  String get settingsWebSearchGroupMcp => 'MCP サーバー';

  @override
  String get settingsWebSearchAddMcpServer => 'MCP 検索サーバーを追加';

  @override
  String settingsWebSearchReadError(String error) {
    return 'ウェブ検索の設定を読み込めませんでした: $error';
  }

  @override
  String settingsWebSearchProviderSaved(String name) {
    return '$name を保存しました';
  }

  @override
  String settingsWebSearchTestReaderOk(int count) {
    return 'テストページを読み込みました: $count 文字。';
  }

  @override
  String get settingsWebSearchTestNoResults => '接続できましたが、結果が返りませんでした。';

  @override
  String settingsWebSearchTestResults(int count, int ms, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件の結果（$ms ms） · $title',
    );
    return '$_temp0';
  }

  @override
  String get settingsWebSearchPageReader => 'ページリーダー';

  @override
  String get settingsWebSearchUseForPages => 'ページ読み込みに使用';

  @override
  String get settingsWebSearchUseForSearch => 'ウェブ検索に使用';

  @override
  String get settingsWebSearchServerAddress => 'サーバーアドレス';

  @override
  String get settingsWebSearchSearxngHelp =>
      '空欄の場合は http://localhost:8080 を使用します。サーバー設定で JSON 出力を有効にしてください。';

  @override
  String get settingsWebSearchCrawl4aiHelp =>
      'Crawl4AI Docker サーバー（既定ポート 11235）。';

  @override
  String settingsWebSearchKeySavedHint(String suffix) {
    return '保存済み ••••$suffix · 入力して変更';
  }

  @override
  String get settingsWebSearchShowKey => 'キーを表示';

  @override
  String get settingsWebSearchHideKey => 'キーを隠す';

  @override
  String settingsWebSearchKeyStorageNote(String host) {
    return 'この端末の安全なストレージに保存され、$host のみに送信されます。';
  }

  @override
  String get settingsWebSearchSerpZoneLabel => 'SERP ゾーン名';

  @override
  String get settingsWebSearchProjectIdLabel => 'プロジェクト ID（任意）';

  @override
  String get settingsWebSearchTesting => 'テスト中…';

  @override
  String get settingsWebSearchTest => 'テスト';

  @override
  String get settingsWebSearchUseAsActive => 'この検索を使用';

  @override
  String get settingsWebSearchAddKeyToUse => 'この検索を使うにはキーを追加してください';

  @override
  String get settingsWebSearchGetKey => 'キーを取得';

  @override
  String get settingsWebSearchDocs => 'ドキュメント';

  @override
  String get settingsWebSearchRemoveKey => 'キーを削除';

  @override
  String get settingsWebSearchOrderFreeOnly => '無料のみ';

  @override
  String get settingsWebSearchOrderKeysFirst => 'キー優先';

  @override
  String get settingsWebSearchOrderAutoDesc =>
      '使用中の検索を最初に試し、次にキー設定済み、自分のサーバー、無料のフォールバックの順で使用します。';

  @override
  String get settingsWebSearchOrderFreeDesc =>
      '自分のサーバーとキー不要のサービスのみ使用します。キーは使用しません。';

  @override
  String get settingsWebSearchOrderKeysDesc =>
      '無料サービスより前に、キー設定済みのすべてのプロバイダーを使用します。';

  @override
  String get settingsWebSearchReadPages => '結果ページを読み込む';

  @override
  String get settingsWebSearchOnePage => '1 ページ';

  @override
  String get settingsWebSearchFreeFallbacks => '無料フォールバック';

  @override
  String get settingsWebSearchBudgetPerTurn => '1 ターンあたりの検索回数上限';

  @override
  String get settingsWebSearchOneCall => '1 回';

  @override
  String get settingsWebSearchAllowlistLabel => 'ページリーダー許可ドメイン（任意）';

  @override
  String get settingsWebSearchAllowlistHint =>
      'wikipedia.org, docs.flutter.dev（空欄 = すべて許可）';

  @override
  String get settingsWebSearchRegionLabel => '地域（任意）';

  @override
  String get settingsWebSearchTryIt => '試してみる';

  @override
  String get settingsWebSearchTestQueryLabel => 'テスト検索';

  @override
  String get settingsWebSearchSearching => '検索中…';

  @override
  String get settingsWebSearchRunTest => 'テスト検索を実行';

  @override
  String get settingsWebSearchNoResults => '結果がありません。';

  @override
  String settingsWebSearchTestAnswered(int count, String provider) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$provider から $count件の結果を取得しました。',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpFound(int count, String tool) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '接続済み · $count個のツール · 「$tool」が見つかりました。',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpMissing(String tool, String tools) {
    return '接続できましたが、「$tool」は提供されていません。ツール: $tools';
  }

  @override
  String get settingsWebSearchAddMcpTitle => 'MCP サーバーを追加';

  @override
  String get settingsWebSearchMcpServer => 'MCP サーバー';

  @override
  String get settingsWebSearchToolNameLabel => '検索ツール名';

  @override
  String get settingsWebSearchAccessTokenLabel => 'アクセストークン（任意）';

  @override
  String settingsWebSearchSentAsHint(String header) {
    return '$header として送信';
  }

  @override
  String get settingsWebSearchQueryArgLabel => 'クエリ引数';

  @override
  String get settingsWebSearchCountArgLabel => '件数引数';

  @override
  String get settingsWebSearchTokenHeaderLabel => 'トークンヘッダー名';

  @override
  String get settingsWebSearchChecking => '確認中…';

  @override
  String get settingsWebSearchCheck => '確認';

  @override
  String get settingsWebSearchRemoveServer => 'サーバーを削除';

  @override
  String settingsWebSearchPickerYourKey(String tier) {
    return '自分のキー · $tier';
  }

  @override
  String get settingsWebSearchPickerFree => '無料 · キー不要';

  @override
  String get settingsWebSearchTitle => 'ウェブ検索';

  @override
  String get settingsWebSearchOffTitle => 'ウェブ検索はオフです';

  @override
  String get settingsWebSearchOpenPrivacy => 'プライバシーとネットワークを開く';

  @override
  String get settingsWebSearchNoneSetUpTitle => 'ウェブ検索がまだ設定されていません';

  @override
  String get settingsWebSearchNoneSetUpEmpty =>
      'モデルが検索できるよう、下のプロバイダーを設定してください。';

  @override
  String get settingsWebSearchNoneSetUpPick =>
      '下から選択してください。無料オプションはすぐ使えます。より良い結果にはキーを追加してください。';

  @override
  String get settingsWebSearchSetUpAnother => '別のプロバイダーを設定';

  @override
  String get settingsWebSearchAddKeyShort => 'キーを追加';

  @override
  String get settingsWebSearchAddServerShort => 'サーバーを追加';

  @override
  String get settingsWebSearchUseWebSearch => 'ウェブ検索を使う';

  @override
  String get settingsWebSearchAllConnectors => 'すべてのコネクター';

  @override
  String get settingsToolPolicyAutoRun => '自動実行';

  @override
  String get settingsAppConnCapabilities => '機能';

  @override
  String get settingsAppConnDefaultPolicy => '既定の実行ポリシー';

  @override
  String get settingsAppConnConfirmCard => '確認カード';

  @override
  String get settingsAppConnRequesting => '要求中...';

  @override
  String get settingsAppConnGrantPermission => '権限を許可';

  @override
  String get settingsAppConnAndroidAppInfo => 'Android アプリ情報';

  @override
  String get settingsAppConnRestrictedTitle => 'Android の制限付き設定（サイドロード APK）';

  @override
  String get settingsAppConnRestrictedSteps =>
      '1. 下の「アプリ情報を開く」をタップ\n2. ⋮ メニューをタップ（HyperOS/MIUI では最下部までスクロール）\n3. 「制限付き設定を許可」をタップしてからここに戻る';

  @override
  String get settingsAppConnOpenAppInfo => 'アプリ情報を開く';

  @override
  String get settingsCapCalendarReadTitle => '予定を読み取る';

  @override
  String get settingsCapCalendarReadSub => '今後のカレンダー予定をオフラインで参照します';

  @override
  String get settingsCapCalendarWriteTitle => '予定を作成・編集';

  @override
  String get settingsCapCalendarWriteSub => '確認後に予定を登録します';

  @override
  String get settingsCapSmsDraftTitle => 'SMS アプリで下書き（権限不要）';

  @override
  String get settingsCapSmsDraftSub => '下書き入力済みでメッセージアプリを開きます';

  @override
  String get settingsCapSmsReadTitle => 'SMS を直接読み取る（任意）';

  @override
  String get settingsCapSmsReadSub => '受信トレイの最新 5 件を読み取ります（READ_SMS が必要）';

  @override
  String get settingsCapSmsSendTitle => 'SMS を直接送信（任意）';

  @override
  String get settingsCapSmsSendSub => '確認後に送信します（SEND_SMS が必要）';

  @override
  String get settingsCapClockAlarmTitle => 'アラームを設定';

  @override
  String get settingsCapClockAlarmSub => 'アラーム内容を入力した状態で時計アプリを開きます';

  @override
  String get settingsCapClockTimerTitle => 'タイマーを設定';

  @override
  String get settingsCapClockTimerSub => 'カウントダウンタイマーの準備をして時計アプリを開きます';

  @override
  String get settingsCapContactsReadTitle => '連絡先を検索';

  @override
  String get settingsCapContactsReadSub => '一致する連絡先を最大 5 件まで読み取り専用で検索します';

  @override
  String get settingsCapEmailDraftTitle => 'メールの下書きを作成';

  @override
  String get settingsCapEmailDraftSub => 'メールアプリを開きます。自動で送信することはありません';

  @override
  String get settingsCapMapsSearchTitle => 'マップを検索';

  @override
  String get settingsCapMapsSearchSub => '場所や住所でマップアプリを開きます';

  @override
  String get settingsCapPhoneDialTitle => '電話アプリを開く';

  @override
  String get settingsCapPhoneDialSub => '発信せずに番号だけを入力します';

  @override
  String get settingsCapRemindersTitle => 'ローカルリマインダーを予約';

  @override
  String get settingsCapRemindersSub => 'オフラインのリマインダー通知を作成します';

  @override
  String get settingsMcpNameOptional => '名前（任意）';

  @override
  String get settingsMcpBearerTokenOptional => 'Bearer トークン（任意）';

  @override
  String get settingsMcpBearerTokenHint => 'Bearer トークン';

  @override
  String get settingsMcpToolServersTitle => 'MCP ツールサーバー';

  @override
  String get settingsMcpDiscoveredZero => '接続できましたが、このサーバーはツールを 0 件しか公開していません。';

  @override
  String settingsMcpDiscoveredTools(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '利用可能なツールを $count件検出しました。',
    );
    return '$_temp0';
  }

  @override
  String get settingsMcpConnectTitle => 'MCP サーバーを接続';

  @override
  String get settingsMcpEditTitle => 'MCP サーバーを編集';

  @override
  String get settingsMcpSaveServer => 'サーバーを保存';

  @override
  String get settingsMcpServerNameLabel => 'サーバー名';

  @override
  String get settingsMcpServerUrlLanLabel => 'サーバー URL（HTTPS または LAN）';

  @override
  String get settingsMcpAuthTokenOptional => '認証トークン（任意・安全に保存）';

  @override
  String get settingsMcpAuthTokenHint => 'Bearer トークンまたは API キー';

  @override
  String get settingsMcpTransportHeader => 'トランスポート';

  @override
  String get settingsMcpAuthHeaderLabel => '認証ヘッダー';

  @override
  String get settingsMcpDiscoveringTools => 'ツールを検出中…';

  @override
  String get settingsMcpTestDiscoverTools => 'テストしてツールを検出';

  @override
  String settingsMcpDiscoveredToolsHeader(int count) {
    return '検出されたツール ($count)';
  }

  @override
  String get settingsMcpTokenSecurityNote =>
      'トークンは端末の安全なストレージに暗号化して保存され、上記の URL 以外には送信されません。';

  @override
  String get settingsExportPasswordError => 'パスワードは一致し、8 文字以上である必要があります。';

  @override
  String get settingsExportShareText => 'Blorple エクスポート';

  @override
  String get settingsExportSelectedTitle => '選択項目をエクスポート';

  @override
  String settingsExportingChatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件のチャットをエクスポート中',
    );
    return '$_temp0';
  }

  @override
  String get settingsExportFormatLabel => '形式';

  @override
  String get settingsExportContentHeader => '内容';

  @override
  String get settingsExportChats => 'チャットをエクスポート';

  @override
  String get settingsExportPrompts => 'プロンプトをエクスポート';

  @override
  String get settingsExportSettings => '設定をエクスポート';

  @override
  String get settingsExportSelectOneError => 'エクスポートする項目を 1 つ以上選択してください。';

  @override
  String get settingsExportBackupPassword => 'バックアップパスワード';

  @override
  String get settingsExportPasswordHelper => '8 文字以上。このパスワードは復元できません。';

  @override
  String get settingsExportConfirmPassword => 'パスワードを確認';

  @override
  String get settingsExportCsvInfo =>
      '表計算ソフト向けに全チャットの概要（ID・タイトル・モデル・日時）をエクスポートします。';

  @override
  String get settingsExportReadableInfo => '閲覧や共有に適した形式で会話ログ全体をエクスポートします。';

  @override
  String get settingsExportButton => 'エクスポート';

  @override
  String get settingsFormatEncryptedBackup => '暗号化バックアップ (.pllm)';

  @override
  String get settingsFormatMarkdown => 'Markdown（閲覧用）';

  @override
  String get settingsFormatPdf => 'PDF（ドキュメント）';

  @override
  String get settingsImportPasswordFirst =>
      '.pllm ファイルを選択する前にバックアップパスワードを入力してください。';

  @override
  String get settingsImportInvalidFormat => 'バックアップ形式が無効です';

  @override
  String settingsImportReadError(String error) {
    return 'ファイルの読み込みエラー: $error';
  }

  @override
  String settingsImportSuccessSummary(int chats, int prompts, int settings,
      int personas, int skills, int memories) {
    return 'チャット $chats件、プロンプト $prompts件、設定 $settings件、ペルソナ $personas件、スキル $skills件、メモリ $memories件をインポートしました。';
  }

  @override
  String settingsImportFailed(String error) {
    return 'インポートに失敗しました: $error';
  }

  @override
  String get settingsImportDescription =>
      '暗号化された .pllm バックアップを復元するか、従来の平文 JSON エクスポートをインポートします。';

  @override
  String get settingsImportOverwriteNote =>
      'このスマートフォンの新しいチャットとノートは残ります。バックアップ後に削除したチャットは元に戻ります。設定、ペルソナ、プロンプトはバックアップの内容になります。';

  @override
  String get settingsImportPasswordLabel => '.pllm ファイルのバックアップパスワード';

  @override
  String get settingsImportFileFound => 'バックアップファイルが見つかりました:';

  @override
  String get settingsImportSystemPrompts => 'システムプロンプト';

  @override
  String get settingsImportReadyQuestion => 'インポートしてもよろしいですか？';

  @override
  String get settingsImportSelectFile => 'ファイルを選択';

  @override
  String get settingsImportButton => 'インポート';

  @override
  String settingsModelSaved(String model) {
    return '$model の設定を保存しました';
  }

  @override
  String get settingsModelSelectPromptTitle => 'システムプロンプトを選択';

  @override
  String get settingsModelNoPresets => 'プリセットがありません。設定 > プロンプト から作成してください。';

  @override
  String settingsModelDialogTitle(String model) {
    return '設定: $model';
  }

  @override
  String get settingsModelLoadPreset => 'プリセットを読み込む';

  @override
  String get settingsModelPromptHint => 'システムプロンプトを入力...';

  @override
  String get settingsModelAdvancedParams => '詳細パラメーター';

  @override
  String get settingsModelChatGptManagedNote =>
      'ChatGPT プランを使用中です。サンプリング設定（温度、Top P、Top K）は ChatGPT プランのモデル向けに OpenAI Responses API が自動管理します。';

  @override
  String get settingsModelTempHint => '値が大きいほど出力がよりランダムで創造的になります。';

  @override
  String get settingsModelTopKHint => '次のトークン候補を上位 K 件に制限します。';

  @override
  String get settingsToolExecutionPolicy => '実行ポリシー';

  @override
  String get settingsToolPolicyAskFirst => '毎回確認';

  @override
  String get settingsToolPolicyDisabled => '無効';

  @override
  String get settingsToolPersonaAccess => 'ペルソナのアクセス権';

  @override
  String get settingsToolPersonaScopeHint =>
      '小型ローカルモデルの精度を保つため、ペルソナごとに 3〜5 個のツールに絞ってください。';

  @override
  String get settingsToolAllPersonasNote =>
      'すべてのペルソナで利用可能です。オフにすると特定のペルソナに制限できます。';

  @override
  String get settingsToolNoCustomPersonas => 'カスタムペルソナはまだ設定されていません。';

  @override
  String get settingsToolBadgeAppHandoff => 'アプリ連携';

  @override
  String get settingsTinyRouterSheetTitle => '高速ツールルーター (270M)';

  @override
  String get settingsTinyRouterUseActive => '現在のチャットモデルを使用';

  @override
  String get settingsTinyRouterNoModels => '小型モデルがインストールされていません。';

  @override
  String get settingsTinyRouterRecommended => '推奨';

  @override
  String get settingsTinyRouterSectionTitle => '高速ツールルーター';

  @override
  String get settingsStatsWeeklyActivity => '週間アクティビティ';

  @override
  String replyNothingSaved(String service) {
    return '$service には何も保存されていません。';
  }

  @override
  String get replyNothingSavedFolder => 'フォルダーには何も保存されていません。';

  @override
  String get settingsManageProfile => 'プロフィールを管理';

  @override
  String get settingsDefaultUserName => 'Blorple ユーザー';

  @override
  String get settingsCustomizeExperience => '表示をカスタマイズ';

  @override
  String get settingsThinkingToolsDisplay => '思考とツールの表示';

  @override
  String get settingsNotesTitle => 'ノート';

  @override
  String get settingsAudioSpeech => '音声とスピーチ';

  @override
  String get settingsAllRecordings => 'すべての録音';

  @override
  String get settingsSoonBadge => '近日公開';

  @override
  String get settingsChatsLocalData => 'チャットとローカルデータ';

  @override
  String get settingsSystemTitle => 'システム、ベンチマーク、更新';

  @override
  String get settingsSystemPlayTitle => 'システムとベンチマーク';

  @override
  String get settingsBuyCoffee => 'コーヒーをおごる';

  @override
  String get settingsSponsor => 'スポンサーになる';

  @override
  String get settingsFaqGuide => 'よくある質問と設定ガイド';

  @override
  String get settingsReplayOnboarding => 'はじめてガイドをもう一度見る';

  @override
  String get settingsPrivacyPolicy => 'プライバシーポリシー';

  @override
  String get settingsTerms => '利用規約';

  @override
  String get settingsAbout => 'Blorple について';

  @override
  String get settingsLicenses => 'オープンソースライセンス';

  @override
  String get chatMenuContext => 'コンテキスト';

  @override
  String get settingsBadgeOffline => 'オフライン';

  @override
  String get modelRetiredTitle => 'このモデルは動作しなくなりました';

  @override
  String get modelRetiredBody => '古い形式です。削除して、現在のモデルをダウンロードしてください。';

  @override
  String get modelRetiredFormat => '古い形式';

  @override
  String get memoriesTitle => 'メモリ';

  @override
  String get memoriesAuto => 'チャットの内容を覚える';

  @override
  String get memoriesAdd => 'メモリを追加';

  @override
  String get memoriesEmpty => 'メモリはまだありません';

  @override
  String get memoriesFact => '覚える内容';

  @override
  String get memoriesCategory => 'カテゴリ';

  @override
  String get memoriesAll => 'すべて';

  @override
  String get memoriesTypeFact => '個人情報';

  @override
  String get memoriesTypePreference => '好み';

  @override
  String get memoriesTypeProject => 'プロジェクト';

  @override
  String get memoriesTypePerson => '人物';

  @override
  String get memoriesTypeGoal => '目標';

  @override
  String get memoriesTypeStyle => '文体';

  @override
  String get memoriesTypeInstruction => '指示';

  @override
  String get memoriesDelete => '削除';

  @override
  String get compareModelsTitle => 'モデルを比較';

  @override
  String get compareModelsNeedTwo => '比較するにはモデルがもう1つ必要です';

  @override
  String get compareModelsPrompt => '両方への質問';

  @override
  String get compareModelsFirst => '1つ目のモデル';

  @override
  String get compareModelsSecond => '2つ目のモデル';

  @override
  String get compareModelsRun => '比較';

  @override
  String get compareModelsUse => 'チャットで使う';

  @override
  String get compareModelsNoText => '返信なし';

  @override
  String compareModelsSeconds(String seconds) {
    return '$seconds 秒';
  }

  @override
  String compareModelsSpeed(String speed) {
    return '$speed トークン/秒';
  }

  @override
  String compareModelsTokens(int count) {
    return '$count トークン';
  }

  @override
  String compareModelsFailed(String error) {
    return '失敗しました: $error';
  }

  @override
  String get phoneControlSetUp => 'スマホ操作の設定';

  @override
  String get phoneControlStepInstall => 'アプリをインストール';

  @override
  String get phoneControlStepConnect => 'モデルに接続';

  @override
  String get phoneControlStepSwitch => 'Android のスイッチをオンにする';

  @override
  String get phoneControlSwitchHelp => 'スマホ操作が開き、場所を案内します。';

  @override
  String get phoneControlInstall => 'インストール';

  @override
  String get phoneControlTurnOn => 'オンにする';

  @override
  String get phoneControlInstallAllow =>
      'Blorple からのインストールを許可して戻ってください。続きは自動で進みます。';

  @override
  String get phoneControlInstallFailed =>
      'うまくいきませんでした。もう一度試すか、GitHub から入手してください。';

  @override
  String get phoneControlGithub => 'GitHub を開く';

  @override
  String get phoneControlTitle => 'スマホ操作';

  @override
  String get phoneControlAbout =>
      'GitHub で配布している別のアプリです（Android 11 以降）。ここで設定したモデルを使って、ほかのアプリで作業をします。';

  @override
  String get remindersTitle => 'リマインダー';

  @override
  String get remindersEmpty => 'リマインダーはありません';

  @override
  String get reminderNew => '新しいリマインダー';

  @override
  String get reminderEdit => 'リマインダーを編集';

  @override
  String get reminderDate => '日付';

  @override
  String get reminderDeleteTitle => 'リマインダーを削除しますか？';

  @override
  String get reminderNeedsTitle => 'タイトルを入力してください。';

  @override
  String get reminderPast => '未来の時刻を選んでください。';

  @override
  String get reminderNotAllowed => '先に Android の設定で Blorple の通知を許可してください。';

  @override
  String get replySettingsPersona => 'ペルソナの既定';

  @override
  String get phoneControlOpen => 'スマホ操作を開く';

  @override
  String get phoneControlConnect => 'モデルを使ってよいか、スマホ操作がここで一度だけ確認します。';

  @override
  String get phoneControlRemoveConfirm => 'もう一度接続するまで、モデルを使えなくなります。';

  @override
  String get composerRequestApproval => '承認を求める';

  @override
  String get composerCustomApproval => 'カスタム承認';

  @override
  String get composerApprovalTooltip => 'ツールの承認';

  @override
  String get composerWorkInFolder => 'フォルダで作業';

  @override
  String get composerWorkInProject => 'プロジェクトで作業';

  @override
  String get composerRunWithoutAsking => '確認なしで実行';

  @override
  String get composerRunWithoutAskingTitle => 'ツールを確認なしで実行しますか？';

  @override
  String get composerRunWithoutAskingBody =>
      'このチャットでは、ツールが確認なしでメモ、ファイル、カレンダー、接続済みアプリを変更できます。リンクを開く、電話をかける、メッセージを読む・送る操作は引き続き確認します。';

  @override
  String get composerRunWithoutAskingAllow => '許可';

  @override
  String get composerConnectApps => 'アプリを接続';

  @override
  String get composerReasoning => '推論';

  @override
  String picturesLoadFrom(String host) {
    return '$host の画像を読み込む';
  }

  @override
  String get comingSoonBadge => '近日公開';

  @override
  String get imageStudioSoonTitle => '開発中';

  @override
  String get imageStudioSoonBody =>
      'Image Studio は Blorple の今後のバージョンで利用できるようになります。';
}
