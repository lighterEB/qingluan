import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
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
    final workspaceId =
        sessionsState.selectedSession?.workspaceId ??
        sessionsState.draft.workspaceId;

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

    final hasChanges =
        git.turnChanges.isNotEmpty || git.workspaceChanges.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(
            children: [
              const Icon(LucideIcons.gitBranch, size: 14),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  git.branch ?? 'HEAD',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: surfaces.ink,
                  ),
                ),
              ),
              IconButton(
                iconSize: 16,
                icon: const Icon(LucideIcons.refreshCw),
                onPressed: () => ref
                    .read(inspectorProvider.notifier)
                    .loadGitStatus(
                      workspaceId,
                      sessionId: sessionsState.selectedSessionId,
                    ),
              ),
            ],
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
            child: ListView(
              padding: const EdgeInsets.all(10),
              children: [
                if (git.turnChanges.isNotEmpty) ...[
                  _GroupLabel(label: l10n.turnChangesGroup),
                  for (final item in git.turnChanges)
                    _ChangeFileTile(
                      item: item,
                      onTap: () => ref
                          .read(inspectorProvider.notifier)
                          .loadDiff(
                            workspaceId,
                            item.path,
                            staged: item.staged,
                          ),
                    ),
                  const SizedBox(height: 10),
                ],
                if (git.workspaceChanges.isNotEmpty) ...[
                  _GroupLabel(label: l10n.workspaceChangesGroup),
                  for (final item in git.workspaceChanges)
                    _ChangeFileTile(
                      item: item,
                      onTap: () => ref
                          .read(inspectorProvider.notifier)
                          .loadDiff(
                            workspaceId,
                            item.path,
                            staged: item.staged,
                          ),
                    ),
                ],
                if (state.selectedDiff != null) ...[
                  const Divider(height: 20),
                  _DiffViewer(diff: state.selectedDiff!),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: context.surfaces.inkMuted,
        ),
      ),
    );
  }
}

class _ChangeFileTile extends StatelessWidget {
  const _ChangeFileTile({required this.item, required this.onTap});

  final GitChangedFileItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
      title: Text(
        item.path,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 12.5,
          fontFamily: QingluanFonts.mono,
          fontFamilyFallback: QingluanFonts.monoFallback,
        ),
      ),
      trailing: Text(
        item.badge,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: surfaces.inkSecondary,
        ),
      ),
      onTap: onTap,
    );
  }
}

class _DiffViewer extends StatelessWidget {
  const _DiffViewer({required this.diff});

  final GitDiffData diff;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final lines = diff.diff.split('\n');
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: surfaces.codeBg,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: surfaces.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${diff.path} (+${diff.additions} / -${diff.deletions})',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: surfaces.ink,
            ),
          ),
          const SizedBox(height: 6),
          for (final line in lines)
            Container(
              color: line.startsWith('+') && !line.startsWith('+++')
                  ? surfaces.diffAddBg
                  : (line.startsWith('-') && !line.startsWith('---')
                        ? surfaces.diffDelBg
                        : Colors.transparent),
              child: SelectableText(
                line,
                style: TextStyle(
                  fontSize: 11.5,
                  fontFamily: QingluanFonts.mono,
                  fontFamilyFallback: QingluanFonts.monoFallback,
                  color: line.startsWith('+') && !line.startsWith('+++')
                      ? surfaces.diffAddInk
                      : (line.startsWith('-') && !line.startsWith('---')
                            ? surfaces.diffDelInk
                            : surfaces.inkSecondary),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
