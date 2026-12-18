# 设计交付资产索引（Handoff）

本目录是设计规范系统 P0→P2 的**可执行交付资产**。配套规范见 [../design-system.md](../design-system.md)，
配套可视化查阅页见 [../prototypes/qingluan-design-system.html](../prototypes/qingluan-design-system.html)。

## 资产清单

| 优先级 | 文件 | 用途 | 状态 |
| --- | --- | --- | --- |
| P0 | `design_tokens.dart` | L3 令牌 Dart 定义（间距/圆角/阴影/动效） | 草案，待工程评审 |
| P0 | `surface_tokens_patch.md` | L2 缺失 7 项令牌补全说明 | 草案 |
| P0 | `typography_tokens_patch.md` | 字体栈 + 9 级排版映射 | 草案 |
| P0 | `icons/`（7 个 SVG） | I4 核心功能图标资产 | 已绘制并验证 |
| P0 | `icon-mapping.md` | 42 种图标替换映射与依赖选型 | 草案 |
| P1 | `component-specs.md` | 输入区、状态语义、发射台精确规格 | 草案 |
| P2 | `design-qa-checklist.md` | 设计验收清单 | 草案 |
| P2 | `provider-config-ux.md` | 模型服务商配置体验重构提案（目录页、详情页、连接向导、品牌图标） | 提案，待评审 |

## 落地顺序与进度

1. **P0 视觉语言统一**：令牌集中化 → I4 图标替换。**已完成**：
   - `app/tokens.dart`、`theme.dart` L2 补全与排版；`flutter_svg` + 7 个 SVG 资产。
   - `lucide_icons_flutter ^4.0.5` 全量替换 78 处通用图标，零残留 Material Icons。
   - 37 处散落圆角收敛到 `QingluanRadius`；`QingluanSurfaceColors` 拆出 `surface_colors.dart`。
2. **P1 核心体验还原**：**已完成**：
   - 状态芯片补图标与状态色、输入区双层边框 + `QingluanElevation.md`。
   - 5 处 InkWell 接入 hover/pressed 令牌。
   - 发射台按 v5.9 重做：品牌头 + 3 条快捷提示（点击填入草稿并同步输入框），非仅核对。
3. **P2 体验层**：**部分完成**：
   - 已接入 56px 渐变淡出层（`timelineAwayFromBottomProvider`）+ `QingluanMotion` 动效。
   - 待定：backdrop-blur（性能实测后决定）、阴影层级进一步铺开、无障碍终审。

## 交付说明

- 所有数值取自已封版的 v5.9 原型与现有 `theme.dart`，不臆造令牌。
- 令牌及图标在 Flutter 中的实际采用情况见 `design-system.md` 第 8.1 节。
- `design_tokens.dart` 已通过 `dart format` 校验；7 个 SVG 已通过结构校验与渲染预览；
  落地后 `dart format`、`flutter analyze`、26 项测试（含新增发射台交互测试）通过。
- 最新构建、实窗口与交互验证记录见[开发进度](../progress.md)。
- 后续采用剩余资产时，回到 `design-system.md` 第 8.1 节标记差距已消除并注明版本日期；
  验收依据来自 `design-qa-checklist.md`。

## 模型服务商配置提案

- `provider-config-ux.md` 为提案文档，配套原型
  `../prototypes/qingluan-provider-config-draft.html`（示例数据，不连接真实服务）。
- 原型的品牌图标内联在 `../prototypes/provider-icons.js`，来源
  `@lobehub/icons-static-svg` 1.107.0（MIT）。
- 提案尚未进入 Flutter 与 Runtime 实现，实现前需先确认提案第 9 节的决策点。
