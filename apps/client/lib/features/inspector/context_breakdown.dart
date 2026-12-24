import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'context_treemap_layout.dart';
import 'inspector_models.dart';

String formatCompactTokens(int n) {
  if (n.abs() < 1000) return '$n';
  final m = n.abs() >= 1000000;
  final x = n / (m ? 1000000 : 1000);
  return '${x.toStringAsFixed(x.abs() < 10 ? 1 : 0)}${m ? 'M' : 'k'}';
}

String formatContextPercent(double p) =>
    p < 0.1 ? '<0.1%' : '${p.toStringAsFixed(p < 1 ? 1 : 0)}%';
({String label, IconData icon, Color color}) contextCategoryStyle(
  String id,
  AppLocalizations l,
  ColorScheme c,
  QingluanSurfaceColors s,
) => switch (id) {
  'terminal' => (
    label: l.contextCategoryTerminal,
    icon: LucideIcons.terminal,
    color: s.success,
  ),
  'thinking' => (
    label: l.contextCategoryThinking,
    icon: LucideIcons.brain,
    color: c.tertiary,
  ),
  'messages' => (
    label: l.contextCategoryMessages,
    icon: LucideIcons.messageSquare,
    color: c.primary,
  ),
  'files' => (
    label: l.contextCategoryFiles,
    icon: LucideIcons.folderOpen,
    color: c.inversePrimary,
  ),
  'tools' => (
    label: l.contextCategoryTools,
    icon: LucideIcons.wrench,
    color: c.primary,
  ),
  'system' => (
    label: l.contextCategorySystem,
    icon: LucideIcons.settings,
    color: c.secondary,
  ),
  'skills' => (
    label: l.settingsSkills,
    icon: LucideIcons.scrollText,
    color: c.tertiary,
  ),
  'mcp' => (label: 'MCP', icon: LucideIcons.plug, color: c.secondary),
  'notices' => (
    label: l.contextNotices,
    icon: LucideIcons.info,
    color: s.inkMuted,
  ),
  'code' => (label: 'Code Mode', icon: LucideIcons.code, color: c.primary),
  'otherTools' => (
    label: l.toolActionGeneric,
    icon: LucideIcons.wrench,
    color: c.secondary,
  ),
  _ => (
    label: l.contextCategoryUnclassified,
    icon: LucideIcons.ellipsis,
    color: s.inkMuted,
  ),
};

