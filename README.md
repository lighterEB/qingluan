<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/marketing/readme-hero-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="assets/marketing/readme-hero.svg">
  <img src="assets/marketing/readme-hero.svg" alt="青鸾 · Qingluan" width="100%">
</picture>

<h3>让智能，自由而行。</h3>

原生桌面 AI Agent 工作台，基于 [Pi](https://github.com/earendil-works/pi) 与 Flutter 构建。

[![CI](https://github.com/lighterEB/qingluan/actions/workflows/ci.yml/badge.svg)](https://github.com/lighterEB/qingluan/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-087F8C.svg)](LICENSE)
[![Status: Alpha](https://img.shields.io/badge/Status-Alpha-D0A860.svg)](#当前状态)
![Platforms](https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Linux-055A69.svg)

[产品预览](#产品预览) · [核心能力](#核心能力) · [快速开始](#快速开始) · [参与贡献](#参与贡献) &nbsp;|&nbsp; 简体中文 · [English](README.en.md)

</div>

## 认识青鸾

青鸾将日常自由对话与本地项目工作区整合在同一个桌面应用中。应用采用 Flutter 原生渲染（不依赖 Electron 或 WebView），内置由 Bun 独立编译、集成 [Pi SDK](https://github.com/earendil-works/pi) 的运行时，打开即可开始使用，无需单独部署 Pi CLI 或维护外部 Agent 服务。

配置自己的模型服务商后，你可以让 Agent 阅读代码、理解项目结构、在明确审批下执行工具操作，并在同一窗口中检视文件、Git 变更与上下文占用。

## 产品预览

**对话、代码高亮与 Git 变更检视（浅色主题）**

![青鸾浅色主题：对话、代码高亮与 Git 变更检视](assets/marketing/workspace-light.png)

**工具执行审批、运行中引导与文件预览（深色主题）**

![青鸾深色主题：工具审批、运行中引导与文件预览](assets/marketing/workspace-dark.png)

## 核心能力

- **原生桌面体验**：基于 Flutter 与 Material Design 3 构建，支持浅色、深色与跟随系统主题，提供全局命令面板（`Cmd/Ctrl+K`）和可自定义快捷键，不使用 Electron 或 WebView。
- **一体化内置运行时**：桌面端自动启动、连接并管理内置 Runtime，退出前核对活跃任务，无需手动配置本地端口或独立服务。
- **自由对话与项目工作区**：同时支持未绑定目录的「自由对话」和按项目归组的工作区会话；自由对话可按需「在工作区中继续」，右侧检视器提供文件树、只读文件预览、Git 变更对比与上下文统计。
- **专注的长对话与内容渲染**：流式回复、Markdown 渲染、代码语法高亮与折叠、图片及文本附件、`@` 文件引用、`/` 动态命令、HTML 静态产物源码与安全预览，以及长会话轮次导航尺和会话内查找（`Cmd/Ctrl+F`）。
- **可控的 Agent 执行**：按轮次聚合工具调用与思考摘要；内置「每次询问（默认）」「自动审批」「主代理自动审批」「完全访问」四档会话工具权限及工作区资源信任门控；任务运行中可通过「引导」或「排队」补充指令。
- **自带模型与服务商（BYOK）**：接入 Pi 内置模型目录，支持添加 OpenAI、Anthropic、Google 兼容自定义服务商与模型；可按助手或会话覆盖模型与思考深度，并提供连通性检查。
- **可复用的助手与扩展包**：自定义助手名称、提示词、默认模型、思考深度与技能范围；支持从 npm、Git 或本地目录安装管理 Pi 扩展包，也可导入独立技能与扩展文件。
- **协作与工具**：可将子任务委派给不同角色，运行内置协作流水线；支持管理提示词模板、技能和 MCP 服务。

## 当前状态

青鸾目前处于 **Alpha** 阶段，源码已公开，欢迎体验与反馈（查看[当前开发版本](VERSION)与[变更记录](CHANGELOG.md)）：

- **预发布安装包**：在 [Releases](https://github.com/lighterEB/qingluan/releases) 下载对应架构的安装包、校验文件及第三方许可说明。Alpha 版尚未完成分发签名和公证，升级前请备份数据。维护者参阅[发布流程](docs/release-management.md#发布候选流水线)。
- **界面语言**：桌面端目前仅提供简体中文界面，其他语言本地化尚未开始。
- **当前范围**：青鸾长期以 0.x 版本演进，当前聚焦 Windows、macOS 和 Linux 桌面本地模式，不提供移动端、远程访问或扩展市场。详见[产品能力矩阵](docs/feature-matrix.md)和[路线图](docs/roadmap.md)。
- **开发进度与验收记录**：各平台验证范围与剩余发布门槛见 [开发进度](docs/progress.md)。

## 快速开始

### 平台支持

| 平台 | 目标环境 | 当前验证状态 |
| --- | --- | --- |
| Windows | x64 | 原生构建、启动/退出与当前用户/全用户安装程序脚本已本地验证；安装包未签名 |
| macOS | macOS 13.5+（Apple Silicon / Intel） | 托管 CI 原生构建与包内 Runtime 检查通过；公证、物理 Intel Mac 与实机交互待验收 |
| Linux | x64（Ubuntu 24.04） | 原生构建、可迁移目录运行与虚拟显示关窗已验证；暂无系统安装程序 |

### 从源码运行

需要准备 Flutter `3.50.1`（Dart `3.14.0`）、Bun `1.5.0`（仓库通过 `mise.toml` 锁定）及对应平台的 Flutter 桌面编译环境。

```bash
git clone https://github.com/lighterEB/qingluan.git
cd qingluan

# 1. 安装依赖并构建独立 Runtime（Bun 1.5.0）
bun install --cwd apps/runtime --frozen-lockfile --ignore-scripts
bun run --cwd apps/runtime build

# 2. 启动桌面客户端（按平台将 <target> 替换为 windows / macos / linux）
cd apps/client
flutter pub get --enforce-lockfile
flutter run -d <target>
```

首次启动无需配置本地服务地址，打开「设置 → 模型服务商」，配置内置服务商的凭据后按需添加模型，或添加兼容端点、发现并导入所需模型。在「设置 → 模型」跨服务商查找模型、查看规格并选择默认模型与思考深度。执行中发送文字后可选择引导或排队，也可在偏好设置中指定默认行为。各平台工具链准备、Release 打包及 Windows 安装程序构建步骤详见 [客户端构建指南](apps/client/README.md)。

## 技术架构

青鸾采用「产品一体化、进程分离」的本地桌面架构：

- **桌面客户端（`apps/client`）**：Flutter / Dart 实现原生界面、消息与代码/静态 HTML 产物渲染，以及内置 Runtime 子进程生命周期管理。
- **内置运行时（`apps/runtime`）**：Bun 1.5.0 / TypeScript / Fastify / SQLite（`node:sqlite`），直接集成 `@earendil-works/pi-coding-agent`（Pi SDK），负责模型请求、Agent Loop、会话索引、工具审批、文件与 Git 检视及资源管理。
- **本机回环通信**：仅监听 `127.0.0.1` 随机空闲端口，通过启动时生成的一次性随机 Bearer Token 与本地 Origin 校验完成鉴权。

[文档索引](docs/README.md) · [开发约束（AGENTS.md）](AGENTS.md) · [架构与技术栈](docs/architecture.md) · [通信协议](docs/protocol.md) · [产品设计](docs/design.md) · [开发进度](docs/progress.md)

## 安全与隐私

- **本地运行**：会话历史、工作区索引与设置均存储在本地，无云端账号与同步服务。
- **模型数据边界**：使用云端模型时，请求及所选上下文会发送至你配置的模型服务商；接入本地模型服务时数据保留在本地环境。
- **审批与沙箱边界**：默认工具权限为「每次询问」，工作区本地技能与扩展需显式信任后加载。工具与扩展以当前应用进程权限运行，**工具审批与工作区信任均不等同于操作系统沙箱**，请仅在可信工作区授权操作。
- **凭据存储现状**：API Key 仅保存在本机 Runtime 数据目录，不回传客户端或写入常规日志；当前 Alpha 阶段仍保存于本地 `agent/auth.json`，操作系统原生凭据库（Keychain / Credential Manager）尚未接入。

## 参与贡献

欢迎通过 [GitHub Issues](https://github.com/lighterEB/qingluan/issues) 反馈问题、提出建议或提交 Pull Request。参与前请阅读 [贡献指南](CONTRIBUTING.md) 与 [社区行为规范](CODE_OF_CONDUCT.md)，安全漏洞请通过 [安全报告指南](SECURITY.md) 私密报告。

## 致谢

感谢 [Pi](https://github.com/earendil-works/pi)、[Flutter](https://flutter.dev/)、[Bun](https://bun.com/)、[Fastify](https://fastify.dev/) 及所有为青鸾提供支持的开源项目。

青鸾采用 [MIT 许可证](LICENSE)。
