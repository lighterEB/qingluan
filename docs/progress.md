# 开发进度

更新日期：2026-11-27。当前阶段：**阶段 4A 核心可运行闭环已完成并验收通过**（双端基础代码、Runtime 集成测试、Client Widget 测试及真实双进程 E2E 测试通过），下一阶段为阶段 4B（v1.0 核心其余功能：助手、扩展管理、附件/图片、命令/引用补全与全局快捷键）。

首版 v1.0.0 范围为 macOS、Windows、Linux 桌面本地模式；移动端与远程访问延期。设计、架构及工程约束以 [AGENTS.md](../AGENTS.md) 和各专项规范为准；历史原型演进与逐轮验收见[交互研究](agent-desktop-ux-research.md)。

## 已完成的阶段

| 阶段 | 成果 | 当前状态 |
| --- | --- | --- |
| 项目立项 | 产品范围、技术栈、架构、协议原则、工程和文案规范 | 已建立 |
| 品牌 | 青黛金色主标识、静态资产和平台图标 | 已入库；macOS/Windows/Linux 安装包启动动画待验收 |
| 阶段 3 定向原型收口 | v5.9 桌面交互原型封版与 140 项[功能映射基线](feature-matrix.md) | 已封版 |
| SP-01～SP-09 | Pi SDK v1.6.1 核心能力（流式、取消重试、持久化并发、分支迁移、审批、认证、压缩、扩展资源、队列/MCP）隔离验证 | 26/26 预研测试通过 |
| SP-10 | Flutter 3.50.1 / M3 / 中文本地化 / Dart 拉起 Node 子进程基线 | 基线测试通过 |
| **阶段 4A（核心可运行闭环）** | **内置 Node Runtime（`apps/runtime`）**：loopback `127.0.0.1` Fastify HTTP+WS 服务、Bearer Token + Origin 鉴权、`node:sqlite` 持久化、Pi SDK 多会话隔离、实时事件流、`abort()` 停止、`tool_call` 异步审批闸门、自由对话与工作区工具隔离、文件预览与 Git 本轮/已有变更对比、服务商/凭据/模型/设置与诊断 API。<br>**桌面 Client（`apps/client`）**：M3 工作台（252px 侧栏、LaunchPad 启动页、单草稿跨模式保留、22px 悬浮输入框与 Enter/Shift+Enter/IME 规则、流式气泡、折叠工具卡、审批卡、默认收起的可调宽检视器、独立设置工作台）。 | **代码与自动化验证通过**（见下方实测与未验证项说明） |

## 阶段 4A 验证结果与明确未验证项

### 已执行的自动化验收
1. **Runtime 工程与集成验证**（Node.js `26.13.1`）：
   - `npm run format:check`：通过
   - `npm run lint`（ESLint + `typescript-eslint` + 行数限制规则）：0 错误 0 警告通过
   - `npm run typecheck` / `npm run build`：通过
   - `npm test`（`apps/runtime/test/`）：7/7 通过（覆盖鉴权与 Origin 拦截、子进程 `ready` 握手与优雅退出、服务商/API Key/探针/自定义模型、文件越界与 Git 分组、自由对话向工作区迁移/分叉/归档/删除、高风险工具审批/拒绝/停止、并发会话与缺失工作区恢复）
   - `npm run test:spikes`：26/26 通过
2. **Client 与双进程端到端验证**（Flutter `3.50.1` / Dart `3.14.0` + Node.js `26.13.1`）：
   - `dart format --output=none --set-exit-if-changed lib test`：通过
   - `flutter analyze`：`No issues found!`
   - `flutter test --reporter expanded`：`+10: All tests passed!`（涵盖 SP-10 基线、3 尺寸深浅主题布局与交互回归、设置卡片与检视器 `ListTile` 表面回归、基于本地 Mock SSE 模型驱动的真实 Dart <-> Node 双进程全闭环 E2E：自由对话 → 在工作区中继续 → 写入文件审批拦截与放行 → 检视器读取与停止任务 → 子进程零错误退出）
   - **macOS Debug 构建与实窗口运行验证**（Xcode 26.6）：`flutter build macos --debug` 与 `flutter run -d macos` 实机运行通过；已关闭 macOS App Sandbox 以支持客户端拉起内置 Node Runtime（实测 `127.0.0.1` 监听且退出时同步清理子进程），并修复设置页及检视器中的 `ListTile` 表面遮挡断言。
3. **代码规模与规范核查**：全仓手写 `.ts` 与 `.dart` 源文件均 `< 500` 行，类 `< 400` 行，普通函数 `< 100` 行，Flutter `build()` `< 150` 行。

### 明确未验证 / 待后续补验项
- **macOS Release 打包与内置运行时分发**：尚未验证 `flutter build macos --release` 及内置 Node.js 二进制打包后的独立分发运行。
- **Windows 与 Linux 桌面构建与打包**：尚未在 Windows/Linux 桌面环境中验证安装包打包及内置 Node.js 二进制打包。
- **外部真实 LLM 服务商与系统钥匙串安全存储**：阶段 4A 验证基于本地模拟 SSE 服务商完成；真实远程服务商模型响应差异与 OS 原生安全凭据存储（macOS Keychain 等）待补。
- **阶段 4B / 4C 剩余能力**：助手管理、扩展包与 Skills/Prompts 管理 UI、图片/文档附件与拖拽、Composer `@` 引用与 `/` 命令自动补全、全局快捷键、会话内查找与系统打包发布尚未实现。

## 待完成与下一阶段

| 阶段 | 工作与验收重点 |
| --- | --- |
| **阶段 4B（下一阶段）** | 助手管理与配置继承、扩展与 Skills 管理、图片/附件上传、Composer `@`/`/` 补全面板、全局快捷键、归档批量清理与会话内查找。 |
| **阶段 4C 与发布验收** | macOS/Windows/Linux 内置 Node.js 打包、`flutter build` 三平台构建与实窗口视觉验收、OS 安全凭据存储、真实服务商端到端验收及无障碍/性能验收。 |

## 维护方式

每个阶段完成时更新本页的当前阶段、成果、验证及剩余事项，并同步受影响的专项规范和实现。完成适用检查后及时提交并推送，确认远端已接收；失败或未完成时如实记录实际状态。详见[开发与工程规范](development.md#依赖git-与交付)。
