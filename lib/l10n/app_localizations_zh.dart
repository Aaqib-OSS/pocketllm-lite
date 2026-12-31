// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Blorple';

  @override
  String get enableTools => '原生智能代理工具';

  @override
  String get enableRag => '离线知识库 (RAG)';

  @override
  String get temperature => '温度';

  @override
  String get topP => '核采样 (Top P)';

  @override
  String get systemPrompt => '系统提示词';

  @override
  String get cancel => '取消';

  @override
  String get deleteMessage => '删除消息';

  @override
  String get clearChat => '清空对话记录';

  @override
  String get settings => '设置';

  @override
  String get benchmarks => '性能测试';

  @override
  String get history => '历史记录';

  @override
  String get chat => '对话';

  @override
  String get language => '语言';

  @override
  String get languageSystemDefault => '设备语言';

  @override
  String get languageUnreviewed => '翻译尚未审核';

  @override
  String get languageCoverageNote => '目前只有部分界面已完成翻译，未翻译的内容会以英文显示。';

  @override
  String get modelSetupTitle => '获取你的第一个模型';

  @override
  String get chatInputAttachImageTitle => '附加图片';

  @override
  String get chatInputCamera => '相机';

  @override
  String get chatInputGallery => '相册';

  @override
  String get chatInputFileTooLarge => '文件过大，请限制在 200KB 以内。';

  @override
  String chatInputMessageTooLong(int maxLength) {
    return '消息过长，请限制在 $maxLength 个字符以内。';
  }

  @override
  String get chatInputNoImageCapability => '所选模型没有已验证的图片输入能力。';

  @override
  String get chatInputOllamaNotConnectedTitle => 'Ollama 未连接';

  @override
  String get chatInputOllamaNotConnectedBody => '请确保 Ollama 正在运行并已连接。检查设置后重试。';

  @override
  String get chatInputSetupGuide => '设置指南';

  @override
  String get chatInputCannotEnhance => '无法优化提示词：Ollama 未连接';

  @override
  String get chatInputSelectEnhancer => '请先在设置中选择提示词优化模型。';

  @override
  String get chatInputPromptEnhanced => '提示词已优化！';

  @override
  String get chatInputEnhancementFailed => '优化失败，请检查所选模型和运行环境。';

  @override
  String get chatInputTavilyKeyTitle => '需要 Tavily API 密钥';

  @override
  String get chatInputTavilyKeyBody => '网页搜索需要 Tavily API 密钥，请前往设置进行配置。';

  @override
  String get chatInputWebSearchUnavailableTitle => '网页搜索不可用';

  @override
  String get chatInputWebSearchUnavailableBody =>
      '所有网页搜索服务都已关闭。请前往 设置 › 网页搜索 开启免费服务或添加密钥。';

  @override
  String get chatInputAddImage => '添加图片';

  @override
  String get chatInputChooseImageSource => '选择相机或相册中的图片';

  @override
  String get chatInputNoVisionSupport => '不可用：所选模型没有已验证的视觉支持';

  @override
  String get chatInputAttachTextFile => '附加文本文件';

  @override
  String get chatInputUsePromptTemplate => '使用提示词模板';

  @override
  String get chatInputEnhancePrompt => '优化提示词';

  @override
  String get chatInputSelectEnhancerHint => '请先在设置中选择优化模型';

  @override
  String get chatInputEditingMessage => '正在编辑消息';

  @override
  String chatInputAttachedFile(String name) {
    return '已附加文件 $name';
  }

  @override
  String get chatInputHintEnhancing => '正在优化提示词...';

  @override
  String get chatInputHintMessage => '给 Blorple 发送消息...';

  @override
  String get chatInputSelectPersona => '选择角色';

  @override
  String chatInputActivePersona(String name) {
    return '当前角色：$name';
  }

  @override
  String get chatInputMoreActions => '更多消息操作';

  @override
  String get chatInputAddImageTitle => '添加图片';

  @override
  String get chatInputImageNotVerified => '此模型未验证支持图片输入';

  @override
  String get chatInputAttachFile => '附加文件';

  @override
  String get chatInputTemplates => '模板';

  @override
  String get chatInputListening => '正在聆听...';

  @override
  String get chatInputVoiceInput => '语音输入';

  @override
  String get chatInputWebSearchEnabled => '网页搜索已开启';

  @override
  String get chatInputWebSearchDisabled => '网页搜索已关闭';

  @override
  String get chatInputStopGenerating => '停止生成';

  @override
  String get chatInputSendShortcut => '发送 (Ctrl/⌘ + Enter)';

  @override
  String get chatInputAiLimitationsLabel => '关于 AI 的局限性';

  @override
  String get chatInputAiLimitationsTitle => 'AI 的局限性';

  @override
  String get chatInputAiLimitationsBody =>
      'Blorple 可以在你的设备上运行兼容模型，或使用你配置的端点。模型可能会出错或编造事实，重要内容请自行核实。';

  @override
  String get chatInputGotIt => '知道了';

  @override
  String get chatInputAiDisclaimer => 'AI 可能会出错，重要信息请核实。';

  @override
  String get chatInputSelectAiPersona => '选择 AI 角色';

  @override
  String get chatInputManage => '管理';

  @override
  String get chatMenuMoreOptions => '更多选项';

  @override
  String get chatMenuVoice => '语音对话';

  @override
  String get chatMenuMedia => '此对话中的媒体';

  @override
  String get chatMenuAppSettings => '应用设置';

  @override
  String get chatMenuUnload => '从内存中卸载模型';

  @override
  String get chatBodyScrollToBottom => '滚动到底部';

  @override
  String get chatBodyNoModelReady => '暂无可用模型';

  @override
  String get chatBodyDisconnectedBody => '下载设备端模型，或连接 Ollama 或兼容 OpenAI 的服务器。';

  @override
  String get chatBodyGetModel => '获取模型';

  @override
  String get chatBodyConnectServer => '连接服务器';

  @override
  String get chatBodySetupGuide => '设置指南';

  @override
  String get chatBodyRemoteModel => '远程模型';

  @override
  String chatBodyGreetingNamed(String name) {
    return '你好，$name，想聊点什么？';
  }

  @override
  String get chatBodyGreeting => '你好，想聊点什么？';

  @override
  String get chatBodyOnThisPhone => '在此手机上';

  @override
  String get chatBodyYourServer => '你的服务器';

  @override
  String get chatBodyLoadingModel => '*正在加载模型，请稍候...*';

  @override
  String get historySearchHint => '搜索对话...';

  @override
  String historySelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已选择 $count 项',
      one: '已选择 $count 项',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => '对话历史';

  @override
  String get historyCancelSelection => '取消选择';

  @override
  String get historyTagSelected => '为所选对话添加标签';

  @override
  String get historyArchiveSelected => '归档所选对话';

  @override
  String get historyExportSelected => '导出所选对话';

  @override
  String get historyDeleteSelected => '删除所选对话';

  @override
  String get historySearchChats => '搜索对话';

  @override
  String get historyFilterChats => '筛选对话';

  @override
  String get historyArchivedChats => '已归档的对话';

  @override
  String get historyManageChats => '管理对话';

  @override
  String get historyDeselectAll => '取消全选';

  @override
  String get historySelectAll => '全选';

  @override
  String historyModelFilter(String model) {
    return '模型：$model';
  }

  @override
  String historyTagFilter(String tag) {
    return '标签：$tag';
  }

  @override
  String historyAfterFilter(String date) {
    return '之后：$date';
  }

  @override
  String get historyNoResultsTitle => '未找到结果';

  @override
  String get historyNoResultsSubtitle => '请尝试调整搜索关键词或筛选条件';

  @override
  String get historyNoChatTitle => '暂无对话记录';

  @override
  String get historyNoChatSubtitle => '开始新对话吧';

  @override
  String get historyStartNewChat => '开始新对话';

  @override
  String get historyNoActiveTitle => '暂无活跃对话';

  @override
  String get historyNoActiveSubtitle => '所有对话都已归档';

  @override
  String get historyViewArchived => '查看已归档';

  @override
  String get historyPinned => '已置顶';

  @override
  String get historyRecent => '最近';

  @override
  String get historyNewChat => '新建对话';

  @override
  String get historyFilterTitle => '筛选对话';

  @override
  String get historyDateRange => '日期范围';

  @override
  String get historyAnytime => '不限时间';

  @override
  String get historyLast7Days => '最近 7 天';

  @override
  String get historyLast30Days => '最近 30 天';

  @override
  String get historyModelLabel => '模型';

  @override
  String get historyAllModels => '所有模型';

  @override
  String get historyTagLabel => '标签';

  @override
  String get historyAllTags => '所有标签';

  @override
  String get historyApply => '应用';

  @override
  String get historyChatOptions => '对话选项';

  @override
  String get historyUnpinChat => '取消置顶';

  @override
  String get historyPinChat => '置顶对话';

  @override
  String get historyChatUnpinned => '已取消置顶';

  @override
  String get historyChatPinned => '已置顶';

  @override
  String get historyArchiveChat => '归档对话';

  @override
  String get historyChatArchived => '已归档';

  @override
  String get historyManageTags => '管理标签';

  @override
  String get historyRenameChat => '重命名对话';

  @override
  String get historyDeleteChat => '删除对话';

  @override
  String get historyChatTitleLabel => '对话标题';

  @override
  String get historySave => '保存';

  @override
  String get historyDeleteChatTitle => '删除对话？';

  @override
  String get historyDeleteChatBody => '此对话将被永久删除。';

  @override
  String get historyDelete => '删除';

  @override
  String get historyChatDeleted => '对话已删除！';

  @override
  String get historyDeleteSelectedTitle => '删除所选对话？';

  @override
  String historyDeleteSelectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '删除 $count 个对话？此操作无法撤销。',
      one: '删除 $count 个对话？此操作无法撤销。',
    );
    return '$_temp0';
  }

  @override
  String get historyDeleteAll => '全部删除';

  @override
  String get historyChatsDeleted => '对话已成功删除！';

  @override
  String get historySelectedChatsArchived => '所选对话已归档';

  @override
  String get historyTagSelectedTitle => '为所选对话添加标签';

  @override
  String get historyTagNameLabel => '标签名称';

  @override
  String get historySuggestions => '建议';

  @override
  String get historyRemoveTag => '移除标签';

  @override
  String get historyAddTag => '添加标签';

  @override
  String historyTagAdded(String tag) {
    return '已将标签“$tag”添加到对话';
  }

  @override
  String historyTagRemoved(String tag) {
    return '已从对话移除标签“$tag”';
  }

  @override
  String get historyOpenChat => '打开对话';

  @override
  String get onboardingWelcomeTitle => '欢迎使用 Blorple';

  @override
  String get onboardingWelcomeBody =>
      '一款本地优先的助手，网络连接由你掌控。\n\n可在此手机上运行模型，或连接你选择的 Ollama 或兼容 OpenAI 的服务器。可选的在线功能始终由你决定。';

  @override
  String get onboardingSetupTitle => '设置与对话';

  @override
  String get onboardingSetupBody =>
      '选择经过验证的设备端模型，或连接到受信任电脑上的 Ollama 服务器。Android/Termux 版本属于实验性功能，Ollama 不提供官方支持。\n\n你可以通过不同的模型、系统提示词和主题来定制体验。';

  @override
  String get onboardingPrivacyTitle => '隐私与连接控制';

  @override
  String get onboardingPrivacyBody => '根据你的隐私标准配置网络权限，所有设置都可以稍后调整。';

  @override
  String get onboardingAutoUpdateTitle => '自动检查 GitHub 更新？';

  @override
  String get onboardingAutoUpdateBody => '连接 api.github.com 检查新版本。（默认关闭）';

  @override
  String get onboardingOnlineModelsTitle => '允许可选的在线模型浏览？';

  @override
  String get onboardingOnlineModelsBody => '支持在 Hugging Face 上搜索可下载的 GGUF 模型。';

  @override
  String get onboardingStrictOfflineTitle => '启用严格离线模式';

  @override
  String get onboardingStrictOfflineBody => '在应用层面阻止所有非本地回环的网络请求。';

  @override
  String get onboardingGetStarted => '开始使用';

  @override
  String get onboardingNext => '下一步';

  @override
  String get setupTitle => '获取你的第一个模型';

  @override
  String get setupIntro => '模型就是 AI 本身。可在此手机上运行，或连接你控制的服务器，随时都可以切换。';

  @override
  String get setupNoFitMessage => '目录中没有适配本机内存和存储空间的模型。你仍可使用自己的服务器或导入 GGUF 文件。';

  @override
  String setupCatalogError(String error) {
    return '无法加载模型目录：$error';
  }

  @override
  String setupDownloadTitle(String name) {
    return '下载 $name？';
  }

  @override
  String setupDownloadBody(int sizeMb, String license) {
    return '从 Hugging Face 下载 $sizeMb MB，核对其公布的大小和 SHA-256，然后私密存储在此手机上。若使用计费流量，建议连接 Wi-Fi。\n\n许可证：$license。';
  }

  @override
  String get setupLicenseNotSupplied => '目录元数据未提供';

  @override
  String get setupDiscoveryOffTitle => '模型发现已关闭';

  @override
  String get setupDiscoveryOffBody =>
      '严格离线模式或在线模型浏览开关已开启，因此不会访问模型目录。返回上一步修改，或在下方导入 GGUF 文件、使用你自己的服务器。';

  @override
  String get setupFindTitle => '查找适合此手机的模型';

  @override
  String get setupFindBody =>
      'Blorple 会检查可用内存和存储空间，列出可能适合的模型。选择后会从 Hugging Face 下载，不会发送任何个人数据。';

  @override
  String get setupFindModels => '查找模型';

  @override
  String get setupCheckingDevice => '正在检查设备和模型目录…';

  @override
  String get setupCouldNotLoad => '无法加载模型';

  @override
  String get setupUnknownError => '未知错误。';

  @override
  String get setupTryAgain => '重试';

  @override
  String get setupHeadsUp => '请注意';

  @override
  String setupDownloading(String name) {
    return '正在下载 $name';
  }

  @override
  String get setupModelGeneric => '模型';

  @override
  String get setupProgressStarting => '正在开始…';

  @override
  String setupProgress(
      String phase, String percent, String downloaded, String total) {
    return '$phase · $percent% · 已下载 $downloaded / $total MB';
  }

  @override
  String get setupCancelDownload => '取消下载';

  @override
  String setupInstalled(String name) {
    return '$name 已就绪';
  }

  @override
  String get setupModelFallbackTitle => '模型';

  @override
  String get setupInstalledBody =>
      '已安装并设为默认模型。点击“开始使用”打开对话，首次回复会加载模型，可能需要一点时间。';

  @override
  String get setupUnknown => '未知';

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
    return '$size · $license · $badge，尚未在此设备上完成加载测试';
  }

  @override
  String setupDownloadModelTooltip(String name) {
    return '下载 $name';
  }

  @override
  String get setupOtherWays => '其他启动方式';

  @override
  String get setupOwnServerTitle => '使用我自己的 Ollama 或兼容服务器';

  @override
  String get setupOwnServerSubtitle => '在隐私与网络设置中填写地址';

  @override
  String get setupImportGguf => '导入我已有的 GGUF 文件';

  @override
  String get setupDecideLater => '稍后再决定';

  @override
  String get setupDecideLaterSubtitle => '需要模型时，对话会引导你';

  @override
  String setupDownloadFailed(String error) {
    return '下载未完成：$error。未安装任何内容，你可以重试或选择其他模型。';
  }

  @override
  String get setupDownload => '下载';

  @override
  String setupDeviceSummary(
      String totalRam, String freeRam, String freeStorage) {
    return '此设备：$totalRam 内存（可用 $freeRam），$freeStorage 可用存储。';
  }

  @override
  String get setupPhaseDownloading => '下载中';

  @override
  String get skillDetailsTitle => '技能详情';

  @override
  String get skillNotFound => '未找到技能';

  @override
  String get skillDescription => '描述';

  @override
  String get skillSource => '来源';

  @override
  String get skillActive => '已启用并运行';

  @override
  String get skillDisabled => '已禁用／已暂停';

  @override
  String get skillInstructions => '技能说明';

  @override
  String get cloudAgentEngineTitle => '编程引擎';

  @override
  String get cloudAgentLeavesPhone => '数据会离开本机';

  @override
  String get cloudAgentLocalTitle => '本地（端侧）';

  @override
  String get cloudAgentBridgeUpdateTitle => '将桥接更新至 v1.1.0+';

  @override
  String get cloudAgentEgressFilterTitle => '尽力而为的出站过滤';

  @override
  String get cloudAgentConsentConfirm => '我已了解';

  @override
  String get cloudAgentKeepLocal => '仅保留本地';

  @override
  String get chatGptContinueButton => '使用 ChatGPT 继续';

  @override
  String get chatGptUsingPlanBadge => '正在使用 ChatGPT 套餐';

  @override
  String get chatGptManageUsage => '管理用量';

  @override
  String get chatGptSignOut => '退出登录';

  @override
  String get backgroundTasksAgentCommands => '代理命令';

  @override
  String get backgroundTasksStop => '停止';

  @override
  String get backgroundTasksStopTurn => '停止本轮';

  @override
  String get backgroundTasksStopTurnTitle => '停止代理本轮运行？';

  @override
  String backgroundTasksStopTurnBody(String agent) {
    return '这将停止 $agent 的当前回合，而不仅是此命令。';
  }

  @override
  String get backgroundTasksManagedByClaude => '后台运行（由 Claude 管理）';

  @override
  String get backgroundTasksInterrupted => '已中断';

  @override
  String get backgroundTasksUnknown => '状态未知';

  @override
  String get backgroundTasksOpenInChat => '在对话中打开';

  @override
  String get backgroundTasksOutputTruncated => '仅显示最后 512 KiB 输出。';

  @override
  String get bridgeStartButton => '启动桥接';

  @override
  String get bridgeStartCopied => '已复制 `blorple start`';

  @override
  String get bridgeUpdateRunCommand => '更新桥接：运行 `blorple update`';

  @override
  String get bridgeUpdateUseSetup =>
      '更新桥接：再运行一次安装命令（此版本的 `blorple update` 无法使用）';

  @override
  String get bridgeUpdateCopyButton => '复制更新命令';

  @override
  String get bridgeUpdateCopied => '已复制更新命令';

  @override
  String get bridgeCommandsDocTitle => '桥接命令 (blorple)';

  @override
  String get liteModeTitle => '轻量模式';

  @override
  String get liteSuggestionTitle => '尝试轻量模式';

  @override
  String get liteSuggestionTurnOn => '开启';

  @override
  String get liteSuggestionDismiss => '暂不';

  @override
  String liteOfferSmallestModel(String model) {
    return '尚未安装本地模型。要获取 $model 吗？';
  }

  @override
  String get liteOfferDownloadAction => '获取';

  @override
  String get handoffSnapshotTitle => '快照';

  @override
  String get handoffGoal => '目标';

  @override
  String get handoffConstraints => '约束';

  @override
  String get handoffDecisions => '决策';

  @override
  String get handoffProgress => '进度';

  @override
  String get handoffOpenQuestions => '未决问题';

  @override
  String get handoffSave => '保存';

  @override
  String get loadToolsWhenNeededTitle => '按需加载工具';

  @override
  String get mcpToolPinnedBadge => '已固定';

  @override
  String contextToolTokensSaved(String tokens) {
    return '节省了 $tokens 个工具令牌';
  }

  @override
  String get projectsTitle => '项目';

  @override
  String get projectNew => '新建项目';

  @override
  String get projectEdit => '编辑项目';

  @override
  String get projectDelete => '删除项目';

  @override
  String get projectDeleteTitle => '删除项目？';

  @override
  String get projectDeleteChats => '删除对话';

  @override
  String get projectDeleteFiles => '删除文件';

  @override
  String get projectTabChats => '对话';

  @override
  String get projectTabFiles => '文件';

  @override
  String get projectTabMemory => '记忆';

  @override
  String get projectNewChat => '在项目中新建对话';

  @override
  String get projectMoveChat => '移至项目';

  @override
  String get projectNoneOption => '无项目';

  @override
  String get projectNameLabel => '项目名称';

  @override
  String get projectPersonaLabel => '角色';

  @override
  String get projectModelLabel => '默认模型';

  @override
  String get projectNoDefault => '默认';

  @override
  String get projectRerollAvatar => '随机头像';

  @override
  String get projectAddFile => '添加文件';

  @override
  String get projectAssignExistingFile => '关联文件';

  @override
  String get projectRemoveFromProject => '移出项目';

  @override
  String get projectNoChats => '暂无对话';

  @override
  String get projectNoFiles => '暂无文件';

  @override
  String get projectMemoryHint => '项目记忆…';

  @override
  String get projectSave => '保存';

  @override
  String get projectCreate => '创建';

  @override
  String get automationsTitle => '自动化';

  @override
  String get automationNew => '新建自动化';

  @override
  String get automationEdit => '编辑自动化';

  @override
  String get automationDelete => '删除自动化';

  @override
  String get automationDeleteTitle => '删除自动化？';

  @override
  String get automationEmpty => '暂无自动化';

  @override
  String get automationNameLabel => '名称';

  @override
  String get automationSourceLabel => '来源';

  @override
  String get automationSourceUrl => '网址';

  @override
  String get automationSourceRss => '订阅源';

  @override
  String get automationSourceProjectFiles => '项目文件';

  @override
  String get automationSourceNotes => '笔记';

  @override
  String get automationUrlLabel => '网址';

  @override
  String get automationAllNotes => '所有笔记';

  @override
  String get automationNoteLabel => '笔记';

  @override
  String get automationPromptLabel => '指令';

  @override
  String get automationScheduleLabel => '计划';

  @override
  String get automationScheduleHourly => '1小时';

  @override
  String get automationScheduleSixHours => '6小时';

  @override
  String get automationScheduleDaily => '每天';

  @override
  String get automationWifiOnly => '仅限 Wi-Fi';

  @override
  String get automationAutoRun => '打开应用时运行';

  @override
  String get automationCheckNow => '立即检查';

  @override
  String get automationRunNow => '立即运行';

  @override
  String get automationOpenChat => '打开对话';

  @override
  String get automationHistory => '历史记录';

  @override
  String get automationNoHistory => '暂无检查记录';

  @override
  String automationStatusQueued(int count) {
    return '$count 项待处理';
  }

  @override
  String get automationStatusUnchanged => '无变化';

  @override
  String get automationStatusBlocked => '离线已阻止';

  @override
  String get automationStatusError => '错误';

  @override
  String get automationStatusDone => '已完成';

  @override
  String get errorLogTitle => '错误日志';

  @override
  String get errorLogExport => '导出日志';

  @override
  String get errorLogClearTooltip => '清空日志';

  @override
  String get errorLogClearTitle => '要清空错误日志吗？';

  @override
  String get errorLogClearDescription => '所有已保存的诊断记录都将被删除。';

  @override
  String get errorLogClear => '清空';

  @override
  String get errorLogCleared => '错误日志已清空';

  @override
  String get errorLogSeverity => '严重程度';

  @override
  String get errorLogCategory => '类别';

  @override
  String get errorLogAllSeverities => '所有严重程度';

  @override
  String get errorLogAllCategories => '所有类别';

  @override
  String get errorLogEmpty => '暂无错误记录';

  @override
  String get errorLogEmptyHint => '如有需要注意的问题，诊断信息会显示在这里。';

  @override
  String get errorLogAll => '全部';

  @override
  String get errorLogTime => '时间';

  @override
  String get errorLogDetails => '详情';

  @override
  String get errorLogSuggestedFix => '建议的解决方法';

  @override
  String get errorLogStackTrace => '堆栈跟踪';

  @override
  String get errorLogClose => '关闭';

  @override
  String get errorLogInfo => '信息';

  @override
  String get errorLogWarning => '警告';

  @override
  String get errorLogError => '错误';

  @override
  String get errorLogCritical => '严重';

  @override
  String get errorLogConnection => '连接';

  @override
  String get errorLogModelLoading => '模型加载';

  @override
  String get errorLogInference => '推理';

  @override
  String get errorLogStorage => '存储';

  @override
  String get errorLogNetwork => '网络';

  @override
  String get errorLogPermission => '权限';

  @override
  String get reportBugTitle => '报告问题';

  @override
  String get reportBugPrompt => '发生了什么？';

  @override
  String get reportBugOpenGithub => '在 GitHub 上提交问题';

  @override
  String get reportBugShareLog => '附带错误日志分享';

  @override
  String get cloudTitle => 'Supabase 备份';

  @override
  String get cloudQuestion => '你有 Supabase 项目吗？';

  @override
  String get cloudYesConnect => '有，连接它';

  @override
  String get cloudCreateProject => '创建免费项目';

  @override
  String get cloudAutomatic => '自动';

  @override
  String get cloudByHand => '手动';

  @override
  String get cloudProjectUrl => '项目网址';

  @override
  String get cloudPublishableKey => '可发布密钥';

  @override
  String get cloudCopySql => '复制 SQL';

  @override
  String get cloudSqlCopied => 'SQL 已复制';

  @override
  String get cloudOpenSqlEditor => '打开 SQL 编辑器';

  @override
  String get cloudAccessToken => '访问令牌';

  @override
  String get cloudTokenNote => '仅在设置时使用一次，绝不保存。';

  @override
  String get cloudCreateToken => '创建令牌';

  @override
  String get cloudSkipConfirmation => '跳过邮箱确认';

  @override
  String get cloudConnect => '连接';

  @override
  String get cloudLogIn => '登录';

  @override
  String get cloudSignUp => '注册';

  @override
  String get cloudEmail => '邮箱';

  @override
  String get cloudPassword => '密码';

  @override
  String get cloudOtherProject => '使用其他项目';

  @override
  String get cloudChecking => '正在检查更改';

  @override
  String cloudRestoring(String what) {
    return '正在恢复：$what';
  }

  @override
  String cloudBackingUp(String what) {
    return '正在备份：$what';
  }

  @override
  String get cloudStopped => '已停止';

  @override
  String get cloudStoppedNotice => '你的 Supabase 备份已停止。';

  @override
  String get cloudStoppedOpen => '打开';

  @override
  String get cloudNotYet => '尚未备份';

  @override
  String cloudBackedUp(String when) {
    return '已备份 $when';
  }

  @override
  String get cloudBringBack => '恢复它们';

  @override
  String get cloudDeleteToo => '同时从备份中删除';

  @override
  String cloudFilesTooLarge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件太大，无法备份',
    );
    return '$_temp0';
  }

  @override
  String get cloudContinue => '继续';

  @override
  String get cloudBackUpNow => '立即备份';

  @override
  String get cloudAutomaticBackup => '自动备份';

  @override
  String get cloudUnlockKeys => '解锁已保存的 API 密钥';

  @override
  String get cloudViewData => '在 Supabase 中查看数据';

  @override
  String get cloudSignOut => '退出登录';

  @override
  String get cloudSignOutMessage => '聊天会保留在本机。Supabase 项目也会保留，再次登录只需输入密码。';

  @override
  String get cloudDisconnect => '断开项目';

  @override
  String get cloudDisconnectMessage => '本机将忘记该项目。备份和本机上的所有内容都会保留。';

  @override
  String get cloudCancel => '取消';

  @override
  String get cloudDelete => '删除';

  @override
  String cloudMassDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '从备份中删除 $count 项？',
    );
    return '$_temp0';
  }

  @override
  String get cloudMassDeleteMessage => '它们已不在本机上。删除后将无法恢复。';

  @override
  String get cloudOtherAccountTitle => '不同的账号';

  @override
  String get cloudOtherAccountMessage => '本机之前备份到另一个账号。继续将把本机的所有内容添加到刚才使用的账号。';

  @override
  String get cloudUnlock => '解锁';

  @override
  String get cloudOldPassword => '之前的密码';

  @override
  String get cloudReplaceKeys => '使用新密钥重新开始';

  @override
  String get cloudReplaceKeysMessage => '用之前密码保存在备份中的 API 密钥会被删除，本机上的密钥会重新保存。';

  @override
  String get cloudStepChats => '聊天';

  @override
  String get cloudStepCode => '代码会话';

  @override
  String get cloudStepDocuments => '文档';

  @override
  String get cloudStepFiles => '文件';

  @override
  String get cloudStepSettings => '设置';

  @override
  String get cloudStepOther => '其他内容';

  @override
  String get cloudErrorUrl => '这不是 Supabase 项目网址。';

  @override
  String get cloudErrorKey => '该密钥不属于此项目。请使用可发布密钥。';

  @override
  String get cloudErrorSecretKey => '这是私密密钥，可完全访问你的项目，因此 Blorple 不接受。请使用可发布密钥。';

  @override
  String get cloudErrorUnreachable => '你的 Supabase 项目没有响应。请检查网络连接。';

  @override
  String get cloudErrorBlocked => '严格离线模式阻止了此操作。请在“隐私与网络中心”关闭它。';

  @override
  String get cloudErrorPaused => '你的 Supabase 项目已暂停。请在 Supabase 控制台中重新启动。';

  @override
  String get cloudErrorSetup => '缺少 Blorple 数据表。请在项目中运行 SQL，然后重试。';

  @override
  String get cloudErrorUpdate => '此备份由更新的版本创建。请更新 Blorple。';

  @override
  String get cloudErrorToken => 'Supabase 拒绝了该令牌。它需要访问此项目的数据库、身份验证设置和 API 密钥。';

  @override
  String get cloudErrorPassword => '邮箱或密码错误。';

  @override
  String get cloudErrorEmailTaken => '该邮箱已有账号，请直接登录。';

  @override
  String get cloudErrorEmail => '请检查邮箱地址。';

  @override
  String get cloudErrorConfirm =>
      '请先确认邮箱再登录。如需跳过，请在项目的身份验证设置中关闭“Confirm email”。';

  @override
  String get cloudErrorWeak => '请选择更长的密码。';

  @override
  String get cloudErrorSignups => '项目的身份验证设置已关闭注册。';

  @override
  String get cloudErrorSession => '请重新登录。';

  @override
  String get cloudErrorFull => '你的 Supabase 项目空间已满。';

  @override
  String get cloudErrorRate => 'Supabase 正忙，Blorple 稍后会重试。';

  @override
  String get cloudErrorVault => '这些密钥是用之前的密码锁定的。';

  @override
  String get cloudErrorMassDelete => '本机上的许多内容已消失。备份中尚未删除任何内容。';

  @override
  String get cloudErrorServer => '你的 Supabase 项目出现问题。详情见错误日志和 Supabase。';

  @override
  String get showPassword => '显示';

  @override
  String get hidePassword => '隐藏';

  @override
  String get connectorsSheetTitle => '连接器';

  @override
  String get connectorsAdd => '添加';

  @override
  String get connectorsOffline => '严格离线模式已开启。';

  @override
  String get connectorOther => '其他 MCP 服务器';

  @override
  String get connectorSignIn => '登录';

  @override
  String get connectorSignOut => '退出登录';

  @override
  String get connectorConnect => '连接';

  @override
  String get connectorDismiss => '忽略';

  @override
  String get connectorGetToken => '获取令牌';

  @override
  String get connectorReads => '读取时不询问';

  @override
  String connectorNeedsSignIn(String name) {
    return '$name 需要你登录';
  }

  @override
  String connectorNotConnected(String name) {
    return '$name 未连接';
  }

  @override
  String connectorToolCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个工具',
    );
    return '$_temp0';
  }

  @override
  String get connectorsConnectService => '连接服务';

  @override
  String get connectorFolders => '手机文件夹';

  @override
  String get connectorFolderAdd => '手机文件夹';

  @override
  String get connectorFolderRemove => '移除文件夹';

  @override
  String get connectorFolderMissing => '未找到';

  @override
  String get mcpProgramTitle => '设备上的程序';

  @override
  String get mcpProgramCommand => '命令或 JSON 配置';

  @override
  String get mcpProgramName => '名称';

  @override
  String get mcpProgramVariables => '环境变量';

  @override
  String get mcpProgramDevice => '设备';

  @override
  String get mcpProgramReview => '检查';

  @override
  String get mcpProgramRemove => '移除';

  @override
  String get mcpProgramBack => '返回';

  @override
  String get mcpProgramRun => '批准并运行';

  @override
  String get mcpProgramStarting => '正在启动…';

  @override
  String get mcpProgramDone => '完成';

  @override
  String get mcpProgramPair => '连接设备';

  @override
  String get mcpProgramNeedsDevice => '需要先在 Code 中连接 Termux 或电脑。';

  @override
  String mcpProgramRunTitle(String device) {
    return '在 $device 上运行？';
  }

  @override
  String mcpProgramWarning(String device) {
    return '它能以你在 $device 上的用户身份读取文件并联网。只运行你信任的程序。';
  }

  @override
  String get usageTitle => '用量';

  @override
  String get usageRefresh => '刷新用量';

  @override
  String get usageLimitsTab => '限额';

  @override
  String get usageModelsTab => '按模型';

  @override
  String get usageNoDevice => '未连接设备';

  @override
  String get usageConnectDevice => '连接设备';

  @override
  String get usageNoAgents => '此设备上没有编程代理';

  @override
  String get usageNoTokens => '此时段没有使用 token';

  @override
  String get usageToday => '今天';

  @override
  String usageDays(int count) {
    return '$count 天';
  }

  @override
  String usageHours(int count) {
    return '$count 小时';
  }

  @override
  String get usageDaily => '每日';

  @override
  String get usageWeekly => '每周';

  @override
  String get usageMonthly => '每月';

  @override
  String get usageLimit => '限额';

  @override
  String usageLeft(int percent) {
    return '剩余 $percent%';
  }

  @override
  String usageResetsIn(String time) {
    return '$time后重置';
  }

  @override
  String get usageHasReset => '已重置，请刷新查看。';

  @override
  String usageChecked(String time) {
    return '检查于$time';
  }

  @override
  String get usageJustNow => '刚刚';

  @override
  String usageAgo(String time) {
    return '$time前';
  }

  @override
  String usageSpanDaysHours(int days, int hours) {
    return '$days 天 $hours 小时';
  }

  @override
  String usageSpanDays(int days) {
    return '$days 天';
  }

  @override
  String usageSpanHoursMinutes(int hours, int minutes) {
    return '$hours 小时 $minutes 分钟';
  }

  @override
  String usageSpanHours(int hours) {
    return '$hours 小时';
  }

  @override
  String usageSpanMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String usageTokens(String count) {
    return '$count token';
  }

  @override
  String usageInput(String count) {
    return '输入 $count';
  }

  @override
  String usageOutput(String count) {
    return '输出 $count';
  }

  @override
  String usageCached(String count) {
    return '缓存 $count';
  }

  @override
  String get usageNoPlan => '此登录没有套餐限额';

  @override
  String get usageNotReported => '不提供限额信息';

  @override
  String get usageSignIn => '登录此代理以查看限额';

  @override
  String usageNoModelCounts(String name) {
    return '$name 不提供按模型统计的 token';
  }

  @override
  String get usageStrictOffline => '严格离线模式已开启，未检查限额';

  @override
  String usageUnreachable(String name) {
    return '无法连接 $name';
  }

  @override
  String get usageUpdateBridge => '更新桥接程序以查看用量';

  @override
  String get serverAllowedDevices => '允许的设备';

  @override
  String get connectDeviceTitle => '连接设备';

  @override
  String get connectDeviceScanHint => '扫码即可在其他设备的浏览器中聊天';

  @override
  String get connectDeviceNotEncrypted => '局域网内的流量未加密';

  @override
  String get connectDeviceQrLabel => '包含地址和密钥的二维码';

  @override
  String get connectDeviceAddress => '地址';

  @override
  String get connectDeviceKey => 'API 密钥';

  @override
  String get connectDeviceVariables => '环境变量';

  @override
  String get connectDeviceCopySettings => '复制设置';

  @override
  String get connectDeviceCopied => '已复制';

  @override
  String get connectDeviceRecent => '最近的设备';

  @override
  String get connectDeviceBlocked => '已阻止';

  @override
  String get connectDeviceNoNetwork => '请先连接 Wi-Fi';

  @override
  String get replySettingsTitle => '回复设置';

  @override
  String get replySettingsAdvanced => '高级';

  @override
  String get replySettingsReset => '重置';

  @override
  String get replySettingsMinP => 'Min-P';

  @override
  String get replySettingsTopK => 'Top-K';

  @override
  String get replySettingsRepeatPenalty => '重复惩罚';

  @override
  String get replySettingsPresencePenalty => '存在惩罚';

  @override
  String get replySettingsFrequencyPenalty => '频率惩罚';

  @override
  String get replySettingsSeed => '随机种子';

  @override
  String get replySettingsMaxTokens => '最大 token 数';

  @override
  String get replySettingsApply => '应用';

  @override
  String get chatTemplateLabel => '对话模板';

  @override
  String get chatTemplateFromFile => '使用文件自带';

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
  String get chatTemplatePlain => '纯文本续写';

  @override
  String get chatTemplateOverrideWarning => '模板不匹配会降低回复质量。';

  @override
  String get lorebooksTitle => '设定集';

  @override
  String get lorebooksEmpty => '还没有设定集';

  @override
  String get lorebooksCreate => '新建设定集';

  @override
  String get lorebooksImport => '导入设定集';

  @override
  String get lorebooksEdit => '编辑设定集';

  @override
  String get lorebooksDelete => '删除设定集';

  @override
  String get lorebooksDeleteTitle => '删除设定集？';

  @override
  String lorebooksDeleteMessage(String name) {
    return '删除“$name”及其所有条目？';
  }

  @override
  String get lorebooksNameLabel => '名称';

  @override
  String get lorebooksScanDepth => '扫描深度';

  @override
  String get lorebooksBudgetPercent => 'Token 预算';

  @override
  String get lorebooksRecursive => '递归扫描';

  @override
  String lorebooksEntryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个条目',
      one: '1 个条目',
    );
    return '$_temp0';
  }

  @override
  String get lorebooksEntriesEmpty => '还没有条目';

  @override
  String get lorebooksAddEntry => '添加条目';

  @override
  String get lorebooksEditEntry => '编辑条目';

  @override
  String get lorebooksDeleteEntryTitle => '删除条目？';

  @override
  String get lorebooksDeleteEntryMessage => '移除此设定集条目？';

  @override
  String get lorebooksEntryKeys => '关键词';

  @override
  String get lorebooksEntryContent => '正文';

  @override
  String get lorebooksEntryConstant => '始终启用';

  @override
  String get lorebooksEntryOrder => '顺序';

  @override
  String get lorebooksEntryTitle => '标题';

  @override
  String get lorebooksEntrySecondaryKeys => '次要关键词';

  @override
  String get lorebooksEntrySelectiveLogic => '次要条件';

  @override
  String get lorebooksEntryCaseSensitive => '区分大小写';

  @override
  String get lorebooksEntryMatchWholeWords => '全词匹配';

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
    return '已导入“$name”';
  }

  @override
  String get lorebooksLinkedSection => '关联设定集';

  @override
  String get lorebooksManage => '管理设定集';

  @override
  String get lorebooksSave => '保存';

  @override
  String get lorebooksDeleteAction => '删除';

  @override
  String get ragSearchOptionsTitle => '搜索选项';

  @override
  String get ragSearchSourcesLabel => '搜索来源';

  @override
  String get ragSourceDocuments => '文档';

  @override
  String get ragSourceMemories => '记忆';

  @override
  String get ragSourceBoth => '全部';

  @override
  String get ragQueryRewriteTitle => '查询改写';

  @override
  String get ragHydeTitle => '假设回答 (HyDE)';

  @override
  String get ragListwiseRerankTitle => '列表重排';

  @override
  String get ragReindexDocuments => '重新索引文档';

  @override
  String get ragReindexDocument => '重新索引';

  @override
  String ragReindexDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已重新索引 $count 份文档',
      zero: '所有文档均为最新',
    );
    return '$_temp0';
  }

  @override
  String get ragNeedsReview => '需要复核';

  @override
  String get ragOcrConfidenceSection => '每页 OCR 置信度';

  @override
  String ragOcrPageConfidence(int page, int percent) {
    return '第 $page 页：$percent%';
  }

  @override
  String get ragOcrConfidenceUnavailable => '未报告每页 OCR 置信度。';

  @override
  String ragPagesWithoutTextCount(int count) {
    return '$count 页无文字';
  }

  @override
  String get personaGreeting => '开场白';

  @override
  String get characterCardTooLarge => '此角色卡超过 8 MB。';

  @override
  String get characterCardNotInPicture => '此图片中没有角色数据。请使用原始 PNG，不要使用截图或压缩后的副本。';

  @override
  String get characterCardNotACard => '此文件不是角色卡。';

  @override
  String get characterCardNoName => '此角色卡没有角色名称。';

  @override
  String ragPagesWithoutText(String pages) {
    return '无文字的页面：$pages';
  }

  @override
  String get ragIndexingCancelled => '已取消文档索引。';

  @override
  String get ragFileAdded => '已添加文件。当前对话在一个项目中。要在其中使用该文件，请在项目里点按“关联文件”。';

  @override
  String get ragFileAddedToProject => '已添加文件。此项目中的新对话会使用它。';

  @override
  String get ragFileAddedToChat => '已添加文件。当前对话会使用它。';

  @override
  String get ragCancelIndexing => '取消';

  @override
  String get ragEditMemoryTitle => '编辑记忆条目';

  @override
  String get ragSaveChanges => '保存';

  @override
  String get replyVersionPrevious => '上一版本';

  @override
  String get replyVersionNext => '下一版本';

  @override
  String replyVersionCounter(int current, int total) {
    return '第 $current / $total 个版本';
  }

  @override
  String get replyRegenerate => '重新生成';

  @override
  String get replyDeleteVersion => '删除此版本';

  @override
  String get replyMoreActions => '更多回复操作';

  @override
  String get temporaryChat => '临时聊天';

  @override
  String get temporaryChatBadge => '临时';

  @override
  String get temporaryChatTurnOff => '退出临时聊天';

  @override
  String get temporaryChatEmptyHint => '不会保存到历史记录或记忆中。';

  @override
  String get temporaryChatKeep => '保留聊天';

  @override
  String get temporaryChatLeaveTitle => '离开临时聊天？';

  @override
  String get temporaryChatLeaveBody => '此聊天尚未保存。要保留到历史记录还是删除？';

  @override
  String get temporaryChatDelete => '删除';

  @override
  String get modelFitFilterChip => '适合此手机';

  @override
  String get modelFitSortOption => '适合此手机';

  @override
  String get modelFitBadgeFits => '适合（估算）';

  @override
  String get modelFitBadgeTight => '偏紧（估算）';

  @override
  String get modelFitBadgeTooLarge => '过大（估算）';

  @override
  String get modelFitBadgeUnknown => '未知';

  @override
  String get modelFitEstimateNote => '根据文件大小和手机内存估算。';

  @override
  String get storageTitle => '存储空间';

  @override
  String get storageFreeSpace => '可用空间';

  @override
  String get storageFreeSpaceUnknown => '未知';

  @override
  String get storageModelsUsed => '模型';

  @override
  String get storageLeftoversSection => '残留的未完成下载';

  @override
  String get storageInstalledSection => '已安装模型';

  @override
  String get storageNoModels => '未存储模型';

  @override
  String get storageQuantUnknown => '未知量化';

  @override
  String get storageVerified => '已校验';

  @override
  String get storageHashAvailable => '未校验';

  @override
  String get storageNoHashKnown => '无已知哈希';

  @override
  String get storageChecksumMismatch => '校验和不匹配';

  @override
  String get storageVerifyFile => '校验文件';

  @override
  String get storageVerifying => '校验中…';

  @override
  String get storageVerifyPassed => 'SHA-256 校验通过';

  @override
  String get storageVerifyFailed => 'SHA-256 不匹配 — 文件可能不完整或已损坏';

  @override
  String get storageVerifyNoHash => '此文件没有已知的可信 SHA-256 哈希';

  @override
  String storageVerifyError(String error) {
    return '校验失败：$error';
  }

  @override
  String storageDeleteModelTitle(String name) {
    return '删除 $name？';
  }

  @override
  String storageDeleteModelBody(String size) {
    return '将从设备存储中移除 $size。';
  }

  @override
  String get storageDeleteLeftoverTitle => '删除残留文件？';

  @override
  String storageDeleteLeftoverBody(String name, String size) {
    return '将移除残留文件 $name（$size）。';
  }

  @override
  String get storageDeleteAllLeftovers => '全部清理';

  @override
  String get storageDeleteAllLeftoversTitle => '删除所有残留的未完成文件？';

  @override
  String storageDeleteAllLeftoversBody(int count, String size) {
    return '将移除 $count 个残留文件（$size）。';
  }

  @override
  String get storageDeleteAction => '删除';

  @override
  String storageDeletedMessage(String name) {
    return '已删除 $name';
  }

  @override
  String get abiUnsupportedTitle => '不支持本地模型';

  @override
  String abiUnsupportedBody(String abi) {
    return '此手机（$abi）不包含本地模型运行时。请改用 Ollama 或 OpenAI 兼容服务器等远程提供商。';
  }

  @override
  String get abiOpenProvidersAction => '打开提供商';

  @override
  String get ollamaTreatAsVisionTitle => '视为视觉模型';

  @override
  String get ollamaVisionSetByYou => '由你设置';

  @override
  String get ollamaVisionSetByYouNotice => '视觉功能由你开启（未经 Ollama 验证）。';

  @override
  String get ollamaVisionBadge => '视觉 · 由你设置';

  @override
  String get ragIndexAgain => '重新索引';

  @override
  String ragDocumentsNeedReindex(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 篇文档需要重新索引',
    );
    return '$_temp0';
  }

  @override
  String get ragEmbedderMissingNotice => '尚未安装嵌入模型。下载完成前将使用关键词搜索。';

  @override
  String ragEmbedderBrokenNotice(String error) {
    return '嵌入模型无法运行（$error）。已改用关键词搜索。';
  }

  @override
  String get ragConnectionsTitle => '关联';

  @override
  String ragConnectionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条关联',
    );
    return '$_temp0';
  }

  @override
  String ragConnectionsFull(int count) {
    return '$count 条关联（已达上限）';
  }

  @override
  String get ragConnectionsWaiting => '将在下一次回复后开始';

  @override
  String get ragConnectionsNeedModel => '需要此设备上的聊天模型';

  @override
  String get voiceTitle => '语音';

  @override
  String get voiceReadRepliesAloud => '朗读回复';

  @override
  String get voicePickerLabel => '语音';

  @override
  String get voiceAutomatic => '自动';

  @override
  String get voiceNeedsInternet => '需要联网';

  @override
  String get voiceNeuralGroup => '神经语音';

  @override
  String get voiceSpeedLabel => '语速';

  @override
  String get voiceListen => '试听';

  @override
  String get voiceStop => '停止';

  @override
  String get voiceReadAloudTooltip => '朗读';

  @override
  String get voiceStopReadingTooltip => '停止朗读';

  @override
  String get voiceSampleSentence => 'Blorple 将以这样的声音朗读回复。';

  @override
  String get providerInputPriceLabel => '每百万输入令牌价格（美元，可选）';

  @override
  String get providerOutputPriceLabel => '每百万输出令牌价格（美元，可选）';

  @override
  String get providerPriceInvalidError => '请输入有效的非负价格。';

  @override
  String get usageRemoteProviders => '远程提供商';

  @override
  String get usageMonthLabel => '月份';

  @override
  String usageTokensInOut(String input, String output) {
    return '输入 $input · 输出 $output';
  }

  @override
  String usageAboutCost(String amount) {
    return '约 $amount';
  }

  @override
  String usageRepliesWithoutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条回复无计数',
    );
    return '$_temp0';
  }

  @override
  String get usageClearAction => '清除';

  @override
  String get usageClearTitle => '清除远程使用记录？';

  @override
  String get usageClearBody => '将从此手机中删除已记录的远程提供商令牌数和费用。';

  @override
  String get audioWorkspace => '音频工作区';

  @override
  String get audioSource => '录音';

  @override
  String get audioRecord => '录制';

  @override
  String get audioUpload => '选择文件';

  @override
  String get audioResume => '继续';

  @override
  String get audioPause => '暂停';

  @override
  String get audioPlay => '播放';

  @override
  String get audioStopSave => '停止并保存';

  @override
  String get audioDiscard => '取消并删除';

  @override
  String get audioRename => '重命名';

  @override
  String get audioReplace => '另选一个';

  @override
  String get transcribe => '转写';

  @override
  String get transcriptLanguage => '口语语言';

  @override
  String get transcriptLanguageAuto => '自动检测';

  @override
  String get transcriptModel => '语音模型';

  @override
  String get transcriptModelSetup => '下载语音模型';

  @override
  String transcriptModelWhy(String model) {
    return '$model 在本机将语音转成文字。录音绝不会上传。';
  }

  @override
  String get transcripts => '转写文本';

  @override
  String get transcriptGone => '此转写文本已删除。';

  @override
  String get transcriptReading => '正在读取录音';

  @override
  String transcriptProgress(String done, String total) {
    return '$done / $total';
  }

  @override
  String transcriptStoppedAt(String time) {
    return '停在 $time';
  }

  @override
  String get transcriptContinue => '继续';

  @override
  String get transcriptBusy => '正在转写另一段录音。';

  @override
  String get transcriptProblemMissing => '录音已不在本机，文字仍保留。';

  @override
  String get transcriptProblemNoSound => '此文件没有声音。';

  @override
  String get transcriptProblemUnsupported => '本机无法读取此类音频文件。';

  @override
  String get transcriptProblemTooLong => '录音最长 4 小时。';

  @override
  String get transcriptProblemBroken => '此音频文件已损坏。';

  @override
  String get transcriptProblemNoSpeech => '此录音中未发现语音。';

  @override
  String get transcriptProblemNoModel => '本机没有该语音模型。';

  @override
  String get transcriptProblemReplyRunning => '请等聊天回复结束后再继续。';

  @override
  String get transcriptProblemLowMemory => '可用内存不足以运行此语音模型。请关闭其他应用或选择更小的模型。';

  @override
  String get transcriptProblemEngine => '语音模型出错。已读取的内容会保留。';

  @override
  String get transcriptNotUnderstood => '未能识别';

  @override
  String get transcriptSpeakerChange => '说话人变化（推测）';

  @override
  String get transcriptGuessSpeakers => '推测说话人变化';

  @override
  String get transcriptHideSpeakers => '隐藏说话人变化';

  @override
  String get transcriptSearch => '在文本中搜索';

  @override
  String get transcriptEdit => '编辑文本';

  @override
  String get transcriptEditDone => '结束编辑';

  @override
  String get transcriptMore => '更多';

  @override
  String get transcriptCopy => '复制';

  @override
  String get transcriptCopied => '已复制';

  @override
  String get transcriptShare => '分享';

  @override
  String get transcriptSaveFile => '另存为文件';

  @override
  String get transcriptFormatText => '纯文本';

  @override
  String get transcriptFormatSubtitles => '字幕 (SRT)';

  @override
  String get transcriptAgain => '重新转写';

  @override
  String get transcriptAgainMessage => '文本将重新生成，你的修改会丢失。';

  @override
  String get transcriptDelete => '删除';

  @override
  String get transcriptDeleteMessage => '文本和录音将从本机删除。';

  @override
  String get transcriptDeleteKnowledge => '同时从知识库中删除？';

  @override
  String get transcriptKeep => '保留';

  @override
  String get transcriptNotes => '笔记';

  @override
  String get transcriptNotesCreate => '生成笔记';

  @override
  String get transcriptNotesAgain => '重新生成笔记';

  @override
  String get transcriptNotesActions => '待办事项';

  @override
  String transcriptNotesPart(int part, int parts) {
    return '正在写笔记，第 $part/$parts 部分';
  }

  @override
  String get transcriptNotesFailed => '无法生成笔记。';

  @override
  String get transcriptNotesNoModel => '请先选择聊天模型。';

  @override
  String transcriptNotesRemote(String model) {
    return '将文本发送给 $model？';
  }

  @override
  String get transcriptNotesRemoteMessage => '此模型不在本机运行，整份转写文本会离开本机。';

  @override
  String get transcriptNotesSend => '发送';

  @override
  String get transcriptKnowledgeAdd => '添加到知识库';

  @override
  String get transcriptKnowledgeUpdate => '更新知识库中的内容';

  @override
  String get transcriptKnowledgeAdded => '已添加到知识库';

  @override
  String get transcriptBack10 => '后退 10 秒';

  @override
  String get transcriptForward10 => '前进 10 秒';

  @override
  String transcriptOpenAt(String time) {
    return '在 $time 处打开录音';
  }

  @override
  String get transcriptSave => '保存';

  @override
  String get computersTitle => '电脑';

  @override
  String get computersEmpty => '还没有电脑';

  @override
  String get computersEmptyHint => '在电脑上运行“blorple share-models”，然后扫描它的二维码';

  @override
  String get computersScan => '扫描二维码';

  @override
  String get computersPaste => '粘贴链接';

  @override
  String get computersFind => '在此网络中查找';

  @override
  String get computersStop => '停止';

  @override
  String get computersFound => '此网络中';

  @override
  String get computersNoneFound => '未找到模型服务器';

  @override
  String get computersConnected => '已连接';

  @override
  String get computersUnreachable => '无法连接';

  @override
  String get computersPairAgain => '需重新配对';

  @override
  String get computersPair => '配对';

  @override
  String get computersPaired => '已配对';

  @override
  String get computersNoCode => '这张照片中没有二维码';

  @override
  String get computersWrongCode => '这不是电脑的配对码';

  @override
  String get computersOtherCode => '这是另一台电脑的配对码';

  @override
  String get computersLink => '链接';

  @override
  String computersEncrypted(String fingerprint) {
    return '已加密 · $fingerprint';
  }

  @override
  String get computersNotEncrypted => '未加密：此网络中的其他人可能会读到你的消息';

  @override
  String computersModelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个模型',
      zero: '没有模型',
    );
    return '$_temp0';
  }

  @override
  String get computersName => '名称';

  @override
  String get computersFallback => '无响应时';

  @override
  String get computersFallbackNone => '显示提示';

  @override
  String get computersVision => '支持图片';

  @override
  String get computersTools => '支持工具';

  @override
  String get computersRemove => '移除';

  @override
  String computersRemoveTitle(String name) {
    return '移除 $name？';
  }

  @override
  String get computersRemoveBody => '这会从手机中删除它的密钥。如需再次使用，请重新配对。';

  @override
  String computersAnsweredHere(String computer, String model) {
    return '$computer 不可用，由本机的 $model 回答。';
  }

  @override
  String get computersConnect => '连接';

  @override
  String get computersRefused => '已被拒绝。请在该电脑上获取新的二维码。';

  @override
  String get computersRetry => '重试';

  @override
  String get settingsCopy => '复制';

  @override
  String get settingsNone => '无';

  @override
  String settingsErrorPrefix(String error) {
    return '错误：$error';
  }

  @override
  String get settingsProvidersTitle => '提供商';

  @override
  String get settingsProvidersAddTooltip => '添加提供商';

  @override
  String get settingsProvidersRefreshTooltip => '刷新提供商';

  @override
  String get settingsProvidersInvalidUrl => '请输入有效的 HTTP 或 HTTPS 地址。';

  @override
  String get settingsProvidersRemoteWarningTitle => '远程端点警告';

  @override
  String settingsProvidersRemoteWarningBody(String url) {
    return '对话消息和提示词将发送到 $url。请仅在信任此服务器时继续。';
  }

  @override
  String get settingsProvidersTrustAndSave => '信任并保存';

  @override
  String settingsProvidersOllamaUpdated(String url) {
    return 'Ollama 端点已更新为 $url';
  }

  @override
  String get settingsProvidersAddOpenAiCompatible => '添加兼容 OpenAI 的提供商';

  @override
  String get settingsProvidersEditProvider => '编辑提供商';

  @override
  String get settingsProvidersNameLabel => '提供商名称';

  @override
  String get settingsProvidersBaseUrlLabel => '基础地址 (Base URL)';

  @override
  String get settingsProvidersApiKeyOptional => 'API 密钥（可选）';

  @override
  String get settingsProvidersModelIdLabel => '模型 ID';

  @override
  String get settingsProvidersContextLengthOptional => '上下文长度（可选）';

  @override
  String get settingsProvidersCustomHeadersOptional => '自定义请求头（JSON，可选）';

  @override
  String get settingsProvidersStreaming => '流式输出';

  @override
  String get settingsProvidersTestAndSave => '测试并保存';

  @override
  String get settingsProvidersRequiredFieldsError =>
      '名称、HTTP(S) 基础地址和模型 ID 为必填项。';

  @override
  String get settingsProvidersContextMinError => '上下文长度至少为 512。';

  @override
  String get settingsProvidersConfirmTransferTitle => '确认远程数据传输';

  @override
  String settingsProvidersConfirmTransferBody(String host) {
    return '提示词、附件和模型参数可能会发送到 $host。请仅在信任此运营方时继续。';
  }

  @override
  String get settingsProvidersTrustAndTest => '信任并测试';

  @override
  String settingsProvidersModelNotReported(String modelId) {
    return '该端点未返回模型 $modelId。';
  }

  @override
  String settingsProvidersValidationFailed(String error) {
    return '提供商验证失败：$error';
  }

  @override
  String get settingsProvidersInvalidPort => '请输入有效的 TCP 端口（0-65535）。';

  @override
  String get settingsProvidersExposeApiTitle => '在局域网中开放 API？';

  @override
  String get settingsProvidersExposeApiBody =>
      '此网络上的其他设备可通过明文 HTTP 在该端口访问 Blorple。请仅在受信任的网络中使用，并妥善保管你的 API 密钥。';

  @override
  String get settingsProvidersExposeWithKey => '使用 API 密钥开放';

  @override
  String settingsProvidersLocalApiStartFailed(String error) {
    return '无法启动本地 API 服务器：$error';
  }

  @override
  String settingsProvidersAgentFolderTitle(String agent) {
    return '$agent 文件夹';
  }

  @override
  String get settingsProvidersWorkingFolderLabel => '工作文件夹';

  @override
  String settingsProvidersNoModelsReported(String agent) {
    return '$agent 尚未返回任何模型。';
  }

  @override
  String settingsProvidersConnectedCount(int count) {
    return '已连接 ($count)';
  }

  @override
  String settingsProvidersNotConnectedCount(int count) {
    return '未连接 ($count)';
  }

  @override
  String get settingsProvidersCodingAgents => '编程代理';

  @override
  String get settingsProvidersLoadingAgents => '正在加载编程代理';

  @override
  String get settingsProvidersOpenAiCompatible => '兼容 OpenAI';

  @override
  String get settingsProvidersDeleteTooltip => '删除提供商';

  @override
  String get settingsProvidersConnectBridge => '连接桥接';

  @override
  String get settingsProvidersLocalApiSection => '兼容 OpenAI 的本地 API';

  @override
  String get settingsProvidersOnDevice => '本机';

  @override
  String get settingsProvidersNetworkHost => '网络主机';

  @override
  String get settingsProvidersDisconnected => '未连接';

  @override
  String get settingsProvidersModelStore => '模型商店';

  @override
  String get settingsProvidersRetryConnection => '重试连接';

  @override
  String get settingsProvidersNoOllamaModels => '未找到 Ollama 模型。';

  @override
  String get settingsProvidersModelSettingsTooltip => '模型设置';

  @override
  String get settingsProvidersDeleteModelTooltip => '删除模型';

  @override
  String get connectedApps => '已连接的应用';

  @override
  String connectedAppRemove(String app) {
    return '移除 $app';
  }

  @override
  String get settingsProvidersLocalApiServer => '本地 API 服务器';

  @override
  String get settingsProvidersPortLabel => '端口';

  @override
  String get settingsProvidersLocalhostOnly => '仅限本机访问';

  @override
  String get settingsProvidersAllowedOrigins => '允许的浏览器来源';

  @override
  String get settingsProvidersServerApiKey => '服务器 API 密钥';

  @override
  String get settingsProvidersApiKeyCopied => '已复制 API 密钥';

  @override
  String get settingsProvidersModelAuto => '自动';

  @override
  String get settingsProvidersSyncModelsTooltip => '从后端同步模型';

  @override
  String get settingsProvidersFolderLabel => '文件夹';

  @override
  String get settingsProvidersReasoningEffort => '推理强度';

  @override
  String get settingsProvidersBridgeOffline => '桥接离线';

  @override
  String get settingsProvidersNotInstalled => '未安装';

  @override
  String get settingsProvidersSetup => '设置';

  @override
  String get settingsProvidersChatGptSignedIn => '已登录 · 正在使用 ChatGPT 套餐';

  @override
  String settingsProvidersChatGptSignInFailed(String error) {
    return 'ChatGPT 登录失败：$error';
  }

  @override
  String get settingsProvidersChatGptSignedOut => '已退出 ChatGPT 登录';

  @override
  String get settingsProvidersSignedIn => '已登录';

  @override
  String settingsProvidersReasoningLevels(String levels) {
    return '推理：$levels';
  }

  @override
  String get settingsPromptsTemplatesTitle => '提示词与模板';

  @override
  String get settingsManageAiPersonas => '管理 AI 角色';

  @override
  String get settingsManageAgentSkills => '管理代理技能';

  @override
  String get settingsManageSystemPrompts => '管理系统提示词';

  @override
  String get settingsMessageTemplates => '消息模板';

  @override
  String get settingsPromptEnhancer => '提示词优化器';

  @override
  String get settingsEnhancerModel => '优化模型';

  @override
  String get settingsViewEnhancerPrompt => '查看优化提示词';

  @override
  String get settingsNoVerifiedModelsAvailable =>
      '没有可用的已验证本地模型、Ollama 模型或已配置的远程模型。';

  @override
  String get settingsNoneDisabled => '无（已禁用）';

  @override
  String get settingsEnhancerSystemPromptTitle => '优化器系统提示词';

  @override
  String get settingsEnhancerPromptIntro => '此提示词用于指示 AI 如何优化你的提示词：';

  @override
  String get settingsEnhancerPromptNote => '此提示词已针对最佳效果进行优化。为确保稳定的优化质量，已禁用编辑。';

  @override
  String get settingsKnowledgeBase => '知识库';

  @override
  String get settingsWebSearchProviders => '网页搜索提供商';

  @override
  String get settingsChatsDataTitle => '对话与数据';

  @override
  String get settingsAutoSaveChats => '自动保存对话';

  @override
  String get settingsExportData => '导出数据';

  @override
  String get settingsImportData => '导入数据';

  @override
  String get settingsStarredMessages => '星标消息';

  @override
  String get settingsMediaGallery => '媒体库';

  @override
  String get settingsTagManagement => '标签管理';

  @override
  String get settingsClearAllHistory => '清空所有历史记录';

  @override
  String get settingsClearAllHistoryTitle => '清空所有历史记录？';

  @override
  String get settingsClearAllHistoryBody => '所有本地对话都将被永久删除，此操作无法撤销。';

  @override
  String get settingsClearPermanently => '永久清空';

  @override
  String get settingsHistoryCleared => '已清空历史记录';

  @override
  String get settingsTurnOffAutoUpdatesTitle => '关闭自动更新？';

  @override
  String get settingsTurnOffAutoUpdatesBody =>
      'Blorple 将不再自动检测 GitHub 上的新版本，你需要手动检查更新。';

  @override
  String get settingsTurnOff => '关闭';

  @override
  String get settingsKeepOn => '保持开启';

  @override
  String settingsUpdateCheckError(String error) {
    return '检查更新出错：$error';
  }

  @override
  String settingsVersion(String version) {
    return '版本 $version';
  }

  @override
  String get settingsLatestVersion => '当前已是最新版本。';

  @override
  String get settingsSystemUpdatesTitle => '系统与更新';

  @override
  String get settingsInferenceBenchmark => '推理性能测试';

  @override
  String get settingsDiagnostics => '诊断';

  @override
  String get settingsUserDisplayProfile => '用户资料';

  @override
  String get settingsActivityHistoryLog => '活动历史日志';

  @override
  String get settingsUsageStatistics => '使用统计';

  @override
  String get settingsDebugErrorLog => '调试错误日志';

  @override
  String get settingsUpdatesSection => '更新';

  @override
  String get settingsAutoCheckUpdates => '自动检查更新';

  @override
  String get settingsCheckUpdatesNow => '立即检查更新';

  @override
  String get settingsViewReleasesGithub => '在 GitHub 上查看版本';

  @override
  String get settingsBenchmarkTitle => '性能基准测试';

  @override
  String get settingsBenchmarkShareTooltip => '分享测试结果';

  @override
  String get settingsBenchmarkClearHistoryTooltip => '清空历史记录';

  @override
  String get settingsBenchmarkClearHistoryTitle => '清空测试历史记录？';

  @override
  String get settingsBenchmarkClearHistoryBody => '这将删除所有历史本地性能日志。';

  @override
  String get settingsBenchmarkTargetModel => '测试目标模型';

  @override
  String get settingsBenchmarkNoModels =>
      '未下载或连接任何模型。请前往模型目录下载模型，或启动 Ollama 后再运行测试。';

  @override
  String settingsBenchmarkRuntimeNote(String backend) {
    return '运行环境：$backend。网络行为遵循已配置的端点和严格离线策略。';
  }

  @override
  String settingsBenchmarkLoadModelsError(String error) {
    return '加载模型出错：$error';
  }

  @override
  String get settingsBenchmarkScenario => '测试场景';

  @override
  String get settingsBenchmarkQuickTest => '快速测试';

  @override
  String get settingsBenchmarkComplexReasoning => '复杂推理';

  @override
  String get settingsBenchmarkCustomPrompt => '自定义提示词';

  @override
  String get settingsBenchmarkCustomPromptHint => '输入自定义测试提示词...';

  @override
  String get settingsBenchmarkStartTest => '开始性能测试';

  @override
  String get settingsBenchmarkCompare => '比较 CPU 和 GPU';

  @override
  String get settingsBenchmarkProcessorTest => '处理器';

  @override
  String settingsBenchmarkProcessorDetail(
      String firstWord, String ready, String memory) {
    return '首个词 $firstWord 秒 · $ready 秒就绪 · $memory GB';
  }

  @override
  String settingsBenchmarkRanOn(String processor) {
    return '在 $processor 上运行';
  }

  @override
  String get settingsBenchmarkWrongAnswer => '回答错误';

  @override
  String get settingsBenchmarkDidNotRun => '未能运行';

  @override
  String get settingsBenchmarkSelectModelFirst => '请先选择或下载模型。';

  @override
  String get settingsBenchmarkConnecting => '正在连接模型...';

  @override
  String get settingsBenchmarkMeasuringTtft => '正在运行测试提示词（测量 TTFT）...';

  @override
  String get settingsBenchmarkGenerating => '正在生成令牌...';

  @override
  String get settingsBenchmarkCompleted => '已完成！';

  @override
  String get settingsBenchmarkLiveSpeed => '实时速度';

  @override
  String settingsBenchmarkApproxTokens(int count) {
    return '约 $count 令牌';
  }

  @override
  String get settingsBenchmarkApproxLiveTokens => '约实时令牌数';

  @override
  String get settingsBenchmarkElapsedTime => '已用时间';

  @override
  String get settingsBenchmarkLatestResults => '最新结果';

  @override
  String get settingsBenchmarkGenerationSpeed => '生成速度';

  @override
  String get settingsBenchmarkTimeToFirstToken => '首令牌延迟';

  @override
  String get settingsBenchmarkEstimatedOutput => '估算输出量';

  @override
  String get settingsBenchmarkMeasuredOutput => '实测输出量';

  @override
  String get settingsBenchmarkTotalDuration => '总耗时';

  @override
  String get settingsBenchmarkCopyReport => '复制兼容性报告';

  @override
  String get settingsBenchmarkCopyReportNote =>
      '将硬件信息和这些速度数据复制到剪贴板。不包含提示词或输出内容，也不会上传任何数据；如有需要可粘贴到 GitHub 报告中。';

  @override
  String get settingsBenchmarkHistory => '测试历史';

  @override
  String get settingsBenchmarkNoPastRuns => '暂无历史记录';

  @override
  String settingsBenchmarkHistoryModel(String model, String promptType) {
    return '模型：$model ($promptType)';
  }

  @override
  String settingsBenchmarkHistoryDate(String date) {
    return '日期：$date';
  }

  @override
  String settingsBenchmarkHistoryBackend(String backend, String device) {
    return '后端：$backend · 设备：$device';
  }

  @override
  String settingsBenchmarkHistoryThermal(
      String backend, String device, String thermal) {
    return '后端：$backend · 设备：$device · 温控：$thermal';
  }

  @override
  String get settingsBenchmarkTokenCountEstimated => '令牌数为估算值。';

  @override
  String get settingsBenchmarkReportCopied =>
      '已复制报告。未上传任何内容；如需分享，可粘贴到 GitHub 兼容性报告中。';

  @override
  String settingsBenchmarkReportFailed(String error) {
    return '无法生成报告：$error';
  }

  @override
  String get settingsSystem => '系统';

  @override
  String get settingsFormatCsv => 'CSV (Excel/表格)';

  @override
  String settingsExportFailed(String error) {
    return '导出失败：$error';
  }

  @override
  String get settingsTopK => 'Top K';

  @override
  String get settingsTopPHint => '通过核采样控制生成内容的多样性。';

  @override
  String get settingsActivityTitle => '活动审计记录';

  @override
  String get settingsActivityExportTitle => '导出活动日志';

  @override
  String get settingsActivityFormatJson => 'JSON（原始数据）';

  @override
  String get settingsActivityExportCsvSubject => '活动日志 (CSV)';

  @override
  String get settingsActivityExportJsonSubject => '活动日志 (JSON)';

  @override
  String get settingsActivityExportShareText => 'Blorple 活动日志';

  @override
  String get settingsActivityExportTooltip => '导出日志';

  @override
  String get settingsActivityClearTooltip => '清空日志';

  @override
  String get settingsActivitySearchHint => '搜索日志...';

  @override
  String get settingsActivityFilterPrompts => '提示词';

  @override
  String get settingsActivityEmpty => '暂无活动日志';

  @override
  String get settingsActivityNoMatches => '未找到匹配的日志';

  @override
  String get settingsActivityCopied => '日志详情已复制到剪贴板';

  @override
  String get settingsActivityYesterday => '昨天';

  @override
  String get settingsActivityClearTitle => '清空审计记录？';

  @override
  String get settingsActivityClearBody => '这将永久删除你的全部活动历史，此操作无法撤销。';

  @override
  String get settingsPromptLabTitle => '提示词实验室';

  @override
  String settingsPromptLabTokensEstimated(int count) {
    return '约 $count 个输出令牌';
  }

  @override
  String settingsPromptLabTokensMeasured(int count) {
    return '$count 个实测输出令牌';
  }

  @override
  String get settingsPromptLabTokensUnavailable => '输出令牌数不可用';

  @override
  String settingsPromptLabRateEstimated(String rate) {
    return '$rate 令牌/秒（估算值）';
  }

  @override
  String settingsPromptLabRate(String rate) {
    return '$rate 令牌/秒';
  }

  @override
  String get settingsPromptLabSpeedUnavailable => '令牌速度不可用';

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
    return '模型：$model\n延迟：$latencyMs ms\n指标：$tokens · $rate\n已应用参数：temperature $temperature, top_p $topP, top_k $topK, max_tokens $maxTokens';
  }

  @override
  String settingsPromptLabFailed(String error) {
    return '实验失败：$error';
  }

  @override
  String settingsPromptLabLoadError(String error) {
    return '无法加载模型：$error';
  }

  @override
  String get settingsPromptLabNoModel => '暂无可运行模型';

  @override
  String get settingsPromptLabModelHeader => '模型';

  @override
  String get settingsPromptLabSelectModel => '选择模型';

  @override
  String get settingsPromptLabSystemPrompt => '系统提示词';

  @override
  String get settingsPromptLabUserPrompt => '用户提示词模板';

  @override
  String settingsPromptLabTopicHelper(String placeholder) {
    return '使用 $placeholder 插入下方变量。';
  }

  @override
  String get settingsPromptLabVariableValue => '变量值';

  @override
  String get settingsPromptLabTempHint => '数值越高，回复越有创意和变化。';

  @override
  String get settingsPromptLabTopKHint => '将令牌选择限制在概率最高的前 K 个候选词。';

  @override
  String get settingsPromptLabRunning => '运行中…';

  @override
  String get settingsPromptLabRun => '运行实验';

  @override
  String get settingsPromptLabOutput => '实验输出';

  @override
  String get settingsAppearanceTitle => '外观与主题';

  @override
  String get settingsAppearanceTheme => '主题';

  @override
  String get settingsAppearanceUserBubbleColor => '用户气泡颜色';

  @override
  String get settingsAppearanceTypographyLayout => '排版与布局';

  @override
  String get settingsAppearanceFontSize => '字体大小';

  @override
  String get settingsAppearanceBubbleRadius => '气泡圆角';

  @override
  String get settingsAppearancePadding => '边距';

  @override
  String get settingsAppearanceBehavior => '行为';

  @override
  String get settingsAppearanceHapticFeedback => '触感反馈';

  @override
  String get settingsAppearanceShowAvatars => '显示头像';

  @override
  String get settingsAppearanceAnimatedIcons => '动态图标';

  @override
  String get settingsAppearanceAsciiAnimations => 'ASCII 动画';

  @override
  String get settingsAppearancePreviewUser => '嗨！新设计看起来怎么样？';

  @override
  String get settingsAppearancePreviewAi => '简洁的液态玻璃效果，支持实时预览。';

  @override
  String settingsAppearancePresetSemantic(String name) {
    return '$name 预设';
  }

  @override
  String get settingsAppearanceLight => '浅色';

  @override
  String get settingsAppearanceDark => '深色';

  @override
  String settingsAppearanceThemeSemantic(String theme) {
    return '$theme 主题';
  }

  @override
  String get settingsPresetOceanMist => '海雾青';

  @override
  String get settingsPresetSageStone => '鼠尾草石';

  @override
  String get settingsPresetSandstone => '砂岩';

  @override
  String get settingsPresetArcticBlue => '极地蓝';

  @override
  String get settingsPresetButtercream => '奶油黄';

  @override
  String get settingsPresetEucalyptus => '桉树绿';

  @override
  String get settingsPresetTerracotta => '陶土红';

  @override
  String get settingsPresetWarmLinen => '暖亚麻';

  @override
  String get settingsPresetSeafoam => '海沫绿';

  @override
  String get settingsPresetSoftGraphite => '柔石墨';

  @override
  String get settingsBadgeLan => '局域网';

  @override
  String get settingsBadgeApp => '应用';

  @override
  String get settingsBadgeInternet => '互联网';

  @override
  String get settingsConnectorsToolsTab => '工具';

  @override
  String get settingsConnectorsAppPermissionsTab => '应用权限';

  @override
  String get settingsToolsContextDevice => '上下文与设备';

  @override
  String get settingsToolsProductivityKnowledge => '效率与知识';

  @override
  String get settingsToolsLocalFolderVault => '本地文件夹 / 知识库';

  @override
  String get settingsToolsAgentsAutomation => '代理与自动化';

  @override
  String get settingsToolsLinksLocalNetwork => '链接与局域网';

  @override
  String get settingsToolsLocalApiLan => '本地 API / 局域网端点';

  @override
  String get settingsToolsLoopbackBlocked => '仅限回环 · 已被严格离线模式阻止';

  @override
  String get settingsToolsAlwaysOnTelemetry => '常驻日期、时间与设备状态';

  @override
  String settingsToolsTelemetryPreview(
      String date, String time, String battery, String thermal) {
    return '$date · $time · 电量 $battery% · $thermal';
  }

  @override
  String settingsToolsScopedPersonas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个角色',
    );
    return '$_temp0';
  }

  @override
  String get settingsAppPermsBanner =>
      'Blorple 会检测手机上实际的默认应用。点击任意应用即可配置读写权限、授予系统权限，或解锁 Android 受限设置。';

  @override
  String get settingsAppPermsDefaultApp => '默认应用';

  @override
  String settingsAppPermsNotFound(String appType) {
    return '未找到用于 $appType 的应用';
  }

  @override
  String get settingsPromptCreated => '已创建提示词';

  @override
  String get settingsPromptUpdated => '已更新提示词';

  @override
  String get settingsPromptDeleteTitle => '删除提示词？';

  @override
  String settingsPromptDeleteBody(String title) {
    return '确定要删除“$title”吗？';
  }

  @override
  String get settingsPromptNewTitle => '新建系统提示词';

  @override
  String get settingsPromptEditTitle => '编辑提示词';

  @override
  String get settingsPromptDeleteTooltip => '删除提示词';

  @override
  String get settingsPromptDetailsHeader => '提示词详情';

  @override
  String get settingsPromptTitleHint => '例如：Python 专家、创意写手';

  @override
  String get settingsPromptTitleRequired => '请输入标题';

  @override
  String get settingsPromptInstructionsHeader => '指令';

  @override
  String get settingsPromptInstructionsSubtitle => '为 AI 模型定义角色和规则。';

  @override
  String get settingsPromptContentHint => '你是一位乐于助人的助手，擅长...';

  @override
  String get settingsPromptContentRequired => '请输入提示词内容';

  @override
  String get settingsPrivacyTitle => '隐私与网络中心';

  @override
  String get settingsPrivacyStrictOfflineActive => '严格离线模式已开启';

  @override
  String get settingsPrivacyLocalFirstActive => '本地优先推理已启用';

  @override
  String get settingsPrivacyStrictOffline => '严格离线模式';

  @override
  String get settingsPrivacyExternalSection => '外部连接与服务';

  @override
  String get settingsPrivacyAutoGithubUpdate => '自动检查 GitHub 更新';

  @override
  String get settingsPrivacyTurnOffUpdatesBody =>
      'Blorple 将不再自动检测 GitHub 上的新版本，你需要手动检查更新。';

  @override
  String get settingsPrivacyHfDiscovery => 'Hugging Face 模型发现';

  @override
  String get settingsPrivacyWebSearch => '网页搜索';

  @override
  String get settingsPrivacyGithubSkills => 'GitHub 技能安装';

  @override
  String get settingsPrivacyBundledFonts => '内置本地字体';

  @override
  String get settingsPrivacyOfflineOnly => '仅离线';

  @override
  String get settingsNetworkAuditTitle => '网络审计日志';

  @override
  String get settingsShare => '分享';

  @override
  String get settingsCopiedToClipboard => '已复制到剪贴板';

  @override
  String get settingsDiagnosticsCopied => '已复制诊断信息';

  @override
  String get settingsDiagnosticsShareSubject => 'Blorple 诊断信息';

  @override
  String get settingsDiagnosticsClearTitle => '清空诊断记录？';

  @override
  String get settingsDiagnosticsClearBody => '从此设备删除所有已保存的回合诊断信息。';

  @override
  String get settingsDiagnosticsCleared => '已清空诊断记录';

  @override
  String get settingsDiagnosticsEmpty => '暂无诊断记录';

  @override
  String settingsDiagnosticsTokensInOut(String input, String output) {
    return '输入 $input / 输出 $output';
  }

  @override
  String settingsDiagnosticsMsgCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条消息',
    );
    return '$_temp0';
  }

  @override
  String get settingsDiagnosticsDropped => '已丢弃';

  @override
  String get settingsDiagnosticsCompacted => '已压缩';

  @override
  String settingsDiagnosticsDroppedCount(int count) {
    return '已丢弃 $count';
  }

  @override
  String settingsDiagnosticsCompactedCount(int count) {
    return '已压缩 $count';
  }

  @override
  String settingsDiagnosticsTemplate(String template) {
    return '模板 $template';
  }

  @override
  String settingsDiagnosticsThermal(String thermal) {
    return '温控 $thermal';
  }

  @override
  String get settingsNotesDeleteTitle => '删除笔记？';

  @override
  String settingsNotesDeleteBody(String title) {
    return '“$title”将从此设备中移除。';
  }

  @override
  String get settingsNotesEmpty => '暂无笔记';

  @override
  String get settingsNotesActionsTooltip => '笔记操作';

  @override
  String get settingsNotesCopied => '已复制笔记。';

  @override
  String get settingsNotesCopyText => '复制文本';

  @override
  String get settingsNotesRequiredError => '笔记需要同时包含标题和正文内容。';

  @override
  String get settingsNotesEditTitle => '编辑笔记';

  @override
  String get settingsPromptsLibraryTitle => '系统提示词库';

  @override
  String get settingsPromptsAddTooltip => '添加新提示词';

  @override
  String get settingsPromptsEmptyTitle => '暂无已保存的提示词';

  @override
  String get settingsPromptsEmptyBody => '创建自定义系统提示词，\n以便在对话中重复使用。';

  @override
  String get settingsPromptsCreateButton => '创建提示词';

  @override
  String get settingsStrictOfflineShort => '严格离线';

  @override
  String get settingsRefresh => '刷新';

  @override
  String get settingsDocsTitle => '文档';

  @override
  String get settingsDocsTermuxMarkdown =>
      '# Termux 设置指南\n\n## 什么是 Termux\nTermux 无需 root 权限即可在 Android 上提供终端和 Linux 软件包环境。它是一款独立维护的高级应用；Blorple 不会安装、更新或控制它。\n\n## 从官方渠道安装\n\n- 使用 [Termux F-Droid 页面](https://f-droid.org/packages/com.termux/) 或 [官方 GitHub 发布页](https://github.com/termux/termux-app/releases)。\n- 请参考最新版本的发布说明，不要直接套用本文中的 APK 文件名。\n- Termux 及其所有插件必须从同一来源安装。不同来源的签名密钥不同，混装会导致不兼容。\n- 当前软件包支持需要 Android 7 或更高版本。\n\n## 初始设置\n\n安装后更新软件包索引：\n\n```bash\npkg update\npkg upgrade\n```\n\n仅在需要时请求共享存储权限：\n\n```bash\ntermux-setup-storage\n```\n\n这会授予 Termux 访问设备共享存储的权限；仅将 Blorple 连接到服务器并不需要此权限。\n\n## 常用命令\n\n- 安装软件包：`pkg install <package-name>`\n- 搜索软件包：`pkg search <query>`\n- 更新已安装软件包：`pkg upgrade`\n- 查看存储空间：`df -h`\n- 仓库访问失败时更换镜像源：`termux-change-repo`\n\n## 重要说明\n\nOllama 官方文档列出的支持平台为 macOS、Windows 和 Linux，并未将 Android 或 Termux 列为官方支持平台。因此任何 Termux 构建都属于社区或实验性方案，其命令和兼容性可能会变化。Blorple 可以连接可用的 HTTP 端点，但不对 Termux 版 Ollama 构建提供认证。\n\n## 更多信息\n\n- [Termux 官方应用仓库](https://github.com/termux/termux-app)\n- [Termux 软件包仓库](https://github.com/termux/termux-packages)\n';

  @override
  String get settingsDocsOllamaMarkdown =>
      '# 连接到 Ollama\n\n## 支持的主机平台\n\nOllama 官方快速入门支持 macOS、Windows 和 Linux。请在受信任的电脑上按 [Ollama 官方文档](https://docs.ollama.com/quickstart) 安装并启动它，然后验证主机能否列出已安装的模型：\n\n```bash\nollama list\n```\n\nBlorple 会直接发现所选端点实际返回的模型，而不会硬编码推荐列表，因为模型可用性、内存需求、格式与能力都在不断变化。\n\n## 连接 Blorple\n\n1. 打开 **设置 > 提供商 > Ollama**。\n2. 输入基础地址，通常为 `http://HOST_IP:11434`。\n3. 开始对话前先进行连接测试。\n4. 刷新模型列表并选择端点返回的模型。\n\n`localhost` 和 `127.0.0.1` 指的是 Android 设备本身。当 Ollama 运行在另一台电脑上时，请使用该电脑的局域网私有 IP 地址。\n\n## 谨慎开放局域网访问\n\nOllama 默认绑定在 `127.0.0.1:11434`。官方常见问题说明了如何使用 `OLLAMA_HOST` 开放网络访问。请使用系统防火墙限制访问，且仅在受信任的网络中使用；明文 HTTP 端点不具备面向公网的安全认证边界。\n\nBlorple 会将提示词、对话上下文和请求的嵌入文本发送到你配置的端点，这些请求会显示在应用的网络审计中。**严格离线模式会阻止所有非回环的 Ollama 端点**，包括私有局域网主机。\n\n## 模型与资源建议\n\n- 使用 `ollama list` 查看已安装模型；按最新的 Ollama 文档添加或移除模型。\n- 仅凭模型大小无法判断是否能流畅运行。上下文长度、量化方式、可用内存、后端支持和温控限制都很重要。\n- 建议先从适合主机内存的小型量化模型开始，在自己的硬件上验证输出质量和延迟。\n- Ollama 可能提供云端功能。如果你需要完全本地运行的主机，请查阅其最新的隐私与纯本地设置。\n\n## 故障排查\n\n- 确认主机上的 Ollama 正在运行。\n- 确认手机和主机在同一网络中可以互通。\n- 检查主机防火墙设置和绑定地址。\n- 不要对运行在其他设备上的服务器使用 `localhost`。\n- 检查严格离线模式和网络审计日志；在未明确连接用途前不要关闭它。\n\n## 更多信息\n\n- [Ollama 快速入门](https://docs.ollama.com/quickstart)\n- [Ollama API 参考](https://docs.ollama.com/api/introduction)\n- [Ollama 网络常见问题](https://docs.ollama.com/faq)\n';

  @override
  String settingsStatsLoadError(String error) {
    return '加载统计数据出错：$error';
  }

  @override
  String get settingsStatsTotalChats => '对话总数';

  @override
  String get settingsStatsMessages => '消息数';

  @override
  String get settingsStatsThisWeek => '本周';

  @override
  String get settingsStatsNever => '从未';

  @override
  String get settingsStatsLastActivity => '最近活动';

  @override
  String get settingsStatsLastActiveSession => '上次活跃会话';

  @override
  String get settingsStatsModelPreference => '模型偏好';

  @override
  String get settingsStatsNoModelUsage => '暂无模型使用数据。';

  @override
  String get settingsNetworkAuditEmpty => '本次会话未记录任何外部连接。';

  @override
  String get settingsNetworkAuditPurposePaired => '已配对电脑';

  @override
  String get settingsNetworkAuditPurposeDiscovery => '正在查找电脑';

  @override
  String get settingsStateOn => '开';

  @override
  String get settingsStateOff => '关';

  @override
  String get settingsStateActive => '当前';

  @override
  String get settingsLoadingEllipsis => '加载中…';

  @override
  String get settingsChange => '更改';

  @override
  String get settingsOptionalLower => '可选';

  @override
  String get settingsMcpServerUrlLabel => '服务器地址';

  @override
  String settingsWebSearchPaused(String reason) {
    return '已暂停 · $reason';
  }

  @override
  String get settingsWebSearchCoolingDown => '冷却中';

  @override
  String get settingsWebSearchKeySaved => '已保存密钥';

  @override
  String get settingsWebSearchAddYourKey => '添加你的密钥';

  @override
  String get settingsWebSearchServerSet => '已设置服务器';

  @override
  String get settingsWebSearchAddYourServer => '添加你的服务器';

  @override
  String get settingsWebSearchReadyKeySaved => '就绪 · 已保存密钥';

  @override
  String get settingsWebSearchReadyNoKey => '就绪 · 无需密钥';

  @override
  String get settingsWebSearchSectionTitle => '网页搜索与研究';

  @override
  String get settingsWebSearchActiveSearch => '当前搜索';

  @override
  String settingsWebSearchAutoFirst(String provider) {
    return '自动 · 优先 $provider';
  }

  @override
  String get settingsWebSearchNothingSetUp => '尚未配置';

  @override
  String get settingsWebSearchBehaviour => '搜索行为';

  @override
  String get settingsWebSearchGroupFree => '免费与自托管';

  @override
  String get settingsWebSearchGroupAi => 'AI 搜索 · 使用你的密钥';

  @override
  String get settingsWebSearchGroupGoogle => 'Google 结果与检索增强 · 使用你的密钥';

  @override
  String get settingsWebSearchNativeGrounding => '模型自带网页搜索';

  @override
  String get settingsWebSearchGroupEnterprise => '企业级 · 使用你的密钥';

  @override
  String get settingsWebSearchGroupReaders => '网页阅读器';

  @override
  String get settingsWebSearchGroupMcp => 'MCP 服务器';

  @override
  String get settingsWebSearchAddMcpServer => '添加 MCP 搜索服务器';

  @override
  String settingsWebSearchReadError(String error) {
    return '无法读取网页搜索设置：$error';
  }

  @override
  String settingsWebSearchProviderSaved(String name) {
    return '已保存 $name';
  }

  @override
  String settingsWebSearchTestReaderOk(int count) {
    return '已读取测试页面：$count 个字符。';
  }

  @override
  String get settingsWebSearchTestNoResults => '已连接，但未返回结果。';

  @override
  String settingsWebSearchTestResults(int count, int ms, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条结果，耗时 $ms ms · $title',
    );
    return '$_temp0';
  }

  @override
  String get settingsWebSearchPageReader => '网页阅读器';

  @override
  String get settingsWebSearchUseForPages => '用于读取网页';

  @override
  String get settingsWebSearchUseForSearch => '用于网页搜索';

  @override
  String get settingsWebSearchServerAddress => '服务器地址';

  @override
  String get settingsWebSearchSearxngHelp =>
      '留空将使用 http://localhost:8080。服务器设置中必须启用 JSON 输出。';

  @override
  String get settingsWebSearchCrawl4aiHelp =>
      'Crawl4AI Docker 服务器（默认端口 11235）。';

  @override
  String settingsWebSearchKeySavedHint(String suffix) {
    return '已保存 ••••$suffix · 输入可替换';
  }

  @override
  String get settingsWebSearchShowKey => '显示密钥';

  @override
  String get settingsWebSearchHideKey => '隐藏密钥';

  @override
  String settingsWebSearchKeyStorageNote(String host) {
    return '加密存储在此手机的安全存储中，仅发送给 $host。';
  }

  @override
  String get settingsWebSearchSerpZoneLabel => 'SERP 区域名称';

  @override
  String get settingsWebSearchProjectIdLabel => '项目 ID（可选）';

  @override
  String get settingsWebSearchTesting => '测试中…';

  @override
  String get settingsWebSearchTest => '测试';

  @override
  String get settingsWebSearchUseAsActive => '设为当前搜索';

  @override
  String get settingsWebSearchAddKeyToUse => '添加密钥以使用此搜索';

  @override
  String get settingsWebSearchGetKey => '获取密钥';

  @override
  String get settingsWebSearchDocs => '文档';

  @override
  String get settingsWebSearchRemoveKey => '移除密钥';

  @override
  String get settingsWebSearchOrderFreeOnly => '仅免费';

  @override
  String get settingsWebSearchOrderKeysFirst => '密钥优先';

  @override
  String get settingsWebSearchOrderAutoDesc =>
      '优先使用当前搜索，其次是你配置密钥的服务、自建服务器和免费备选。';

  @override
  String get settingsWebSearchOrderFreeDesc => '仅使用你的自建服务器和无需密钥的服务，绝不使用密钥。';

  @override
  String get settingsWebSearchOrderKeysDesc => '优先使用所有已配置密钥的提供商，再使用免费服务。';

  @override
  String get settingsWebSearchReadPages => '读取结果页面';

  @override
  String get settingsWebSearchOnePage => '1 页';

  @override
  String get settingsWebSearchFreeFallbacks => '免费备选';

  @override
  String get settingsWebSearchBudgetPerTurn => '每轮搜索次数上限';

  @override
  String get settingsWebSearchOneCall => '1 次';

  @override
  String get settingsWebSearchAllowlistLabel => '网页阅读器域名白名单（可选）';

  @override
  String get settingsWebSearchAllowlistHint =>
      'wikipedia.org, docs.flutter.dev（留空 = 不限）';

  @override
  String get settingsWebSearchRegionLabel => '地区（可选）';

  @override
  String get settingsWebSearchTryIt => '试一试';

  @override
  String get settingsWebSearchTestQueryLabel => '测试搜索';

  @override
  String get settingsWebSearchSearching => '搜索中…';

  @override
  String get settingsWebSearchRunTest => '运行测试搜索';

  @override
  String get settingsWebSearchNoResults => '无结果。';

  @override
  String settingsWebSearchTestAnswered(int count, String provider) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '由 $provider 返回了 $count 条结果。',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpFound(int count, String tool) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已连接 · $count 个工具 · 已找到“$tool”。',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpMissing(String tool, String tools) {
    return '已连接，但未提供“$tool”。可用工具：$tools';
  }

  @override
  String get settingsWebSearchAddMcpTitle => '添加 MCP 服务器';

  @override
  String get settingsWebSearchMcpServer => 'MCP 服务器';

  @override
  String get settingsWebSearchToolNameLabel => '搜索工具名称';

  @override
  String get settingsWebSearchAccessTokenLabel => '访问令牌（可选）';

  @override
  String settingsWebSearchSentAsHint(String header) {
    return '通过 $header 发送';
  }

  @override
  String get settingsWebSearchQueryArgLabel => '查询参数名';

  @override
  String get settingsWebSearchCountArgLabel => '数量参数名';

  @override
  String get settingsWebSearchTokenHeaderLabel => '令牌请求头名称';

  @override
  String get settingsWebSearchChecking => '检查中…';

  @override
  String get settingsWebSearchCheck => '检查';

  @override
  String get settingsWebSearchRemoveServer => '移除服务器';

  @override
  String settingsWebSearchPickerYourKey(String tier) {
    return '你的密钥 · $tier';
  }

  @override
  String get settingsWebSearchPickerFree => '免费 · 无需密钥';

  @override
  String get settingsWebSearchTitle => '网页搜索';

  @override
  String get settingsWebSearchOffTitle => '网页搜索已关闭';

  @override
  String get settingsWebSearchOpenPrivacy => '打开隐私与网络';

  @override
  String get settingsWebSearchNoneSetUpTitle => '尚未设置网页搜索';

  @override
  String get settingsWebSearchNoneSetUpEmpty => '请在下方配置一个提供商，让模型可以进行搜索。';

  @override
  String get settingsWebSearchNoneSetUpPick => '在下方选择一个。免费选项可直接使用；添加密钥可获得更好结果。';

  @override
  String get settingsWebSearchSetUpAnother => '配置其他提供商';

  @override
  String get settingsWebSearchAddKeyShort => '添加密钥';

  @override
  String get settingsWebSearchAddServerShort => '添加服务器';

  @override
  String get settingsWebSearchUseWebSearch => '使用网页搜索';

  @override
  String get settingsWebSearchAllConnectors => '所有连接器';

  @override
  String get settingsToolPolicyAutoRun => '自动运行';

  @override
  String get settingsAppConnCapabilities => '功能权限';

  @override
  String get settingsAppConnDefaultPolicy => '默认执行策略';

  @override
  String get settingsAppConnConfirmCard => '确认卡片';

  @override
  String get settingsAppConnRequesting => '请求中...';

  @override
  String get settingsAppConnGrantPermission => '授予权限';

  @override
  String get settingsAppConnAndroidAppInfo => 'Android 应用信息';

  @override
  String get settingsAppConnRestrictedTitle => 'Android 受限设置（侧载 APK）';

  @override
  String get settingsAppConnRestrictedSteps =>
      '1. 点击下方的“打开应用信息”\n2. 点击右上角 ⋮ 菜单（在 HyperOS/MIUI 上请滑到底部）\n3. 点击“允许受限设置”，然后返回此页面';

  @override
  String get settingsAppConnOpenAppInfo => '打开应用信息';

  @override
  String get settingsCapCalendarReadTitle => '读取日程';

  @override
  String get settingsCapCalendarReadSub => '离线查询即将到来的日历日程';

  @override
  String get settingsCapCalendarWriteTitle => '创建与编辑日程';

  @override
  String get settingsCapCalendarWriteSub => '确认后插入日历日程';

  @override
  String get settingsCapSmsDraftTitle => '通过短信应用草拟（无需权限）';

  @override
  String get settingsCapSmsDraftSub => '打开信息应用并填好草稿内容';

  @override
  String get settingsCapSmsReadTitle => '直接读取短信（可选）';

  @override
  String get settingsCapSmsReadSub => '读取收件箱最近 5 条短信（需要 READ_SMS）';

  @override
  String get settingsCapSmsSendTitle => '直接发送短信（可选）';

  @override
  String get settingsCapSmsSendSub => '内联确认后发送（需要 SEND_SMS）';

  @override
  String get settingsCapClockAlarmTitle => '设置闹钟';

  @override
  String get settingsCapClockAlarmSub => '打开时钟应用并预填闹钟详情';

  @override
  String get settingsCapClockTimerTitle => '设置计时器';

  @override
  String get settingsCapClockTimerSub => '打开时钟应用并准备好倒计时';

  @override
  String get settingsCapContactsReadTitle => '搜索联系人';

  @override
  String get settingsCapContactsReadSub => '只读查询，最多返回 5 位匹配联系人';

  @override
  String get settingsCapEmailDraftTitle => '撰写邮件草稿';

  @override
  String get settingsCapEmailDraftSub => '打开邮件客户端，绝不静默发送';

  @override
  String get settingsCapMapsSearchTitle => '搜索地图';

  @override
  String get settingsCapMapsSearchSub => '打开地图应用查找地点或地址';

  @override
  String get settingsCapPhoneDialTitle => '打开拨号盘';

  @override
  String get settingsCapPhoneDialSub => '填入号码但不直接拨出';

  @override
  String get settingsCapRemindersTitle => '安排本地提醒';

  @override
  String get settingsCapRemindersSub => '创建离线提醒通知';

  @override
  String get settingsMcpNameOptional => '名称（可选）';

  @override
  String get settingsMcpBearerTokenOptional => 'Bearer 令牌（可选）';

  @override
  String get settingsMcpBearerTokenHint => 'Bearer 令牌';

  @override
  String get settingsMcpToolServersTitle => 'MCP 工具服务器';

  @override
  String get settingsMcpDiscoveredZero => '已连接，但此服务器未提供任何工具。';

  @override
  String settingsMcpDiscoveredTools(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已发现 $count 个可用工具。',
    );
    return '$_temp0';
  }

  @override
  String get settingsMcpConnectTitle => '连接 MCP 服务器';

  @override
  String get settingsMcpEditTitle => '编辑 MCP 服务器';

  @override
  String get settingsMcpSaveServer => '保存服务器';

  @override
  String get settingsMcpServerNameLabel => '服务器名称';

  @override
  String get settingsMcpServerUrlLanLabel => '服务器地址（HTTPS 或局域网）';

  @override
  String get settingsMcpAuthTokenOptional => '认证令牌（可选，安全存储）';

  @override
  String get settingsMcpAuthTokenHint => 'Bearer 令牌或 API 密钥';

  @override
  String get settingsMcpTransportHeader => '传输协议';

  @override
  String get settingsMcpAuthHeaderLabel => '认证请求头';

  @override
  String get settingsMcpDiscoveringTools => '正在发现工具…';

  @override
  String get settingsMcpTestDiscoverTools => '测试并发现工具';

  @override
  String settingsMcpDiscoveredToolsHeader(int count) {
    return '已发现的工具 ($count)';
  }

  @override
  String get settingsMcpTokenSecurityNote =>
      '令牌加密保存在设备的安全存储中，除发送到上述地址外绝不离开此设备。';

  @override
  String get settingsExportPasswordError => '两次输入的密码必须一致，且至少包含 8 个字符。';

  @override
  String get settingsExportShareText => 'Blorple 导出文件';

  @override
  String get settingsExportSelectedTitle => '导出所选内容';

  @override
  String settingsExportingChatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '正在导出 $count 个对话',
    );
    return '$_temp0';
  }

  @override
  String get settingsExportFormatLabel => '格式';

  @override
  String get settingsExportContentHeader => '内容';

  @override
  String get settingsExportChats => '导出对话';

  @override
  String get settingsExportPrompts => '导出提示词';

  @override
  String get settingsExportSettings => '导出设置';

  @override
  String get settingsExportSelectOneError => '请至少选择一项要导出的内容。';

  @override
  String get settingsExportBackupPassword => '备份密码';

  @override
  String get settingsExportPasswordHelper => '至少 8 个字符。此密码无法找回。';

  @override
  String get settingsExportConfirmPassword => '确认密码';

  @override
  String get settingsExportCsvInfo => '导出适合电子表格使用的所有对话摘要（ID、标题、模型、日期）。';

  @override
  String get settingsExportReadableInfo => '导出适合阅读或分享的完整对话记录。';

  @override
  String get settingsExportButton => '导出';

  @override
  String get settingsFormatEncryptedBackup => '加密备份 (.pllm)';

  @override
  String get settingsFormatMarkdown => 'Markdown（可读）';

  @override
  String get settingsFormatPdf => 'PDF（文档）';

  @override
  String get settingsImportPasswordFirst => '请先输入备份密码，再选择 .pllm 文件。';

  @override
  String get settingsImportInvalidFormat => '备份格式无效';

  @override
  String settingsImportReadError(String error) {
    return '读取文件出错：$error';
  }

  @override
  String settingsImportSuccessSummary(int chats, int prompts, int settings,
      int personas, int skills, int memories) {
    return '已导入 $chats 个对话、$prompts 条提示词、$settings 项设置、$personas 个角色、$skills 项技能和 $memories 条记忆。';
  }

  @override
  String settingsImportFailed(String error) {
    return '导入失败：$error';
  }

  @override
  String get settingsImportDescription => '恢复加密的 .pllm 备份，或导入旧版纯文本 JSON 导出文件。';

  @override
  String get settingsImportOverwriteNote => '注意：具有相同 ID 的现有项目将被覆盖。';

  @override
  String get settingsImportPasswordLabel => '.pllm 文件的备份密码';

  @override
  String get settingsImportFileFound => '找到备份文件：';

  @override
  String get settingsImportSystemPrompts => '系统提示词';

  @override
  String get settingsImportReadyQuestion => '准备好导入了吗？';

  @override
  String get settingsImportSelectFile => '选择文件';

  @override
  String get settingsImportButton => '导入';

  @override
  String settingsModelSaved(String model) {
    return '已保存 $model 的设置';
  }

  @override
  String get settingsModelSelectPromptTitle => '选择系统提示词';

  @override
  String get settingsModelNoPresets => '未找到预设。请在 设置 > 提示词 中创建。';

  @override
  String settingsModelDialogTitle(String model) {
    return '设置：$model';
  }

  @override
  String get settingsModelLoadPreset => '加载预设';

  @override
  String get settingsModelPromptHint => '输入系统提示词...';

  @override
  String get settingsModelAdvancedParams => '高级参数';

  @override
  String get settingsModelChatGptManagedNote =>
      '正在使用 ChatGPT 套餐。采样滑块（温度、Top P、Top K）由 OpenAI Responses API 为 ChatGPT 套餐模型自动管理。';

  @override
  String get settingsModelTempHint => '数值越高，输出越随机且更有创意。';

  @override
  String get settingsModelTopKHint => '将下一个令牌选择限制在概率最高的前 K 个令牌内。';

  @override
  String get settingsToolExecutionPolicy => '执行策略';

  @override
  String get settingsToolPolicyAskFirst => '先询问';

  @override
  String get settingsToolPolicyDisabled => '已禁用';

  @override
  String get settingsToolPersonaAccess => '角色访问权限';

  @override
  String get settingsToolPersonaScopeHint => '为每个角色限定 3 到 5 个工具，以保持小型本地模型的准确性。';

  @override
  String get settingsToolAllPersonasNote => '对所有角色可用。关闭后可限制仅特定角色使用。';

  @override
  String get settingsToolNoCustomPersonas => '尚未配置自定义角色。';

  @override
  String get settingsToolBadgeAppHandoff => '应用跳转';

  @override
  String get settingsTinyRouterSheetTitle => '快速工具路由器 (270M)';

  @override
  String get settingsTinyRouterUseActive => '使用当前对话模型';

  @override
  String get settingsTinyRouterNoModels => '未安装小型模型。';

  @override
  String get settingsTinyRouterRecommended => '推荐';

  @override
  String get settingsTinyRouterSectionTitle => '快速工具路由器';

  @override
  String get settingsStatsWeeklyActivity => '每周活动';

  @override
  String replyNothingSaved(String service) {
    return '没有任何内容保存到 $service。';
  }

  @override
  String get replyNothingSavedFolder => '没有任何内容保存到该文件夹。';

  @override
  String get settingsManageProfile => '管理个人资料';

  @override
  String get settingsDefaultUserName => 'Blorple 用户';

  @override
  String get settingsCustomizeExperience => '个性化设置';

  @override
  String get settingsThinkingToolsDisplay => '思考与工具显示';

  @override
  String get settingsNotesTitle => '笔记';

  @override
  String get settingsAudioSpeech => '音频与语音';

  @override
  String get settingsAllRecordings => '所有录音';

  @override
  String get settingsSoonBadge => '即将推出';

  @override
  String get settingsChatsLocalData => '对话与本地数据';

  @override
  String get settingsSystemTitle => '系统、基准测试与更新';

  @override
  String get settingsSystemPlayTitle => '系统与基准测试';

  @override
  String get settingsBuyCoffee => '请我喝杯咖啡';

  @override
  String get settingsSponsor => '赞助';

  @override
  String get settingsFaqGuide => '常见问题与设置指南';

  @override
  String get settingsReplayOnboarding => '重新播放引导';

  @override
  String get settingsPrivacyPolicy => '隐私政策';

  @override
  String get settingsTerms => '服务条款';

  @override
  String get settingsAbout => '关于 Blorple';

  @override
  String get settingsLicenses => '开源许可证';

  @override
  String get chatMenuContext => '上下文';

  @override
  String get settingsBadgeOffline => '离线';

  @override
  String get modelRetiredTitle => '此模型已无法运行';

  @override
  String get modelRetiredBody => '它使用旧格式。请将其删除并下载新的模型。';

  @override
  String get modelRetiredFormat => '旧格式';

  @override
  String get memoriesTitle => '记忆';

  @override
  String get memoriesAuto => '记住聊天中的信息';

  @override
  String get memoriesAdd => '添加记忆';

  @override
  String get memoriesEmpty => '还没有记忆';

  @override
  String get memoriesFact => '要记住的内容';

  @override
  String get memoriesCategory => '类别';

  @override
  String get memoriesAll => '全部';

  @override
  String get memoriesTypeFact => '个人信息';

  @override
  String get memoriesTypePreference => '偏好';

  @override
  String get memoriesTypeProject => '项目';

  @override
  String get memoriesTypePerson => '人物';

  @override
  String get memoriesTypeGoal => '目标';

  @override
  String get memoriesTypeStyle => '写作风格';

  @override
  String get memoriesTypeInstruction => '指令';

  @override
  String get memoriesDelete => '删除';

  @override
  String get compareModelsTitle => '比较模型';

  @override
  String get compareModelsNeedTwo => '请再添加一个模型以进行比较';

  @override
  String get compareModelsPrompt => '向两个模型提问';

  @override
  String get compareModelsFirst => '第一个模型';

  @override
  String get compareModelsSecond => '第二个模型';

  @override
  String get compareModelsRun => '比较';

  @override
  String get compareModelsUse => '在聊天中使用';

  @override
  String get compareModelsNoText => '没有回复';

  @override
  String compareModelsSeconds(String seconds) {
    return '$seconds 秒';
  }

  @override
  String compareModelsSpeed(String speed) {
    return '$speed 个令牌/秒';
  }

  @override
  String compareModelsTokens(int count) {
    return '$count 个令牌';
  }

  @override
  String compareModelsFailed(String error) {
    return '未成功：$error';
  }

  @override
  String get whatsNewTour => '新功能导览';

  @override
  String get phoneControlSetUp => '设置手机控制';

  @override
  String get phoneControlStepInstall => '安装应用';

  @override
  String get phoneControlStepConnect => '连接到你的模型';

  @override
  String get phoneControlStepSwitch => '在 Android 中打开开关';

  @override
  String get phoneControlSwitchHelp => '手机控制会打开并告诉你开关在哪里。';

  @override
  String get phoneControlInstall => '安装';

  @override
  String get phoneControlTurnOn => '开启';

  @override
  String get phoneControlInstallAllow => '请允许 Blorple 安装应用，然后返回。之后会自动继续。';

  @override
  String get phoneControlInstallFailed => '没有成功。请重试，或从 GitHub 获取。';

  @override
  String get phoneControlGithub => '打开 GitHub';

  @override
  String get phoneControlTitle => '手机控制';

  @override
  String get phoneControlAbout =>
      '这是 GitHub 上的一个独立应用，需要 Android 11 或更高版本。它使用你在这里设置的模型，在其他应用中完成任务。';

  @override
  String get remindersTitle => '提醒';

  @override
  String get remindersEmpty => '没有提醒';

  @override
  String get reminderNew => '新建提醒';

  @override
  String get reminderEdit => '编辑提醒';

  @override
  String get reminderDate => '日期';

  @override
  String get reminderDeleteTitle => '删除提醒？';

  @override
  String get reminderNeedsTitle => '请输入标题。';

  @override
  String get reminderPast => '请选择将来的时间。';

  @override
  String get reminderNotAllowed => '请先在 Android 设置中允许 Blorple 发送通知。';

  @override
  String get replySettingsPersona => '角色默认';

  @override
  String get phoneControlOpen => '打开手机控制';

  @override
  String get phoneControlConnect => '手机控制会在这里询问一次是否可以使用你的模型。';

  @override
  String get phoneControlRemoveConfirm => '在你重新连接之前，它无法再使用你的模型。';

  @override
  String get composerRequestApproval => '请求批准';

  @override
  String get composerCustomApproval => '自定义批准';

  @override
  String get composerApprovalTooltip => '工具批准';

  @override
  String get composerWorkInFolder => '在文件夹中工作';

  @override
  String get composerWorkInProject => '在项目中工作';

  @override
  String get composerRunWithoutAsking => '无需询问直接运行';

  @override
  String get composerRunWithoutAskingTitle => '允许工具无需询问直接运行？';

  @override
  String get composerRunWithoutAskingBody =>
      '在此聊天中，工具可以不经询问就更改笔记、文件、日历和已连接的应用。打开链接、拨打电话以及读取或发送短信仍会询问。';

  @override
  String get composerRunWithoutAskingAllow => '允许';

  @override
  String get composerConnectApps => '连接应用';

  @override
  String get composerReasoning => '推理';

  @override
  String picturesLoadFrom(String host) {
    return '加载来自 $host 的图片';
  }

  @override
  String get comingSoonBadge => '即将推出';

  @override
  String get imageStudioSoonTitle => '开发中';

  @override
  String get imageStudioSoonBody => 'Image Studio 将在 Blorple 的后续版本中推出。';
}
