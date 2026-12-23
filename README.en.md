<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/marketing/readme-hero-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="assets/marketing/readme-hero.svg">
  <img src="assets/marketing/readme-hero.svg" alt="Qingluan · 青鸾" width="100%">
</picture>

<h3>Intelligence, Unbound.</h3>

A native desktop AI agent workspace built with [Pi](https://github.com/earendil-works/pi) and Flutter.

[![CI](https://github.com/lighterEB/qingluan/actions/workflows/ci.yml/badge.svg)](https://github.com/lighterEB/qingluan/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-087F8C.svg)](LICENSE)
[![Status: Alpha](https://img.shields.io/badge/Status-Alpha-D0A860.svg)](#current-status)
![Platforms](https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Linux-055A69.svg)

[Preview](#preview) · [Features](#features) · [Getting started](#getting-started) · [Contributing](#contributing) &nbsp;|&nbsp; [简体中文](README.md) · English

</div>

## Meet Qingluan

Qingluan brings everyday chats and local project workspaces together in one native desktop application. Rendered natively with Flutter (no Electron or WebView), it bundles a Bun-compiled [Pi SDK](https://github.com/earendil-works/pi) runtime directly inside the app — open it and start working without installing Pi CLI or running an external agent server.

Bring your own model providers (BYOK) so your agent can inspect files, understand repositories, run approved tools, and let you review code diffs, project files, and context usage side by side.

## Preview

**Conversations, syntax highlighting, and Git diff inspection (Light theme)**

![Qingluan light theme: conversation, syntax highlighting, and Git diff inspector](assets/marketing/workspace-light.png)

**Tool execution approvals, live steering/queuing, and file preview (Dark theme)**

![Qingluan dark theme: tool approval card, steering controls, and workspace file preview](assets/marketing/workspace-dark.png)

## Features

- **Native desktop experience** — Built with Flutter and Material Design 3 (no Electron or WebView), with light, dark, and system themes, a global command palette (`Cmd/Ctrl+K`), and customizable shortcuts.
- **Bundled runtime, zero setup** — Automatically launches, connects to, and manages its embedded Bun and Pi runtime, checking for active tasks before exit with no manual ports or background daemon setup.
- **Free chat & project workspaces** — Keep unattached free chats alongside project-grouped workspace sessions, continue a free chat in a workspace on demand, and inspect files, Git diffs, and context usage in a docked panel.
- **Focused long-form conversations** — Streaming Markdown, syntax-highlighted collapsible code blocks, image and text attachments, `@` file references, `/` commands, safe static HTML artifact previews, a long-session timeline ruler, and in-session find (`Cmd/Ctrl+F`).
- **Controlled agent execution** — Groups tool calls and reasoning summaries per turn, offers four session tool policies (`Ask every time` by default, `Auto-approve`, `Lead agent auto-approval`, and `Full access`) plus workspace trust gates, and supports mid-run steering and follow-up queues.
- **Bring your own models (BYOK)** — Uses Pi's built-in provider catalog alongside custom OpenAI-, Anthropic-, and Google-compatible endpoints, with per-assistant or per-session model and reasoning effort overrides plus connectivity checks.
- **Reusable assistants & packages** — Define custom assistants with tailored prompts, default models, reasoning effort, and skill scopes; install and manage Pi packages from npm, Git, or local directories, or import standalone skill and extension files.
- **Collaboration and tools** — Delegate subtasks to specialized agents, run built-in pipelines, and manage prompt templates, skills, and MCP servers.

## Current status

Qingluan is in **Alpha**. The repository is public, and early feedback is welcome (see the [current development version](VERSION) and [changelog (Chinese)](CHANGELOG.md)):

- **Pre-release builds** — Download the package for your platform, checksums and third-party notices from [Releases](https://github.com/lighterEB/qingluan/releases). Alpha builds are not distribution-signed or notarized. Back up your data before upgrading. See the [release process (Chinese)](docs/release-management.md#发布候选流水线).
- **UI language** — The desktop interface is currently in **Simplified Chinese only** (English UI localization is not yet implemented).
- **Current scope** — Qingluan will continue to evolve through 0.x releases. It runs locally on Windows, macOS, and Linux. Mobile apps, remote access, and an extension marketplace are outside the current scope. See the [capability matrix](docs/feature-matrix.md) and [roadmap](docs/roadmap.md) (Chinese).
- **Progress & verification** — See [development progress (Chinese)](docs/progress.md) for platform verification details and remaining release gates.

## Getting started

### Platform status

| Platform | Target environment | Current status |
| --- | --- | --- |
| Windows | x64 | Native build, lifecycle, and per-user / all-users installer script verified locally; installer is unsigned |
| macOS | macOS 13.5+ (Apple Silicon / Intel) | Hosted CI native build and bundled runtime checks passing; notarization, physical Intel Mac, and manual UI QA pending |
| Linux | x64 (Ubuntu 24.04) | Native build, portable bundle launch, and virtual-display window close verified; no system installer yet |

### Build and run from source

Install Flutter `3.50.1` (Dart `3.14.0`), Bun `1.5.0` (pinned in `mise.toml`), and the Flutter desktop toolchain for your OS.

```bash
git clone https://github.com/lighterEB/qingluan.git
cd qingluan

# 1. Install dependencies and compile the standalone runtime (Bun 1.5.0)
bun install --cwd apps/runtime --frozen-lockfile --ignore-scripts
bun run --cwd apps/runtime build

# 2. Run the desktop client (replace <target> with windows, macos, or linux)
cd apps/client
flutter pub get --enforce-lockfile
flutter run -d <target>
```

No separate server setup is needed on first launch. Open **Settings → Model Providers** (设置 → 模型服务商) to configure a built-in provider and add the models you need, or add a compatible endpoint and import selected models. Open **Settings → Models** (设置 → 模型) to browse models across providers, inspect their limits, and select a default model and thinking level. While a task runs, choose whether to steer it or queue a follow-up after sending text. Preferences can also set a default action. For platform prerequisites, Release bundles, and Windows installer packaging, see the [client build guide (Chinese)](apps/client/README.md).

## Architecture

Qingluan is packaged as a single desktop application with a process-separated local runtime:

- **Desktop Client (`apps/client`)** — Flutter / Dart native UI, Markdown/code and static HTML artifact rendering, and lifecycle management for the bundled runtime child process.
- **Bundled Runtime (`apps/runtime`)** — Bun 1.5.0 / TypeScript / Fastify / SQLite (`node:sqlite`) directly embedding `@earendil-works/pi-coding-agent` (Pi SDK) for model execution, agent loop, session indexing, tool approvals, file/Git inspection, and resource management.
- **Loopback IPC** — Binds strictly to an ephemeral `127.0.0.1` port and authenticates HTTP/WebSocket traffic with a per-launch random Bearer token and local Origin checks.

[Developer docs (Chinese)](docs/README.md): [Engineering rules (`AGENTS.md`)](AGENTS.md) · [Architecture](docs/architecture.md) · [Protocol](docs/protocol.md) · [Product design](docs/design.md) · [Progress](docs/progress.md)

## Security and privacy

- **Runs locally** — Session histories, workspace indexes, and settings live on your machine; Qingluan has no cloud account or sync server.
- **Model requests** — When using cloud providers, prompts and selected context are sent to your configured provider; local compatible endpoints keep traffic on your local machine/network.
- **Approvals are not a sandbox** — Tool permission defaults to asking every time, and workspace-local skills/extensions require explicit trust. Tools and extensions run with the application process's OS privileges; **neither tool approvals nor workspace trust constitute an OS sandbox**. Authorize actions only in trusted workspaces.
- **Credential storage status** — API keys stay inside the local runtime data directory and are never sent back to the UI or standard logs. During Alpha, keys are still stored in local `agent/auth.json`; native OS keychain and credential manager integration is not available yet.

## Contributing

Bug reports, suggestions, and pull requests are welcome via [GitHub Issues](https://github.com/lighterEB/qingluan/issues). Please read the [contribution guide](CONTRIBUTING.md) and [code of conduct](CODE_OF_CONDUCT.md) first. Report security vulnerabilities privately following our [security policy](SECURITY.md).

## Acknowledgements

Thanks to [Pi](https://github.com/earendil-works/pi), [Flutter](https://flutter.dev/), [Bun](https://bun.com/), [Fastify](https://fastify.dev/), and all the open-source projects that make Qingluan possible.

Qingluan is licensed under the [MIT License](LICENSE).
