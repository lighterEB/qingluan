import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';

/// 仅在松开滑块或键盘完成一次调整时提交，避免拖动时反复写设置。
class ThinkingSlider extends StatefulWidget {
  const ThinkingSlider({
    super.key,
    required this.levels,
    required this.value,
    required this.onSelected,
  });
  final List<String> levels;
  final String value;
  final ValueChanged<String>? onSelected;
  @override
  State<ThinkingSlider> createState() => _ThinkingSliderState();
}

class _ThinkingSliderState extends State<ThinkingSlider> {
  double? _preview;
  @override
  Widget build(BuildContext context) {
    final levels = widget.levels;
    final l10n = AppLocalizations.of(context)!;
    final last = levels.length - 1;
    final index = (_preview?.round() ?? levels.indexOf(widget.value)).clamp(
      0,
      last,
    );
    String label(double value) =>
        thinkingLevelLabel(l10n, levels[value.round()]);
    final value = index.toDouble();
    return Row(
      children: [
        Expanded(
          child: Slider(
            value: value,
            max: last.toDouble(),
            divisions: last,
            label: label(value),
            semanticFormatterCallback: label,
            onChanged: widget.onSelected == null
                ? null
                : (v) => setState(() => _preview = v),
            onChangeEnd: (v) {
              setState(() => _preview = null);
              final next = levels[v.round()];
              if (next != widget.value) widget.onSelected?.call(next);
            },
          ),
        ),
        Text(label(value), style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
