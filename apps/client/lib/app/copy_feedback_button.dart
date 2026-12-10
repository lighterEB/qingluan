import 'dart:async';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import 'theme.dart';

const _defaultFeedbackDuration = Duration(milliseconds: 1500);

/// 执行瞬态操作后就地切换为对勾状态的图标按钮，替代打断式 SnackBar 提示。
class ActionFeedbackIconButton extends StatefulWidget {
  const ActionFeedbackIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.doneTooltip,
    required this.onTrigger,
    this.iconSize = 14,
    this.color,
    this.style,
    this.visualDensity,
    this.duration = _defaultFeedbackDuration,
  });

  final IconData icon;
  final String tooltip;
  final String doneTooltip;
  final FutureOr<bool> Function() onTrigger;
  final double iconSize;
  final Color? color;
  final ButtonStyle? style;
  final VisualDensity? visualDensity;
  final Duration duration;

  @override
  State<ActionFeedbackIconButton> createState() =>
      _ActionFeedbackIconButtonState();
}

class _ActionFeedbackIconButtonState extends State<ActionFeedbackIconButton> {
  Timer? _resetTimer;
  bool _done = false;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _handlePressed() async {
    final ok = await widget.onTrigger();
    if (!mounted || !ok) return;
    _resetTimer?.cancel();
    setState(() => _done = true);
    _resetTimer = Timer(widget.duration, () {
      if (mounted) setState(() => _done = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return IconButton(
      iconSize: widget.iconSize,
      style: widget.style,
      visualDensity: widget.visualDensity,
      tooltip: _done ? widget.doneTooltip : widget.tooltip,
      icon: Icon(
        _done ? LucideIcons.check : widget.icon,
        color: _done ? surfaces.success : widget.color,
      ),
      onPressed: () => unawaited(_handlePressed()),
    );
  }
}

/// 写入系统剪贴板并在原按钮就地展示短暂对勾状态的复制按钮。
class CopyFeedbackButton extends StatelessWidget {
  const CopyFeedbackButton({
    super.key,
    required this.textProvider,
    required this.tooltip,
    this.copiedTooltip,
    this.iconSize = 14,
    this.color,
    this.style,
    this.visualDensity,
  });

  final String Function() textProvider;
  final String tooltip;
  final String? copiedTooltip;
  final double iconSize;
  final Color? color;
  final ButtonStyle? style;
  final VisualDensity? visualDensity;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ActionFeedbackIconButton(
      icon: LucideIcons.copy,
      tooltip: tooltip,
      doneTooltip: copiedTooltip ?? l10n.copied,
      iconSize: iconSize,
      color: color,
      style: style,
      visualDensity: visualDensity,
      onTrigger: () async {
        try {
          await Clipboard.setData(ClipboardData(text: textProvider()));
          return true;
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(l10n.copyFailed)));
          }
          return false;
        }
      },
    );
  }
}
