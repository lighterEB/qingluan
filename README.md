<div align="center">

<img src="assets/marketing/readme-hero.svg" alt="青鸾 Agent — Intelligence, Unbound." width="100%">

# 青鸾 · Qingluan

**让智能，自由而行。**

基于 Pi 的桌面 AI Agent 工作台。

[简体中文](README.md) · [English](README.en.md)

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Status: Alpha](https://img.shields.io/badge/Status-Alpha-D0A860)
![Platforms](https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Linux-087F8C)

[产品预览](#产品预览) · [核心特性](#核心特性) · [快速开始](#快速开始) · [参与贡献](#参与贡献)

</div>

## 认识青鸾

青鸾让日常对话、知识探索和项目协作在同一个桌面工作台中展开。选择适合自己的模型，让 AI 阅读文件、理解项目、协助解决问题，并在你的授权下执行任务。

一个应用，随时开始。无须单独部署 Pi 或配置 Agent 服务。

## 产品预览

![青鸾浅色主题工作台](assets/marketing/workspace-light.png)

![青鸾深色主题工作台](assets/marketing/workspace-dark.png)

深浅主题 · 工作区与会话 · Markdown 回复 · Agent 执行记录

*实际桌面应用截图，使用演示项目与示例会话。*

## 核心特性

- **原生桌面体验**：清晰的工作台、深浅主题，在 Windows、macOS 与 Linux 上保持熟悉的操作方式。
- **自主选择模型**：配置模型服务商和模型，按任务选择合适的模型与思考深度。
- **专注于对话**：流式回复、Markdown、代码高亮、图片与文件引用；轻松查找长会话中的内容。
- **从对话到行动**：查看 Agent 的执行记录，按需审批工具操作；运行中也可补充指令。
- **有序的工作空间**：围绕项目管理会话，查看文件和 Git 变更，继续此前的工作。
- **打造自己的助手**：通过助手、技能与扩展，适应不同的工作习惯。

## 快速开始

青鸾目前处于 Alpha 阶段，欢迎体验与反馈。

查看[当前开发版本](VERSION)和[变更记录](CHANGELOG.md)。

| 平台 | 适用环境 |
| --- | --- |
| Windows | x64 |
| macOS | macOS 13.5 及以上，Apple Silicon (ARM64) / Intel (x86_64) |
| Linux | x64，已在 Ubuntu 24.04 环境验证 |

当前可[从源码构建](apps/client/README.md)。安装包请关注 [Releases](https://github.com/lighterEB/qingluan/releases)。

## 安全与隐私

青鸾在本机运行。使用云端模型时，请求及相关上下文会发送至你配置的模型服务商。请根据任务需要选择模型，并仅在可信工作区授权工具操作。工具审批不等同于操作系统沙箱。

## 参与贡献

欢迎通过 [Issues](https://github.com/lighterEB/qingluan/issues) 反馈问题、分享建议或提交 Pull Request。参与前请阅读[贡献指南](CONTRIBUTING.md)与[社区行为规范](CODE_OF_CONDUCT.md)。安全漏洞请参阅[安全报告指南](SECURITY.md)。

开发者可查阅[构建指南](apps/client/README.md)与[架构文档](docs/architecture.md)。

## 致谢

感谢 Pi、Flutter、Node.js 及所有为青鸾提供支持的开源项目。

青鸾采用 [MIT 许可证](LICENSE)。
