import 'package:material_ui/material_ui.dart';

import 'surface_colors.dart';
import 'tokens.dart';

export 'surface_colors.dart';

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
    secondary: isDark ? const Color(0xFF9FB0B5) : const Color(0xFF516166),
    onSecondary: isDark ? const Color(0xFF18282D) : Colors.white,
    secondaryContainer: isDark
        ? const Color(0xFF242C2F)
        : const Color(0xFFE7ECEE),
    onSecondaryContainer: isDark
        ? const Color(0xFFD7E2E5)
        : const Color(0xFF1C292D),
    tertiary: isDark ? const Color(0xFFE5B968) : const Color(0xFF9A6B16),
    onTertiary: isDark ? const Color(0xFF372400) : Colors.white,
    tertiaryContainer: isDark
        ? const Color(0xFF332712)
        : const Color(0xFFFBF1DC),
    onTertiaryContainer: isDark
        ? const Color(0xFFF5DCA8)
        : const Color(0xFF4C3304),
    error: isDark ? const Color(0xFFF08A84) : const Color(0xFFB92B27),
    onError: isDark ? const Color(0xFF410B0B) : Colors.white,
    errorContainer: isDark ? const Color(0xFF391B1A) : const Color(0xFFFCEAEA),
    onErrorContainer: isDark
        ? const Color(0xFFFCD5D2)
        : const Color(0xFF5C1210),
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
    textTheme: _buildTextTheme(brightness, chatFontSize),
    extensions: [surfaces],
  );
}

/// 排版：桌面紧凑阶梯，正文两级跟随用户的对话字号设置。
TextTheme _buildTextTheme(Brightness brightness, double chatFontSize) {
  final base = ThemeData(brightness: brightness).textTheme;
  final sans = TextStyle(
    fontFamily: QingluanFonts.sans,
    fontFamilyFallback: QingluanFonts.sansFallback,
  );
  return base.copyWith(
    titleLarge: base.titleLarge
        ?.merge(sans)
        .copyWith(fontSize: 20, fontWeight: FontWeight.w600, height: 1.3),
    titleMedium: base.titleMedium
        ?.merge(sans)
        .copyWith(fontSize: 15, fontWeight: FontWeight.w600, height: 1.4),
    titleSmall: base.titleSmall
        ?.merge(sans)
        .copyWith(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.4),
    bodyLarge: base.bodyLarge?.merge(sans).copyWith(fontSize: 15, height: 1.5),
    bodyMedium: base.bodyMedium
        ?.merge(sans)
        .copyWith(fontSize: chatFontSize, height: 1.5),
    bodySmall: base.bodySmall
        ?.merge(sans)
        .copyWith(fontSize: chatFontSize - 1.5, height: 1.4),
    labelLarge: base.labelLarge
        ?.merge(sans)
        .copyWith(fontSize: 13, fontWeight: FontWeight.w500, height: 1.4),
    labelMedium: base.labelMedium
        ?.merge(sans)
        .copyWith(fontSize: 12, fontWeight: FontWeight.w500, height: 1.4),
    labelSmall: base.labelSmall
        ?.merge(sans)
        .copyWith(fontSize: 11, height: 1.4),
  );
}
