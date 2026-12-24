import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../core/storage/shortcut_settings.dart';
import 'desktop_commands.dart';
import '../../l10n/generated/app_localizations.dart';
import '../inspector/inspector_models.dart';
import '../inspector/inspector_provider.dart';
import '../session/session_models.dart';
import '../inspector/context_usage_card.dart';
import '../session/session_provider.dart';
import '../workspace/workspace_models.dart';
import '../workspace/workspace_provider.dart';
import 'workbench_banners.dart';

/// 主工作台顶栏：展示真实会话标题、工作区、Git 分支、执行状态与变更入口，窄窗按重要性收缩。
class WorkbenchTopBar extends ConsumerWidget {
  const WorkbenchTopBar({
    super.key,
    required this.sidebarCollapsed,
    required this.inspectorOpen,
    required this.inspectorTab,
    required this.session,
    required this.inspectorToggleFocus,
    required this.onToggleInspector,
    required this.onOpenChanges,
    this.onFindConversation,
  });

  final bool sidebarCollapsed;
  final bool inspectorOpen;
  final InspectorTab inspectorTab;
  final SessionSummary? session;
  final FocusNode inspectorToggleFocus;
  final VoidCallback? onToggleInspector;
  final VoidCallback? onOpenChanges;
  final VoidCallback? onFindConversation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final workspaces = ref.watch(workspacesProvider);
    final gitStatus = ref.watch(
      inspectorProvider.select((state) => state.gitStatus),
    );
    final searchShortcut = ref.watch(
      appearanceProvider.select((state) => state.shortcuts),
    );
    final activeSession = session;
    final workspace = activeSession?.workspaceId == null
        ? null
        : workspaces
              .where((item) => item.id == activeSession!.workspaceId)
              .firstOrNull;
    final git =
        activeSession != null &&
            activeSession.workspaceId != null &&
            !activeSession.workspaceMissing
        ? gitStatus
        : null;
    final hasGitRepo = git != null && git.isGitRepo;
    final branch = hasGitRepo ? git.branch?.trim() : null;
    final hasBranch = branch != null && branch.isNotEmpty;
    final totalChanges = hasGitRepo ? git.totalChangedFileCount : 0;
    final showChangesBtn =
        hasGitRepo && totalChanges > 0 && onOpenChanges != null;
    final changesActive = inspectorOpen && inspectorTab == InspectorTab.changes;

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: surfaces.sheet,
        border: Border(bottom: BorderSide(color: surfaces.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final showWorkspace = width >= 460;
          final showBranch = width >= 680 && hasBranch;
          final compactChanges = width < 420;
          return Row(
            children: [
              if (sidebarCollapsed)
                IconButton(
                  iconSize: 18,
                  tooltip: l10n.expandSidebar,
                  icon: const Icon(LucideIcons.panelLeftOpen),
                  onPressed: () =>
                      ref.read(sessionsProvider.notifier).toggleSidebar(),
                ),
              Expanded(
                child: activeSession == null
                    ? Text(
                        l10n.launchTitle,
                        style: Theme.of(context).textTheme.titleSmall,
                      )
                    : _SessionMetaRow(
                        session: activeSession,
                        workspace: workspace,
                        branch: showBranch ? branch : null,
                        showWorkspace: showWorkspace,
                      ),
              ),
              IconButton(
                iconSize: 18,
                tooltip:
                    '${l10n.paletteTitle} (${searchShortcut.label(DesktopShortcut.search, Theme.of(context).platform)})',
                icon: const Icon(LucideIcons.command),
                onPressed: () => DesktopCommands.openPalette(context),
              ),
              if (onFindConversation != null)
                IconButton(
                  iconSize: 18,
                  tooltip: l10n.findTitle,
                  icon: const Icon(LucideIcons.search),
                  onPressed: onFindConversation,
                ),
              if (activeSession != null &&
                  ref.watch(appearanceProvider.select((p) => p.showUsage)))
                _ContextButton(session: activeSession),
              if (showChangesBtn) ...[
                const SizedBox(width: 8),
                _HeaderChangesButton(
                  git: git,
                  totalChanges: totalChanges,
                  active: changesActive,
                  compact: compactChanges,
                  onPressed: onOpenChanges!,
                ),
              ],
              const SizedBox(width: 4),
              IconButton(
                iconSize: 18,
                tooltip: l10n.toggleInspector,
                focusNode: inspectorToggleFocus,
                isSelected: inspectorOpen,
                icon: const Icon(LucideIcons.panelRight),
                onPressed: onToggleInspector,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ContextButton extends ConsumerWidget {
  const _ContextButton({required this.session});
  final SessionSummary session;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final data = ref.watch(inspectorProvider.select((s) => s.contextData));
    final percent = data?.sessionId == session.id ? data?.percent : null;
    final ratio = percent == null ? null : (percent / 100).clamp(0.0, 1.0);
    final usageColor = ratio == null
        ? context.surfaces.inkMuted
        : contextUsageColor(Theme.of(context).colorScheme, ratio);
    return Tooltip(
      message: l.contextUsageTitle,
      child: TextButton.icon(
        onPressed: () {
          final inspector = ref.read(inspectorProvider.notifier);
          inspector.setTab(InspectorTab.context);
          ref.read(sessionsProvider.notifier).setInspectorOpen(true);
          inspector.loadContext(session.id);
        },
        icon: SizedBox.square(
          dimension: 15,
          child: CircularProgressIndicator(
            value: ratio ?? 0,
            strokeWidth: 2.5,
            color: usageColor,
            backgroundColor: context.surfaces.borderStrong,
          ),
        ),
        label: Text(percent == null ? '—' : '${percent.round()}%'),
      ),
    );
  }
}

class _SessionMetaRow extends StatelessWidget {
  const _SessionMetaRow({
    required this.session,
    required this.workspace,
    required this.branch,
    required this.showWorkspace,
  });

  final SessionSummary session;
  final WorkspaceItem? workspace;
  final String? branch;
  final bool showWorkspace;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final sep = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        '·',
        style: TextStyle(fontSize: 12, color: surfaces.borderStrong),
      ),
    );

    return Row(
      children: [
        Flexible(
          child: Text(
            session.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: surfaces.ink,
            ),
          ),
        ),
        if (showWorkspace) ...[
          if (session.workspaceMissing) ...[
            sep,
            Tooltip(
              message: session.cwd,
              child: Row(
                key: const Key('topbar_workspace_meta'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.folderX, size: 13, color: scheme.error),
                  const SizedBox(width: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Text(
                      workspace != null
                          ? '${workspace!.name}（${l10n.workspaceMissingShort}）'
                          : l10n.workspaceMissingShort,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: scheme.error),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (workspace != null) ...[
            sep,
            Tooltip(
              message: workspace!.path,
              child: Row(
                key: const Key('topbar_workspace_meta'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  QingluanIcon(
                    QingluanIcons.workspace,
                    size: 13,
                    color: surfaces.inkSecondary,
                  ),
                  const SizedBox(width: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Text(
                      workspace!.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: surfaces.inkSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            sep,
            Text(
              l10n.freeChat,
              key: const Key('topbar_workspace_meta'),
              style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
            ),
          ],
        ],
        if (branch != null) ...[
          sep,
          Tooltip(
            message: branch!,
            child: Row(
              key: const Key('topbar_git_branch'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.gitBranch,
                  size: 12.5,
                  color: surfaces.inkSecondary,
                ),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Text(
                    branch!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontFamily: QingluanFonts.mono,
                      fontFamilyFallback: QingluanFonts.monoFallback,
                      color: surfaces.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (session.archived) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: surfaces.subtle,
              borderRadius: BorderRadius.circular(QingluanRadius.xs),
              border: Border.all(color: surfaces.border),
            ),
            child: Text(
              l10n.archivedSection,
              style: TextStyle(fontSize: 11, color: surfaces.inkMuted),
            ),
          ),
        ] else if (session.status != SessionRunStatus.idle) ...[
          const SizedBox(width: 8),
          SessionStatusChip(status: session.status),
        ],
      ],
    );
  }
}

class _HeaderChangesButton extends StatelessWidget {
  const _HeaderChangesButton({
    required this.git,
    required this.totalChanges,
    required this.active,
    required this.compact,
    required this.onPressed,
  });

  final GitStatusData git;
  final int totalChanges;
  final bool active;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Tooltip(
      message: l10n.topBarChangesTooltip(
        git.turnChanges.length,
        git.workspaceChanges.length,
      ),
      child: Material(
        color: active ? surfaces.selected : surfaces.subtle,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QingluanRadius.sm),
          side: BorderSide(
            color: active ? surfaces.borderStrong : surfaces.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('topbar_changes_button'),
          hoverColor: surfaces.hover,
          splashColor: surfaces.pressed,
          highlightColor: surfaces.pressed,
          onTap: onPressed,
          child: SizedBox(
            height: 26,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.fileDiff,
                    size: 13,
                    color: active ? surfaces.ink : surfaces.inkSecondary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    compact
                        ? '$totalChanges'
                        : l10n.topBarChangesCount(totalChanges),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: active ? surfaces.ink : surfaces.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
