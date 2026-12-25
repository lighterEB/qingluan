// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => '青鸾';

  @override
  String get newChat => '新建对话';

  @override
  String get freeChat => '自由对话';

  @override
  String get workspaces => '工作区';

  @override
  String get addWorkspace => '添加工作区';

  @override
  String get workspaceSourceLocal => '本地目录';

  @override
  String get workspaceSourceGitClone => 'Git 克隆';

  @override
  String get workspaceSourceGitWorktree => 'Git Worktree';

  @override
  String get workspaceGitRepoUrl => 'Git 仓库地址';

  @override
  String get workspaceGitRepoPath => '主仓库本地路径';

  @override
  String get workspaceGitTargetDir => '目标保存目录';

  @override
  String get workspaceGitBranch => '分支名称（可选）';

  @override
  String get workspaceGitWorktreeBranch => '分支名称';

  @override
  String get workspaceGitCreateBranch => '创建新分支';

  @override
  String get advancedRuntimeTitle => '网络与运行';

  @override
  String get settingsPreferences => '偏好设置';

  @override
  String get preferencesDescription => '设置新对话的默认选项和任务执行时的消息处理方式。';

  @override
  String get appearanceDescription => '调整工作台和对话的显示方式。';

  @override
  String get settingsStartLocation => '新建对话位置';

  @override
  String get settingsStartHint => '已有草稿和附件保留在原工作区。';

  @override
  String get settingsPolicyHint => '审批范围和白名单可在「权限与安全」中查看。';

  @override
  String get settingsFoldTools => '默认折叠工具调用';

  @override
  String get settingsFoldHint => '等待审批和执行失败始终可见。';

  @override
  String get settingsFollowLatest => '自动跟随最新消息';

  @override
  String get settingsFollowHint => '向上滚动阅读时暂停跟随。';

  @override
  String get settingsUsage => '在顶栏显示上下文用量';

  @override
  String get settingsShowRuler => '显示轮次导航尺';

  @override
  String get settingsRulerHint => '在长对话右侧快速跳转。';

  @override
  String get settingsInterface => '界面';

  @override
  String get settingsChat => '对话';

  @override
  String get settingsCodeSize => '代码字号';

  @override
  String get settingsCodeWrap => '代码自动换行';

  @override
  String get settingsTime => '显示消息时间';

  @override
  String get settingsSmall => '小';

  @override
  String get settingsRegular => '标准';

  @override
  String get settingsLarge => '大';

  @override
  String get modelPageDescription => '设置默认选项，管理已添加的模型。';

  @override
  String get addCatalogModel => '添加模型';

  @override
  String get catalogModelAdded => '已添加';

  @override
  String get catalogModelRemove => '移除模型';

  @override
  String catalogModelRemoveTitle(String name) {
    return '移除模型「$name」？';
  }

  @override
  String get catalogModelRemoveHint => '保留会话历史和已有模型选择。移除后该模型不可用，可从服务商目录重新添加。';

  @override
  String get noManagedModels => '尚未添加模型';

  @override
  String get catalogModelSource => '服务商目录';

  @override
  String get modelCatalogNoProviders => '尚未配置模型服务商';

  @override
  String get modelCatalogEmpty => '已配置的服务商暂无模型';

  @override
  String get modelCatalogClearFilters => '清除筛选';

  @override
  String get modelProviderDisabled => '服务商已停用';

  @override
  String get modelNoneAvailable => '暂无可用模型';

  @override
  String get modelDefaultsHint => '会话和助手未指定模型时使用。';

  @override
  String get manageProviders => '管理服务商';

  @override
  String get settingsModelList => '模型管理';

  @override
  String get modelDefaultMark => '默认';

  @override
  String get settingsTextOnly => '文本';

  @override
  String get launchReadOnly => '仅只读工具';

  @override
  String get launchRestricted => '限定工具';

  @override
  String composerReadOnlyNote(String name) {
    return '当前角色「$name」仅配置只读工具，开启完全访问也不会授予写入或命令工具。';
  }

  @override
  String composerRestrictedNote(String name, int count) {
    return '当前角色「$name」已配置工具白名单（$count 项），开启完全访问仅跳过白名单内工具的确认。';
  }

  @override
  String get launchTitle => '新建对话';

  @override
  String get launchWelcome => '今天想做什么？';

  @override
  String get launchInputHint => '描述任务，输入 / 选择命令，@ 引用工作区文件';

  @override
  String get launchReview => '审查变更';

  @override
  String get launchProject => '梳理项目';

  @override
  String get launchDocs => '整理文档';

  @override
  String get launchReviewPrompt => '请审查当前工作区的变更，按风险排序并列出回归测试建议。';

  @override
  String get launchDocsPrompt => '根据最近的改动整理一份面向用户的更新说明。';

  @override
  String get launchFavorites => '常用助手';

  @override
  String get launchAllAssistants => '全部助手';

  @override
  String get launchWorkspace => '选择工作区';

  @override
  String get settingsReturnApp => '返回应用';

  @override
  String get settingsGeneral => '常规';

  @override
  String get settingsConversation => '对话与输入';

  @override
  String get settingsAbout => '关于青鸾';

  @override
  String get settingsContext => '上下文';

  @override
  String get settingsModelDefaults => '默认配置';

  @override
  String chooseModelLimit(String label) {
    return '选择$label预设';
  }

  @override
  String get modelSpecifications => '模型规格';

  @override
  String get modelCapabilities => '模型能力';

  @override
  String get modelCapabilitySource => '能力来源';

  @override
  String get modelDetails => '模型详情';

  @override
  String get settingsAllProviders => '全部服务商';

  @override
  String get settingsManageModels => '管理模型';

  @override
  String get settingsAllModels => '全部模型';

  @override
  String get settingsDisabledModels => '已停用';

  @override
  String get settingsUnavailableModels => '不可用';

  @override
  String get settingsModelSearch => '搜索模型、ID 或服务商';

  @override
  String get settingsFollowUp => '后续消息行为';

  @override
  String get settingsChooseLater => '发送后选择';

  @override
  String get settingsSteer => '引导当前任务';

  @override
  String get settingsEnqueue => '加入队列';

  @override
  String get settingsFollowUpHint => '发送后逐条选择引导或排队。';

  @override
  String get settingsCompactionHint => '达到压缩阈值时整理上下文，保留对话历史。';

  @override
  String get settingsSendKeyHint => 'Shift+Enter 换行。';

  @override
  String get settingsCtrlEnter => 'Ctrl+Enter';

  @override
  String get settingsCmdEnter => '⌘+Enter';

  @override
  String get settingsAutoTransport => '自动（auto）';

  @override
  String get settingsSse => 'SSE 流式';

  @override
  String get settingsWebsocketCache => 'WebSocket（缓存会话）';

  @override
  String get advancedCompaction => '自动压缩上下文';

  @override
  String get advancedCacheWarming => 'Prompt 缓存预热';

  @override
  String get advancedCacheOff => '关闭';

  @override
  String get advancedCacheStreaming => '流式期间保持';

  @override
  String get advancedCacheIdle => '空闲期间保持';

  @override
  String get advancedTransport => '模型传输方式';

  @override
  String get advancedRetry => '请求失败自动重试';

  @override
  String get advancedProxy => 'HTTP/HTTPS 代理地址（留空直连）';

  @override
  String get removeWorkspace => '移除工作区';

  @override
  String removeWorkspaceConfirm(String name) {
    return '确定移除工作区「$name」？';
  }

  @override
  String get removeWorkspaceDesc => '仅移除没有关联会话的工作区，不删除磁盘文件。';

  @override
  String get workspaceHasSessions => '该工作区仍有关联会话（包括归档会话），暂不能移除。原历史和文件均保留。';

  @override
  String get detachedWorkspaceChats => '待恢复的工作区对话';

  @override
  String get workspaceName => '工作区名称';

  @override
  String get workspacePath => '目录路径';

  @override
  String get searchChats => '搜索对话';

  @override
  String get clearChatSearch => '清除对话搜索';

  @override
  String get noMatchingChats => '没有匹配的会话';

  @override
  String get pendingSection => '待处理';

  @override
  String get archivedSection => '已归档';

  @override
  String get settings => '设置';

  @override
  String get collapseSidebar => '收起侧栏';

  @override
  String get expandSidebar => '展开侧栏';

  @override
  String get toggleInspector => '切换检视器';

  @override
  String get close => '关闭';

  @override
  String get cancel => '取消';

  @override
  String get confirm => '确定';

  @override
  String get save => '保存';

  @override
  String get delete => '删除';

  @override
  String get add => '添加';

  @override
  String get rename => '重命名';

  @override
  String get archive => '归档';

  @override
  String get restore => '恢复';

  @override
  String get restoreChat => '恢复对话';

  @override
  String get forkFromLastReply => '从最后回复分叉';

  @override
  String get continueInWorkspace => '在工作区中继续';

  @override
  String get continueInNewDir => '选择新目录继续';

  @override
  String get archiveSourceChat => '同时归档原自由对话';

  @override
  String get deleteChatTitle => '删除会话？';

  @override
  String get deleteChatDesc => '删除后无法恢复，不删除工作区文件。';

  @override
  String get archivedReadOnlyNotice => '此对话已归档';

  @override
  String get missingWorkspaceNotice => '原工作区不可用，仅支持只读查看历史。';

  @override
  String get runtimeDisconnectedBanner => '本地连接中断，当前无法发送消息或提交审批，草稿已保留。';

  @override
  String get runtimeStartingBanner => '正在启动本地运行环境…';

  @override
  String get startupConnecting => '正在连接本地运行环境…';

  @override
  String get startupLoadingSessions => '正在加载会话…';

  @override
  String get startupSessionLoadFailed => '会话列表加载失败';

  @override
  String get startupConnectionFailed => '未能连接本地运行环境';

  @override
  String get startupErrorDetails => '错误详情';

  @override
  String get startupRetry => '重试';

  @override
  String runtimeErrorBanner(String message) {
    return '运行环境异常：$message';
  }

  @override
  String get reconnect => '重新连接';

  @override
  String get restartRuntime => '重启运行环境';

  @override
  String get exitDuringRunTitle => '停止任务并退出？';

  @override
  String get restartDuringRunTitle => '停止任务并重启运行环境？';

  @override
  String get runtimeInterruptionActive => '有任务正在执行或等待审批。停止后不会自动继续。';

  @override
  String get runtimeInterruptionUnknown => '无法确认任务状态。继续可能会停止正在执行的任务。';

  @override
  String get returnToApp => '返回应用';

  @override
  String get stopAndExit => '停止任务并退出';

  @override
  String get stopAndRestart => '停止任务并重启';

  @override
  String get launchSubtitle => '选择工作区或直接开始自由对话';

  @override
  String get supportsImagesLabel => '支持图片输入';

  @override
  String get attachFile => '添加附件';

  @override
  String removeAttachment(String name) {
    return '移除 $name';
  }

  @override
  String get clipboardImageName => '剪贴板图片.png';

  @override
  String get attachmentTooLarge => '文本附件不能超过 256 KiB';

  @override
  String get imageAttachmentTooLarge => '单张图片不能超过 10 MiB';

  @override
  String get attachmentLimitReached => '每条消息最多添加 6 个附件';

  @override
  String get attachmentTotalLimitReached => '附件合计不能超过 20 MiB';

  @override
  String get unsupportedAttachment => '不支持的附件类型';

  @override
  String get attachmentReadFailed => '无法读取附件';

  @override
  String get textFileNotSupported => '仅支持 UTF-8 文本文件';

  @override
  String get imagesNotSupportedByModel => '当前模型不支持图片输入';

  @override
  String get fileReferenceLimitReached => '每条消息最多引用 8 个文件';

  @override
  String get fileRefNeedsWorkspace => '自由对话未绑定工作区，无法引用文件';

  @override
  String get selectWorkspaceForFileRef => '选择工作区后即可引用文件';

  @override
  String get addWorkspaceFirst => '请先添加可用的工作区';

  @override
  String get fileSearchFailed => '无法搜索工作区文件';

  @override
  String get commandBuiltin => '内置';

  @override
  String get commandSkill => '技能';

  @override
  String get noMatchingCommands => '没有匹配的命令';

  @override
  String get commandsLoadFailed => '无法加载命令';

  @override
  String get commandUnavailable => '当前无法执行此命令';

  @override
  String get loadingSuggestions => '正在查找…';

  @override
  String get composerPlaceholder => '输入问题或任务…';

  @override
  String get composerBusyPlaceholder => '输入补充要求，发送后选择引导或排队';

  @override
  String get composerBusySteer => '发送文字以引导当前任务';

  @override
  String get composerBusyQueue => '发送文字加入队列';

  @override
  String get composerPending => '待选择';

  @override
  String get composerRestore => '放回草稿';

  @override
  String get composerSteering => '引导';

  @override
  String get composerFollowUp => '排队';

  @override
  String get composerReturned => '待取回';

  @override
  String get composerSteeringHint => '当前执行边界后引导（仅普通文本）';

  @override
  String get composerFollowUpHint => '当前任务及引导完成后执行（仅普通文本）';

  @override
  String get composerRetrieveQueue => '取回草稿';

  @override
  String get composerQueueHandled => '输入已由扩展处理';

  @override
  String composerSteeringCount(int count) {
    return '引导 $count 条';
  }

  @override
  String composerFollowUpCount(int count) {
    return '排队 $count 条';
  }

  @override
  String composerReturnedCount(int count) {
    return '待取回 $count 条';
  }

  @override
  String get send => '发送';

  @override
  String get stopExecution => '停止执行';

  @override
  String get stopping => '停止中';

  @override
  String get noModelNotice => '暂无可用模型，草稿已保留，配置模型服务商后可发送。';

  @override
  String get modelUnavailableNotice => '所选模型不可用，请选择其他模型。';

  @override
  String get unavailableModelSuffix => '不可用';

  @override
  String get configureProviders => '配置模型服务商';

  @override
  String get selectWorkspace => '选择工作区';

  @override
  String get selectModel => '选择模型';

  @override
  String get thinkingOff => '关闭思考';

  @override
  String get thinkingMinimal => '极简思考';

  @override
  String get thinkingLow => '轻度思考';

  @override
  String get thinkingMedium => '中度思考';

  @override
  String get thinkingHigh => '深度思考';

  @override
  String get thinkingXHigh => '极致思考';

  @override
  String get thinkingContentLabel => '思考';

  @override
  String summaryShell(Object count) {
    return '已运行 $count 条命令';
  }

  @override
  String summaryRead(Object count) {
    return '已读取文件 $count 次';
  }

  @override
  String summaryEdit(Object count) {
    return '已编辑文件 $count 次';
  }

  @override
  String summarySearch(Object count) {
    return '已搜索 $count 次';
  }

  @override
  String summaryWeb(Object count) {
    return '已搜索网页 $count 次';
  }

  @override
  String summaryOther(Object count) {
    return '已调用工具 $count 次';
  }

  @override
  String get chartDelta => '新增';

  @override
  String get chartTotal => '总计';

  @override
  String get chartCache => '缓存';

  @override
  String get chartHistory => '请求用量';

  @override
  String chartPeak(Object tokens) {
    return '峰值 $tokens';
  }

  @override
  String get chartBaseline => '首次记录';

  @override
  String get contextCacheRate => '缓存命中率';

  @override
  String get chartReset => '上下文变更后首条记录';

  @override
  String get contextNotices => '通知';

  @override
  String get contextDetails => '用量与权限';

  @override
  String contextMoreParts(Object count) {
    return '再显示 $count 项';
  }

  @override
  String contextLargestParts(Object shown, Object total) {
    return '仅列出 $total 项中占用最大的 $shown 项';
  }

  @override
  String get contextUnattributed => '这部分用量无法从当前上下文内容中确定来源。';

  @override
  String get contextMismatch => '分类估算与上下文用量差异较大，暂不显示占比。';

  @override
  String get contextAdjusted => '估算已按总量调整';

  @override
  String contextCompactAt(Object tokens) {
    return '自动压缩阈值：$tokens Token';
  }

  @override
  String get contextNoRecords => '没有可显示的记录';

  @override
  String get contextThinkingHidden => '已在偏好设置中关闭思考摘要';

  @override
  String get contextConfigHint => '仅提供用量估算，不展示内部指令。';

  @override
  String get contextUser => '用户';

  @override
  String get contextAssistant => '助手';

  @override
  String get contextRaw => '原始';

  @override
  String get contextSave => '保存用量数据';

  @override
  String get contextSavedError => '无法保存用量数据';

  @override
  String get executionProcessLabel => '执行过程';

  @override
  String executionToolCount(int count) {
    return '$count 次工具调用';
  }

  @override
  String executionToolSuccessCount(int count) {
    return '成功 $count 次';
  }

  @override
  String executionToolFailureCount(int count) {
    return '失败 $count 次';
  }

  @override
  String get scrollToBottom => '回到底部';

  @override
  String get timelinePreviousTurn => '上一轮提问';

  @override
  String get timelineNextTurn => '下一轮提问';

  @override
  String get timelineCurrentTurn => '当前阅读轮次';

  @override
  String timelineTurnNumber(int number) {
    return '第 $number 轮';
  }

  @override
  String timelineTurnRange(int first, int last) {
    return '第 $first–$last 轮';
  }

  @override
  String timelineJumpTurn(int number) {
    return '跳转第 $number 轮';
  }

  @override
  String timelineGroupContains(String status) {
    return '组内有$status';
  }

  @override
  String get timelineSearchMatch => '查找命中';

  @override
  String get timelineNewContent => '有新内容';

  @override
  String get copy => '复制';

  @override
  String get copied => '已复制';

  @override
  String get quoteMessage => '引用到草稿';

  @override
  String get statusIdle => '空闲';

  @override
  String get statusRunning => '执行中';

  @override
  String get statusWaitingApproval => '等待审批';

  @override
  String get statusStopping => '停止中';

  @override
  String get statusStopped => '已停止';

  @override
  String get statusCompleted => '已完成';

  @override
  String get statusFailed => '执行失败';

  @override
  String get approvalRequiredTitle => '需要工具执行审批';

  @override
  String get approvalAllow => '允许';

  @override
  String get approvalDeny => '拒绝';

  @override
  String get approvalStopTask => '停止任务';

  @override
  String get approvalDenyHint => '拒绝原因（可选）';

  @override
  String get toolStatusRunning => '运行中';

  @override
  String get toolStatusCompleted => '已完成';

  @override
  String get toolStatusFailed => '执行失败';

  @override
  String get toolStatusDenied => '已拒绝';

  @override
  String get toolOutputTruncated => '工具输出已截断。';

  @override
  String get toolCommandLabel => '命令';

  @override
  String get toolInputLabel => '输入参数';

  @override
  String get toolOutputLabel => '输出';

  @override
  String get toolSearchPattern => '搜索模式';

  @override
  String get toolFilePath => '文件路径';

  @override
  String get toolSearchPath => '搜索范围';

  @override
  String toolReadOffset(int offset) {
    return '起始行 $offset';
  }

  @override
  String toolReadLimit(int count) {
    return '最多 $count 行';
  }

  @override
  String toolEditRequests(int count) {
    return '请求替换 $count 处';
  }

  @override
  String get toolCopyOutput => '复制输出';

  @override
  String get toolExpandText => '展开全部内容';

  @override
  String get toolCollapseText => '收起内容';

  @override
  String get inspectorChanges => '变更';

  @override
  String get inspectorFiles => '文件';

  @override
  String get inspectorContext => '上下文';

  @override
  String get inspectorSubagents => '协作';

  @override
  String get inspectorArtifact => '产物';

  @override
  String get subagentsEmpty => '当前会话尚无子代理执行记录';

  @override
  String get subagentsCancel => '取消子代理';

  @override
  String get pipelineRunTitle => '协作流水线';

  @override
  String get pipelineRunAction => '执行流水线';

  @override
  String get pipelineInputHint => '输入交由流水线处理的目标';

  @override
  String get assistantCanBePrimary => '可作为主对话助手';

  @override
  String get assistantCanBeDelegated => '允许被主代理委派为子代理';

  @override
  String get artifactHtmlTitle => 'HTML 代码';

  @override
  String get artifactOpenPanel => '查看产物';

  @override
  String get artifactSource => '源码';

  @override
  String get artifactPreview => '预览';

  @override
  String get artifactOpenBrowser => '在浏览器打开静态预览';

  @override
  String get artifactRefresh => '重新读取文件';

  @override
  String get artifactStaticNotice =>
      '静态预览 · 不执行脚本、不加载外部资源；应用内仅支持基础 HTML 和行内样式。浏览器可查看样式表。';

  @override
  String get artifactPreviewUnavailable => '内容超过预览大小或复杂度限制，仅查看源码。';

  @override
  String get turnChangesGroup => '本轮开始后检测到的变更';

  @override
  String get workspaceChangesGroup => '其他工作区变更';

  @override
  String get noGitRepo => '当前工作区不是 Git 仓库';

  @override
  String get noGitChanges => '暂无 Git 变更';

  @override
  String get noWorkspaceForInspector => '自由对话未绑定工作区';

  @override
  String get filterFiles => '筛选文件';

  @override
  String get copyFilePath => '复制相对路径';

  @override
  String get noMatchingFiles => '没有匹配的文件';

  @override
  String get binaryFileNotice => '二进制文件，不支持文本预览。';

  @override
  String get fileTruncatedNotice => '文件较大，仅展示前 256 KiB 内容。';

  @override
  String get contextUsageTitle => '上下文占用';

  @override
  String get contextUsageUnknown => '未知（等待下一轮响应）';

  @override
  String get sessionStatsTitle => '会话用量统计';

  @override
  String get availableToolsTitle => '本会话可用工具';

  @override
  String get noToolsEnabled => '当前会话未启用本地文件与命令工具。';

  @override
  String get contextFilesTitle => '已加载上下文文件';

  @override
  String get noContextFiles => '未发现上下文文件';

  @override
  String get settingsSearchPlaceholder => '搜索设置';

  @override
  String get settingsEmptySearch => '没有匹配的设置分类';

  @override
  String get settingsShortcuts => '快捷键';

  @override
  String get paletteTitle => '搜索对话与命令';

  @override
  String get paletteSearchHint => '搜索对话、工作区或快捷操作';

  @override
  String get paletteNoResults => '无匹配结果';

  @override
  String get paletteKeyboardHint => '↑ ↓ 选择 · Enter 执行 · Esc 关闭';

  @override
  String get paletteNewChatHint => '打开新对话并保留未发送的草稿';

  @override
  String get findTitle => '在对话中查找';

  @override
  String get findPlaceholder => '查找消息正文';

  @override
  String get findPrevious => '上一条匹配消息';

  @override
  String get findNext => '下一条匹配消息';

  @override
  String get findClose => '关闭对话查找';

  @override
  String get findLoading => '正在加载消息';

  @override
  String get findLocateFailed => '无法定位该消息，请重试';

  @override
  String findMatchCount(int current, int total) {
    return '$current/$total 条';
  }

  @override
  String get paletteSessions => '对话';

  @override
  String get paletteActions => '快捷操作';

  @override
  String get paletteInspectorHint => '变更、文件与上下文';

  @override
  String get paletteSidebarHint => '显示或隐藏对话列表';

  @override
  String get paletteManageAssistants => '管理助手';

  @override
  String get paletteAssistantsHint => '提示词与默认模型';

  @override
  String get paletteManageResources => '管理扩展与技能';

  @override
  String get paletteResourcesHint => '技能、扩展与扩展包';

  @override
  String get paletteOpenSettings => '打开设置';

  @override
  String get paletteSettingsHint => '外观、模型与权限';

  @override
  String get paletteShortcutsHint => '录制按键与恢复默认';

  @override
  String get shortcutToggleSidebar => '切换侧栏';

  @override
  String get shortcutReset => '恢复默认';

  @override
  String get shortcutRecordingHint => '点击快捷键可重新录制。保留系统及常用文本编辑快捷键。';

  @override
  String get shortcutPressKey => '按下字母或数字键以绑定，按 Esc 取消。';

  @override
  String get shortcutConflict => '该按键已被使用或保留，请选择其他按键。';

  @override
  String get shortcutSend => '发送消息';

  @override
  String get shortcutNewLine => '输入换行';

  @override
  String get shortcutDismiss => '关闭弹层';

  @override
  String get settingsAppearance => '外观';

  @override
  String get settingsProviders => '模型服务商';

  @override
  String get providerModelList => '模型列表';

  @override
  String get providerConnectionSettings => '连接配置';

  @override
  String get settingsModels => '模型';

  @override
  String get settingsPermissions => '权限与安全';

  @override
  String get settingsData => '数据管理';

  @override
  String get dataTotalChats => '对话总数';

  @override
  String get dataDrafts => '未发送草稿';

  @override
  String get dataViewArchives => '查看归档';

  @override
  String get dataClearArchives => '清空归档';

  @override
  String get dataClearTitle => '清空已归档对话？';

  @override
  String dataClearDescription(int count) {
    return '永久删除这 $count 个已归档对话及其草稿。不会删除工作区文件、未归档对话或新建草稿。';
  }

  @override
  String dataClearResult(int deleted, int remaining) {
    return '已清理 $deleted 个，未清理 $remaining 个';
  }

  @override
  String get dataClearNote => '仅清理确认时选定且仍处于归档状态的对话，保留其他对话及独立分叉。';

  @override
  String get dataClearing => '正在清理归档';

  @override
  String get diagnosticsCopy => '复制脱敏诊断摘要';

  @override
  String get diagnosticsCopied => '已复制诊断摘要';

  @override
  String get diagnosticsCopyFailed => '无法访问剪贴板';

  @override
  String get settingsDiagnostics => '状态与诊断';

  @override
  String get settingsUpdates => '版本与更新';

  @override
  String get updateCurrentVersion => '当前版本';

  @override
  String get updateChannel => '更新渠道';

  @override
  String get updateChannelPreview => '预览版';

  @override
  String get updateChannelStable => '正式版';

  @override
  String get updateIdle => '检查是否有新版本。';

  @override
  String get updateCheck => '检查更新';

  @override
  String get updateChecking => '正在检查更新…';

  @override
  String get updateNoReleases => '暂无可用更新';

  @override
  String get updateUpToDate => '当前已是最新版本';

  @override
  String get updateFound => '发现新版本，正在准备下载。';

  @override
  String updateAvailableTitle(String version) {
    return '发现新版本 $version';
  }

  @override
  String updatePublishedAt(String date) {
    return '发布日期：$date';
  }

  @override
  String updatePackageSize(String size) {
    return '安装包大小：$size';
  }

  @override
  String get updateReleaseNotes => '更新内容';

  @override
  String get updateDownloading => '正在下载更新…';

  @override
  String get updateDownloadComplete => '下载完成，SHA-256 校验通过';

  @override
  String get updateDownloadPath => '文件位置';

  @override
  String get updateFailed => '更新操作失败，请稍后重试。';

  @override
  String get updateRetryDownload => '重新下载';

  @override
  String get updateViewRelease => '查看完整发布说明';

  @override
  String updateNotice(String version) {
    return '发现青鸾新版本 $version。';
  }

  @override
  String get updateViewUpdate => '查看更新';

  @override
  String get updateDismiss => '稍后';

  @override
  String get updateOpenFolder => '打开下载目录';

  @override
  String get updateOpenFolderFailed => '无法打开下载目录';

  @override
  String get themeModeLabel => '主题';

  @override
  String get themeModeDesc => '选择浅色、深色或跟随系统';

  @override
  String get themeSystem => '跟随系统';

  @override
  String get themeLight => '浅色';

  @override
  String get themeDark => '深色';

  @override
  String get compactModeLabel => '紧凑模式';

  @override
  String get compactModeDesc => '减小列表与内容间距，同屏显示更多内容';

  @override
  String get fontSizeLabel => '对话字号';

  @override
  String get fontSizeDesc => '调整对话正文的字号';

  @override
  String get fontSizeSmall => '较小 (13)';

  @override
  String get fontSizeMedium => '标准 (14)';

  @override
  String get fontSizeLarge => '较大 (15)';

  @override
  String get addCustomProvider => '添加自定义服务商';

  @override
  String get modelDirectoryProtocol => '模型目录协议';

  @override
  String get directoryRefresh => '刷新目录';

  @override
  String get directoryRefreshing => '正在刷新…';

  @override
  String get directoryRefreshNoNewModels => '目录已刷新，暂无新增模型。';

  @override
  String get importDirectoryModels => '导入新增模型';

  @override
  String get directoryModelMissing => '目录未返回 · 不可用';

  @override
  String get discoverModels => '获取模型';

  @override
  String get discoveringModels => '正在获取模型…';

  @override
  String get discoveredModels => '选择要添加的模型';

  @override
  String get emptyModelDirectory => '未发现模型，可保存服务商后手动添加。';

  @override
  String get importModelLimits => '仅为选中模型补充目录未提供的上限。保存后可单独调整。';

  @override
  String get selectAllDiscoveredModels => '全选';

  @override
  String get clearDiscoveredModelsSelection => '取消全选';

  @override
  String get backToConnection => '返回连接配置';

  @override
  String get providerIdLabel => '服务商标识';

  @override
  String get providerNameLabel => '显示名称';

  @override
  String get providerApiTypeLabel => 'API 类型';

  @override
  String get providerBaseUrlLabel => '服务地址';

  @override
  String get apiKeyLabel => 'API Key';

  @override
  String apiKeyConfigured(String source) {
    return '已配置凭据（$source）';
  }

  @override
  String get apiKeyNotConfigured => '未配置凭据';

  @override
  String get apiKeyHint => '凭据仅保存在本机运行环境中，不会回显完整密钥或写入日志。';

  @override
  String get providerBusyNotice => '此服务商有任务正在执行，任务结束后可修改配置。';

  @override
  String get providerSettingsSaved => '服务商配置已保存';

  @override
  String get providerApiKeySaved => 'API Key 已保存';

  @override
  String get providerApiKeyRemoved => '已移除 API Key';

  @override
  String get saveApiKey => '保存密钥';

  @override
  String get removeApiKey => '移除密钥';

  @override
  String get checkConnection => '检查连接';

  @override
  String get deleteProvider => '删除服务商';

  @override
  String get unsavedChangesTitle => '放弃未保存的修改？';

  @override
  String get unsavedChangesDesc => '离开后，未保存的服务商设置和密钥输入将丢失。';

  @override
  String get discard => '放弃';

  @override
  String get defaultModelLabel => '默认模型';

  @override
  String get defaultModelAuto => '自动选择可用模型';

  @override
  String get defaultThinkingLabel => '默认思考深度';

  @override
  String get addCustomModel => '添加自定义模型';

  @override
  String get modelIdLabel => '模型 ID';

  @override
  String get modelNameLabel => '模型名称';

  @override
  String get contextWindowLabel => '上下文上限';

  @override
  String get maxTokensLabel => '最大输出 Token';

  @override
  String get supportsReasoningLabel => '支持思考深度';

  @override
  String get capabilitySourcePi => 'Pi 模型目录';

  @override
  String get capabilitySourceManual => '手动配置';

  @override
  String get capabilitySourceUnconfirmed => '能力待确认';

  @override
  String useCatalogReference(String provider) {
    return '采用 Pi 目录参考（$provider）';
  }

  @override
  String get modelAdvancedOptions => '高级兼容配置';

  @override
  String get modelCheck => '验证模型';

  @override
  String get modelCheckDescription => '发送一条简短的文本请求以验证推理接口，可能产生少量费用。不调用工具或修改对话。';

  @override
  String get modelChecking => '正在验证模型…';

  @override
  String get modelCheckStart => '发送测试请求';

  @override
  String modelCheckLatency(int ms) {
    return '耗时 $ms ms';
  }

  @override
  String get thinkingMappingHint => '可将思考档位映射为服务商接受的值。留空使用同名值，关闭档位沿用 Pi 默认值。';

  @override
  String get thinkingMax => '最高思考深度';

  @override
  String thinkingMappingLabel(String level) {
    return '$level 映射值';
  }

  @override
  String get compatDeveloperRole => 'Developer 角色';

  @override
  String get compatStore => 'store 参数';

  @override
  String get compatReasoningEffort => 'reasoning_effort 参数';

  @override
  String get compatStreamingUsage => '流式用量统计';

  @override
  String get compatMaxOutputTokens => 'max_output_tokens 参数';

  @override
  String get compatAuto => '自动（Pi 默认）';

  @override
  String get compatYes => '支持';

  @override
  String get compatNo => '不支持';

  @override
  String get compatOutputTokenField => '输出 Token 参数';

  @override
  String get approvalPolicyLabel => '默认工具权限';

  @override
  String get approvalPolicyHighRisk => '常规操作直接执行，检测到风险时才询问。';

  @override
  String get approvalPolicyAlways => '每次调用工具前，先征求你的同意。';

  @override
  String get approvalPolicyAlwaysShort => '每次询问';

  @override
  String get approvalPolicyHighRiskShort => '自动审批';

  @override
  String get approvalPolicyLeadAutoShort => '主代理自动审批';

  @override
  String get approvalPolicyLeadAuto => '自动放行工作区常规读写与白名单命令，高危红线仍需人工确认。';

  @override
  String get approvalPolicyFullAccessShort => '完全访问';

  @override
  String get approvalPolicyFullAccess => '不再询问。工具可使用应用已有的文件、终端和网络权限。';

  @override
  String get approvalPolicyFullAccessTitle => '启用完全访问？';

  @override
  String get approvalPolicyFullAccessWarning =>
      '在当前会话中，工具将不再等待确认。系统权限和工作区信任设置不变。';

  @override
  String get approvalPolicyFullAccessEnable => '启用完全访问';

  @override
  String get permissionSelectTooltip => '选择工具权限';

  @override
  String get securityBoundaryNote => '完全访问只能为当前会话单独开启。工具以应用的本地权限运行，审批不等同于系统沙箱。';

  @override
  String get copyCode => '复制代码';

  @override
  String expandCode(int count) {
    return '展开全部 $count 行';
  }

  @override
  String get collapseCode => '收起代码';

  @override
  String get loadExternalImage => '加载外部图片';

  @override
  String get imagePreview => '预览图片';

  @override
  String get imageUnavailable => '图片无法显示';

  @override
  String get openLinkFailed => '无法打开链接';

  @override
  String get unsupportedMessageLink => '不支持此链接，仅可打开网页或定位本机文件。';

  @override
  String get localLinkUnavailable => '找不到此文件或文件夹，或没有访问权限。';

  @override
  String get localMessageLinkTitle => '定位本地文件？';

  @override
  String get localDirectoryLinkTitle => '定位本地文件夹？';

  @override
  String get localHtmlLinkWarning => '用系统应用打开 HTML 时，页面可能执行脚本。请只打开你信任的文件。';

  @override
  String get revealLocalLink => '在文件夹中显示';

  @override
  String get openLocalDocument => '打开文件';

  @override
  String get connStatusLabel => '连接状态';

  @override
  String get connConnected => '已连接';

  @override
  String get connConnecting => '连接中';

  @override
  String get connReconnecting => '重连中';

  @override
  String get connDisconnected => '连接断开';

  @override
  String get runModeLabel => '运行模式';

  @override
  String get runModeLocal => '桌面本地运行';

  @override
  String get activeTasksLabel => '进行中任务';

  @override
  String get availableModelsCountLabel => '可用模型数';

  @override
  String get appVersionLabel => '青鸾版本';

  @override
  String get piVersionLabel => 'Pi 内核版本';

  @override
  String get showThinkingLabel => '显示思考摘要';

  @override
  String get showThinkingDesc => '只展示模型提供的摘要。';

  @override
  String workspaceTrustBannerText(String name) {
    return '工作区「$name」包含本地技能或扩展。未信任前不会加载这些本地资源，仍会按规范读取 AGENTS.md；信任不等同于跳过工具审批或系统沙箱。';
  }

  @override
  String get trustDenyOnce => '仅本次拒绝';

  @override
  String get trustDenyAlways => '始终拒绝';

  @override
  String get trustWorkspace => '信任此工作区';

  @override
  String get resourcePolicyLabel => '工作区本地资源默认策略';

  @override
  String get resourcePolicyAsk => '首次询问（发现工作区本地技能或扩展时提示确认）';

  @override
  String get resourcePolicyDeny => '始终拒绝（默认不加载工作区本地技能与扩展）';

  @override
  String get workspaceTrustListTitle => '工作区信任状态';

  @override
  String get trustStatusTrusted => '已信任';

  @override
  String get trustStatusDenied => '已拒绝';

  @override
  String get trustStatusSessionDenied => '本次已拒绝';

  @override
  String get trustStatusUndecided => '未决定';

  @override
  String get trustRevoke => '撤销';

  @override
  String get compactContext => '手动压缩上下文';

  @override
  String get compactingContextNotice => '正在压缩上下文…';

  @override
  String get compactDialogTitle => '压缩会话上下文';

  @override
  String get compactInstructionsLabel => '保留重点（可选）';

  @override
  String get compactInstructionsHint => '例如：保留架构约定、接口路径和未完成任务';

  @override
  String get compactStart => '开始压缩';

  @override
  String get contextOverflowRetry => '重试上一轮';

  @override
  String get contextFilesNotice => '已按规范加载上下文与系统提示词文件；加载文件不代表授予执行权限。';

  @override
  String get contextScopeUser => '用户级';

  @override
  String get contextScopeWorkspace => '工作区';

  @override
  String get contextKindContext => '上下文';

  @override
  String get contextKindSystemReplace => '替换系统提示词';

  @override
  String get contextKindSystemAppend => '追加系统提示词';

  @override
  String get contextOverflowNotice => '上下文长度超出限制，可压缩早期对话或新建对话继续。';

  @override
  String sessionStatsSummary(
    int userMessages,
    int assistantMessages,
    int totalTokens,
    int inputTokens,
    int outputTokens,
    int cacheReadTokens,
    int cacheWriteTokens,
    String cost,
  ) {
    return '消息：$userMessages 轮提问 / $assistantMessages 条回复\n累计 Token：$totalTokens（输入 $inputTokens，输出 $outputTokens）\n缓存读取：$cacheReadTokens · 写入：$cacheWriteTokens\n$cost';
  }

  @override
  String get usageCostUnknown => '费用：未知（未获得完整计价数据）';

  @override
  String usageCostEstimate(String cost) {
    return '费用参考：$cost USD（非实际账单）';
  }

  @override
  String compactedContextNotice(String text) {
    return '已压缩上下文：$text';
  }

  @override
  String get localServicePortLabel => '本地服务端口';

  @override
  String get moreActions => '更多操作';

  @override
  String get noProviders => '暂无模型服务商';

  @override
  String get allProviders => '全部服务商';

  @override
  String get searchProviders => '搜索服务商';

  @override
  String get noMatchingProviders => '暂无匹配的服务商';

  @override
  String get searchModels => '搜索模型名称或 ID';

  @override
  String get enabledModelsOnly => '仅已启用';

  @override
  String get allFilterItems => '全部';

  @override
  String get deleteProviderDesc => '将同时移除该服务商下的自定义模型与已保存凭据。';

  @override
  String get resourcePolicyAskShort => '首次询问';

  @override
  String get loadContext => '加载上下文';

  @override
  String get refreshGitStatus => '刷新 Git 状态';

  @override
  String get launchPrompt3 => '梳理当前工作区的项目结构与改动';

  @override
  String get settingsPrompts => '提示词与规则';

  @override
  String get settingsMcp => 'MCP 服务';

  @override
  String get settingsSkills => '技能';

  @override
  String get settingsAssistants => '助手';

  @override
  String get settingsResources => '扩展';

  @override
  String get mcpAddServer => '添加服务';

  @override
  String get mcpImportJson => '导入 JSON';

  @override
  String get mcpEmpty => '尚未配置 MCP 服务';

  @override
  String get mcpProbe => '测试连接';

  @override
  String get mcpServerName => '服务名称';

  @override
  String get mcpTransport => '传输方式';

  @override
  String get mcpTransportStdio => 'stdio 本地进程';

  @override
  String get mcpTransportHttp => 'Streamable HTTP';

  @override
  String get mcpCommand => '命令（如 npx）';

  @override
  String get mcpArgs => '参数（空格或换行分隔）';

  @override
  String get mcpUrl => '服务地址（https://...）';

  @override
  String get mcpExposure => '暴露策略';

  @override
  String get mcpExposureCodemode => 'Codemode 脚本调用';

  @override
  String get mcpExposureDeferred => 'Tool Search 按需检索';

  @override
  String get mcpExposureDirect => '直接声明给模型';

  @override
  String get mcpExposureHidden => '隐藏';

  @override
  String get mcpCodemodeTitle => 'Codemode 与工具检索';

  @override
  String get mcpAutoEnableCodemode => '连接 Codemode 服务时自动启用脚本沙箱';

  @override
  String get mcpCodemodeMode => '工具声明模式';

  @override
  String get mcpCodemodeModeOn => '常规工具直接声明（on）';

  @override
  String get mcpCodemodeModeOnly => '仅通过脚本调用（only）';

  @override
  String get mcpImportHint => '粘贴包含 mcpServers 的 JSON 配置';

  @override
  String get skillNew => '新建技能';

  @override
  String get skillEdit => '编辑技能';

  @override
  String get skillNameLabel => '技能标识（小写字母与连字符）';

  @override
  String get skillContentLabel => 'SKILL.md 正文';

  @override
  String get skillEmpty => '暂无可用技能';

  @override
  String skillDeleteTitle(String name) {
    return '删除技能「$name」？';
  }

  @override
  String get skillDeleteDesc => '仅移除受管理的 SKILL.md；技能目录中的脚本、引用等其他文件会保留。';

  @override
  String get commandPrompt => '模板';

  @override
  String get promptsTabRules => '常驻规则';

  @override
  String get promptsTabTemplates => '提示词模板';

  @override
  String get promptsAppendSystemLabel => '全局附加提示词（APPEND_SYSTEM.md）';

  @override
  String get promptsAppendSystemHint => '追加到每轮对话的系统提示词末尾';

  @override
  String get promptsPersonalRulesLabel => '个人规则与偏好（AGENTS.md）';

  @override
  String get promptsPersonalRulesHint => '跨工作区生效的个人约定与输出偏好';

  @override
  String get promptsSystemOverrideLabel => '覆盖基础系统提示词（SYSTEM.md，高级）';

  @override
  String get promptsSystemOverrideHint => '留空以沿用默认系统提示词';

  @override
  String get promptsSaveRules => '保存规则';

  @override
  String get promptsSavedNotice => '提示词规则已保存';

  @override
  String get promptsPreviewTitle => '生效层合成预览';

  @override
  String get promptsPreviewEmpty => '当前组合下没有额外的自定义提示词层。';

  @override
  String get promptsTemplateNew => '新建模板';

  @override
  String get promptsTemplateEdit => '编辑模板';

  @override
  String get promptsTemplateName => '命令名';

  @override
  String get promptsTemplateDescription => '说明';

  @override
  String get promptsTemplateArgHint => '参数提示（可选，如 [范围]）';

  @override
  String get promptsTemplateContent => '模板正文（支持 \$1、\$@ 占位符）';

  @override
  String get promptsTemplateEmpty => '暂无提示词模板';

  @override
  String get promptsScopeUser => '个人';

  @override
  String get promptsScopeWorkspace => '工作区';

  @override
  String get assistantAvatar => '头像';

  @override
  String get assistantNew => '新建助手';

  @override
  String get assistantEdit => '编辑助手';

  @override
  String get assistantDuplicate => '复制';

  @override
  String get assistantName => '名称';

  @override
  String get assistantNameRequired => '助手名称不能为空';

  @override
  String get assistantDescription => '简介';

  @override
  String get assistantPrompt => '提示词';

  @override
  String get assistantPromptHint => '追加到系统提示词，描述助手的角色与偏好';

  @override
  String get assistantDefaultModel => '默认模型';

  @override
  String get assistantFollowAppDefault => '跟随应用默认';

  @override
  String get followAssistantDefault => '跟随助手默认';

  @override
  String get assistantSkills => '技能';

  @override
  String get assistantAllSkills => '使用全部可用技能';

  @override
  String get assistantSkillsEmpty => '暂无可选技能';

  @override
  String get assistantSkillUnavailable => '不可用的技能';

  @override
  String get assistantBuiltinBadge => '内置';

  @override
  String get assistantDefaultLabel => '默认助手';

  @override
  String get assistantDeleteTitle => '删除助手';

  @override
  String get assistantDeleteDesc => '绑定该助手的会话将改用默认助手，历史与草稿不受影响。';

  @override
  String get assistantEmpty => '暂无助手';

  @override
  String get resourceSkills => '技能';

  @override
  String get resourceExtensions => '扩展';

  @override
  String get resourcePackages => '扩展包';

  @override
  String get resourceInstall => '导入资源';

  @override
  String get resourceInstallTitle => '导入资源';

  @override
  String get resourceImportSkill => '技能文件';

  @override
  String get resourceImportExtension => '扩展文件';

  @override
  String get resourceBrowseFile => '选择文件';

  @override
  String get resourceSkillFileHint => '选择技能 Markdown 文件的绝对路径。';

  @override
  String get resourceExtensionFileHint => '选择扩展 .ts 或 .js 文件的绝对路径。';

  @override
  String get resourceFileRisk => '保留源文件，仅保存引用。扩展可能以运行时进程权限执行代码；请确认来源可信。';

  @override
  String get resourceSearch => '搜索资源';

  @override
  String get resourceAllScopes => '全部范围';

  @override
  String get resourceBuiltinScope => '应用内置';

  @override
  String get resourceAvailable => '已发现可用';

  @override
  String get resourceLoaded => '目录检查已加载';

  @override
  String get resourceNotLoaded => '未通过加载检查';

  @override
  String get resourceStatusUnknown => '加载状态未知';

  @override
  String get resourceDisabled => '已停用';

  @override
  String get resourceRemoveFile => '移除引用';

  @override
  String get resourceRemoveFileTitle => '移除资源引用？';

  @override
  String get resourceRemoveFileDesc => '仅移除本地资源配置及对应助手引用，不删除源文件。';

  @override
  String get resourceInstallHint => '填写扩展包所在目录的绝对路径。';

  @override
  String get resourceSource => '来源';

  @override
  String get resourceSourceType => '来源类型';

  @override
  String get resourceSourceLocal => '本地目录';

  @override
  String get resourceBrowse => '选择目录';

  @override
  String get resourceTrustedWorkspaceRequired => '工作区级安装需要先信任当前工作区。';

  @override
  String get resourceInstallRisk => '扩展包可能在安装或加载时执行代码，拥有运行时进程的权限。请确认来源可信。';

  @override
  String get resourceInstalling => '正在安装…';

  @override
  String get resourceScope => '作用范围';

  @override
  String get resourceScopeUser => '用户级';

  @override
  String get resourceScopeWorkspace => '工作区级';

  @override
  String get resourceReload => '重载资源';

  @override
  String get resourceReloadDone => '资源已重载';

  @override
  String resourceReloadBusy(int count) {
    return '有 $count 个任务正在运行，请结束后再重载';
  }

  @override
  String get resourceRemove => '卸载';

  @override
  String get resourceRemoveTitle => '卸载扩展包';

  @override
  String get resourceRemoveDesc => '卸载后将清理相关助手的技能引用，不删除本地来源目录与会话历史。';

  @override
  String get resourceReferencingAssistants => '关联助手';

  @override
  String get resourcePendingReload => '配置已保存，重载后应用到已打开的会话。';

  @override
  String get resourcePackageMissing => '安装目录不存在';

  @override
  String get resourceEmpty => '暂无资源';

  @override
  String get resourceLoadError => '加载失败';

  @override
  String get resourceConfirm => '确认';

  @override
  String get workspacePathRequired => '请输入工作区目录路径';

  @override
  String get workspacePathHint => '输入路径或选择目录';

  @override
  String get workspaceDirectoryPickFailed => '无法打开目录选择器，请手动输入目录路径。';

  @override
  String get providerRequiredFields => '请填写服务商标识与服务地址';

  @override
  String deleteProviderConfirm(String name) {
    return '删除服务商「$name」？';
  }

  @override
  String get modelParamsRequired => '请填写有效的模型参数';

  @override
  String get editCustomModel => '编辑自定义模型';

  @override
  String deleteCustomModelTitle(String name) {
    return '删除模型「$name」？';
  }

  @override
  String get deleteCustomModelDesc => '保留原会话和助手的模型选择及历史，后续使用时需选择可用模型。';

  @override
  String get modelProviderLabel => '所属服务商';

  @override
  String get providerConfigured => '已配置';

  @override
  String get providerNotConfigured => '未配置';

  @override
  String providerSummaryMeta(String id, int count) {
    return 'ID: $id · $count 个模型';
  }

  @override
  String providerLastCheck(String message, int latencyMs) {
    return '上次检查：$message (${latencyMs}ms)';
  }

  @override
  String get noMatchingModels => '暂无匹配的模型';

  @override
  String modelSummaryMeta(
    String providerId,
    String modelId,
    int contextWindow,
  ) {
    return '$providerId · $modelId · 上下文 $contextWindow';
  }

  @override
  String get noWorkspaces => '暂无工作区';

  @override
  String get messageStoppedNotice => '已停止生成';

  @override
  String get diagnosticDetails => '诊断信息';

  @override
  String get hideDiagnosticDetails => '收起诊断信息';

  @override
  String get toolStatusCancelled => '已取消';

  @override
  String approvalCardTitle(String toolName) {
    return '工具审批 · $toolName';
  }

  @override
  String get approvalWorkingDirectory => '工作目录';

  @override
  String get approvalCopyCommand => '复制命令';

  @override
  String get approvalCopyParams => '复制参数';

  @override
  String get approvalShowFullParams => '查看完整参数';

  @override
  String get approvalHideFullParams => '收起完整参数';

  @override
  String get approvalPolicyNoteAlways => '当前策略：每次询问。';

  @override
  String get approvalPolicyNoteHighRisk => '当前策略：自动审批（该操作触发确认）。';

  @override
  String get approvalPolicyNoteLeadAuto => '当前策略：主代理自动审批（该操作超出自动放行范围）。';

  @override
  String get approvalRedlineBadge => '高危红线';

  @override
  String get approvalAllowAndWhitelist => '允许并加入白名单';

  @override
  String get toolAutoApprovedBadge => '自动放行';

  @override
  String get autoApprovalRulesTitle => '自动审批白名单';

  @override
  String get autoApprovalRuleInputHint => '输入命令前缀，如 pnpm test';

  @override
  String get autoApprovalRuleAdd => '添加规则';

  @override
  String get autoApprovalRedlinesTitle => '强制拦截红线（始终人工确认）';

  @override
  String get approvalPermissionBoundary => '工具以当前应用进程权限运行，审批不等同于操作系统沙箱。';

  @override
  String get approvalHighRiskBadge => '高风险';

  @override
  String get approvalSubmitting => '提交中…';

  @override
  String get approvalPathLabel => '目标路径';

  @override
  String get approvalContentPreview => '写入内容';

  @override
  String get workspaceMissingShort => '目录不可用';

  @override
  String topBarChangesCount(int count) {
    return '变更 $count';
  }

  @override
  String topBarChangesTooltip(int turn, int other) {
    return '查看变更对比（本轮 $turn，其他 $other）';
  }

  @override
  String get gitAreaStaged => '暂存区';

  @override
  String get gitAreaWorktree => '工作区';

  @override
  String get gitAreaUntracked => '未跟踪';

  @override
  String get gitStatusAdded => '已新增';

  @override
  String get gitStatusModified => '已修改';

  @override
  String get gitStatusDeleted => '已删除';

  @override
  String get gitStatusRenamed => '已重命名';

  @override
  String get gitStatusCopied => '已复制';

  @override
  String get gitDiffEmpty => '暂无文本差异';

  @override
  String get gitDiffTruncated => '差异内容较大，仅展示前 128 KiB。';

  @override
  String get gitCopyDiff => '复制差异';

  @override
  String retryAttemptNotice(int attempt, int maxAttempts) {
    return '请求失败，正在第 $attempt/$maxAttempts 次重试…';
  }

  @override
  String get activityRequesting => '正在请求模型…';

  @override
  String get activityThinking => '正在思考…';

  @override
  String get activityResponding => '正在生成回复…';

  @override
  String activityPreparingTool(String toolName) {
    return '正在准备调用 $toolName…';
  }

  @override
  String activityRunningTool(String toolName) {
    return '正在执行 $toolName…';
  }

  @override
  String activityRunningTools(int count) {
    return '正在执行 $count 项工具…';
  }

  @override
  String activityWaitingApproval(String toolName) {
    return '等待审批 $toolName';
  }

  @override
  String get activityStopping => '正在停止…';

  @override
  String get copyFailed => '复制失败';

  @override
  String get quoted => '已引用';

  @override
  String get manageAssistants => '管理助手';

  @override
  String get loadingConversation => '正在加载对话…';

  @override
  String messageMetaDuration(String duration) {
    return '耗时 $duration';
  }

  @override
  String messageMetaThinking(String level) {
    return '思考：$level';
  }

  @override
  String messageMetaUsage(int total, int input, int output) {
    return 'Token：$total（输入 $input，输出 $output）';
  }

  @override
  String messageMetaCache(int read, int write) {
    return '缓存读取 $read · 写入 $write';
  }

  @override
  String messageMetaReasoning(int reasoning) {
    return '含推理 $reasoning';
  }

  @override
  String get settingsDisconnectedNotice => '本地运行时未连接，依赖运行时的设置修改已暂停。';

  @override
  String get assistantCanBePrimaryDesc => '可在新建对话和助手菜单中选择';

  @override
  String get assistantCanBeDelegatedDesc => '允许其他助手委派任务';

  @override
  String get assistantDefaultToolsAll => '工作区全部可用工具';

  @override
  String assistantSelectedSkillsCount(int count) {
    return '$count 项指定技能';
  }

  @override
  String get assistantToolBoundaryLabel => '工具边界';

  @override
  String get assistantSkillsAndConcurrencyLabel => '技能与并发';

  @override
  String assistantMaxConcurrencyLabel(int count) {
    return '最大并发 $count';
  }

  @override
  String get assistantRolePromptLabel => '角色系统指令';

  @override
  String get assistantRolePromptEmpty => '未设置额外系统指令，沿用全局提示词';

  @override
  String get assistantEditConfig => '编辑配置';

  @override
  String get mcpConnectionTestLabel => '连接测试';

  @override
  String get mcpProbeNotTested => '尚未测试';

  @override
  String get mcpProbeDisabled => '已停用';

  @override
  String mcpProbeSuccess(int ms) {
    return '上次测试成功 · ${ms}ms';
  }

  @override
  String mcpProbeFailed(String error) {
    return '测试失败：$error';
  }

  @override
  String get mcpTransportLabel => '传输方式';

  @override
  String get mcpExposureLabel => '服务级暴露策略';

  @override
  String get mcpExposureHint => '默认按需调用，减少首轮上下文占用。';

  @override
  String get providersTitle => '模型服务商';

  @override
  String get providerGroupVendor => '模型厂商';

  @override
  String get providerGroupGateway => '聚合与网关';

  @override
  String get providerGroupPlan => '订阅与计划';

  @override
  String get providerGroupCustom => '自定义';

  @override
  String get providerEmptyHint => '尚未配置模型服务商。请选择服务商或添加兼容端点。';

  @override
  String get providerStatusConnected => '连接正常';

  @override
  String get providerStatusDisabled => '已停用';

  @override
  String get providerStatusCheckFailed => '连接失败';

  @override
  String providerTestSuccess(int ms) {
    return '连接正常 · ${ms}ms';
  }

  @override
  String providerBuiltinModelsStat(int count) {
    return '内置 $count 个模型';
  }

  @override
  String providerModelsStat(int available, int discovered) {
    return '$available 个可用 · 共 $discovered 个';
  }

  @override
  String get providerOverviewModels => '模型';

  @override
  String get providerOverviewCheck => '最近检测';

  @override
  String get providerOverviewAuth => '认证';

  @override
  String get providerNotChecked => '尚未检测';

  @override
  String providerModelsCountLabel(int count) {
    return '$count 个模型';
  }

  @override
  String get providerSupportsThinking => '思考';

  @override
  String get providerSupportsImages => '图片输入';

  @override
  String get capabilitySourceDirectory => '目录解析';

  @override
  String get providerBrowseCatalog => '返回列表';

  @override
  String get backToProvider => '返回服务商';

  @override
  String get backToModels => '返回模型列表';

  @override
  String get providerPageDescription => '管理连接、凭据和模型目录。';

  @override
  String get providerOthers => '其他服务商';

  @override
  String get providerDirectoryTitle => '模型目录';

  @override
  String get providerViewModels => '查看模型';

  @override
  String get providerUpdateKey => '更换密钥';

  @override
  String get providerSetupKey => '配置密钥';

  @override
  String get providerStoredKey => '已配置，密钥不会回显。';

  @override
  String get providerCheckTitle => '连接检查';

  @override
  String get providerAdvancedTitle => '高级配置';

  @override
  String get providerDetailMore => '更多操作';

  @override
  String get contextUsageNormal => '正常';

  @override
  String get contextUsageHigh => '用量较高';

  @override
  String get contextUsageCritical => '接近上限';

  @override
  String get contextUsageExhausted => '即将耗尽';

  @override
  String get contextUsageUsed => '已使用';

  @override
  String get contextUsageRemaining => '剩余';

  @override
  String get contextWindowTokens => '上下文窗口';

  @override
  String get contextUsageChartTitle => 'Token 分布';

  @override
  String get contextUsageNoData => '暂无用量数据';

  @override
  String get tokenInput => '输入';

  @override
  String get tokenOutput => '输出';

  @override
  String get tokenCacheRead => '缓存读取';

  @override
  String get tokenCacheWrite => '缓存写入';

  @override
  String get tokenTotal => '累计 Token';

  @override
  String get connectionErrorTitle => '连接已中断';

  @override
  String get connectionErrorSummary => '无法连接到模型服务，请检查网络后重试。';

  @override
  String get toolActionRead => '读取文件';

  @override
  String get toolActionEdit => '修改文件';

  @override
  String get toolActionWrite => '写入文件';

  @override
  String get toolActionSearchContent => '搜索内容';

  @override
  String get toolActionSearchFiles => '搜索文件';

  @override
  String get toolActionList => '列出目录';

  @override
  String get toolActionCommand => 'Shell';

  @override
  String get toolActionGeneric => '工具';

  @override
  String get contextUsedBlockTitle => '已用上下文';

  @override
  String get contextTimelineTitle => '随时间新增';

  @override
  String contextTimelinePeak(String tokens) {
    return '峰值 +$tokens';
  }

  @override
  String get contextGroupSession => '会话';

  @override
  String get contextGroupConfig => '配置与规则';

  @override
  String get contextBreakdownEstimated => '按内容估算';

  @override
  String contextCacheHit(String percent) {
    return '缓存命中 $percent';
  }

  @override
  String get contextCategoryTerminal => '终端';

  @override
  String get contextCategoryThinking => '思考';

  @override
  String get contextCategoryMessages => '消息';

  @override
  String get contextCategoryFiles => '文件';

  @override
  String get contextCategoryTools => '工具目录';

  @override
  String get contextCategorySystem => '系统';

  @override
  String get contextCategoryUnclassified => '未归类';
}
