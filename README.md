# 青鸾 · Qingluan

![青鸾](assets/brand/logo-horizontal.svg)

基于 Pi 内核、原生渲染的轻量跨平台 AI Agent。

青鸾参考 DaWaltz 的产品经验独立开发，面向个人 AI 对话与 Agent 工作。目标平台为 macOS、Windows、Linux、Android 和 iOS。

## 产品架构

- 桌面端为完整应用，统一安装、启动、配置与升级，内置 Flutter 客户端、Node.js 运行环境和直接集成 Pi SDK 的青鸾运行时（Runtime）。
- 客户端与 Runtime 在工程上是独立进程，通过 HTTP / WebSocket 通信；用户无需自行安装 Pi 或 Node.js，也无需手动启动服务或配置本地端口。
- 多设备远程访问是可选功能，默认关闭。移动端初期作为远程协作客户端，连接已授权的青鸾 Runtime。
- 主体界面使用 Flutter 原生渲染，不采用 Electron 或 WebView。

当前处于项目设计与开发准备阶段，上述为目标设计，不代表功能已实现或完成五端验证。开发期仓库保持私有，待 v1.0.0 成熟后公开。

## 品牌资产

青黛金色青鸾标识已确认，v1.0 静态品牌资产（主标识母版与 PNG/SVG、多平台应用图标、色彩表、品牌预览及使用规范）已入库，见[品牌资产](assets/README.md)。各平台图标尚未实际安装验证，正式启动动画和界面原型尚未定稿。

## 开发文档

人工开发者及 AI Coding Agent 应先阅读 [AGENTS.md](AGENTS.md)。

- [架构与技术栈](docs/architecture.md)
- [开发与工程规范](docs/development.md)
- [产品设计规范](docs/design.md)
- [中文语言与产品文案规范](docs/copywriting.md)
- [通信协议约束](docs/protocol.md)

代码、协议、设计、配置和规范发生变化时，应在同一开发任务中同步所有受影响的文档与实现，避免文档与实际行为不一致。

## License

[MIT](LICENSE)
