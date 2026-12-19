// 已归档：本草案已被 docs/design-system.md 与 apps/client/lib/app/tokens.dart 的正式实现取代，有效内容已合并；请勿按本文件修改代码。
// 青鸾 L3 派生样式令牌（交付草案，待工程评审后并入 apps/client/lib/app/）
//
// 用途：把散落在各页面的圆角、阴影、动效、间距字面量收敛为具名常量。
// 来源：docs/design-system.md 第 2.4～2.7 节，数值取自 v5.9 封版原型。
// 约束：仅表达稳定视觉含义，不引入主题框架；颜色仍由 ColorScheme / ThemeExtension 管理。
//
// 落地建议：拆为 app/tokens/ 下按职责命名的文件（spacing.dart / radius.dart /
// elevation.dart / motion.dart / typography.dart），由主题或组件直接引用，
// 不建立无实际职责的 barrel 文件。本文件仅作集中查阅交付。

import 'package:flutter/material.dart';

/// 间距阶梯：以 4px 为基准的整数序列。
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

/// 圆角令牌：五档 + 三处语义特例。
abstract final class QingluanRadius {
  static const double xs = 4; // 状态芯片、小标记
  static const double sm = 6; // 按钮、侧栏会话项、搜索框
  static const double md = 8; // 工具卡、代码块、思考区、横幅
  static const double lg = 10; // 菜单、弹出层
  static const double xl = 12; // 对话框、大面板

  // 语义特例：仅此三处允许脱离五档阶梯。
  static const double input = 22; // 悬浮输入框
  static const double bubble = 16; // 用户消息气泡
  static const double chip = 4; // 状态芯片（等同 xs，语义命名）
}

/// 阴影令牌：仅用于真实抬升层，一般面板层级用描边表达。
abstract final class QingluanElevation {
  static const List<BoxShadow> sm = [
    BoxShadow(offset: Offset(0, 2), blurRadius: 6, color: Color(0x140F191C)),
  ];
  static const List<BoxShadow> md = [
    BoxShadow(offset: Offset(0, 6), blurRadius: 20, color: Color(0x1F0F191C)),
    BoxShadow(offset: Offset(0, 1), blurRadius: 4, color: Color(0x0F0F191C)),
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

/// 动效令牌：两档时长与统一缓动曲线。
abstract final class QingluanMotion {
  static const Duration fast = Duration(milliseconds: 110);
  static const Duration standard = Duration(milliseconds: 160);
  static const Curve easing = Cubic(0.2, 0, 0, 1);
}
