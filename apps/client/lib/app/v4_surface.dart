import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'tokens.dart';

export 'v4_controls.dart';

/// v4 原型统一页面舞台：左侧可滚动主内容 + 右侧 344px 常驻上下文抽屉（窄窗自动折叠至下方）。
class V4TwoColumnStage extends StatelessWidget {
  const V4TwoColumnStage({
    super.key,
    required this.main,
    this.drawer,
    this.drawerWidth = 344,
    this.narrowBreakpoint = 860,
    this.padding = const EdgeInsets.fromLTRB(28, 22, 28, 32),
  });

  final Widget main;
  final Widget? drawer;
  final double drawerWidth;
  final double narrowBreakpoint;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    if (drawer == null) {
      return SizedBox.expand(
        child: SingleChildScrollView(
          padding: padding,
          child: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: main,
            ),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= narrowBreakpoint;
        if (!wide) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                main,
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: surfaces.subtle,
                    borderRadius: BorderRadius.circular(QingluanRadius.xl),
                    border: Border.all(color: surfaces.border),
                  ),
                  child: drawer,
                ),
              ],
            ),
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(padding: padding, child: main),
            ),
            Container(
              width: drawerWidth,
              decoration: BoxDecoration(
                color: surfaces.sheet,
                border: Border(left: BorderSide(color: surfaces.border)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                child: drawer,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// v4 设置页顶栏标题 + 右侧主次操作。
class V4PageHeader extends StatelessWidget {
  const V4PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontSize: 19, fontWeight: FontWeight.w600),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: surfaces.inkMuted,
                    height: 1.45,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (actions.isNotEmpty) ...[
          const SizedBox(width: 12),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ],
    );
  }
}

/// v4 下划线切换标签栏。
class V4TabsLine extends StatelessWidget {
  const V4TabsLine({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: surfaces.border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Padding(
                padding: EdgeInsets.only(right: i + 1 < tabs.length ? 18 : 0),
                child: InkWell(
                  onTap: () => onSelected(i),
                  borderRadius: BorderRadius.circular(QingluanRadius.xs),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(2, 8, 2, 9),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: i == selectedIndex
                              ? scheme.primary
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: Text(
                      tabs[i],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: i == selectedIndex
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: i == selectedIndex
                            ? scheme.primary
                            : surfaces.inkMuted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// v4 可选中卡片容器（统一 12px 圆角与选中态主色描边）。
class V4SurfaceCard extends StatelessWidget {
  const V4SurfaceCard({
    super.key,
    required this.child,
    this.selected = false,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.backgroundColor,
  });

  final Widget child;
  final bool selected;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final borderColor = selected ? scheme.primary : surfaces.border;
    final card = Material(
      color: backgroundColor ?? surfaces.sheet,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: borderColor, width: selected ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              hoverColor: surfaces.hover,
              child: Padding(padding: padding, child: child),
            ),
    );
    if (!selected) return card;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.14),
            blurRadius: 0,
            spreadRadius: 2,
          ),
        ],
      ),
      child: card,
    );
  }
}

/// v4 扁平分组列表容器与单行条目。
class V4FlatList extends StatelessWidget {
  const V4FlatList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: surfaces.border,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class V4FlatRow extends StatelessWidget {
  const V4FlatRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: surfaces.ink,
                  ),
                  child: title,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  DefaultTextStyle.merge(
                    style: TextStyle(
                      fontSize: 11.8,
                      color: surfaces.inkMuted,
                      height: 1.4,
                    ),
                    child: subtitle!,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
  }
}
