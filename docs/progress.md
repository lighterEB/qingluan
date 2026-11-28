# 开发进度

更新日期：2026-11-28。当前阶段：**阶段 4B-2（`@` 文件引用、`/` 动态命令与真实附件输入）及工具权限/独立打包修复已完成并验收通过**（工作区 `@` 文件引用补全、`/` 动态命令菜单与 Pi 技能展开、图片/UTF-8 文本多选/拖放/剪贴板粘贴、非视觉模型发图拦截与历史附件持久化、输入框三档工具权限与事件竞态修复、macOS Release 内置运行时独立打包已落地并通过双端与脱仓测试）；下一阶段为 **阶段 4B-3**（助手管理与配置继承、技能/扩展/扩展包管理与 `/reload`）。

首版 v1.0.0 范围为 macOS、Windows、Linux 桌面本地模式；移动端与远程访问延期。设计、架构及工程约束以 [AGENTS.md](../AGENTS.md) 和各专项规范为准；历史原型演进与逐轮验收见[交互研究](agent-desktop-ux-research.md)。

## 已完成的阶段

| 阶段 | 成果 | 当前状态 |
| --- | --- | --- |
| 项目立项 | 产品范围、技术栈、架构、协议原则、工程和文案规范 | 已建立 |
| 品牌 | 青黛金色主标识、静态资产和平台图标 | 已入库；macOS/Windows/Linux 安装包启动动画待验收 |
| 阶段 3 定向原型收口 | v5.9 桌面交互原型封版与 140 项[功能映射基线](feature-matrix.md) | 已封版 |
| SP-01～SP-09 | Pi SDK v1.6.1 核心能力（流式、取消重试、持久化并发、分支迁移、审批、认证、压缩、扩展资源、队列/MCP）隔离验证 | 26/26 预研测试通过 |
| SP-10 | Flutter 3.50.1 / M3 / 中文本地化 / Dart 拉起 Node 子进程基线 | 基线测试通过 |
| **阶段 4A（核心可运行闭环）** | **内置 Node Runtime（`apps/runtime`）**：loopback `127.0.0.1` Fastify HTTP+WS 服务、Bearer Token + Origin 鉴权、`node:sqlite` 持久化、Pi SDK 多会话隔离、实时事件流、`abort()` 停止、`tool_call` 异步审批闸门、自由对话与工作区工具隔离、文件预览与 Git 本轮/已有变更对比、服务商/凭据/模型/设置与诊断 API。<br>**桌面 Client（`apps/client`）**：M3 工作台（252px 侧栏、LaunchPad 启动页、单草稿跨模式保留、22px 悬浮输入框与 Enter/Shift+Enter/IME 规则、流式气泡、折叠工具卡、审批卡、默认收起的可调宽检视器、独立设置工作台）。 | 已完成 |
| **阶段 4B-1（执行与上下文补全）** | **项目可信门控（`P05-03/04`）**：Runtime 接入 Pi `ProjectTrustStore` 与 `projectResourcePolicy`（`ask`/`deny`）、`PUT /api/workspaces/:id/trust` 与空闲会话重载；Client 主工作区可信确认横幅与权限页工作区信任管理。<br>**上下文压缩与超限恢复（`P03-03/04/06`）**：`POST /api/sessions/:id/compact`、WS `session.compaction` 事件桥接、时间线单行压缩状态与超限/失败恢复卡片、检视器手动压缩与可选保留重点。<br>**上下文文件预览与思考显隐（`P03-07/08`、`P01-09`）**：`GET /api/sessions/:id/context-file` 白名单预览、`AGENTS.md`/`SYSTEM.md`/`APPEND_SYSTEM.md` 来源与作用分类展示、外观页「显示思考过程」开关。 | 已完成 |
| **阶段 4B-2（`@` 文件引用、`/` 命令菜单与附件输入 + 工具权限与独立打包修复）** | **Runtime**：Fastify `32 MiB` 请求体上限、`ModelSummary.supportsImages` 与自定义模型图片能力、`prepareMessageAttachments` 与 `qingluan:message-attachments` 历史持久化、`GET /api/commands`（内置命令 + 按可信状态动态枚举 Pi `/skill:<name>`）；三档工具权限（`always`/`high_risk`/`disabled`，默认 `always` 每次询问且自由对话与工作区通用）、禁用工具时切为无诱导中文纯文本提示词、统一实时事件与历史消息 ID 及 `tool.start` 归属。<br>**Client & macOS 打包**：集成 `file_selector`/`desktop_drop`/`pasteboard`，实现 `@` 工作区文件补全、`/` 命令菜单与多选/拖放/剪贴板附件、非视觉模型发图拦截与提交失败草稿保留；新增输入框权限菜单、修复首轮提交竞态覆盖与工具卡片状态展示；新增 `scripts/bundle-macos-runtime.sh` + Xcode Build Phase 自动嵌入 Node.js 26 与精简生产 Runtime 并签名，优先从包内加载并补齐 GUI `PATH`。 | **代码与自动化验证通过**（见下方实测与未验证项说明） |

