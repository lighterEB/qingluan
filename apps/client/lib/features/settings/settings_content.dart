import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';

/// 标题与正文共用内容列。短窗仍保留固定标题，只有设置项滚动。
class SettingsContent extends StatelessWidget {
  const SettingsContent({
    super.key,
    required this.title,
    this.description,
    this.action,
    required this.children,
  });
  final String title;
  final String? description;
  final Widget? action;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 1080;
    final short = size.height <= 720;
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: narrow ? 20 : 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 916),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.only(top: short ? 14 : 26, bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          if (description != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              description!,
                              style: TextStyle(
                                fontSize: 13,
                                color: context.surfaces.inkSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    ?action,
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.only(top: short ? 14 : 26, bottom: 36),
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      bottom: MediaQuery.sizeOf(context).height <= 720 ? 20 : 26,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 11),
        V4FlatList(children: children),
      ],
    ),
  );
}

class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.title,
    this.hint,
    required this.control,
  });
  final String title;
  final String? hint;
  final Widget control;
  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.sizeOf(context).width < 1080 ? 16.0 : 20.0;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: hint == null ? 52 : 64),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: inset, vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: hint == null ? 13.5 : 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (hint != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      hint!,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.surfaces.inkMuted,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            control,
          ],
        ),
      ),
    );
  }
}

class SettingSwitch extends StatelessWidget {
  const SettingSwitch({
    super.key,
    required this.title,
    this.hint,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String? hint;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      borderRadius: BorderRadius.circular(QingluanRadius.md),
      child: SettingRow(
        title: title,
        hint: hint,
        control: SizedBox(
          width: 36,
          height: 32,
          child: Transform.scale(
            scale: .66,
            child: OverflowBox(
              maxWidth: 54,
              maxHeight: 36,
              child: Switch(value: value, onChanged: onChanged),
            ),
          ),
        ),
      ),
    ),
  );
}
