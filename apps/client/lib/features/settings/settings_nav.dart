import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/app_version.dart';
import '../../l10n/generated/app_localizations.dart';

class SettingsSectionItem {
  const SettingsSectionItem({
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

/// 设置工作台左侧 224px 分组导航栏。
class SettingsNavColumn extends StatelessWidget {
  const SettingsNavColumn({
    super.key,
    required this.searchController,
    required this.searchFocus,
    required this.filtered,
    required this.selectedId,
    required this.onQueryChanged,
    required this.onSelect,
  });

  final TextEditingController searchController;
  final FocusNode searchFocus;
  final List<SettingsSectionItem> filtered;
  final String selectedId;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final groups = <String>[];
    for (final item in filtered) {
      if (!groups.contains(item.group)) groups.add(item.group);
    }
    return SizedBox(
      width: 224,
      child: Material(
        color: surfaces.chrome,
        shape: Border(right: BorderSide(color: surfaces.border)),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 4),
                    child: Text(
                      l10n.settings,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextField(
                    controller: searchController,
                    focusNode: searchFocus,
                    style: TextStyle(fontSize: 12.5, color: surfaces.ink),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      prefixIcon: const Icon(LucideIcons.search, size: 14),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 30,
                      ),
                      hintText: l10n.settingsSearchPlaceholder,
                    ),
                    onChanged: onQueryChanged,
                  ),
                ],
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
                            padding: const EdgeInsets.fromLTRB(10, 3, 10, 1),
                            child: Text(
                              group,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: surfaces.inkMuted,
                              ),
                            ),
                          ),
                          for (final item in filtered.where(
                            (e) => e.group == group,
                          ))
                            _SettingsNavItemTile(
                              item: item,
                              selected: item.id == selectedId,
                              onTap: () => onSelect(item.id),
                            ),
                        ],
                      ],
                    ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: surfaces.border)),
              ),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: surfaces.inkMuted, fontSize: 11),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(l10n.appName),
                    const Text(
                      appVersion,
                      style: TextStyle(
                        fontFamily: QingluanFonts.mono,
                        fontFamilyFallback: QingluanFonts.monoFallback,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsNavItemTile extends StatelessWidget {
  const _SettingsNavItemTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final SettingsSectionItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      minTileHeight: 28,
      minVerticalPadding: 0,
      visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
      contentPadding: const EdgeInsets.only(left: 0, right: 10),
      horizontalTitleGap: 8,
      minLeadingWidth: 26,
      selected: selected,
      selectedTileColor: surfaces.selected,
      hoverColor: surfaces.hover,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
      ),
      onTap: onTap,
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 3,
            height: selected ? 16 : 0,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(3),
              ),
            ),
          ),
          const SizedBox(width: 7),
          Icon(
            item.icon,
            size: 14.5,
            color: selected ? scheme.primary : surfaces.inkSecondary,
          ),
        ],
      ),
      title: Text(
        item.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? scheme.primary : surfaces.inkSecondary,
        ),
      ),
    );
  }
}
