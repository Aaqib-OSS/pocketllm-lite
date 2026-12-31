// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'Blorple';

  @override
  String get enableTools => '네이티브 에이전트 도구';

  @override
  String get enableRag => '지식 베이스 (RAG)';

  @override
  String get temperature => '온도';

  @override
  String get topP => '탑P';

  @override
  String get systemPrompt => '시스템 프롬프트';

  @override
  String get cancel => '취소';

  @override
  String get deleteMessage => '메시지 삭제';

  @override
  String get clearChat => '대화 비우기';

  @override
  String get settings => '설정';

  @override
  String get benchmarks => '벤치마크';

  @override
  String get history => '기록';

  @override
  String get chat => '채팅';

  @override
  String get language => '언어';

  @override
  String get languageSystemDefault => '기기 언어';

  @override
  String get languageUnreviewed => '아직 검토되지 않은 번역';

  @override
  String get languageCoverageNote =>
      '현재 앱의 일부만 번역되어 있습니다. 번역이 없는 부분은 영어로 표시됩니다.';

  @override
  String get modelSetupTitle => '첫 모델 받기';

  @override
  String get chatInputAttachImageTitle => '이미지 첨부';

  @override
  String get chatInputCamera => '카메라';

  @override
  String get chatInputGallery => '갤러리';

  @override
  String get chatInputFileTooLarge => '파일이 너무 큽니다. 200KB 이하로 첨부해 주세요.';

  @override
  String chatInputMessageTooLong(int maxLength) {
    return '메시지가 너무 깁니다. $maxLength자 이하로 입력해 주세요.';
  }

  @override
  String get chatInputNoImageCapability => '선택한 모델은 이미지 입력 기능이 확인되지 않았습니다.';

  @override
  String get chatInputOllamaNotConnectedTitle => 'Ollama 연결 안 됨';

  @override
  String get chatInputOllamaNotConnectedBody =>
      'Ollama가 실행 중이고 연결되어 있는지 확인하세요. 설정을 확인한 후 다시 시도해 주세요.';

  @override
  String get chatInputSetupGuide => '설정 가이드';

  @override
  String get chatInputCannotEnhance => '프롬프트를 개선할 수 없습니다: Ollama 연결 안 됨';

  @override
  String get chatInputSelectEnhancer => '먼저 설정에서 프롬프트 개선 모델을 선택하세요.';

  @override
  String get chatInputPromptEnhanced => '프롬프트가 개선되었습니다!';

  @override
  String get chatInputEnhancementFailed => '개선에 실패했습니다. 선택한 모델과 실행 환경을 확인하세요.';

  @override
  String get chatInputTavilyKeyTitle => 'Tavily API 키가 필요합니다';

  @override
  String get chatInputTavilyKeyBody =>
      '웹 검색에는 Tavily API 키가 필요합니다. 설정에서 키를 등록해 주세요.';

  @override
  String get chatInputWebSearchUnavailableTitle => '웹 검색을 사용할 수 없음';

  @override
  String get chatInputWebSearchUnavailableBody =>
      '모든 웹 검색 제공자가 꺼져 있습니다. 설정 › 웹 검색에서 무료 제공자를 켜거나 키를 추가하세요.';

  @override
  String get chatInputAddImage => '이미지 추가';

  @override
  String get chatInputChooseImageSource => '카메라 또는 갤러리에서 이미지를 선택하세요';

  @override
  String get chatInputNoVisionSupport => '사용 불가: 선택한 모델은 시각 기능이 확인되지 않았습니다';

  @override
  String get chatInputAttachTextFile => '텍스트 파일 첨부';

  @override
  String get chatInputUsePromptTemplate => '프롬프트 템플릿 사용';

  @override
  String get chatInputEnhancePrompt => '프롬프트 개선';

  @override
  String get chatInputSelectEnhancerHint => '먼저 설정에서 개선 모델을 선택하세요';

  @override
  String get chatInputEditingMessage => '메시지 편집 중';

  @override
  String chatInputAttachedFile(String name) {
    return '첨부된 파일: $name';
  }

  @override
  String get chatInputHintEnhancing => '프롬프트를 개선하는 중...';

  @override
  String get chatInputHintMessage => 'Blorple에 메시지 보내기...';

  @override
  String get chatInputSelectPersona => '페르소나 선택';

  @override
  String chatInputActivePersona(String name) {
    return '활성 페르소나: $name';
  }

  @override
  String get chatInputMoreActions => '추가 메시지 작업';

  @override
  String get chatInputAddImageTitle => '이미지 추가';

  @override
  String get chatInputImageNotVerified => '이 모델은 이미지 입력이 확인되지 않았습니다';

  @override
  String get chatInputAttachFile => '파일 첨부';

  @override
  String get chatInputTemplates => '템플릿';

  @override
  String get chatInputListening => '듣는 중...';

  @override
  String get chatInputVoiceInput => '음성 입력';

  @override
  String get chatInputWebSearchEnabled => '웹 검색 켜짐';

  @override
  String get chatInputWebSearchDisabled => '웹 검색 꺼짐';

  @override
  String get chatInputStopGenerating => '생성 중지';

  @override
  String get chatInputSendShortcut => '전송 (Ctrl/⌘ + Enter)';

  @override
  String get chatInputAiLimitationsLabel => 'AI의 한계에 대해';

  @override
  String get chatInputAiLimitationsTitle => 'AI의 한계';

  @override
  String get chatInputAiLimitationsBody =>
      'Blorple는 호환 모델을 기기에서 실행하거나 설정한 엔드포인트를 사용할 수 있습니다. 모델은 실수를 하거나 사실을 지어낼 수 있으니 중요한 내용은 확인하세요.';

  @override
  String get chatInputGotIt => '알겠습니다';

  @override
  String get chatInputAiDisclaimer => 'AI는 실수를 할 수 있습니다. 중요한 정보는 확인하세요.';

  @override
  String get chatInputSelectAiPersona => 'AI 페르소나 선택';

  @override
  String get chatInputManage => '관리';

  @override
  String get chatMenuMoreOptions => '추가 옵션';

  @override
  String get chatMenuVoice => '음성 대화';

  @override
  String get chatMenuMedia => '이 대화의 미디어';

  @override
  String get chatMenuAppSettings => '앱 설정';

  @override
  String get chatMenuUnload => '메모리에서 모델 언로드';

  @override
  String get chatBodyScrollToBottom => '맨 아래로 스크롤';

  @override
  String get chatBodyNoModelReady => '사용 가능한 모델 없음';

  @override
  String get chatBodyDisconnectedBody =>
      '기기용 모델을 다운로드하거나 Ollama 또는 OpenAI 호환 서버에 연결하세요.';

  @override
  String get chatBodyGetModel => '모델 가져오기';

  @override
  String get chatBodyConnectServer => '서버 연결';

  @override
  String get chatBodySetupGuide => '설정 가이드';

  @override
  String get chatBodyRemoteModel => '원격 모델';

  @override
  String chatBodyGreetingNamed(String name) {
    return '$name님, 안녕하세요! 어떤 이야기를 나눠볼까요?';
  }

  @override
  String get chatBodyGreeting => '안녕하세요! 어떤 이야기를 나눠볼까요?';

  @override
  String get chatBodyOnThisPhone => '이 기기에서';

  @override
  String get chatBodyYourServer => '내 서버';

  @override
  String get chatBodyLoadingModel => '*모델을 불러오는 중입니다. 잠시만 기다려 주세요...*';

  @override
  String get historySearchHint => '대화 검색...';

  @override
  String historySelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 선택됨',
      one: '$count개 선택됨',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => '대화 기록';

  @override
  String get historyCancelSelection => '선택 취소';

  @override
  String get historyTagSelected => '선택한 대화에 태그 지정';

  @override
  String get historyArchiveSelected => '선택한 대화 보관';

  @override
  String get historyExportSelected => '선택한 대화 내보내기';

  @override
  String get historyDeleteSelected => '선택한 대화 삭제';

  @override
  String get historySearchChats => '대화 검색';

  @override
  String get historyFilterChats => '대화 필터';

  @override
  String get historyArchivedChats => '보관된 대화';

  @override
  String get historyManageChats => '대화 관리';

  @override
  String get historyDeselectAll => '전체 선택 해제';

  @override
  String get historySelectAll => '전체 선택';

  @override
  String historyModelFilter(String model) {
    return '모델: $model';
  }

  @override
  String historyTagFilter(String tag) {
    return '태그: $tag';
  }

  @override
  String historyAfterFilter(String date) {
    return '이후: $date';
  }

  @override
  String get historyNoResultsTitle => '검색 결과가 없습니다';

  @override
  String get historyNoResultsSubtitle => '검색어나 필터를 조정해 보세요';

  @override
  String get historyNoChatTitle => '대화 기록이 없습니다';

  @override
  String get historyNoChatSubtitle => '새 대화를 시작해 보세요';

  @override
  String get historyStartNewChat => '새 대화 시작';

  @override
  String get historyNoActiveTitle => '진행 중인 대화가 없습니다';

  @override
  String get historyNoActiveSubtitle => '모든 대화가 보관되었습니다';

  @override
  String get historyViewArchived => '보관된 대화 보기';

  @override
  String get historyPinned => '고정됨';

  @override
  String get historyRecent => '최근';

  @override
  String get historyNewChat => '새 대화';

  @override
  String get historyFilterTitle => '대화 필터링';

  @override
  String get historyDateRange => '기간';

  @override
  String get historyAnytime => '전체 기간';

  @override
  String get historyLast7Days => '최근 7일';

  @override
  String get historyLast30Days => '최근 30일';

  @override
  String get historyModelLabel => '모델';

  @override
  String get historyAllModels => '모든 모델';

  @override
  String get historyTagLabel => '태그';

  @override
  String get historyAllTags => '모든 태그';

  @override
  String get historyApply => '적용';

  @override
  String get historyChatOptions => '대화 옵션';

  @override
  String get historyUnpinChat => '대화 고정 해제';

  @override
  String get historyPinChat => '대화 고정';

  @override
  String get historyChatUnpinned => '대화 고정이 해제되었습니다';

  @override
  String get historyChatPinned => '대화가 고정되었습니다';

  @override
  String get historyArchiveChat => '대화 보관';

  @override
  String get historyChatArchived => '대화가 보관되었습니다';

  @override
  String get historyManageTags => '태그 관리';

  @override
  String get historyRenameChat => '대화 이름 변경';

  @override
  String get historyDeleteChat => '대화 삭제';

  @override
  String get historyChatTitleLabel => '대화 제목';

  @override
  String get historySave => '저장';

  @override
  String get historyDeleteChatTitle => '대화를 삭제할까요?';

  @override
  String get historyDeleteChatBody => '이 대화는 영구적으로 삭제됩니다.';

  @override
  String get historyDelete => '삭제';

  @override
  String get historyChatDeleted => '대화가 삭제되었습니다!';

  @override
  String get historyDeleteSelectedTitle => '선택한 대화를 삭제할까요?';

  @override
  String historyDeleteSelectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개의 대화를 삭제할까요? 되돌릴 수 없습니다.',
      one: '$count개의 대화를 삭제할까요? 되돌릴 수 없습니다.',
    );
    return '$_temp0';
  }

  @override
  String get historyDeleteAll => '전체 삭제';

  @override
  String get historyChatsDeleted => '대화가 삭제되었습니다!';

  @override
  String get historySelectedChatsArchived => '선택한 대화를 보관했습니다';

  @override
  String get historyTagSelectedTitle => '선택한 대화에 태그 지정';

  @override
  String get historyTagNameLabel => '태그 이름';

  @override
  String get historySuggestions => '추천 태그';

  @override
  String get historyRemoveTag => '태그 제거';

  @override
  String get historyAddTag => '태그 추가';

  @override
  String historyTagAdded(String tag) {
    return '대화에 $tag 태그를 추가했습니다';
  }

  @override
  String historyTagRemoved(String tag) {
    return '대화에서 $tag 태그를 제거했습니다';
  }

  @override
  String get historyOpenChat => '대화 열기';

  @override
  String get onboardingWelcomeTitle => 'Blorple에 오신 것을 환영합니다';

  @override
  String get onboardingWelcomeBody =>
      '네트워크 제어가 명확한 로컬 우선 어시스턴트입니다.\n\n이 기기에서 모델을 실행하거나 원하는 Ollama 또는 OpenAI 호환 서버에 연결하세요. 선택적 온라인 기능은 항상 사용자가 제어합니다.';

  @override
  String get onboardingSetupTitle => '설정 및 대화';

  @override
  String get onboardingSetupBody =>
      '확인된 기기용 모델을 선택하거나 신뢰하는 컴퓨터의 Ollama 서버에 연결하세요. Android/Termux 빌드는 실험적이며 Ollama에서 공식 지원하지 않습니다.\n\n다양한 모델, 시스템 프롬프트, 테마로 사용 환경을 꾸밀 수 있습니다.';

  @override
  String get onboardingPrivacyTitle => '개인정보 및 연결 제어';

  @override
  String get onboardingPrivacyBody =>
      '원하는 개인정보 보호 수준에 맞게 네트워크 권한을 설정하세요. 모든 설정은 나중에 변경할 수 있습니다.';

  @override
  String get onboardingAutoUpdateTitle => 'GitHub에서 자동으로 업데이트를 확인할까요?';

  @override
  String get onboardingAutoUpdateBody =>
      '새 릴리스를 확인하기 위해 api.github.com에 연결합니다. (기본값: 꺼짐)';

  @override
  String get onboardingOnlineModelsTitle => '온라인 모델 탐색을 허용할까요?';

  @override
  String get onboardingOnlineModelsBody =>
      '다운로드 가능한 GGUF 모델을 Hugging Face에서 검색할 수 있습니다.';

  @override
  String get onboardingStrictOfflineTitle => '엄격한 오프라인 모드 사용';

  @override
  String get onboardingStrictOfflineBody => '루프백 외의 모든 네트워크 호출을 앱 수준에서 차단합니다.';

  @override
  String get onboardingGetStarted => '시작하기';

  @override
  String get onboardingNext => '다음';

  @override
  String get setupTitle => '첫 모델 준비하기';

  @override
  String get setupIntro =>
      '모델이 바로 AI입니다. 이 기기에서 실행하거나 직접 관리하는 서버에 연결하세요. 언제든지 변경할 수 있습니다.';

  @override
  String get setupNoFitMessage =>
      '이 기기의 메모리와 저장 공간에 맞는 카탈로그 모델이 없습니다. 직접 만든 서버를 사용하거나 GGUF 파일을 가져올 수 있습니다.';

  @override
  String setupCatalogError(String error) {
    return '모델 카탈로그를 불러올 수 없습니다: $error';
  }

  @override
  String setupDownloadTitle(String name) {
    return '$name 다운로드할까요?';
  }

  @override
  String setupDownloadBody(int sizeMb, String license) {
    return 'Hugging Face에서 $sizeMb MB를 다운로드하여 공개된 크기와 SHA-256으로 검증한 뒤 이 기기에 안전하게 저장합니다. 데이터 요금제를 사용 중이라면 Wi-Fi를 이용하세요.\n\n라이선스: $license.';
  }

  @override
  String get setupLicenseNotSupplied => '카탈로그 정보에 없음';

  @override
  String get setupDiscoveryOffTitle => '모델 검색이 꺼져 있습니다';

  @override
  String get setupDiscoveryOffBody =>
      '엄격한 오프라인 모드 또는 온라인 모델 탐색 스위치가 켜져 있어 카탈로그에 연결하지 않습니다. 이전 단계로 돌아가 설정을 변경하거나, GGUF 파일을 가져오거나 아래에서 직접 서버를 사용하세요.';

  @override
  String get setupFindTitle => '이 기기에 맞는 모델 찾기';

  @override
  String get setupFindBody =>
      'Blorple가 사용 가능한 메모리와 저장 공간을 확인한 뒤 설치 가능한 모델을 표시합니다. 모델을 선택하면 Hugging Face에서 다운로드하며 개인 정보는 전송되지 않습니다.';

  @override
  String get setupFindModels => '모델 찾기';

  @override
  String get setupCheckingDevice => '기기와 카탈로그를 확인하는 중…';

  @override
  String get setupCouldNotLoad => '모델을 불러오지 못했습니다';

  @override
  String get setupUnknownError => '알 수 없는 오류입니다.';

  @override
  String get setupTryAgain => '다시 시도';

  @override
  String get setupHeadsUp => '참고';

  @override
  String setupDownloading(String name) {
    return '$name 다운로드 중';
  }

  @override
  String get setupModelGeneric => '모델';

  @override
  String get setupProgressStarting => '시작하는 중…';

  @override
  String setupProgress(
      String phase, String percent, String downloaded, String total) {
    return '$phase · $percent% · $downloaded/$total MB';
  }

  @override
  String get setupCancelDownload => '다운로드 취소';

  @override
  String setupInstalled(String name) {
    return '$name 사용 준비가 완료되었습니다';
  }

  @override
  String get setupModelFallbackTitle => '모델';

  @override
  String get setupInstalledBody =>
      '설치되어 기본 모델로 설정되었습니다. 시작하기를 누르면 채팅이 열립니다. 첫 응답은 모델을 불러오느라 시간이 걸릴 수 있습니다.';

  @override
  String get setupUnknown => '알 수 없음';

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
    return '$size · $license · $badge · 이 기기에서 로드 테스트되지 않음';
  }

  @override
  String setupDownloadModelTooltip(String name) {
    return '$name 다운로드';
  }

  @override
  String get setupOtherWays => '다른 시작 방법';

  @override
  String get setupOwnServerTitle => '내 Ollama 또는 호환 서버 사용';

  @override
  String get setupOwnServerSubtitle => '개인정보 및 네트워크에서 주소를 설정하세요';

  @override
  String get setupImportGguf => '기존 GGUF 파일 가져오기';

  @override
  String get setupDecideLater => '나중에 결정';

  @override
  String get setupDecideLaterSubtitle => '모델이 필요할 때 채팅에서 안내합니다';

  @override
  String setupDownloadFailed(String error) {
    return '다운로드가 완료되지 않았습니다: $error. 설치된 항목이 없습니다. 다시 시도하거나 다른 모델을 선택하세요.';
  }

  @override
  String get setupDownload => '다운로드';

  @override
  String setupDeviceSummary(
      String totalRam, String freeRam, String freeStorage) {
    return '이 기기: RAM $totalRam(여유 $freeRam), 저장 공간 $freeStorage 여유.';
  }

  @override
  String get setupPhaseDownloading => '다운로드 중';

  @override
  String get skillDetailsTitle => '스킬 세부정보';

  @override
  String get skillNotFound => '스킬을 찾을 수 없음';

  @override
  String get skillDescription => '설명';

  @override
  String get skillSource => '소스';

  @override
  String get skillActive => '활성 및 실행 중';

  @override
  String get skillDisabled => '비활성화 / 일시 중지';

  @override
  String get skillInstructions => '스킬 지침';

  @override
  String get cloudAgentEngineTitle => '코딩 엔진';

  @override
  String get cloudAgentLeavesPhone => '기기 외부로 전송';

  @override
  String get cloudAgentLocalTitle => '로컬 (온디바이스)';

  @override
  String get cloudAgentBridgeUpdateTitle => '브릿지를 v1.1.0+로 업데이트';

  @override
  String get cloudAgentEgressFilterTitle => '최선형 이그레스 필터';

  @override
  String get cloudAgentConsentConfirm => '이해했습니다';

  @override
  String get cloudAgentKeepLocal => '로컬만 유지';

  @override
  String get chatGptContinueButton => 'ChatGPT로 계속하기';

  @override
  String get chatGptUsingPlanBadge => 'ChatGPT 플랜 사용 중';

  @override
  String get chatGptManageUsage => '사용량 관리';

  @override
  String get chatGptSignOut => '로그아웃';

  @override
  String get backgroundTasksAgentCommands => '에이전트 명령';

  @override
  String get backgroundTasksStop => '중지';

  @override
  String get backgroundTasksStopTurn => '턴 중지';

  @override
  String get backgroundTasksStopTurnTitle => '에이전트 턴을 중지할까요?';

  @override
  String backgroundTasksStopTurnBody(String agent) {
    return '이 명령뿐만 아니라 $agent의 현재 턴이 중지됩니다.';
  }

  @override
  String get backgroundTasksManagedByClaude => '백그라운드 (Claude 관리)';

  @override
  String get backgroundTasksInterrupted => '중단됨';

  @override
  String get backgroundTasksUnknown => '상태 알 수 없음';

  @override
  String get backgroundTasksOpenInChat => '채팅에서 열기';

  @override
  String get backgroundTasksOutputTruncated => '출력의 마지막 512 KiB를 표시합니다.';

  @override
  String get bridgeStartButton => '브릿지 시작';

  @override
  String get bridgeStartCopied => '`blorple start` 복사됨';

  @override
  String get bridgeUpdateRunCommand => '브릿지 업데이트: `blorple update` 실행';

  @override
  String get bridgeUpdateUseSetup =>
      '브릿지 업데이트: 설치 명령을 한 번 더 실행하세요 (이 버전에서는 `blorple update`가 작동하지 않습니다)';

  @override
  String get bridgeUpdateCopyButton => '업데이트 복사';

  @override
  String get bridgeUpdateCopied => '업데이트 명령이 복사되었습니다';

  @override
  String get bridgeCommandsDocTitle => '브릿지 명령 (blorple)';

  @override
  String get liteModeTitle => '라이트 모드';

  @override
  String get liteSuggestionTitle => '라이트 모드 사용해 보기';

  @override
  String get liteSuggestionTurnOn => '켜기';

  @override
  String get liteSuggestionDismiss => '나중에';

  @override
  String liteOfferSmallestModel(String model) {
    return '설치된 로컬 모델이 없습니다. $model을(를) 받을까요?';
  }

  @override
  String get liteOfferDownloadAction => '받기';

  @override
  String get handoffSnapshotTitle => '스냅샷';

  @override
  String get handoffGoal => '목표';

  @override
  String get handoffConstraints => '제약 조건';

  @override
  String get handoffDecisions => '결정 사항';

  @override
  String get handoffProgress => '진행 상황';

  @override
  String get handoffOpenQuestions => '열린 질문';

  @override
  String get handoffSave => '저장';

  @override
  String get loadToolsWhenNeededTitle => '필요할 때만 도구 불러오기';

  @override
  String get mcpToolPinnedBadge => '고정됨';

  @override
  String contextToolTokensSaved(String tokens) {
    return '도구 토큰 $tokens개 절약';
  }

  @override
  String get projectsTitle => '프로젝트';

  @override
  String get projectNew => '새 프로젝트';

  @override
  String get projectEdit => '프로젝트 편집';

  @override
  String get projectDelete => '프로젝트 삭제';

  @override
  String get projectDeleteTitle => '프로젝트를 삭제할까요?';

  @override
  String get projectDeleteChats => '채팅 삭제';

  @override
  String get projectDeleteFiles => '파일 삭제';

  @override
  String get projectTabChats => '채팅';

  @override
  String get projectTabFiles => '파일';

  @override
  String get projectTabMemory => '메모리';

  @override
  String get projectNewChat => '프로젝트에서 새 채팅';

  @override
  String get projectMoveChat => '프로젝트로 이동';

  @override
  String get projectNoneOption => '프로젝트 없음';

  @override
  String get projectNameLabel => '프로젝트 이름';

  @override
  String get projectPersonaLabel => '페르소나';

  @override
  String get projectModelLabel => '기본 모델';

  @override
  String get projectNoDefault => '기본값';

  @override
  String get projectRerollAvatar => '아바타 다시 뽑기';

  @override
  String get projectAddFile => '파일 추가';

  @override
  String get projectAssignExistingFile => '파일 연결';

  @override
  String get projectRemoveFromProject => '프로젝트에서 제거';

  @override
  String get projectNoChats => '채팅 없음';

  @override
  String get projectNoFiles => '파일 없음';

  @override
  String get projectMemoryHint => '프로젝트 메모리…';

  @override
  String get projectSave => '저장';

  @override
  String get projectCreate => '만들기';

  @override
  String get automationsTitle => '자동화';

  @override
  String get automationNew => '새 자동화';

  @override
  String get automationEdit => '자동화 편집';

  @override
  String get automationDelete => '자동화 삭제';

  @override
  String get automationDeleteTitle => '자동화를 삭제할까요?';

  @override
  String get automationEmpty => '자동화 없음';

  @override
  String get automationNameLabel => '이름';

  @override
  String get automationSourceLabel => '소스';

  @override
  String get automationSourceUrl => 'URL';

  @override
  String get automationSourceRss => '피드';

  @override
  String get automationSourceProjectFiles => '프로젝트 파일';

  @override
  String get automationSourceNotes => '메모';

  @override
  String get automationUrlLabel => 'URL';

  @override
  String get automationAllNotes => '모든 메모';

  @override
  String get automationNoteLabel => '메모';

  @override
  String get automationPromptLabel => '지시사항';

  @override
  String get automationScheduleLabel => '일정';

  @override
  String get automationScheduleHourly => '1시간';

  @override
  String get automationScheduleSixHours => '6시간';

  @override
  String get automationScheduleDaily => '매일';

  @override
  String get automationWifiOnly => 'Wi-Fi만 사용';

  @override
  String get automationAutoRun => '앱 열릴 때 실행';

  @override
  String get automationCheckNow => '지금 확인';

  @override
  String get automationRunNow => '지금 실행';

  @override
  String get automationOpenChat => '채팅 열기';

  @override
  String get automationHistory => '기록';

  @override
  String get automationNoHistory => '확인 기록 없음';

  @override
  String automationStatusQueued(int count) {
    return '$count개 대기 중';
  }

  @override
  String get automationStatusUnchanged => '변경 없음';

  @override
  String get automationStatusBlocked => '오프라인';

  @override
  String get automationStatusError => '오류';

  @override
  String get automationStatusDone => '완료';

  @override
  String get errorLogTitle => '오류 로그';

  @override
  String get errorLogExport => '로그 내보내기';

  @override
  String get errorLogClearTooltip => '로그 지우기';

  @override
  String get errorLogClearTitle => '오류 로그를 지울까요?';

  @override
  String get errorLogClearDescription => '저장된 모든 진단 기록이 삭제됩니다.';

  @override
  String get errorLogClear => '지우기';

  @override
  String get errorLogCleared => '오류 로그를 지웠습니다';

  @override
  String get errorLogSeverity => '심각도';

  @override
  String get errorLogCategory => '카테고리';

  @override
  String get errorLogAllSeverities => '모든 심각도';

  @override
  String get errorLogAllCategories => '모든 카테고리';

  @override
  String get errorLogEmpty => '기록된 오류가 없습니다';

  @override
  String get errorLogEmptyHint => '확인이 필요한 문제가 있으면 여기에 진단 정보가 표시됩니다.';

  @override
  String get errorLogAll => '전체';

  @override
  String get errorLogTime => '시간';

  @override
  String get errorLogDetails => '세부 정보';

  @override
  String get errorLogSuggestedFix => '권장 해결 방법';

  @override
  String get errorLogStackTrace => '스택 추적';

  @override
  String get errorLogClose => '닫기';

  @override
  String get errorLogInfo => '정보';

  @override
  String get errorLogWarning => '경고';

  @override
  String get errorLogError => '오류';

  @override
  String get errorLogCritical => '심각';

  @override
  String get errorLogConnection => '연결';

  @override
  String get errorLogModelLoading => '모델 로드';

  @override
  String get errorLogInference => '추론';

  @override
  String get errorLogStorage => '저장 공간';

  @override
  String get errorLogNetwork => '네트워크';

  @override
  String get errorLogPermission => '권한';

  @override
  String get reportBugTitle => '버그 신고';

  @override
  String get reportBugPrompt => '무슨 문제가 있었나요?';

  @override
  String get reportBugOpenGithub => 'GitHub 이슈 열기';

  @override
  String get reportBugShareLog => '오류 로그와 함께 공유';

  @override
  String get cloudTitle => 'Supabase 백업';

  @override
  String get cloudQuestion => 'Supabase 프로젝트가 있나요?';

  @override
  String get cloudYesConnect => '네, 연결할게요';

  @override
  String get cloudCreateProject => '무료 프로젝트 만들기';

  @override
  String get cloudAutomatic => '자동';

  @override
  String get cloudByHand => '직접';

  @override
  String get cloudProjectUrl => '프로젝트 URL';

  @override
  String get cloudPublishableKey => '공개 키';

  @override
  String get cloudCopySql => 'SQL 복사';

  @override
  String get cloudSqlCopied => 'SQL을 복사했습니다';

  @override
  String get cloudOpenSqlEditor => 'SQL 편집기 열기';

  @override
  String get cloudAccessToken => '액세스 토큰';

  @override
  String get cloudTokenNote => '설정할 때 한 번만 쓰고 저장하지 않습니다.';

  @override
  String get cloudCreateToken => '토큰 만들기';

  @override
  String get cloudSkipConfirmation => '이메일 확인 건너뛰기';

  @override
  String get cloudConnect => '연결';

  @override
  String get cloudLogIn => '로그인';

  @override
  String get cloudSignUp => '가입';

  @override
  String get cloudEmail => '이메일';

  @override
  String get cloudPassword => '비밀번호';

  @override
  String get cloudOtherProject => '다른 프로젝트 사용';

  @override
  String get cloudChecking => '변경 사항 확인 중';

  @override
  String cloudRestoring(String what) {
    return '복원 중: $what';
  }

  @override
  String cloudBackingUp(String what) {
    return '백업 중: $what';
  }

  @override
  String get cloudStopped => '중지됨';

  @override
  String get cloudStoppedNotice => 'Supabase 백업이 중지되었습니다.';

  @override
  String get cloudStoppedOpen => '열기';

  @override
  String get cloudNotYet => '아직 백업 안 됨';

  @override
  String cloudBackedUp(String when) {
    return '백업됨 $when';
  }

  @override
  String get cloudBringBack => '되돌리기';

  @override
  String get cloudDeleteToo => '백업에서도 삭제';

  @override
  String cloudFilesTooLarge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '파일 $count개가 너무 커서 백업할 수 없습니다',
    );
    return '$_temp0';
  }

  @override
  String get cloudContinue => '계속';

  @override
  String get cloudBackUpNow => '지금 백업';

  @override
  String get cloudAutomaticBackup => '자동 백업';

  @override
  String get cloudUnlockKeys => '저장된 API 키 잠금 해제';

  @override
  String get cloudViewData => 'Supabase에서 데이터 보기';

  @override
  String get cloudSignOut => '로그아웃';

  @override
  String get cloudSignOutMessage =>
      '채팅은 이 휴대폰에 남습니다. Supabase 프로젝트도 저장되어 다시 로그인할 때 비밀번호만 있으면 됩니다.';

  @override
  String get cloudDisconnect => '프로젝트 연결 해제';

  @override
  String get cloudDisconnectMessage =>
      '이 휴대폰에서 프로젝트 정보를 지웁니다. 백업과 휴대폰의 모든 내용은 그대로 남습니다.';

  @override
  String get cloudCancel => '취소';

  @override
  String get cloudDelete => '삭제';

  @override
  String cloudMassDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '백업에서 $count개 항목을 삭제할까요?',
    );
    return '$_temp0';
  }

  @override
  String get cloudMassDeleteMessage => '이 휴대폰에는 이미 없습니다. 삭제하면 되돌릴 수 없습니다.';

  @override
  String get cloudOtherAccountTitle => '다른 계정';

  @override
  String get cloudOtherAccountMessage =>
      '이 휴대폰은 다른 계정에 백업되어 있었습니다. 계속하면 휴대폰의 모든 내용을 방금 사용한 계정에 추가합니다.';

  @override
  String get cloudUnlock => '잠금 해제';

  @override
  String get cloudOldPassword => '이전 비밀번호';

  @override
  String get cloudReplaceKeys => '새 키로 시작';

  @override
  String get cloudReplaceKeysMessage =>
      '이전 비밀번호로 백업에 저장한 API 키는 삭제됩니다. 이 휴대폰의 키는 다시 저장됩니다.';

  @override
  String get cloudStepChats => '채팅';

  @override
  String get cloudStepCode => 'Code 세션';

  @override
  String get cloudStepDocuments => '문서';

  @override
  String get cloudStepFiles => '파일';

  @override
  String get cloudStepSettings => '설정';

  @override
  String get cloudStepOther => '나머지';

  @override
  String get cloudErrorUrl => 'Supabase 프로젝트 주소가 아닙니다.';

  @override
  String get cloudErrorKey => '이 프로젝트의 키가 아닙니다. 공개 키를 사용하세요.';

  @override
  String get cloudErrorSecretKey =>
      '비밀 키입니다. 프로젝트 전체에 접근할 수 있어 Blorple은 받지 않습니다. 공개 키를 사용하세요.';

  @override
  String get cloudErrorUnreachable => 'Supabase 프로젝트가 응답하지 않습니다. 연결을 확인하세요.';

  @override
  String get cloudErrorBlocked => '엄격한 오프라인 모드가 막고 있습니다. 개인정보 및 네트워크에서 끄세요.';

  @override
  String get cloudErrorPaused =>
      'Supabase 프로젝트가 일시 중지되었습니다. Supabase 대시보드에서 다시 시작하세요.';

  @override
  String get cloudErrorSetup =>
      'Blorple 테이블이 없습니다. 프로젝트에서 SQL을 실행한 뒤 다시 시도하세요.';

  @override
  String get cloudErrorUpdate => '더 새로운 버전에서 만든 백업입니다. Blorple을 업데이트하세요.';

  @override
  String get cloudErrorToken =>
      'Supabase가 토큰을 거부했습니다. 이 프로젝트의 데이터베이스, 인증 설정, API 키 접근 권한이 필요합니다.';

  @override
  String get cloudErrorPassword => '이메일 또는 비밀번호가 틀렸습니다.';

  @override
  String get cloudErrorEmailTaken => '이미 가입된 이메일입니다. 로그인하세요.';

  @override
  String get cloudErrorEmail => '이메일 주소를 확인하세요.';

  @override
  String get cloudErrorConfirm =>
      '먼저 이메일을 확인한 뒤 로그인하세요. 건너뛰려면 프로젝트 인증 설정에서 “Confirm email”을 끄세요.';

  @override
  String get cloudErrorWeak => '더 긴 비밀번호를 사용하세요.';

  @override
  String get cloudErrorSignups => '프로젝트 인증 설정에서 가입이 꺼져 있습니다.';

  @override
  String get cloudErrorSession => '다시 로그인하세요.';

  @override
  String get cloudErrorFull => 'Supabase 프로젝트의 저장 공간이 부족합니다.';

  @override
  String get cloudErrorRate => 'Supabase가 바쁩니다. 곧 다시 시도합니다.';

  @override
  String get cloudErrorVault => '이 키는 이전 비밀번호로 잠겨 있습니다.';

  @override
  String get cloudErrorMassDelete =>
      '이 휴대폰에서 많은 항목이 사라졌습니다. 백업에서는 아직 아무것도 삭제하지 않았습니다.';

  @override
  String get cloudErrorServer =>
      'Supabase 프로젝트에 문제가 생겼습니다. 자세한 내용은 오류 로그와 Supabase에 있습니다.';

  @override
  String get showPassword => '표시';

  @override
  String get hidePassword => '숨기기';

  @override
  String get connectorsSheetTitle => '커넥터';

  @override
  String get connectorsAdd => '추가';

  @override
  String get connectorsOffline => '엄격한 오프라인이 켜져 있습니다.';

  @override
  String get connectorOther => '다른 MCP 서버';

  @override
  String get connectorSignIn => '로그인';

  @override
  String get connectorSignOut => '로그아웃';

  @override
  String get connectorConnect => '연결';

  @override
  String get connectorDismiss => '닫기';

  @override
  String get connectorGetToken => '토큰 받기';

  @override
  String get connectorReads => '묻지 않고 읽기';

  @override
  String connectorNeedsSignIn(String name) {
    return '$name에 로그인해야 합니다';
  }

  @override
  String connectorNotConnected(String name) {
    return '$name이(가) 연결되어 있지 않습니다';
  }

  @override
  String connectorToolCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '도구 $count개',
    );
    return '$_temp0';
  }

  @override
  String get connectorsConnectService => '서비스 연결';

  @override
  String get connectorFolders => '휴대폰 폴더';

  @override
  String get connectorFolderAdd => '휴대폰 폴더';

  @override
  String get connectorFolderRemove => '폴더 제거';

  @override
  String get connectorFolderMissing => '찾을 수 없음';

  @override
  String get mcpProgramTitle => '기기의 프로그램';

  @override
  String get mcpProgramCommand => '명령어 또는 JSON 설정';

  @override
  String get mcpProgramName => '이름';

  @override
  String get mcpProgramVariables => '환경 변수';

  @override
  String get mcpProgramDevice => '기기';

  @override
  String get mcpProgramReview => '검토';

  @override
  String get mcpProgramRemove => '제거';

  @override
  String get mcpProgramBack => '뒤로';

  @override
  String get mcpProgramRun => '승인하고 실행';

  @override
  String get mcpProgramStarting => '시작하는 중…';

  @override
  String get mcpProgramDone => '완료';

  @override
  String get mcpProgramPair => '기기 연결';

  @override
  String get mcpProgramNeedsDevice => 'Code에서 Termux나 컴퓨터를 연결해야 합니다.';

  @override
  String mcpProgramRunTitle(String device) {
    return '$device에서 실행할까요?';
  }

  @override
  String mcpProgramWarning(String device) {
    return '$device에서 내 사용자 권한으로 파일을 읽고 인터넷에 접속할 수 있습니다. 신뢰하는 프로그램만 실행하세요.';
  }

  @override
  String get usageTitle => '사용량';

  @override
  String get usageRefresh => '사용량 새로고침';

  @override
  String get usageLimitsTab => '한도';

  @override
  String get usageModelsTab => '모델별';

  @override
  String get usageNoDevice => '연결된 기기 없음';

  @override
  String get usageConnectDevice => '기기 연결';

  @override
  String get usageNoAgents => '이 기기에 코딩 에이전트가 없습니다';

  @override
  String get usageNoTokens => '이 기간에 사용한 토큰이 없습니다';

  @override
  String get usageToday => '오늘';

  @override
  String usageDays(int count) {
    return '$count일';
  }

  @override
  String usageHours(int count) {
    return '$count시간';
  }

  @override
  String get usageDaily => '일간';

  @override
  String get usageWeekly => '주간';

  @override
  String get usageMonthly => '월간';

  @override
  String get usageLimit => '한도';

  @override
  String usageLeft(int percent) {
    return '$percent% 남음';
  }

  @override
  String usageResetsIn(String time) {
    return '$time 후 초기화';
  }

  @override
  String get usageHasReset => '초기화되었습니다. 새로고침하여 확인하세요.';

  @override
  String usageChecked(String time) {
    return '확인: $time';
  }

  @override
  String get usageJustNow => '방금';

  @override
  String usageAgo(String time) {
    return '$time 전';
  }

  @override
  String usageSpanDaysHours(int days, int hours) {
    return '$days일 $hours시간';
  }

  @override
  String usageSpanDays(int days) {
    return '$days일';
  }

  @override
  String usageSpanHoursMinutes(int hours, int minutes) {
    return '$hours시간 $minutes분';
  }

  @override
  String usageSpanHours(int hours) {
    return '$hours시간';
  }

  @override
  String usageSpanMinutes(int minutes) {
    return '$minutes분';
  }

  @override
  String usageTokens(String count) {
    return '토큰 $count';
  }

  @override
  String usageInput(String count) {
    return '입력 $count';
  }

  @override
  String usageOutput(String count) {
    return '출력 $count';
  }

  @override
  String usageCached(String count) {
    return '캐시 $count';
  }

  @override
  String get usageNoPlan => '이 로그인에는 요금제 한도가 없습니다';

  @override
  String get usageNotReported => '한도를 제공하지 않습니다';

  @override
  String get usageSignIn => '한도를 보려면 이 에이전트에 로그인하세요';

  @override
  String usageNoModelCounts(String name) {
    return '$name은(는) 모델별 토큰을 제공하지 않습니다';
  }

  @override
  String get usageStrictOffline => '엄격한 오프라인 모드가 켜져 있어 한도를 확인하지 않습니다';

  @override
  String usageUnreachable(String name) {
    return '$name에 연결할 수 없습니다';
  }

  @override
  String get usageUpdateBridge => '사용량을 보려면 브리지를 업데이트하세요';

  @override
  String get serverAllowedDevices => '허용된 기기';

  @override
  String get connectDeviceTitle => '기기 연결';

  @override
  String get connectDeviceScanHint => '스캔하면 다른 기기의 브라우저에서 채팅할 수 있습니다';

  @override
  String get connectDeviceNotEncrypted => '네트워크 내 트래픽은 암호화되지 않습니다';

  @override
  String get connectDeviceQrLabel => '주소와 키가 담긴 QR 코드';

  @override
  String get connectDeviceAddress => '주소';

  @override
  String get connectDeviceKey => 'API 키';

  @override
  String get connectDeviceVariables => '환경 변수';

  @override
  String get connectDeviceCopySettings => '설정 복사';

  @override
  String get connectDeviceCopied => '복사됨';

  @override
  String get connectDeviceRecent => '최근 기기';

  @override
  String get connectDeviceBlocked => '차단됨';

  @override
  String get connectDeviceNoNetwork => '먼저 Wi-Fi에 연결하세요';

  @override
  String get replySettingsTitle => '응답 설정';

  @override
  String get replySettingsAdvanced => '고급';

  @override
  String get replySettingsReset => '초기화';

  @override
  String get replySettingsMinP => 'Min-P';

  @override
  String get replySettingsTopK => 'Top-K';

  @override
  String get replySettingsRepeatPenalty => '반복 페널티';

  @override
  String get replySettingsPresencePenalty => '존재 페널티';

  @override
  String get replySettingsFrequencyPenalty => '빈도 페널티';

  @override
  String get replySettingsSeed => '시드';

  @override
  String get replySettingsMaxTokens => '최대 토큰';

  @override
  String get replySettingsApply => '적용';

  @override
  String get chatTemplateLabel => '채팅 템플릿';

  @override
  String get chatTemplateFromFile => '파일 기본값';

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
  String get chatTemplatePlain => '단순 완성';

  @override
  String get chatTemplateOverrideWarning => '잘못된 템플릿은 응답 품질을 떨어뜨립니다.';

  @override
  String get lorebooksTitle => '로어북';

  @override
  String get lorebooksEmpty => '아직 로어북이 없습니다';

  @override
  String get lorebooksCreate => '로어북 만들기';

  @override
  String get lorebooksImport => '로어북 가져오기';

  @override
  String get lorebooksEdit => '로어북 편집';

  @override
  String get lorebooksDelete => '로어북 삭제';

  @override
  String get lorebooksDeleteTitle => '로어북을 삭제할까요?';

  @override
  String lorebooksDeleteMessage(String name) {
    return '\"$name\"과(와) 모든 항목을 삭제할까요?';
  }

  @override
  String get lorebooksNameLabel => '이름';

  @override
  String get lorebooksScanDepth => '스캔 깊이';

  @override
  String get lorebooksBudgetPercent => '토큰 예산';

  @override
  String get lorebooksRecursive => '재귀 스캔';

  @override
  String lorebooksEntryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '항목 $count개',
      one: '항목 1개',
    );
    return '$_temp0';
  }

  @override
  String get lorebooksEntriesEmpty => '아직 항목이 없습니다';

  @override
  String get lorebooksAddEntry => '항목 추가';

  @override
  String get lorebooksEditEntry => '항목 편집';

  @override
  String get lorebooksDeleteEntryTitle => '항목을 삭제할까요?';

  @override
  String get lorebooksDeleteEntryMessage => '이 로어북 항목을 삭제할까요?';

  @override
  String get lorebooksEntryKeys => '키';

  @override
  String get lorebooksEntryContent => '텍스트';

  @override
  String get lorebooksEntryConstant => '항상 켜기';

  @override
  String get lorebooksEntryOrder => '순서';

  @override
  String get lorebooksEntryTitle => '제목';

  @override
  String get lorebooksEntrySecondaryKeys => '보조 키';

  @override
  String get lorebooksEntrySelectiveLogic => '보조 조건';

  @override
  String get lorebooksEntryCaseSensitive => '대소문자 구분';

  @override
  String get lorebooksEntryMatchWholeWords => '전체 단어 일치';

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
    return '\"$name\"을(를) 가져왔습니다';
  }

  @override
  String get lorebooksLinkedSection => '연결된 로어북';

  @override
  String get lorebooksManage => '로어북 관리';

  @override
  String get lorebooksSave => '저장';

  @override
  String get lorebooksDeleteAction => '삭제';

  @override
  String get ragSearchOptionsTitle => '검색 옵션';

  @override
  String get ragSearchSourcesLabel => '검색 소스';

  @override
  String get ragSourceDocuments => '문서';

  @override
  String get ragSourceMemories => '메모리';

  @override
  String get ragSourceBoth => '모두';

  @override
  String get ragQueryRewriteTitle => '쿼리 재작성';

  @override
  String get ragHydeTitle => '가상 답변 (HyDE)';

  @override
  String get ragListwiseRerankTitle => '목록 기반 재순위화';

  @override
  String get ragReindexDocuments => '문서 다시 인덱싱';

  @override
  String get ragReindexDocument => '다시 인덱싱';

  @override
  String ragReindexDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '문서 $count개를 다시 인덱싱했습니다',
      zero: '모든 문서가 최신 상태입니다',
    );
    return '$_temp0';
  }

  @override
  String get ragNeedsReview => '검토 필요';

  @override
  String get ragOcrConfidenceSection => '페이지별 OCR 신뢰도';

  @override
  String ragOcrPageConfidence(int page, int percent) {
    return '$page페이지: $percent%';
  }

  @override
  String get ragOcrConfidenceUnavailable => '페이지별 OCR 신뢰도가 보고되지 않았습니다.';

  @override
  String ragPagesWithoutTextCount(int count) {
    return '텍스트 없음 $count페이지';
  }

  @override
  String get personaGreeting => '첫 인사';

  @override
  String get characterCardTooLarge => '이 카드는 8MB보다 큽니다.';

  @override
  String get characterCardNotInPicture =>
      '이 이미지에는 캐릭터가 없습니다. 스크린샷이나 압축된 사본이 아닌 원본 PNG를 사용하세요.';

  @override
  String get characterCardNotACard => '이 파일은 캐릭터 카드가 아닙니다.';

  @override
  String get characterCardNoName => '이 카드에 캐릭터 이름이 없습니다.';

  @override
  String ragPagesWithoutText(String pages) {
    return '텍스트가 없는 페이지: $pages';
  }

  @override
  String get ragIndexingCancelled => '문서 인덱싱이 취소되었습니다.';

  @override
  String get ragFileAdded =>
      '파일을 추가했습니다. 열려 있는 채팅은 프로젝트에 있습니다. 거기서 사용하려면 프로젝트에서 “파일 연결”을 누르세요.';

  @override
  String get ragFileAddedToProject => '파일을 추가했습니다. 이 프로젝트의 새 채팅에서 사용합니다.';

  @override
  String get ragFileAddedToChat => '파일을 추가했습니다. 열려 있는 채팅에서 사용합니다.';

  @override
  String get ragCancelIndexing => '취소';

  @override
  String get ragEditMemoryTitle => '메모리 편집';

  @override
  String get ragSaveChanges => '저장';

  @override
  String get replyVersionPrevious => '이전 버전';

  @override
  String get replyVersionNext => '다음 버전';

  @override
  String replyVersionCounter(int current, int total) {
    return '버전 $current / $total';
  }

  @override
  String get replyRegenerate => '다시 생성';

  @override
  String get replyDeleteVersion => '이 버전 삭제';

  @override
  String get replyMoreActions => '답변 추가 작업';

  @override
  String get temporaryChat => '임시 채팅';

  @override
  String get temporaryChatBadge => '임시';

  @override
  String get temporaryChatTurnOff => '임시 채팅 종료';

  @override
  String get temporaryChatEmptyHint => '기록이나 메모리에 저장되지 않습니다.';

  @override
  String get temporaryChatKeep => '채팅 저장';

  @override
  String get temporaryChatLeaveTitle => '임시 채팅을 나갈까요?';

  @override
  String get temporaryChatLeaveBody => '이 채팅은 저장되지 않았습니다. 기록에 남길지 삭제할지 선택하세요.';

  @override
  String get temporaryChatDelete => '삭제';

  @override
  String get modelFitFilterChip => '내 기기에 맞음';

  @override
  String get modelFitSortOption => '내 기기에 맞음';

  @override
  String get modelFitBadgeFits => '적합 (추정)';

  @override
  String get modelFitBadgeTight => '여유 적음 (추정)';

  @override
  String get modelFitBadgeTooLarge => '너무 큼 (추정)';

  @override
  String get modelFitBadgeUnknown => '알 수 없음';

  @override
  String get modelFitEstimateNote => '파일 크기와 기기 RAM을 기반으로 한 추정치입니다.';

  @override
  String get storageTitle => '저장소';

  @override
  String get storageFreeSpace => '여유 공간';

  @override
  String get storageFreeSpaceUnknown => '알 수 없음';

  @override
  String get storageModelsUsed => '모델';

  @override
  String get storageLeftoversSection => '남아 있는 미완료 다운로드';

  @override
  String get storageInstalledSection => '설치된 모델';

  @override
  String get storageNoModels => '저장된 모델 없음';

  @override
  String get storageQuantUnknown => '양자화 알 수 없음';

  @override
  String get storageVerified => '검증됨';

  @override
  String get storageHashAvailable => '미확인';

  @override
  String get storageNoHashKnown => '해시 알 수 없음';

  @override
  String get storageChecksumMismatch => '체크섬 불일치';

  @override
  String get storageVerifyFile => '파일 검증';

  @override
  String get storageVerifying => '검증 중…';

  @override
  String get storageVerifyPassed => 'SHA-256 검증 완료';

  @override
  String get storageVerifyFailed => 'SHA-256 불일치 — 파일이 불완전하거나 손상되었을 수 있습니다';

  @override
  String get storageVerifyNoHash => '이 파일에 대해 알려진 신뢰할 수 있는 SHA-256 해시가 없습니다';

  @override
  String storageVerifyError(String error) {
    return '검증 실패: $error';
  }

  @override
  String storageDeleteModelTitle(String name) {
    return '$name을(를) 삭제할까요?';
  }

  @override
  String storageDeleteModelBody(String size) {
    return '기기 저장소에서 $size를 제거합니다.';
  }

  @override
  String get storageDeleteLeftoverTitle => '미완료 파일을 삭제할까요?';

  @override
  String storageDeleteLeftoverBody(String name, String size) {
    return '남아 있는 파일 $name($size)을(를) 제거합니다.';
  }

  @override
  String get storageDeleteAllLeftovers => '모두 정리';

  @override
  String get storageDeleteAllLeftoversTitle => '남아 있는 미완료 파일을 모두 삭제할까요?';

  @override
  String storageDeleteAllLeftoversBody(int count, String size) {
    return '남아 있는 미완료 파일 $count개($size)를 제거합니다.';
  }

  @override
  String get storageDeleteAction => '삭제';

  @override
  String storageDeletedMessage(String name) {
    return '$name 삭제됨';
  }

  @override
  String get abiUnsupportedTitle => '온디바이스 모델 사용 불가';

  @override
  String abiUnsupportedBody(String abi) {
    return '이 기기($abi)에는 온디바이스 모델 런타임이 없습니다. 대신 Ollama 또는 OpenAI 호환 서버 같은 원격 공급자를 사용하세요.';
  }

  @override
  String get abiOpenProvidersAction => '공급자 열기';

  @override
  String get ollamaTreatAsVisionTitle => '비전 모델로 취급';

  @override
  String get ollamaVisionSetByYou => '직접 설정함';

  @override
  String get ollamaVisionSetByYouNotice =>
      '사용자가 비전을 활성화했습니다(Ollama에서 확인되지 않음).';

  @override
  String get ollamaVisionBadge => '비전 · 직접 설정함';

  @override
  String get ragIndexAgain => '다시 색인';

  @override
  String ragDocumentsNeedReindex(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '문서 $count개를 다시 색인해야 합니다',
    );
    return '$_temp0';
  }

  @override
  String get ragEmbedderMissingNotice =>
      '임베딩 모델이 설치되어 있지 않습니다. 다운로드될 때까지 키워드 검색을 사용합니다.';

  @override
  String ragEmbedderBrokenNotice(String error) {
    return '임베딩 모델을 실행할 수 없습니다($error). 대신 키워드 검색을 사용합니다.';
  }

  @override
  String get ragConnectionsTitle => '연결';

  @override
  String ragConnectionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '연결 $count개',
    );
    return '$_temp0';
  }

  @override
  String ragConnectionsFull(int count) {
    return '연결 $count개(한도 도달)';
  }

  @override
  String get ragConnectionsWaiting => '다음 답변 후에 시작됩니다';

  @override
  String get ragConnectionsNeedModel => '이 기기에 있는 채팅 모델이 필요합니다';

  @override
  String get voiceTitle => '음성';

  @override
  String get voiceReadRepliesAloud => '답변 소리 내어 읽기';

  @override
  String get voicePickerLabel => '음성';

  @override
  String get voiceAutomatic => '자동';

  @override
  String get voiceNeedsInternet => '인터넷 필요';

  @override
  String get voiceNeuralGroup => '신경망 음성';

  @override
  String get voiceSpeedLabel => '속도';

  @override
  String get voiceListen => '미리 듣기';

  @override
  String get voiceStop => '중지';

  @override
  String get voiceReadAloudTooltip => '소리 내어 읽기';

  @override
  String get voiceStopReadingTooltip => '읽기 중지';

  @override
  String get voiceSampleSentence => 'Blorple이 답변을 이렇게 소리 내어 읽어 줍니다.';

  @override
  String get providerInputPriceLabel => '입력 100만 토큰당 가격 (USD, 선택)';

  @override
  String get providerOutputPriceLabel => '출력 100만 토큰당 가격 (USD, 선택)';

  @override
  String get providerPriceInvalidError => '0 이상의 올바른 가격을 입력하세요.';

  @override
  String get usageRemoteProviders => '원격 공급자';

  @override
  String get usageMonthLabel => '월';

  @override
  String usageTokensInOut(String input, String output) {
    return '입력 $input · 출력 $output';
  }

  @override
  String usageAboutCost(String amount) {
    return '약 $amount';
  }

  @override
  String usageRepliesWithoutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '카운트 없는 답변 $count개',
    );
    return '$_temp0';
  }

  @override
  String get usageClearAction => '지우기';

  @override
  String get usageClearTitle => '원격 사용량을 지울까요?';

  @override
  String get usageClearBody => '이 기기에 기록된 원격 공급자의 토큰 수와 비용을 삭제합니다.';

  @override
  String get audioWorkspace => '오디오 작업 공간';

  @override
  String get audioSource => '녹음';

  @override
  String get audioRecord => '녹음하기';

  @override
  String get audioUpload => '파일 선택';

  @override
  String get audioResume => '계속';

  @override
  String get audioPause => '일시정지';

  @override
  String get audioPlay => '재생';

  @override
  String get audioStopSave => '중지하고 저장';

  @override
  String get audioDiscard => '취소하고 삭제';

  @override
  String get audioRename => '이름 변경';

  @override
  String get audioReplace => '다른 것 선택';

  @override
  String get transcribe => '받아쓰기';

  @override
  String get transcriptLanguage => '말하는 언어';

  @override
  String get transcriptLanguageAuto => '자동 감지';

  @override
  String get transcriptModel => '음성 모델';

  @override
  String get transcriptModelSetup => '음성 모델 다운로드';

  @override
  String transcriptModelWhy(String model) {
    return '$model은(는) 이 휴대전화에서 음성을 글로 바꿉니다. 녹음은 절대 업로드되지 않습니다.';
  }

  @override
  String get transcripts => '받아쓴 글';

  @override
  String get transcriptGone => '이 받아쓰기는 삭제되었습니다.';

  @override
  String get transcriptReading => '녹음을 읽는 중';

  @override
  String transcriptProgress(String done, String total) {
    return '$done / $total';
  }

  @override
  String transcriptStoppedAt(String time) {
    return '$time에서 멈춤';
  }

  @override
  String get transcriptContinue => '계속하기';

  @override
  String get transcriptBusy => '다른 녹음을 받아쓰는 중입니다.';

  @override
  String get transcriptProblemMissing =>
      '녹음이 이 휴대전화에 더 이상 없습니다. 글은 그대로 남아 있습니다.';

  @override
  String get transcriptProblemNoSound => '이 파일에는 소리가 없습니다.';

  @override
  String get transcriptProblemUnsupported => '이 휴대전화는 이런 오디오 파일을 읽을 수 없습니다.';

  @override
  String get transcriptProblemTooLong => '녹음은 최대 4시간까지 가능합니다.';

  @override
  String get transcriptProblemBroken => '이 오디오 파일은 손상되었습니다.';

  @override
  String get transcriptProblemNoSpeech => '이 녹음에서 말소리를 찾지 못했습니다.';

  @override
  String get transcriptProblemNoModel => '음성 모델이 이 휴대전화에 없습니다.';

  @override
  String get transcriptProblemReplyRunning => '채팅 답변이 끝난 뒤 계속하세요.';

  @override
  String get transcriptProblemLowMemory =>
      '이 음성 모델을 쓰기에 남은 메모리가 부족합니다. 다른 앱을 닫거나 더 작은 모델을 고르세요.';

  @override
  String get transcriptProblemEngine => '음성 모델에 오류가 났습니다. 지금까지 읽은 내용은 유지됩니다.';

  @override
  String get transcriptNotUnderstood => '알아듣지 못함';

  @override
  String get transcriptSpeakerChange => '말하는 사람 바뀜(추측)';

  @override
  String get transcriptGuessSpeakers => '말하는 사람 바뀜 추측';

  @override
  String get transcriptHideSpeakers => '말하는 사람 바뀜 숨기기';

  @override
  String get transcriptSearch => '글에서 검색';

  @override
  String get transcriptEdit => '글 편집';

  @override
  String get transcriptEditDone => '편집 마치기';

  @override
  String get transcriptMore => '더보기';

  @override
  String get transcriptCopy => '복사';

  @override
  String get transcriptCopied => '복사됨';

  @override
  String get transcriptShare => '공유';

  @override
  String get transcriptSaveFile => '파일로 저장';

  @override
  String get transcriptFormatText => '텍스트';

  @override
  String get transcriptFormatSubtitles => '자막(SRT)';

  @override
  String get transcriptAgain => '다시 받아쓰기';

  @override
  String get transcriptAgainMessage => '글을 다시 쓰며 편집한 내용은 사라집니다.';

  @override
  String get transcriptDelete => '삭제';

  @override
  String get transcriptDeleteMessage => '글과 녹음이 이 휴대전화에서 삭제됩니다.';

  @override
  String get transcriptDeleteKnowledge => '지식 베이스에서도 삭제할까요?';

  @override
  String get transcriptKeep => '유지';

  @override
  String get transcriptNotes => '메모';

  @override
  String get transcriptNotesCreate => '메모 만들기';

  @override
  String get transcriptNotesAgain => '메모 다시 쓰기';

  @override
  String get transcriptNotesActions => '할 일';

  @override
  String transcriptNotesPart(int part, int parts) {
    return '메모 쓰는 중 $part/$parts';
  }

  @override
  String get transcriptNotesFailed => '메모를 쓰지 못했습니다.';

  @override
  String get transcriptNotesNoModel => '먼저 채팅 모델을 고르세요.';

  @override
  String transcriptNotesRemote(String model) {
    return '글을 $model(으)로 보낼까요?';
  }

  @override
  String get transcriptNotesRemoteMessage =>
      '이 모델은 이 휴대전화에서 실행되지 않습니다. 받아쓴 글 전체가 밖으로 나갑니다.';

  @override
  String get transcriptNotesSend => '보내기';

  @override
  String get transcriptKnowledgeAdd => '지식에 추가';

  @override
  String get transcriptKnowledgeUpdate => '지식에서 업데이트';

  @override
  String get transcriptKnowledgeAdded => '지식 베이스에 추가됨';

  @override
  String get transcriptBack10 => '10초 뒤로';

  @override
  String get transcriptForward10 => '10초 앞으로';

  @override
  String transcriptOpenAt(String time) {
    return '$time부터 녹음 열기';
  }

  @override
  String get transcriptSave => '저장';

  @override
  String get computersTitle => '컴퓨터';

  @override
  String get computersEmpty => '아직 컴퓨터가 없습니다';

  @override
  String get computersEmptyHint =>
      '컴퓨터에서 “blorple share-models”를 실행하고 코드를 스캔하세요';

  @override
  String get computersScan => '코드 스캔';

  @override
  String get computersPaste => '링크 붙여넣기';

  @override
  String get computersFind => '이 네트워크에서 찾기';

  @override
  String get computersStop => '중지';

  @override
  String get computersFound => '이 네트워크';

  @override
  String get computersNoneFound => '모델 서버를 찾지 못했습니다';

  @override
  String get computersConnected => '연결됨';

  @override
  String get computersUnreachable => '연결할 수 없음';

  @override
  String get computersPairAgain => '다시 페어링';

  @override
  String get computersPair => '페어링';

  @override
  String get computersPaired => '페어링됨';

  @override
  String get computersNoCode => '이 사진에 QR 코드가 없습니다';

  @override
  String get computersWrongCode => '컴퓨터용 코드가 아닙니다';

  @override
  String get computersOtherCode => '다른 컴퓨터의 코드입니다';

  @override
  String get computersLink => '링크';

  @override
  String computersEncrypted(String fingerprint) {
    return '암호화됨 · $fingerprint';
  }

  @override
  String get computersNotEncrypted => '암호화되지 않음: 이 네트워크의 다른 사람이 메시지를 읽을 수 있습니다';

  @override
  String computersModelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '모델 $count개',
      zero: '모델 없음',
    );
    return '$_temp0';
  }

  @override
  String get computersName => '이름';

  @override
  String get computersFallback => '응답하지 않으면';

  @override
  String get computersFallbackNone => '메시지 표시';

  @override
  String get computersVision => '이미지 입력 지원';

  @override
  String get computersTools => '도구 지원';

  @override
  String get computersRemove => '삭제';

  @override
  String computersRemoveTitle(String name) {
    return '$name을(를) 삭제할까요?';
  }

  @override
  String get computersRemoveBody => '이 휴대전화에서 키가 삭제됩니다. 다시 사용하려면 다시 페어링하세요.';

  @override
  String computersAnsweredHere(String computer, String model) {
    return '$computer을(를) 사용할 수 없어 이 휴대전화의 $model이(가) 답했습니다.';
  }

  @override
  String get computersConnect => '연결';

  @override
  String get computersRefused => '거부되었습니다. 이 컴퓨터에서 새 코드를 받으세요.';

  @override
  String get computersRetry => '다시 시도';

  @override
  String get settingsCopy => '복사';

  @override
  String get settingsNone => '없음';

  @override
  String settingsErrorPrefix(String error) {
    return '오류: $error';
  }

  @override
  String get settingsProvidersTitle => '공급자';

  @override
  String get settingsProvidersAddTooltip => '공급자 추가';

  @override
  String get settingsProvidersRefreshTooltip => '공급자 새로고침';

  @override
  String get settingsProvidersInvalidUrl => '올바른 HTTP 또는 HTTPS URL을 입력하세요.';

  @override
  String get settingsProvidersRemoteWarningTitle => '원격 엔드포인트 경고';

  @override
  String settingsProvidersRemoteWarningBody(String url) {
    return '채팅 메시지와 프롬프트가 $url(으)로 전송됩니다. 이 서버를 신뢰하는 경우에만 계속하세요.';
  }

  @override
  String get settingsProvidersTrustAndSave => '신뢰하고 저장';

  @override
  String settingsProvidersOllamaUpdated(String url) {
    return 'Ollama 엔드포인트가 $url(으)로 업데이트되었습니다';
  }

  @override
  String get settingsProvidersAddOpenAiCompatible => 'OpenAI 호환 공급자 추가';

  @override
  String get settingsProvidersEditProvider => '공급자 편집';

  @override
  String get settingsProvidersNameLabel => '공급자 이름';

  @override
  String get settingsProvidersBaseUrlLabel => '기본 URL';

  @override
  String get settingsProvidersApiKeyOptional => 'API 키 (선택)';

  @override
  String get settingsProvidersModelIdLabel => '모델 ID';

  @override
  String get settingsProvidersContextLengthOptional => '컨텍스트 길이 (선택)';

  @override
  String get settingsProvidersCustomHeadersOptional => '사용자 지정 헤더 (JSON, 선택)';

  @override
  String get settingsProvidersStreaming => '스트리밍';

  @override
  String get settingsProvidersTestAndSave => '테스트 후 저장';

  @override
  String get settingsProvidersRequiredFieldsError =>
      '이름, HTTP(S) 기본 URL, 모델 ID는 필수입니다.';

  @override
  String get settingsProvidersContextMinError => '컨텍스트 길이는 512 이상이어야 합니다.';

  @override
  String get settingsProvidersConfirmTransferTitle => '원격 데이터 전송 확인';

  @override
  String settingsProvidersConfirmTransferBody(String host) {
    return '프롬프트, 첨부 파일, 모델 매개변수가 $host(으)로 전송될 수 있습니다. 이 운영자를 신뢰하는 경우에만 계속하세요.';
  }

  @override
  String get settingsProvidersTrustAndTest => '신뢰하고 테스트';

  @override
  String settingsProvidersModelNotReported(String modelId) {
    return '엔드포인트가 모델 $modelId을(를) 보고하지 않았습니다.';
  }

  @override
  String settingsProvidersValidationFailed(String error) {
    return '공급자 검증 실패: $error';
  }

  @override
  String get settingsProvidersInvalidPort => '올바른 TCP 포트(0-65535)를 입력하세요.';

  @override
  String get settingsProvidersExposeApiTitle => '로컬 네트워크에 API를 노출할까요?';

  @override
  String get settingsProvidersExposeApiBody =>
      '이 네트워크의 다른 기기가 암호화되지 않은 HTTP로 이 포트에서 Blorple에 접근할 수 있습니다. 신뢰하는 네트워크에서만 사용하고 API 키를 비공개로 유지하세요.';

  @override
  String get settingsProvidersExposeWithKey => 'API 키로 노출';

  @override
  String settingsProvidersLocalApiStartFailed(String error) {
    return '로컬 API 서버를 시작할 수 없습니다: $error';
  }

  @override
  String settingsProvidersAgentFolderTitle(String agent) {
    return '$agent 폴더';
  }

  @override
  String get settingsProvidersWorkingFolderLabel => '작업 폴더';

  @override
  String settingsProvidersNoModelsReported(String agent) {
    return '$agent에서 아직 보고된 모델이 없습니다.';
  }

  @override
  String settingsProvidersConnectedCount(int count) {
    return '연결됨 ($count)';
  }

  @override
  String settingsProvidersNotConnectedCount(int count) {
    return '연결 안 됨 ($count)';
  }

  @override
  String get settingsProvidersCodingAgents => '코딩 에이전트';

  @override
  String get settingsProvidersLoadingAgents => '코딩 에이전트 불러오는 중';

  @override
  String get settingsProvidersOpenAiCompatible => 'OpenAI 호환';

  @override
  String get settingsProvidersDeleteTooltip => '공급자 삭제';

  @override
  String get settingsProvidersConnectBridge => '브릿지 연결';

  @override
  String get settingsProvidersLocalApiSection => 'OpenAI 호환 로컬 API';

  @override
  String get settingsProvidersOnDevice => '기기 내';

  @override
  String get settingsProvidersNetworkHost => '네트워크 호스트';

  @override
  String get settingsProvidersDisconnected => '연결 끊김';

  @override
  String get settingsProvidersModelStore => '모델 스토어';

  @override
  String get settingsProvidersRetryConnection => '연결 다시 시도';

  @override
  String get settingsProvidersNoOllamaModels => 'Ollama 모델을 찾을 수 없습니다.';

  @override
  String get settingsProvidersModelSettingsTooltip => '모델 설정';

  @override
  String get settingsProvidersDeleteModelTooltip => '모델 삭제';

  @override
  String get connectedApps => '연결된 앱';

  @override
  String connectedAppRemove(String app) {
    return '$app 제거';
  }

  @override
  String get settingsProvidersLocalApiServer => '로컬 API 서버';

  @override
  String get settingsProvidersPortLabel => '포트';

  @override
  String get settingsProvidersLocalhostOnly => '로컬호스트만 허용';

  @override
  String get settingsProvidersAllowedOrigins => '허용된 브라우저 출처';

  @override
  String get settingsProvidersServerApiKey => '서버 API 키';

  @override
  String get settingsProvidersApiKeyCopied => 'API 키가 복사되었습니다';

  @override
  String get settingsProvidersModelAuto => '자동';

  @override
  String get settingsProvidersSyncModelsTooltip => '백엔드에서 모델 동기화';

  @override
  String get settingsProvidersFolderLabel => '폴더';

  @override
  String get settingsProvidersReasoningEffort => '추론 수준';

  @override
  String get settingsProvidersBridgeOffline => '브릿지 오프라인';

  @override
  String get settingsProvidersNotInstalled => '설치되지 않음';

  @override
  String get settingsProvidersSetup => '설정';

  @override
  String get settingsProvidersChatGptSignedIn => '로그인됨 · ChatGPT 플랜 사용 중';

  @override
  String settingsProvidersChatGptSignInFailed(String error) {
    return 'ChatGPT 로그인 실패: $error';
  }

  @override
  String get settingsProvidersChatGptSignedOut => 'ChatGPT에서 로그아웃했습니다';

  @override
  String get settingsProvidersSignedIn => '로그인됨';

  @override
  String settingsProvidersReasoningLevels(String levels) {
    return '추론: $levels';
  }

  @override
  String get settingsPromptsTemplatesTitle => '프롬프트 및 템플릿';

  @override
  String get settingsManageAiPersonas => 'AI 페르소나 관리';

  @override
  String get settingsManageAgentSkills => '에이전트 스킬 관리';

  @override
  String get settingsManageSystemPrompts => '시스템 프롬프트 관리';

  @override
  String get settingsMessageTemplates => '메시지 템플릿';

  @override
  String get settingsPromptEnhancer => '프롬프트 개선기';

  @override
  String get settingsEnhancerModel => '개선 모델';

  @override
  String get settingsViewEnhancerPrompt => '개선 프롬프트 보기';

  @override
  String get settingsNoVerifiedModelsAvailable =>
      '사용 가능한 확인된 로컬 모델, Ollama 또는 구성된 원격 모델이 없습니다.';

  @override
  String get settingsNoneDisabled => '없음 (비활성화)';

  @override
  String get settingsEnhancerSystemPromptTitle => '개선기 시스템 프롬프트';

  @override
  String get settingsEnhancerPromptIntro =>
      '이 프롬프트는 AI에게 프롬프트를 개선하는 방법을 지시합니다:';

  @override
  String get settingsEnhancerPromptNote =>
      '이 프롬프트는 최상의 결과를 위해 최적화되어 있습니다. 일관된 개선 품질을 유지하기 위해 편집이 비활성화되어 있습니다.';

  @override
  String get settingsKnowledgeBase => '지식 베이스';

  @override
  String get settingsWebSearchProviders => '웹 검색 공급자';

  @override
  String get settingsChatsDataTitle => '채팅 및 데이터';

  @override
  String get settingsAutoSaveChats => '채팅 자동 저장';

  @override
  String get settingsExportData => '데이터 내보내기';

  @override
  String get settingsImportData => '데이터 가져오기';

  @override
  String get settingsStarredMessages => '별표 표시한 메시지';

  @override
  String get settingsMediaGallery => '미디어 갤러리';

  @override
  String get settingsTagManagement => '태그 관리';

  @override
  String get settingsClearAllHistory => '모든 기록 지우기';

  @override
  String get settingsClearAllHistoryTitle => '모든 기록을 지울까요?';

  @override
  String get settingsClearAllHistoryBody =>
      '모든 로컬 채팅이 영구적으로 삭제됩니다. 이 작업은 되돌릴 수 없습니다.';

  @override
  String get settingsClearPermanently => '영구 삭제';

  @override
  String get settingsHistoryCleared => '기록을 지웠습니다';

  @override
  String get settingsTurnOffAutoUpdatesTitle => '자동 업데이트를 끌까요?';

  @override
  String get settingsTurnOffAutoUpdatesBody =>
      'Blorple가 GitHub의 새 업데이트를 자동으로 감지하지 않습니다. 업데이트를 수동으로 확인해야 합니다.';

  @override
  String get settingsTurnOff => '끄기';

  @override
  String get settingsKeepOn => '계속 켜기';

  @override
  String settingsUpdateCheckError(String error) {
    return '업데이트 확인 오류: $error';
  }

  @override
  String settingsVersion(String version) {
    return '버전 $version';
  }

  @override
  String get settingsLatestVersion => '최신 버전을 사용 중입니다.';

  @override
  String get settingsSystemUpdatesTitle => '시스템 및 업데이트';

  @override
  String get settingsInferenceBenchmark => '추론 벤치마크';

  @override
  String get settingsDiagnostics => '진단';

  @override
  String get settingsUserDisplayProfile => '사용자 표시 프로필';

  @override
  String get settingsActivityHistoryLog => '활동 기록 로그';

  @override
  String get settingsUsageStatistics => '사용 통계';

  @override
  String get settingsDebugErrorLog => '디버그 오류 로그';

  @override
  String get settingsUpdatesSection => '업데이트';

  @override
  String get settingsAutoCheckUpdates => '업데이트 자동 확인';

  @override
  String get settingsCheckUpdatesNow => '지금 업데이트 확인';

  @override
  String get settingsViewReleasesGithub => 'GitHub에서 릴리스 보기';

  @override
  String get settingsBenchmarkTitle => '성능 벤치마크';

  @override
  String get settingsBenchmarkShareTooltip => '벤치마크 결과 공유';

  @override
  String get settingsBenchmarkClearHistoryTooltip => '기록 지우기';

  @override
  String get settingsBenchmarkClearHistoryTitle => '벤치마크 기록을 지울까요?';

  @override
  String get settingsBenchmarkClearHistoryBody => '이전 로컬 성능 기록이 모두 삭제됩니다.';

  @override
  String get settingsBenchmarkTargetModel => '벤치마크 대상 모델';

  @override
  String get settingsBenchmarkNoModels =>
      '다운로드되거나 연결된 모델이 없습니다. 벤치마크를 실행하려면 카탈로그에서 모델을 다운로드하거나 Ollama를 시작하세요.';

  @override
  String settingsBenchmarkRuntimeNote(String backend) {
    return '런타임: $backend. 네트워크 동작은 구성된 엔드포인트 및 엄격한 오프라인 정책을 따릅니다.';
  }

  @override
  String settingsBenchmarkLoadModelsError(String error) {
    return '모델 불러오기 오류: $error';
  }

  @override
  String get settingsBenchmarkScenario => '벤치마크 시나리오';

  @override
  String get settingsBenchmarkQuickTest => '빠른 테스트';

  @override
  String get settingsBenchmarkComplexReasoning => '복합 추론';

  @override
  String get settingsBenchmarkCustomPrompt => '사용자 지정 프롬프트';

  @override
  String get settingsBenchmarkCustomPromptHint => '사용자 지정 테스트 프롬프트 입력...';

  @override
  String get settingsBenchmarkStartTest => '성능 테스트 시작';

  @override
  String get settingsBenchmarkCompare => 'CPU와 GPU 비교';

  @override
  String get settingsBenchmarkProcessorTest => '프로세서';

  @override
  String settingsBenchmarkProcessorDetail(
      String firstWord, String ready, String memory) {
    return '첫 단어 $firstWord초 · 준비 $ready초 · $memory GB';
  }

  @override
  String settingsBenchmarkRanOn(String processor) {
    return '$processor에서 실행됨';
  }

  @override
  String get settingsBenchmarkWrongAnswer => '잘못된 답변';

  @override
  String get settingsBenchmarkDidNotRun => '실행되지 않음';

  @override
  String get settingsBenchmarkSelectModelFirst => '먼저 모델을 선택하거나 다운로드하세요.';

  @override
  String get settingsBenchmarkConnecting => '모델에 연결 중...';

  @override
  String get settingsBenchmarkMeasuringTtft => '테스트 프롬프트 실행 중 (TTFT 측정 중)...';

  @override
  String get settingsBenchmarkGenerating => '토큰 생성 중...';

  @override
  String get settingsBenchmarkCompleted => '완료!';

  @override
  String get settingsBenchmarkLiveSpeed => '실시간 속도';

  @override
  String settingsBenchmarkApproxTokens(int count) {
    return '약 $count토큰';
  }

  @override
  String get settingsBenchmarkApproxLiveTokens => '예상 실시간 토큰';

  @override
  String get settingsBenchmarkElapsedTime => '경과 시간';

  @override
  String get settingsBenchmarkLatestResults => '최근 결과';

  @override
  String get settingsBenchmarkGenerationSpeed => '생성 속도';

  @override
  String get settingsBenchmarkTimeToFirstToken => '첫 토큰까지 시간';

  @override
  String get settingsBenchmarkEstimatedOutput => '추정 출력량';

  @override
  String get settingsBenchmarkMeasuredOutput => '측정된 출력량';

  @override
  String get settingsBenchmarkTotalDuration => '총 소요 시간';

  @override
  String get settingsBenchmarkCopyReport => '호환성 보고서 복사';

  @override
  String get settingsBenchmarkCopyReportNote =>
      '하드웨어 정보와 속도 수치를 클립보드에 복사합니다. 프롬프트나 출력은 포함되지 않으며 업로드되지 않습니다. 원하면 GitHub 보고서에 붙여넣으세요.';

  @override
  String get settingsBenchmarkHistory => '벤치마크 기록';

  @override
  String get settingsBenchmarkNoPastRuns => '이전 실행 기록이 없습니다';

  @override
  String settingsBenchmarkHistoryModel(String model, String promptType) {
    return '모델: $model ($promptType)';
  }

  @override
  String settingsBenchmarkHistoryDate(String date) {
    return '날짜: $date';
  }

  @override
  String settingsBenchmarkHistoryBackend(String backend, String device) {
    return '백엔드: $backend · 기기: $device';
  }

  @override
  String settingsBenchmarkHistoryThermal(
      String backend, String device, String thermal) {
    return '백엔드: $backend · 기기: $device · 발열: $thermal';
  }

  @override
  String get settingsBenchmarkTokenCountEstimated => '토큰 수는 추정치입니다.';

  @override
  String get settingsBenchmarkReportCopied =>
      '보고서가 복사되었습니다. 업로드되지 않았으며, 공유하려면 GitHub 호환성 보고서에 붙여넣으세요.';

  @override
  String settingsBenchmarkReportFailed(String error) {
    return '보고서를 만들 수 없습니다: $error';
  }

  @override
  String get settingsSystem => '시스템';

  @override
  String get settingsFormatCsv => 'CSV (Excel/스프레드시트)';

  @override
  String settingsExportFailed(String error) {
    return '내보내기 실패: $error';
  }

  @override
  String get settingsTopK => 'Top K';

  @override
  String get settingsTopPHint => '핵 샘플링으로 다양성을 조절합니다.';

  @override
  String get settingsActivityTitle => '활동 감사 기록';

  @override
  String get settingsActivityExportTitle => '활동 로그 내보내기';

  @override
  String get settingsActivityFormatJson => 'JSON (원본 데이터)';

  @override
  String get settingsActivityExportCsvSubject => '활동 로그 (CSV)';

  @override
  String get settingsActivityExportJsonSubject => '활동 로그 (JSON)';

  @override
  String get settingsActivityExportShareText => 'Blorple 활동 로그';

  @override
  String get settingsActivityExportTooltip => '로그 내보내기';

  @override
  String get settingsActivityClearTooltip => '로그 지우기';

  @override
  String get settingsActivitySearchHint => '로그 검색...';

  @override
  String get settingsActivityFilterPrompts => '프롬프트';

  @override
  String get settingsActivityEmpty => '아직 활동 로그가 없습니다';

  @override
  String get settingsActivityNoMatches => '일치하는 로그가 없습니다';

  @override
  String get settingsActivityCopied => '로그 세부정보가 클립보드에 복사되었습니다';

  @override
  String get settingsActivityYesterday => '어제';

  @override
  String get settingsActivityClearTitle => '감사 기록을 지울까요?';

  @override
  String get settingsActivityClearBody =>
      '전체 활동 기록이 영구적으로 삭제됩니다. 이 작업은 되돌릴 수 없습니다.';

  @override
  String get settingsPromptLabTitle => '프롬프트 랩';

  @override
  String settingsPromptLabTokensEstimated(int count) {
    return '예상 출력 $count토큰';
  }

  @override
  String settingsPromptLabTokensMeasured(int count) {
    return '측정된 출력 $count토큰';
  }

  @override
  String get settingsPromptLabTokensUnavailable => '출력 토큰 수 확인 불가';

  @override
  String settingsPromptLabRateEstimated(String rate) {
    return '$rate 토큰/초 (예상 토큰 수)';
  }

  @override
  String settingsPromptLabRate(String rate) {
    return '$rate 토큰/초';
  }

  @override
  String get settingsPromptLabSpeedUnavailable => '토큰 속도 확인 불가';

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
    return '모델: $model\n지연 시간: $latencyMs ms\n지표: $tokens · $rate\n적용 매개변수: temperature $temperature, top_p $topP, top_k $topK, max_tokens $maxTokens';
  }

  @override
  String settingsPromptLabFailed(String error) {
    return '실험 실패: $error';
  }

  @override
  String settingsPromptLabLoadError(String error) {
    return '모델을 불러오지 못했습니다: $error';
  }

  @override
  String get settingsPromptLabNoModel => '실행 가능한 모델 없음';

  @override
  String get settingsPromptLabModelHeader => '모델';

  @override
  String get settingsPromptLabSelectModel => '모델 선택';

  @override
  String get settingsPromptLabSystemPrompt => '시스템 프롬프트';

  @override
  String get settingsPromptLabUserPrompt => '사용자 프롬프트 템플릿';

  @override
  String settingsPromptLabTopicHelper(String placeholder) {
    return '아래 변수를 삽입하려면 $placeholder을(를) 사용하세요.';
  }

  @override
  String get settingsPromptLabVariableValue => '변수 값';

  @override
  String get settingsPromptLabTempHint => '값이 높을수록 창의성과 다양성이 커집니다.';

  @override
  String get settingsPromptLabTopKHint => '토큰 선택을 상위 K개 후보로 제한합니다.';

  @override
  String get settingsPromptLabRunning => '실행 중…';

  @override
  String get settingsPromptLabRun => '실험 실행';

  @override
  String get settingsPromptLabOutput => '실험 결과';

  @override
  String get settingsAppearanceTitle => '모양 및 테마';

  @override
  String get settingsAppearanceTheme => '테마';

  @override
  String get settingsAppearanceUserBubbleColor => '사용자 말풍선 색상';

  @override
  String get settingsAppearanceTypographyLayout => '글꼴 및 레이아웃';

  @override
  String get settingsAppearanceFontSize => '글꼴 크기';

  @override
  String get settingsAppearanceBubbleRadius => '말풍선 모서리 반경';

  @override
  String get settingsAppearancePadding => '여백';

  @override
  String get settingsAppearanceBehavior => '동작';

  @override
  String get settingsAppearanceHapticFeedback => '햅틱 피드백';

  @override
  String get settingsAppearanceShowAvatars => '아바타 표시';

  @override
  String get settingsAppearanceAnimatedIcons => '애니메이션 아이콘';

  @override
  String get settingsAppearanceAsciiAnimations => 'ASCII 애니메이션';

  @override
  String get settingsAppearancePreviewUser => '안녕! 새 디자인 어때요?';

  @override
  String get settingsAppearancePreviewAi =>
      '실시간 미리보기가 적용된 깔끔한 Liquid Glass입니다.';

  @override
  String settingsAppearancePresetSemantic(String name) {
    return '$name 프리셋';
  }

  @override
  String get settingsAppearanceLight => '라이트';

  @override
  String get settingsAppearanceDark => '다크';

  @override
  String settingsAppearanceThemeSemantic(String theme) {
    return '$theme 테마';
  }

  @override
  String get settingsPresetOceanMist => '오션 미스트';

  @override
  String get settingsPresetSageStone => '세이지 스톤';

  @override
  String get settingsPresetSandstone => '샌드스톤';

  @override
  String get settingsPresetArcticBlue => '아틱 블루';

  @override
  String get settingsPresetButtercream => '버터크림';

  @override
  String get settingsPresetEucalyptus => '유칼립투스';

  @override
  String get settingsPresetTerracotta => '테라코타';

  @override
  String get settingsPresetWarmLinen => '웜 리넨';

  @override
  String get settingsPresetSeafoam => '시폼';

  @override
  String get settingsPresetSoftGraphite => '소프트 그래파이트';

  @override
  String get settingsBadgeLan => 'LAN';

  @override
  String get settingsBadgeApp => '앱';

  @override
  String get settingsBadgeInternet => '인터넷';

  @override
  String get settingsConnectorsToolsTab => '도구';

  @override
  String get settingsConnectorsAppPermissionsTab => '앱 권한';

  @override
  String get settingsToolsContextDevice => '컨텍스트 및 기기';

  @override
  String get settingsToolsProductivityKnowledge => '생산성 및 지식';

  @override
  String get settingsToolsLocalFolderVault => '로컬 폴더 / 지식 보관함';

  @override
  String get settingsToolsAgentsAutomation => '에이전트 및 자동화';

  @override
  String get settingsToolsLinksLocalNetwork => '링크 및 로컬 네트워크';

  @override
  String get settingsToolsLocalApiLan => '로컬 API / LAN 엔드포인트';

  @override
  String get settingsToolsLoopbackBlocked => '루프백만 허용 · 엄격한 오프라인에 의해 차단됨';

  @override
  String get settingsToolsAlwaysOnTelemetry => '날짜, 시간 및 원격 측정 항상 사용';

  @override
  String settingsToolsTelemetryPreview(
      String date, String time, String battery, String thermal) {
    return '$date · $time · 배터리 $battery% · $thermal';
  }

  @override
  String settingsToolsScopedPersonas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '페르소나 $count개',
    );
    return '$_temp0';
  }

  @override
  String get settingsAppPermsBanner =>
      'Blorple가 휴대전화의 기본 앱을 자동으로 감지합니다. 앱을 눌러 읽기/쓰기 기능을 설정하고 OS 권한을 허용하거나 Android 제한된 설정을 해제하세요.';

  @override
  String get settingsAppPermsDefaultApp => '기본 앱';

  @override
  String settingsAppPermsNotFound(String appType) {
    return '$appType에 해당하는 앱을 찾을 수 없습니다';
  }

  @override
  String get settingsPromptCreated => '프롬프트가 생성되었습니다';

  @override
  String get settingsPromptUpdated => '프롬프트가 업데이트되었습니다';

  @override
  String get settingsPromptDeleteTitle => '프롬프트를 삭제할까요?';

  @override
  String settingsPromptDeleteBody(String title) {
    return '\"$title\"을(를) 삭제할까요?';
  }

  @override
  String get settingsPromptNewTitle => '새 시스템 프롬프트';

  @override
  String get settingsPromptEditTitle => '프롬프트 편집';

  @override
  String get settingsPromptDeleteTooltip => '프롬프트 삭제';

  @override
  String get settingsPromptDetailsHeader => '프롬프트 세부정보';

  @override
  String get settingsPromptTitleHint => '예: Python 전문가, 창의적 작가';

  @override
  String get settingsPromptTitleRequired => '제목을 입력하세요';

  @override
  String get settingsPromptInstructionsHeader => '지침';

  @override
  String get settingsPromptInstructionsSubtitle => 'AI 모델의 페르소나와 규칙을 정의합니다.';

  @override
  String get settingsPromptContentHint => '당신은 도움이 되는 어시스턴트로서...';

  @override
  String get settingsPromptContentRequired => '프롬프트 내용을 입력하세요';

  @override
  String get settingsPrivacyTitle => '개인정보 및 네트워크 센터';

  @override
  String get settingsPrivacyStrictOfflineActive => '엄격한 오프라인 모드 활성';

  @override
  String get settingsPrivacyLocalFirstActive => '로컬 우선 추론 활성';

  @override
  String get settingsPrivacyStrictOffline => '엄격한 오프라인 모드';

  @override
  String get settingsPrivacyExternalSection => '외부 연결 및 서비스';

  @override
  String get settingsPrivacyAutoGithubUpdate => 'GitHub 업데이트 자동 확인';

  @override
  String get settingsPrivacyTurnOffUpdatesBody =>
      'Blorple가 GitHub의 새 릴리스를 자동으로 감지하지 않습니다. 업데이트를 수동으로 확인해야 합니다.';

  @override
  String get settingsPrivacyHfDiscovery => 'Hugging Face 모델 탐색';

  @override
  String get settingsPrivacyWebSearch => '웹 검색';

  @override
  String get settingsPrivacyGithubSkills => 'GitHub 스킬 설치';

  @override
  String get settingsPrivacyBundledFonts => '내장 로컬 글꼴';

  @override
  String get settingsPrivacyOfflineOnly => '오프라인 전용';

  @override
  String get settingsNetworkAuditTitle => '네트워크 감사 로그';

  @override
  String get settingsShare => '공유';

  @override
  String get settingsCopiedToClipboard => '클립보드에 복사되었습니다';

  @override
  String get settingsDiagnosticsCopied => '진단 정보가 복사되었습니다';

  @override
  String get settingsDiagnosticsShareSubject => 'Blorple 진단 정보';

  @override
  String get settingsDiagnosticsClearTitle => '진단 정보를 지울까요?';

  @override
  String get settingsDiagnosticsClearBody => '이 기기에 저장된 모든 턴 진단 정보를 삭제합니다.';

  @override
  String get settingsDiagnosticsCleared => '진단 정보를 지웠습니다';

  @override
  String get settingsDiagnosticsEmpty => '아직 진단 정보가 없습니다';

  @override
  String settingsDiagnosticsTokensInOut(String input, String output) {
    return '입력 $input / 출력 $output';
  }

  @override
  String settingsDiagnosticsMsgCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '메시지 $count개',
    );
    return '$_temp0';
  }

  @override
  String get settingsDiagnosticsDropped => '제외됨';

  @override
  String get settingsDiagnosticsCompacted => '압축됨';

  @override
  String settingsDiagnosticsDroppedCount(int count) {
    return '제외됨 $count';
  }

  @override
  String settingsDiagnosticsCompactedCount(int count) {
    return '압축됨 $count';
  }

  @override
  String settingsDiagnosticsTemplate(String template) {
    return '템플릿 $template';
  }

  @override
  String settingsDiagnosticsThermal(String thermal) {
    return '발열 $thermal';
  }

  @override
  String get settingsNotesDeleteTitle => '메모를 삭제할까요?';

  @override
  String settingsNotesDeleteBody(String title) {
    return '\"$title\"이(가) 이 기기에서 삭제됩니다.';
  }

  @override
  String get settingsNotesEmpty => '아직 메모가 없습니다';

  @override
  String get settingsNotesActionsTooltip => '메모 작업';

  @override
  String get settingsNotesCopied => '메모가 복사되었습니다.';

  @override
  String get settingsNotesCopyText => '텍스트 복사';

  @override
  String get settingsNotesRequiredError => '메모에는 제목과 내용이 모두 필요합니다.';

  @override
  String get settingsNotesEditTitle => '메모 편집';

  @override
  String get settingsPromptsLibraryTitle => '시스템 프롬프트 라이브러리';

  @override
  String get settingsPromptsAddTooltip => '새 프롬프트 추가';

  @override
  String get settingsPromptsEmptyTitle => '저장된 프롬프트가 아직 없습니다';

  @override
  String get settingsPromptsEmptyBody => '사용자 지정 시스템 프롬프트를 만들어\n채팅에서 재사용하세요.';

  @override
  String get settingsPromptsCreateButton => '프롬프트 만들기';

  @override
  String get settingsStrictOfflineShort => '엄격한 오프라인';

  @override
  String get settingsRefresh => '새로고침';

  @override
  String get settingsDocsTitle => '문서';

  @override
  String get settingsDocsTermuxMarkdown =>
      '# Termux 설정 가이드\n\n## Termux란?\nTermux는 루팅 없이 Android 터미널과 Linux 패키지 환경을 제공하는 앱입니다. 별도로 유지 관리되는 고급 앱이며, Blorple는 이를 설치, 업데이트 또는 제어하지 않습니다.\n\n## 공식 출처에서 설치\n\n- [Termux F-Droid 페이지](https://f-droid.org/packages/com.termux/) 또는 [공식 GitHub 릴리스](https://github.com/termux/termux-app/releases)를 이용하세요.\n- 이 가이드의 APK 파일명 대신 최신 릴리스 노트를 따르세요.\n- Termux와 모든 Termux 플러그인은 같은 출처에서 설치하세요. 출처마다 서명 키가 달라 혼합 설치 시 호환되지 않습니다.\n- 최신 패키지 지원을 위해 Android 7 이상이 필요합니다.\n\n## 초기 설정\n\n설치 후 패키지 인덱스를 업데이트하세요:\n\n```bash\npkg update\npkg upgrade\n```\n\n공유 저장소 접근이 필요할 때만 요청하세요:\n\n```bash\ntermux-setup-storage\n```\n\n이 명령은 Termux에 기기 공유 저장소 접근 권한을 부여하며, Blorple를 서버에 연결하는 데만 사용할 때는 필요하지 않습니다.\n\n## 유용한 명령어\n\n- 패키지 설치: `pkg install <package-name>`\n- 패키지 검색: `pkg search <query>`\n- 설치된 패키지 업데이트: `pkg upgrade`\n- 저장 공간 확인: `df -h`\n- 저장소 접속 실패 시 미러 변경: `termux-change-repo`\n\n## 중요 안내\n\nOllama 공식 문서는 macOS, Windows, Linux를 지원 플랫폼으로 안내하며 Android나 Termux는 공식 지원하지 않습니다. 따라서 Termux 빌드는 커뮤니티 또는 실험적 구성이며 명령어와 호환성이 바뀔 수 있습니다. Blorple는 작동하는 HTTP 엔드포인트에 연결할 수 있지만 Termux용 Ollama 빌드를 보증하지는 않습니다.\n\n## 더 알아보기\n\n- [Termux 공식 앱 저장소](https://github.com/termux/termux-app)\n- [Termux 패키지 저장소](https://github.com/termux/termux-packages)\n';

  @override
  String get settingsDocsOllamaMarkdown =>
      '# Ollama 연결\n\n## 지원 호스트 플랫폼\n\nOllama 공식 빠른 시작 가이드는 macOS, Windows, Linux를 지원합니다. 신뢰하는 컴퓨터에 [Ollama 공식 문서](https://docs.ollama.com/quickstart)를 참고해 설치하고 실행한 뒤 설치된 모델 목록을 확인하세요:\n\n```bash\nollama list\n```\n\nBlorple는 선택한 엔드포인트가 실제로 반환하는 모델을 감지합니다. 모델 가용성, 메모리 요구량, 형식 및 기능이 계속 바뀌므로 고정된 추천 카탈로그를 두지 않습니다.\n\n## Blorple 연결하기\n\n1. **설정 > 공급자 > Ollama**를 엽니다.\n2. 기본 URL(보통 `http://HOST_IP:11434`)을 입력합니다.\n3. 채팅을 시작하기 전에 연결 테스트를 진행합니다.\n4. 모델을 새로고침하고 엔드포인트가 반환한 모델을 선택합니다.\n\n`localhost`와 `127.0.0.1`은 Android 기기 자체를 가리킵니다. Ollama가 다른 컴퓨터에서 실행 중이라면 해당 컴퓨터의 사설 LAN 주소를 사용하세요.\n\n## LAN 접근 허용 시 주의사항\n\nOllama는 기본적으로 `127.0.0.1:11434`에 바인딩됩니다. 네트워크 노출 방법은 공식 FAQ의 `OLLAMA_HOST` 항목을 참고하세요. 운영체제 방화벽으로 접근을 제한하고 신뢰하는 네트워크에서만 사용하세요. 암호화되지 않은 HTTP 엔드포인트는 인터넷 환경에서 안전한 인증 경계가 아닙니다.\n\nBlorple는 설정한 엔드포인트로 프롬프트, 대화 컨텍스트 및 요청된 임베딩 텍스트를 전송합니다. 이 요청들은 앱의 네트워크 감사 로그에 표시됩니다. **엄격한 오프라인 모드는 사설 LAN 호스트를 포함한 모든 비루프백 Ollama 엔드포인트를 차단합니다.**\n\n## 모델 및 리소스 안내\n\n- `ollama list`로 설치된 모델을 확인하고, 최신 Ollama 문서에 따라 모델을 추가하거나 제거하세요.\n- 모델 크기만으로 원활한 실행 여부를 판단할 수 없습니다. 컨텍스트 길이, 양자화, 사용 가능한 RAM, 백엔드 지원, 발열 제한이 모두 영향을 줍니다.\n- 호스트 사양에 맞는 작은 양자화 모델부터 시작해 직접 품질과 지연 시간을 확인해 보세요.\n- Ollama는 클라우드 기능을 제공할 수 있습니다. 완전 로컬 호스트가 필요하다면 최신 개인정보 및 로컬 전용 설정을 확인하세요.\n\n## 문제 해결\n\n- 호스트에서 Ollama가 실행 중인지 확인하세요.\n- 휴대전화와 호스트가 선택한 네트워크에서 서로 통신할 수 있는지 확인하세요.\n- 호스트 방화벽과 바인드 주소를 확인하세요.\n- 다른 기기에서 실행 중인 서버에 `localhost`를 사용하지 마세요.\n- 엄격한 오프라인 모드와 네트워크 감사 로그를 확인하고, 연결 내용을 이해하지 못한 상태에서 끄지 마세요.\n\n## 더 알아보기\n\n- [Ollama 빠른 시작](https://docs.ollama.com/quickstart)\n- [Ollama API 참조](https://docs.ollama.com/api/introduction)\n- [Ollama 네트워킹 FAQ](https://docs.ollama.com/faq)\n';

  @override
  String settingsStatsLoadError(String error) {
    return '통계 불러오기 오류: $error';
  }

  @override
  String get settingsStatsTotalChats => '전체 채팅';

  @override
  String get settingsStatsMessages => '메시지';

  @override
  String get settingsStatsThisWeek => '이번 주';

  @override
  String get settingsStatsNever => '없음';

  @override
  String get settingsStatsLastActivity => '최근 활동';

  @override
  String get settingsStatsLastActiveSession => '마지막 활성 세션';

  @override
  String get settingsStatsModelPreference => '모델 선호도';

  @override
  String get settingsStatsNoModelUsage => '아직 모델 사용 데이터가 없습니다.';

  @override
  String get settingsNetworkAuditEmpty => '이 세션에서 기록된 외부 연결이 없습니다.';

  @override
  String get settingsNetworkAuditPurposePaired => '페어링된 컴퓨터';

  @override
  String get settingsNetworkAuditPurposeDiscovery => '컴퓨터 찾는 중';

  @override
  String get settingsStateOn => '켜짐';

  @override
  String get settingsStateOff => '꺼짐';

  @override
  String get settingsStateActive => '활성';

  @override
  String get settingsLoadingEllipsis => '불러오는 중…';

  @override
  String get settingsChange => '변경';

  @override
  String get settingsOptionalLower => '선택';

  @override
  String get settingsMcpServerUrlLabel => '서버 URL';

  @override
  String settingsWebSearchPaused(String reason) {
    return '일시 중지 · $reason';
  }

  @override
  String get settingsWebSearchCoolingDown => '대기 중';

  @override
  String get settingsWebSearchKeySaved => '키 저장됨';

  @override
  String get settingsWebSearchAddYourKey => '키 추가';

  @override
  String get settingsWebSearchServerSet => '서버 설정됨';

  @override
  String get settingsWebSearchAddYourServer => '서버 추가';

  @override
  String get settingsWebSearchReadyKeySaved => '준비됨 · 키 저장됨';

  @override
  String get settingsWebSearchReadyNoKey => '준비됨 · 키 불필요';

  @override
  String get settingsWebSearchSectionTitle => '웹 검색 및 리서치';

  @override
  String get settingsWebSearchActiveSearch => '활성 검색';

  @override
  String settingsWebSearchAutoFirst(String provider) {
    return '자동 · $provider 우선';
  }

  @override
  String get settingsWebSearchNothingSetUp => '아직 설정된 항목 없음';

  @override
  String get settingsWebSearchBehaviour => '검색 동작';

  @override
  String get settingsWebSearchGroupFree => '무료 및 자체 호스팅';

  @override
  String get settingsWebSearchGroupAi => 'AI 검색 · 내 키';

  @override
  String get settingsWebSearchGroupGoogle => 'Google 검색 결과 및 그라운딩 · 내 키';

  @override
  String get settingsWebSearchNativeGrounding => '모델 자체 웹 검색';

  @override
  String get settingsWebSearchGroupEnterprise => '엔터프라이즈 · 내 키';

  @override
  String get settingsWebSearchGroupReaders => '페이지 리더';

  @override
  String get settingsWebSearchGroupMcp => 'MCP 서버';

  @override
  String get settingsWebSearchAddMcpServer => 'MCP 검색 서버 추가';

  @override
  String settingsWebSearchReadError(String error) {
    return '웹 검색 설정을 읽을 수 없습니다: $error';
  }

  @override
  String settingsWebSearchProviderSaved(String name) {
    return '$name 저장됨';
  }

  @override
  String settingsWebSearchTestReaderOk(int count) {
    return '테스트 페이지 읽기 완료: $count자.';
  }

  @override
  String get settingsWebSearchTestNoResults => '연결되었지만 결과가 반환되지 않았습니다.';

  @override
  String settingsWebSearchTestResults(int count, int ms, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$ms ms 만에 결과 $count개 · $title',
    );
    return '$_temp0';
  }

  @override
  String get settingsWebSearchPageReader => '페이지 리더';

  @override
  String get settingsWebSearchUseForPages => '페이지 읽기에 사용';

  @override
  String get settingsWebSearchUseForSearch => '웹 검색에 사용';

  @override
  String get settingsWebSearchServerAddress => '서버 주소';

  @override
  String get settingsWebSearchSearxngHelp =>
      '비워 두면 http://localhost:8080을 사용합니다. 서버 설정에서 JSON 출력이 켜져 있어야 합니다.';

  @override
  String get settingsWebSearchCrawl4aiHelp =>
      'Crawl4AI Docker 서버(기본 포트 11235).';

  @override
  String settingsWebSearchKeySavedHint(String suffix) {
    return '저장됨 ••••$suffix · 입력하여 교체';
  }

  @override
  String get settingsWebSearchShowKey => '키 보기';

  @override
  String get settingsWebSearchHideKey => '키 숨기기';

  @override
  String settingsWebSearchKeyStorageNote(String host) {
    return '이 휴대전화의 보안 저장소에 저장되며 $host(으)로만 전송됩니다.';
  }

  @override
  String get settingsWebSearchSerpZoneLabel => 'SERP 영역 이름';

  @override
  String get settingsWebSearchProjectIdLabel => '프로젝트 ID (선택)';

  @override
  String get settingsWebSearchTesting => '테스트 중…';

  @override
  String get settingsWebSearchTest => '테스트';

  @override
  String get settingsWebSearchUseAsActive => '활성 검색으로 사용';

  @override
  String get settingsWebSearchAddKeyToUse => '이 검색을 사용하려면 키를 추가하세요';

  @override
  String get settingsWebSearchGetKey => '키 받기';

  @override
  String get settingsWebSearchDocs => '문서';

  @override
  String get settingsWebSearchRemoveKey => '키 제거';

  @override
  String get settingsWebSearchOrderFreeOnly => '무료만';

  @override
  String get settingsWebSearchOrderKeysFirst => '키 우선';

  @override
  String get settingsWebSearchOrderAutoDesc =>
      '활성 검색을 먼저 사용하고, 그다음 내 키, 자체 서버, 무료 대체 서비스 순으로 사용합니다.';

  @override
  String get settingsWebSearchOrderFreeDesc =>
      '자체 서버와 키가 필요 없는 서비스만 사용합니다. 키는 사용하지 않습니다.';

  @override
  String get settingsWebSearchOrderKeysDesc =>
      '무료 서비스보다 키가 등록된 모든 공급자를 먼저 사용합니다.';

  @override
  String get settingsWebSearchReadPages => '결과 페이지 읽기';

  @override
  String get settingsWebSearchOnePage => '1페이지';

  @override
  String get settingsWebSearchFreeFallbacks => '무료 대체 서비스';

  @override
  String get settingsWebSearchBudgetPerTurn => '턴당 검색 횟수 한도';

  @override
  String get settingsWebSearchOneCall => '1회';

  @override
  String get settingsWebSearchAllowlistLabel => '페이지 리더 허용 도메인 (선택)';

  @override
  String get settingsWebSearchAllowlistHint =>
      'wikipedia.org, docs.flutter.dev (비움 = 모두 허용)';

  @override
  String get settingsWebSearchRegionLabel => '지역 (선택)';

  @override
  String get settingsWebSearchTryIt => '테스트해 보기';

  @override
  String get settingsWebSearchTestQueryLabel => '테스트 검색';

  @override
  String get settingsWebSearchSearching => '검색 중…';

  @override
  String get settingsWebSearchRunTest => '테스트 검색 실행';

  @override
  String get settingsWebSearchNoResults => '결과가 없습니다.';

  @override
  String settingsWebSearchTestAnswered(int count, String provider) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$provider에서 결과 $count개를 반환했습니다.',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpFound(int count, String tool) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '연결됨 · 도구 $count개 · \"$tool\" 찾음.',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpMissing(String tool, String tools) {
    return '연결되었지만 \"$tool\" 도구가 없습니다. 도구: $tools';
  }

  @override
  String get settingsWebSearchAddMcpTitle => 'MCP 서버 추가';

  @override
  String get settingsWebSearchMcpServer => 'MCP 서버';

  @override
  String get settingsWebSearchToolNameLabel => '검색 도구 이름';

  @override
  String get settingsWebSearchAccessTokenLabel => '액세스 토큰 (선택)';

  @override
  String settingsWebSearchSentAsHint(String header) {
    return '$header(으)로 전송';
  }

  @override
  String get settingsWebSearchQueryArgLabel => '쿼리 인수';

  @override
  String get settingsWebSearchCountArgLabel => '개수 인수';

  @override
  String get settingsWebSearchTokenHeaderLabel => '토큰 헤더 이름';

  @override
  String get settingsWebSearchChecking => '확인 중…';

  @override
  String get settingsWebSearchCheck => '확인';

  @override
  String get settingsWebSearchRemoveServer => '서버 제거';

  @override
  String settingsWebSearchPickerYourKey(String tier) {
    return '내 키 · $tier';
  }

  @override
  String get settingsWebSearchPickerFree => '무료 · 키 불필요';

  @override
  String get settingsWebSearchTitle => '웹 검색';

  @override
  String get settingsWebSearchOffTitle => '웹 검색이 꺼져 있습니다';

  @override
  String get settingsWebSearchOpenPrivacy => '개인정보 및 네트워크 열기';

  @override
  String get settingsWebSearchNoneSetUpTitle => '아직 설정된 웹 검색이 없습니다';

  @override
  String get settingsWebSearchNoneSetUpEmpty =>
      '모델이 검색할 수 있도록 아래에서 공급자를 설정하세요.';

  @override
  String get settingsWebSearchNoneSetUpPick =>
      '아래에서 선택하세요. 무료 옵션은 바로 사용할 수 있으며, 키를 추가하면 더 나은 결과를 얻을 수 있습니다.';

  @override
  String get settingsWebSearchSetUpAnother => '다른 공급자 설정';

  @override
  String get settingsWebSearchAddKeyShort => '키 추가';

  @override
  String get settingsWebSearchAddServerShort => '서버 추가';

  @override
  String get settingsWebSearchUseWebSearch => '웹 검색 사용';

  @override
  String get settingsWebSearchAllConnectors => '모든 커넥터';

  @override
  String get settingsToolPolicyAutoRun => '자동 실행';

  @override
  String get settingsAppConnCapabilities => '기능';

  @override
  String get settingsAppConnDefaultPolicy => '기본 실행 정책';

  @override
  String get settingsAppConnConfirmCard => '확인 카드';

  @override
  String get settingsAppConnRequesting => '요청 중...';

  @override
  String get settingsAppConnGrantPermission => '권한 허용';

  @override
  String get settingsAppConnAndroidAppInfo => 'Android 앱 정보';

  @override
  String get settingsAppConnRestrictedTitle => 'Android 제한된 설정 (사이드로드 APK)';

  @override
  String get settingsAppConnRestrictedSteps =>
      '1. 아래 \"앱 정보 열기\"를 누르세요\n2. ⋮ 메뉴를 누르세요 (HyperOS/MIUI에서는 맨 아래로 스크롤)\n3. \"제한된 설정 허용\"을 누른 뒤 여기로 돌아오세요';

  @override
  String get settingsAppConnOpenAppInfo => '앱 정보 열기';

  @override
  String get settingsCapCalendarReadTitle => '일정 읽기';

  @override
  String get settingsCapCalendarReadSub => '오프라인으로 다가오는 캘린더 일정을 조회합니다';

  @override
  String get settingsCapCalendarWriteTitle => '일정 만들기 및 편집';

  @override
  String get settingsCapCalendarWriteSub => '확인 후 일정을 추가합니다';

  @override
  String get settingsCapSmsDraftTitle => 'SMS 앱으로 초안 작성 (권한 불필요)';

  @override
  String get settingsCapSmsDraftSub => '초안이 채워진 상태로 메시지 앱을 엽니다';

  @override
  String get settingsCapSmsReadTitle => 'SMS 직접 읽기 (선택)';

  @override
  String get settingsCapSmsReadSub => '최근 받은 문자 5건을 읽습니다 (READ_SMS 필요)';

  @override
  String get settingsCapSmsSendTitle => 'SMS 직접 전송 (선택)';

  @override
  String get settingsCapSmsSendSub => '인라인 확인 후 전송합니다 (SEND_SMS 필요)';

  @override
  String get settingsCapClockAlarmTitle => '알람 설정';

  @override
  String get settingsCapClockAlarmSub => '알람 정보가 입력된 상태로 시계 앱을 엽니다';

  @override
  String get settingsCapClockTimerTitle => '타이머 설정';

  @override
  String get settingsCapClockTimerSub => '카운트다운 타이머가 준비된 상태로 시계 앱을 엽니다';

  @override
  String get settingsCapContactsReadTitle => '연락처 검색';

  @override
  String get settingsCapContactsReadSub => '일치하는 연락처를 최대 5명까지 읽기 전용으로 조회합니다';

  @override
  String get settingsCapEmailDraftTitle => '이메일 초안 작성';

  @override
  String get settingsCapEmailDraftSub => '이메일 앱을 열며 자동으로 발송하지 않습니다';

  @override
  String get settingsCapMapsSearchTitle => '지도 검색';

  @override
  String get settingsCapMapsSearchSub => '장소나 주소로 지도 앱을 엽니다';

  @override
  String get settingsCapPhoneDialTitle => '전화 앱 열기';

  @override
  String get settingsCapPhoneDialSub => '전화를 걸지 않고 번호만 입력합니다';

  @override
  String get settingsCapRemindersTitle => '로컬 알림 예약';

  @override
  String get settingsCapRemindersSub => '오프라인 리마인더 알림을 생성합니다';

  @override
  String get settingsMcpNameOptional => '이름 (선택)';

  @override
  String get settingsMcpBearerTokenOptional => 'Bearer 토큰 (선택)';

  @override
  String get settingsMcpBearerTokenHint => 'Bearer 토큰';

  @override
  String get settingsMcpToolServersTitle => 'MCP 도구 서버';

  @override
  String get settingsMcpDiscoveredZero => '연결되었지만 이 서버에서 제공하는 도구가 없습니다.';

  @override
  String settingsMcpDiscoveredTools(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '사용 가능한 도구 $count개를 찾았습니다.',
    );
    return '$_temp0';
  }

  @override
  String get settingsMcpConnectTitle => 'MCP 서버 연결';

  @override
  String get settingsMcpEditTitle => 'MCP 서버 편집';

  @override
  String get settingsMcpSaveServer => '서버 저장';

  @override
  String get settingsMcpServerNameLabel => '서버 이름';

  @override
  String get settingsMcpServerUrlLanLabel => '서버 URL (HTTPS 또는 LAN)';

  @override
  String get settingsMcpAuthTokenOptional => '인증 토큰 (선택, 안전하게 저장됨)';

  @override
  String get settingsMcpAuthTokenHint => 'Bearer 토큰 또는 API 키';

  @override
  String get settingsMcpTransportHeader => '전송 방식';

  @override
  String get settingsMcpAuthHeaderLabel => '인증 헤더';

  @override
  String get settingsMcpDiscoveringTools => '도구 탐색 중…';

  @override
  String get settingsMcpTestDiscoverTools => '테스트 및 도구 탐색';

  @override
  String settingsMcpDiscoveredToolsHeader(int count) {
    return '발견된 도구 ($count)';
  }

  @override
  String get settingsMcpTokenSecurityNote =>
      '토큰은 기기의 보안 저장소에 암호화되어 저장되며 위 URL 외에는 절대 외부로 전송되지 않습니다.';

  @override
  String get settingsExportPasswordError => '비밀번호가 일치하고 8자 이상이어야 합니다.';

  @override
  String get settingsExportShareText => 'Blorple 내보내기';

  @override
  String get settingsExportSelectedTitle => '선택 항목 내보내기';

  @override
  String settingsExportingChatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '채팅 $count개 내보내는 중',
    );
    return '$_temp0';
  }

  @override
  String get settingsExportFormatLabel => '형식';

  @override
  String get settingsExportContentHeader => '내용';

  @override
  String get settingsExportChats => '채팅 내보내기';

  @override
  String get settingsExportPrompts => '프롬프트 내보내기';

  @override
  String get settingsExportSettings => '설정 내보내기';

  @override
  String get settingsExportSelectOneError => '내보낼 항목을 하나 이상 선택하세요.';

  @override
  String get settingsExportBackupPassword => '백업 비밀번호';

  @override
  String get settingsExportPasswordHelper => '8자 이상 입력하세요. 이 비밀번호는 복구할 수 없습니다.';

  @override
  String get settingsExportConfirmPassword => '비밀번호 확인';

  @override
  String get settingsExportCsvInfo =>
      '스프레드시트에 적합한 모든 채팅 요약(ID, 제목, 모델, 날짜)을 내보냅니다.';

  @override
  String get settingsExportReadableInfo => '읽거나 공유하기 좋게 정리된 전체 대화 기록을 내보냅니다.';

  @override
  String get settingsExportButton => '내보내기';

  @override
  String get settingsFormatEncryptedBackup => '암호화 백업 (.pllm)';

  @override
  String get settingsFormatMarkdown => 'Markdown (읽기용)';

  @override
  String get settingsFormatPdf => 'PDF (문서)';

  @override
  String get settingsImportPasswordFirst => '.pllm 파일을 선택하기 전에 백업 비밀번호를 입력하세요.';

  @override
  String get settingsImportInvalidFormat => '올바르지 않은 백업 형식';

  @override
  String settingsImportReadError(String error) {
    return '파일 읽기 오류: $error';
  }

  @override
  String settingsImportSuccessSummary(int chats, int prompts, int settings,
      int personas, int skills, int memories) {
    return '채팅 $chats개, 프롬프트 $prompts개, 설정 $settings개, 페르소나 $personas개, 스킬 $skills개, 메모리 $memories개를 가져왔습니다.';
  }

  @override
  String settingsImportFailed(String error) {
    return '가져오기 실패: $error';
  }

  @override
  String get settingsImportDescription =>
      '암호화된 .pllm 백업을 복원하거나 이전 일반 텍스트 JSON 내보내기 파일을 가져옵니다.';

  @override
  String get settingsImportOverwriteNote =>
      '이 휴대폰의 더 최신 채팅과 메모는 그대로 유지됩니다. 백업 후 삭제한 채팅은 다시 나타납니다. 설정, 페르소나, 프롬프트는 백업에서 가져옵니다.';

  @override
  String get settingsImportPasswordLabel => '.pllm 파일용 백업 비밀번호';

  @override
  String get settingsImportFileFound => '백업 파일을 찾았습니다:';

  @override
  String get settingsImportSystemPrompts => '시스템 프롬프트';

  @override
  String get settingsImportReadyQuestion => '가져올 준비가 되었나요?';

  @override
  String get settingsImportSelectFile => '파일 선택';

  @override
  String get settingsImportButton => '가져오기';

  @override
  String settingsModelSaved(String model) {
    return '$model 설정이 저장되었습니다';
  }

  @override
  String get settingsModelSelectPromptTitle => '시스템 프롬프트 선택';

  @override
  String get settingsModelNoPresets => '프리셋이 없습니다. 설정 > 프롬프트에서 새로 만드세요.';

  @override
  String settingsModelDialogTitle(String model) {
    return '설정: $model';
  }

  @override
  String get settingsModelLoadPreset => '프리셋 불러오기';

  @override
  String get settingsModelPromptHint => '시스템 프롬프트 입력...';

  @override
  String get settingsModelAdvancedParams => '고급 매개변수';

  @override
  String get settingsModelChatGptManagedNote =>
      'ChatGPT 플랜을 사용 중입니다. 샘플링 슬라이더(온도, Top P, Top K)는 ChatGPT 플랜 모델의 경우 OpenAI Responses API에서 자동으로 관리합니다.';

  @override
  String get settingsModelTempHint => '값이 높을수록 출력이 더 무작위적이고 창의적이 됩니다.';

  @override
  String get settingsModelTopKHint => '다음 토큰 선택을 가장 가능성 높은 상위 K개로 제한합니다.';

  @override
  String get settingsToolExecutionPolicy => '실행 정책';

  @override
  String get settingsToolPolicyAskFirst => '먼저 묻기';

  @override
  String get settingsToolPolicyDisabled => '비활성화';

  @override
  String get settingsToolPersonaAccess => '페르소나 접근';

  @override
  String get settingsToolPersonaScopeHint =>
      '작은 로컬 모델의 정확도를 유지하려면 페르소나당 3~5개 도구로 제한하세요.';

  @override
  String get settingsToolAllPersonasNote =>
      '모든 페르소나에서 사용할 수 있습니다. 특정 페르소나로 제한하려면 끄세요.';

  @override
  String get settingsToolNoCustomPersonas => '아직 구성된 사용자 지정 페르소나가 없습니다.';

  @override
  String get settingsToolBadgeAppHandoff => '앱 연동';

  @override
  String get settingsTinyRouterSheetTitle => '빠른 도구 라우터 (270M)';

  @override
  String get settingsTinyRouterUseActive => '현재 채팅 모델 사용';

  @override
  String get settingsTinyRouterNoModels => '설치된 소형 모델이 없습니다.';

  @override
  String get settingsTinyRouterRecommended => '추천';

  @override
  String get settingsTinyRouterSectionTitle => '빠른 도구 라우터';

  @override
  String get settingsStatsWeeklyActivity => '주간 활동';

  @override
  String replyNothingSaved(String service) {
    return '$service에 저장된 내용이 없습니다.';
  }

  @override
  String get replyNothingSavedFolder => '폴더에 저장된 내용이 없습니다.';

  @override
  String get settingsManageProfile => '프로필 관리';

  @override
  String get settingsDefaultUserName => 'Blorple 사용자';

  @override
  String get settingsCustomizeExperience => '내 환경 맞춤 설정';

  @override
  String get settingsThinkingToolsDisplay => '사고 및 도구 표시';

  @override
  String get settingsNotesTitle => '메모';

  @override
  String get settingsAudioSpeech => '오디오 및 음성';

  @override
  String get settingsAllRecordings => '모든 녹음';

  @override
  String get settingsSoonBadge => '출시 예정';

  @override
  String get settingsChatsLocalData => '채팅 및 로컬 데이터';

  @override
  String get settingsSystemTitle => '시스템, 벤치마크 및 업데이트';

  @override
  String get settingsSystemPlayTitle => '시스템 및 벤치마크';

  @override
  String get settingsBuyCoffee => '커피 한 잔 사주기';

  @override
  String get settingsSponsor => '후원하기';

  @override
  String get settingsFaqGuide => 'FAQ 및 설정 가이드';

  @override
  String get settingsReplayOnboarding => '온보딩 다시 보기';

  @override
  String get settingsPrivacyPolicy => '개인정보 처리방침';

  @override
  String get settingsTerms => '서비스 약관';

  @override
  String get settingsAbout => 'Blorple 정보';

  @override
  String get settingsLicenses => '오픈소스 라이선스';

  @override
  String get chatMenuContext => '컨텍스트';

  @override
  String get settingsBadgeOffline => '오프라인';

  @override
  String get modelRetiredTitle => '이 모델은 더 이상 실행되지 않습니다';

  @override
  String get modelRetiredBody => '이전 형식을 사용합니다. 삭제하고 최신 모델을 다운로드하세요.';

  @override
  String get modelRetiredFormat => '이전 형식';

  @override
  String get memoriesTitle => '메모리';

  @override
  String get memoriesAuto => '채팅 내용 기억하기';

  @override
  String get memoriesAdd => '메모리 추가';

  @override
  String get memoriesEmpty => '아직 메모리가 없습니다';

  @override
  String get memoriesFact => '기억할 내용';

  @override
  String get memoriesCategory => '카테고리';

  @override
  String get memoriesAll => '전체';

  @override
  String get memoriesTypeFact => '개인 정보';

  @override
  String get memoriesTypePreference => '선호';

  @override
  String get memoriesTypeProject => '프로젝트';

  @override
  String get memoriesTypePerson => '사람';

  @override
  String get memoriesTypeGoal => '목표';

  @override
  String get memoriesTypeStyle => '글쓰기 스타일';

  @override
  String get memoriesTypeInstruction => '지시';

  @override
  String get memoriesDelete => '삭제';

  @override
  String get compareModelsTitle => '모델 비교';

  @override
  String get compareModelsNeedTwo => '비교하려면 모델을 하나 더 추가하세요';

  @override
  String get compareModelsPrompt => '두 모델에 할 질문';

  @override
  String get compareModelsFirst => '첫 번째 모델';

  @override
  String get compareModelsSecond => '두 번째 모델';

  @override
  String get compareModelsRun => '비교';

  @override
  String get compareModelsUse => '채팅에서 사용';

  @override
  String get compareModelsNoText => '답변 없음';

  @override
  String compareModelsSeconds(String seconds) {
    return '$seconds초';
  }

  @override
  String compareModelsSpeed(String speed) {
    return '$speed 토큰/초';
  }

  @override
  String compareModelsTokens(int count) {
    return '$count 토큰';
  }

  @override
  String compareModelsFailed(String error) {
    return '작동하지 않음: $error';
  }

  @override
  String get phoneControlSetUp => '휴대전화 제어 설정';

  @override
  String get phoneControlStepInstall => '앱 설치';

  @override
  String get phoneControlStepConnect => '모델에 연결';

  @override
  String get phoneControlStepSwitch => 'Android에서 스위치 켜기';

  @override
  String get phoneControlSwitchHelp => '휴대전화 제어가 열리고 위치를 알려 줍니다.';

  @override
  String get phoneControlInstall => '설치';

  @override
  String get phoneControlTurnOn => '켜기';

  @override
  String get phoneControlInstallAllow =>
      'Blorple에서 설치를 허용한 뒤 돌아오세요. 이어서 저절로 진행됩니다.';

  @override
  String get phoneControlInstallFailed => '설치하지 못했습니다. 다시 시도하거나 GitHub에서 받으세요.';

  @override
  String get phoneControlGithub => 'GitHub 열기';

  @override
  String get phoneControlTitle => '휴대전화 제어';

  @override
  String get phoneControlAbout =>
      'GitHub에서 받는 별도의 앱입니다(Android 11 이상). 여기에 있는 모델로 다른 앱에서 작업을 합니다.';

  @override
  String get remindersTitle => '알림';

  @override
  String get remindersEmpty => '알림이 없습니다';

  @override
  String get reminderNew => '새 알림';

  @override
  String get reminderEdit => '알림 수정';

  @override
  String get reminderDate => '날짜';

  @override
  String get reminderDeleteTitle => '알림을 삭제할까요?';

  @override
  String get reminderNeedsTitle => '제목을 입력하세요.';

  @override
  String get reminderPast => '미래 시간을 선택하세요.';

  @override
  String get reminderNotAllowed => '먼저 Android 설정에서 Blorple 알림을 허용하세요.';

  @override
  String get replySettingsPersona => '페르소나 기본값';

  @override
  String get phoneControlOpen => '휴대전화 제어 열기';

  @override
  String get phoneControlConnect => '휴대전화 제어가 모델을 사용해도 되는지 여기에서 한 번 묻습니다.';

  @override
  String get phoneControlRemoveConfirm => '다시 연결할 때까지 모델을 사용할 수 없습니다.';

  @override
  String get composerRequestApproval => '승인 요청';

  @override
  String get composerCustomApproval => '맞춤 승인';

  @override
  String get composerApprovalTooltip => '도구 승인';

  @override
  String get composerWorkInFolder => '폴더에서 작업';

  @override
  String get composerWorkInProject => '프로젝트에서 작업';

  @override
  String get composerRunWithoutAsking => '묻지 않고 실행';

  @override
  String get composerRunWithoutAskingTitle => '도구를 묻지 않고 실행할까요?';

  @override
  String get composerRunWithoutAskingBody =>
      '이 채팅에서는 도구가 먼저 묻지 않고 메모, 파일, 캘린더, 연결된 앱을 변경할 수 있습니다. 링크 열기, 전화 걸기, 메시지 읽기와 보내기는 계속 확인합니다.';

  @override
  String get composerRunWithoutAskingAllow => '허용';

  @override
  String get composerConnectApps => '앱 연결';

  @override
  String get composerReasoning => '추론';

  @override
  String picturesLoadFrom(String host) {
    return '$host의 이미지 불러오기';
  }

  @override
  String get comingSoonBadge => '출시 예정';

  @override
  String get imageStudioSoonTitle => '개발 중';

  @override
  String get imageStudioSoonBody => 'Image Studio는 Blorple의 이후 버전에서 제공됩니다.';
}
