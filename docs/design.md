# 产品设计规范

## 统一设计体系

使用 [Material Design 3](https://m3.material.io/)；Flutter 3.50 使用官方独立 material_ui 包。主体界面不依赖 WebView。优先官方组件、ColorScheme、TextTheme、主题和组件样式，不开发重复的通用组件体系，不封装每个官方组件。实际业务复用或统一交互需要时才抽取组件。

默认简体中文，支持浅色、深色与跟随系统。品牌色方向为青色系，具体色值、字体、Logo 和最终布局留待产品设计确认。图标优先官方 Material Icons，颜色、排版、圆角及组件样式由主题集中管理，不在页面随意硬编码，也不提前建立庞大的设计令牌系统。

## 视觉风格

简洁、克制、专业、紧凑、清晰，保持明确的信息层级、合理密度与可读性。不要采用层层嵌套卡片、过量胶囊标签、巨大标题、装饰图标、无意义留白、持续装饰动画、大面积渐变、发光和毛玻璃。除必要品牌场景外，不采用营销展示页风格。

每一个组件和说明都必须服务用户当前任务。不为填满空间而增加模块或文案。已经由标题、布局和按钮清楚表达的信息无需重复；不可逆操作、权限授权、复杂配置、错误恢复等场景应提供必要提示。

正式产品界面不得展示开发思考、需求讨论、技术实现说明、开发计划和临时占位内容。用户主动查看的 Agent 运行状态、模型提供的推理摘要、工具调用、终端及诊断日志属于产品数据，不在此限制之内。中文用语及写作要求见[中文语言与产品文案规范](copywriting.md)。

## 自适应布局

桌面优先，不将移动界面直接放大。桌面可按需组织导航、会话列表、主工作区、消息输入及文件/Git/执行检视；移动端按可用宽度采用单主视图和适当导航。共享业务组件与状态逻辑，但不追求百分之百 UI 复用，不牺牲不同设备体验。

桌面：窗口缩放、面板调整、快捷键、焦点与 Tab 导航、悬停、右键菜单、文件拖放、文本选择复制；根据实际功能实现。

移动：触摸目标、返回导航、安全区域、软键盘、屏幕旋转与不同窗口宽度；按实际支持的平台验证。

## 组件与无障碍

优先 Scaffold、NavigationRail、NavigationBar、Dialog、SnackBar、TextField、MenuAnchor、Tooltip、ThemeData 等官方能力。动效遵循 Material Motion，主要用于状态变化和导航反馈。保证文字与背景对比度、语义标签、键盘焦点、屏幕阅读器可用性，不仅依赖颜色表达状态。尊重系统文字缩放与减少动效偏好。

采用 Flutter gen-l10n 和 ARB 作为文案资源基础设施，简体中文先行，不提前批量生成多语言资源；按当前 Flutter 官方迁移指南配置独立 Material 包的本地化代理。

## UI 验收

检查真实窗口大小、信息层级、主题、必要文案、交互反馈、文本选择及键盘操作、状态切换和异常提示，避免无意义重绘。涉及 UI 修改须实际运行并检查视觉与交互，无法验证时说明限制。最终界面布局需根据实际产品需求确定，本文件不是已批准的页面设计稿。

## 参考资料

- [Material Design 3](https://m3.material.io/)
- [Flutter 自适应设计](https://docs.flutter.dev/ui/adaptive-responsive)
- [Flutter 国际化](https://docs.flutter.dev/ui/accessibility-and-internationalization/internationalization)
- [独立 Material UI 包迁移](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)
