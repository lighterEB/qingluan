import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../core/runtime/runtime_models.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import 'appearance_pane.dart';
import 'assistants_pane.dart';
import 'diagnostics_pane.dart';
import 'models_pane.dart';
import 'permissions_pane.dart';
import 'provider_dialogs.dart';
import 'providers_pane.dart';
import 'resources_pane.dart';
import 'settings_models.dart';

class _SettingsSectionItem {
  const _SettingsSectionItem({
    required this.id,
    required this.group,
    required this.title,
    required this.icon,
    required this.keywords,
  });

  final String id;
  final String group;
  final String title;
  final IconData icon;
  final String keywords;
}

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
    'providers',
    'models',
    'permissions',
    'assistants',
    'resources',
    'diagnostics',
  };

  late String _selectedId = _validIds.contains(widget.initialSection)
      ? widget.initialSection
      : 'appearance';
  final _searchController = TextEditingController();
  String _query = '';
  bool _unsavedProviderChanges = false;

  Future<bool> _canLeaveSection() async {
    if (!_unsavedProviderChanges) return true;
    return showDiscardProviderChangesDialog(context);
  }

  Future<void> _selectSection(String id) async {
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
        _validIds.contains(widget.initialSection)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _selectSection(widget.initialSection);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_SettingsSectionItem> _buildSections(AppLocalizations l10n) {
    return [
      _SettingsSectionItem(
        id: 'appearance',
        group: l10n.settingsGroupApp,
        title: l10n.settingsAppearance,
        icon: LucideIcons.palette,
        keywords: '外观 主题 浅色 深色 紧凑 字号',
      ),
      _SettingsSectionItem(
        id: 'providers',
        group: l10n.settingsGroupAgent,
        title: l10n.settingsProviders,
        icon: LucideIcons.share2,
        keywords: '模型服务商 provider api key 密钥 连接',
      ),
      _SettingsSectionItem(
        id: 'models',
        group: l10n.settingsGroupAgent,
        title: l10n.settingsModels,
        icon: LucideIcons.brain,
        keywords: '模型 默认模型 思考深度 自定义模型',
      ),
      _SettingsSectionItem(
        id: 'permissions',
        group: l10n.settingsGroupAgent,
        title: l10n.settingsPermissions,
        icon: LucideIcons.shield,
        keywords: '权限 安全 审批 高风险 工具',
      ),
      _SettingsSectionItem(
        id: 'assistants',
        group: l10n.settingsGroupCustom,
        title: l10n.settingsAssistants,
        icon: LucideIcons.bot,
        keywords: '助手 assistant 提示词 角色 技能',
      ),
      _SettingsSectionItem(
        id: 'resources',
        group: l10n.settingsGroupCustom,
        title: l10n.settingsResources,
        icon: LucideIcons.package,
        keywords: '扩展 技能 扩展包 资源 重载 reload',
      ),
      _SettingsSectionItem(
        id: 'diagnostics',
        group: l10n.settingsGroupSystem,
        title: l10n.settingsDiagnostics,
        icon: LucideIcons.activity,
        keywords: '状态 诊断 连接 运行环境 重启',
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

    return Scaffold(
      backgroundColor: surfaces.sheet,
      body: Column(
        children: [
          _buildTopBar(context, l10n, surfaces, runtimeState, activeItem),
          Expanded(
            child: Row(
              children: [
                _buildNavColumn(context, l10n, surfaces, filtered),
                Expanded(child: _buildPane(_selectedId)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    RuntimeConnectionState runtimeState,
    _SettingsSectionItem activeItem,
  ) {
    final connLabel = runtimeConnectionLabel(l10n, runtimeState.phase);
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: surfaces.chrome,
        border: Border(bottom: BorderSide(color: surfaces.border)),
      ),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: _returnToChat,
            icon: const Icon(LucideIcons.arrowLeft, size: 18),
            label: Text(l10n.backToChat),
          ),
          const SizedBox(width: 8),
          Icon(LucideIcons.chevronRight, size: 18, color: surfaces.inkMuted),
          const SizedBox(width: 4),
          Text(
            '${l10n.settings} / ${activeItem.title}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const Spacer(),
          Chip(
            avatar: Icon(
              runtimeState.isConnected
                  ? LucideIcons.circleCheck
                  : LucideIcons.refreshCcwDot,
              size: 16,
              color: runtimeState.isConnected ? surfaces.success : null,
            ),
            label: Text(connLabel),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _buildNavColumn(
    BuildContext context,
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    List<_SettingsSectionItem> filtered,
  ) {
    final groups = <String>[];
    for (final item in filtered) {
      if (!groups.contains(item.group)) groups.add(item.group);
    }
    return Container(
      width: 224,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: surfaces.border)),
      ),
      child: Material(
        color: surfaces.chrome,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  hintText: l10n.settingsSearchPlaceholder,
                  isDense: true,
                ),
                onChanged: (val) => setState(() => _query = val),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        l10n.settingsEmptySearch,
                        style: TextStyle(color: surfaces.inkMuted),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      children: [
                        for (final group in groups) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                            child: Text(
                              group,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: surfaces.inkMuted,
                              ),
                            ),
                          ),
                          for (final item in filtered.where(
                            (e) => e.group == group,
                          ))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: ListTile(
                                dense: true,
                                visualDensity: VisualDensity.compact,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                horizontalTitleGap: 10,
                                hoverColor: surfaces.hover,
                                selected: item.id == _selectedId,
                                selectedTileColor: surfaces.selected,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    QingluanRadius.lg,
                                  ),
                                ),
                                leading: Icon(item.icon, size: 18),
                                title: Text(item.title),
                                onTap: () => _selectSection(item.id),
                              ),
                            ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPane(String id) {
    if (id == 'appearance') return const AppearancePane();
    if (id == 'providers') {
      return ProvidersPane(
        onUnsavedChanges: (pending) => _unsavedProviderChanges = pending,
      );
    }
    final pane = switch (id) {
      'models' => const ModelsPane(),
      'permissions' => const PermissionsPane(),
      'assistants' => const AssistantsPane(),
      'resources' => const ResourcesPane(),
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