class ContextSegmentedBar extends StatelessWidget {
  const ContextSegmentedBar({
    super.key,
    required this.items,
    required this.usedTokens,
    required this.windowTokens,
    required this.fallbackColor,
    required this.selection,
    required this.compactAt,
  });
  final List<SessionContextBreakdownItem> items;
  final int? usedTokens, windowTokens;
  final Color fallbackColor;
  final CategorySelection selection;
  final int? compactAt;
  @override
  Widget build(BuildContext context) {
    final remaining = (windowTokens ?? 0) - (usedTokens ?? 0);
    final bar = ClipRRect(
      key: const Key('context_usage_progress'),
      borderRadius: BorderRadius.circular(2),
      child: SizedBox(
        height: 5,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final i in items)
              Expanded(
                flex: i.tokens,
                child: ColoredBox(
                  color:
                      contextCategoryStyle(
                        i.id,
                        AppLocalizations.of(context)!,
                        Theme.of(context).colorScheme,
                        context.surfaces,
                      ).color.withValues(
                        alpha:
                            selection.focus.isEmpty ||
                                selection.focus.contains(i.id)
                            ? 1
                            : 0.22,
                      ),
                ),
              ),
            if (items.isEmpty && (usedTokens ?? 0) > 0)
              Expanded(
                flex: usedTokens!,
                child: ColoredBox(color: fallbackColor),
              ),
            if (remaining > 0)
              Expanded(
                flex: remaining,
                child: ColoredBox(color: context.surfaces.border),
              ),
          ],
        ),
      ),
    );
    if (compactAt == null || windowTokens == null || windowTokens! <= 0) {
      return bar;
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        bar,
        Align(
          alignment: Alignment(2 * compactAt! / windowTokens! - 1, 0),
          child: Tooltip(
            message: AppLocalizations.of(context)!.contextCompactAt(compactAt!),
            child: Container(
              width: 2,
              height: 11,
              color: context.surfaces.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}

typedef CategorySelection = ({
  Set<String> focus,
  Set<String> showAll,
  ValueChanged<String> onMore,
  Set<String> expanded,
  ValueChanged<List<SessionContextBreakdownItem>> onSelect,
  ValueChanged<Set<String>> onHover,
});

class ContextBreakdownBlocks extends StatelessWidget {
  const ContextBreakdownBlocks({
    super.key,
    required this.items,
    required this.total,
    required this.selection,
  });
  final CategorySelection selection;
  final List<SessionContextBreakdownItem> items;
  final int total;
  @override
  Widget build(BuildContext context) => SizedBox(
    key: const Key('context_breakdown_blocks'),
    height: 112,
    child: LayoutBuilder(
      builder: (context, bounds) {
        final tiles = <Widget>[];
        layoutContextMap(items, total, bounds.biggest, (list, box) {
          tiles.add(
            Positioned.fromRect(
              rect: box,
              child: InkWell(
                onHover: (active) => selection.onHover(
                  active ? list.map((i) => i.id).toSet() : const {},
                ),
                onTap: list.length > 1 || list.first.canOpen
                    ? () => selection.onSelect(list)
                    : null,
                child: Opacity(
                  opacity:
                      selection.focus.isEmpty ||
                          list.any((i) => selection.focus.contains(i.id))
                      ? 1
                      : 0.52,
                  child: _Tile(
                    items: list,
                    total: total,
                    highlighted: list.any(
                      (i) => selection.focus.contains(i.id),
                    ),
                  ),
                ),
              ),
            ),
          );
        });
        return Stack(children: tiles);
      },
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.items,
    required this.total,
    required this.highlighted,
  });
  final bool highlighted;
  final List<SessionContextBreakdownItem> items;
  final int total;
  @override
  Widget build(BuildContext context) {
    final s = context.surfaces;
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final styles = items
        .map((i) => contextCategoryStyle(i.id, l, scheme, s))
        .toList();
    final style = styles.first;
    final label = items.indexed
        .map(
          (e) =>
              '${styles[e.$1].label} · ${e.$2.tokens} Token · ${formatContextPercent(e.$2.tokens / total * 100)}',
        )
        .join('\n');
    final multi = items.length > 1;
    final color = multi ? s.inkMuted : style.color;
    return Tooltip(
      message: label,
      child: Container(
        margin: const EdgeInsets.all(1),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: color.withValues(alpha: highlighted ? 0.29 : 0.13),
          border: Border.all(
            color: highlighted ? color : color.withValues(alpha: 0.28),
          ),
          borderRadius: BorderRadius.circular(5),
        ),
        child: LayoutBuilder(
          builder: (context, b) {
            if (multi) {
              return CustomPaint(
                painter: _Hatch(s.borderStrong),
                child: Center(
                  child: Icon(
                    LucideIcons.ellipsis,
                    size: 12,
                    color: s.inkMuted,
                  ),
                ),
              );
            }
            if (b.maxWidth < 64 || b.maxHeight < 32) {
              return b.biggest.shortestSide < 16
                  ? const SizedBox.expand()
                  : Center(
                      child: Icon(style.icon, size: 13, color: s.inkSecondary),
                    );
            }
            return Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(style.icon, size: 13, color: s.inkSecondary),
                          const SizedBox(width: 4),
                          Text(
                            style.label,
                            style: TextStyle(
                              fontSize: 12,
                              color: s.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (b.maxHeight >= 56)
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(
                          TextSpan(
                            text: formatContextPercent(
                              items.first.tokens / total * 100,
                            ),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: s.ink,
                            ),
                            children: [
                              if (b.maxWidth >= 95)
                                TextSpan(
                                  text:
                                      '  ${formatCompactTokens(items.first.tokens)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: s.inkMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Hatch extends CustomPainter {
  const _Hatch(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (double x = -size.height; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_Hatch oldDelegate) => oldDelegate.color != color;
}
