# 设计交付资产索引（Handoff）

本目录是设计规范系统 P0→P2 的**可执行交付资产**。配套规范见 [../design-system.md](../design-system.md)，
配套可视化查阅页见 [../prototypes/qingluan-design-system.html](../prototypes/qingluan-design-system.html)。
令牌与排版的正式定义见 `design-system.md` 第 2 节，Flutter 实现在 `apps/client/lib/app/{tokens,surface_colors,theme}.dart`；
早期令牌草案（`design_tokens.dart` 与两份 `tokens_patch.md`）已归档至 `docs/archive/design/`。

## 资产清单

| 优先级 | 文件 | 用途 | 状态 |
| --- | --- | --- | --- |
| P0 | `icons/`（7 个 SVG） | I4 核心功能图标资产 | 已绘制并验证 |
| P0 | `icon-mapping.md` | 42 种图标替换映射与依赖选型 | 草案 |
| P1 | `component-specs.md` | 输入区、状态语义、发射台精确规格 | 草案 |
| P2 | `design-qa-checklist.md` | 设计验收清单 | 草案 |
| 设置工作台 | [Settings 2.0 评审说明](settings-v2.md) · [交互原型](../prototypes/qingluan-settings-v2.html) | 四组导航、偏好设置、对象管理与编辑流程 | 待评审，非正式客户端 |
| 模型服务 | [服务商配置方案](provider-config-ux.md) | 目录、详情、能力来源和[交互原型](../prototypes/qingluan-provider-config-draft.html) | 部分实现 |
| 验收记录 | `desktop-visual-acceptance.md` | 2026-12-08 桌面视觉与核心链路复验记录 | 历史证据 |

## 历史落地记录（v5.9 对照）

1. **P0 视觉语言统一**：令牌集中化 → I4 图标替换。**已完成**：
   - `app/tokens.dart`、`theme.dart` L2 补全与排版；`flutter_svg` + 7 个 SVG 资产。
   - `lucide_icons_flutter ^4.0.5` 全量替换 78 处通用图标，零残留 Material Icons。
   - 37 处散落圆角收敛到 `QingluanRadius`；`QingluanSurfaceColors` 拆出 `surface_colors.dart`。
2. **P1 核心体验还原**：**已完成**：
   - 状态芯片补图标与状态色、输入区双层边框 + `QingluanElevation.composer` / `composerDark`。
   - 5 处 InkWell 接入 hover/pressed 令牌。
   - 发射台按 v5.9 重做：品牌头 + 3 条快捷提示（点击填入草稿并同步输入框），非仅核对。
3. **P2 体验层**：**部分完成**：
   - 已接入 56px 渐变淡出层（`timelineAwayFromBottomProvider`）+ `QingluanMotion` 动效。
   - 待定：backdrop-blur（性能实测后决定）、阴影层级进一步铺开、无障碍终审。

## 交付说明

- v5.9 原型和设计系统第 8.1 节用于历史对照。现行数值见[视觉设计系统](../design-system.md)与 Flutter 主题实现。
- 令牌正式实现位于 `apps/client/lib/app/tokens.dart`、`surface_colors.dart` 与 `theme.dart`；7 个 SVG 已通过结构校验与渲染预览；
  落地后 `dart format`、`flutter analyze`、26 项测试（含新增发射台交互测试）通过。
- 最新构建、实窗口与交互验证记录见[开发进度](../progress.md)。
- 后续采用资产时同步有效规范，按[验收清单](design-qa-checklist.md)记录实测版本、日期与结果，不覆盖历史结论。
