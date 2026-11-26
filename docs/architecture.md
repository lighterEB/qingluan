# 架构与技术栈规范

## 产品与范围

青鸾（Qingluan）是以 DaWaltz 产品经验为参考、独立实现的开源 AI Agent 工作台。MIT License；开发期保持私有，待 v1.0.0 成熟后公开。只复用有权公开的设计和代码，不引入泄漏或未获授权的第三方源码。

目标平台：macOS、Windows、Linux、Android、iOS。桌面优先，移动端初期连接本地网络或远程 Host；不要求移动端本地运行 Pi。应用主体界面不使用 Electron、WebView 或嵌入浏览器。

## 固定技术栈

v1.0.0 前保持核心技术栈稳定。具体依赖版本及 SDK 补丁在首次初始化并完成兼容验证后通过版本文件和锁文件锁定；安全补丁经过验证后可更新。

| 层级 | 选型 |
| --- | --- |
| 客户端 | Flutter 3.50 Stable / Dart 3.14 |
| UI | Material Design 3、官方 material_ui 包 |
| 状态 | Riverpod |
| 路由 | go_router |
| 通信 | http、web_socket_channel |
| 国际化基础设施 | Flutter gen-l10n / ARB（默认简体中文，不提前扩充语言） |
| 客户端检查与测试 | flutter_lints、flutter_test、integration_test |
| Host | Node.js 26 LTS（初始基线 26.13.1）、TypeScript Stable、ESM |
| HTTP 与 WS | Fastify 5、@fastify/websocket |
| 请求校验 | Fastify JSON Schema / Ajv |
| Agent | @earendil-works/pi-coding-agent 官方 SDK |
| 数据库 | SQLite、node:sqlite、参数化原生 SQL |
| 日志 | Fastify / Pino |
| Host 检查与测试 | ESLint、Prettier、node:test、node:assert/strict |
| 工具链 | mise（Node 版本）、Flutter CLI、npm、pub、Git |

Node.js 26.13.1 为官方 LTS 安全发布版本；node:sqlite 尚需实际验证 API 稳定性和平台打包兼容性。Flutter 3.50 的 Material 实现使用官方独立包；gen-l10n 与新 Material 本地化代理须按官方迁移指南验证。Pi SDK、Fastify、SQLite 以及五端构建兼容性尚未实测。上述是固定技术方向，不是已安装或已验证的版本清单。

默认不引入 Electron、WebView、NestJS、ORM、Redis、消息队列、Kubernetes、LangChain/LangGraph、Nx/Turborepo 或额外业务语言。只有真实需求与测量或明确技术依据才能推动新增技术，核心技术变更须经批准。

## 运行架构

采用跨平台客户端 + 模块化单体 Host + Pi SDK，避免微服务或通用 Agent 框架。

- 本地模式：桌面客户端通过 loopback HTTP / WebSocket 访问本机 Host，Host 使用 Pi 操作本机工作区。正式桌面发行包包含可用的 Host 和 Node.js 运行时，不要求用户自行安装开发工具。
- 远程模式：各客户端使用同一套 Host API，通过 HTTPS / WSS 连接已授权的远程 Host。
- Client：UI、交互、状态、消息渲染、工作区与 Git 检视、用户决策交互。
- Host：API、连接管理、项目与会话索引、Pi 会话生命周期、事件转发、业务持久化、设置及凭据管理。
- Pi：模型调用、Agent Loop、上下文管理、压缩、工具执行、原生会话、分支、Skills 和 Extensions。审批和 MCP 等能力根据实际需求通过 Pi 支持的扩展机制实现，不假设内核已经内置。

Pi 原生历史是 Agent 会话的事实来源；SQLite 保存项目、应用设置、会话索引和普通对话等青鸾自身业务数据，不复制一份完整 Pi 会话历史。凭据由 Host 管理，不暴露给客户端、日志或普通导出。UI 不直接执行 Agent 或访问 Host 数据库。

## 目录与职责

使用简单 Monorepo，不引入构建编排框架。以下是目标结构，按需求逐步创建，不提前生成空文件和空模块。

```text
qingluan/
  apps/
    client/             # Flutter 工程
      lib/
      test/
      integration_test/
      pubspec.yaml
    host/               # Node.js / TypeScript 工程
      src/
      test/
      package.json
      tsconfig.json
  docs/
  scripts/
  .github/
  AGENTS.md
  README.md
  LICENSE
```

### Client：按功能组织（Feature-first）

```text
lib/
  main.dart
  app/                  # 应用入口、路由、主题
  core/                 # 网络、存储、平台能力
  features/
    chat/
    agent/
    workspace/
    session/
    assistant/
    extensions/
    settings/
  shared/widgets/       # 确有跨功能复用的组件
```

复杂功能可拆为页面、状态、控制器、数据访问、数据模型和 widgets；UI 与数据访问分离，状态单向流动。简单页面可直接使用 Riverpod provider 或局部状态，不强制 Repository、Controller、Domain、Use Case 等层。build() 不执行网络或文件副作用。

### Host：按业务模块组织

```text
src/
  main.ts
  server.ts
  config.ts
  agent/                # Pi SDK 集成、会话、事件及相关路由
  chat/
  workspace/
  session/
  assistant/
  extensions/
  settings/
  files/
  git/
  database/             # 连接、迁移
  transport/            # WebSocket、协议
```

Pi SDK 调用集中于 agent 模块，按真实职责拆分；不要创建多套 Provider/Runtime/Factory/Adapter 抽象。路由可以直接调用简单查询函数，Service、Repository、DTO、Mapper 仅在有独立职责时设置。内部调用不人为套用 HTTP、事件总线或 RPC。

## 参考资料

- [Flutter 发布信息](https://docs.flutter.dev/release/whats-new)
- [Flutter 官方架构建议](https://docs.flutter.dev/app-architecture/recommendations)
- [Flutter Material 独立包迁移](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)
- [Node.js 26.13.1 LTS](https://nodejs.org/en/blog/release/v26.13.1/)
- [Node.js SQLite API](https://nodejs.org/docs/latest-v26.x/api/sqlite.html)
- [Pi 官方 npm 包](https://www.npmjs.com/package/@earendil-works/pi-coding-agent)
- [Pi 官方仓库](https://github.com/earendil-works/pi)
