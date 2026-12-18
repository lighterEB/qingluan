import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'git_diff_viewer.dart';
import 'inspector_models.dart';
import 'inspector_provider.dart';

class ChangesTab extends ConsumerWidget {
  const ChangesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(inspectorProvider);
    final sessionsState = ref.watch(sessionsProvider);
    final workspaceId = sessionsState.activeWorkspaceId;

    if (workspaceId == null) {
      return Center(
        child: Text(
          l10n.noWorkspaceForInspector,
          style: TextStyle(color: surfaces.inkMuted),
        ),
      );
    }

    final git = state.gitStatus;
    if (git == null) {
      return Center(
        child: FilledButton.tonal(
          onPressed: () => ref
              .read(inspectorProvider.notifier)
              .loadGitStatus(
                workspaceId,
                sessionId: sessionsState.selectedSessionId,
              ),
          child: Text(l10n.refreshGitStatus),
        ),
      );
    }
    if (!git.isGitRepo) {
      return Center(
        child: Text(l10n.noGitRepo, style: TextStyle(color: surfaces.inkMuted)),
      );
    }

    final turnEntries = _expandOrdered(git.turnChanges);
    final workspaceEntries = _expandOrdered(git.workspaceChanges);
    final hasChanges = turnEntries.isNotEmpty || workspaceEntries.isNotEmpty;
    final selectedDiff = state.selectedDiff;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ChangesBranchHeader(
          branch: git.branch ?? 'HEAD',
          onRefresh: () => ref
              .read(inspectorProvider.notifier)
              .loadGitStatus(
                workspaceId,
                sessionId: sessionsState.selectedSessionId,
              ),
        ),
        const Divider(height: 1),
        if (!hasChanges)
          Expanded(
            child: Center(
              child: Text(
                l10n.noGitChanges,
                style: TextStyle(color: surfaces.inkMuted),
              ),
            ),
          )
        else
          Expanded(
            child: _ChangesEntriesList(
              workspaceId: workspaceId,
              turnEntries: turnEntries,
              workspaceEntries: workspaceEntries,
              selectedDiff: selectedDiff,
            ),
          ),
      ],
    );
  }

  static List<GitChangeEntry> _expandOrdered(List<GitChangedFileItem> items) {
    final staged = <GitChangeEntry>[];
    final unstaged = <GitChangeEntry>[];
    for (final item in items) {
      for (final entry in item.expandEntries()) {
        if (entry.staged) {
          staged.add(entry);
        } else {
          unstaged.add(entry);
        }
      }
    }
    return [...staged, ...unstaged];
  }
}

class _ChangesBranchHeader extends StatelessWidget {
  const _ChangesBranchHeader({required this.branch, required this.onRefresh});

  final String branch;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
      child: Row(
        children: [
          Icon(LucideIcons.gitBranch, size: 13.5, color: surfaces.inkSecondary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              branch,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: QingluanFonts.mono,
                fontFamilyFallback: QingluanFonts.monoFallback,
                color: surfaces.ink,
              ),
            ),
          ),
          IconButton(
            iconSize: 15,
            tooltip: l10n.refreshGitStatus,
            style: IconButton.styleFrom(
              minimumSize: const Size.square(28),
              maximumSize: const Size.square(28),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(LucideIcons.refreshCw),
            onPressed: onRefresh,
          ),
        ],
      ),
    );
  }
}

class _ChangesEntriesList extends ConsumerWidget {
  const _ChangesEntriesList({
    required this.workspaceId,
    required this.turnEntries,
    required this.workspaceEntries,
    required this.selectedDiff,
  });

