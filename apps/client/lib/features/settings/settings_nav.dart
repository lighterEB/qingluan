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

/// 设置工作台左侧 192px 分组导航栏。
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
      width: 192,
      child: Material(
        color: surfaces.subtle,
        shape: Border(right: BorderSide(color: surfaces.border)),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
              child: TextField(
                controller: searchController,
                focusNode: searchFocus,
                style: TextStyle(fontSize: 13, color: surfaces.ink),
                decoration: InputDecoration(
                  prefixIcon: const Icon(LucideIcons.search, size: 15),
                  hintText: l10n.settingsSearchPlaceholder,
                ),
                onChanged: onQueryChanged,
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
                            padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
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
                              padding: const EdgeInsets.only(bottom: 1),
                              child: ListTile(
                                dense: true,
                                visualDensity: VisualDensity.compact,
                                minTileHeight: 34,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                horizontalTitleGap: 8,
                                hoverColor: surfaces.hover,
                                selected: item.id == selectedId,
                                selectedTileColor: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer,
                                selectedColor: Theme.of(context)
                                    .colorScheme
                                    .primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    QingluanRadius.sm,
                                  ),
                                ),
                                leading: Icon(item.icon, size: 16),
                                title: Text(
                                  item.title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: item.id == selectedId
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                                onTap: () => onSelect(item.id),
                              ),
                            ),
                        ],
                      ],
                    ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: surfaces.border)),
              ),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: surfaces.inkMuted, fontSize: 11),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 6,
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
