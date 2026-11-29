# 青鸾桌面客户端

Flutter 原生桌面客户端，按功能组织聊天、会话、检视器与设置；启动时自动拉起内置 Runtime，通过本地 HTTP / WebSocket 通信。当前只有 macOS 工程可运行，Windows/Linux 平台工程与构建验收留待阶段 4C。

## macOS 开发

准备 Flutter 3.50、Dart 3.14、Xcode 和 mise。在仓库根目录安装并构建运行时。

```sh
mise install
mise exec -- npm --prefix apps/runtime ci
mise exec -- npm --prefix apps/runtime run build
```

进入 `apps/client` 启动调试版。

```sh
flutter pub get
flutter run -d macos
```

## macOS Release

安装 Runtime 依赖后，在 `apps/client` 执行 `flutter build macos --release`。产物为 `build/macos/Build/Products/Release/qingluan.app`，最低系统版本为 macOS 13.5。构建需要获取与主程序架构对应的官方 Node.js 归档并校验 SHA-256，已校验的二进制会保存在本地构建缓存。

## 验证

在 `apps/client` 执行 `flutter analyze` 和 `flutter test`。要执行真实双进程 E2E 和 SP-10 进程基线，先构建 Runtime，并将 `QINGLUAN_NODE_PATH` 与 `QINGLUAN_SPIKE_NODE` 指向仓库锁定版本的 Node.js。

开发前阅读 [项目约束](../../AGENTS.md)、[架构与技术栈](../../docs/architecture.md)、[产品设计规范](../../docs/design.md) 与[开发进度](../../docs/progress.md)。桌面交互基线为 [v5.9 HTML 原型](../../docs/prototypes/qingluan-v5-draft.html)（已封版），仅用于设计评审，不用于正式 Flutter 渲染。
