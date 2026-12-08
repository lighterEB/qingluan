import 'package:material_ui/material_ui.dart';

import '../../app/surface_colors.dart';
import '../../app/tokens.dart';

/// 统一设置工作台内的按钮、开关、搜索框、下拉框与筛选控件视觉密度（对齐 v5.9 桌面紧凑基准）。
ThemeData buildSettingsTheme(ThemeData base, QingluanSurfaceColors surfaces) {
  final scheme = base.colorScheme;
  final smShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(QingluanRadius.sm),
  );
  OutlineInputBorder fieldBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(QingluanRadius.sm),
    borderSide: BorderSide(color: color),
  );

  TextStyle sans(double size, Color color, {FontWeight? weight}) =>
      (base.textTheme.bodyMedium ?? const TextStyle()).copyWith(
        fontSize: size,
        color: color,
        fontWeight: weight,
        fontFamily: QingluanFonts.sans,
        fontFamilyFallback: QingluanFonts.sansFallback,
      );

  final inputTheme = InputDecorationTheme(
    isDense: true,
    filled: true,
    fillColor: surfaces.sheet,
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    constraints: const BoxConstraints(minHeight: 34),
    hintStyle: sans(12.5, surfaces.inkMuted),
    labelStyle: sans(12.5, surfaces.inkSecondary),
    floatingLabelStyle: sans(11.5, scheme.primary),
    prefixIconColor: surfaces.inkMuted,
    suffixIconColor: surfaces.inkMuted,
    prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
    suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
    border: fieldBorder(surfaces.border),
    enabledBorder: fieldBorder(surfaces.border),
    focusedBorder: fieldBorder(scheme.primary),
    disabledBorder: fieldBorder(surfaces.borderSubtle),
    errorBorder: fieldBorder(scheme.error),
    focusedErrorBorder: fieldBorder(scheme.error),
  );

  final dropdownInputTheme = inputTheme.copyWith(
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
    constraints: const BoxConstraints(minHeight: 36, maxHeight: 36),
  );

  final labelStyle = sans(12.5, surfaces.ink, weight: FontWeight.w500);

  return base.copyWith(
    inputDecorationTheme: inputTheme,
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: sans(13, surfaces.ink),
      inputDecorationTheme: dropdownInputTheme,
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(surfaces.raised),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStatePropertyAll(BorderSide(color: surfaces.border)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(QingluanRadius.lg),
          ),
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: smShape,
        textStyle: labelStyle,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: smShape,
        side: BorderSide(color: surfaces.borderStrong),
        foregroundColor: surfaces.ink,
        textStyle: labelStyle,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 30),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: smShape,
        textStyle: labelStyle,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 32)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        textStyle: WidgetStatePropertyAll(labelStyle),
        shape: WidgetStatePropertyAll(smShape),
        side: WidgetStatePropertyAll(BorderSide(color: surfaces.borderStrong)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? surfaces.selected
              : surfaces.sheet,
        ),
        foregroundColor: WidgetStatePropertyAll(surfaces.ink),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: smShape,
      side: BorderSide(color: surfaces.borderStrong),
      backgroundColor: surfaces.sheet,
      selectedColor: surfaces.selected,
      checkmarkColor: surfaces.ink,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      labelStyle: sans(12.5, surfaces.ink),
    ),
    switchTheme: SwitchThemeData(
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      trackOutlineWidth: const WidgetStatePropertyAll(1),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.transparent;
        return surfaces.borderStrong;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return surfaces.borderSubtle;
        }
        return states.contains(WidgetState.selected)
            ? scheme.primary
            : surfaces.selected;
      }),
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return surfaces.inkDisabled;
        return states.contains(WidgetState.selected)
            ? scheme.onPrimary
            : surfaces.inkMuted;
      }),
    ),
  );
}
