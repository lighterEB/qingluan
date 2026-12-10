import 'package:material_ui/material_ui.dart';

const settingsContentMaxWidth = 720.0;
const conversationContentMaxWidth = 760.0;

double conversationContentInset(double stageWidth) =>
    stageWidth <= conversationContentMaxWidth
    ? QingluanSpacing.lg
    : QingluanSpacing.xxl;

/// 派生样式令牌：间距、圆角、阴影、动效。
///
/// 颜色由 ColorScheme 与 QingluanSurfaceColors 管理，本文件只放与主题无关的
/// 稳定视觉常量，供组件引用，避免各页面散落字面量。数值取自 v5.9 原型。
abstract final class QingluanSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
}

/// 圆角：五档 + 三处语义特例。
abstract final class QingluanRadius {
  static const double xs = 4;
  static const double sm = 6;
  static const double md = 8;
  static const double lg = 10;
  static const double xl = 12;

  static const double input = 22;
  static const double bubble = 16;
}

/// 阴影：仅用于真实抬升层，一般面板层级用描边表达。
abstract final class QingluanElevation {
  static const List<BoxShadow> sm = [
    BoxShadow(offset: Offset(0, 2), blurRadius: 6, color: Color(0x140F191C)),
  ];

  static const List<BoxShadow> md = [
    BoxShadow(offset: Offset(0, 6), blurRadius: 20, color: Color(0x1F0F191C)),
    BoxShadow(offset: Offset(0, 1), blurRadius: 4, color: Color(0x0F0F191C)),
  ];

  static const List<BoxShadow> mdDark = [
    BoxShadow(offset: Offset(0, 8), blurRadius: 24, color: Color(0x70000000)),
    BoxShadow(offset: Offset(0, 2), blurRadius: 6, color: Color(0x47000000)),
  ];

  /// 悬浮输入区专属阴影：对齐 v5.9 原型（柔和外圈过渡环 + 克制低透明度投影）。
  static const List<BoxShadow> composer = [
    BoxShadow(
      offset: Offset.zero,
      blurRadius: 0,
      spreadRadius: 3,
      color: Color(0x59E1E6E8),
    ),
    BoxShadow(
      offset: Offset(0, 6),
      blurRadius: 18,
      spreadRadius: -2,
      color: Color(0x120F191C),
    ),
  ];

  static const List<BoxShadow> composerDark = [
    BoxShadow(
      offset: Offset.zero,
      blurRadius: 0,
      spreadRadius: 3,
      color: Color(0x66273033),
    ),
    BoxShadow(
      offset: Offset(0, 8),
      blurRadius: 22,
      spreadRadius: -2,
      color: Color(0x3D000000),
    ),
  ];

  static const List<BoxShadow> popover = [
    BoxShadow(offset: Offset(0, 4), blurRadius: 16, color: Color(0x1A0F191C)),
    BoxShadow(offset: Offset(0, 1), blurRadius: 3, color: Color(0x0F0F191C)),
  ];

  static const List<BoxShadow> dialog = [
    BoxShadow(offset: Offset(0, 12), blurRadius: 32, color: Color(0x290F191C)),
    BoxShadow(offset: Offset(0, 2), blurRadius: 6, color: Color(0x140F191C)),
  ];
}

/// 动效：两档时长与统一缓动曲线。
abstract final class QingluanMotion {
  static const Duration fast = Duration(milliseconds: 110);
  static const Duration standard = Duration(milliseconds: 160);
  static const Duration startup = Duration(milliseconds: 650);
  static const Curve easing = Cubic(0.2, 0, 0, 1);
}

/// 字体栈。Flutter 的 fontFamily 不接受逗号分隔列表，回退字体用 fontFamilyFallback。
abstract final class QingluanFonts {
  static const String sans = 'PingFang SC';
  static const List<String> sansFallback = [
    'Noto Sans CJK SC',
    'Microsoft YaHei UI',
    'Segoe UI',
  ];

  static const String mono = 'JetBrains Mono';
  static const List<String> monoFallback = [
    'Cascadia Code',
    'SF Mono',
    'Noto Sans Mono',
    sans,
    ...sansFallback,
    'monospace',
  ];
}
