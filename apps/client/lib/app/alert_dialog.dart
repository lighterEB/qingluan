import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// 标题和正文内边距不能通过 DialogThemeData 配置。
/// 保留官方 AlertDialog 的语义、焦点、滚动与操作区布局。
class QingluanAlertDialog extends StatelessWidget {
  const QingluanAlertDialog({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
    this.icon,
    this.scrollable = false,
  });

  final Widget title;
  final Widget content;
  final List<Widget> actions;
  final Widget? icon;
  final bool scrollable;

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: icon,
    iconPadding: const EdgeInsets.fromLTRB(18, QingluanSpacing.lg, 18, 4),
    title: title,
    titlePadding: EdgeInsets.fromLTRB(
      18,
      icon == null ? QingluanSpacing.lg : 0,
      18,
      0,
    ),
    content: content,
    contentPadding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
    actions: actions,
    scrollable: scrollable,
  );
}
