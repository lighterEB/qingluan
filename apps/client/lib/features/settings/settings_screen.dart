import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../chat/desktop_commands.dart';
import 'appearance_pane.dart';
import 'shortcuts_pane.dart';
import 'assistants_pane.dart';
import 'diagnostics_pane.dart';
import 'data_management_pane.dart';
import 'mcp_pane.dart';
import 'permissions_pane.dart';
import 'prompts_pane.dart';
import 'provider_dialogs.dart';
import 'providers_pane.dart';
import 'resources_pane.dart';
import 'skills_pane.dart';
import 'settings_models.dart';
import 'settings_nav.dart';
import 'updates_pane.dart';

/// 独立设置工作台页面（隐藏主对话侧栏，包含应用、Agent、自定义、系统四组设置）。
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.initialSection = 'appearance'});

  final String initialSection;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const _validIds = <String>{
    'appearance',
    'shortcuts',
    'providers',
    'permissions',
    'assistants',
    'resources',
    'data',
    'diagnostics',
    'updates',
  };

  String _normalizeSection(String id) => id == 'models' ? 'providers' : id;

  late String _selectedId =
      _validIds.contains(_normalizeSection(widget.initialSection))
      ? _normalizeSection(widget.initialSection)
      : 'appearance';
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  String _query = '';
  bool _unsavedProviderChanges = false;

  Future<bool> _canLeaveSection() async {
    if (!_unsavedProviderChanges) return true;
    return showDiscardProviderChangesDialog(context);
  }

  Future<void> _selectSection(String id) async {
    id = _normalizeSection(id);
    if (id == _selectedId || !await _canLeaveSection() || !mounted) return;
    setState(() {
      _unsavedProviderChanges = false;
      _selectedId = id;
    });
  }

  Future<void> _returnToChat() async {
    if (await _canLeaveSection() && mounted) context.go('/');
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection &&
        _validIds.contains(_normalizeSection(widget.initialSection))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _selectSection(widget.initialSection);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<SettingsSectionItem> _buildSections(AppLocalizations l10n) {
    return [
      SettingsSectionItem(
        id: 'appearance',
        group: l10n.settingsGroupApp,
        title: l10n.settingsAppearance,
        icon: LucideIcons.palette,
        keywords: '外观 主题 浅色 深色 紧凑 字号',
      ),
      SettingsSectionItem(
        id: 'shortcuts',
        group: l10n.settingsGroupApp,
        title: l10n.settingsShortcuts,
        icon: LucideIcons.keyboard,
        keywords: '快捷键 新建 发送 换行 搜索 键盘 录制 shortcut keybindings',
      ),
      SettingsSectionItem(
        id: 'providers',
        group: l10n.settingsGroupCapabilities,
        title: l10n.settingsProviders,
        icon: LucideIcons.layers,
        keywords: '模型服务商 provider api key 密钥 连接 默认模型 思考深度 自定义模型',
      ),
      SettingsSectionItem(
        id: 'prompts',
        group: l10n.settingsGroupCapabilities,
        title: l10n.settingsPrompts,
        icon: LucideIcons.fileText,
        keywords: '提示词 规则 模板 prompt template agents system',
      ),
      SettingsSectionItem(
        id: 'assistants',
        group: l10n.settingsGroupCapabilities,
        title: l10n.settingsAssistants,
        icon: LucideIcons.users,
        keywords: '助手 assistant 提示词 角色 技能 头像',
      ),
      SettingsSectionItem(
        id: 'mcp',
        group: l10n.settingsGroupCapabilities,
        title: l10n.settingsMcp,
        icon: LucideIcons.plug,
        keywords: 'mcp codemode tool search stdio http 工具 服务',
      ),
      SettingsSectionItem(
        id: 'skills',
        group: l10n.settingsGroupCapabilities,
        title: l10n.settingsSkills,
        icon: LucideIcons.sparkles,
        keywords: '技能 skill markdown 模板',
      ),
      SettingsSectionItem(
        id: 'resources',
        group: l10n.settingsGroupCapabilities,
        title: l10n.settingsResources,
        icon: LucideIcons.package,
        keywords: '扩展 技能 扩展包 资源 重载 reload',
      ),
      SettingsSectionItem(
        id: 'permissions',
        group: l10n.settingsGroupSystem,
        title: l10n.settingsPermissions,
        icon: LucideIcons.shield,
        keywords: '权限 安全 审批 高风险 工具',
      ),
      SettingsSectionItem(
        id: 'data',
        group: l10n.settingsGroupSystem,
        title: l10n.settingsData,
        icon: LucideIcons.database,
        keywords: '数据 归档 历史 清理 草稿 上下文 缓存 压缩 代理 网络 transport',
      ),
      SettingsSectionItem(
        id: 'diagnostics',
        group: l10n.settingsGroupSystem,
        title: l10n.settingsDiagnostics,
        icon: LucideIcons.activity,
        keywords: '状态 诊断 连接 运行环境 重启',
      ),
      SettingsSectionItem(
        id: 'updates',
        group: l10n.settingsGroupSystem,
        title: l10n.settingsUpdates,
        icon: LucideIcons.download,
        keywords: '更新 版本 检查 下载 update release',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final runtimeState = ref.watch(runtimeControllerProvider);
    final sections = _buildSections(l10n);
    final lowerQuery = _query.trim().toLowerCase();
    final filtered = lowerQuery.isEmpty
        ? sections
        : sections
              .where(
                (s) =>
                    s.title.toLowerCase().contains(lowerQuery) ||
                    s.keywords.toLowerCase().contains(lowerQuery),
              )
              .toList(growable: false);
    final activeItem = sections.firstWhere((s) => s.id == _selectedId);

    return DesktopCommands(
      onSelectSettings: _selectSection,
      canLeaveSettings: _canLeaveSection,
      onFocusSettingsSearch: _searchFocus.requestFocus,
      child: Scaffold(
        backgroundColor: surfaces.chrome,
        body: Padding(
          padding: const EdgeInsets.all(QingluanSpacing.sm),
          child: Material(
            color: surfaces.sheet,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(QingluanRadius.lg),
              side: BorderSide(color: surfaces.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _buildTopBar(context, l10n, surfaces, runtimeState, activeItem),
                Expanded(
                  child: Row(
                    children: [
                      SettingsNavColumn(
                        searchController: _searchController,
                        searchFocus: _searchFocus,
                        filtered: filtered,
                        selectedId: _selectedId,
                        onQueryChanged: (value) =>
                            setState(() => _query = value),
                        onSelect: _selectSection,
                      ),
                      Expanded(child: _buildPane(_selectedId)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    RuntimeConnectionState runtimeState,
    SettingsSectionItem activeItem,
  ) {
    final connLabel = runtimeConnectionLabel(l10n, runtimeState.phase);
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: surfaces.chrome,
        border: Border(bottom: BorderSide(color: surfaces.border)),
      ),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: _returnToChat,
            icon: const Icon(LucideIcons.arrowLeft, size: 16),
            label: Text(l10n.backToChat),
          ),
          const SizedBox(width: 6),
          Icon(LucideIcons.chevronRight, size: 15, color: surfaces.inkMuted),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              '${l10n.settings} / ${activeItem.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Builder(
            builder: (context) => IconButton(
              tooltip: l10n.paletteTitle,
              icon: const Icon(LucideIcons.search, size: 18),
              onPressed: () => DesktopCommands.openPalette(context),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: runtimeState.isConnected
                  ? Theme.of(context).colorScheme.primary
                  : runtimeState.phase == RuntimeConnectionPhase.error
                  ? Theme.of(context).colorScheme.error
                  : surfaces.inkMuted,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            connLabel,
            style: TextStyle(color: surfaces.inkSecondary, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _buildPane(String id) {
    if (id == 'appearance') return const AppearancePane();
    if (id == 'prompts') return const PromptsPane();
    if (id == 'mcp') return const McpPane();
    if (id == 'skills') return const SkillsPane();
    if (id == 'assistants') return const AssistantsPane();
    if (id == 'updates') return const UpdatesPane();
    if (id == 'providers') {
      return ProvidersPane(
        onUnsavedChanges: (pending) => _unsavedProviderChanges = pending,
      );
    }
    final pane = switch (id) {
      'shortcuts' => const ShortcutsPane(),
      'permissions' => const PermissionsPane(),
      'resources' => const ResourcesPane(),
      'data' => const DataManagementPane(),
      'diagnostics' => const DiagnosticsPane(),
      _ => const AppearancePane(),
    };
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: settingsContentMaxWidth),
        child: pane,
      ),
    );
  }
}
