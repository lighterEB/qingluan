> 已归档：本草案已被 [设计规范系统](../../design-system.md) 第 2.3 节与 `apps/client/lib/app/tokens.dart`、`theme.dart` 的正式实现取代，有效约束已合并；请勿按本文旧字号或字体常量修改代码。

# 排版令牌补全说明（交付草案）

## 背景

当前 `theme.dart` 仅覆写 `bodyMedium`（14 / height 1.5）与 `bodySmall`（12 / 1.4），
其余走 M3 默认。缺全局字体栈与 9 级阶梯，导致各处出现 `fontSize: 11/12.5/13/13.5/20`
等散落字面量。

## 字体栈

在主题中定义两个常量，供 `textTheme` 与代码文本引用：

```dart
abstract final class QingluanFonts {
  static const String sans =
      'PingFang SC, Noto Sans CJK SC, Microsoft YaHei UI, Segoe UI, system-ui, sans-serif';
  static const String mono =
      'JetBrains Mono, Cascadia Code, SF Mono, Noto Sans Mono, ui-monospace, monospace';
}
```

> Flutter 的 `fontFamily` 不接受逗号分隔的 fallback 列表，需在 `TextStyle.fontFamilyFallback`
中按顺序提供。工程可定义 `fontFamily: 'PingFang SC'` +
`fontFamilyFallback: ['Noto Sans CJK SC', 'Microsoft YaHei UI', 'Segoe UI']`。
等宽字体同理用于代码块与仪器数据文本。

## 9 级阶梯 → M3 TextTheme 映射

| 设计层级 | 字号 / 行高 / 字重 | 映射到 TextTheme | 用途 |
| --- | --- | --- | --- |
| title-large | 20 / 1.3 / 600 | `headlineSmall` 或自定义 | 启动页产品名 |
| title-medium | 15 / 1.4 / 600 | `titleMedium` | 区块标题 |
| title-small | 13.5 / 1.4 / 600 | `titleSmall` | 顶栏标题、分组头 |
| body-large | 15 / 1.5 / 400 | `bodyLarge` | 强调正文 |
| body-medium | 13.5 / 1.5 / 400 | `bodyMedium` | 正文基准、输入文字（跟随字号设置） |
| body-small | 12.5 / 1.4 / 400 | `bodySmall` | 次要说明（跟随字号设置） |
| label-large | 13 / 1.4 / 500 | `labelLarge` | 按钮、表单标签 |
| label-medium | 12 / 1.4 / 500 | `labelMedium` | 芯片、工具栏 |
| label-small | 11 / 1.4 / 400 | `labelSmall` | 时间戳、状态、模型 ID |

## 集成约束

1. 仅 `bodyMedium` / `bodySmall` 受外观设置的对话字号影响；其余层级固定，不随设置缩放。
2. 紧凑模式用 `VisualDensity.compact`（现有实现已支持），不逐项改字号。
3. 代码类文本统一用 `QingluanFonts.mono`，不写 `fontFamily: 'monospace'`。
4. 完成后把 `design-system.md` 第 8.1 节差距 3 标记为已消除，并注明版本与日期。
