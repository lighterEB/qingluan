import 'package:material_ui/material_ui.dart';

@immutable
class QingluanSurfaceColors extends ThemeExtension<QingluanSurfaceColors> {
  const QingluanSurfaceColors({
    required this.chrome,
    required this.sheet,
    required this.subtle,
    required this.selected,
    required this.border,
    required this.borderStrong,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.codeBg,
    required this.success,
    required this.successContainer,
    required this.diffAddBg,
    required this.diffAddInk,
    required this.diffDelBg,
    required this.diffDelInk,
  });

  final Color chrome;
  final Color sheet;
  final Color subtle;
  final Color selected;
  final Color border;
  final Color borderStrong;
  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;
  final Color codeBg;
  final Color success;
  final Color successContainer;
  final Color diffAddBg;
  final Color diffAddInk;
  final Color diffDelBg;
  final Color diffDelInk;

  static const light = QingluanSurfaceColors(
    chrome: Color(0xFFEFF2F3),
    sheet: Color(0xFFFFFFFF),
    subtle: Color(0xFFF6F8F9),
    selected: Color(0xFFE4EAEC),
    border: Color(0xFFE1E6E8),
    borderStrong: Color(0xFFC8D1D4),
    ink: Color(0xFF161D1F),
    inkSecondary: Color(0xFF4B575B),
    inkMuted: Color(0xFF6C787C),
    codeBg: Color(0xFFF4F6F7),
    success: Color(0xFF157347),
    successContainer: Color(0xFFE5F4EC),
    diffAddBg: Color(0x1A157347),
    diffAddInk: Color(0xFF0F5936),
    diffDelBg: Color(0x1AB92B27),
    diffDelInk: Color(0xFF8E1E1B),
  );

  static const dark = QingluanSurfaceColors(
    chrome: Color(0xFF111517),
    sheet: Color(0xFF171C1E),
    subtle: Color(0xFF1D2326),
    selected: Color(0xFF242D30),
    border: Color(0xFF273033),
    borderStrong: Color(0xFF374347),
    ink: Color(0xFFE3EAEB),
    inkSecondary: Color(0xFFA6B3B7),
    inkMuted: Color(0xFF7C898E),
    codeBg: Color(0xFF121719),
    success: Color(0xFF5AC493),
    successContainer: Color(0xFF143225),
    diffAddBg: Color(0x215AC493),
    diffAddInk: Color(0xFF82DBB1),
    diffDelBg: Color(0x21F08A84),
    diffDelInk: Color(0xFFF5A39E),
  );

  @override
  QingluanSurfaceColors copyWith({
    Color? chrome,
    Color? sheet,
    Color? subtle,
    Color? selected,
    Color? border,
    Color? borderStrong,
    Color? ink,
    Color? inkSecondary,
    Color? inkMuted,
    Color? codeBg,
    Color? success,
    Color? successContainer,
    Color? diffAddBg,
    Color? diffAddInk,
    Color? diffDelBg,
    Color? diffDelInk,
  }) {
    return QingluanSurfaceColors(
      chrome: chrome ?? this.chrome,
      sheet: sheet ?? this.sheet,
      subtle: subtle ?? this.subtle,
      selected: selected ?? this.selected,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      codeBg: codeBg ?? this.codeBg,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      diffAddBg: diffAddBg ?? this.diffAddBg,
      diffAddInk: diffAddInk ?? this.diffAddInk,
      diffDelBg: diffDelBg ?? this.diffDelBg,
      diffDelInk: diffDelInk ?? this.diffDelInk,
    );
  }

  @override
  QingluanSurfaceColors lerp(QingluanSurfaceColors? other, double t) {
    if (other is! QingluanSurfaceColors) return this;
    return QingluanSurfaceColors(
      chrome: Color.lerp(chrome, other.chrome, t)!,
      sheet: Color.lerp(sheet, other.sheet, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      selected: Color.lerp(selected, other.selected, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      codeBg: Color.lerp(codeBg, other.codeBg, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      diffAddBg: Color.lerp(diffAddBg, other.diffAddBg, t)!,
      diffAddInk: Color.lerp(diffAddInk, other.diffAddInk, t)!,
      diffDelBg: Color.lerp(diffDelBg, other.diffDelBg, t)!,
      diffDelInk: Color.lerp(diffDelInk, other.diffDelInk, t)!,
    );
  }
}

extension QingluanThemeX on BuildContext {
  QingluanSurfaceColors get surfaces =>
      Theme.of(this).extension<QingluanSurfaceColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? QingluanSurfaceColors.dark
          : QingluanSurfaceColors.light);
}

ThemeData buildQingluanTheme(
  Brightness brightness, {
  bool compact = false,
  double chatFontSize = 14.0,
}) {
  final isDark = brightness == Brightness.dark;
  final surfaces = isDark
      ? QingluanSurfaceColors.dark
      : QingluanSurfaceColors.light;
  final baseScheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF087F8C),
    brightness: brightness,
  );
  final scheme = baseScheme.copyWith(
    primary: isDark ? const Color(0xFF45CEDF) : const Color(0xFF066C78),
    onPrimary: isDark ? const Color(0xFF06282E) : Colors.white,
    primaryContainer: isDark
        ? const Color(0xFF133B42)
        : const Color(0xFFDFF1F3),
    onPrimaryContainer: isDark
        ? const Color(0xFFAEEFF7)
        : const Color(0xFF063940),
    surface: surfaces.sheet,
    onSurface: surfaces.ink,
    surfaceContainerLowest: surfaces.chrome,
    surfaceContainerLow: surfaces.subtle,
    surfaceContainer: surfaces.subtle,
    surfaceContainerHigh: surfaces.selected,
    outline: surfaces.borderStrong,
    outlineVariant: surfaces.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: surfaces.chrome,
    visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
    dividerColor: surfaces.border,
    textTheme: ThemeData(brightness: brightness).textTheme.copyWith(
      bodyMedium: TextStyle(fontSize: chatFontSize, height: 1.5),
      bodySmall: TextStyle(fontSize: chatFontSize - 1.5, height: 1.4),
    ),
    extensions: [surfaces],
  );
}
