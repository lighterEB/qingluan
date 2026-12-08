import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'inspector_models.dart';

/// 只读 Git 差异预览面板：展示完整路径、暂存/工作区来源、真实增删统计与可横向滚动的补丁行。
class GitDiffViewer extends StatelessWidget {
  const GitDiffViewer({super.key, required this.diff});

  final GitDiffData diff;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final lines = _splitLines(diff.diff);

    return Container(
      key: const Key('git_diff_viewer'),
      decoration: BoxDecoration(
        color: surfaces.codeBg,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
            decoration: BoxDecoration(
              color: surfaces.subtle,
              border: Border(bottom: BorderSide(color: surfaces.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: diff.path,
                    child: Text(
                      diff.path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        fontFamily: QingluanFonts.mono,
                        fontFamilyFallback: QingluanFonts.monoFallback,
                        color: surfaces.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: diff.staged
                        ? scheme.primaryContainer
                        : surfaces.sheet,
                    borderRadius: BorderRadius.circular(QingluanRadius.xs),
                    border: Border.all(
                      color: diff.staged
                          ? scheme.primary.withValues(alpha: 0.35)
                          : surfaces.border,
                    ),
                  ),
                  child: Text(
                    diff.staged ? l10n.gitAreaStaged : l10n.gitAreaWorktree,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: diff.staged
                          ? scheme.onPrimaryContainer
                          : surfaces.inkSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '+${diff.additions}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: QingluanFonts.mono,
                    fontFamilyFallback: QingluanFonts.monoFallback,
                    color: surfaces.diffAddInk,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '-${diff.deletions}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: QingluanFonts.mono,
                    fontFamilyFallback: QingluanFonts.monoFallback,
                    color: surfaces.diffDelInk,
                  ),
                ),
                if (diff.diff.isNotEmpty)
                  IconButton(
                    iconSize: 13,
                    tooltip: l10n.gitCopyDiff,
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(24),
                      maximumSize: const Size.square(24),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.standard,
                      foregroundColor: surfaces.inkMuted,
                    ),
                    icon: const Icon(LucideIcons.copy),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: diff.diff));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(l10n.copied)));
                    },
                  ),
              ],
            ),
          ),
          if (lines.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                l10n.gitDiffEmpty,
                style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: IntrinsicWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _buildLines(lines, surfaces).toList(),
                    ),
                  ),
                ),
              ),
            ),
          if (diff.truncated)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: surfaces.subtle,
                border: Border(top: BorderSide(color: surfaces.border)),
              ),
              child: Text(
                l10n.gitDiffTruncated,
                style: TextStyle(fontSize: 11, color: surfaces.inkMuted),
              ),
            ),
        ],
      ),
    );
  }

  static List<String> _splitLines(String raw) {
    if (raw.isEmpty) return const [];
    final lines = raw.split('\n');
    if (lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();
    return lines;
  }

  Iterable<Widget> _buildLines(
    List<String> lines,
    QingluanSurfaceColors surfaces,
  ) sync* {
    var inHunk = false;
    for (final line in lines) {
      if (line.startsWith('diff --')) inHunk = false;
      final isHunkHeader = line.startsWith('@@');
      if (isHunkHeader) inHunk = true;
      final added = inHunk && !isHunkHeader && line.startsWith('+');
      final removed = inHunk && !isHunkHeader && line.startsWith('-');
      final bg = isHunkHeader
          ? surfaces.subtle
          : (added
                ? surfaces.diffAddBg
                : (removed ? surfaces.diffDelBg : Colors.transparent));
      final fg = isHunkHeader
          ? surfaces.inkMuted
          : (added
                ? surfaces.diffAddInk
                : (removed ? surfaces.diffDelInk : surfaces.inkSecondary));
      yield Container(
        color: bg,
        padding: EdgeInsets.symmetric(
          horizontal: 10,
          vertical: isHunkHeader ? 2 : 0.5,
        ),
        child: SelectableText(
          line,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.5,
            fontFamily: QingluanFonts.mono,
            fontFamilyFallback: QingluanFonts.monoFallback,
            color: fg,
          ),
        ),
      );
    }
  }
}
