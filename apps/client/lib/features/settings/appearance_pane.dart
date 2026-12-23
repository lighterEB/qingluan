import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_content.dart';

class AppearancePane extends ConsumerWidget {
  const AppearancePane({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final prefs = ref.watch(appearanceProvider);
    final save = ref.read(appearanceProvider.notifier).update;
    Widget sizePicker(bool code) {
      final base = code ? 13.0 : 14.0;
      return SizedBox(
        width: 130,
        child: QingluanSelect<double>(
          inline: true,
          value: code ? prefs.codeFontSize : prefs.chatFontSize,
          options: [
            QingluanSelectOption(value: base - 1, label: l.settingsSmall),
            QingluanSelectOption(value: base, label: l.settingsRegular),
            QingluanSelectOption(value: base + 1, label: l.settingsLarge),
          ],
          onChanged: (v) => save(
            code
                ? prefs.copyWith(codeFontSize: v)
                : prefs.copyWith(chatFontSize: v),
          ),
        ),
      );
    }

    return SettingsContent(
      title: l.settingsAppearance,
      description: l.appearanceDescription,
      children: [
        SettingsGroup(
          title: l.themeModeLabel,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                spacing: 16,
                children: [
                  for (final (mode, label) in [
                    (ThemeMode.light, l.themeLight),
                    (ThemeMode.dark, l.themeDark),
                    (ThemeMode.system, l.themeSystem),
                  ])
                    Expanded(
                      child: _Preview(
                        mode: mode,
                        label: label,
                        selected: prefs.themeMode == mode,
                        onTap: () => save(prefs.copyWith(themeMode: mode)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: l.settingsInterface,
          children: [
            SettingSwitch(
              title: l.compactModeLabel,
              hint: l.compactModeDesc,
              value: prefs.compactMode,
              onChanged: (v) => save(prefs.copyWith(compactMode: v)),
            ),
          ],
        ),
        SettingsGroup(
          title: l.settingsChat,
          children: [
            SettingRow(
              title: l.fontSizeLabel,
              hint: l.fontSizeDesc,
              control: sizePicker(false),
            ),
            SettingRow(title: l.settingsCodeSize, control: sizePicker(true)),
            SettingSwitch(
              title: l.settingsCodeWrap,
              value: prefs.wrapCode,
              onChanged: (v) => save(prefs.copyWith(wrapCode: v)),
            ),
            SettingSwitch(
              title: l.settingsTime,
              value: prefs.showTime,
              onChanged: (v) => save(prefs.copyWith(showTime: v)),
            ),
            SettingSwitch(
              title: l.settingsShowRuler,
              hint: l.settingsRulerHint,
              value: prefs.showRuler,
              onChanged: (v) => save(prefs.copyWith(showRuler: v)),
            ),
          ],
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.mode,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final ThemeMode mode;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        child: Column(
          children: [
            Container(
              height: 116,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(QingluanRadius.lg),
                border: Border.all(
                  width: selected ? 2 : 1,
                  color: selected ? scheme.primary : context.surfaces.border,
                ),
              ),
              padding: const EdgeInsets.all(3),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(QingluanRadius.sm),
                child: CustomPaint(
                  painter: _Miniature(mode),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: selected ? scheme.primary : context.surfaces.ink,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Miniature extends CustomPainter {
  const _Miniature(this.mode);
  final ThemeMode mode;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    void sample(QingluanSurfaceColors colors) {
      void block(
        double x,
        double y,
        double width,
        double height,
        Color color, {
        bool outline = false,
      }) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * x, h * y, w * width, height),
            const Radius.circular(4),
          ),
          Paint()
            ..color = color
            ..style = outline ? PaintingStyle.stroke : PaintingStyle.fill,
        );
      }

      canvas.drawRect(Offset.zero & size, Paint()..color = colors.sheet);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w * .26, h),
        Paint()..color = colors.chrome,
      );
      for (var i = 0; i < 3; i++) {
        block(
          .04,
          .16 + i * .12,
          .18,
          4,
          i == 1 ? colors.success : colors.borderStrong,
        );
      }
      block(.63, .18, .3, 12, colors.borderStrong);
      block(.33, .39, .6, 4, colors.borderStrong);
      block(.33, .51, .37, 4, colors.borderStrong);
      block(.33, .69, .6, 22, colors.borderStrong, outline: true);
    }

    sample(
      mode == ThemeMode.dark
          ? QingluanSurfaceColors.dark
          : QingluanSurfaceColors.light,
    );
    if (mode == ThemeMode.system) {
      canvas.save();
      canvas.clipPath(
        Path()
          ..moveTo(w * .56, 0)
          ..lineTo(w, 0)
          ..lineTo(w, h)
          ..lineTo(w * .44, h)
          ..close(),
      );
      sample(QingluanSurfaceColors.dark);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Miniature oldDelegate) => mode != oldDelegate.mode;
}
