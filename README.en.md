<div align="center">

<img src="assets/marketing/readme-hero.svg" alt="Qingluan Agent — Intelligence, Unbound." width="100%">

# Qingluan · 青鸾

**Intelligence, Unbound.**

Your desktop AI agent workspace, powered by Pi.

[简体中文](README.md) · [English](README.en.md)

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Status: Alpha](https://img.shields.io/badge/Status-Alpha-D0A860)
![Platforms](https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Linux-087F8C)

[Preview](#preview) · [Features](#features) · [Getting started](#getting-started) · [Contributing](#contributing)

</div>

## Meet Qingluan

Qingluan brings everyday conversations, knowledge exploration, and project collaboration into one desktop workspace. Choose the models that suit your tasks, let AI explore files and understand projects, and authorize it to take action when needed.

One application, ready to work. No separate Pi installation or agent service to configure.

## Preview

![Qingluan workspace in light mode](assets/marketing/workspace-light.png)

![Qingluan workspace in dark mode](assets/marketing/workspace-dark.png)

Light and dark themes · Workspaces and sessions · Markdown replies · Agent execution history

*Screenshots of the desktop application with a demo project and sample conversations.*

## Features

- **Native desktop experience** — A clear workspace with light and dark themes across Windows, macOS, and Linux.
- **Choose your own models** — Configure providers and models, and select a suitable model and reasoning effort for each task.
- **Focused conversations** — Streaming replies, Markdown, syntax highlighting, images, file references, and search across long conversations.
- **From conversation to action** — Inspect agent execution, approve tool operations when needed, and provide guidance during a task.
- **Organized workspaces** — Group sessions by project, inspect files and Git changes, and return to previous work.
- **Make your assistant your own** — Adapt assistants, skills, and extensions to your workflow.

## Getting started

Qingluan is currently in Alpha. Feedback is welcome.

See the [current development version](VERSION) and [changelog](CHANGELOG.md).

| Platform | Target environment |
| --- | --- |
| Windows | x64 |
| macOS | macOS 13.5 or later, Apple Silicon (ARM64) / Intel (x86_64) |
| Linux | x64, verified on Ubuntu 24.04 |

[Build from source](apps/client/README.md) or follow [Releases](https://github.com/lighterEB/qingluan/releases) for future installers.

## Security and privacy

Qingluan runs on your computer. When using cloud models, requests and relevant context are sent to your configured provider. Choose models appropriate for your tasks, and authorize tool execution only in trusted workspaces. Tool approvals are not an operating-system sandbox.

## Contributing

Bug reports, suggestions, and pull requests are welcome through [GitHub Issues](https://github.com/lighterEB/qingluan/issues). Read the [contribution guide](CONTRIBUTING.md) and [code of conduct](CODE_OF_CONDUCT.md). For vulnerabilities, see our [security policy](SECURITY.md).

Developers can consult the [build guide](apps/client/README.md) and [architecture](docs/architecture.md).

## Acknowledgements

Thanks to Pi, Flutter, Node.js, and all the open-source projects that support Qingluan.

Qingluan is licensed under the [MIT License](LICENSE).
