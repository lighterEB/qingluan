# 青鸾 · Qingluan

![青鸾](assets/brand/logo-horizontal.svg)

基于 Pi 内核、原生渲染的轻量跨平台 AI Agent。

青鸾参考 DaWaltz 的产品经验独立开发，面向个人 AI 对话与 Agent 工作。v1.0.0 首版仅面向桌面端（macOS、Windows、Linux）；移动端（Android、iOS）延期。

## 产品架构

- 桌面端为完整应用，统一安装、启动、配置与升级，内置 Flutter 客户端、Node.js 运行环境和直接集成 Pi SDK 的青鸾运行时（Runtime）。
- 客户端与 Runtime 在工程上是独立进程，通过 HTTP / WebSocket 通信；用户无需自行安装 Pi 或 Node.js，也无需手动启动服务或配置本地端口。
- 首版仅支持桌面本地使用。多设备远程访问和移动端作为后续可选方向，不纳入首版开发与验收。
- 主体界面使用 Flutter 原生渲染，不采用 Electron 或 WebView。

目前**阶段 4B-2** 已完成并验收：内置 Node.js 26 Runtime（`apps/runtime`）与 Flutter 原生桌面客户端（`apps/client`）已打通进程管理、Bearer + Origin 本地鉴权、流式对话与工具审批、`@` 文件引用与 `/` 动态命令、真实附件输入、上下文压缩、文件/Git/上下文检视及服务商与外观设置；macOS Release 已内置 Node.js 与生产 Runtime，并通过签名校验和脱仓启动验证。Runtime 集成测试 18/18、预研测试 26/26 通过；客户端默认测试 24 项通过、3 项需设置 Node 路径环境变量后执行。当前只有 macOS 工程可运行，Windows/Linux 平台工程、真实模型服务商验收与实窗口 GUI 巡检留待阶段 4C。详见[开发进度](docs/progress.md)、[功能映射与设计基线](docs/feature-matrix.md)及[技术预研记录](docs/spikes/pi-sdk.md)。开发期仓库保持私有，待 v1.0.0 成熟后公开。

## 品牌资产

青黛金色青鸾标识已确认，v1.0 静态品牌资产（主标识母版与 PNG/SVG、多平台应用图标、色彩表、品牌预览及使用规范）已入库，见[品牌资产](assets/README.md)。各平台图标尚未实际安装验证，正式启动动画和界面原型尚未定稿。

## 开发文档

人工开发者及 AI Coding Agent 应先阅读 [AGENTS.md](AGENTS.md)。

- [架构与技术栈](docs/architecture.md)
- [开发与工程规范](docs/development.md)
- [产品设计规范](docs/design.md)
- [中文语言与产品文案规范](docs/copywriting.md)
- [通信协议约束](docs/protocol.md)
- [开发进度与待办](docs/progress.md)
- [功能映射与设计基线](docs/feature-matrix.md)
- [Pi SDK 技术预研](docs/spikes/pi-sdk.md)


- [桌面交互原型（v5.9 HTML 演示，已封版）](docs/prototypes/qingluan-v5-draft.html)
- [桌面交互研究与后续细化计划](docs/agent-desktop-ux-research.md)

代码、协议、设计、配置和规范发生变化时，应在同一开发任务中同步所有受影响的文档与实现。每个阶段完成后及时更新开发进度，完成适用验收后提交并推送，核对远端状态。详见[开发与工程规范](docs/development.md)。

## License

[MIT](LICENSE)
