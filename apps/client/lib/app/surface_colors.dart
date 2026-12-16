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
    chrome: Color(0xFFF6F6F7),
    sheet: Color(0xFFFFFFFF),
    subtle: Color(0xFFF4F5F7),
    raised: Color(0xFFFFFFFF),
    hover: Color(0x0D18181B),
    pressed: Color(0x1618181B),
    selected: Color(0xFFE6F2F4),
    border: Color(0xFFE6E6EA),
    borderSubtle: Color(0xFFEFEFF2),
    borderStrong: Color(0xFFD1D5DB),
    ink: Color(0xFF18181B),
    inkSecondary: Color(0xFF52525B),
    inkMuted: Color(0xFF71717A),
    inkDisabled: Color(0xFFA1A1AA),
    codeBg: Color(0xFFF7F8FA),
    success: Color(0xFF16804A),
    successContainer: Color(0xFFE5F4EC),
    onSuccessContainer: Color(0xFF0B3D26),
    diffAddBg: Color(0x1A16804A),
    diffAddInk: Color(0xFF0F5936),
    diffDelBg: Color(0x1AC2384A),
    diffDelInk: Color(0xFF8E1E2B),
    scrim: Color(0x470F172A),
  );

  static const dark = QingluanSurfaceColors(
    chrome: Color(0xFF111113),
    sheet: Color(0xFF18181B),
    subtle: Color(0xFF1F1F23),
    raised: Color(0xFF232329),
    hover: Color(0x10F4F4F5),
    pressed: Color(0x1AF4F4F5),
    selected: Color(0xFF1D3236),
    border: Color(0xFF27272E),
    borderSubtle: Color(0xFF222228),
    borderStrong: Color(0xFF3A3A44),
    ink: Color(0xFFF4F4F5),
    inkSecondary: Color(0xFFC4C4CC),
    inkMuted: Color(0xFF9393A0),
    inkDisabled: Color(0xFF636370),
    codeBg: Color(0xFF141418),
    success: Color(0xFF4AC988),
    successContainer: Color(0xFF143225),
    onSuccessContainer: Color(0xFFBCECD6),
    diffAddBg: Color(0x214AC988),
    diffAddInk: Color(0xFF82DBB1),
    diffDelBg: Color(0x21EF7385),
    diffDelInk: Color(0xFFF5A3AF),
    scrim: Color(0x8F000000),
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