  final String workspaceId;
  final List<GitChangeEntry> turnEntries;
  final List<GitChangeEntry> workspaceEntries;
  final GitDiffData? selectedDiff;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        if (turnEntries.isNotEmpty) ...[
          _GroupLabel(label: l10n.turnChangesGroup, count: turnEntries.length),
          for (final entry in turnEntries)
            _ChangeFileTile(
              entry: entry,
              selected:
                  selectedDiff?.path == entry.path &&
                  selectedDiff?.staged == entry.staged,
              onTap: () => ref
                  .read(inspectorProvider.notifier)
                  .loadDiff(workspaceId, entry.path, staged: entry.staged),
            ),
          const SizedBox(height: 10),
        ],
        if (workspaceEntries.isNotEmpty) ...[
          _GroupLabel(
            label: l10n.workspaceChangesGroup,
            count: workspaceEntries.length,
          ),
          for (final entry in workspaceEntries)
            _ChangeFileTile(
              entry: entry,
              selected:
                  selectedDiff?.path == entry.path &&
                  selectedDiff?.staged == entry.staged,
              onTap: () => ref
                  .read(inspectorProvider.notifier)
                  .loadDiff(workspaceId, entry.path, staged: entry.staged),
            ),
        ],
        if (selectedDiff != null) ...[
          const SizedBox(height: 12),
          GitDiffViewer(diff: selectedDiff!),
        ],
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: surfaces.inkMuted,
              ),
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 11,
              fontFamily: QingluanFonts.mono,
              fontFamilyFallback: QingluanFonts.monoFallback,
              color: surfaces.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangeFileTile extends StatelessWidget {
  const _ChangeFileTile({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final GitChangeEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final (badgeColor, statusDesc) = _statusStyle(
      l10n,
      surfaces,
      scheme,
      entry.badge,
      entry.untracked,
    );
    final areaLabel = entry.staged
        ? l10n.gitAreaStaged
        : (entry.untracked ? l10n.gitAreaUntracked : l10n.gitAreaWorktree);
    final areaBg = entry.staged
        ? scheme.primaryContainer
        : (entry.untracked ? surfaces.successContainer : surfaces.subtle);
    final areaFg = entry.staged
        ? scheme.onPrimaryContainer
        : (entry.untracked
              ? surfaces.onSuccessContainer
              : surfaces.inkSecondary);
    final slash = entry.path.lastIndexOf('/');
    final dirPart = slash == -1 ? '' : entry.path.substring(0, slash + 1);
    final filePart = slash == -1 ? entry.path : entry.path.substring(slash + 1);

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Tooltip(
        message: '${entry.path} · $statusDesc（$areaLabel）',
        child: ListTile(
          key: ValueKey((entry.path, entry.staged)),
          dense: true,
          visualDensity: VisualDensity.compact,
          minTileHeight: 32,
          selected: selected,
          selectedTileColor: surfaces.selected,
          hoverColor: surfaces.hover,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(QingluanRadius.sm),
            side: selected
                ? BorderSide(color: surfaces.borderStrong)
                : BorderSide.none,
          ),
          contentPadding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
          title: Row(
            children: [
              Container(
                width: 2.5,
                height: 16,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: selected ? scheme.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              SizedBox(
                width: 14,
                child: Text(
                  entry.badge,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFamily: QingluanFonts.mono,
                    fontFamilyFallback: QingluanFonts.monoFallback,
                    color: badgeColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (dirPart.isNotEmpty)
                Flexible(
                  child: Text(
                    dirPart,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontFamily: QingluanFonts.mono,
                      fontFamilyFallback: QingluanFonts.monoFallback,
                      color: surfaces.inkMuted,
                    ),
                  ),
                ),
              Flexible(
                flex: dirPart.isEmpty ? 1 : 0,
                child: Text(
                  filePart,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    fontFamily: QingluanFonts.mono,
                    fontFamilyFallback: QingluanFonts.monoFallback,
                    color: surfaces.ink,
                  ),
                ),
              ),
            ],
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: areaBg,
              borderRadius: BorderRadius.circular(QingluanRadius.xs),
              border: Border.all(
                color: entry.staged || entry.untracked
                    ? Colors.transparent
                    : surfaces.border,
              ),
            ),
            child: Text(
              areaLabel,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: areaFg,
              ),
            ),
          ),
          onTap: onTap,
        ),
      ),
    );
  }

  static (Color, String) _statusStyle(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    ColorScheme scheme,
    String badge,
    bool untracked,
  ) {
    if (untracked || badge == 'U') {
      return (surfaces.success, l10n.gitAreaUntracked);
    }
    return switch (badge) {
      'A' => (surfaces.success, l10n.gitStatusAdded),
      'D' => (scheme.error, l10n.gitStatusDeleted),
      'R' => (scheme.tertiary, l10n.gitStatusRenamed),
      'C' => (scheme.tertiary, l10n.gitStatusCopied),
      _ => (scheme.tertiary, l10n.gitStatusModified),
    };
  }
}
