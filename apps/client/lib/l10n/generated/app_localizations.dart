import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('zh')];

  /// No description provided for @appName.
  ///
  /// In zh, this message translates to:
  /// **'青鸾'**
  String get appName;

  /// No description provided for @newChat.
  ///
  /// In zh, this message translates to:
  /// **'新建对话'**
  String get newChat;

  /// No description provided for @freeChat.
  ///
  /// In zh, this message translates to:
  /// **'自由对话'**
  String get freeChat;

  /// No description provided for @workspaces.
  ///
  /// In zh, this message translates to:
  /// **'工作区'**
  String get workspaces;

  /// No description provided for @addWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'添加工作区'**
  String get addWorkspace;

  /// No description provided for @workspaceSourceLocal.
  ///
  /// In zh, this message translates to:
  /// **'本地目录'**
  String get workspaceSourceLocal;

  /// No description provided for @workspaceSourceGitClone.
  ///
  /// In zh, this message translates to:
  /// **'Git 克隆'**
  String get workspaceSourceGitClone;

  /// No description provided for @workspaceSourceGitWorktree.
  ///
  /// In zh, this message translates to:
  /// **'Git Worktree'**
  String get workspaceSourceGitWorktree;

  /// No description provided for @workspaceGitRepoUrl.
  ///
  /// In zh, this message translates to:
  /// **'Git 仓库地址'**
  String get workspaceGitRepoUrl;

  /// No description provided for @workspaceGitRepoPath.
  ///
  /// In zh, this message translates to:
  /// **'主仓库本地路径'**
  String get workspaceGitRepoPath;

  /// No description provided for @workspaceGitTargetDir.
  ///
  /// In zh, this message translates to:
  /// **'目标保存目录'**
  String get workspaceGitTargetDir;

  /// No description provided for @workspaceGitBranch.
  ///
  /// In zh, this message translates to:
  /// **'分支名称（可选）'**
  String get workspaceGitBranch;

  /// No description provided for @workspaceGitWorktreeBranch.
  ///
  /// In zh, this message translates to:
  /// **'分支名称'**
  String get workspaceGitWorktreeBranch;

  /// No description provided for @workspaceGitCreateBranch.
  ///
  /// In zh, this message translates to:
  /// **'创建新分支'**
  String get workspaceGitCreateBranch;

  /// No description provided for @advancedRuntimeTitle.
  ///
  /// In zh, this message translates to:
  /// **'网络与运行'**
  String get advancedRuntimeTitle;

  /// No description provided for @settingsPreferences.
  ///
  /// In zh, this message translates to:
  /// **'偏好设置'**
  String get settingsPreferences;

  /// No description provided for @preferencesDescription.
  ///
  /// In zh, this message translates to:
  /// **'设置新对话的默认选项和任务执行时的消息处理方式。'**
  String get preferencesDescription;

  /// No description provided for @appearanceDescription.
  ///
  /// In zh, this message translates to:
  /// **'调整工作台和对话的显示方式。'**
  String get appearanceDescription;

  /// No description provided for @settingsStartLocation.
  ///
  /// In zh, this message translates to:
  /// **'新建对话位置'**
  String get settingsStartLocation;

  /// No description provided for @settingsStartHint.
  ///
  /// In zh, this message translates to:
  /// **'已有草稿和附件保留在原工作区。'**
  String get settingsStartHint;

  /// No description provided for @settingsPolicyHint.
  ///
  /// In zh, this message translates to:
  /// **'审批范围和白名单可在「权限与安全」中查看。'**
  String get settingsPolicyHint;

  /// No description provided for @settingsFoldTools.
  ///
  /// In zh, this message translates to:
  /// **'默认折叠工具调用'**
  String get settingsFoldTools;

  /// No description provided for @settingsFoldHint.
  ///
  /// In zh, this message translates to:
  /// **'等待审批和执行失败始终可见。'**
  String get settingsFoldHint;

  /// No description provided for @settingsFollowLatest.
  ///
  /// In zh, this message translates to:
  /// **'自动跟随最新消息'**
  String get settingsFollowLatest;

  /// No description provided for @settingsFollowHint.
  ///
  /// In zh, this message translates to:
  /// **'向上滚动阅读时暂停跟随。'**
  String get settingsFollowHint;

  /// No description provided for @settingsUsage.
  ///
  /// In zh, this message translates to:
  /// **'在顶栏显示上下文用量'**
  String get settingsUsage;

  /// No description provided for @settingsShowRuler.
  ///
  /// In zh, this message translates to:
  /// **'显示轮次导航尺'**
  String get settingsShowRuler;

  /// No description provided for @settingsRulerHint.
  ///
  /// In zh, this message translates to:
  /// **'在长对话右侧快速跳转。'**
  String get settingsRulerHint;

  /// No description provided for @settingsInterface.
  ///
  /// In zh, this message translates to:
  /// **'界面'**
  String get settingsInterface;

  /// No description provided for @settingsChat.
  ///
  /// In zh, this message translates to:
  /// **'对话'**
  String get settingsChat;

  /// No description provided for @settingsCodeSize.
  ///
  /// In zh, this message translates to:
  /// **'代码字号'**
  String get settingsCodeSize;

  /// No description provided for @settingsCodeWrap.
  ///
  /// In zh, this message translates to:
  /// **'代码自动换行'**
  String get settingsCodeWrap;

  /// No description provided for @settingsTime.
  ///
  /// In zh, this message translates to:
  /// **'显示消息时间'**
  String get settingsTime;

  /// No description provided for @settingsSmall.
  ///
  /// In zh, this message translates to:
  /// **'小'**
  String get settingsSmall;

  /// No description provided for @settingsRegular.
  ///
  /// In zh, this message translates to:
  /// **'标准'**
  String get settingsRegular;

  /// No description provided for @settingsLarge.
  ///
  /// In zh, this message translates to:
  /// **'大'**
  String get settingsLarge;

  /// No description provided for @modelPageDescription.
  ///
  /// In zh, this message translates to:
  /// **'设置默认选项，管理已添加的模型。'**
  String get modelPageDescription;

  /// No description provided for @addCatalogModel.
  ///
  /// In zh, this message translates to:
  /// **'添加模型'**
  String get addCatalogModel;

  /// No description provided for @catalogModelAdded.
  ///
  /// In zh, this message translates to:
  /// **'已添加'**
  String get catalogModelAdded;

  /// No description provided for @catalogModelRemove.
  ///
  /// In zh, this message translates to:
  /// **'移除模型'**
  String get catalogModelRemove;

  /// No description provided for @catalogModelRemoveTitle.
  ///
  /// In zh, this message translates to:
  /// **'移除模型「{name}」？'**
  String catalogModelRemoveTitle(String name);

  /// No description provided for @catalogModelRemoveHint.
  ///
  /// In zh, this message translates to:
  /// **'保留会话历史和已有模型选择。移除后该模型不可用，可从服务商目录重新添加。'**
  String get catalogModelRemoveHint;

  /// No description provided for @noManagedModels.
  ///
  /// In zh, this message translates to:
  /// **'尚未添加模型'**
  String get noManagedModels;

  /// No description provided for @catalogModelSource.
  ///
  /// In zh, this message translates to:
  /// **'服务商目录'**
  String get catalogModelSource;

  /// No description provided for @modelCatalogNoProviders.
  ///
  /// In zh, this message translates to:
  /// **'尚未配置模型服务商'**
  String get modelCatalogNoProviders;

  /// No description provided for @modelCatalogEmpty.
  ///
  /// In zh, this message translates to:
  /// **'已配置的服务商暂无模型'**
  String get modelCatalogEmpty;

  /// No description provided for @modelCatalogClearFilters.
  ///
  /// In zh, this message translates to:
  /// **'清除筛选'**
  String get modelCatalogClearFilters;

  /// No description provided for @modelProviderDisabled.
  ///
  /// In zh, this message translates to:
  /// **'服务商已停用'**
  String get modelProviderDisabled;

  /// No description provided for @modelNoneAvailable.
  ///
  /// In zh, this message translates to:
  /// **'暂无可用模型'**
  String get modelNoneAvailable;

  /// No description provided for @modelDefaultsHint.
  ///
  /// In zh, this message translates to:
  /// **'会话和助手未指定模型时使用。'**
  String get modelDefaultsHint;

  /// No description provided for @manageProviders.
  ///
  /// In zh, this message translates to:
  /// **'管理服务商'**
  String get manageProviders;

  /// No description provided for @settingsModelList.
  ///
  /// In zh, this message translates to:
  /// **'模型管理'**
  String get settingsModelList;

  /// No description provided for @modelDefaultMark.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get modelDefaultMark;

  /// No description provided for @settingsTextOnly.
  ///
  /// In zh, this message translates to:
  /// **'文本'**
  String get settingsTextOnly;

  /// No description provided for @launchReadOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅只读工具'**
  String get launchReadOnly;

  /// No description provided for @launchRestricted.
  ///
  /// In zh, this message translates to:
  /// **'限定工具'**
  String get launchRestricted;

  /// No description provided for @composerReadOnlyNote.
  ///
  /// In zh, this message translates to:
  /// **'当前角色「{name}」仅配置只读工具，开启完全访问也不会授予写入或命令工具。'**
  String composerReadOnlyNote(String name);

  /// No description provided for @composerRestrictedNote.
  ///
  /// In zh, this message translates to:
  /// **'当前角色「{name}」已配置工具白名单（{count} 项），开启完全访问仅跳过白名单内工具的确认。'**
  String composerRestrictedNote(String name, int count);

  /// No description provided for @launchTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建对话'**
  String get launchTitle;

  /// No description provided for @launchWelcome.
  ///
  /// In zh, this message translates to:
  /// **'今天想做什么？'**
  String get launchWelcome;

  /// No description provided for @launchInputHint.
  ///
  /// In zh, this message translates to:
  /// **'描述任务，输入 / 选择命令，@ 引用工作区文件'**
  String get launchInputHint;

  /// No description provided for @launchReview.
  ///
  /// In zh, this message translates to:
  /// **'审查变更'**
  String get launchReview;

  /// No description provided for @launchProject.
  ///
  /// In zh, this message translates to:
  /// **'梳理项目'**
  String get launchProject;

  /// No description provided for @launchDocs.
  ///
  /// In zh, this message translates to:
  /// **'整理文档'**
  String get launchDocs;

  /// No description provided for @launchReviewPrompt.
  ///
  /// In zh, this message translates to:
  /// **'请审查当前工作区的变更，按风险排序并列出回归测试建议。'**
  String get launchReviewPrompt;

  /// No description provided for @launchDocsPrompt.
  ///
  /// In zh, this message translates to:
  /// **'根据最近的改动整理一份面向用户的更新说明。'**
  String get launchDocsPrompt;

  /// No description provided for @launchFavorites.
  ///
  /// In zh, this message translates to:
  /// **'常用助手'**
  String get launchFavorites;

  /// No description provided for @launchAllAssistants.
  ///
  /// In zh, this message translates to:
  /// **'全部助手'**
  String get launchAllAssistants;

  /// No description provided for @launchWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'选择工作区'**
  String get launchWorkspace;

  /// No description provided for @settingsReturnApp.
  ///
  /// In zh, this message translates to:
  /// **'返回应用'**
  String get settingsReturnApp;

  /// No description provided for @settingsGeneral.
  ///
  /// In zh, this message translates to:
  /// **'常规'**
  String get settingsGeneral;

  /// No description provided for @settingsConversation.
  ///
  /// In zh, this message translates to:
  /// **'对话与输入'**
  String get settingsConversation;

  /// No description provided for @settingsAbout.
  ///
  /// In zh, this message translates to:
  /// **'关于青鸾'**
  String get settingsAbout;

  /// No description provided for @settingsContext.
  ///
  /// In zh, this message translates to:
  /// **'上下文'**
  String get settingsContext;

  /// No description provided for @settingsModelDefaults.
  ///
  /// In zh, this message translates to:
  /// **'默认配置'**
  String get settingsModelDefaults;

  /// No description provided for @chooseModelLimit.
  ///
  /// In zh, this message translates to:
  /// **'选择{label}预设'**
  String chooseModelLimit(String label);

  /// No description provided for @modelSpecifications.
  ///
  /// In zh, this message translates to:
  /// **'模型规格'**
  String get modelSpecifications;

  /// No description provided for @modelCapabilities.
  ///
  /// In zh, this message translates to:
  /// **'模型能力'**
  String get modelCapabilities;

  /// No description provided for @modelCapabilitySource.
  ///
  /// In zh, this message translates to:
  /// **'能力来源'**
  String get modelCapabilitySource;

  /// No description provided for @modelDetails.
  ///
  /// In zh, this message translates to:
  /// **'模型详情'**
  String get modelDetails;

  /// No description provided for @settingsAllProviders.
  ///
  /// In zh, this message translates to:
  /// **'全部服务商'**
  String get settingsAllProviders;

  /// No description provided for @settingsManageModels.
  ///
  /// In zh, this message translates to:
  /// **'管理模型'**
  String get settingsManageModels;

  /// No description provided for @settingsAllModels.
  ///
  /// In zh, this message translates to:
  /// **'全部模型'**
  String get settingsAllModels;

  /// No description provided for @settingsDisabledModels.
  ///
  /// In zh, this message translates to:
  /// **'已停用'**
  String get settingsDisabledModels;

  /// No description provided for @settingsUnavailableModels.
  ///
  /// In zh, this message translates to:
  /// **'不可用'**
  String get settingsUnavailableModels;

  /// No description provided for @settingsModelSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索模型、ID 或服务商'**
  String get settingsModelSearch;

  /// No description provided for @settingsFollowUp.
  ///
  /// In zh, this message translates to:
  /// **'后续消息行为'**
  String get settingsFollowUp;

  /// No description provided for @settingsChooseLater.
  ///
  /// In zh, this message translates to:
  /// **'发送后选择'**
  String get settingsChooseLater;

  /// No description provided for @settingsSteer.
  ///
  /// In zh, this message translates to:
  /// **'引导当前任务'**
  String get settingsSteer;

  /// No description provided for @settingsEnqueue.
  ///
  /// In zh, this message translates to:
  /// **'加入队列'**
  String get settingsEnqueue;

  /// No description provided for @settingsFollowUpHint.
  ///
  /// In zh, this message translates to:
  /// **'发送后逐条选择引导或排队。'**
  String get settingsFollowUpHint;

  /// No description provided for @settingsCompactionHint.
  ///
  /// In zh, this message translates to:
  /// **'达到压缩阈值时整理上下文，保留对话历史。'**
  String get settingsCompactionHint;

  /// No description provided for @settingsSendKeyHint.
  ///
  /// In zh, this message translates to:
  /// **'Shift+Enter 换行。'**
  String get settingsSendKeyHint;

  /// No description provided for @settingsCtrlEnter.
  ///
  /// In zh, this message translates to:
  /// **'Ctrl+Enter'**
  String get settingsCtrlEnter;

  /// No description provided for @settingsCmdEnter.
  ///
  /// In zh, this message translates to:
  /// **'⌘+Enter'**
  String get settingsCmdEnter;

  /// No description provided for @settingsAutoTransport.
  ///
  /// In zh, this message translates to:
  /// **'自动（auto）'**
  String get settingsAutoTransport;

  /// No description provided for @settingsSse.
  ///
  /// In zh, this message translates to:
  /// **'SSE 流式'**
  String get settingsSse;

  /// No description provided for @settingsWebsocketCache.
  ///
  /// In zh, this message translates to:
  /// **'WebSocket（缓存会话）'**
  String get settingsWebsocketCache;

  /// No description provided for @advancedCompaction.
  ///
  /// In zh, this message translates to:
  /// **'自动压缩上下文'**
  String get advancedCompaction;

  /// No description provided for @advancedCacheWarming.
  ///
  /// In zh, this message translates to:
  /// **'Prompt 缓存预热'**
  String get advancedCacheWarming;

  /// No description provided for @advancedCacheOff.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get advancedCacheOff;

  /// No description provided for @advancedCacheStreaming.
  ///
  /// In zh, this message translates to:
  /// **'流式期间保持'**
  String get advancedCacheStreaming;

  /// No description provided for @advancedCacheIdle.
  ///
  /// In zh, this message translates to:
  /// **'空闲期间保持'**
  String get advancedCacheIdle;

  /// No description provided for @advancedTransport.
  ///
  /// In zh, this message translates to:
  /// **'模型传输方式'**
  String get advancedTransport;

  /// No description provided for @advancedRetry.
  ///
  /// In zh, this message translates to:
  /// **'请求失败自动重试'**
  String get advancedRetry;

  /// No description provided for @advancedProxy.
  ///
  /// In zh, this message translates to:
  /// **'HTTP/HTTPS 代理地址（留空直连）'**
  String get advancedProxy;

  /// No description provided for @removeWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'移除工作区'**
  String get removeWorkspace;

  /// No description provided for @removeWorkspaceConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确定移除工作区「{name}」？'**
  String removeWorkspaceConfirm(String name);

  /// No description provided for @removeWorkspaceDesc.
  ///
  /// In zh, this message translates to:
  /// **'仅移除没有关联会话的工作区，不删除磁盘文件。'**
  String get removeWorkspaceDesc;

  /// No description provided for @workspaceHasSessions.
  ///
  /// In zh, this message translates to:
  /// **'该工作区仍有关联会话（包括归档会话），暂不能移除。原历史和文件均保留。'**
  String get workspaceHasSessions;

  /// No description provided for @detachedWorkspaceChats.
  ///
  /// In zh, this message translates to:
  /// **'待恢复的工作区对话'**
  String get detachedWorkspaceChats;

  /// No description provided for @workspaceName.
  ///
  /// In zh, this message translates to:
  /// **'工作区名称'**
  String get workspaceName;

  /// No description provided for @workspacePath.
  ///
  /// In zh, this message translates to:
  /// **'目录路径'**
  String get workspacePath;

  /// No description provided for @searchChats.
  ///
  /// In zh, this message translates to:
  /// **'搜索对话'**
  String get searchChats;

  /// No description provided for @clearChatSearch.
  ///
  /// In zh, this message translates to:
  /// **'清除对话搜索'**
  String get clearChatSearch;

  /// No description provided for @noMatchingChats.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的会话'**
  String get noMatchingChats;

  /// No description provided for @pendingSection.
  ///
  /// In zh, this message translates to:
  /// **'待处理'**
  String get pendingSection;

  /// No description provided for @archivedSection.
  ///
  /// In zh, this message translates to:
  /// **'已归档'**
  String get archivedSection;

  /// No description provided for @settings.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settings;

  /// No description provided for @collapseSidebar.
  ///
  /// In zh, this message translates to:
  /// **'收起侧栏'**
  String get collapseSidebar;

  /// No description provided for @expandSidebar.
  ///
  /// In zh, this message translates to:
  /// **'展开侧栏'**
  String get expandSidebar;

  /// No description provided for @toggleInspector.
  ///
  /// In zh, this message translates to:
  /// **'切换检视器'**
  String get toggleInspector;

  /// No description provided for @close.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get close;

  /// No description provided for @cancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get confirm;

  /// No description provided for @save.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get delete;

  /// No description provided for @add.
  ///
  /// In zh, this message translates to:
  /// **'添加'**
  String get add;

  /// No description provided for @rename.
  ///
  /// In zh, this message translates to:
  /// **'重命名'**
  String get rename;

  /// No description provided for @archive.
  ///
  /// In zh, this message translates to:
  /// **'归档'**
  String get archive;

  /// No description provided for @restore.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get restore;

  /// No description provided for @restoreChat.
  ///
  /// In zh, this message translates to:
  /// **'恢复对话'**
  String get restoreChat;

  /// No description provided for @forkFromLastReply.
  ///
  /// In zh, this message translates to:
  /// **'从最后回复分叉'**
  String get forkFromLastReply;

  /// No description provided for @continueInWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'在工作区中继续'**
  String get continueInWorkspace;

  /// No description provided for @continueInNewDir.
  ///
  /// In zh, this message translates to:
  /// **'选择新目录继续'**
  String get continueInNewDir;

  /// No description provided for @archiveSourceChat.
  ///
  /// In zh, this message translates to:
  /// **'同时归档原自由对话'**
  String get archiveSourceChat;

  /// No description provided for @deleteChatTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除会话？'**
  String get deleteChatTitle;

  /// No description provided for @deleteChatDesc.
  ///
  /// In zh, this message translates to:
  /// **'删除后无法恢复，不删除工作区文件。'**
  String get deleteChatDesc;

  /// No description provided for @archivedReadOnlyNotice.
  ///
  /// In zh, this message translates to:
  /// **'此对话已归档'**
  String get archivedReadOnlyNotice;

  /// No description provided for @missingWorkspaceNotice.
  ///
  /// In zh, this message translates to:
  /// **'原工作区不可用，仅支持只读查看历史。'**
  String get missingWorkspaceNotice;

  /// No description provided for @runtimeDisconnectedBanner.
  ///
  /// In zh, this message translates to:
  /// **'本地连接中断，当前无法发送消息或提交审批，草稿已保留。'**
  String get runtimeDisconnectedBanner;

  /// No description provided for @runtimeStartingBanner.
  ///
  /// In zh, this message translates to:
  /// **'正在启动本地运行环境…'**
  String get runtimeStartingBanner;

  /// No description provided for @startupConnecting.
  ///
  /// In zh, this message translates to:
  /// **'正在连接本地运行环境…'**
  String get startupConnecting;

  /// No description provided for @startupLoadingSessions.
  ///
  /// In zh, this message translates to:
  /// **'正在加载会话…'**
  String get startupLoadingSessions;

  /// No description provided for @startupSessionLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'会话列表加载失败'**
  String get startupSessionLoadFailed;

  /// No description provided for @startupConnectionFailed.
  ///
  /// In zh, this message translates to:
  /// **'未能连接本地运行环境'**
  String get startupConnectionFailed;

  /// No description provided for @startupErrorDetails.
  ///
  /// In zh, this message translates to:
  /// **'错误详情'**
  String get startupErrorDetails;

  /// No description provided for @startupRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get startupRetry;

  /// No description provided for @runtimeErrorBanner.
  ///
  /// In zh, this message translates to:
  /// **'运行环境异常：{message}'**
  String runtimeErrorBanner(String message);

  /// No description provided for @reconnect.
  ///
  /// In zh, this message translates to:
  /// **'重新连接'**
  String get reconnect;

  /// No description provided for @restartRuntime.
  ///
  /// In zh, this message translates to:
  /// **'重启运行环境'**
  String get restartRuntime;

  /// No description provided for @exitDuringRunTitle.
  ///
  /// In zh, this message translates to:
  /// **'停止任务并退出？'**
  String get exitDuringRunTitle;

  /// No description provided for @restartDuringRunTitle.
  ///
  /// In zh, this message translates to:
  /// **'停止任务并重启运行环境？'**
  String get restartDuringRunTitle;

  /// No description provided for @runtimeInterruptionActive.
  ///
  /// In zh, this message translates to:
  /// **'有任务正在执行或等待审批。停止后不会自动继续。'**
  String get runtimeInterruptionActive;

  /// No description provided for @runtimeInterruptionUnknown.
  ///
  /// In zh, this message translates to:
  /// **'无法确认任务状态。继续可能会停止正在执行的任务。'**
  String get runtimeInterruptionUnknown;

  /// No description provided for @returnToApp.
  ///
  /// In zh, this message translates to:
  /// **'返回应用'**
  String get returnToApp;

  /// No description provided for @stopAndExit.
  ///
  /// In zh, this message translates to:
  /// **'停止任务并退出'**
  String get stopAndExit;

  /// No description provided for @stopAndRestart.
  ///
  /// In zh, this message translates to:
  /// **'停止任务并重启'**
  String get stopAndRestart;

  /// No description provided for @launchSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'选择工作区或直接开始自由对话'**
  String get launchSubtitle;

  /// No description provided for @supportsImagesLabel.
  ///
  /// In zh, this message translates to:
  /// **'支持图片输入'**
  String get supportsImagesLabel;

  /// No description provided for @attachFile.
  ///
  /// In zh, this message translates to:
  /// **'添加附件'**
  String get attachFile;

  /// No description provided for @removeAttachment.
  ///
  /// In zh, this message translates to:
  /// **'移除 {name}'**
  String removeAttachment(String name);

  /// No description provided for @clipboardImageName.
  ///
  /// In zh, this message translates to:
  /// **'剪贴板图片.png'**
  String get clipboardImageName;

  /// No description provided for @attachmentTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'文本附件不能超过 256 KiB'**
  String get attachmentTooLarge;

  /// No description provided for @imageAttachmentTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'单张图片不能超过 10 MiB'**
  String get imageAttachmentTooLarge;

  /// No description provided for @attachmentLimitReached.
  ///
  /// In zh, this message translates to:
  /// **'每条消息最多添加 6 个附件'**
  String get attachmentLimitReached;

  /// No description provided for @attachmentTotalLimitReached.
  ///
  /// In zh, this message translates to:
  /// **'附件合计不能超过 20 MiB'**
  String get attachmentTotalLimitReached;

  /// No description provided for @unsupportedAttachment.
  ///
  /// In zh, this message translates to:
  /// **'不支持的附件类型'**
  String get unsupportedAttachment;

  /// No description provided for @attachmentReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取附件'**
  String get attachmentReadFailed;

  /// No description provided for @textFileNotSupported.
  ///
  /// In zh, this message translates to:
  /// **'仅支持 UTF-8 文本文件'**
  String get textFileNotSupported;

  /// No description provided for @imagesNotSupportedByModel.
  ///
  /// In zh, this message translates to:
  /// **'当前模型不支持图片输入'**
  String get imagesNotSupportedByModel;

  /// No description provided for @fileReferenceLimitReached.
  ///
  /// In zh, this message translates to:
  /// **'每条消息最多引用 8 个文件'**
  String get fileReferenceLimitReached;

  /// No description provided for @fileRefNeedsWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'自由对话未绑定工作区，无法引用文件'**
  String get fileRefNeedsWorkspace;

  /// No description provided for @selectWorkspaceForFileRef.
  ///
  /// In zh, this message translates to:
  /// **'选择工作区后即可引用文件'**
  String get selectWorkspaceForFileRef;

  /// No description provided for @addWorkspaceFirst.
  ///
  /// In zh, this message translates to:
  /// **'请先添加可用的工作区'**
  String get addWorkspaceFirst;

  /// No description provided for @fileSearchFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法搜索工作区文件'**
  String get fileSearchFailed;

  /// No description provided for @commandBuiltin.
  ///
  /// In zh, this message translates to:
  /// **'内置'**
  String get commandBuiltin;

  /// No description provided for @commandSkill.
  ///
  /// In zh, this message translates to:
  /// **'技能'**
  String get commandSkill;

  /// No description provided for @noMatchingCommands.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的命令'**
  String get noMatchingCommands;

  /// No description provided for @commandsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法加载命令'**
  String get commandsLoadFailed;

  /// No description provided for @commandUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'当前无法执行此命令'**
  String get commandUnavailable;

  /// No description provided for @loadingSuggestions.
  ///
  /// In zh, this message translates to:
  /// **'正在查找…'**
  String get loadingSuggestions;

  /// No description provided for @composerPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'输入问题或任务…'**
  String get composerPlaceholder;

  /// No description provided for @composerBusyPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'输入补充要求，发送后选择引导或排队'**
  String get composerBusyPlaceholder;

  /// No description provided for @composerBusySteer.
  ///
  /// In zh, this message translates to:
  /// **'发送文字以引导当前任务'**
  String get composerBusySteer;

  /// No description provided for @composerBusyQueue.
  ///
  /// In zh, this message translates to:
  /// **'发送文字加入队列'**
  String get composerBusyQueue;

  /// No description provided for @composerPending.
  ///
  /// In zh, this message translates to:
  /// **'待选择'**
  String get composerPending;

  /// No description provided for @composerRestore.
  ///
  /// In zh, this message translates to:
  /// **'放回草稿'**
  String get composerRestore;

  /// No description provided for @composerSteering.
  ///
  /// In zh, this message translates to:
  /// **'引导'**
  String get composerSteering;

  /// No description provided for @composerFollowUp.
  ///
  /// In zh, this message translates to:
  /// **'排队'**
  String get composerFollowUp;

  /// No description provided for @composerReturned.
  ///
  /// In zh, this message translates to:
  /// **'待取回'**
  String get composerReturned;

  /// No description provided for @composerSteeringHint.
  ///
  /// In zh, this message translates to:
  /// **'当前执行边界后引导（仅普通文本）'**
  String get composerSteeringHint;

  /// No description provided for @composerFollowUpHint.
  ///
  /// In zh, this message translates to:
  /// **'当前任务及引导完成后执行（仅普通文本）'**
  String get composerFollowUpHint;

  /// No description provided for @composerRetrieveQueue.
  ///
  /// In zh, this message translates to:
  /// **'取回草稿'**
  String get composerRetrieveQueue;

  /// No description provided for @composerQueueHandled.
  ///
  /// In zh, this message translates to:
  /// **'输入已由扩展处理'**
  String get composerQueueHandled;

  /// No description provided for @composerSteeringCount.
  ///
  /// In zh, this message translates to:
  /// **'引导 {count} 条'**
  String composerSteeringCount(int count);

  /// No description provided for @composerFollowUpCount.
  ///
  /// In zh, this message translates to:
  /// **'排队 {count} 条'**
  String composerFollowUpCount(int count);

  /// No description provided for @composerReturnedCount.
  ///
  /// In zh, this message translates to:
  /// **'待取回 {count} 条'**
  String composerReturnedCount(int count);

  /// No description provided for @send.
  ///
  /// In zh, this message translates to:
  /// **'发送'**
  String get send;

  /// No description provided for @stopExecution.
  ///
  /// In zh, this message translates to:
  /// **'停止执行'**
  String get stopExecution;

  /// No description provided for @stopping.
  ///
  /// In zh, this message translates to:
  /// **'停止中'**
  String get stopping;

  /// No description provided for @noModelNotice.
  ///
  /// In zh, this message translates to:
  /// **'暂无可用模型，草稿已保留，配置模型服务商后可发送。'**
  String get noModelNotice;

  /// No description provided for @modelUnavailableNotice.
  ///
  /// In zh, this message translates to:
  /// **'所选模型不可用，请选择其他模型。'**
  String get modelUnavailableNotice;

  /// No description provided for @unavailableModelSuffix.
  ///
  /// In zh, this message translates to:
  /// **'不可用'**
  String get unavailableModelSuffix;

  /// No description provided for @configureProviders.
  ///
  /// In zh, this message translates to:
  /// **'配置模型服务商'**
  String get configureProviders;

  /// No description provided for @selectWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'选择工作区'**
  String get selectWorkspace;

  /// No description provided for @selectModel.
  ///
  /// In zh, this message translates to:
  /// **'选择模型'**
  String get selectModel;

  /// No description provided for @thinkingOff.
  ///
  /// In zh, this message translates to:
  /// **'关闭思考'**
  String get thinkingOff;

  /// No description provided for @thinkingMinimal.
  ///
  /// In zh, this message translates to:
  /// **'极简思考'**
  String get thinkingMinimal;

  /// No description provided for @thinkingLow.
  ///
  /// In zh, this message translates to:
  /// **'轻度思考'**
  String get thinkingLow;

  /// No description provided for @thinkingMedium.
  ///
  /// In zh, this message translates to:
  /// **'中度思考'**
  String get thinkingMedium;

  /// No description provided for @thinkingHigh.
  ///
  /// In zh, this message translates to:
  /// **'深度思考'**
  String get thinkingHigh;

  /// No description provided for @thinkingXHigh.
  ///
  /// In zh, this message translates to:
  /// **'极致思考'**
  String get thinkingXHigh;

  /// No description provided for @thinkingContentLabel.
  ///
  /// In zh, this message translates to:
  /// **'思考'**
  String get thinkingContentLabel;

  /// No description provided for @summaryShell.
  ///
  /// In zh, this message translates to:
  /// **'已运行 {count} 条命令'**
  String summaryShell(Object count);

  /// No description provided for @summaryRead.
  ///
  /// In zh, this message translates to:
  /// **'已读取文件 {count} 次'**
  String summaryRead(Object count);

  /// No description provided for @summaryEdit.
  ///
  /// In zh, this message translates to:
  /// **'已编辑文件 {count} 次'**
  String summaryEdit(Object count);

  /// No description provided for @summarySearch.
  ///
  /// In zh, this message translates to:
  /// **'已搜索 {count} 次'**
  String summarySearch(Object count);

  /// No description provided for @summaryWeb.
  ///
  /// In zh, this message translates to:
  /// **'已搜索网页 {count} 次'**
  String summaryWeb(Object count);

  /// No description provided for @summaryOther.
  ///
  /// In zh, this message translates to:
  /// **'已调用工具 {count} 次'**
  String summaryOther(Object count);

  /// No description provided for @chartDelta.
  ///
  /// In zh, this message translates to:
  /// **'新增'**
  String get chartDelta;

  /// No description provided for @chartTotal.
  ///
  /// In zh, this message translates to:
  /// **'总计'**
  String get chartTotal;

  /// No description provided for @chartCache.
  ///
  /// In zh, this message translates to:
  /// **'缓存'**
  String get chartCache;

  /// No description provided for @chartHistory.
  ///
  /// In zh, this message translates to:
  /// **'请求用量'**
  String get chartHistory;

  /// No description provided for @chartPeak.
  ///
  /// In zh, this message translates to:
  /// **'峰值 {tokens}'**
  String chartPeak(Object tokens);

  /// No description provided for @chartBaseline.
  ///
  /// In zh, this message translates to:
  /// **'首次记录'**
  String get chartBaseline;

  /// No description provided for @contextCacheRate.
  ///
  /// In zh, this message translates to:
  /// **'缓存命中率'**
  String get contextCacheRate;

  /// No description provided for @chartReset.
  ///
  /// In zh, this message translates to:
  /// **'上下文变更后首条记录'**
  String get chartReset;

  /// No description provided for @contextNotices.
  ///
  /// In zh, this message translates to:
  /// **'通知'**
  String get contextNotices;

  /// No description provided for @contextDetails.
  ///
  /// In zh, this message translates to:
  /// **'用量与权限'**
  String get contextDetails;

  /// No description provided for @contextMoreParts.
  ///
  /// In zh, this message translates to:
  /// **'再显示 {count} 项'**
  String contextMoreParts(Object count);

  /// No description provided for @contextLargestParts.
  ///
  /// In zh, this message translates to:
  /// **'仅列出 {total} 项中占用最大的 {shown} 项'**
  String contextLargestParts(Object shown, Object total);

  /// No description provided for @contextUnattributed.
  ///
  /// In zh, this message translates to:
  /// **'这部分用量无法从当前上下文内容中确定来源。'**
  String get contextUnattributed;

  /// No description provided for @contextMismatch.
  ///
  /// In zh, this message translates to:
  /// **'分类估算与上下文用量差异较大，暂不显示占比。'**
  String get contextMismatch;

  /// No description provided for @contextAdjusted.
  ///
  /// In zh, this message translates to:
  /// **'估算已按总量调整'**
  String get contextAdjusted;

  /// No description provided for @contextCompactAt.
  ///
  /// In zh, this message translates to:
  /// **'自动压缩阈值：{tokens} Token'**
  String contextCompactAt(Object tokens);

  /// No description provided for @contextNoRecords.
  ///
  /// In zh, this message translates to:
  /// **'没有可显示的记录'**
  String get contextNoRecords;

  /// No description provided for @contextThinkingHidden.
  ///
  /// In zh, this message translates to:
  /// **'已在偏好设置中关闭思考摘要'**
  String get contextThinkingHidden;

  /// No description provided for @contextConfigHint.
  ///
  /// In zh, this message translates to:
  /// **'仅提供用量估算，不展示内部指令。'**
  String get contextConfigHint;

  /// No description provided for @contextUser.
  ///
  /// In zh, this message translates to:
  /// **'用户'**
  String get contextUser;

  /// No description provided for @contextAssistant.
  ///
  /// In zh, this message translates to:
  /// **'助手'**
  String get contextAssistant;

  /// No description provided for @contextRaw.
  ///
  /// In zh, this message translates to:
  /// **'原始'**
  String get contextRaw;

  /// No description provided for @contextSave.
  ///
  /// In zh, this message translates to:
  /// **'保存用量数据'**
  String get contextSave;

  /// No description provided for @contextSavedError.
  ///
  /// In zh, this message translates to:
  /// **'无法保存用量数据'**
  String get contextSavedError;

  /// No description provided for @executionProcessLabel.
  ///
  /// In zh, this message translates to:
  /// **'执行过程'**
  String get executionProcessLabel;

  /// No description provided for @executionToolCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 次工具调用'**
  String executionToolCount(int count);

  /// No description provided for @executionToolSuccessCount.
  ///
  /// In zh, this message translates to:
  /// **'成功 {count} 次'**
  String executionToolSuccessCount(int count);

  /// No description provided for @executionToolFailureCount.
  ///
  /// In zh, this message translates to:
  /// **'失败 {count} 次'**
  String executionToolFailureCount(int count);

  /// No description provided for @scrollToBottom.
  ///
  /// In zh, this message translates to:
  /// **'回到底部'**
  String get scrollToBottom;

  /// No description provided for @timelinePreviousTurn.
  ///
  /// In zh, this message translates to:
  /// **'上一轮提问'**
  String get timelinePreviousTurn;

  /// No description provided for @timelineNextTurn.
  ///
  /// In zh, this message translates to:
  /// **'下一轮提问'**
  String get timelineNextTurn;

  /// No description provided for @timelineCurrentTurn.
  ///
  /// In zh, this message translates to:
  /// **'当前阅读轮次'**
  String get timelineCurrentTurn;

  /// No description provided for @timelineTurnNumber.
  ///
  /// In zh, this message translates to:
  /// **'第 {number} 轮'**
  String timelineTurnNumber(int number);

  /// No description provided for @timelineTurnRange.
  ///
  /// In zh, this message translates to:
  /// **'第 {first}–{last} 轮'**
  String timelineTurnRange(int first, int last);

  /// No description provided for @timelineJumpTurn.
  ///
  /// In zh, this message translates to:
  /// **'跳转第 {number} 轮'**
  String timelineJumpTurn(int number);

  /// No description provided for @timelineGroupContains.
  ///
  /// In zh, this message translates to:
  /// **'组内有{status}'**
  String timelineGroupContains(String status);

  /// No description provided for @timelineSearchMatch.
  ///
  /// In zh, this message translates to:
  /// **'查找命中'**
  String get timelineSearchMatch;

  /// No description provided for @timelineNewContent.
  ///
  /// In zh, this message translates to:
  /// **'有新内容'**
  String get timelineNewContent;

  /// No description provided for @copy.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In zh, this message translates to:
  /// **'已复制'**
  String get copied;

  /// No description provided for @quoteMessage.
  ///
  /// In zh, this message translates to:
  /// **'引用到草稿'**
  String get quoteMessage;

  /// No description provided for @statusIdle.
  ///
  /// In zh, this message translates to:
  /// **'空闲'**
  String get statusIdle;

  /// No description provided for @statusRunning.
  ///
  /// In zh, this message translates to:
  /// **'执行中'**
  String get statusRunning;

  /// No description provided for @statusWaitingApproval.
  ///
  /// In zh, this message translates to:
  /// **'等待审批'**
  String get statusWaitingApproval;

  /// No description provided for @statusStopping.
  ///
  /// In zh, this message translates to:
  /// **'停止中'**
  String get statusStopping;

  /// No description provided for @statusStopped.
  ///
  /// In zh, this message translates to:
  /// **'已停止'**
  String get statusStopped;

  /// No description provided for @statusCompleted.
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get statusCompleted;

  /// No description provided for @statusFailed.
  ///
  /// In zh, this message translates to:
  /// **'执行失败'**
  String get statusFailed;

  /// No description provided for @approvalRequiredTitle.
  ///
  /// In zh, this message translates to:
  /// **'需要工具执行审批'**
  String get approvalRequiredTitle;

  /// No description provided for @approvalAllow.
  ///
  /// In zh, this message translates to:
  /// **'允许'**
  String get approvalAllow;

  /// No description provided for @approvalDeny.
  ///
  /// In zh, this message translates to:
  /// **'拒绝'**
  String get approvalDeny;

  /// No description provided for @approvalStopTask.
  ///
  /// In zh, this message translates to:
  /// **'停止任务'**
  String get approvalStopTask;

  /// No description provided for @approvalDenyHint.
  ///
  /// In zh, this message translates to:
  /// **'拒绝原因（可选）'**
  String get approvalDenyHint;

  /// No description provided for @toolStatusRunning.
  ///
  /// In zh, this message translates to:
  /// **'运行中'**
  String get toolStatusRunning;

  /// No description provided for @toolStatusCompleted.
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get toolStatusCompleted;

  /// No description provided for @toolStatusFailed.
  ///
  /// In zh, this message translates to:
  /// **'执行失败'**
  String get toolStatusFailed;

  /// No description provided for @toolStatusDenied.
  ///
  /// In zh, this message translates to:
  /// **'已拒绝'**
  String get toolStatusDenied;

  /// No description provided for @toolOutputTruncated.
  ///
  /// In zh, this message translates to:
  /// **'工具输出已截断。'**
  String get toolOutputTruncated;

  /// No description provided for @toolCommandLabel.
  ///
  /// In zh, this message translates to:
  /// **'命令'**
  String get toolCommandLabel;

  /// No description provided for @toolInputLabel.
  ///
  /// In zh, this message translates to:
  /// **'输入参数'**
  String get toolInputLabel;

  /// No description provided for @toolOutputLabel.
  ///
  /// In zh, this message translates to:
  /// **'输出'**
  String get toolOutputLabel;

  /// No description provided for @toolSearchPattern.
  ///
  /// In zh, this message translates to:
  /// **'搜索模式'**
  String get toolSearchPattern;

  /// No description provided for @toolFilePath.
  ///
  /// In zh, this message translates to:
  /// **'文件路径'**
  String get toolFilePath;

  /// No description provided for @toolSearchPath.
  ///
  /// In zh, this message translates to:
  /// **'搜索范围'**
  String get toolSearchPath;

  /// No description provided for @toolReadOffset.
  ///
  /// In zh, this message translates to:
  /// **'起始行 {offset}'**
  String toolReadOffset(int offset);

  /// No description provided for @toolReadLimit.
  ///
  /// In zh, this message translates to:
  /// **'最多 {count} 行'**
  String toolReadLimit(int count);

  /// No description provided for @toolEditRequests.
  ///
  /// In zh, this message translates to:
  /// **'请求替换 {count} 处'**
  String toolEditRequests(int count);

  /// No description provided for @toolCopyOutput.
  ///
  /// In zh, this message translates to:
  /// **'复制输出'**
  String get toolCopyOutput;

  /// No description provided for @toolExpandText.
  ///
  /// In zh, this message translates to:
  /// **'展开全部内容'**
  String get toolExpandText;

  /// No description provided for @toolCollapseText.
  ///
  /// In zh, this message translates to:
  /// **'收起内容'**
  String get toolCollapseText;

  /// No description provided for @inspectorChanges.
  ///
  /// In zh, this message translates to:
  /// **'变更'**
  String get inspectorChanges;

  /// No description provided for @inspectorFiles.
  ///
  /// In zh, this message translates to:
  /// **'文件'**
  String get inspectorFiles;

  /// No description provided for @inspectorContext.
  ///
  /// In zh, this message translates to:
  /// **'上下文'**
  String get inspectorContext;

  /// No description provided for @inspectorSubagents.
  ///
  /// In zh, this message translates to:
  /// **'协作'**
  String get inspectorSubagents;

  /// No description provided for @inspectorArtifact.
  ///
  /// In zh, this message translates to:
  /// **'产物'**
  String get inspectorArtifact;

  /// No description provided for @subagentsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'当前会话尚无子代理执行记录'**
  String get subagentsEmpty;

  /// No description provided for @subagentsCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消子代理'**
  String get subagentsCancel;

  /// No description provided for @pipelineRunTitle.
  ///
  /// In zh, this message translates to:
  /// **'协作流水线'**
  String get pipelineRunTitle;

  /// No description provided for @pipelineRunAction.
  ///
  /// In zh, this message translates to:
  /// **'执行流水线'**
  String get pipelineRunAction;

  /// No description provided for @pipelineInputHint.
  ///
  /// In zh, this message translates to:
  /// **'输入交由流水线处理的目标'**
  String get pipelineInputHint;

  /// No description provided for @assistantCanBePrimary.
  ///
  /// In zh, this message translates to:
  /// **'可作为主对话助手'**
  String get assistantCanBePrimary;

  /// No description provided for @assistantCanBeDelegated.
  ///
  /// In zh, this message translates to:
  /// **'允许被主代理委派为子代理'**
  String get assistantCanBeDelegated;

  /// No description provided for @artifactHtmlTitle.
  ///
  /// In zh, this message translates to:
  /// **'HTML 代码'**
  String get artifactHtmlTitle;

  /// No description provided for @artifactOpenPanel.
  ///
  /// In zh, this message translates to:
  /// **'查看产物'**
  String get artifactOpenPanel;

  /// No description provided for @artifactSource.
  ///
  /// In zh, this message translates to:
  /// **'源码'**
  String get artifactSource;

  /// No description provided for @artifactPreview.
  ///
  /// In zh, this message translates to:
  /// **'预览'**
  String get artifactPreview;

  /// No description provided for @artifactOpenBrowser.
  ///
  /// In zh, this message translates to:
  /// **'在浏览器打开静态预览'**
  String get artifactOpenBrowser;

  /// No description provided for @artifactRefresh.
  ///
  /// In zh, this message translates to:
  /// **'重新读取文件'**
  String get artifactRefresh;

  /// No description provided for @artifactStaticNotice.
  ///
  /// In zh, this message translates to:
  /// **'静态预览 · 不执行脚本、不加载外部资源；应用内仅支持基础 HTML 和行内样式。浏览器可查看样式表。'**
  String get artifactStaticNotice;

  /// No description provided for @artifactPreviewUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'内容超过预览大小或复杂度限制，仅查看源码。'**
  String get artifactPreviewUnavailable;

  /// No description provided for @turnChangesGroup.
  ///
  /// In zh, this message translates to:
  /// **'本轮开始后检测到的变更'**
  String get turnChangesGroup;

  /// No description provided for @workspaceChangesGroup.
  ///
  /// In zh, this message translates to:
  /// **'其他工作区变更'**
  String get workspaceChangesGroup;

  /// No description provided for @noGitRepo.
  ///
  /// In zh, this message translates to:
  /// **'当前工作区不是 Git 仓库'**
  String get noGitRepo;

  /// No description provided for @noGitChanges.
  ///
  /// In zh, this message translates to:
  /// **'暂无 Git 变更'**
  String get noGitChanges;

  /// No description provided for @noWorkspaceForInspector.
  ///
  /// In zh, this message translates to:
  /// **'自由对话未绑定工作区'**
  String get noWorkspaceForInspector;

  /// No description provided for @filterFiles.
  ///
  /// In zh, this message translates to:
  /// **'筛选文件'**
  String get filterFiles;

  /// No description provided for @copyFilePath.
  ///
  /// In zh, this message translates to:
  /// **'复制相对路径'**
  String get copyFilePath;

  /// No description provided for @noMatchingFiles.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的文件'**
  String get noMatchingFiles;

  /// No description provided for @binaryFileNotice.
  ///
  /// In zh, this message translates to:
  /// **'二进制文件，不支持文本预览。'**
  String get binaryFileNotice;

  /// No description provided for @fileTruncatedNotice.
  ///
  /// In zh, this message translates to:
  /// **'文件较大，仅展示前 256 KiB 内容。'**
  String get fileTruncatedNotice;

  /// No description provided for @contextUsageTitle.
  ///
  /// In zh, this message translates to:
  /// **'上下文占用'**
  String get contextUsageTitle;

  /// No description provided for @contextUsageUnknown.
  ///
  /// In zh, this message translates to:
  /// **'未知（等待下一轮响应）'**
  String get contextUsageUnknown;

  /// No description provided for @sessionStatsTitle.
  ///
  /// In zh, this message translates to:
  /// **'会话用量统计'**
  String get sessionStatsTitle;

  /// No description provided for @availableToolsTitle.
  ///
  /// In zh, this message translates to:
  /// **'本会话可用工具'**
  String get availableToolsTitle;

  /// No description provided for @noToolsEnabled.
  ///
  /// In zh, this message translates to:
  /// **'当前会话未启用本地文件与命令工具。'**
  String get noToolsEnabled;

  /// No description provided for @contextFilesTitle.
  ///
  /// In zh, this message translates to:
  /// **'已加载上下文文件'**
  String get contextFilesTitle;

  /// No description provided for @noContextFiles.
  ///
  /// In zh, this message translates to:
  /// **'未发现上下文文件'**
  String get noContextFiles;

  /// No description provided for @settingsSearchPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'搜索设置'**
  String get settingsSearchPlaceholder;

  /// No description provided for @settingsEmptySearch.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的设置分类'**
  String get settingsEmptySearch;

  /// No description provided for @settingsShortcuts.
  ///
  /// In zh, this message translates to:
  /// **'快捷键'**
  String get settingsShortcuts;

  /// No description provided for @paletteTitle.
  ///
  /// In zh, this message translates to:
  /// **'搜索对话与命令'**
  String get paletteTitle;

  /// No description provided for @paletteSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索对话、工作区或快捷操作'**
  String get paletteSearchHint;

  /// No description provided for @paletteNoResults.
  ///
  /// In zh, this message translates to:
  /// **'无匹配结果'**
  String get paletteNoResults;

  /// No description provided for @paletteKeyboardHint.
  ///
  /// In zh, this message translates to:
  /// **'↑ ↓ 选择 · Enter 执行 · Esc 关闭'**
  String get paletteKeyboardHint;

  /// No description provided for @paletteNewChatHint.
  ///
  /// In zh, this message translates to:
  /// **'打开新对话并保留未发送的草稿'**
  String get paletteNewChatHint;

  /// No description provided for @findTitle.
  ///
  /// In zh, this message translates to:
  /// **'在对话中查找'**
  String get findTitle;

  /// No description provided for @findPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'查找消息正文'**
  String get findPlaceholder;

  /// No description provided for @findPrevious.
  ///
  /// In zh, this message translates to:
  /// **'上一条匹配消息'**
  String get findPrevious;

  /// No description provided for @findNext.
  ///
  /// In zh, this message translates to:
  /// **'下一条匹配消息'**
  String get findNext;

  /// No description provided for @findClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭对话查找'**
  String get findClose;

  /// No description provided for @findLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在加载消息'**
  String get findLoading;

  /// No description provided for @findLocateFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法定位该消息，请重试'**
  String get findLocateFailed;

  /// No description provided for @findMatchCount.
  ///
  /// In zh, this message translates to:
  /// **'{current}/{total} 条'**
  String findMatchCount(int current, int total);

  /// No description provided for @paletteSessions.
  ///
  /// In zh, this message translates to:
  /// **'对话'**
  String get paletteSessions;

  /// No description provided for @paletteActions.
  ///
  /// In zh, this message translates to:
  /// **'快捷操作'**
  String get paletteActions;

  /// No description provided for @paletteInspectorHint.
  ///
  /// In zh, this message translates to:
  /// **'变更、文件与上下文'**
  String get paletteInspectorHint;

  /// No description provided for @paletteSidebarHint.
  ///
  /// In zh, this message translates to:
  /// **'显示或隐藏对话列表'**
  String get paletteSidebarHint;

  /// No description provided for @paletteManageAssistants.
  ///
  /// In zh, this message translates to:
  /// **'管理助手'**
  String get paletteManageAssistants;

  /// No description provided for @paletteAssistantsHint.
  ///
  /// In zh, this message translates to:
  /// **'提示词与默认模型'**
  String get paletteAssistantsHint;

  /// No description provided for @paletteManageResources.
  ///
  /// In zh, this message translates to:
  /// **'管理扩展与技能'**
  String get paletteManageResources;

  /// No description provided for @paletteResourcesHint.
  ///
  /// In zh, this message translates to:
  /// **'技能、扩展与扩展包'**
  String get paletteResourcesHint;

  /// No description provided for @paletteOpenSettings.
  ///
  /// In zh, this message translates to:
  /// **'打开设置'**
  String get paletteOpenSettings;

  /// No description provided for @paletteSettingsHint.
  ///
  /// In zh, this message translates to:
  /// **'外观、模型与权限'**
  String get paletteSettingsHint;

  /// No description provided for @paletteShortcutsHint.
  ///
  /// In zh, this message translates to:
  /// **'录制按键与恢复默认'**
  String get paletteShortcutsHint;

  /// No description provided for @shortcutToggleSidebar.
  ///
  /// In zh, this message translates to:
  /// **'切换侧栏'**
  String get shortcutToggleSidebar;

  /// No description provided for @shortcutReset.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get shortcutReset;

  /// No description provided for @shortcutRecordingHint.
  ///
  /// In zh, this message translates to:
  /// **'点击快捷键可重新录制。保留系统及常用文本编辑快捷键。'**
  String get shortcutRecordingHint;

  /// No description provided for @shortcutPressKey.
  ///
  /// In zh, this message translates to:
  /// **'按下字母或数字键以绑定，按 Esc 取消。'**
  String get shortcutPressKey;

  /// No description provided for @shortcutConflict.
  ///
  /// In zh, this message translates to:
  /// **'该按键已被使用或保留，请选择其他按键。'**
  String get shortcutConflict;

  /// No description provided for @shortcutSend.
  ///
  /// In zh, this message translates to:
  /// **'发送消息'**
  String get shortcutSend;

  /// No description provided for @shortcutNewLine.
  ///
  /// In zh, this message translates to:
  /// **'输入换行'**
  String get shortcutNewLine;

  /// No description provided for @shortcutDismiss.
  ///
  /// In zh, this message translates to:
  /// **'关闭弹层'**
  String get shortcutDismiss;

  /// No description provided for @settingsAppearance.
  ///
  /// In zh, this message translates to:
  /// **'外观'**
  String get settingsAppearance;

  /// No description provided for @settingsProviders.
  ///
  /// In zh, this message translates to:
  /// **'模型服务商'**
  String get settingsProviders;

  /// No description provided for @providerModelList.
  ///
  /// In zh, this message translates to:
  /// **'模型列表'**
  String get providerModelList;

  /// No description provided for @providerConnectionSettings.
  ///
  /// In zh, this message translates to:
  /// **'连接配置'**
  String get providerConnectionSettings;

  /// No description provided for @settingsModels.
  ///
  /// In zh, this message translates to:
  /// **'模型'**
  String get settingsModels;

  /// No description provided for @settingsPermissions.
  ///
  /// In zh, this message translates to:
  /// **'权限与安全'**
  String get settingsPermissions;

  /// No description provided for @settingsData.
  ///
  /// In zh, this message translates to:
  /// **'数据管理'**
  String get settingsData;

  /// No description provided for @dataTotalChats.
  ///
  /// In zh, this message translates to:
  /// **'对话总数'**
  String get dataTotalChats;

  /// No description provided for @dataDrafts.
  ///
  /// In zh, this message translates to:
  /// **'未发送草稿'**
  String get dataDrafts;

  /// No description provided for @dataViewArchives.
  ///
  /// In zh, this message translates to:
  /// **'查看归档'**
  String get dataViewArchives;

  /// No description provided for @dataClearArchives.
  ///
  /// In zh, this message translates to:
  /// **'清空归档'**
  String get dataClearArchives;

  /// No description provided for @dataClearTitle.
  ///
  /// In zh, this message translates to:
  /// **'清空已归档对话？'**
  String get dataClearTitle;

  /// No description provided for @dataClearDescription.
  ///
  /// In zh, this message translates to:
  /// **'永久删除这 {count} 个已归档对话及其草稿。不会删除工作区文件、未归档对话或新建草稿。'**
  String dataClearDescription(int count);

  /// No description provided for @dataClearResult.
  ///
  /// In zh, this message translates to:
  /// **'已清理 {deleted} 个，未清理 {remaining} 个'**
  String dataClearResult(int deleted, int remaining);

  /// No description provided for @dataClearNote.
  ///
  /// In zh, this message translates to:
  /// **'仅清理确认时选定且仍处于归档状态的对话，保留其他对话及独立分叉。'**
  String get dataClearNote;

  /// No description provided for @dataClearing.
  ///
  /// In zh, this message translates to:
  /// **'正在清理归档'**
  String get dataClearing;

  /// No description provided for @diagnosticsCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制脱敏诊断摘要'**
  String get diagnosticsCopy;

  /// No description provided for @diagnosticsCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制诊断摘要'**
  String get diagnosticsCopied;

  /// No description provided for @diagnosticsCopyFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法访问剪贴板'**
  String get diagnosticsCopyFailed;

  /// No description provided for @settingsDiagnostics.
  ///
  /// In zh, this message translates to:
  /// **'状态与诊断'**
  String get settingsDiagnostics;

  /// No description provided for @settingsUpdates.
  ///
  /// In zh, this message translates to:
  /// **'版本与更新'**
  String get settingsUpdates;

  /// No description provided for @updateCurrentVersion.
  ///
  /// In zh, this message translates to:
  /// **'当前版本'**
  String get updateCurrentVersion;

  /// No description provided for @updateChannel.
  ///
  /// In zh, this message translates to:
  /// **'更新渠道'**
  String get updateChannel;

  /// No description provided for @updateChannelPreview.
  ///
  /// In zh, this message translates to:
  /// **'预览版'**
  String get updateChannelPreview;

  /// No description provided for @updateChannelStable.
  ///
  /// In zh, this message translates to:
  /// **'正式版'**
  String get updateChannelStable;

  /// No description provided for @updateIdle.
  ///
  /// In zh, this message translates to:
  /// **'检查是否有新版本。'**
  String get updateIdle;

  /// No description provided for @updateCheck.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get updateCheck;

  /// No description provided for @updateChecking.
  ///
  /// In zh, this message translates to:
  /// **'正在检查更新…'**
  String get updateChecking;

  /// No description provided for @updateNoReleases.
  ///
  /// In zh, this message translates to:
  /// **'暂无可用更新'**
  String get updateNoReleases;

  /// No description provided for @updateUpToDate.
  ///
  /// In zh, this message translates to:
  /// **'当前已是最新版本'**
  String get updateUpToDate;

  /// No description provided for @updateFound.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本，正在准备下载。'**
  String get updateFound;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本 {version}'**
  String updateAvailableTitle(String version);

  /// No description provided for @updatePublishedAt.
  ///
  /// In zh, this message translates to:
  /// **'发布日期：{date}'**
  String updatePublishedAt(String date);

  /// No description provided for @updatePackageSize.
  ///
  /// In zh, this message translates to:
  /// **'安装包大小：{size}'**
  String updatePackageSize(String size);

  /// No description provided for @updateReleaseNotes.
  ///
  /// In zh, this message translates to:
  /// **'更新内容'**
  String get updateReleaseNotes;

  /// No description provided for @updateDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载更新…'**
  String get updateDownloading;

  /// No description provided for @updateDownloadComplete.
  ///
  /// In zh, this message translates to:
  /// **'下载完成，SHA-256 校验通过'**
  String get updateDownloadComplete;

  /// No description provided for @updateDownloadPath.
  ///
  /// In zh, this message translates to:
  /// **'文件位置'**
  String get updateDownloadPath;

  /// No description provided for @updateFailed.
  ///
  /// In zh, this message translates to:
  /// **'更新操作失败，请稍后重试。'**
  String get updateFailed;

  /// No description provided for @updateRetryDownload.
  ///
  /// In zh, this message translates to:
  /// **'重新下载'**
  String get updateRetryDownload;

  /// No description provided for @updateViewRelease.
  ///
  /// In zh, this message translates to:
  /// **'查看完整发布说明'**
  String get updateViewRelease;

  /// No description provided for @updateNotice.
  ///
  /// In zh, this message translates to:
  /// **'发现青鸾新版本 {version}。'**
  String updateNotice(String version);

  /// No description provided for @updateViewUpdate.
  ///
  /// In zh, this message translates to:
  /// **'查看更新'**
  String get updateViewUpdate;

  /// No description provided for @updateDismiss.
  ///
  /// In zh, this message translates to:
  /// **'稍后'**
  String get updateDismiss;

  /// No description provided for @updateOpenFolder.
  ///
  /// In zh, this message translates to:
  /// **'打开下载目录'**
  String get updateOpenFolder;

  /// No description provided for @updateOpenFolderFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开下载目录'**
  String get updateOpenFolderFailed;

  /// No description provided for @themeModeLabel.
  ///
  /// In zh, this message translates to:
  /// **'主题'**
  String get themeModeLabel;

  /// No description provided for @themeModeDesc.
  ///
  /// In zh, this message translates to:
  /// **'选择浅色、深色或跟随系统'**
  String get themeModeDesc;

  /// No description provided for @themeSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get themeDark;

  /// No description provided for @compactModeLabel.
  ///
  /// In zh, this message translates to:
  /// **'紧凑模式'**
  String get compactModeLabel;

  /// No description provided for @compactModeDesc.
  ///
  /// In zh, this message translates to:
  /// **'减小列表与内容间距，同屏显示更多内容'**
  String get compactModeDesc;

  /// No description provided for @fontSizeLabel.
  ///
  /// In zh, this message translates to:
  /// **'对话字号'**
  String get fontSizeLabel;

  /// No description provided for @fontSizeDesc.
  ///
  /// In zh, this message translates to:
  /// **'调整对话正文的字号'**
  String get fontSizeDesc;

  /// No description provided for @fontSizeSmall.
  ///
  /// In zh, this message translates to:
  /// **'较小 (13)'**
  String get fontSizeSmall;

  /// No description provided for @fontSizeMedium.
  ///
  /// In zh, this message translates to:
  /// **'标准 (14)'**
  String get fontSizeMedium;

  /// No description provided for @fontSizeLarge.
  ///
  /// In zh, this message translates to:
  /// **'较大 (15)'**
  String get fontSizeLarge;

  /// No description provided for @addCustomProvider.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义服务商'**
  String get addCustomProvider;

  /// No description provided for @modelDirectoryProtocol.
  ///
  /// In zh, this message translates to:
  /// **'模型目录协议'**
  String get modelDirectoryProtocol;

  /// No description provided for @directoryRefresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新目录'**
  String get directoryRefresh;

  /// No description provided for @directoryRefreshing.
  ///
  /// In zh, this message translates to:
  /// **'正在刷新…'**
  String get directoryRefreshing;

  /// No description provided for @directoryRefreshNoNewModels.
  ///
  /// In zh, this message translates to:
  /// **'目录已刷新，暂无新增模型。'**
  String get directoryRefreshNoNewModels;

  /// No description provided for @importDirectoryModels.
  ///
  /// In zh, this message translates to:
  /// **'导入新增模型'**
  String get importDirectoryModels;

  /// No description provided for @directoryModelMissing.
  ///
  /// In zh, this message translates to:
  /// **'目录未返回 · 不可用'**
  String get directoryModelMissing;

  /// No description provided for @discoverModels.
  ///
  /// In zh, this message translates to:
  /// **'获取模型'**
  String get discoverModels;

  /// No description provided for @discoveringModels.
  ///
  /// In zh, this message translates to:
  /// **'正在获取模型…'**
  String get discoveringModels;

  /// No description provided for @discoveredModels.
  ///
  /// In zh, this message translates to:
  /// **'选择要添加的模型'**
  String get discoveredModels;

  /// No description provided for @emptyModelDirectory.
  ///
  /// In zh, this message translates to:
  /// **'未发现模型，可保存服务商后手动添加。'**
  String get emptyModelDirectory;

  /// No description provided for @importModelLimits.
  ///
  /// In zh, this message translates to:
  /// **'仅为选中模型补充目录未提供的上限。保存后可单独调整。'**
  String get importModelLimits;

  /// No description provided for @selectAllDiscoveredModels.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get selectAllDiscoveredModels;

  /// No description provided for @clearDiscoveredModelsSelection.
  ///
  /// In zh, this message translates to:
  /// **'取消全选'**
  String get clearDiscoveredModelsSelection;

  /// No description provided for @backToConnection.
  ///
  /// In zh, this message translates to:
  /// **'返回连接配置'**
  String get backToConnection;

  /// No description provided for @providerIdLabel.
  ///
  /// In zh, this message translates to:
  /// **'服务商标识'**
  String get providerIdLabel;

  /// No description provided for @providerNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'显示名称'**
  String get providerNameLabel;

  /// No description provided for @providerApiTypeLabel.
  ///
  /// In zh, this message translates to:
  /// **'API 类型'**
  String get providerApiTypeLabel;

  /// No description provided for @providerBaseUrlLabel.
  ///
  /// In zh, this message translates to:
  /// **'服务地址'**
  String get providerBaseUrlLabel;

  /// No description provided for @apiKeyLabel.
  ///
  /// In zh, this message translates to:
  /// **'API Key'**
  String get apiKeyLabel;

  /// No description provided for @apiKeyConfigured.
  ///
  /// In zh, this message translates to:
  /// **'已配置凭据（{source}）'**
  String apiKeyConfigured(String source);

  /// No description provided for @apiKeyNotConfigured.
  ///
  /// In zh, this message translates to:
  /// **'未配置凭据'**
  String get apiKeyNotConfigured;

  /// No description provided for @apiKeyHint.
  ///
  /// In zh, this message translates to:
  /// **'凭据仅保存在本机运行环境中，不会回显完整密钥或写入日志。'**
  String get apiKeyHint;

  /// No description provided for @providerBusyNotice.
  ///
  /// In zh, this message translates to:
  /// **'此服务商有任务正在执行，任务结束后可修改配置。'**
  String get providerBusyNotice;

  /// No description provided for @providerSettingsSaved.
  ///
  /// In zh, this message translates to:
  /// **'服务商配置已保存'**
  String get providerSettingsSaved;

  /// No description provided for @providerApiKeySaved.
  ///
  /// In zh, this message translates to:
  /// **'API Key 已保存'**
  String get providerApiKeySaved;

  /// No description provided for @providerApiKeyRemoved.
  ///
  /// In zh, this message translates to:
  /// **'已移除 API Key'**
  String get providerApiKeyRemoved;

  /// No description provided for @saveApiKey.
  ///
  /// In zh, this message translates to:
  /// **'保存密钥'**
  String get saveApiKey;

  /// No description provided for @removeApiKey.
  ///
  /// In zh, this message translates to:
  /// **'移除密钥'**
  String get removeApiKey;

  /// No description provided for @checkConnection.
  ///
  /// In zh, this message translates to:
  /// **'检查连接'**
  String get checkConnection;

  /// No description provided for @deleteProvider.
  ///
  /// In zh, this message translates to:
  /// **'删除服务商'**
  String get deleteProvider;

  /// No description provided for @unsavedChangesTitle.
  ///
  /// In zh, this message translates to:
  /// **'放弃未保存的修改？'**
  String get unsavedChangesTitle;

  /// No description provided for @unsavedChangesDesc.
  ///
  /// In zh, this message translates to:
  /// **'离开后，未保存的服务商设置和密钥输入将丢失。'**
  String get unsavedChangesDesc;

  /// No description provided for @discard.
  ///
  /// In zh, this message translates to:
  /// **'放弃'**
  String get discard;

  /// No description provided for @defaultModelLabel.
  ///
  /// In zh, this message translates to:
  /// **'默认模型'**
  String get defaultModelLabel;

  /// No description provided for @defaultModelAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动选择可用模型'**
  String get defaultModelAuto;

  /// No description provided for @defaultThinkingLabel.
  ///
  /// In zh, this message translates to:
  /// **'默认思考深度'**
  String get defaultThinkingLabel;

  /// No description provided for @addCustomModel.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义模型'**
  String get addCustomModel;

  /// No description provided for @modelIdLabel.
  ///
  /// In zh, this message translates to:
  /// **'模型 ID'**
  String get modelIdLabel;

  /// No description provided for @modelNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'模型名称'**
  String get modelNameLabel;

  /// No description provided for @contextWindowLabel.
  ///
  /// In zh, this message translates to:
  /// **'上下文上限'**
  String get contextWindowLabel;

  /// No description provided for @maxTokensLabel.
  ///
  /// In zh, this message translates to:
  /// **'最大输出 Token'**
  String get maxTokensLabel;

  /// No description provided for @supportsReasoningLabel.
  ///
  /// In zh, this message translates to:
  /// **'支持思考深度'**
  String get supportsReasoningLabel;

  /// No description provided for @capabilitySourcePi.
  ///
  /// In zh, this message translates to:
  /// **'Pi 模型目录'**
  String get capabilitySourcePi;

  /// No description provided for @capabilitySourceManual.
  ///
  /// In zh, this message translates to:
  /// **'手动配置'**
  String get capabilitySourceManual;

  /// No description provided for @capabilitySourceUnconfirmed.
  ///
  /// In zh, this message translates to:
  /// **'能力待确认'**
  String get capabilitySourceUnconfirmed;

  /// No description provided for @useCatalogReference.
  ///
  /// In zh, this message translates to:
  /// **'采用 Pi 目录参考（{provider}）'**
  String useCatalogReference(String provider);

  /// No description provided for @modelAdvancedOptions.
  ///
  /// In zh, this message translates to:
  /// **'高级兼容配置'**
  String get modelAdvancedOptions;

  /// No description provided for @modelCheck.
  ///
  /// In zh, this message translates to:
  /// **'验证模型'**
  String get modelCheck;

  /// No description provided for @modelCheckDescription.
  ///
  /// In zh, this message translates to:
  /// **'发送一条简短的文本请求以验证推理接口，可能产生少量费用。不调用工具或修改对话。'**
  String get modelCheckDescription;

  /// No description provided for @modelChecking.
  ///
  /// In zh, this message translates to:
  /// **'正在验证模型…'**
  String get modelChecking;

  /// No description provided for @modelCheckStart.
  ///
  /// In zh, this message translates to:
  /// **'发送测试请求'**
  String get modelCheckStart;

  /// No description provided for @modelCheckLatency.
  ///
  /// In zh, this message translates to:
  /// **'耗时 {ms} ms'**
  String modelCheckLatency(int ms);

  /// No description provided for @thinkingMappingHint.
  ///
  /// In zh, this message translates to:
  /// **'可将思考档位映射为服务商接受的值。留空使用同名值，关闭档位沿用 Pi 默认值。'**
  String get thinkingMappingHint;

  /// No description provided for @thinkingMax.
  ///
  /// In zh, this message translates to:
  /// **'最高思考深度'**
  String get thinkingMax;

  /// No description provided for @thinkingMappingLabel.
  ///
  /// In zh, this message translates to:
  /// **'{level} 映射值'**
  String thinkingMappingLabel(String level);

  /// No description provided for @compatDeveloperRole.
  ///
  /// In zh, this message translates to:
  /// **'Developer 角色'**
  String get compatDeveloperRole;

  /// No description provided for @compatStore.
  ///
  /// In zh, this message translates to:
  /// **'store 参数'**
  String get compatStore;

  /// No description provided for @compatReasoningEffort.
  ///
  /// In zh, this message translates to:
  /// **'reasoning_effort 参数'**
  String get compatReasoningEffort;

  /// No description provided for @compatStreamingUsage.
  ///
  /// In zh, this message translates to:
  /// **'流式用量统计'**
  String get compatStreamingUsage;

  /// No description provided for @compatMaxOutputTokens.
  ///
  /// In zh, this message translates to:
  /// **'max_output_tokens 参数'**
  String get compatMaxOutputTokens;

  /// No description provided for @compatAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动（Pi 默认）'**
  String get compatAuto;

  /// No description provided for @compatYes.
  ///
  /// In zh, this message translates to:
  /// **'支持'**
  String get compatYes;

  /// No description provided for @compatNo.
  ///
  /// In zh, this message translates to:
  /// **'不支持'**
  String get compatNo;

  /// No description provided for @compatOutputTokenField.
  ///
  /// In zh, this message translates to:
  /// **'输出 Token 参数'**
  String get compatOutputTokenField;

  /// No description provided for @approvalPolicyLabel.
  ///
  /// In zh, this message translates to:
  /// **'默认工具权限'**
  String get approvalPolicyLabel;

  /// No description provided for @approvalPolicyHighRisk.
  ///
  /// In zh, this message translates to:
  /// **'常规操作直接执行，检测到风险时才询问。'**
  String get approvalPolicyHighRisk;

  /// No description provided for @approvalPolicyAlways.
  ///
  /// In zh, this message translates to:
  /// **'每次调用工具前，先征求你的同意。'**
  String get approvalPolicyAlways;

  /// No description provided for @approvalPolicyAlwaysShort.
  ///
  /// In zh, this message translates to:
  /// **'每次询问'**
  String get approvalPolicyAlwaysShort;

  /// No description provided for @approvalPolicyHighRiskShort.
  ///
  /// In zh, this message translates to:
  /// **'自动审批'**
  String get approvalPolicyHighRiskShort;

  /// No description provided for @approvalPolicyLeadAutoShort.
  ///
  /// In zh, this message translates to:
  /// **'主代理自动审批'**
  String get approvalPolicyLeadAutoShort;

  /// No description provided for @approvalPolicyLeadAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动放行工作区常规读写与白名单命令，高危红线仍需人工确认。'**
  String get approvalPolicyLeadAuto;

  /// No description provided for @approvalPolicyFullAccessShort.
  ///
  /// In zh, this message translates to:
  /// **'完全访问'**
  String get approvalPolicyFullAccessShort;

  /// No description provided for @approvalPolicyFullAccess.
  ///
  /// In zh, this message translates to:
  /// **'不再询问。工具可使用应用已有的文件、终端和网络权限。'**
  String get approvalPolicyFullAccess;

  /// No description provided for @approvalPolicyFullAccessTitle.
  ///
  /// In zh, this message translates to:
  /// **'启用完全访问？'**
  String get approvalPolicyFullAccessTitle;

  /// No description provided for @approvalPolicyFullAccessWarning.
  ///
  /// In zh, this message translates to:
  /// **'在当前会话中，工具将不再等待确认。系统权限和工作区信任设置不变。'**
  String get approvalPolicyFullAccessWarning;

  /// No description provided for @approvalPolicyFullAccessEnable.
  ///
  /// In zh, this message translates to:
  /// **'启用完全访问'**
  String get approvalPolicyFullAccessEnable;

  /// No description provided for @permissionSelectTooltip.
  ///
  /// In zh, this message translates to:
  /// **'选择工具权限'**
  String get permissionSelectTooltip;

  /// No description provided for @securityBoundaryNote.
  ///
  /// In zh, this message translates to:
  /// **'完全访问只能为当前会话单独开启。工具以应用的本地权限运行，审批不等同于系统沙箱。'**
  String get securityBoundaryNote;

  /// No description provided for @copyCode.
  ///
  /// In zh, this message translates to:
  /// **'复制代码'**
  String get copyCode;

  /// No description provided for @expandCode.
  ///
  /// In zh, this message translates to:
  /// **'展开全部 {count} 行'**
  String expandCode(int count);

  /// No description provided for @collapseCode.
  ///
  /// In zh, this message translates to:
  /// **'收起代码'**
  String get collapseCode;

  /// No description provided for @loadExternalImage.
  ///
  /// In zh, this message translates to:
  /// **'加载外部图片'**
  String get loadExternalImage;

  /// No description provided for @imagePreview.
  ///
  /// In zh, this message translates to:
  /// **'预览图片'**
  String get imagePreview;

  /// No description provided for @imageUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'图片无法显示'**
  String get imageUnavailable;

  /// No description provided for @openLinkFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开链接'**
  String get openLinkFailed;

  /// No description provided for @unsupportedMessageLink.
  ///
  /// In zh, this message translates to:
  /// **'不支持此链接，仅可打开网页或定位本机文件。'**
  String get unsupportedMessageLink;

  /// No description provided for @localLinkUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'找不到此文件或文件夹，或没有访问权限。'**
  String get localLinkUnavailable;

  /// No description provided for @localMessageLinkTitle.
  ///
  /// In zh, this message translates to:
  /// **'定位本地文件？'**
  String get localMessageLinkTitle;

  /// No description provided for @localDirectoryLinkTitle.
  ///
  /// In zh, this message translates to:
  /// **'定位本地文件夹？'**
  String get localDirectoryLinkTitle;

  /// No description provided for @localHtmlLinkWarning.
  ///
  /// In zh, this message translates to:
  /// **'用系统应用打开 HTML 时，页面可能执行脚本。请只打开你信任的文件。'**
  String get localHtmlLinkWarning;

  /// No description provided for @revealLocalLink.
  ///
  /// In zh, this message translates to:
  /// **'在文件夹中显示'**
  String get revealLocalLink;

  /// No description provided for @openLocalDocument.
  ///
  /// In zh, this message translates to:
  /// **'打开文件'**
  String get openLocalDocument;

  /// No description provided for @connStatusLabel.
  ///
  /// In zh, this message translates to:
  /// **'连接状态'**
  String get connStatusLabel;

  /// No description provided for @connConnected.
  ///
  /// In zh, this message translates to:
  /// **'已连接'**
  String get connConnected;

  /// No description provided for @connConnecting.
  ///
  /// In zh, this message translates to:
  /// **'连接中'**
  String get connConnecting;

  /// No description provided for @connReconnecting.
  ///
  /// In zh, this message translates to:
  /// **'重连中'**
  String get connReconnecting;

  /// No description provided for @connDisconnected.
  ///
  /// In zh, this message translates to:
  /// **'连接断开'**
  String get connDisconnected;

  /// No description provided for @runModeLabel.
  ///
  /// In zh, this message translates to:
  /// **'运行模式'**
  String get runModeLabel;

  /// No description provided for @runModeLocal.
  ///
  /// In zh, this message translates to:
  /// **'桌面本地运行'**
  String get runModeLocal;

  /// No description provided for @activeTasksLabel.
  ///
  /// In zh, this message translates to:
  /// **'进行中任务'**
  String get activeTasksLabel;

  /// No description provided for @availableModelsCountLabel.
  ///
  /// In zh, this message translates to:
  /// **'可用模型数'**
  String get availableModelsCountLabel;

  /// No description provided for @appVersionLabel.
  ///
  /// In zh, this message translates to:
  /// **'青鸾版本'**
  String get appVersionLabel;

  /// No description provided for @piVersionLabel.
  ///
  /// In zh, this message translates to:
  /// **'Pi 内核版本'**
  String get piVersionLabel;

  /// No description provided for @showThinkingLabel.
  ///
  /// In zh, this message translates to:
  /// **'显示思考摘要'**
  String get showThinkingLabel;

  /// No description provided for @showThinkingDesc.
  ///
  /// In zh, this message translates to:
  /// **'只展示模型提供的摘要。'**
  String get showThinkingDesc;

  /// No description provided for @workspaceTrustBannerText.
  ///
  /// In zh, this message translates to:
  /// **'工作区「{name}」包含本地技能或扩展。未信任前不会加载这些本地资源，仍会按规范读取 AGENTS.md；信任不等同于跳过工具审批或系统沙箱。'**
  String workspaceTrustBannerText(String name);

  /// No description provided for @trustDenyOnce.
  ///
  /// In zh, this message translates to:
  /// **'仅本次拒绝'**
  String get trustDenyOnce;

  /// No description provided for @trustDenyAlways.
  ///
  /// In zh, this message translates to:
  /// **'始终拒绝'**
  String get trustDenyAlways;

  /// No description provided for @trustWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'信任此工作区'**
  String get trustWorkspace;

  /// No description provided for @resourcePolicyLabel.
  ///
  /// In zh, this message translates to:
  /// **'工作区本地资源默认策略'**
  String get resourcePolicyLabel;

  /// No description provided for @resourcePolicyAsk.
  ///
  /// In zh, this message translates to:
  /// **'首次询问（发现工作区本地技能或扩展时提示确认）'**
  String get resourcePolicyAsk;

  /// No description provided for @resourcePolicyDeny.
  ///
  /// In zh, this message translates to:
  /// **'始终拒绝（默认不加载工作区本地技能与扩展）'**
  String get resourcePolicyDeny;

  /// No description provided for @workspaceTrustListTitle.
  ///
  /// In zh, this message translates to:
  /// **'工作区信任状态'**
  String get workspaceTrustListTitle;

  /// No description provided for @trustStatusTrusted.
  ///
  /// In zh, this message translates to:
  /// **'已信任'**
  String get trustStatusTrusted;

  /// No description provided for @trustStatusDenied.
  ///
  /// In zh, this message translates to:
  /// **'已拒绝'**
  String get trustStatusDenied;

  /// No description provided for @trustStatusSessionDenied.
  ///
  /// In zh, this message translates to:
  /// **'本次已拒绝'**
  String get trustStatusSessionDenied;

  /// No description provided for @trustStatusUndecided.
  ///
  /// In zh, this message translates to:
  /// **'未决定'**
  String get trustStatusUndecided;

  /// No description provided for @trustRevoke.
  ///
  /// In zh, this message translates to:
  /// **'撤销'**
  String get trustRevoke;

  /// No description provided for @compactContext.
  ///
  /// In zh, this message translates to:
  /// **'手动压缩上下文'**
  String get compactContext;

  /// No description provided for @compactingContextNotice.
  ///
  /// In zh, this message translates to:
  /// **'正在压缩上下文…'**
  String get compactingContextNotice;

  /// No description provided for @compactDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'压缩会话上下文'**
  String get compactDialogTitle;

  /// No description provided for @compactInstructionsLabel.
  ///
  /// In zh, this message translates to:
  /// **'保留重点（可选）'**
  String get compactInstructionsLabel;

  /// No description provided for @compactInstructionsHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：保留架构约定、接口路径和未完成任务'**
  String get compactInstructionsHint;

  /// No description provided for @compactStart.
  ///
  /// In zh, this message translates to:
  /// **'开始压缩'**
  String get compactStart;

  /// No description provided for @contextOverflowRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试上一轮'**
  String get contextOverflowRetry;

  /// No description provided for @contextFilesNotice.
  ///
  /// In zh, this message translates to:
  /// **'已按规范加载上下文与系统提示词文件；加载文件不代表授予执行权限。'**
  String get contextFilesNotice;

  /// No description provided for @contextScopeUser.
  ///
  /// In zh, this message translates to:
  /// **'用户级'**
  String get contextScopeUser;

  /// No description provided for @contextScopeWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'工作区'**
  String get contextScopeWorkspace;

  /// No description provided for @contextKindContext.
  ///
  /// In zh, this message translates to:
  /// **'上下文'**
  String get contextKindContext;

  /// No description provided for @contextKindSystemReplace.
  ///
  /// In zh, this message translates to:
  /// **'替换系统提示词'**
  String get contextKindSystemReplace;

  /// No description provided for @contextKindSystemAppend.
  ///
  /// In zh, this message translates to:
  /// **'追加系统提示词'**
  String get contextKindSystemAppend;

  /// No description provided for @contextOverflowNotice.
  ///
  /// In zh, this message translates to:
  /// **'上下文长度超出限制，可压缩早期对话或新建对话继续。'**
  String get contextOverflowNotice;

  /// No description provided for @sessionStatsSummary.
  ///
  /// In zh, this message translates to:
  /// **'消息：{userMessages} 轮提问 / {assistantMessages} 条回复\n累计 Token：{totalTokens}（输入 {inputTokens}，输出 {outputTokens}）\n缓存读取：{cacheReadTokens} · 写入：{cacheWriteTokens}\n{cost}'**
  String sessionStatsSummary(
    int userMessages,
    int assistantMessages,
    int totalTokens,
    int inputTokens,
    int outputTokens,
    int cacheReadTokens,
    int cacheWriteTokens,
    String cost,
  );

  /// No description provided for @usageCostUnknown.
  ///
  /// In zh, this message translates to:
  /// **'费用：未知（未获得完整计价数据）'**
  String get usageCostUnknown;

  /// No description provided for @usageCostEstimate.
  ///
  /// In zh, this message translates to:
  /// **'费用参考：{cost} USD（非实际账单）'**
  String usageCostEstimate(String cost);

  /// No description provided for @compactedContextNotice.
  ///
  /// In zh, this message translates to:
  /// **'已压缩上下文：{text}'**
  String compactedContextNotice(String text);

  /// No description provided for @localServicePortLabel.
  ///
  /// In zh, this message translates to:
  /// **'本地服务端口'**
  String get localServicePortLabel;

  /// No description provided for @moreActions.
  ///
  /// In zh, this message translates to:
  /// **'更多操作'**
  String get moreActions;

  /// No description provided for @noProviders.
  ///
  /// In zh, this message translates to:
  /// **'暂无模型服务商'**
  String get noProviders;

  /// No description provided for @allProviders.
  ///
  /// In zh, this message translates to:
  /// **'全部服务商'**
  String get allProviders;

  /// No description provided for @searchProviders.
  ///
  /// In zh, this message translates to:
  /// **'搜索服务商'**
  String get searchProviders;

  /// No description provided for @noMatchingProviders.
  ///
  /// In zh, this message translates to:
  /// **'暂无匹配的服务商'**
  String get noMatchingProviders;

  /// No description provided for @searchModels.
  ///
  /// In zh, this message translates to:
  /// **'搜索模型名称或 ID'**
  String get searchModels;

  /// No description provided for @enabledModelsOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅已启用'**
  String get enabledModelsOnly;

  /// No description provided for @allFilterItems.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get allFilterItems;

  /// No description provided for @deleteProviderDesc.
  ///
  /// In zh, this message translates to:
  /// **'将同时移除该服务商下的自定义模型与已保存凭据。'**
  String get deleteProviderDesc;

  /// No description provided for @resourcePolicyAskShort.
  ///
  /// In zh, this message translates to:
  /// **'首次询问'**
  String get resourcePolicyAskShort;

  /// No description provided for @loadContext.
  ///
  /// In zh, this message translates to:
  /// **'加载上下文'**
  String get loadContext;

  /// No description provided for @refreshGitStatus.
  ///
  /// In zh, this message translates to:
  /// **'刷新 Git 状态'**
  String get refreshGitStatus;

  /// No description provided for @launchPrompt3.
  ///
  /// In zh, this message translates to:
  /// **'梳理当前工作区的项目结构与改动'**
  String get launchPrompt3;

  /// No description provided for @settingsPrompts.
  ///
  /// In zh, this message translates to:
  /// **'提示词与规则'**
  String get settingsPrompts;

  /// No description provided for @settingsMcp.
  ///
  /// In zh, this message translates to:
  /// **'MCP 服务'**
  String get settingsMcp;

  /// No description provided for @settingsSkills.
  ///
  /// In zh, this message translates to:
  /// **'技能'**
  String get settingsSkills;

  /// No description provided for @settingsAssistants.
  ///
  /// In zh, this message translates to:
  /// **'助手'**
  String get settingsAssistants;

  /// No description provided for @settingsResources.
  ///
  /// In zh, this message translates to:
  /// **'扩展'**
  String get settingsResources;

  /// No description provided for @mcpAddServer.
  ///
  /// In zh, this message translates to:
  /// **'添加服务'**
  String get mcpAddServer;

  /// No description provided for @mcpImportJson.
  ///
  /// In zh, this message translates to:
  /// **'导入 JSON'**
  String get mcpImportJson;

  /// No description provided for @mcpEmpty.
  ///
  /// In zh, this message translates to:
  /// **'尚未配置 MCP 服务'**
  String get mcpEmpty;

  /// No description provided for @mcpProbe.
  ///
  /// In zh, this message translates to:
  /// **'测试连接'**
  String get mcpProbe;

  /// No description provided for @mcpServerName.
  ///
  /// In zh, this message translates to:
  /// **'服务名称'**
  String get mcpServerName;

  /// No description provided for @mcpTransport.
  ///
  /// In zh, this message translates to:
  /// **'传输方式'**
  String get mcpTransport;

  /// No description provided for @mcpTransportStdio.
  ///
  /// In zh, this message translates to:
  /// **'stdio 本地进程'**
  String get mcpTransportStdio;

  /// No description provided for @mcpTransportHttp.
  ///
  /// In zh, this message translates to:
  /// **'Streamable HTTP'**
  String get mcpTransportHttp;

  /// No description provided for @mcpCommand.
  ///
  /// In zh, this message translates to:
  /// **'命令（如 npx）'**
  String get mcpCommand;

  /// No description provided for @mcpArgs.
  ///
  /// In zh, this message translates to:
  /// **'参数（空格或换行分隔）'**
  String get mcpArgs;

  /// No description provided for @mcpUrl.
  ///
  /// In zh, this message translates to:
  /// **'服务地址（https://...）'**
  String get mcpUrl;

  /// No description provided for @mcpExposure.
  ///
  /// In zh, this message translates to:
  /// **'暴露策略'**
  String get mcpExposure;

  /// No description provided for @mcpExposureCodemode.
  ///
  /// In zh, this message translates to:
  /// **'Codemode 脚本调用'**
  String get mcpExposureCodemode;

  /// No description provided for @mcpExposureDeferred.
  ///
  /// In zh, this message translates to:
  /// **'Tool Search 按需检索'**
  String get mcpExposureDeferred;

  /// No description provided for @mcpExposureDirect.
  ///
  /// In zh, this message translates to:
  /// **'直接声明给模型'**
  String get mcpExposureDirect;

  /// No description provided for @mcpExposureHidden.
  ///
  /// In zh, this message translates to:
  /// **'隐藏'**
  String get mcpExposureHidden;

  /// No description provided for @mcpCodemodeTitle.
  ///
  /// In zh, this message translates to:
  /// **'Codemode 与工具检索'**
  String get mcpCodemodeTitle;

  /// No description provided for @mcpAutoEnableCodemode.
  ///
  /// In zh, this message translates to:
  /// **'连接 Codemode 服务时自动启用脚本沙箱'**
  String get mcpAutoEnableCodemode;

  /// No description provided for @mcpCodemodeMode.
  ///
  /// In zh, this message translates to:
  /// **'工具声明模式'**
  String get mcpCodemodeMode;

  /// No description provided for @mcpCodemodeModeOn.
  ///
  /// In zh, this message translates to:
  /// **'常规工具直接声明（on）'**
  String get mcpCodemodeModeOn;

  /// No description provided for @mcpCodemodeModeOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅通过脚本调用（only）'**
  String get mcpCodemodeModeOnly;

  /// No description provided for @mcpImportHint.
  ///
  /// In zh, this message translates to:
  /// **'粘贴包含 mcpServers 的 JSON 配置'**
  String get mcpImportHint;

  /// No description provided for @skillNew.
  ///
  /// In zh, this message translates to:
  /// **'新建技能'**
  String get skillNew;

  /// No description provided for @skillEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑技能'**
  String get skillEdit;

  /// No description provided for @skillNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'技能标识（小写字母与连字符）'**
  String get skillNameLabel;

  /// No description provided for @skillContentLabel.
  ///
  /// In zh, this message translates to:
  /// **'SKILL.md 正文'**
  String get skillContentLabel;

  /// No description provided for @skillEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无可用技能'**
  String get skillEmpty;

  /// No description provided for @skillDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除技能「{name}」？'**
  String skillDeleteTitle(String name);

  /// No description provided for @skillDeleteDesc.
  ///
  /// In zh, this message translates to:
  /// **'仅移除受管理的 SKILL.md；技能目录中的脚本、引用等其他文件会保留。'**
  String get skillDeleteDesc;

  /// No description provided for @commandPrompt.
  ///
  /// In zh, this message translates to:
  /// **'模板'**
  String get commandPrompt;

  /// No description provided for @promptsTabRules.
  ///
  /// In zh, this message translates to:
  /// **'常驻规则'**
  String get promptsTabRules;

  /// No description provided for @promptsTabTemplates.
  ///
  /// In zh, this message translates to:
  /// **'提示词模板'**
  String get promptsTabTemplates;

  /// No description provided for @promptsAppendSystemLabel.
  ///
  /// In zh, this message translates to:
  /// **'全局附加提示词（APPEND_SYSTEM.md）'**
  String get promptsAppendSystemLabel;

  /// No description provided for @promptsAppendSystemHint.
  ///
  /// In zh, this message translates to:
  /// **'追加到每轮对话的系统提示词末尾'**
  String get promptsAppendSystemHint;

  /// No description provided for @promptsPersonalRulesLabel.
  ///
  /// In zh, this message translates to:
  /// **'个人规则与偏好（AGENTS.md）'**
  String get promptsPersonalRulesLabel;

  /// No description provided for @promptsPersonalRulesHint.
  ///
  /// In zh, this message translates to:
  /// **'跨工作区生效的个人约定与输出偏好'**
  String get promptsPersonalRulesHint;

  /// No description provided for @promptsSystemOverrideLabel.
  ///
  /// In zh, this message translates to:
  /// **'覆盖基础系统提示词（SYSTEM.md，高级）'**
  String get promptsSystemOverrideLabel;

  /// No description provided for @promptsSystemOverrideHint.
  ///
  /// In zh, this message translates to:
  /// **'留空以沿用默认系统提示词'**
  String get promptsSystemOverrideHint;

  /// No description provided for @promptsSaveRules.
  ///
  /// In zh, this message translates to:
  /// **'保存规则'**
  String get promptsSaveRules;

  /// No description provided for @promptsSavedNotice.
  ///
  /// In zh, this message translates to:
  /// **'提示词规则已保存'**
  String get promptsSavedNotice;

  /// No description provided for @promptsPreviewTitle.
  ///
  /// In zh, this message translates to:
  /// **'生效层合成预览'**
  String get promptsPreviewTitle;

  /// No description provided for @promptsPreviewEmpty.
  ///
  /// In zh, this message translates to:
  /// **'当前组合下没有额外的自定义提示词层。'**
  String get promptsPreviewEmpty;

  /// No description provided for @promptsTemplateNew.
  ///
  /// In zh, this message translates to:
  /// **'新建模板'**
  String get promptsTemplateNew;

  /// No description provided for @promptsTemplateEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑模板'**
  String get promptsTemplateEdit;

  /// No description provided for @promptsTemplateName.
  ///
  /// In zh, this message translates to:
  /// **'命令名'**
  String get promptsTemplateName;

  /// No description provided for @promptsTemplateDescription.
  ///
  /// In zh, this message translates to:
  /// **'说明'**
  String get promptsTemplateDescription;

  /// No description provided for @promptsTemplateArgHint.
  ///
  /// In zh, this message translates to:
  /// **'参数提示（可选，如 [范围]）'**
  String get promptsTemplateArgHint;

  /// No description provided for @promptsTemplateContent.
  ///
  /// In zh, this message translates to:
  /// **'模板正文（支持 \$1、\$@ 占位符）'**
  String get promptsTemplateContent;

  /// No description provided for @promptsTemplateEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无提示词模板'**
  String get promptsTemplateEmpty;

  /// No description provided for @promptsScopeUser.
  ///
  /// In zh, this message translates to:
  /// **'个人'**
  String get promptsScopeUser;

  /// No description provided for @promptsScopeWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'工作区'**
  String get promptsScopeWorkspace;

  /// No description provided for @assistantAvatar.
  ///
  /// In zh, this message translates to:
  /// **'头像'**
  String get assistantAvatar;

  /// No description provided for @assistantNew.
  ///
  /// In zh, this message translates to:
  /// **'新建助手'**
  String get assistantNew;

  /// No description provided for @assistantEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑助手'**
  String get assistantEdit;

  /// No description provided for @assistantDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get assistantDuplicate;

  /// No description provided for @assistantName.
  ///
  /// In zh, this message translates to:
  /// **'名称'**
  String get assistantName;

  /// No description provided for @assistantNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'助手名称不能为空'**
  String get assistantNameRequired;

  /// No description provided for @assistantDescription.
  ///
  /// In zh, this message translates to:
  /// **'简介'**
  String get assistantDescription;

  /// No description provided for @assistantPrompt.
  ///
  /// In zh, this message translates to:
  /// **'提示词'**
  String get assistantPrompt;

  /// No description provided for @assistantPromptHint.
  ///
  /// In zh, this message translates to:
  /// **'追加到系统提示词，描述助手的角色与偏好'**
  String get assistantPromptHint;

  /// No description provided for @assistantDefaultModel.
  ///
  /// In zh, this message translates to:
  /// **'默认模型'**
  String get assistantDefaultModel;

  /// No description provided for @assistantFollowAppDefault.
  ///
  /// In zh, this message translates to:
  /// **'跟随应用默认'**
  String get assistantFollowAppDefault;

  /// No description provided for @followAssistantDefault.
  ///
  /// In zh, this message translates to:
  /// **'跟随助手默认'**
  String get followAssistantDefault;

  /// No description provided for @assistantSkills.
  ///
  /// In zh, this message translates to:
  /// **'技能'**
  String get assistantSkills;

  /// No description provided for @assistantAllSkills.
  ///
  /// In zh, this message translates to:
  /// **'使用全部可用技能'**
  String get assistantAllSkills;

  /// No description provided for @assistantSkillsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无可选技能'**
  String get assistantSkillsEmpty;

  /// No description provided for @assistantSkillUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'不可用的技能'**
  String get assistantSkillUnavailable;

  /// No description provided for @assistantBuiltinBadge.
  ///
  /// In zh, this message translates to:
  /// **'内置'**
  String get assistantBuiltinBadge;

  /// No description provided for @assistantDefaultLabel.
  ///
  /// In zh, this message translates to:
  /// **'默认助手'**
  String get assistantDefaultLabel;

  /// No description provided for @assistantDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除助手'**
  String get assistantDeleteTitle;

  /// No description provided for @assistantDeleteDesc.
  ///
  /// In zh, this message translates to:
  /// **'绑定该助手的会话将改用默认助手，历史与草稿不受影响。'**
  String get assistantDeleteDesc;

  /// No description provided for @assistantEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无助手'**
  String get assistantEmpty;

  /// No description provided for @resourceSkills.
  ///
  /// In zh, this message translates to:
  /// **'技能'**
  String get resourceSkills;

  /// No description provided for @resourceExtensions.
  ///
  /// In zh, this message translates to:
  /// **'扩展'**
  String get resourceExtensions;

  /// No description provided for @resourcePackages.
  ///
  /// In zh, this message translates to:
  /// **'扩展包'**
  String get resourcePackages;

  /// No description provided for @resourceInstall.
  ///
  /// In zh, this message translates to:
  /// **'导入资源'**
  String get resourceInstall;

  /// No description provided for @resourceInstallTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入资源'**
  String get resourceInstallTitle;

  /// No description provided for @resourceImportSkill.
  ///
  /// In zh, this message translates to:
  /// **'技能文件'**
  String get resourceImportSkill;

  /// No description provided for @resourceImportExtension.
  ///
  /// In zh, this message translates to:
  /// **'扩展文件'**
  String get resourceImportExtension;

  /// No description provided for @resourceBrowseFile.
  ///
  /// In zh, this message translates to:
  /// **'选择文件'**
  String get resourceBrowseFile;

  /// No description provided for @resourceSkillFileHint.
  ///
  /// In zh, this message translates to:
  /// **'选择技能 Markdown 文件的绝对路径。'**
  String get resourceSkillFileHint;

  /// No description provided for @resourceExtensionFileHint.
  ///
  /// In zh, this message translates to:
  /// **'选择扩展 .ts 或 .js 文件的绝对路径。'**
  String get resourceExtensionFileHint;

  /// No description provided for @resourceFileRisk.
  ///
  /// In zh, this message translates to:
  /// **'保留源文件，仅保存引用。扩展可能以运行时进程权限执行代码；请确认来源可信。'**
  String get resourceFileRisk;

  /// No description provided for @resourceSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索资源'**
  String get resourceSearch;

  /// No description provided for @resourceAllScopes.
  ///
  /// In zh, this message translates to:
  /// **'全部范围'**
  String get resourceAllScopes;

  /// No description provided for @resourceBuiltinScope.
  ///
  /// In zh, this message translates to:
  /// **'应用内置'**
  String get resourceBuiltinScope;

  /// No description provided for @resourceAvailable.
  ///
  /// In zh, this message translates to:
  /// **'已发现可用'**
  String get resourceAvailable;

  /// No description provided for @resourceLoaded.
  ///
  /// In zh, this message translates to:
  /// **'目录检查已加载'**
  String get resourceLoaded;

  /// No description provided for @resourceNotLoaded.
  ///
  /// In zh, this message translates to:
  /// **'未通过加载检查'**
  String get resourceNotLoaded;

  /// No description provided for @resourceStatusUnknown.
  ///
  /// In zh, this message translates to:
  /// **'加载状态未知'**
  String get resourceStatusUnknown;

  /// No description provided for @resourceDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已停用'**
  String get resourceDisabled;

  /// No description provided for @resourceRemoveFile.
  ///
  /// In zh, this message translates to:
  /// **'移除引用'**
  String get resourceRemoveFile;

  /// No description provided for @resourceRemoveFileTitle.
  ///
  /// In zh, this message translates to:
  /// **'移除资源引用？'**
  String get resourceRemoveFileTitle;

  /// No description provided for @resourceRemoveFileDesc.
  ///
  /// In zh, this message translates to:
  /// **'仅移除本地资源配置及对应助手引用，不删除源文件。'**
  String get resourceRemoveFileDesc;

  /// No description provided for @resourceInstallHint.
  ///
  /// In zh, this message translates to:
  /// **'填写扩展包所在目录的绝对路径。'**
  String get resourceInstallHint;

  /// No description provided for @resourceSource.
  ///
  /// In zh, this message translates to:
  /// **'来源'**
  String get resourceSource;

  /// No description provided for @resourceSourceType.
  ///
  /// In zh, this message translates to:
  /// **'来源类型'**
  String get resourceSourceType;

  /// No description provided for @resourceSourceLocal.
  ///
  /// In zh, this message translates to:
  /// **'本地目录'**
  String get resourceSourceLocal;

  /// No description provided for @resourceBrowse.
  ///
  /// In zh, this message translates to:
  /// **'选择目录'**
  String get resourceBrowse;

  /// No description provided for @resourceTrustedWorkspaceRequired.
  ///
  /// In zh, this message translates to:
  /// **'工作区级安装需要先信任当前工作区。'**
  String get resourceTrustedWorkspaceRequired;

  /// No description provided for @resourceInstallRisk.
  ///
  /// In zh, this message translates to:
  /// **'扩展包可能在安装或加载时执行代码，拥有运行时进程的权限。请确认来源可信。'**
  String get resourceInstallRisk;

  /// No description provided for @resourceInstalling.
  ///
  /// In zh, this message translates to:
  /// **'正在安装…'**
  String get resourceInstalling;

  /// No description provided for @resourceScope.
  ///
  /// In zh, this message translates to:
  /// **'作用范围'**
  String get resourceScope;

  /// No description provided for @resourceScopeUser.
  ///
  /// In zh, this message translates to:
  /// **'用户级'**
  String get resourceScopeUser;

  /// No description provided for @resourceScopeWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'工作区级'**
  String get resourceScopeWorkspace;

  /// No description provided for @resourceReload.
  ///
  /// In zh, this message translates to:
  /// **'重载资源'**
  String get resourceReload;

  /// No description provided for @resourceReloadDone.
  ///
  /// In zh, this message translates to:
  /// **'资源已重载'**
  String get resourceReloadDone;

  /// No description provided for @resourceReloadBusy.
  ///
  /// In zh, this message translates to:
  /// **'有 {count} 个任务正在运行，请结束后再重载'**
  String resourceReloadBusy(int count);

  /// No description provided for @resourceRemove.
  ///
  /// In zh, this message translates to:
  /// **'卸载'**
  String get resourceRemove;

  /// No description provided for @resourceRemoveTitle.
  ///
  /// In zh, this message translates to:
  /// **'卸载扩展包'**
  String get resourceRemoveTitle;

  /// No description provided for @resourceRemoveDesc.
  ///
  /// In zh, this message translates to:
  /// **'卸载后将清理相关助手的技能引用，不删除本地来源目录与会话历史。'**
  String get resourceRemoveDesc;

  /// No description provided for @resourceReferencingAssistants.
  ///
  /// In zh, this message translates to:
  /// **'关联助手'**
  String get resourceReferencingAssistants;

  /// No description provided for @resourcePendingReload.
  ///
  /// In zh, this message translates to:
  /// **'配置已保存，重载后应用到已打开的会话。'**
  String get resourcePendingReload;

  /// No description provided for @resourcePackageMissing.
  ///
  /// In zh, this message translates to:
  /// **'安装目录不存在'**
  String get resourcePackageMissing;

  /// No description provided for @resourceEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无资源'**
  String get resourceEmpty;

  /// No description provided for @resourceLoadError.
  ///
  /// In zh, this message translates to:
  /// **'加载失败'**
  String get resourceLoadError;

  /// No description provided for @resourceConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get resourceConfirm;

  /// No description provided for @workspacePathRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入工作区目录路径'**
  String get workspacePathRequired;

  /// No description provided for @workspacePathHint.
  ///
  /// In zh, this message translates to:
  /// **'输入路径或选择目录'**
  String get workspacePathHint;

  /// No description provided for @workspaceDirectoryPickFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开目录选择器，请手动输入目录路径。'**
  String get workspaceDirectoryPickFailed;

  /// No description provided for @providerRequiredFields.
  ///
  /// In zh, this message translates to:
  /// **'请填写服务商标识与服务地址'**
  String get providerRequiredFields;

  /// No description provided for @deleteProviderConfirm.
  ///
  /// In zh, this message translates to:
  /// **'删除服务商「{name}」？'**
  String deleteProviderConfirm(String name);

  /// No description provided for @modelParamsRequired.
  ///
  /// In zh, this message translates to:
  /// **'请填写有效的模型参数'**
  String get modelParamsRequired;

  /// No description provided for @editCustomModel.
  ///
  /// In zh, this message translates to:
  /// **'编辑自定义模型'**
  String get editCustomModel;

  /// No description provided for @deleteCustomModelTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除模型「{name}」？'**
  String deleteCustomModelTitle(String name);

  /// No description provided for @deleteCustomModelDesc.
  ///
  /// In zh, this message translates to:
  /// **'保留原会话和助手的模型选择及历史，后续使用时需选择可用模型。'**
  String get deleteCustomModelDesc;

  /// No description provided for @modelProviderLabel.
  ///
  /// In zh, this message translates to:
  /// **'所属服务商'**
  String get modelProviderLabel;

  /// No description provided for @providerConfigured.
  ///
  /// In zh, this message translates to:
  /// **'已配置'**
  String get providerConfigured;

  /// No description provided for @providerNotConfigured.
  ///
  /// In zh, this message translates to:
  /// **'未配置'**
  String get providerNotConfigured;

  /// No description provided for @providerSummaryMeta.
  ///
  /// In zh, this message translates to:
  /// **'ID: {id} · {count} 个模型'**
  String providerSummaryMeta(String id, int count);

  /// No description provided for @providerLastCheck.
  ///
  /// In zh, this message translates to:
  /// **'上次检查：{message} ({latencyMs}ms)'**
  String providerLastCheck(String message, int latencyMs);

  /// No description provided for @noMatchingModels.
  ///
  /// In zh, this message translates to:
  /// **'暂无匹配的模型'**
  String get noMatchingModels;

  /// No description provided for @modelSummaryMeta.
  ///
  /// In zh, this message translates to:
  /// **'{providerId} · {modelId} · 上下文 {contextWindow}'**
  String modelSummaryMeta(String providerId, String modelId, int contextWindow);

  /// No description provided for @noWorkspaces.
  ///
  /// In zh, this message translates to:
  /// **'暂无工作区'**
  String get noWorkspaces;

  /// No description provided for @messageStoppedNotice.
  ///
  /// In zh, this message translates to:
  /// **'已停止生成'**
  String get messageStoppedNotice;

  /// No description provided for @diagnosticDetails.
  ///
  /// In zh, this message translates to:
  /// **'诊断信息'**
  String get diagnosticDetails;

  /// No description provided for @hideDiagnosticDetails.
  ///
  /// In zh, this message translates to:
  /// **'收起诊断信息'**
  String get hideDiagnosticDetails;

  /// No description provided for @toolStatusCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消'**
  String get toolStatusCancelled;

  /// No description provided for @approvalCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'工具审批 · {toolName}'**
  String approvalCardTitle(String toolName);

  /// No description provided for @approvalWorkingDirectory.
  ///
  /// In zh, this message translates to:
  /// **'工作目录'**
  String get approvalWorkingDirectory;

  /// No description provided for @approvalCopyCommand.
  ///
  /// In zh, this message translates to:
  /// **'复制命令'**
  String get approvalCopyCommand;

  /// No description provided for @approvalCopyParams.
  ///
  /// In zh, this message translates to:
  /// **'复制参数'**
  String get approvalCopyParams;

  /// No description provided for @approvalShowFullParams.
  ///
  /// In zh, this message translates to:
  /// **'查看完整参数'**
  String get approvalShowFullParams;

  /// No description provided for @approvalHideFullParams.
  ///
  /// In zh, this message translates to:
  /// **'收起完整参数'**
  String get approvalHideFullParams;

  /// No description provided for @approvalPolicyNoteAlways.
  ///
  /// In zh, this message translates to:
  /// **'当前策略：每次询问。'**
  String get approvalPolicyNoteAlways;

  /// No description provided for @approvalPolicyNoteHighRisk.
  ///
  /// In zh, this message translates to:
  /// **'当前策略：自动审批（该操作触发确认）。'**
  String get approvalPolicyNoteHighRisk;

  /// No description provided for @approvalPolicyNoteLeadAuto.
  ///
  /// In zh, this message translates to:
  /// **'当前策略：主代理自动审批（该操作超出自动放行范围）。'**
  String get approvalPolicyNoteLeadAuto;

  /// No description provided for @approvalRedlineBadge.
  ///
  /// In zh, this message translates to:
  /// **'高危红线'**
  String get approvalRedlineBadge;

  /// No description provided for @approvalAllowAndWhitelist.
  ///
  /// In zh, this message translates to:
  /// **'允许并加入白名单'**
  String get approvalAllowAndWhitelist;

  /// No description provided for @toolAutoApprovedBadge.
  ///
  /// In zh, this message translates to:
  /// **'自动放行'**
  String get toolAutoApprovedBadge;

  /// No description provided for @autoApprovalRulesTitle.
  ///
  /// In zh, this message translates to:
  /// **'自动审批白名单'**
  String get autoApprovalRulesTitle;

  /// No description provided for @autoApprovalRuleInputHint.
  ///
  /// In zh, this message translates to:
  /// **'输入命令前缀，如 pnpm test'**
  String get autoApprovalRuleInputHint;

  /// No description provided for @autoApprovalRuleAdd.
  ///
  /// In zh, this message translates to:
  /// **'添加规则'**
  String get autoApprovalRuleAdd;

  /// No description provided for @autoApprovalRedlinesTitle.
  ///
  /// In zh, this message translates to:
  /// **'强制拦截红线（始终人工确认）'**
  String get autoApprovalRedlinesTitle;

  /// No description provided for @approvalPermissionBoundary.
  ///
  /// In zh, this message translates to:
  /// **'工具以当前应用进程权限运行，审批不等同于操作系统沙箱。'**
  String get approvalPermissionBoundary;

  /// No description provided for @approvalHighRiskBadge.
  ///
  /// In zh, this message translates to:
  /// **'高风险'**
  String get approvalHighRiskBadge;

  /// No description provided for @approvalSubmitting.
  ///
  /// In zh, this message translates to:
  /// **'提交中…'**
  String get approvalSubmitting;

  /// No description provided for @approvalPathLabel.
  ///
  /// In zh, this message translates to:
  /// **'目标路径'**
  String get approvalPathLabel;

  /// No description provided for @approvalContentPreview.
  ///
  /// In zh, this message translates to:
  /// **'写入内容'**
  String get approvalContentPreview;

  /// No description provided for @workspaceMissingShort.
  ///
  /// In zh, this message translates to:
  /// **'目录不可用'**
  String get workspaceMissingShort;

  /// No description provided for @topBarChangesCount.
  ///
  /// In zh, this message translates to:
  /// **'变更 {count}'**
  String topBarChangesCount(int count);

  /// No description provided for @topBarChangesTooltip.
  ///
  /// In zh, this message translates to:
  /// **'查看变更对比（本轮 {turn}，其他 {other}）'**
  String topBarChangesTooltip(int turn, int other);

  /// No description provided for @gitAreaStaged.
  ///
  /// In zh, this message translates to:
  /// **'暂存区'**
  String get gitAreaStaged;

  /// No description provided for @gitAreaWorktree.
  ///
  /// In zh, this message translates to:
  /// **'工作区'**
  String get gitAreaWorktree;

  /// No description provided for @gitAreaUntracked.
  ///
  /// In zh, this message translates to:
  /// **'未跟踪'**
  String get gitAreaUntracked;

  /// No description provided for @gitStatusAdded.
  ///
  /// In zh, this message translates to:
  /// **'已新增'**
  String get gitStatusAdded;

  /// No description provided for @gitStatusModified.
  ///
  /// In zh, this message translates to:
  /// **'已修改'**
  String get gitStatusModified;

  /// No description provided for @gitStatusDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已删除'**
  String get gitStatusDeleted;

  /// No description provided for @gitStatusRenamed.
  ///
  /// In zh, this message translates to:
  /// **'已重命名'**
  String get gitStatusRenamed;

  /// No description provided for @gitStatusCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制'**
  String get gitStatusCopied;

  /// No description provided for @gitDiffEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无文本差异'**
  String get gitDiffEmpty;

  /// No description provided for @gitDiffTruncated.
  ///
  /// In zh, this message translates to:
  /// **'差异内容较大，仅展示前 128 KiB。'**
  String get gitDiffTruncated;

  /// No description provided for @gitCopyDiff.
  ///
  /// In zh, this message translates to:
  /// **'复制差异'**
  String get gitCopyDiff;

  /// No description provided for @retryAttemptNotice.
  ///
  /// In zh, this message translates to:
  /// **'请求失败，正在第 {attempt}/{maxAttempts} 次重试…'**
  String retryAttemptNotice(int attempt, int maxAttempts);

  /// No description provided for @activityRequesting.
  ///
  /// In zh, this message translates to:
  /// **'正在请求模型…'**
  String get activityRequesting;

  /// No description provided for @activityThinking.
  ///
  /// In zh, this message translates to:
  /// **'正在思考…'**
  String get activityThinking;

  /// No description provided for @activityResponding.
  ///
  /// In zh, this message translates to:
  /// **'正在生成回复…'**
  String get activityResponding;

  /// No description provided for @activityPreparingTool.
  ///
  /// In zh, this message translates to:
  /// **'正在准备调用 {toolName}…'**
  String activityPreparingTool(String toolName);

  /// No description provided for @activityRunningTool.
  ///
  /// In zh, this message translates to:
  /// **'正在执行 {toolName}…'**
  String activityRunningTool(String toolName);

  /// No description provided for @activityRunningTools.
  ///
  /// In zh, this message translates to:
  /// **'正在执行 {count} 项工具…'**
  String activityRunningTools(int count);

  /// No description provided for @activityWaitingApproval.
  ///
  /// In zh, this message translates to:
  /// **'等待审批 {toolName}'**
  String activityWaitingApproval(String toolName);

  /// No description provided for @activityStopping.
  ///
  /// In zh, this message translates to:
  /// **'正在停止…'**
  String get activityStopping;

  /// No description provided for @copyFailed.
  ///
  /// In zh, this message translates to:
  /// **'复制失败'**
  String get copyFailed;

  /// No description provided for @quoted.
  ///
  /// In zh, this message translates to:
  /// **'已引用'**
  String get quoted;

  /// No description provided for @manageAssistants.
  ///
  /// In zh, this message translates to:
  /// **'管理助手'**
  String get manageAssistants;

  /// No description provided for @loadingConversation.
  ///
  /// In zh, this message translates to:
  /// **'正在加载对话…'**
  String get loadingConversation;

  /// No description provided for @messageMetaDuration.
  ///
  /// In zh, this message translates to:
  /// **'耗时 {duration}'**
  String messageMetaDuration(String duration);

  /// No description provided for @messageMetaThinking.
  ///
  /// In zh, this message translates to:
  /// **'思考：{level}'**
  String messageMetaThinking(String level);

  /// No description provided for @messageMetaUsage.
  ///
  /// In zh, this message translates to:
  /// **'Token：{total}（输入 {input}，输出 {output}）'**
  String messageMetaUsage(int total, int input, int output);

  /// No description provided for @messageMetaCache.
  ///
  /// In zh, this message translates to:
  /// **'缓存读取 {read} · 写入 {write}'**
  String messageMetaCache(int read, int write);

  /// No description provided for @messageMetaReasoning.
  ///
  /// In zh, this message translates to:
  /// **'含推理 {reasoning}'**
  String messageMetaReasoning(int reasoning);

  /// No description provided for @settingsDisconnectedNotice.
  ///
  /// In zh, this message translates to:
  /// **'本地运行时未连接，依赖运行时的设置修改已暂停。'**
  String get settingsDisconnectedNotice;

  /// No description provided for @assistantCanBePrimaryDesc.
  ///
  /// In zh, this message translates to:
  /// **'可在新建对话和助手菜单中选择'**
  String get assistantCanBePrimaryDesc;

  /// No description provided for @assistantCanBeDelegatedDesc.
  ///
  /// In zh, this message translates to:
  /// **'允许其他助手委派任务'**
  String get assistantCanBeDelegatedDesc;

  /// No description provided for @assistantDefaultToolsAll.
  ///
  /// In zh, this message translates to:
  /// **'工作区全部可用工具'**
  String get assistantDefaultToolsAll;

  /// No description provided for @assistantSelectedSkillsCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 项指定技能'**
  String assistantSelectedSkillsCount(int count);

  /// No description provided for @assistantToolBoundaryLabel.
  ///
  /// In zh, this message translates to:
  /// **'工具边界'**
  String get assistantToolBoundaryLabel;

  /// No description provided for @assistantSkillsAndConcurrencyLabel.
  ///
  /// In zh, this message translates to:
  /// **'技能与并发'**
  String get assistantSkillsAndConcurrencyLabel;

  /// No description provided for @assistantMaxConcurrencyLabel.
  ///
  /// In zh, this message translates to:
  /// **'最大并发 {count}'**
  String assistantMaxConcurrencyLabel(int count);

  /// No description provided for @assistantRolePromptLabel.
  ///
  /// In zh, this message translates to:
  /// **'角色系统指令'**
  String get assistantRolePromptLabel;

  /// No description provided for @assistantRolePromptEmpty.
  ///
  /// In zh, this message translates to:
  /// **'未设置额外系统指令，沿用全局提示词'**
  String get assistantRolePromptEmpty;

  /// No description provided for @assistantEditConfig.
  ///
  /// In zh, this message translates to:
  /// **'编辑配置'**
  String get assistantEditConfig;

  /// No description provided for @mcpConnectionTestLabel.
  ///
  /// In zh, this message translates to:
  /// **'连接测试'**
  String get mcpConnectionTestLabel;

  /// No description provided for @mcpProbeNotTested.
  ///
  /// In zh, this message translates to:
  /// **'尚未测试'**
  String get mcpProbeNotTested;

  /// No description provided for @mcpProbeDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已停用'**
  String get mcpProbeDisabled;

  /// No description provided for @mcpProbeSuccess.
  ///
  /// In zh, this message translates to:
  /// **'上次测试成功 · {ms}ms'**
  String mcpProbeSuccess(int ms);

  /// No description provided for @mcpProbeFailed.
  ///
  /// In zh, this message translates to:
  /// **'测试失败：{error}'**
  String mcpProbeFailed(String error);

  /// No description provided for @mcpTransportLabel.
  ///
  /// In zh, this message translates to:
  /// **'传输方式'**
  String get mcpTransportLabel;

  /// No description provided for @mcpExposureLabel.
  ///
  /// In zh, this message translates to:
  /// **'服务级暴露策略'**
  String get mcpExposureLabel;

  /// No description provided for @mcpExposureHint.
  ///
  /// In zh, this message translates to:
  /// **'默认按需调用，减少首轮上下文占用。'**
  String get mcpExposureHint;

  /// No description provided for @providersTitle.
  ///
  /// In zh, this message translates to:
  /// **'模型服务商'**
  String get providersTitle;

  /// No description provided for @providerGroupVendor.
  ///
  /// In zh, this message translates to:
  /// **'模型厂商'**
  String get providerGroupVendor;

  /// No description provided for @providerGroupGateway.
  ///
  /// In zh, this message translates to:
  /// **'聚合与网关'**
  String get providerGroupGateway;

  /// No description provided for @providerGroupPlan.
  ///
  /// In zh, this message translates to:
  /// **'订阅与计划'**
  String get providerGroupPlan;

  /// No description provided for @providerGroupCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get providerGroupCustom;

  /// No description provided for @providerEmptyHint.
  ///
  /// In zh, this message translates to:
  /// **'尚未配置模型服务商。请选择服务商或添加兼容端点。'**
  String get providerEmptyHint;

  /// No description provided for @providerStatusConnected.
  ///
  /// In zh, this message translates to:
  /// **'连接正常'**
  String get providerStatusConnected;

  /// No description provided for @providerStatusDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已停用'**
  String get providerStatusDisabled;

  /// No description provided for @providerStatusCheckFailed.
  ///
  /// In zh, this message translates to:
  /// **'连接失败'**
  String get providerStatusCheckFailed;

  /// No description provided for @providerTestSuccess.
  ///
  /// In zh, this message translates to:
  /// **'连接正常 · {ms}ms'**
  String providerTestSuccess(int ms);

  /// No description provided for @providerBuiltinModelsStat.
  ///
  /// In zh, this message translates to:
  /// **'内置 {count} 个模型'**
  String providerBuiltinModelsStat(int count);

  /// No description provided for @providerModelsStat.
  ///
  /// In zh, this message translates to:
  /// **'{available} 个可用 · 共 {discovered} 个'**
  String providerModelsStat(int available, int discovered);

  /// No description provided for @providerOverviewModels.
  ///
  /// In zh, this message translates to:
  /// **'模型'**
  String get providerOverviewModels;

  /// No description provided for @providerOverviewCheck.
  ///
  /// In zh, this message translates to:
  /// **'最近检测'**
  String get providerOverviewCheck;

  /// No description provided for @providerOverviewAuth.
  ///
  /// In zh, this message translates to:
  /// **'认证'**
  String get providerOverviewAuth;

  /// No description provided for @providerNotChecked.
  ///
  /// In zh, this message translates to:
  /// **'尚未检测'**
  String get providerNotChecked;

  /// No description provided for @providerModelsCountLabel.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个模型'**
  String providerModelsCountLabel(int count);

  /// No description provided for @providerSupportsThinking.
  ///
  /// In zh, this message translates to:
  /// **'思考'**
  String get providerSupportsThinking;

  /// No description provided for @providerSupportsImages.
  ///
  /// In zh, this message translates to:
  /// **'图片输入'**
  String get providerSupportsImages;

  /// No description provided for @capabilitySourceDirectory.
  ///
  /// In zh, this message translates to:
  /// **'目录解析'**
  String get capabilitySourceDirectory;

  /// No description provided for @providerBrowseCatalog.
  ///
  /// In zh, this message translates to:
  /// **'返回列表'**
  String get providerBrowseCatalog;

  /// No description provided for @backToProvider.
  ///
  /// In zh, this message translates to:
  /// **'返回服务商'**
  String get backToProvider;

  /// No description provided for @backToModels.
  ///
  /// In zh, this message translates to:
  /// **'返回模型列表'**
  String get backToModels;

  /// No description provided for @providerPageDescription.
  ///
  /// In zh, this message translates to:
  /// **'管理连接、凭据和模型目录。'**
  String get providerPageDescription;

  /// No description provided for @providerOthers.
  ///
  /// In zh, this message translates to:
  /// **'其他服务商'**
  String get providerOthers;

  /// No description provided for @providerDirectoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'模型目录'**
  String get providerDirectoryTitle;

  /// No description provided for @providerViewModels.
  ///
  /// In zh, this message translates to:
  /// **'查看模型'**
  String get providerViewModels;

  /// No description provided for @providerUpdateKey.
  ///
  /// In zh, this message translates to:
  /// **'更换密钥'**
  String get providerUpdateKey;

  /// No description provided for @providerSetupKey.
  ///
  /// In zh, this message translates to:
  /// **'配置密钥'**
  String get providerSetupKey;

  /// No description provided for @providerStoredKey.
  ///
  /// In zh, this message translates to:
  /// **'已配置，密钥不会回显。'**
  String get providerStoredKey;

  /// No description provided for @providerCheckTitle.
  ///
  /// In zh, this message translates to:
  /// **'连接检查'**
  String get providerCheckTitle;

  /// No description provided for @providerAdvancedTitle.
  ///
  /// In zh, this message translates to:
  /// **'高级配置'**
  String get providerAdvancedTitle;

  /// No description provided for @providerDetailMore.
  ///
  /// In zh, this message translates to:
  /// **'更多操作'**
  String get providerDetailMore;

  /// No description provided for @contextUsageNormal.
  ///
  /// In zh, this message translates to:
  /// **'正常'**
  String get contextUsageNormal;

  /// No description provided for @contextUsageHigh.
  ///
  /// In zh, this message translates to:
  /// **'用量较高'**
  String get contextUsageHigh;

  /// No description provided for @contextUsageCritical.
  ///
  /// In zh, this message translates to:
  /// **'接近上限'**
  String get contextUsageCritical;

  /// No description provided for @contextUsageExhausted.
  ///
  /// In zh, this message translates to:
  /// **'即将耗尽'**
  String get contextUsageExhausted;

  /// No description provided for @contextUsageUsed.
  ///
  /// In zh, this message translates to:
  /// **'已使用'**
  String get contextUsageUsed;

  /// No description provided for @contextUsageRemaining.
  ///
  /// In zh, this message translates to:
  /// **'剩余'**
  String get contextUsageRemaining;

  /// No description provided for @contextWindowTokens.
  ///
  /// In zh, this message translates to:
  /// **'上下文窗口'**
  String get contextWindowTokens;

  /// No description provided for @contextUsageChartTitle.
  ///
  /// In zh, this message translates to:
  /// **'Token 分布'**
  String get contextUsageChartTitle;

  /// No description provided for @contextUsageNoData.
  ///
  /// In zh, this message translates to:
  /// **'暂无用量数据'**
  String get contextUsageNoData;

  /// No description provided for @tokenInput.
  ///
  /// In zh, this message translates to:
  /// **'输入'**
  String get tokenInput;

  /// No description provided for @tokenOutput.
  ///
  /// In zh, this message translates to:
  /// **'输出'**
  String get tokenOutput;

  /// No description provided for @tokenCacheRead.
  ///
  /// In zh, this message translates to:
  /// **'缓存读取'**
  String get tokenCacheRead;

  /// No description provided for @tokenCacheWrite.
  ///
  /// In zh, this message translates to:
  /// **'缓存写入'**
  String get tokenCacheWrite;

  /// No description provided for @tokenTotal.
  ///
  /// In zh, this message translates to:
  /// **'累计 Token'**
  String get tokenTotal;

  /// No description provided for @connectionErrorTitle.
  ///
  /// In zh, this message translates to:
  /// **'连接已中断'**
  String get connectionErrorTitle;

  /// No description provided for @connectionErrorSummary.
  ///
  /// In zh, this message translates to:
  /// **'无法连接到模型服务，请检查网络后重试。'**
  String get connectionErrorSummary;

  /// No description provided for @toolActionRead.
  ///
  /// In zh, this message translates to:
  /// **'读取文件'**
  String get toolActionRead;

  /// No description provided for @toolActionEdit.
  ///
  /// In zh, this message translates to:
  /// **'修改文件'**
  String get toolActionEdit;

  /// No description provided for @toolActionWrite.
  ///
  /// In zh, this message translates to:
  /// **'写入文件'**
  String get toolActionWrite;

  /// No description provided for @toolActionSearchContent.
  ///
  /// In zh, this message translates to:
  /// **'搜索内容'**
  String get toolActionSearchContent;

  /// No description provided for @toolActionSearchFiles.
  ///
  /// In zh, this message translates to:
  /// **'搜索文件'**
  String get toolActionSearchFiles;

  /// No description provided for @toolActionList.
  ///
  /// In zh, this message translates to:
  /// **'列出目录'**
  String get toolActionList;

  /// No description provided for @toolActionCommand.
  ///
  /// In zh, this message translates to:
  /// **'Shell'**
  String get toolActionCommand;

  /// No description provided for @toolActionGeneric.
  ///
  /// In zh, this message translates to:
  /// **'工具'**
  String get toolActionGeneric;

  /// No description provided for @contextUsedBlockTitle.
  ///
  /// In zh, this message translates to:
  /// **'已用上下文'**
  String get contextUsedBlockTitle;

  /// No description provided for @contextTimelineTitle.
  ///
  /// In zh, this message translates to:
  /// **'随时间新增'**
  String get contextTimelineTitle;

  /// No description provided for @contextTimelinePeak.
  ///
  /// In zh, this message translates to:
  /// **'峰值 +{tokens}'**
  String contextTimelinePeak(String tokens);

  /// No description provided for @contextGroupSession.
  ///
  /// In zh, this message translates to:
  /// **'会话'**
  String get contextGroupSession;

  /// No description provided for @contextGroupConfig.
  ///
  /// In zh, this message translates to:
  /// **'配置与规则'**
  String get contextGroupConfig;

  /// No description provided for @contextBreakdownEstimated.
  ///
  /// In zh, this message translates to:
  /// **'按内容估算'**
  String get contextBreakdownEstimated;

  /// No description provided for @contextCacheHit.
  ///
  /// In zh, this message translates to:
  /// **'缓存命中 {percent}'**
  String contextCacheHit(String percent);

  /// No description provided for @contextCategoryTerminal.
  ///
  /// In zh, this message translates to:
  /// **'终端'**
  String get contextCategoryTerminal;

  /// No description provided for @contextCategoryThinking.
  ///
  /// In zh, this message translates to:
  /// **'思考'**
  String get contextCategoryThinking;

  /// No description provided for @contextCategoryMessages.
  ///
  /// In zh, this message translates to:
  /// **'消息'**
  String get contextCategoryMessages;

  /// No description provided for @contextCategoryFiles.
  ///
  /// In zh, this message translates to:
  /// **'文件'**
  String get contextCategoryFiles;

  /// No description provided for @contextCategoryTools.
  ///
  /// In zh, this message translates to:
  /// **'工具目录'**
  String get contextCategoryTools;

  /// No description provided for @contextCategorySystem.
  ///
  /// In zh, this message translates to:
  /// **'系统'**
  String get contextCategorySystem;

  /// No description provided for @contextCategoryUnclassified.
  ///
  /// In zh, this message translates to:
  /// **'未归类'**
  String get contextCategoryUnclassified;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
