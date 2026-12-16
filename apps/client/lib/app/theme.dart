import 'package:material_ui/material_ui.dart';

import 'component_theme.dart';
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
    seedColor: const Color(0xFF0A7380),
    brightness: brightness,
  );
  final scheme = baseScheme.copyWith(
    primary: isDark ? const Color(0xFF34B6C6) : const Color(0xFF0A7380),
    onPrimary: isDark ? const Color(0xFF072226) : Colors.white,
    primaryContainer: isDark
        ? const Color(0xFF15373C)
        : const Color(0xFFE3F2F4),
    onPrimaryContainer: isDark
        ? const Color(0xFFB3EEF5)
        : const Color(0xFF073B42),
    secondary: isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B),
    onSecondary: isDark ? const Color(0xFF18181B) : Colors.white,
    secondaryContainer: isDark
        ? const Color(0xFF27272E)
        : const Color(0xFFEFEFF2),
    onSecondaryContainer: isDark
        ? const Color(0xFFE4E4E7)
        : const Color(0xFF27272A),
    tertiary: isDark ? const Color(0xFFE6AE52) : const Color(0xFFB86E10),
    onTertiary: isDark ? const Color(0xFF332200) : Colors.white,
    tertiaryContainer: isDark
        ? const Color(0xFF342712)
        : const Color(0xFFFCF2E1),
    onTertiaryContainer: isDark
        ? const Color(0xFFF5DCA8)
        : const Color(0xFF523406),
    error: isDark ? const Color(0xFFEF7385) : const Color(0xFFC2384A),
    onError: isDark ? const Color(0xFF410B13) : Colors.white,
    errorContainer: isDark ? const Color(0xFF3B1B21) : const Color(0xFFFDECEF),
    onErrorContainer: isDark
        ? const Color(0xFFFCD5DC)
        : const Color(0xFF64121F),
    surface: surfaces.sheet,
    onSurface: surfaces.ink,
    surfaceContainerLowest: surfaces.chrome,
    surfaceContainerLow: surfaces.subtle,
    surfaceContainer: surfaces.subtle,
    surfaceContainerHigh: surfaces.selected,
    outline: surfaces.borderStrong,
    outlineVariant: surfaces.border,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: surfaces.chrome,
    visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
    dividerColor: surfaces.border,
    textTheme: _buildTextTheme(brightness, chatFontSize),
    extensions: [surfaces],
  );
  return buildQingluanComponentTheme(base, surfaces);
}

/// 排版：桌面紧凑阶梯，正文两级跟随用户的对话字号设置。
TextTheme _buildTextTheme(Brightness brightness, double chatFontSize) {
  final base = ThemeData(brightness: brightness).textTheme.apply(
    fontFamily: QingluanFonts.sans,
    fontFamilyFallback: QingluanFonts.sansFallback,
  );
  return base.copyWith(
    titleLarge: base.titleLarge?.copyWith(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    titleMedium: base.titleMedium?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      height: 1.4,
    ),
    titleSmall: base.titleSmall?.copyWith(
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
      height: 1.4,
    ),
    bodyLarge: base.bodyLarge?.copyWith(fontSize: 15, height: 1.5),
    bodyMedium: base.bodyMedium?.copyWith(fontSize: chatFontSize, height: 1.5),
    bodySmall: base.bodySmall?.copyWith(
      fontSize: chatFontSize - 1.5,
      height: 1.4,
    ),
    labelLarge: base.labelLarge?.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.4,
    ),
    labelMedium: base.labelMedium?.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 1.4,
    ),
    labelSmall: base.labelSmall?.copyWith(fontSize: 11, height: 1.4),
  );
}
