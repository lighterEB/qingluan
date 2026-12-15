import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';

class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, required this.value, required this.onChanged});

  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (final (mode, label, icon) in [
          (ThemeMode.light, l10n.themeLight, LucideIcons.sun),
          (ThemeMode.dark, l10n.themeDark, LucideIcons.moon),
          (ThemeMode.system, l10n.themeSystem, LucideIcons.monitor),
        ]) ...[
          if (mode != ThemeMode.light) const SizedBox(width: 14),
          Expanded(
            child: Semantics(
              selected: mode == value,
              inMutuallyExclusiveGroup: true,
              button: true,
              child: Material(
                color: context.surfaces.sheet,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(QingluanRadius.lg),
                  side: BorderSide(
                    color: mode == value
                        ? scheme.primary
                        : context.surfaces.borderStrong,
                    width: mode == value ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onChanged(mode),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            QingluanRadius.sm,
                          ),
                          child: SizedBox(
                            height: 84,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _Preview(
                                  mode == ThemeMode.dark
                                      ? QingluanSurfaceColors.dark
                                      : QingluanSurfaceColors.light,
                                ),
                                if (mode == ThemeMode.system)
                                  const ClipRect(
                                    clipper: _RightHalf(),
                                    child: _Preview(QingluanSurfaceColors.dark),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              icon,
                              size: 16,
                              color: mode == value
                                  ? scheme.primary
                                  : context.surfaces.inkSecondary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                label,
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                            ),
                            if (mode == value)
                              Icon(
                                LucideIcons.circleCheck,
                                size: 16,
                                color: scheme.primary,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RightHalf extends CustomClipper<Rect> {
  const _RightHalf();
  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(size.width / 2, 0, size.width / 2, size.height);
  @override
  bool shouldReclip(_RightHalf oldClipper) => false;
}

class _Preview extends StatelessWidget {
  const _Preview(this.colors);
  final QingluanSurfaceColors colors;

  @override
  Widget build(BuildContext context) {
    Widget line(double width, Color color, {double height = 4}) =>
        FractionallySizedBox(
          widthFactor: width,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(QingluanRadius.xs),
            ),
          ),
        );
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: ColoredBox(
            color: colors.chrome,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 7,
                children: [
                  line(.58, colors.inkSecondary),
                  line(1, colors.borderStrong, height: 9),
                  line(.82, colors.inkMuted),
                  line(.6, colors.inkMuted),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          flex: 7,
          child: ColoredBox(
            color: colors.subtle,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: line(.48, colors.selected, height: 13),
                  ),
                  const SizedBox(height: 10),
                  line(.85, colors.inkSecondary),
                  const SizedBox(height: 5),
                  line(.55, colors.inkMuted),
                  const Spacer(),
                  line(1, colors.border, height: 12),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
