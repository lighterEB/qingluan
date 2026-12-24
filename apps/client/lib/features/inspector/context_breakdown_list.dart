import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'context_breakdown.dart';
import 'context_records.dart';

import 'inspector_models.dart';

class ContextBreakdownGroupList extends StatelessWidget {
  const ContextBreakdownGroupList({
    super.key,
    required this.title,
    required this.selection,
    required this.sessionId,

    required this.items,
    required this.total,
  });

  final CategorySelection selection;
  final String sessionId;

  final String title;
  final List<SessionContextBreakdownItem> items;
  final int total;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final sorted = [...items]..sort((a, b) => b.tokens.compareTo(a.tokens));
    if (sorted.isEmpty) return const SizedBox.shrink();
    final groupTotal = sorted.fold<int>(0, (sum, item) => sum + item.tokens);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: surfaces.inkSecondary,
                ),
              ),
            ),
            Text(
              formatCompactTokens(groupTotal),
              style: TextStyle(fontSize: 10.5, color: surfaces.inkMuted),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: surfaces.subtle.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(QingluanRadius.md),
            border: Border.all(color: surfaces.borderSubtle),
          ),
          child: Column(
            children: [
              for (final item in sorted) ...[
                if (item != sorted.first)
                  Divider(height: 1, color: surfaces.borderSubtle),
                Column(
                  key: ValueKey(item.id),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      expanded: item.canOpen
                          ? selection.expanded.length == 1 &&
                                selection.expanded.contains(item.id)
                          : null,
                      child: InkWell(
                        key: ValueKey('context_row_${item.id}'),
                        onHover: (active) =>
                            selection.onHover(active ? {item.id} : const {}),
                        onTap: item.canOpen
                            ? () => selection.onSelect([item])
                            : null,
                        child: ColoredBox(
                          color: selection.focus.contains(item.id)
                              ? surfaces.selected
                              : Colors.transparent,
                          child: Opacity(
                            opacity:
                                selection.focus.isEmpty ||
                                    selection.focus.contains(item.id)
                                ? 1
                                : 0.65,
                            child: _BreakdownListRow(item: item, total: total),
                          ),
                        ),
                      ),
                    ),
                    if (item.canOpen &&
                        selection.expanded.length == 1 &&
                        selection.expanded.contains(item.id))
                      ContextRecords(
                        sessionId: sessionId,
                        showAll: selection.showAll.contains(item.id),
                        onMore: () => selection.onMore(item.id),
                        item: item,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _BreakdownListRow extends StatelessWidget {
  const _BreakdownListRow({required this.item, required this.total});

  final SessionContextBreakdownItem item;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final style = contextCategoryStyle(item.id, l10n, scheme, surfaces);
    final ratio = total > 0 ? (item.tokens / total).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      child: Row(
        children: [
          Icon(style.icon, size: 13, color: style.color),
          const SizedBox(width: 6),
          SizedBox(
            width: 60,
            child: Text(
              style.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: surfaces.ink),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: surfaces.borderSubtle),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: ratio,
                        heightFactor: 1,
                        child: ColoredBox(color: style.color),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 48,
            child: Text(
              formatCompactTokens(item.tokens),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                fontFamily: QingluanFonts.mono,
                fontFamilyFallback: QingluanFonts.monoFallback,
                color: surfaces.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            child: Text(
              total == 0 ? '—' : formatContextPercent(ratio * 100),
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 10.5, color: surfaces.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}