## 阶段 4A / 4B-1 / 4B-2 验证结果与明确未验证项

### 已执行的自动化验收
1. **Runtime 工程与集成验证**（Node.js `26.13.1`）：
   - `npm run format:check`：通过
   - `npm run lint`（ESLint + `typescript-eslint` + 行数限制规则）：0 错误 0 警告通过
   - `npm run typecheck` / `npm run build`：通过
   - `npm test`（`apps/runtime/test/`）：18/18 通过（覆盖鉴权与 Origin 拦截、子进程 `ready` 握手与优雅退出、服务商/API Key/探针/自定义模型、文件越界与 Git 分组、自由对话向工作区迁移/分叉/归档/删除、高风险工具审批/拒绝/停止、并发会话与缺失工作区恢复、项目可信门控与技能重载、上下文文件作用分类与白名单预览、手动压缩事件与失败保留历史、附件校验/图片能力/引用越界/动态命令，以及自由对话三档权限、流/历史消息 ID 对齐、禁用提示词与空闲 `PATCH` 切换工具集）
   - `npm run test:spikes`：26/26 通过
2. **Client 与双进程端到端验证**（Flutter `3.50.1` / Dart `3.14.0` + Node.js `26.13.1`）：
   - `dart format --output=none --set-exit-if-changed lib test`：通过（67 files）
   - `flutter analyze`：`No issues found!`
   - `flutter test --reporter expanded`：`+27: All tests passed!`（涵盖 SP-10 基线、3 尺寸深浅主题布局与交互回归、设置卡片与检视器 `ListTile` 表面回归、阶段 4B-1 与 4B-2 回归、输入区三档权限菜单与乱序事件/首轮竞态合并回归、macOS `.app` 包内资源定位与 `PATH` 合并测试，以及真实 Dart <-> Node 双进程全闭环 E2E）
   - **macOS Release 独立打包与脱仓实测**（Xcode 26.6）：`flutter build macos --release` 通过（`334.9MB`），产物内置 Node.js 26（`Contents/Resources/node/node`）与精简生产 Runtime（`Contents/Resources/runtime/dist/main.js`）；复制 `.app` 至 `/tmp` 脱离仓库执行 `codesign --verify --deep --strict` 通过，且在极简 `PATH=/usr/bin:/bin:/usr/sbin:/sbin` 下独立拉起包内 Runtime、通过 `/api/health` 并干净退出。
3. **代码规模与规范核查**：全仓手写 `.ts` 与 `.dart` 源文件均 `< 500` 行，类 `< 400` 行，普通函数 `< 100` 行，Flutter `build()` `< 150` 行。

### 明确未验证 / 待后续补验项
- **macOS Release 实窗口 GUI 巡检与公证分发**：macOS Release 独立打包、签名校验与脱仓运行时启动已验证，待补 Finder 双击实窗口 GUI 视觉巡检及公证分发验证。
- **Windows 与 Linux 桌面构建与打包**：尚未在 Windows/Linux 桌面环境中验证安装包打包及内置 Node.js 二进制打包。
- **外部真实 LLM 服务商与系统钥匙串安全存储**：当前验证基于本地模拟 SSE 服务商完成；真实远程服务商模型响应差异与 OS 原生安全凭据存储（macOS Keychain 等）待补。
- **阶段 4B 剩余子阶段（4B-3～4B-4）与阶段 4C 能力**：助手管理与配置继承、扩展与扩展包管理及 `/reload`、全局命令面板与快捷键录制、数据管理（归档清理）、脱敏诊断复制、会话内查找、最小窗口 `1024×768` 约束及三平台打包发布尚未实现。

## 待完成与下一阶段

| 阶段 | 工作与验收重点 |
| --- | --- |
| **阶段 4B-3（下一阶段）** | 助手管理与配置继承、技能/扩展/扩展包发现与安装卸载、启停待应用与 `/reload` 资源重载。 |
| **阶段 4B-4** | 全局命令面板、快捷键录制与冲突检测、数据管理（归档清理）、脱敏诊断摘要复制、会话内查找与 `1024×768` 最小窗口配置。 |
| **阶段 4C 与发布验收** | macOS/Windows/Linux 内置 Node.js 打包、`flutter build` 三平台构建与实窗口视觉验收、OS 安全凭据存储、真实服务商端到端验收及无障碍/性能验收。 |

## 维护方式

每个阶段完成时更新本页的当前阶段、成果、验证及剩余事项，并同步受影响的专项规范和实现。完成适用检查后及时提交并推送，确认远端已接收；失败或未完成时如实记录实际状态。详见[开发与工程规范](development.md#依赖git-与交付)。
