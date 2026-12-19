> 已归档：本草案已被 [设计规范系统](../../design-system.md) 第 2.2 节与 `apps/client/lib/app/surface_colors.dart` 的正式实现取代，有效约束已合并；请勿按本文旧字段名或色值修改代码。

# L2 表面令牌补全说明（交付草案）

## 背景

当前 `apps/client/lib/app/theme.dart` 的 `QingluanSurfaceColors` 有 16 项，
原型 v5.9 的 L2 令牌共 23 项。缺 7 项，需补全后工程才能停止在各页面写死对应值。

## 需新增的字段

在 `QingluanSurfaceColors` 的构造函数、字段、`copyWith`、`lerp`、
`light` / `dark` 常量中同步加入以下 7 项：

| 字段 | 类型 | 浅色值 | 深色值 | 用途 |
| --- | --- | --- | --- | --- |
| `surfaceHover` | Color | `rgba(18,28,31,.05)` = `0x0D121C1F` | `rgba(230,238,240,.06)` = `0x0FE6EEF0` | 悬停叠加 |
| `surfacePressed` | Color | `rgba(18,28,31,.09)` = `0x17121C1F` | `rgba(230,238,240,.10)` = `0x1AE6EEF0` | 按压叠加 |
| `surfaceRaised` | Color | `#FFFFFF` | `#21282B` | 菜单/浮层抬升表面 |
| `inkDisabled` | Color | `#9EA8AC` | `#556166` | 禁用文字 |
| `borderSubtle` | Color | `#ECEFF0` | `#20282B` | 轻描边/分隔线 |
| `scrim` | Color | `rgba(16,25,28,.32)` = `0x5210191C` | `rgba(0,0,0,.54)` = `0x8A000000` | 模态遮罩 |
| `onSuccessContainer` | Color | `#0B3D26` | `#BCECD6` | 完成容器上文字（现用 scheme.tertiary 近似） |

> 透明度换算：Flutter 的 `Color(0xAARRGGBB)` 中 alpha 为 8 位十六进制。
> `.05≈13=0x0D`、`.06≈15=0x0F`、`.09≈23=0x17`、`.10≈26=0x1A`、
> `.32≈82=0x52`、`.54≈138=0x8A`。数值可由工程按实际观感微调，但语义不变。

## 集成约束

1. 新字段必须同时进入 `copyWith` 与 `lerp`，否则主题切换动画会丢失这些值。
2. `surfaceHover` / `surfacePressed` 为叠加色，使用时应叠加在基础表面上，
   不直接作为背景整体替换。
3. `scrim` 仅用于模态遮罩，不用于普通面板分隔。
4. 完成后把 `design-system.md` 第 8.1 节差距 2 标记为已消除，并注明版本与日期。
