import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/assistant_avatar.dart';
import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../chat/chat_provider.dart';
import '../settings/assistants_provider.dart';
import '../workspace/workspace_models.dart';
import 'session_models.dart';
import 'session_provider.dart';
import 'session_status_style.dart';
import 'sidebar_dialogs.dart';

class SidebarSessionTile extends ConsumerWidget {
  const SidebarSessionTile({
    super.key,
    required this.session,
    required this.selected,
    required this.connected,
    required this.workspaces,
    required this.onSelect,
  });

  final SessionSummary session;
  final bool selected;
  final bool connected;
  final List<WorkspaceItem> workspaces;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final canMutate = connected && !session.status.isBusy;
    final assistantIcon = ref.watch(
      assistantsProvider.select(
        (state) => state.assistants
            .where((a) => a.id == session.assistantId)
            .firstOrNull
            ?.icon,
      ),
    );
    final showStatus =
        session.workspaceMissing || session.status != SessionRunStatus.idle;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 1),
      decoration: BoxDecoration(
        color: selected ? surfaces.selected : Colors.transparent,
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
        hoverColor: surfaces.hover,
        splashColor: surfaces.pressed,
        highlightColor: surfaces.pressed,
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(
            children: [
              AssistantAvatarCircle(iconKey: assistantIcon, size: 18),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  session.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                    color: selected ? surfaces.ink : surfaces.inkSecondary,
                  ),
                ),
              ),
              if (showStatus) ...[
                const SizedBox(width: 4),
                _SessionStatusIcon(
                  status: session.status,
                  missing: session.workspaceMissing,
                ),
              ],
              MenuAnchor(
                builder: (context, controller, child) => IconButton(
                  iconSize: 15,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 22,
                    minHeight: 22,
                  ),
                  tooltip: l10n.moreActions,
                  icon: Icon(LucideIcons.ellipsis, color: surfaces.inkMuted),
                  onPressed: () {
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      controller.open();
                    }
                  },
                ),
                menuChildren: [
                  MenuItemButton(
                    onPressed: canMutate
                        ? () => showRenameSessionDialog(context, ref, session)
                        : null,
                    child: Text(l10n.rename),
                  ),
                  MenuItemButton(
                    onPressed: canMutate
                        ? () => ref
                              .read(chatProvider.notifier)
                              .forkSession(session.id)
                        : null,
                    child: Text(l10n.forkFromLastReply),
                  ),
                  if (session.isFreeChat || session.workspaceMissing)
                    MenuItemButton(
                      onPressed: canMutate
                          ? () => showContinueInWorkspaceDialog(
                              context,
                              ref,
                              session,
                              workspaces,
                              isMissingRecovery: session.workspaceMissing,
                            )
                          : null,
                      child: Text(
                        session.workspaceMissing
                            ? l10n.continueInNewDir
                            : l10n.continueInWorkspace,
                      ),
                    ),
                  MenuItemButton(
                    onPressed: canMutate
                        ? () => ref
                              .read(sessionsProvider.notifier)
                              .setArchived(session.id, !session.archived)
                        : null,
                    child: Text(session.archived ? l10n.restore : l10n.archive),
                  ),
                  MenuItemButton(
                    onPressed: canMutate
                        ? () => showDeleteSessionDialog(context, ref, session)
                        : null,
                    child: Text(
                      l10n.delete,
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionStatusIcon extends StatelessWidget {
  const _SessionStatusIcon({required this.status, required this.missing});

  final SessionRunStatus status;
  final bool missing;

  @override
  Widget build(BuildContext context) {
    final (:label, :color, :icon) = missing
        ? (
            label: AppLocalizations.of(context)!.missingWorkspaceNotice,
            color: Theme.of(context).colorScheme.tertiary,
            icon: LucideIcons.folderX,
          )
        : sessionStatusStyle(context, status);
    return Tooltip(
      message: label,
      child: Icon(icon, size: 14, color: color),
    );
  }
}
