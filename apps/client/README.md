# 青鸾桌面客户端

Flutter 原生桌面客户端，按功能组织聊天、会话、检视器与设置；启动时自动拉起内置 Runtime，通过本地 HTTP / WebSocket 通信。当前只有 macOS 工程可运行，Windows/Linux 平台工程与构建验收留待阶段 4C。

在已安装 Flutter 3.50 / Dart 3.14 且 macOS 开发工具链可用的环境中，从本目录执行：

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d macos
```

`flutter test` 默认跳过真实双进程 E2E 与 SP-10 进程基线；分别设置 `QINGLUAN_NODE_PATH`（Node 26 以上）和 `QINGLUAN_SPIKE_NODE` 后才会执行。Node.js 版本由仓库根目录 `mise.toml` 配置。

开发前阅读 [项目约束](../../AGENTS.md)、[架构与技术栈](../../docs/architecture.md)、[产品设计规范](../../docs/design.md) 与[开发进度](../../docs/progress.md)。桌面交互基线为 [v5.9 HTML 原型](../../docs/prototypes/qingluan-v5-draft.html)（已封版），仅用于设计评审，不用于正式 Flutter 渲染。
