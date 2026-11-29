import 'package:material_ui/material_ui.dart';

@immutable
class QingluanSurfaceColors extends ThemeExtension<QingluanSurfaceColors> {
  const QingluanSurfaceColors({
    required this.chrome,
    required this.sheet,
    required this.subtle,
    required this.raised,
    required this.hover,
    required this.pressed,
    required this.selected,
    required this.border,
    required this.borderSubtle,
    required this.borderStrong,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.inkDisabled,
    required this.codeBg,
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.diffAddBg,
    required this.diffAddInk,
    required this.diffDelBg,
    required this.diffDelInk,
    required this.scrim,
  });

  final Color chrome;
  final Color sheet;
  final Color subtle;
  final Color raised;
  final Color hover;
  final Color pressed;
  final Color selected;
  final Color border;
  final Color borderSubtle;
  final Color borderStrong;
  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;
  final Color inkDisabled;
  final Color codeBg;
  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color diffAddBg;
  final Color diffAddInk;
  final Color diffDelBg;
  final Color diffDelInk;
  final Color scrim;

  static const light = QingluanSurfaceColors(
    chrome: Color(0xFFEFF2F3),
    sheet: Color(0xFFFFFFFF),
    subtle: Color(0xFFF6F8F9),
    raised: Color(0xFFFFFFFF),
    hover: Color(0x0D121C1F),
    pressed: Color(0x17121C1F),
    selected: Color(0xFFE4EAEC),
    border: Color(0xFFE1E6E8),
    borderSubtle: Color(0xFFECEFF0),
    borderStrong: Color(0xFFC8D1D4),
    ink: Color(0xFF161D1F),
    inkSecondary: Color(0xFF4B575B),
    inkMuted: Color(0xFF6C787C),
    inkDisabled: Color(0xFF9EA8AC),
    codeBg: Color(0xFFF4F6F7),
    success: Color(0xFF157347),
    successContainer: Color(0xFFE5F4EC),
    onSuccessContainer: Color(0xFF0B3D26),
    diffAddBg: Color(0x1A157347),
    diffAddInk: Color(0xFF0F5936),
    diffDelBg: Color(0x1AB92B27),
    diffDelInk: Color(0xFF8E1E1B),
    scrim: Color(0x5210191C),
  );

  static const dark = QingluanSurfaceColors(
    chrome: Color(0xFF111517),
    sheet: Color(0xFF171C1E),
    subtle: Color(0xFF1D2326),
    raised: Color(0xFF21282B),
    hover: Color(0x0FE6EEF0),
    pressed: Color(0x1AE6EEF0),
    selected: Color(0xFF242D30),
    border: Color(0xFF273033),
    borderSubtle: Color(0xFF20282B),
    borderStrong: Color(0xFF374347),
    ink: Color(0xFFE3EAEB),
    inkSecondary: Color(0xFFA6B3B7),
    inkMuted: Color(0xFF7C898E),
    inkDisabled: Color(0xFF556166),
    codeBg: Color(0xFF121719),
    success: Color(0xFF5AC493),
    successContainer: Color(0xFF143225),
    onSuccessContainer: Color(0xFFBCECD6),
    diffAddBg: Color(0x215AC493),
    diffAddInk: Color(0xFF82DBB1),
    diffDelBg: Color(0x21F08A84),
    diffDelInk: Color(0xFFF5A39E),
    scrim: Color(0x8A000000),
  );

  @override
  QingluanSurfaceColors copyWith({
    Color? chrome,
    Color? sheet,
    Color? subtle,
    Color? raised,
    Color? hover,
    Color? pressed,
    Color? selected,
    Color? border,
    Color? borderSubtle,
    Color? borderStrong,
    Color? ink,
    Color? inkSecondary,
    Color? inkMuted,
    Color? inkDisabled,
    Color? codeBg,
    Color? success,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? diffAddBg,
    Color? diffAddInk,
    Color? diffDelBg,
    Color? diffDelInk,
    Color? scrim,
  }) {
    return QingluanSurfaceColors(
      chrome: chrome ?? this.chrome,
      sheet: sheet ?? this.sheet,
      subtle: subtle ?? this.subtle,
      raised: raised ?? this.raised,
      hover: hover ?? this.hover,
      pressed: pressed ?? this.pressed,
      selected: selected ?? this.selected,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      inkDisabled: inkDisabled ?? this.inkDisabled,
      codeBg: codeBg ?? this.codeBg,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      diffAddBg: diffAddBg ?? this.diffAddBg,
      diffAddInk: diffAddInk ?? this.diffAddInk,
      diffDelBg: diffDelBg ?? this.diffDelBg,
      diffDelInk: diffDelInk ?? this.diffDelInk,
      scrim: scrim ?? this.scrim,
    );
  }

  @override
  QingluanSurfaceColors lerp(QingluanSurfaceColors? other, double t) {
    if (other is! QingluanSurfaceColors) return this;
    return QingluanSurfaceColors(
      chrome: Color.lerp(chrome, other.chrome, t)!,
      sheet: Color.lerp(sheet, other.sheet, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      hover: Color.lerp(hover, other.hover, t)!,
      pressed: Color.lerp(pressed, other.pressed, t)!,
      selected: Color.lerp(selected, other.selected, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      inkDisabled: Color.lerp(inkDisabled, other.inkDisabled, t)!,
      codeBg: Color.lerp(codeBg, other.codeBg, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccessContainer: Color.lerp(
        onSuccessContainer,
        other.onSuccessContainer,
        t,
      )!,
      diffAddBg: Color.lerp(diffAddBg, other.diffAddBg, t)!,
      diffAddInk: Color.lerp(diffAddInk, other.diffAddInk, t)!,
      diffDelBg: Color.lerp(diffDelBg, other.diffDelBg, t)!,
      diffDelInk: Color.lerp(diffDelInk, other.diffDelInk, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
    );
  }
}
