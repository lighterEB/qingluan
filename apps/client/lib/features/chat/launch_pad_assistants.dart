import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/assistant_avatar.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../settings/assistant_models.dart';

class LaunchPadAssistantGrid extends StatelessWidget {
  const LaunchPadAssistantGrid({
    super.key,
    required this.assistants,
    required this.selectedId,
    required this.onSelect,
  });
  final List<AssistantItem> assistants;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final active =
        selectedId ?? assistants.where((a) => a.isBuiltin).firstOrNull?.id;
    final visible = assistants.take(4).toList();
    final chosen = assistants.where((a) => a.id == active).firstOrNull;
    if (chosen != null && !visible.contains(chosen)) visible.last = chosen;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.launchFavorites,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: l.launchAllAssistants,
              onSelected: onSelect,
              itemBuilder: (_) => [
                for (final role in assistants)
                  PopupMenuItem(
                    value: role.id,
                    child: Row(
                      children: [
                        AssistantAvatarCircle(iconKey: role.icon, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            role.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (role.id == active)
                          const Icon(LucideIcons.check, size: 14),
                      ],
                    ),
                  ),
              ],
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l.launchAllAssistants,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(width: 6),
                    const Icon(LucideIcons.chevronRight, size: 14),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 660
                ? 4
                : constraints.maxWidth >= 350
                ? 2
                : 1;
            final width = (constraints.maxWidth - 10 * (columns - 1)) / columns;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final role in visible)
                  SizedBox(
                    width: width,
                    child: _AssistantTile(
                      role: role,
                      selected: role.id == active,
                      onTap: () => onSelect(role.id),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AssistantTile extends StatelessWidget {
  const _AssistantTile({
    required this.role,
    required this.selected,
    required this.onTap,
  });
  final AssistantItem role;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final primary = Theme.of(context).colorScheme.primary;
    final l = AppLocalizations.of(context)!;
    final description = role.isReadOnlyTools
        ? l.launchReadOnly
        : role.hasRestrictedTools
        ? l.launchRestricted
        : role.description;
    return Semantics(
      selected: selected,
      button: true,
      child: Tooltip(
        message: role.description,
        child: Material(
          color: surfaces.sheet,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(QingluanRadius.lg),
            side: BorderSide(color: selected ? primary : surfaces.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: BoxConstraints(
                minHeight: MediaQuery.sizeOf(context).height <= 680 ? 54 : 68,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  AssistantAvatarCircle(iconKey: role.icon, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          role.name,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: selected ? primary : surfaces.ink,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (description.isNotEmpty)
                          Text(
                            description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: surfaces.inkMuted,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (selected)
                    Icon(LucideIcons.check, size: 13, color: primary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
