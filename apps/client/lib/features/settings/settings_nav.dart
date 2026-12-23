import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/app_version.dart';
import '../../core/runtime/runtime_providers.dart';
import '../chat/desktop_commands.dart';
import 'settings_models.dart';
import '../../l10n/generated/app_localizations.dart';

typedef SettingsSectionItem = ({
  String id,
  int group,
  String title,
  IconData icon,
  String keywords,
});
List<SettingsSectionItem> settingsSections(AppLocalizations l10n) {
  SettingsSectionItem item(
    String id,
    int group,
    String title,
    IconData icon,
    String keywords,
  ) => (id: id, group: group, title: title, icon: icon, keywords: keywords);
  return [
    item(
      'preferences',
      0,
      l10n.settingsPreferences,
      LucideIcons.slidersHorizontal,
      '发送 排队 引导 思考摘要 上下文 压缩 默认工具权限 默认助手 新建对话位置 折叠 跟随',
    ),
    item(
      'appearance',
      0,
      l10n.settingsAppearance,
      LucideIcons.palette,
      '主题 浅色 深色 紧凑 字号 代码 换行 时间 轮次 导航尺',
    ),
    item(
      'shortcuts',
      0,
      l10n.settingsShortcuts,
      LucideIcons.keyboard,
      '新建 发送 换行 搜索 键盘 录制 shortcut keybindings',
    ),
    item(
      'providers',
      1,
      l10n.settingsProviders,
      LucideIcons.layers,
      '模型服务商 provider api key 密钥 连接 自定义模型',
    ),
    item(
      'models',
      1,
      l10n.settingsModels,
      LucideIcons.star,
      '默认模型 思考深度 模型列表 验证 model',
    ),
    item(
      'assistants',
      1,
      l10n.settingsAssistants,
      LucideIcons.users,
      'assistant 提示词 角色 技能 头像',
    ),
    item(
      'prompts',
      1,
      l10n.settingsPrompts,
      LucideIcons.fileText,
      '模板 prompt template agents system',
    ),
    item(
      'skills',
      2,
      l10n.settingsSkills,
      LucideIcons.sparkles,
      'skill markdown 模板',
    ),
    item(
      'mcp',
      2,
      l10n.settingsMcp,
      LucideIcons.plug,
      'mcp codemode tool search stdio http 工具 服务',
    ),
    item(
      'resources',
      2,
      l10n.settingsResources,
      LucideIcons.package,
      '技能 扩展包 资源 重载 reload',
    ),
    item(
      'permissions',
      3,
      l10n.settingsPermissions,
      LucideIcons.shield,
      '审批 高风险 工具 信任',
    ),
    item(
      'network',
      3,
      l10n.advancedRuntimeTitle,
      LucideIcons.wifi,
      '缓存 重试 代理 传输 transport proxy',
    ),
    item('data', 3, l10n.settingsData, LucideIcons.database, '归档 历史 清理 草稿'),
    item(
      'about',
      4,
      l10n.settingsAbout,
      LucideIcons.info,
      '状态与诊断 连接 运行环境 重启 版本与更新 检查 下载 update release',
    ),
  ];
}

class SettingsNavColumn extends StatelessWidget {
  const SettingsNavColumn({
    super.key,
    required this.searchController,
    required this.searchFocus,
    required this.filtered,
    required this.selectedId,
    required this.onQueryChanged,
    required this.onSelect,
    required this.onBack,
  });
  final TextEditingController searchController;
  final FocusNode searchFocus;
  final List<SettingsSectionItem> filtered;
  final String selectedId;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onSelect;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final compact = MediaQuery.sizeOf(context).height < 710;
    final width = MediaQuery.sizeOf(context).width;
    return SizedBox(
      width: (width * .18).clamp(224.0, 240.0),
      child: Material(
        color: surfaces.chrome,
        shape: Border(right: BorderSide(color: surfaces.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                compact ? 7 : 10,
                18,
                compact ? 6 : 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: onBack,
                      icon: const Icon(LucideIcons.arrowLeft, size: 16),
                      style: TextButton.styleFrom(
                        foregroundColor: surfaces.inkSecondary,
                      ),
                      label: Text(l10n.settingsReturnApp),
                    ),
                  ),
                  SizedBox(height: compact ? 4 : 14),
                  TextField(
                    controller: searchController,
                    focusNode: searchFocus,
                    style: TextStyle(fontSize: 13, color: surfaces.ink),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(LucideIcons.search, size: 15),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 30,
                      ),
                      hintText: l10n.settingsSearchPlaceholder,
                    ),
                    onChanged: onQueryChanged,
                    onSubmitted: (_) {
                      if (filtered.isNotEmpty) onSelect(filtered.first.id);
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(child: Text(l10n.settingsEmptySearch))
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      children: [
                        for (final (index, item) in filtered.indexed) ...[
                          if (index > 0 &&
                              item.group != filtered[index - 1].group)
                            SizedBox(height: compact ? 8 : 14),
                          _tile(context, item, compact),
                        ],
                      ],
                    ),
            ),
            Divider(height: 1, color: surfaces.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Consumer(
                builder: (context, ref, _) {
                  final state = ref.watch(runtimeControllerProvider);
                  return Row(
                    children: [
                      Image.asset(
                        'assets/brand/logo.png',
                        width: 24,
                        height: 24,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.appName,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          appVersion,
                          style: TextStyle(
                            color: surfaces.inkMuted,
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Tooltip(
                        message: runtimeConnectionLabel(l10n, state.phase),
                        child: Icon(
                          LucideIcons.circle,
                          size: 11,
                          color: state.isConnected
                              ? surfaces.success
                              : Theme.of(context).colorScheme.error,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.paletteTitle,
                        onPressed: () => DesktopCommands.openPalette(context),
                        icon: const Icon(LucideIcons.command, size: 16),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, SettingsSectionItem item, bool compact) {
    final selected = item.id == selectedId;
    final color = selected
        ? Theme.of(context).colorScheme.primary
        : context.surfaces.inkSecondary;
    return ListTile(
      dense: true,
      minTileHeight: compact ? 30 : 36,
      minVerticalPadding: 0,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      horizontalTitleGap: 12,
      minLeadingWidth: 18,
      selected: selected,
      selectedTileColor: context.surfaces.selected,
      hoverColor: context.surfaces.hover,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
      ),
      onTap: () => onSelect(item.id),
      leading: Icon(item.icon, size: 17, color: color),
      title: Text(
        item.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: color,
        ),
      ),
    );
  }
}
