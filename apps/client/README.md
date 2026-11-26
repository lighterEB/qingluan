# 青鸾桌面客户端

当前为 macOS Flutter 初始工程，使用 `material_ui`；入口仍是 Flutter 计数器示例，尚未实现青鸾业务界面或 Runtime 连接。Windows、Linux 平台工程及正式功能按开发进度逐步建立。

在已安装 Flutter 3.50 / Dart 3.14 且 macOS 开发工具链可用的环境中，从本目录执行：

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d macos
```

上述命令用于初始工程的本地开发和检查，不代表业务功能已经完成。Node.js 版本由仓库根目录 `mise.toml` 配置。

开发前阅读 [项目约束](../../AGENTS.md)、[架构与技术栈](../../docs/architecture.md)、[产品设计规范](../../docs/design.md) 与[开发进度](../../docs/progress.md)。当前桌面交互候选为 [v5.8.1 HTML 原型](../../docs/prototypes/qingluan-v5-draft.html)，仅用于设计评审，不用于正式 Flutter 渲染。
