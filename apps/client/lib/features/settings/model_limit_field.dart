import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';

/// 保留目录或手填的精确 Token 数，仅在用户选择预设后改写。
class ModelLimitField extends StatelessWidget {
  const ModelLimitField({
    super.key,
    required this.controller,
    required this.enabled,
    this.output = false,
  });
  final TextEditingController controller;
  final bool enabled;
  final bool output;
  static const _windows = [
    32000,
    64000,
    128000,
    200000,
    256000,
    400000,
    512000,
    1000000,
  ];
  static const _outputs = [4096, 8192, 16384, 32768, 65536, 131072];
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = output ? l10n.maxTokensLabel : l10n.contextWindowLabel;
    return TextField(
      key: ObjectKey(controller),
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: PopupMenuButton<int>(
          tooltip: l10n.chooseModelLimit(label),
          enabled: enabled,
          icon: const Icon(LucideIcons.chevronDown, size: 16),
          onSelected: (value) => controller.text = '$value',
          itemBuilder: (_) => [
            for (final limit in output ? _outputs : _windows)
              PopupMenuItem(value: limit, child: Text('$limit')),
          ],
        ),
      ),
    );
  }
}
