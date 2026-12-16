import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../workspace/workspace_models.dart';
import 'session_models.dart';
import 'sidebar_session_tile.dart';

class SidebarSectionHeader extends StatelessWidget {
  const SidebarSectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 0, 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: surfaces.inkMuted,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class SidebarWorkspaceGroup extends StatelessWidget {
  const SidebarWorkspaceGroup({
    super.key,
    required this.workspace,
    required this.items,
    required this.selectedSessionId,
    required this.connected,
    required this.allWorkspaces,
    required this.onNewDraft,
    required this.onRemoveWorkspace,
    required this.onSelectSession,
  });

  final WorkspaceItem workspace;
  final List<SessionSummary> items;
  final String? selectedSessionId;
  final bool connected;
  final List<WorkspaceItem> allWorkspaces;
  final VoidCallback onNewDraft;
  final VoidCallback onRemoveWorkspace;
  final ValueChanged<SessionSummary> onSelectSession;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 2, left: 4),
          child: Row(
            children: [
              workspace.exists
                  ? QingluanIcon(
                      QingluanIcons.workspace,
                      size: 14,
                      color: surfaces.inkSecondary,
                    )
                  : Icon(
                      LucideIcons.folderX,
                      size: 14,
                      color: Theme.of(context).colorScheme.tertiary,
                    ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  workspace.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: surfaces.ink,
                  ),
                ),
              ),
              if (workspace.exists)
                IconButton(
                  iconSize: 14,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 22,
                    minHeight: 22,
                  ),
                  tooltip: l10n.newChat,
                  icon: const Icon(LucideIcons.plus),
                  onPressed: onNewDraft,
                ),
              IconButton(
                iconSize: 14,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                tooltip: l10n.removeWorkspace,
                icon: Icon(LucideIcons.x, color: surfaces.inkMuted),
                onPressed: connected ? onRemoveWorkspace : null,
              ),
            ],
          ),
        ),
        for (final s in items)
          Padding(
            padding: const EdgeInsets.only(left: 10),
            child: SidebarSessionTile(
              session: s,
              selected: selectedSessionId == s.id,
              connected: connected,
              workspaces: allWorkspaces,
              onSelect: () => onSelectSession(s),
            ),
          ),
      ],
    );
  }
}

class SidebarArchivedSection extends StatelessWidget {
  const SidebarArchivedSection({
    super.key,
    required this.archived,
    required this.expanded,
    required this.selectedSessionId,
    required this.connected,
    required this.workspaces,
    required this.onToggle,
    required this.onSelectSession,
  });

  final List<SessionSummary> archived;
  final bool expanded;
  final String? selectedSessionId;
  final bool connected;
  final List<WorkspaceItem> workspaces;
  final VoidCallback onToggle;
  final ValueChanged<SessionSummary> onSelectSession;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(QingluanRadius.sm),
          hoverColor: surfaces.hover,
          splashColor: surfaces.pressed,
          highlightColor: surfaces.pressed,
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                Icon(
                  expanded ? LucideIcons.chevronDown : LucideIcons.chevronRight,
                  size: 16,
                  color: surfaces.inkMuted,
                ),
                const SizedBox(width: 4),
                Text(
                  '${l10n.archivedSection} (${archived.length})',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: surfaces.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          for (final s in archived)
            SidebarSessionTile(
              session: s,
              selected: selectedSessionId == s.id,
              connected: connected,
              workspaces: workspaces,
              onSelect: () => onSelectSession(s),
            ),
      ],
    );
  }
}

class SidebarFooter extends StatelessWidget {
  const SidebarFooter({super.key, required this.showErrorDot});

  final bool showErrorDot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: surfaces.border)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
        hoverColor: surfaces.hover,
        splashColor: surfaces.pressed,
        highlightColor: surfaces.pressed,
        onTap: () => context.go('/settings'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            children: [
              Icon(
                LucideIcons.settings,
                size: 16,
                color: surfaces.inkSecondary,
              ),
              const SizedBox(width: 8),
              Text(
                l10n.settings,
                style: TextStyle(fontSize: 13, color: surfaces.ink),
              ),
              const Spacer(),
              if (showErrorDot)
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.error,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
