import 'package:material_ui/material_ui.dart';

import 'surface_colors.dart';
import 'tokens.dart';

/// 通用组件共享桌面视觉基线；业务组件仅覆盖具有独立语义的样式。
ThemeData buildQingluanComponentTheme(
  ThemeData base,
  QingluanSurfaceColors surfaces,
) {
  final input = _inputTheme(base, surfaces);
  final menu = _menuStyle(base, surfaces);
  final controls = _controlTheme(base, surfaces);
  return controls.copyWith(
    inputDecorationTheme: input,
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: _sans(base, 13, surfaces.ink),
      inputDecorationTheme: input.copyWith(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        constraints: const BoxConstraints(minHeight: 36),
      ),
      menuStyle: menu,
    ),
    menuTheme: MenuThemeData(style: menu),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 30)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: QingluanSpacing.sm, vertical: 5),
        ),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: WidgetStatePropertyAll(_shape(QingluanRadius.xs)),
        textStyle: WidgetStatePropertyAll(_sans(base, 12.5, surfaces.ink)),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? surfaces.inkDisabled
              : surfaces.ink,
        ),
        overlayColor: _overlay(base, surfaces),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surfaces.raised,
      shape: _shape(QingluanRadius.md, surfaces.borderStrong),
      menuPadding: const EdgeInsets.all(QingluanSpacing.xs),
      elevation: 4,
      shadowColor: _shadow(base, QingluanElevation.popover),
      surfaceTintColor: Colors.transparent,
      textStyle: _sans(base, 12.5, surfaces.ink),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surfaces.raised,
      shape: _shape(QingluanRadius.lg, surfaces.borderStrong),
      surfaceTintColor: Colors.transparent,
      shadowColor: _shadow(base, QingluanElevation.dialog),
      elevation: 12,
      barrierColor: surfaces.scrim,
      insetPadding: const EdgeInsets.all(QingluanSpacing.lg),
      titleTextStyle: _sans(base, 15, surfaces.ink, weight: FontWeight.w600),
      contentTextStyle: _sans(base, 13, surfaces.ink),
      actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: surfaces.ink,
        borderRadius: BorderRadius.circular(QingluanRadius.xs),
      ),
      textStyle: _sans(base, 12, surfaces.sheet),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      waitDuration: const Duration(milliseconds: 450),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: surfaces.ink,
      contentTextStyle: _sans(base, 12.5, surfaces.sheet),
      actionTextColor: surfaces.sheet,
      behavior: SnackBarBehavior.floating,
      shape: _shape(QingluanRadius.md),
      elevation: 4,
    ),
    scrollbarTheme: ScrollbarThemeData(
      radius: const Radius.circular(QingluanRadius.xs),
      thickness: const WidgetStatePropertyAll(6),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.hovered)
            ? surfaces.inkMuted
            : surfaces.borderStrong,
      ),
    ),
  );
}

TextStyle _sans(
  ThemeData base,
  double size,
  Color color, {
  FontWeight? weight,
}) => (base.textTheme.bodyMedium ?? const TextStyle()).copyWith(
  fontSize: size,
  color: color,
  fontWeight: weight,
  fontFamily: QingluanFonts.sans,
  fontFamilyFallback: QingluanFonts.sansFallback,
);

RoundedRectangleBorder _shape(double radius, [Color? border]) =>
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: border == null ? BorderSide.none : BorderSide(color: border),
    );

Color _shadow(ThemeData base, List<BoxShadow> shadows) =>
    base.brightness == Brightness.dark
    ? Colors.black.withValues(alpha: .56)
    : shadows.first.color;

WidgetStateProperty<Color?> _overlay(
  ThemeData base,
  QingluanSurfaceColors surfaces,
) => WidgetStateProperty.resolveWith((states) {
  if (states.contains(WidgetState.disabled)) return Colors.transparent;
  if (states.contains(WidgetState.pressed)) return surfaces.pressed;
  if (states.contains(WidgetState.focused)) {
    return base.colorScheme.primary.withValues(alpha: .16);
  }
  if (states.contains(WidgetState.hovered)) return surfaces.hover;
  return Colors.transparent;
});

MenuStyle _menuStyle(ThemeData base, QingluanSurfaceColors surfaces) =>
    MenuStyle(
      backgroundColor: WidgetStatePropertyAll(surfaces.raised),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      shadowColor: WidgetStatePropertyAll(
        _shadow(base, QingluanElevation.popover),
      ),
      elevation: const WidgetStatePropertyAll(4),
      padding: const WidgetStatePropertyAll(EdgeInsets.all(QingluanSpacing.xs)),
      shape: WidgetStatePropertyAll(_shape(QingluanRadius.md)),
      side: WidgetStatePropertyAll(BorderSide(color: surfaces.borderStrong)),
      visualDensity: VisualDensity.standard,
    );

InputDecorationTheme _inputTheme(
  ThemeData base,
  QingluanSurfaceColors surfaces,
) {
  final scheme = base.colorScheme;
  OutlineInputBorder fieldBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(QingluanRadius.sm),
    borderSide: BorderSide(color: color),
  );
  return InputDecorationTheme(
    isDense: true,
    filled: false,
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    constraints: const BoxConstraints(minHeight: 36),
    hintStyle: _sans(base, 12.5, surfaces.inkMuted),
    labelStyle: _sans(base, 12.5, surfaces.inkSecondary),
    floatingLabelStyle: _sans(base, 11.5, scheme.primary),
    prefixIconColor: surfaces.inkMuted,
    suffixIconColor: surfaces.inkMuted,
    prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
    suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
    border: fieldBorder(surfaces.borderStrong),
    enabledBorder: fieldBorder(surfaces.borderStrong),
    focusedBorder: fieldBorder(scheme.primary),
    disabledBorder: fieldBorder(surfaces.border),
    errorBorder: fieldBorder(scheme.error),
    focusedErrorBorder: fieldBorder(scheme.error),
  );
}

ThemeData _controlTheme(ThemeData base, QingluanSurfaceColors surfaces) {
  final scheme = base.colorScheme;
  final smShape = _shape(QingluanRadius.sm);
  final labelStyle = _sans(base, 12.5, surfaces.ink, weight: FontWeight.w500);
  return base.copyWith(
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
      ).copyWith(overlayColor: _overlay(base, surfaces)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 30),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: smShape,
        textStyle: labelStyle,
      ).copyWith(overlayColor: _overlay(base, surfaces)),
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
      labelStyle: _sans(base, 12.5, surfaces.ink),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: _shape(QingluanRadius.xs),
      side: BorderSide(color: surfaces.borderStrong),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        shape: smShape,
        foregroundColor: surfaces.inkMuted,
        minimumSize: const Size(32, 32),
        padding: const EdgeInsets.all(4),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ).copyWith(overlayColor: _overlay(base, surfaces)),
    ),
    switchTheme: _switchTheme(scheme, surfaces),
  );
}

SwitchThemeData _switchTheme(
  ColorScheme scheme,
  QingluanSurfaceColors surfaces,
) {
  return SwitchThemeData(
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
  );
}
