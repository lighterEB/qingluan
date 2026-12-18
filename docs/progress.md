# 开发进度

更新日期：2026-12-18。当前阶段：**阶段 1–8 代码审计整改代码 PR（PR #37、#54–#70，共 18 个 PR）已全部通过五项托管 CI 并合入 `main`（`fb27ab1`）；本阶段同步文档与审计台账（分支 `docs/stage8-audit-closure`，覆盖 `CR-009`～`CR-011`）。** 当前版本仍为 `0.1.0-alpha.1`，尚无公开 GitHub Release；状态按「已实现 / 已合并 / 自动化验证 / 实机验收 / 可发布」五层区分，真实第三方网关、物理桌面实窗交互、干净系统安装升级、分发签名/公证及第三方许可核查仍未验收，当前尚未达到正式发布条件。

首版 v1.0.0 范围为 macOS、Windows、Linux 桌面本地模式；移动端与远程访问延期。设计、架构及工程约束以 [AGENTS.md](../AGENTS.md) 和各专项规范为准；历史原型演进与逐轮验收见[交互研究](agent-desktop-ux-research.md)。

## 代码审计整改闭环（阶段 1–8，2026-12-17～2026-12-18，PR #37、#54–#70）

- **状态分层说明（CR-011）**：
  - **已实现并已合并至 `main`（`fb27ab1`）**：审计台账全部 64 项原始条目（`CR-001`～`CR-064`）及追加交互缺陷 `CR-065`（Issue `#53`）中全部 62 项代码/测试/文案条目均已完成修复并合入 `main`，剩余 3 项文档条目（`CR-009`～`CR-011`）由本阶段 PR 同步。已关闭审计 Issue `#39`～`#51` 与 `#53`。
  - **自动化验证**：全部 18 个已合并 PR（`#37`、`#54`–`#70`）均经过 GitHub Actions 五项必需检查（`CI scope`、`Runtime and Client checks`、`Desktop (windows)`、`Desktop (macos)`、`Desktop (macos-intel)`）全绿合并；每个整改项均补充对应 Runtime/Client 回归测试（含回环代理、文件锁并发、旧库升级夹具、审批恢复、嵌套调度与 Widget 交互测试）。
  - **实机验收（尚未完成）**：真实第三方模型网关端到端推理与代理实网请求、macOS/Windows/Linux 物理实窗右键菜单/滚动/窄窗/无障碍/输入法/拖放交互、干净系统安装与覆盖升级、旧 Intel Mac 实机启动与卸载清理。
  - **可发布状态（尚未就绪）**：当前无公开 GitHub Release，尚未执行 macOS 签名公证、Windows 代码签名与第三方许可清单最终核查，不递增 `VERSION` 或创建发布 Tag。
- **各阶段合入索引**：
  - 阶段 0 基线归档：PR `#37`（`b5d4bac`）。
  - 阶段 1 用户数据与配置保护（Issue `#45` 已关）：PR `#55`（`eeb5d98`，`CR-039`/`040`）、PR `#56`（`defdd80`，`CR-057`）、PR `#57`（`4abc9dc`，`CR-027`）、PR `#70`（`9292153`，`CR-032`/`037`）、PR `#54`（`ffa570f`，`CR-041`/`046`）、PR `#58`（`5a45395`，`CR-051`）、PR `#61`（`8ed3054`，`CR-058`/`024`/`025`）。
  - 阶段 2 角色权限、审批与信任一致性（Issue `#46` 已关）：PR `#63`（`f3cabb8`，`CR-012`～`015`/`034`）、PR `#54`（`ffa570f`，`CR-016`/`029`/`030`/`047`）、PR `#59`（`27b7698`，`CR-017`/`020`/`028`）。
  - 阶段 3 多 Agent 调度与用量（Issue `#47` 已关）：PR `#59`（`27b7698`，`CR-001`～`005`/`008`/`018`/`019`/`023`/`043`）。
  - 阶段 4 Runtime 生命周期、资源作用域与网络生效（Issue `#48` 已关）：PR `#59`（`27b7698`，`CR-033`/`035`/`036`）、PR `#66`（`fe62305`，`CR-055`）、PR `#67`（`d6f46ac`，`CR-050`）、PR `#70`（`9292153`，`CR-031`/`038`）、PR `#68`（`12b0652`，`CR-038`）。
  - 阶段 5 会话、消息队列与异步一致性（Issue `#49` 已关）：PR `#65`（`5e47bd1`，`CR-021`/`022`/`049`/`060`）、PR `#63`（`f3cabb8`，`CR-026`）、PR `#54`（`ffa570f`，`CR-044`/`045`/`048`）、PR `#70`（`9292153`，`CR-060`）。
  - 阶段 6 模型服务商与升级兼容（Issue `#50` 已关）：PR `#58`（`5a45395`，`CR-042`/`051`/`052`/`053`/`054`/`056`）。
  - 阶段 7 客户端交互、文案与工程质量收口（Issue `#51`、`#53` 已关）：PR `#62`（`ea148b1`，`CR-065`）、PR `#64`（`3a560e1`，`CR-063`/`064`）、PR `#68`（`12b0652`，`CR-061`/`062`）、PR `#69`（`fb27ab1`，`CR-059`/`061`）。
  - 阶段 8 更新分页、流式下载上限与文档全量同步（Issue `#52`）：PR `#60`（`5db9d87`，`CR-006`/`007`）；本分支 `docs/stage8-audit-closure` 同步 `docs/architecture.md`、`docs/development.md`、`docs/protocol.md`、`docs/code-review-issues.md`、`docs/remediation-plan.md` 与 `docs/progress.md`（`CR-009`～`CR-011`）。

## 工程质量审计基线（阶段 0，2026-12-17，分支 `docs/code-audit-baseline`）

- 以 `main` / `0eca036` 为基线完成八轮静态审计，新增 [代码审计报告](code-audit.md)、[问题台账](code-review-issues.md) 与 [整改计划](remediation-plan.md)；共记录 64 项问题（P1 17 / P2 41 / P3 6），分别标注已确认、待复现、待产品决策或规范问题，并保留涉及文件、影响、最小修复方向、回归验收及修复记录。本阶段未修改业务代码。
- 基线核对：本地与远端 `main` 一致为 `0eca036`；`node scripts/version.mjs --check` 通过（`0.1.0-alpha.1`，原生 `0.1.0`）；CI 范围策略测试 4/4 通过；`scripts/*.sh` 与 `scripts/*.mjs` 语法检查通过。
- 远端验收记录：常规 CI [49954664715](https://github.com/lighterEB/qingluan/actions/runs/49954664715) 五项作业成功；Release candidate [49966148192](https://github.com/lighterEB/qingluan/actions/runs/49966148192) 五项作业成功，并生成 `qingluan-windows-x64`、`qingluan-macos-arm64`、`qingluan-macos-x64`、`qingluan-linux-x64` 四个未过期候选归档；GitHub Releases 当前为空，尚无正式 Release。候选归档属于 Actions Artifacts，不作为应用内更新源。
- 主要发布阻塞方向：用户配置与文件数据保护（CR-057、CR-039、CR-040、CR-027、CR-041、CR-046 等）、角色权限与信任/审批一致性（CR-015、CR-016、CR-028、CR-030 等）、多 Agent 调度与生命周期可靠性（CR-001、CR-002、CR-019、CR-036 等）、真实第三方模型与三平台安装升级/签名/许可实机验收，以及文档状态同步（CR-009～CR-011）。详细关闭条件与分阶段顺序见审计报告和整改计划。
- 明确未验证：本阶段未重新执行完整本地 Runtime/Client 测试、三平台实机构建、真实模型网关、签名安装或视觉交互验收；已完成的是静态审计、文档归档、版本/范围/脚本语法基线和 GitHub 既有结果核对；不得用已合并或 CI 成功替代发布验收。

## 对话交互修复：正文右键菜单、连续滚轮与流式打字机（2026-12-17，分支 `fix/chat-interaction-streaming`）

- 右键菜单：消息正文改由应用提供 `AdaptiveTextSelectionToolbar.editableText` 菜单，避免 `flutter_markdown_plus` 默认菜单依赖 `flutter/material.dart` 本地化而与独立 `material_ui` 不通用；修复前模拟环境在 macOS 缺少 `CupertinoLocalizations`、Windows 缺少 `MaterialLocalizations`，修复后 Widget 变体验证菜单可关闭、全选与复制通过（macOS 通过 ⌘A 全选，剪贴板文本为 `Hello world`）。无新增依赖，未改变用户消息、代码块或复制反馈。
- 流式打字机：新增 `streaming_markdown.dart`。仅对当前运行中、未出错、非终态且未开启系统减少动效的最后一条实时助手消息做平滑追加；相邻增量按 48ms 合并并在积压时加速追赶，UTF-16 截断点对齐完整字素，代理对跨增量时等待完整到达再显示；首包、历史快照、会话切换、搜索定位、停止或终态、错误及减少动效直接显示完整正文，不重播。实测 40 次 Markdown 增量以 24ms 间隔追加时，可见正文数据更新次数由 40 次降至 20 次，最终内容与原文一致。
- 连续滚轮：`LinearWheelScrollController` 改为单一 `DrivenScrollActivity` 与可重定目标 `Simulation`，连续离散滚轮从上一帧位置与时间续接，避免每次输入重启 ticker 停留在第零帧；保留精密触控板小步幅、Ctrl/Meta 组合键与系统减少动效直通，拖动、反向滚动、程序跳转与离底暂停跟随行为不变。模拟每 16ms `-40px` 连续 8 次滚轮并穿插流式增量：总位移最终 `320px`，128ms 时从修复前 `0px` 改善至 `171.84px`；停滚后阅读位置保持并出现「有新内容」提示。以上为 Widget／模拟输入数据，不代表原生物理帧率。
- 验收范围：Runtime `build` 通过；Client `flutter analyze --no-pub` 0 问题；全量 `flutter test --no-pub --concurrency=2` **184 通过、2 跳过**，2 个 SP-10 用例因未设置 `QINGLUAN_SPIKE_NODE` 跳过；指定 Node.js 26.13.1 补跑 `runtime_process_test.dart` **10/10** 通过（包含前述两个跳过项）；macOS Debug 构建通过；相关聚合测试 **33 项**通过，包含千轮历史专项；消息右键菜单与流式打字机新增回归通过。原生 macOS/Windows 实窗右键菜单、物理滚轮与触控板手感、系统减少动效动态切换、真机帧率及跨平台 CI 仍未验证。

## 客户端 v4 交互原型视觉还原与表单修复（2026-12-17，分支 `feat/v4-ui-parity`）

- 公共视觉原语与表单修复：新增 `lib/app/v4_surface.dart` 与 `lib/app/v4_controls.dart`（`V4TwoColumnStage`、`V4PageHeader`、`V4TabsLine`、`V4SurfaceCard`、`V4FlatList`、`V4FieldGroup`、`V4Pill`、`V4CardIconBox`）；调整 `QingluanSelect` 支持 `label` 可空外置，并在 `component_theme.dart` 提升深浅主题输入框边框对比度，根治实机截图暴露的浮动标签骑线压线与深色边框过暗问题。
- 工作台与弹窗对齐 v4：去除 `workbench_screen.dart` 侧栏与检视器外层嵌框留白，实现桌面边到边贴边布局；`sidebar_session_tile.dart` 为会话项补充 18px 角色 SVG 头像；`launch_pad_assistants.dart` 与 `assistant_avatar.dart` 将助手卡片横幅铺满通栏柔色背景；`add_workspace_dialog.dart` 全部输入框改为 `V4FieldGroup` 外置标签；`model_defaults_card.dart` 与 `advanced_settings_card.dart` 统一切换为外置标签表单。
- 设置三栏结构与右侧 344px 常驻详情抽屉：重写 `settings_screen.dart` / `settings_nav.dart` 为无外框三栏壳层（224px 紧凑分组 `ListTile` 导航 + 中栏主内容 + 右侧 344px 常驻抽屉，窄窗自动下沉）；依次按 v4 重构「助手」（双标签 + 3 列角色卡 + 底部流水线轨 + 右侧 `AssistantDrawer`）、「提示词与规则」（四层继承链 + 追加/替换切换 + 快捷规则 + 右侧 `PromptPreviewDrawer`）、「MCP 服务」（筛选胶囊 + Codemode 区 + 服务卡网格 + 右侧三标签 `McpDrawer`）、「技能管理」（2 列卡片 + 右侧 `SKILL.md` 预览/编辑抽屉）与「权限与安全」（3 列等高审批策略卡 + 主代理自动审批白名单与红线）。
- 验收：Client `dart format --output=none --set-exit-if-changed lib test tool`、`flutter analyze --no-pub`（0 issues）、全量 Widget 测试（175 通过、4 跳过、0 失败）及全部改动 Dart 文件行数/类/方法上限审计通过；新增 `tool/visual_v4_parity_capture_test.dart` 使用中文字体生成 10 张 1280×800 深浅主题多页截图并逐张视觉复核（修正了添加工作区浮动标签、助手卡徽标重叠、技能空态居中对齐与权限卡等高对齐）；原生 Windows/macOS/Linux 实窗交互与四架构 CI 待 PR 触发验证。

## 阶段 5：本地与 Git（克隆 / Worktree）双源工作区及 Pi 高级配置（2026-12-16，分支 `feat/stage5-workspace-git-and-advanced`）

- 新增 SQLite 迁移 v9 `add_workspace_source_metadata`，为 `workspaces` 表记录 `source_type`（`local` / `git_clone` / `git_worktree`）、`git_url`、`git_branch`、`git_parent_path`；新增 `src/workspace/git-workspace-service.ts` 与 `POST /api/workspaces/git/clone`、`POST /api/workspaces/git/worktree` 接口，通过 `execFile('git', ...)` 安全执行克隆与 Worktree 派生，禁止 `-` 前缀参数注入并校验非空目标目录。SSH 远程工作区按计划留至下一工程阶段，界面与接口均不放置占位入口。
- 新增 `GET/PATCH /api/settings/advanced`（`src/settings/advanced-routes.ts`）并在 `session-runtime-factory.ts` 接入 Pi 1.10.0 原生 `compaction`、`cacheWarming`、`transport`（`auto` / `sse` / `websocket` / `websocket-cached`）、`retry` 覆盖及 Runtime 进程 `HTTP_PROXY` / `HTTPS_PROXY` 配置。
- Client 重构 `AddWorkspaceDialog` 为「本地目录 / Git 克隆 / Git Worktree」三段式真实表单；在设置「数据管理」面板接入「上下文、缓存与网络」高级配置卡片（`advanced_settings_card.dart`）。
- 验收：Runtime Prettier/ESLint/TypeCheck/Build 及全量 79/79 测试通过（含 `workspace-git-and-advanced.test.ts` 实测本地 Git 仓库克隆、Worktree 创建、非空冲突校验及高级设置持久化）；Client 格式、静态分析及全量 Widget 测试通过。

## 阶段 4：多 Agent 统一角色池、单进程并行调度器、协作流水线与子代理检视器（2026-12-16，分支 `feat/stage4-multi-agent-orchestrator`）

- 新增 SQLite 迁移 v8 `add_multi_agent_roles_and_pipelines`，在 `assistants` 表扩展 `can_be_primary`、`can_be_delegated`、`allowed_tools_json`、`mcp_servers_json`、`max_concurrency`、`max_cost_usd`、`role_category` 字段，预置 8 个统一内置角色（`builtin-default` 与代码评审、架构设计、排障调试、产品设计、深度研究、数据分析、构建运维，对应 8 枚本地 SVG 头像）；新增 `agent_pipelines` 表及 `PipelineStore`，预置「规划 → 实现 → 评审」与「定位 → 修复 → 核验」两条内置流水线。
- 新增单进程多 Agent 调度器（`src/agent/subagent-orchestrator.ts`、`src/agent/subagent-runner.ts`）与路由（`src/agent/multi-agent-routes.ts`）：在同进程隔离内存 `AgentSession` 中运行子代理，原生向父会话注册 `delegate` 并行工具（`executionMode: "parallel"`），强制最大嵌套深度 2 层、并发上限 4、父会话停止级联取消、工具白名单、共享父级审批门控与 `pi.appendUsage()` 真实用量归集，并广播 `subagent.spawned` / `subagent.progress` / `subagent.completed` 实时事件。
- Client 助手模型与编辑器新增主对话/被委派开关；右侧检视器新增「协作」页签（`subagents_provider.dart`、`subagents_tab.dart`），实时展示子代理状态、工具活动、结果摘要与取消入口，并支持直接在当前会话触发协作流水线。
- 验收：Runtime Prettier/ESLint/TypeCheck/Build 及全量 77/77 测试通过（含 `multi-agent.test.ts` 实测 8 内置角色、流水线 CRUD、`delegate` 工具真实单进程拉起子代理与双步 `{{previous}}` 移交流水线）；Client 格式、静态分析及 `stage4_multi_agent_test.dart` 与工作台回归测试通过。

## 阶段 3：MCP 服务、Codemode / Tool Search 与独立技能管理（2026-12-16，分支 `feat/stage3-mcp-codemode-skills`）

- 在 Runtime 新增 `McpService`（`src/mcp/mcp-config.ts`、`src/mcp/mcp-service.ts`、`src/mcp/routes.ts`）与用户 `SKILL.md` 编辑接口（`src/resources/skill-editor-routes.ts`）；支持 Stdio 与 Streamable HTTP 传输（显式拒绝旧版 SSE）、`codemode` / `deferred` / `direct` / `hidden` 四档暴露策略、单工具 `toolExposure`、`mcpServers` JSON 导入、`@earendil-works/pi-mcp` 真实连通探测与工具列表读取，以及 Codemode 模式设置。
- 在 `session-runtime-factory.ts` 接入 Pi 1.10.0 原生 `createMcpExtension`（通过 `loadRuntimeMcpConfig` 指向 `agentDir/mcp.json` 及受信任项目 `.pi/mcp.json`）、`createCodemodeExtension`、`createToolSearchExtension`，并修正 `createAgentSessionFromServices` 的工具白名单限制与 `bindExtensions({ mode: 'json' })` 绑定，使 MCP 工具在审批链路下可被真实调用。
- Client 设置页「能力与定制」新增独立「MCP 服务」（`mcp_pane.dart`、`mcp_dialogs.dart`、`mcp_provider.dart`）与「技能管理」（`skills_pane.dart`）面板，支持服务增删改、JSON 导入、连通与工具探测、Codemode 策略配置及个人 `SKILL.md` 新建/编辑/启停/删除。
- 验收：Runtime Prettier/ESLint/TypeCheck/Build 及全量 75/75 测试通过（含 `mcp-and-skills.test.ts` 实测拒绝 SSE、导入 JSON、真实 stdio 探针、会话真实调用 `mcp__fixture__ping_echo` 且 `hidden` 工具不可见，以及自定义 `SKILL.md` 全流程）；Client 格式、静态分析及 `stage3_mcp_skills_test.dart` 与工作台回归测试通过。

## 阶段 2：四层全局提示词与提示词模板（2026-12-16，分支 `feat/stage2-global-prompts-templates`）

- 在 `session-runtime-factory.ts` 启用 Pi 1.10.0 原生 `noPromptTemplates: false` 与个人 `agentDir/AGENTS.md` 上下文加载（自由对话通过 `agentsFilesOverride` 严格隔离，仅加载个人 `AGENTS.md` 而不加载任何工作区文件），并将助手角色提示词改为 `appendSystemPromptOverride` 追加，避免覆盖用户 `APPEND_SYSTEM.md`。
- 新增 `PromptService`（`apps/runtime/src/prompts/prompt-service.ts`）与路由（`apps/runtime/src/prompts/routes.ts`），提供 `APPEND_SYSTEM.md` / `AGENTS.md` / `SYSTEM.md` 读写、基于真实 `DefaultResourceLoader` 的生效层合成预览（`/api/prompts/preview`）、以及 `prompts/*.md` 模板 CRUD；同步接入 `/api/commands` 返回 `source: "prompt"` 并遵守工作区可信门控。
- Client 在设置「能力与定制」新增「提示词与规则」面板（`prompts_pane.dart`、`prompts_provider.dart`、`prompt_template_dialog.dart`），提供常驻规则编辑、按工作区+助手切换的实时分层预览、以及模板新建/编辑/删除；输入区 `/` 补全支持「模板」标记与命令回填。
- 验收：Runtime Prettier/ESLint/TypeCheck/Build 及全量 73/73 测试通过（含 `prompts-and-templates.test.ts` 实测四层进入模型系统消息与 `/review` 原生展开）；Client 格式、静态分析及 `stage2_prompts_test.dart` 与回归测试通过。

## 阶段 1：Pi SDK 升级 1.10.0 与主代理自动审批（2026-12-16，分支 `feat/stage1-pi-upgrade-lead-auto`）

- 将内置 Runtime 的 `@earendil-works/pi-coding-agent` 从 `1.8.0` 升级至 `1.10.0`（同步 `pi-ai` / `pi-mcp` / `pi-codemode` / `pi-agent-core` `1.10.0`），并归一化 `package-lock.json` 的 registry 来源为 `https://registry.npmjs.org/`；原有 26/26 Pi SDK 预研测试与全量 Runtime 测试无回退。
- 新增数据库迁移 v7 `add_auto_approval_rules` 与 `AutoApprovalRuleStore`，预置 `git status`/`git diff`/`npm test`/`flutter test` 等安全只读与测试命令白名单；新增 `GET/POST/PATCH/DELETE /api/auto-approval/rules` 接口。
- 扩展权限策略新增可选「主代理自动审批（`lead_auto`）」（支持全局默认与单会话切换），在 `auto-approval.ts` 与 `approval-gate.ts` 中按严格顺序执行：强制安全红线（`git push --force`、`reset --hard`、根目录/家目录 `rm -rf`、提权、管道执行脚本、删表删库）与含命令串接符（`&&`/`||`/`;`/`|`/`$()`/重定向）的命令绝不自动放行且禁止加入白名单 → 工作区常规文件读写与只读检索自动放行 → 命中启用白名单自动放行 → 其余操作交由人工确认。
- 新增 `tool.auto_approved` 实时事件与 `qingluan:tool-auto-approved` 持久化历史元数据；审批卡支持高危红线标注与非红线操作的「允许并加入白名单」，工具卡展示「自动放行」及放行原因提示，权限设置页接入 `lead_auto` 选项与白名单规则管理。
- 验收：Runtime Prettier/ESLint/TypeCheck/Build 及全量 71/71 测试（含新增 `lead-auto-approval.test.ts` 4 项）与 26/26 Pi SDK 预研通过；Client `dart format`、`flutter analyze`（0 issues）、全量 Widget 测试与双进程 E2E 通过。

## 应用内更新第一阶段（2026-12-15）

- Client 直接读取公开 `lighterEB/qingluan` GitHub Releases API，不经过 Runtime；按 SemVer 选择高于当前版本的发布。Alpha/预览版本包含预发布和正式版，稳定版只接收正式版；匹配 Windows x64、macOS ARM64/Intel、Linux x64 对应安装包。
- Release 构建在首帧后自动检查一次，设置 → 版本与更新可手动检查；发现新版本后自动后台下载。下载前读取同名 `.sha256`，校验下载大小及 SHA-256，并在 GitHub API 提供 digest 时交叉核对；部分下载失败会清理，不保留不完整文件。缓存按 macOS Caches、Windows LocalAppData、Linux XDG Cache 分离于用户数据目录。更新页展示版本、渠道、发布日期、发布说明、进度和下载位置。
- Release manifest 改为每个包生成唯一的 `<package>.sha256` 与 `<package>.manifest.json`，可与四种安装包一起上传 GitHub Release，避免不同平台同名侧车冲突。Actions Artifacts 不作为更新源。当前仓库尚无正式 GitHub Release，线上无可用版本；所有行为用本地 HTTP fixture 验证。
- 当前只实现检查/下载/验证，不自动替换安装、不关闭 Runtime、不重启；平台安装与恢复作为第二阶段。
- PR #28 初次 CI 因接入更新提示时遗漏 `routerConfig` 导致界面启动断言，已恢复路由配置（`7c3058f`）；本地 Client 全量 160 通过、4 跳过、0 失败，修复后 [CI 49495110108](https://github.com/lighterEB/qingluan/actions/runs/49495110108) 五项全部成功。进一步验收将更新提示移入已就绪的对话工作台，保持原有子树挂载，修复 Router 外层导航风险；手动检查不重复弹出提示，收紧提示栏高度、移除重复状态并对齐设置内容。新增真实工作台 Widget 交互测试覆盖启动就绪边界、导航、草稿保留、手动检查与下载进度。最终 `flutter analyze --no-pub` 无问题；更新、启动及视觉专项合计 19/19 通过。生成深浅主题 1280×800 提示/下载/校验、900×600 校验截图共 8 张，位于 `apps/client/build/visual-qa/updates-final-v2/`，抽查修订后四张并验证窄窗下载目录按钮可滚动至可点击位置；实际 OS 安装、真实 GitHub Release 下载及物理桌面操作尚未验证。综合验收提交需重新通过五项 CI。 最终本地全量 Client 回归 162 通过、4 跳过（本地未提供已验证的 Node/Runtime 集成环境）、0 失败；锁文件、格式、静态分析、版本及 Git diff 检查均通过。

## 阶段 0：中性青鸾视觉统一、侧栏重构、本地 SVG 头像与发射台（2026-12-16，分支 `feat/stage0-neutral-ui-launchpad`）

- 统一全应用为单一「中性青鸾」主题：浅色侧栏 `#F6F6F7` / 主画布 `#FFFFFF` / 主色 `#0A7380`，深色侧栏 `#111113` / 主画布 `#18181B` / 主色 `#34B6C6`，同步更新 `surface_colors.dart`、`theme.dart` 与 `docs/design-system.md`。
- 重构侧栏顶部为全宽搜索框，移除重复的大号「新建对话」按钮；由「自由对话」与可用工作区标题右侧 `+` 就地新建并复用唯一未发送草稿，目录缺失的工作区隐藏 `+`。
- 新增 8 枚统一风格的本地扁平 SVG 助手头像资产（`apps/client/assets/avatars/avatar-*.svg`）与 `AssistantAvatarCircle` / `AssistantAvatarBanner` 组件；在发射台新增输入框上方圆形助手快切胶囊条与下方响应式助手卡片矩阵（等高描述槽位，仅展示后端真实已有助手），同步接入输入区助手选择器、设置助手管理卡片网格与助手编辑弹窗头像选择器。
- 收敛设置侧栏导航为「应用 / 能力与定制 / 系统」三分组（仅保留后端已接通配置页，无占位入口）。
- 验收：Client `dart format`、`flutter analyze --no-pub`（0 issues）、全量 Widget 测试及新增 `test/stage0_neutral_launchpad_test.dart`、深浅主题 `1280×800` / `900×600` 视觉截图复核（`tool/visual_stage0_capture_test.dart`）。Runtime 与通信协议无变更。

## macOS Intel 启动兼容修复（2026-12-15）

- 用户报告 Alpha 应用主线程在创建 Metal 渲染管线时无响应，系统着色器编译服务反复出现 `LLVM ERROR`，重启应用仍复现。复制同一应用，设置 `FLTEnableImpeller=false` 并重新临时签名后，用户确认正常启动；可将问题收敛到 Impeller 渲染路径与故障机图形环境的兼容性，具体驱动/编译器缺陷尚未确认。
- Flutter 3.50.1 锁定引擎 `4d35714800` 的 `FlutterDartProject.mm` 从 Info.plist 读取 `FLTEnableImpeller` 并调用 `boolValue`，缺省为开启；`FlutterEngine.mm` 确认关闭后选用 Skia 的 Metal 后端。首轮 CI 49462778917 在 Apple Silicon 构建完成后因 Flutter 工具 `getValueFromFile<bool>` 读取字符串类型而失败，Intel 作业被取消。改为在 Xcode 构建期按单架构 `ARCHS` 选择两份合法 plist（普通 true、Intel false），其余字段保持一致；CI 检查实际生成 plist 的布尔类型和值。不更改 Flutter、Runtime、Dart 业务逻辑或 Windows/Linux 渲染行为。
- 本地故障机的手工规避已验证；修复后的正式构建、启动与原生操作待 CI 及同机实测。候选 49445934372 的旧 Intel 包不作为最终交付物。版本仍为 `0.1.0-alpha.1`。
- 本地 `git diff --check`、版本一致性、CI 范围测试 4/4、源 Info.plist XML 解析和工作流 YAML 解析通过。WSL 无 Xcode，未执行真实 xcconfig 展开、macOS 原生编译或实窗测试；本次包含 CI 校验变更，PR 按规范人工合并。
- 布尔类型修复 `fe4a5be` 的 CI 49510187624 已通过 Linux/Windows/Apple Silicon，Intel Client 154 项测试全部通过，但原生构建被取消，具体取消原因尚未确认。更新专项 PR #28 的 CI 49508280064 同样在 Intel Client 166 项测试通过后于约 35 分钟作业上限处取消；更早成功的 Intel 作业 152371097272 耗时约 30 分钟。仅将 Intel 桌面 Job 上限从 35 调整为 60 分钟，其他平台、检查、签名与打包条件保持原样；仍需实际原生构建、plist 类型和值及包内 Runtime 验证全部成功。

## 对话导航尺居中与波浪动效（2026-12-10，分支 `feat/timeline-ruler-wave`）

- 将 `TimelineRuler` 调整为对话区右侧垂直居中停靠（`10px` 固定槽距，高度上限为可用高度 78%），宽窗留白 ≥40px 时轨道宽 `32px`，窄窗沿用既有 `contentInset - 2` 不遮挡正文。刻度改为右齐平圆角短条，移除当前轮次外描边框改为略长加亮条，保留待审批、失败与查找命中语义色。
- 新增 `timelineRulerWaveFactor` 余弦衰减函数（半径 `42px`，影响上下约 4 格），鼠标悬停或垂直拖动时刻度平滑向左波浪伸长并轻微增粗（90ms `easeOutCubic`），槽位纵向位置保持固定以避免点歪或密集拖动偏移；系统开启减少动效时直通静态高亮、不扩散波浪。上下「上一轮 / 下一轮」箭头平时透明度为 0，悬停、聚焦或拖动时淡入显示，仍保留原有可点击与无障碍语义。
- 拆出 `apps/client/lib/features/chat/timeline_ruler_callout.dart`，在波峰左侧以抬升浮标卡片（70ms 垂直跟随、`IgnorePointer` 不拦截事件）即时展示轮次、状态标记、密集组范围/真实跳转目标及最多两行提问摘要；无新增依赖，无 Runtime 或协议变更。改动文件行数与类/方法跨度均满足规范（`timeline_ruler.dart` 456 行 / `_TimelineRulerState` 335 行、`timeline_ruler_callout.dart` 144 行、`timeline_viewport.dart` 90 行）。已同步 `docs/design.md`、`docs/design-system.md`、`docs/feature-matrix.md`、`docs/handoff/design-qa-checklist.md`。
- 验证：Client 格式检查与 `flutter analyze --no-pub`（0 issues）通过；`flutter test --no-pub` **147 通过、4 跳过、0 失败**（含新增 `test/workbench/timeline_ruler_wave_test.dart` 与更新后的 `timeline_ruler_acceptance_test.dart`）；千轮长会话测试 `tool/conversation_long_history_test.dart` **1/1** 通过（`open` 839ms、`last-to-first` 683ms、`streaming` 986ms、`switch-away-and-back` 616ms、`return-latest` 297ms，挂载 2–5 条消息，测试进程 RSS 386–478 MiB）。Widget 真实中文字体截图 4 张已逐张复核（浅色静默、浅色波浪悬停含浮标微调后复验、深色失败轮波浪悬停、900×600 窄窗悬停），位于 `apps/client/build/visual-qa/timeline-ruler-wave/`；尚未在原生桌面实窗口实测连续物理鼠标滑动手感与跨平台 CI。
- 2026-12-14 恢复专项，原十个文件完整保存于 `9dbda43`，同步已合入模型服务的 main `944d956`；重新执行导航尺专项验收。
- 2026-12-15 基于整合提交 `97f3f9a`，版本检查、CI 范围测试（4/4）、Dart 格式及 Client 静态分析通过；导航尺交互及千轮长会话专项 7/7 通过。千轮测试分别为打开 1067ms、远距定位 839ms、流式更新 1290ms、切换恢复 949ms、返回最新 345ms，挂载 2–5 条消息，RSS 355–384 MiB。旧截图工具因运行中会话的持续脉冲动画无法 settle，改用有限帧推进，保留交互断言并新增浮标断言；未更改产品动画。深浅主题截图测试 2/2 通过，六张图（1280×800 悬停及未读、900×600 搜索）已逐张复核，导航尺、浮标和搜索定位正常；首批悬停截图品牌图标尚未渲染，不作为品牌资产验收。证据位于 `apps/client/build/visual-qa/timeline-ruler-final/`。完整跨平台 CI 及物理桌面手感仍待验证。

## 模型服务统一配置专项（2026-12-10）

- 独立分支 `feat/model-provider-workbench`，基线 `main` / `619fa13`。目标：统一模型服务商与模型管理，支持任意自定义端点，推理协议与模型目录协议分离；CPA 仅为用户命名的服务商实例。
- A 阶段已实现首批功能：保存前查询 OpenAI / Anthropic 兼容模型目录，用户选择模型并确认上下文及输出上限后批量注册；未知能力不自动推断。Runtime 类型检查、ESLint、构建及全量 63/63 测试通过，包含真实回环目录服务、分页、认证失败及 Pi 注册；Client 静态分析和 900×600 添加向导 Widget 交互回归 1/1 通过。未进行原生实窗视觉验收、真实网关请求或 Client 全量回归，暂不标记 A 阶段验收完成。后续继续统一设置布局、已保存目录刷新、认证方式、模型元数据与能力覆盖、模型级验证和跨平台验收。

- B 阶段已实现统一模型服务设置，相关 Widget 回归 22/22、深浅主题交互与截图用例 2/2 通过；截图环境缺失部分字形，完整视觉验收待补充。
- C 阶段已实现自定义服务商目录协议持久化、已保存凭据刷新、新模型按需批量导入、已发现模型缺失及恢复状态。旧记录无来源标记视为手动模型，刷新不改变既有参数、启停或固定默认模型，失败保留旧结果。Runtime ESLint、类型检查、构建、全量测试 64/64 通过；Client 静态分析及本阶段相关 Widget 回归 5/5 通过。尚待真实网关验证、Client 全量回归、完整视觉及跨平台验收。本次仅支持手动触发目录刷新，后续 D 阶段推进能力元数据和兼容配置。

- D 阶段已实现能力来源、唯一精确匹配的 Pi 目录参考（显式采用）、手动能力覆盖、思考档位映射和部分 OpenAI Completions/Responses 兼容字段。思考档位判断复用 Pi 原生逻辑并纳入 max，关闭档位沿用 SDK 默认映射。Runtime 类型检查、ESLint、构建与全量测试 65/65 通过，新增测试确认 Pi 实际重载思考映射与生成的兼容配置；Client 静态分析与相关 Widget 回归 5/5 通过，git diff --check 通过。非标准第三方目录元数据解析、真实推理请求验证、完整高级配置视觉验收及跨平台验收仍待完成；后续 E 阶段推进模型级验证与对话联动。

- E 阶段实现模型级文本推理验证（显式确认、Pi 原生调用、32 Token 请求预算、12 秒取消信号），结果与连接检查及可用状态分离；补充助手默认思考深度设置并统一对话档位回退。首轮 Runtime 全量 66/66 通过，新增回环测试确认推理请求、失败脱敏、禁用模型拒绝及不创建会话；Client 静态分析通过，首轮全量 143 通过、4 失败、4 跳过；已修复四项回归，相关用例复验 16/16 通过。档位回退最终调整后的 Runtime 全量复验已启动，尚未记录终态；Client 最终全量、真实网关、高级配置完整视觉及跨平台验收留待 F 阶段。尚未提交或推送。

- 2026-12-14 恢复专项：原 51 个变更文件已保存至本地提交 `0484e70`，同步首发构建基线 `bd26e9f`；保留其他专项文档和发布规范。原候选安装包不包含本专项，须完成验收及合并后重新构建。当前进入 F 阶段复验。
- 同步主干后版本检查、CI 范围测试、Runtime Prettier/ESLint/类型检查/构建及 Client Dart 格式/静态分析均通过。目录发现、刷新、Pi 能力映射和短文本推理验证在本地回归中均成功。首次全量 Runtime 复验因执行时限中断；已重新发起完整回归，Client 全量也在执行，未记录完整终态。统一首页入口、客户端说明、架构和 CHANGELOG。先提交草稿 PR 触发四架构 CI，完整回归、视觉复核、真实网关验证仍为验收项，不提前合并。

- PR #25 候选 `4908946` 的 Runtime 67/67、Pi SDK 26/26、Client 专项交互 9/9 通过；六张深浅主题 Widget 截图已核对，未见布局溢出或缺字。五项托管 CI（49320161488）全部通过，首次 ARM64 作业因 Runner 容量取消，重跑成功。PR #25 已合入 `944d956`。真实网关与物理原生交互仍待实测。

## 首次 Alpha 发布候选准备（2026-12-14）

- PR #19 版本管理已通过三平台检查，合入 `bc698a6`，根目录 VERSION 为 `0.1.0-alpha.1`。首发专项基于已同步主干的 #21 候选 `bbc823a`，待安装器与协作规范合并后同步 main。用户明确要求首发支持 macOS Intel，新增 `macos-26-intel` 原生验收及 Flutter x64 官方锁定归档，保持原有检查，按四架构验证 app 与 Node。已有 macOS 脚本包含 Node 双架构校验值，本轮补充 Node 许可证。
- 新增只读手动发布候选工作流，复用 CI；发布 PR 演练打包不归档，main 手动候选构建归档 Windows EXE、macOS ARM64/Intel DMG、Linux tar.gz 及清单。实际四架构 CI、包内测试、第三方许可收口与分发审批待完成。未创建 Tag 或 Release；第五项必需检查待 Intel CI 实测及合入后配置。
- PR #23 初次四架构 CI（49255373948）五项检查全部成功，Windows EXE、两种 macOS DMG、Linux tar.gz 的实际打包步骤及包内 Runtime 检查均通过，PR 演练未上传安装包。PR #21 已合入 `91d321f`。为避免重复串行验收，将 PR #16 原提交合入首发专项，保留分层阅读清单、版本规范、独立 worktree 与五项检查规则；同步当前 main 后对整合候选重新执行五项检查。正式候选归档、安装验收和第三方分发许可仍待完成。
- 整合候选 `7f3117f` 的 CI（49265640356）五项检查与四架构打包全部成功。合并前 main 因 PR #24 前进至 `54f9adc`，保留新版首页及视觉资产，仅处理文档冲突；按严格基线保护复验。

## 公开首页与视觉素材重写（2026-12-14）

- 基于最新 `main`（`91d321f`）在独立文档分支 `docs/rewrite-public-readme` 重写 `README.md` 与 `README.en.md`：顶部使用 `1280×280` 深浅自适应品牌横幅（`<picture>` 切换 `readme-hero.svg` 与 `readme-hero-dark.svg`），去掉下方重复 H1 标题与默认底横线，改由 `<h3>` 标语、精简定位句、4 枚统一徽章（含动态 CI）以及合并语言切换的单行 4 项核心导航衔接；正文突出 Flutter 原生渲染（无 Electron / WebView）与内置 Pi Runtime 差异化定位，补齐 Pi/Flutter/Node.js/Fastify 官方链接、Alpha 状态与版本/变更记录入口、首版范围边界、最简源码运行步骤、BYOK 首次使用引导、精炼技术架构与透明凭据存储现状；统一术语为「工作区」（清理原「工作空间」混用），并在 `README.en.md` 明确注明当前客户端界面仅支持简体中文且标注中文文档链接。
- 更新 `assets/marketing/readme-hero.svg` 并新增 `assets/marketing/readme-hero-dark.svg`：采用 `1280×280` 紧凑画幅，直接复用已确认的 `brand/logo-horizontal.svg` 与 `brand/logo-horizontal-white.svg` 纯路径轮廓（移除原 `<text>` 外部字体依赖与非规范名称）；原始母版与平台图标未修改。
- 使用与主干客户端界面源码一致的 Linux x64 原生 Release bundle，在隔离 `unshare -rm` 挂载命名空间（演示目录映射为 `/srv/projects/`，不含本机个人路径）、隔离 Xvfb、独立数据目录及本地回环示例模型下重新采集两张互补场景截图（各 1440×861，裁去 19px 窗口管理器标题栏，深浅主题窗口均正常退出 `exit 0`）：`workspace-light.png` 展示工作区对话、Markdown 与 TypeScript 语法高亮及右侧 Git 变更对比，`workspace-dark.png` 展示实时 `bash` 工具审批卡片、运行中引导/排队控制与右侧目标脚本文件预览。已视觉逐图核对，无真实用户资料或凭据；示例回复不代表第三方模型能力。
- 同步清理公开后过时文档：`SECURITY.md` 移除「仓库公开后启用」过渡语、`docs/architecture.md` 更新公开状态说明、`apps/client/README.md` 补充前置环境、快速导航与章节层级、`assets/README.md` 同步营销素材说明。
- 已验证：新版深浅主题标题区与中英文 README 在本地 Chromium 渲染检查通过，相对路径、页面锚点、术语及个人路径/凭据规则扫描通过，`node scripts/version.mjs --check` 与 `.github/test-ci-scope.py` 通过。未验证：实际 GitHub 网页实时渲染、本分支 PR 托管三平台 CI 以及 Windows/macOS 原生窗口截图。

## Windows 安装器双安装范围（2026-12-11）

- 独立 `feat/windows-installer-scope` 分支，沿用原 AppId；Inno Setup 7.1.1 提供当前用户与全用户安装范围，继承既有安装范围及目录，拦截另一范围的重复安装；安装后不自动启动，避免提权运行。用户数据目录不变。
- Windows 实机隔离安装器测试 8/8 通过：两种范围分别验证安装、版本回退覆盖、跨范围重复安装拦截、卸载及测试数据保留；使用独立测试标识，不覆盖现有青鸾。完整 Windows x64 Release、包内 E2E 3/3 及正式安装器编译通过，原生版本 `0.1.0+1`，产物 `Qingluan-0.1.0-alpha.1-x64-setup.exe`（56.3 MB，未签名）。完整应用实机安装、UAC 交互和真实会话数据迁移尚未验收。
- 首次完整构建因 Node.js 官方归档下载失败中断，复用 Windows Runner 缓存并校验锁定 SHA-256 后构建通过；安装器脚本以当前 PowerShell 进程的 RemoteSigned 策略执行，未修改系统策略。

## 版本管理专项（2026-12-10）

- 基于 main `619fa13` 创建独立 `chore/version-management` 工作树，将当前开发目标设为 `0.1.0-alpha.1`，保留 v1.0 首版功能范围。根目录 VERSION 为唯一来源，Client、Runtime 和 Flutter 原生数字版本由脚本同步，Windows 安装程序读取完整版本并校验包内 Runtime 与可执行文件数字版本；Client 与 Runtime 版本不一致时拒绝启动。建立 CHANGELOG 待发布区、CI 版本检查及版本变更人工合并约束；未创建发布 Tag 或 Release。
- 版本派生漂移、非法版本及同步检查通过。Node.js 26.13.1：格式、Lint、类型检查、构建及 Runtime 业务测试 63/63、Pi SDK 预研 26/26 通过。Flutter 3.50.1：Dart 格式、静态分析及全量回归 148/148 通过（含双进程 E2E）；工作流 YAML 与自动合并 Bash 语法通过。
- Linux x64 原生 Release 构建成功，包内 Runtime 报告 `0.1.0-alpha.1`，包内 npm 与双进程 E2E 3/3、Xvfb 原生窗口启动/握手/正常关窗 3/3 通过。首次打包因 mise 的 npm 包装脚本不符合官方发行版目录结构失败，使用相同 Node 二进制的完整 26.13.1 发行版复验通过，未修改打包逻辑。此结果不代替实机视觉或发行版兼容性验收。
- 本地专项验收通过；Windows/macOS 原生版本字段由 PR CI 检查，Windows 安装器覆盖升级、签名与真实系统安装仍待验收。构建编号及 Commit 自动注入、独立发布流水线为下一阶段，不提前实现自动更新。详见[版本管理与发布规范](release-management.md)。

## 开源准备：产品首页（2026-12-11）

- 在独立 `chore/open-source-preparation` 分支重写中英文 README，以用户价值、核心特性、快速开始、安全及贡献为主，工程阶段与验收细节保留在专项文档中。明确 Alpha 状态、现有构建入口与未发布安装包的边界。
- 新增 `assets/marketing/readme-hero.svg`，复用已确认的品牌矢量标识路径；品牌使用规范同步记录宣传标语，原始标识和平台图标未修改。
- 2026-12-13 WebCodex 已恢复。使用此前在本机验证的 Linux x64 原生 Release bundle（版本管理分支 `66cd36c`，与主干客户端界面代码一致；差异为版本配置及校验），在隔离 Xvfb、独立 HOME/数据目录和本地演示模型下实际运行 Flutter 客户端及内置 Node/Pi Runtime。三条演示会话成功完成，其中一次文件读取获得批准；深浅主题原生窗口均正常退出（exit 0）。截图各 1600×1000，仅裁去 20px 外部窗口管理器标题栏，保存为 `assets/marketing/workspace-light.png`、`workspace-dark.png`，已检查画面，无真实用户资料或凭据；示例模型回复不作为真实模型能力证明。中英文 README 均加入产品预览。品牌横幅已进行本地 Chromium 渲染，实际 GitHub 页面与 CI 检查仍待核验。
- 开源前仍需完成现有 PR 收尾、托管 CI 实测、安全审计及本地 Runner 注销。仓库保持私有，未创建发布 Tag 或 Release。

## 开源准备：社区规范与 CI 过渡（2026-12-13）

- 新增中英文贡献指南、安全漏洞报告与社区行为规范，以及 Bug、功能建议与 PR 模板；两份 README 同步对外入口。安全报告入口须在公开时启用并核验。
- CI 按仓库可见性过渡：私有同仓库可信 PR 保留专用 Linux/Windows Runner 和 macOS 范围策略；公开后包括 fork PR 在内固定使用三平台 GitHub 托管 Runner。保留锁定 SDK、格式/静态分析、测试、原生构建与包内验收；公开模式停用旧自定义自动合并作业，等待原生分支保护及 Auto Merge 配置。同步工程规范、AGENTS.md 和开源准备清单。
- 本地验收：CI 范围规则 4/4，通过 YAML 解析和 Bash 语法检查；实际范围脚本在 7 种模拟事件下输出预期矩阵，路由表达式的受限模拟覆盖 12 种可见性/事件/贡献来源组合，社区模板和相对链接检查通过。未执行 GitHub 托管环境及 PowerShell 实测；修改涉及 macOS SDK 校验，迁移 PR 仍须明确要求 macOS 检查。上一截图提交 `0562166` 的 Linux、Windows CI 均通过，macOS 未通过，不视为三平台验收。
- 公开模式实际构建、仓库设置、完整历史与资产许可审计、Runner 注销均未完成。修改仅在 PR #22 分支，不变更仓库可见性，不降低合并或发布门禁。

## 开源准备：安全审计收口（2026-12-14）

- 31 个远端引用完成历史扫描。Gitleaks 通过 Ubuntu 软件源临时解包运行，覆盖 141 个提交，报告 0 项发现；此前 12 处疑似凭据均为测试数据。51 个历史图片完成视觉清点与元数据规则检查。22 个 PR、2 条讨论评论及 69 次实际运行的 252 个日志文件完成规则扫描，无已确认真实凭据；主机目录复核均属于 CI 或标准系统账号。当前交接文档已移除个人绝对路径。
- 详细证据、历史隐私风险（历史路径及非 noreply 邮箱）、第三方许可缺口与受控切换备选方案见 [开源准备与切换清单](open-source-readiness.md)。源码公开和二进制分发分别验收；不重写历史、不注销 Runner、不改变仓库可见性，不发布。公开前仍需维护者确认资产权利与历史隐私处置，处理计费导致的 macOS 检查阻塞，完成增量复查及授权切换。

## 开源切换（2026-12-14）

- 维护者要求直接公开仓库，采用受控迁移方案。停用 Actions 与旧自动合并，取消原私有 CI；确认 Linux、Windows Runner 不再忙碌后注销仓库关联，核验数量为 0。GitHub 仓库已切换 Public，Description、Topics 已更新，已启用私密漏洞报告。
- main 已启用原生分支保护，四项 CI 必需检查、严格基线同步、禁止强推与删除、管理员同样受保护。外部贡献者工作流需审批，默认权限只读，禁止 Actions 审批 PR；重新启用 Actions，旧自定义自动合并保持停用。首次公开三平台 CI、开源准备 PR 合并、原生 Auto Merge 与后续 PR 收尾待验收。本次不发布安装包，不重写历史。

- 首次公开托管 CI（49243355330）四项检查全部通过，PR #22 已合入 `05ca9b0`，源分支已自动删除。原生 Auto Merge 已启用；旧自定义自动合并保持停用。版本管理专项同步该主干，保留中英文产品首页及全部托管构建检查，新增产品版本一致性和原生版本字段检查，待当前候选三平台复验。

## 对话底部滚动与导航尺修正（2026-12-09）

- 底部向上轻滚即暂停跟随，手动滚回底部或点击返回按钮后恢复。旧逻辑在离底 36px 内仍会自动回落；回归先复现 8px 滚轮输入被拉回，并验证修复后滚轮、触控板、流式增量与手动恢复跟随。右侧导航尺使用 12px 间距的长短刻线和当前轮次描边，保留悬停、点击、拖动、状态着色及密集标记合并。无新增依赖或 Runtime 协议变更。
- Client 格式、静态分析和全量 **136/136** 通过（含真实双进程用例）；千轮历史压力复验 **1/1**，真实 Node/Pi 工作台走查 **1/1**。深浅主题 Widget 截图 **2/2**，已核对 1280×800 及 900×600 布局、当前轮次框、状态与搜索；证据位于 `apps/client/build/visual-qa/timeline-scroll-and-ruler/`。macOS Debug 构建与隔离启动通过；本机未授权界面自动化，未在原生窗口操作对话滚动及导航尺。跨平台 CI 待验证。

## 对话工作台交互与内容渲染专项（2026-12-09）

- 初始基线 `main` / `c9fdd0b`，独立分支 `feat/conversation-workbench`；F 阶段同步 `main` / `37e818f`，保留 4B 收口改动，合并冲突已解决。最终验收通过后才能将草稿 PR 标记为可评审，不自动合并。
- **A — 轮次聚合：本地验收通过。** 按用户请求聚合连续助手消息，统一「执行过程」折叠入口，保留中间正文及原始消息 ID；成功工具与可展示思考默认折叠，审批、运行中、失败、拒绝及取消可见。最近轮次使用实际会话状态；搜索仍按原消息计数并定位具体正文。未改变 Pi 历史或 Runtime 协议。
- 验证：Flutter 3.50.1 / Dart 3.14.0 格式检查、静态分析通过；Client 全量 95 项通过、4 项因未设置 Node 环境变量跳过；恢复锁定 Node.js 26.13.1 并构建 Runtime 后，补跑 runtime_e2e 与 runtime_process 共 10 项全部通过（覆盖上述跳过项）。深浅主题四种窗口尺寸截图测试 2/2 通过，已抽查 900×600 浅色、1280×800 深色及审批界面；未执行原生 macOS/Windows 实窗口验收。 独立临时 Pi 目录及真实 Node/Pi、HTTP/WS、Git 的工作台回环模型走查 1/1 通过，覆盖流式输出、审批拒绝/允许、Git 检视、续聊与停止；与双进程及基础测试合计 11/11 通过，证据位于 `apps/client/build/visual-qa/conversation-workbench-a/runtime/`。
- **B1 — 代码块渲染：实现及专项回归通过。** 采用 `re_highlight` 0.0.3（MIT），保留原 Markdown 渲染器；围栏语言标识/别名、明暗语法色、Diff、行号、超过 24 行折叠、全文复制和未知语言原文展示。可见代码超过 48,000 字符时不执行同步高亮，保留原文；静态分析无问题，消息渲染测试 7/7 通过；独立代码块视觉测试 2/2 通过，抽查 1280×800 明暗主题 Java/Diff 与 900×600 长代码折叠截图，证据位于 `apps/client/build/visual-qa/conversation-workbench-b/`。
- **B2 — 工具分类与输出渲染：本地验收通过。** 按 Pi 原生工具请求参数分类展示文件、搜索、Shell；扩展工具保留原始 JSON。命令/参数/输出独立复制，长内容默认预览前 12 源码行且最多 2,000 字符，支持展开；Shell 基础 ANSI 前景色和粗体随主题渲染，复制去除 ANSI 控制序列。Runtime 实时与历史统一依据 Pi 工具真实截断元数据，不按文本长度误报。Client 全量 107/107、Runtime 全量 54/54 通过；工作树原安装的 Pi 1.7.0 与锁文件不一致，按锁文件 npm ci 恢复 1.8.0 后 Runtime 版本断言及双进程集成 10/10 通过；双端静态检查、构建及格式检查通过。独立工具截图测试 2/2 通过，已检查 900×600 明暗工具摘要、搜索和终端输出，证据位于 `apps/client/build/visual-qa/conversation-workbench-b2/`。暂不推断退出码、耗时和精确搜索计数；文件跳转与工作区导航联动待后续。
- **C — 阅读导航尺与滚动稳定性：本地验收通过。** 长会话在既有阅读列边距内展示轮次导航、悬停摘要、实际失败/审批/搜索状态，点击、拖动、上下轮次定位；密集标记按高度合并并说明范围与真实跳转目标。阅读位置以消息 ID 和行内偏移恢复，流式新增内容不强制跳回底部；手动折叠与流式更新区分，收起代码及日志后保持按钮可见。验收修复长代码收起后操作按钮移出视口，并提高深浅主题导航标记对比度。Client 全量 113/113 通过（含真实双进程集成），最终导航专项与独立截图测试合计 8/8 通过；实际测试 60 轮可变高度历史、1,000 个轮次导航标记压缩（不等同 1,000 轮真实消息渲染性能）、四种窗口尺寸切换、80 行代码折叠。截图证据位于 `apps/client/build/visual-qa/conversation-workbench-c/`，抽查 1280×800 明暗悬停/新内容、900×600 明暗搜索联动；原生实窗口及极长会话帧率/内存待综合实测。未改变 Runtime 协议。
- **D — HTML 静态产物与源码预览：本地静态范围验收通过。** 复用既有检视器，HTML/HTM 围栏及工作区文件主动打开产物页，默认源码，行号、高亮、复制与静态渲染切换，文件可通过现有 Runtime 只读接口重新读取。采用 `html` 0.15.7 与 `flutter_widget_from_html_core` 0.17.2，不使用 WebView；静态清理限制标签、属性、行内样式及复杂度；外部浏览器通过独立随机回环端口/路径、2 分钟有效期及 CSP sandbox 加载清理后的快照和内联样式表，不暴露 Runtime 路由或凭据。Client 全量 119/119 通过（含真实双进程集成），产物/消息渲染/视觉专项 15/15 通过，Chrome 无头真实浏览器渲染及外部资源探针 1/1 通过（探针请求数 0）。修正等宽字体的中文回退，使用支持中英文的测试字体复验；截图证据位于 `apps/client/build/visual-qa/conversation-workbench-d/`。工作区刷新目前由 Widget 测试使用模拟文件接口验证，原生系统浏览器启动及系统字体回退待综合验收。此阶段仅静态预览，不支持 JavaScript、多文件资源、完整 CSS 的应用内呈现及交互页面，后续需单独技术评审；不将完整浏览器能力标为已交付。
- **E — 输入与执行控制：本地验收通过。** 复用 Pi 1.8.0 原生 `steer` / `followUp`、`queue_update` 与 `clearQueue`，不另建调度器。输入区独立引导和排队入口、真实分类队列摘要、展开与全部取回；停止及结算未消费文本回收，显式取回合并现有草稿，不自动执行。仅支持普通文本，沿用本轮配置，不接受附件、文件引用或斜杠命令；队列策略沿用 Pi，未新增单条取消或跨重启持久化。Runtime 新增队列提交/取回接口、详情快照及 `session.queue`，客户端保留请求期间更新的队列快照；修复后续用户消息错误继承首条附件元数据的问题。Runtime 全量 56/56 通过（含真实 Pi 审批、引导优先、后续消息消费与停止恢复专项 2/2），Client 全量 122/122 通过（含双进程集成），双端格式/静态检查及 Runtime 构建通过。独立队列截图测试 2/2 通过，生成 1280×800 与 900×600 明暗主题运行中/停止待取回共 6 帧，已抽查宽窄布局及恢复操作；证据位于 `apps/client/build/visual-qa/conversation-workbench-e/`。原生窗口与实际 IME、异步扩展极端竞态和跨进程队列恢复不在此次本地验收范围。
- **F — 首轮综合验收（修复前）。** 同步 main 后 Client 124/124、Runtime 60/60、Pi SDK 预研 26/26 通过；双端格式/静态检查、Runtime 构建、Client 锁文件校验通过。将无本地状态写入的队列命令移至独立 `SessionQueueApi`，避免聊天状态管理类超过工程约束，Client 静态分析及输入/队列专项复验 10/10 通过。深浅主题与原有视觉检查、真实 Chrome 静态 HTML 隔离共 13/13 通过，生成 133 张对照图，证据位于 `apps/client/build/visual-qa/conversation-workbench-f/`；抽查 900×600 对话、搜索导航、队列、产物预览及 Shell 输出。上述截图为 Flutter Widget 环境，不代表原生桌面验收。
- **F 首轮发现的合并阻塞（已修复，保留原始测量记录）：** 1000 轮、2000 条真实构建历史的 Widget 压力测试（含可变高度正文、周期性折叠代码）首次打开耗时 63.8s、远距离导航耗时 45.3s/377 次 pump，进程 RSS 从 1867 MiB 到 2752 MiB，最终仅挂载 5 个消息 Widget；首次拖动终点在尺内 1px，不能严格对应第零轮，已校正压力用例终点，不能把首次定位断言失败直接归因为生产导航错误。测试进程计时与 RSS 不是原生帧率/应用内存基准，且首轮测试与其他任务并发；校正终点的独立复验 1/1 功能断言通过（首次打开 53.8s，末轮→首轮 27.4s/378 次 pump，20 次增量更新 1.02s，切换恢复 0.34s，返回最新 56.8s；挂载 2–5 个消息 Widget，测试进程 RSS 1956–4044 MiB）。性能仍不合格，需改进首次定位与远距导航后复验；不将测试进程 RSS 当作应用内存或内存泄漏证据。真实工作台走查两次均在续聊后未找到预期回复，Runtime 已完成、5 次模型请求、会话 8 条消息、无 Runtime stderr；具体根因未确认，停止等后续断言未走完，不标为通过。保留 opt-in 压力及走查，不能跳过或弱化断言来宣称验收合格。已创建 [草稿 PR #13](https://github.com/lighterEB/qingluan/pull/13)，阻塞项修复与复验后才允许评审/合并。
- **F 修复及最终本地验收：通过。** 根因一为普通 `SliverList` 像素远跳逐步布局中间消息；采用锁定的 `super_sliver_list_fork` 0.5.1（MIT）以真实行索引直接定位，保持原滚动控制器、消息 ID 与行内阅读锚点，跳转后依据实际布局确认位置。千轮用例增加每次定位后至少 90% 列表项仍未测量的断言，不只验证最终挂载数。最终独立复验：首次打开 704ms / 3 pumps，末轮→首轮 819ms / 15 pumps，20 次增量更新 1566ms，切换恢复 618ms，返回最新 289ms / 12 pumps；挂载 2–5 个消息 Widget，测试进程 RSS 382–448 MiB。相比修复前首次打开 53.8s、跨千轮 27.4s、返回最新 56.8s，远距定位明显改善；增量更新与切换恢复本次耗时未改善，不将测试进程指标当作原生应用帧率或内存。根因二经真实回环诊断确认回复已正确写入，列表处于 0/79px、未跟随底部；修复显式跟随意图与布局变化的区分，保留用户主动阅读和搜索导航行为，新增短会话切换恢复后续聊增长的回归。最终真实 Node/Pi、HTTP/WS、Git 工作台走查 1/1 通过（流式输出、审批拒绝/允许、Git 检视、续聊、停止）；千轮压力 1/1，Client 全量 125/125（含双进程集成），静态分析、格式、锁文件校验及深浅主题/真实浏览器专项 13/13 通过，截图位于 `apps/client/build/visual-qa/conversation-workbench-f-fix/`。Runtime 未变更，沿用首轮 Runtime 60/60、Pi SDK 26/26 的实测记录。原 PR #13 更新修复，保持草稿直至新提交的跨平台 CI 核验完成，不自动合并。
- **F 主干主题专项集成复验：本地通过。** 修复提交 `03fd40f` 的 GitHub Actions `48276050135` 首次 macOS 任务被取消，重跑后 Runtime/Client、Windows、macOS 三项均通过。此后同步 `main` / `f791f95`（PR #10），解决 `composer_actions.dart`、设计系统与进度三处冲突，将主干无填充及无边框输入样式移入已拆分的 `ComposerSurface`，保留原生队列、统一组件主题与 Windows 标题栏适配。Client 全量 133/133（含双进程集成），格式/锁文件/静态分析通过，深浅主题工作台、队列、导航、产物截图及千轮测试合计 9/9 通过，真实 Pi 工作台 1/1 通过；千轮并发复验首次打开 1174ms、末轮至首轮 1200ms、返回最新 571ms，保留至少 90% 项未测量断言。证据位于 `apps/client/build/visual-qa/conversation-workbench-f-theme/`。本次合并无 Runtime 源码改动，原提交 CI 结果不能代替新合并提交的 CI；PR #13 继续保留草稿，待新基线三项通过。
- **输入区窄宽工具栏修复（2026-12-09）：本地验收通过。** 初版只覆盖短标签的空闲场景；复核在 1080×768、检视器停靠时发现长工作区名及执行中的引导／排队仍会造成换行。改为单行布局，优先保留右侧操作，允许工作区和模型名称省略并悬停查看全文；窄宽下助手和思考以带提示的图标呈现。新增回归验证长名称在空闲及执行中不换行、工作区菜单可打开、排队不停止任务。Client 格式、静态分析、锁文件校验及全量 **135/135** 通过（含真实双进程用例）。深浅主题队列与取回截图测试 **2/2**，已核对 1080×768 停靠画面，证据位于 `apps/client/build/visual-qa/composer-toolbar-responsive/`。macOS Debug 构建、原生启动和发射台截图通过；本机无辅助功能授权，未在原生窗口操作停靠及队列，Windows 实窗未复验。未改动 Runtime 或协议。
- **对话窗口综合优化专项（2026-12-09，分支 `feat/chat-window-polish`）：本地自动化与 Widget 视觉验收通过。**
  - **Runtime 与协议同步**：新增去重 WS 事件 `session.activity`（`requesting` / `thinking` / `responding` / `preparing_tool`，来源 Pi SDK 1.8.0 原生事件，不伪造进度），拆出 `session-event-activity.ts`；`TimelineMessage` 与 `tool.end` 可选透传 Pi/上游原生 `thinkingLevel`、`durationMs`、`usage`（缺失省略、不按时间差推算）；实时与历史用户/助手时间戳统一优先取 Pi 原始消息时间戳并归一化为 ISO 字符串。已同步 `docs/protocol.md`。
  - **流畅滚动与性能治理**：在 `ScrollPositionWithSingleContext.pointerScroll` 层实现 `LinearWheelScrollController`，桌面离散鼠标滚轮采用短时 `Curves.linear` 匀速插值并支持连续叠加、反向/拖动/程序跳转即时打断，精密触控板小步幅、Ctrl/Meta 组合键与系统减少动效直通；将滚动偏移/阅读锚点移出 `SessionsState` 至非通知式 `SessionScrollStore`；工作台/顶栏/侧栏/输入区改为细粒度 `select` 订阅；新增 `ChatDeltaBuffer`（首包即时、24ms 窗口合批、边界立即 flush）；`NumberedCodeSource` 缓存高亮结果；`TimelineMessageList` 修复条件包裹 `ScrollConfiguration` 导致切换会话重挂载的问题；拆分 `assistant_message_block.dart`、`composer_status_bars.dart`、`turn_activity_bar.dart`、`message_timestamp.dart`、`copy_feedback_button.dart` 等模块，改动文件及 `build()` 均满足行数约束。
  - **交互与视觉精修**：用户气泡外下方与助手末段元信息行展示本地化时间戳（Tooltip 展示完整时间与可选真实耗时/思考档位/Token）；对话 5 处与检视器 3 处统一采用共享 `CopyFeedbackButton` 就地对勾与 Tooltip 反馈，移除复制 SnackBar；无思考无工具轮次不再渲染空执行过程行，多段助手仅末段展示元信息，思考区改为淡底+左侧竖线平滑展开，工具细节去嵌套边框并展示真实 `durationMs`；活跃轮次以单一 `TurnActivityBar` 播报真实阶段与轻量呼吸点；查看过的终态（`completed`/`stopped`/`failed`）在切换离开会话或新建草稿后在客户端按 `(sessionId, revision)` 归位 `idle`（活跃态不归位，时间线结果与错误横幅保留，顶栏隐藏非归档 `idle` 芯片）；输入区工具栏统一中性色突出发送主焦点、`full_access` 外框红边警示、`/`/`@` 补全改 `OverlayPortal` 悬浮不撑高 Dock、队列项加语义色标与底距、`LaunchPad` 浮窗检视器保留品牌引导、阅读列 inset 改为按主舞台宽度计算并在显示导航尺时隐藏系统滚动条、助手/模型/思考菜单补勾选与 `>8` 项模型搜索过滤、首次空列表展示加载态而已有消息静默刷新、超限恢复重试失败展示错误反馈。
  - **本地实测结果**（Node.js `26.13.1`、Flutter `3.50.1` / Dart `3.14.0`）：Runtime 格式/ESLint/类型检查/构建及全量单测 **62/62** 通过；Client 格式（171 files）/静态分析（0 issues）及全量测试 **145/145** 通过（含真实双进程 E2E 与新增 10 项对话窗口专项回归）；千轮压力 `tool/conversation_long_history_test.dart` **1/1** 通过（`open` 896ms、`last-to-first` 759ms、`streaming` 1192ms、`switch-away-and-back` 632ms、`return-latest` 342ms，挂载 2–5 条消息且 >90% 项保持未测量，测试进程 RSS 378–454 MiB）；真实双进程工作台走查 `tool/runtime_workbench_test.dart` **1/1** 通过（含终态离开归位验证）；深浅主题多尺寸截图 `tool/visual_chat_polish_capture_test.dart` **1/1** 通过，生成 6 张截图至 `apps/client/build/visual-qa/chat-window-polish/` 并全部逐张视觉复核。
  - **Windows x64 原生构建与启动/退出验收**（独立 NTFS 目录 `C:\temp\qingluan-win-qa`，Windows Node `v26.13.1`、Flutter `3.50.1`、VS 2022 BuildTools，证据位于 `apps/client/build/visual-qa/chat-window-polish-windows/`）：`flutter pub get --enforce-lockfile` 与 `flutter build windows --release --no-pub`（266.4s）成功，产物包含 `qingluan.exe`、`node.exe`（`26.13.1`）、`runtime\dist\main.js`、`node_modules\npm\bin\npm-cli.js`（npm `11.20.0`）及 `LICENSE.nodejs`。指向 Release 打包产物的 Windows `test/runtime_e2e_test.dart` **3/3** 通过（含包内 npm CLI 独立启动、双进程全闭环 E2E、启动/退出重叠无残留）；Windows 原生 Dart VM 下 `chat_window_polish_test.dart` 与 `chat_composer_polish_test.dart` **10/10** 通过。浅/深色分别以独立 `QINGLUAN_DATA_DIR` / `PI_CODING_AGENT_DIR` 启动 `qingluan.exe`：浅色 `windowMs=891 / nodeMs=404 / dbMs=1047 / dwmDark=0 / titleRgb=(243,243,243)`，深色 `windowMs=909 / nodeMs=278 / dbMs=910 / dwmDark=1 / titleRgb=(32,32,32)`，均确认子进程来自包内 `Release\node.exe`、存在 `FLUTTERVIEW` 且 `WM_CLOSE` 后客户端（exit code 0，177–183ms）与 `node.exe`（178–202ms）干净退出无残留。
  - **未验证边界与已知环境限制**：
    - 本机当前 Windows 屏幕分辨率为 `960×600` / 100% 缩放（可用区域 `960×552`，`GameViewer Virtual Display Adapter` + `Intel Iris Pro Graphics 5200`）。该环境下无法完成 `900×600`～`1440×900` 四尺寸原生客户区截图，且 `PrintWindow(PW_RENDERFULLCONTENT)`、`CopyFromScreen` 与 `BitBlt(SRCCOPY | CAPTUREBLT)` 对 `FLUTTERVIEW`（Impeller `OpenGLESSDF`）均抓到纯白 `RGB(255,255,255)`；已与此前在 `1920×1080` 成功截图的旧 `main` 同版本 `qingluan.exe`（`qingluan-theme-f371973.iPhcra`）做同机 A/B 对比，结果完全一致（同样 `title=(32,32,32)`、`center=(255,255,255)`），可排除本次改动引入的新抓帧问题，但新分支的 Windows 实窗像素观感仍需在恢复 `1920×1080` 等正常显示分辨率后复核。
    - Windows 上执行既有 `tool/runtime_workbench_test.dart` 已连通包内 Runtime、收到流式正文并弹出 `ApprovalRequestCard`（`waitingApproval`），但在断言 `cwd` 时因脚本第 55 行 `${root.path}/workspace` 混用正反斜杠未匹配 Windows 规范反斜杠路径而失败（属原有测试脚本路径拼接问题，未改动）。
    - 尚未实测真机物理鼠标滚轮阻尼、精密触控板、60/120Hz 物理帧率、系统中文 IME、剪贴板图片/拖放、系统减少动效动态切换、屏幕阅读器、macOS 原生构建/启动及真实外部 LLM 厂商字段差异；暂未提交推送与创建 PR。
- **对话窗口验收问题修复（2026-12-10，`feat/chat-window-polish`）：六项针对性修复完成。**
  - 长模型 ID 自适应省略并保留完整提示，消息元信息移除整行透明度（浅/深色 `inkMuted` 对 `sheet` 的计算对比度 4.55:1 / 4.77:1）；断连清除瞬态阶段、重试和压缩提示，未知阶段显示「执行中」。窄窗发射台品牌引导与快捷提示在检视器左侧独立滚动，输入区仍跨底部整列。Windows 工作台测试使用系统路径分隔符。
  - 保持原协议及依赖不变；将聊天状态归并移入 `ChatState`，跨工作区和检视器同步移入 `chat_workspace_sync.dart`，`ChatNotifier` 从 466 行收口至 384 行。导航尺与千轮测试改为命中实际用户气泡，同时核对真实阅读锚点，不降低懒加载、位置恢复及可交互性断言。
  - 最终 Client 格式检查（182 文件）、静态分析及全量 145/145 通过；千轮压力、WSL 真实双进程工作台与 Widget 视觉专项均已通过。千轮测试首次打开 935ms，末轮至首轮 846ms，20 次增量 1263ms，切换恢复 631ms，返回最新 330ms，挂载 2–5 个消息 Widget，至少 90% 列表项未测量，测试进程 RSS 352–400 MiB；不代表原生帧率与应用内存。Runtime 源码本轮未修改，沿用上一轮 62/62 及 Pi SDK 26/26 验收记录。
  - Windows 独立 NTFS 工作树的 Client `lib`/`test`/`tool` 与当前分支逐文件一致，包内 Runtime `dist` 与 WSL 构建一致；Windows 原生 Dart VM 专项 18/18 通过，含真实 Node/Pi 工作台及此前失败的 `cwd` 断言。未重新构建修复后 Windows Release 或复验原生窗口像素；macOS 原生构建/启动及真机输入、物理滚动等仍待补验。真实中文字体 Widget 截图 6 张逐张复核，位于 `apps/client/build/visual-qa/chat-window-polish-repair/`。
  - 已同步架构、协议、设计、设计系统、功能矩阵及 handoff 组件、QA 清单和视觉验收说明；封版 v5.9 HTML 原型保留为历史基线，新增真实运行行为以更新后的设计规范为准。工程终检另发现 `_ChatComposerState` 410 行、`_MessageTimelineState` 440 行，均超过单类 400 行限制，属于本分支既有待收口项，本次未扩大修改范围。未提交、推送、合并；工程规模及原生平台验收仍为合并前检查项。
- **对话窗口工程规范收口（2026-12-10，`feat/chat-window-polish`）**：队列提交与取回归入 `composer_submit.dart`，时间线视口独立为 `timeline_viewport.dart`，行内阅读锚点恢复归入 `timeline_find_scroll.dart`；`_ChatComposerState` 410→388 行、`_MessageTimelineState` 440→394 行，修改范围内普通文件与类未再超限。无新增依赖、无协议或用户交互语义变化。Client 格式检查（183 文件）、静态分析、全量 145/145 及千轮历史、真实双进程工作台、Widget 视觉专项 3/3 通过。真实中文字体六张截图与上一轮逐像素一致，证据见 `apps/client/build/visual-qa/chat-window-polish-final/`。千轮首次打开 909ms、末轮至首轮 717ms、20 次流式增量 1217ms、切换恢复 712ms、返回最新 372ms；2–5 个消息 Widget 挂载，RSS 400–480 MiB 为测试进程数据。Windows x64 Release 重建成功（152.1s）；首次打包因临时 PATH 缺少已安装 Node.js 失败，补齐环境变量后通过，未改打包逻辑。独立 NTFS 副本的 Client 源码、测试、工具目录及包内 Runtime dist 与 WSL 工作树逐文件一致，包内 Node.js 26.13.1、npm 11.20.0 及 Runtime 核验通过；Windows 专项 24/24 通过（含包内真实双进程工作台）。独立临时数据目录中浅色、深色配置分别在 1298ms、1135ms 检测到主窗口、包内 Node 子进程及 SQLite 数据库；正常关闭分别耗时 247ms、288ms，退出码均为 0，Runtime 无残留。原生视觉脚本被 PowerShell 执行策略阻止，未修改系统策略；当前显示环境为 960×600（可用高度 552px），完整原生像素、实窗交互、系统输入及物理滚动仍未验收。此前两处类规模阻塞已解除；macOS 原生及跨平台 CI 待验收。未提交、推送或合并。
- **对话窗口专项主干整合（2026-12-10）**：专项代码已提交 `3aaee95`，同步 main `24cdb6c`（Linux 原生工程 PR #12、导航尺与滚动修复 PR #15），解决时间线与四份设计/进度文档共五处冲突。保留轻滚离底暂停跟随、手动滚回底部恢复跟随、紧凑刻线及选中描边，同时保持线性滚轮动画、索引式懒布局和已拆分视口；持续呼吸动画场景沿用既有有限帧测试，不放宽滚动断言。格式检查（183 文件）、静态分析、Client 全量 148/148、千轮历史/真实双进程/Widget 视觉专项 3/3 通过；六张对话窗口固定场景截图与整合前逐像素一致。千轮首次打开 1061ms、末轮至首轮 796ms、20 次流式更新 1295ms、切换恢复 733ms、返回最新 342ms，实际挂载 2–5 个消息 Widget。证据见 `apps/client/build/visual-qa/chat-window-polish-integrated/`。本次未修改 Runtime、依赖或 main 的 CI 工作流；整合后原生三平台 Release 与生命周期检查交由 PR CI，原生实窗视觉及物理输入仍未验收。
- 未验收：当时的专项基线尚未纳入 Linux 原生工程；更新后的 main 已包含 Linux，三平台 CI 尚需针对本次整合验收，实窗口、系统 IME、外部浏览器系统打开与系统字体回退、队列异步扩展极端竞态及跨重启恢复仍待实测或后续设计。单条消息和工具的原生耗时按可用字段展示；整轮耗时及变更统计待可靠运行时记录支持，不以消息间隔伪造。
## 已完成的阶段

| 阶段 | 成果 | 当前状态 |
| --- | --- | --- |
| 项目立项 | 产品范围、技术栈、架构、协议原则、工程和文案规范 | 已建立 |
| 品牌 | 青黛金色主标识、静态资产和平台图标 | 已入库；Windows 启动页轻量入场已验收，macOS/Linux 待验收 |
| 阶段 3 定向原型收口 | v5.9 桌面交互原型封版与 140 项[功能映射基线](feature-matrix.md) | 已封版 |
| SP-01～SP-09 | Pi SDK v1.6.1 核心能力（流式、取消重试、持久化并发、分支迁移、审批、认证、压缩、扩展资源、队列/MCP）隔离验证 | 26/26 预研测试通过 |
| SP-10 | Flutter 3.50.1 / M3 / 中文本地化 / Dart 拉起 Node 子进程基线 | 基线测试通过 |
| **阶段 4A（核心可运行闭环）** | **内置 Node Runtime（`apps/runtime`）**：loopback `127.0.0.1` Fastify HTTP+WS 服务、Bearer Token + Origin 鉴权、`node:sqlite` 持久化、Pi SDK 多会话隔离、实时事件流、`abort()` 停止、`tool_call` 异步审批闸门、自由对话与工作区工具隔离、文件预览与 Git 本轮/已有变更对比、服务商/凭据/模型/设置与诊断 API。<br>**桌面 Client（`apps/client`）**：M3 工作台（252px 侧栏、LaunchPad 启动页、单草稿跨模式保留、22px 悬浮输入框与 Enter/Shift+Enter/IME 规则、流式气泡、折叠工具卡、审批卡、默认收起的可调宽检视器、独立设置工作台）。 | 已完成 |
| **阶段 4B-1（执行与上下文补全）** | **项目可信门控（`P05-03/04`）**：Runtime 接入 Pi `ProjectTrustStore` 与 `projectResourcePolicy`（`ask`/`deny`）、`PUT /api/workspaces/:id/trust` 与空闲会话重载；Client 主工作区可信确认横幅与权限页工作区信任管理。<br>**上下文压缩与超限恢复（`P03-03/04/06`）**：`POST /api/sessions/:id/compact`、WS `session.compaction` 事件桥接、时间线单行压缩状态与超限/失败恢复卡片、检视器手动压缩与可选保留重点。<br>**上下文文件预览与思考显隐（`P03-07/08`、`P01-09`）**：`GET /api/sessions/:id/context-file` 白名单预览、`AGENTS.md`/`SYSTEM.md`/`APPEND_SYSTEM.md` 来源与作用分类展示、外观页「显示思考过程」开关。 | 已完成 |
| **阶段 4B-2（`@` 文件引用、`/` 命令菜单与附件输入 + 工具权限与独立打包修复）** | **Runtime**：Fastify `32 MiB` 请求体上限、`ModelSummary.supportsImages` 与自定义模型图片能力、`prepareMessageAttachments` 与 `qingluan:message-attachments` 历史持久化、`GET /api/commands`（内置命令 + 按可信状态动态枚举 Pi `/skill:<name>`）；三档工具权限（初始 `always`/`high_risk`/`disabled`，后在对话工作台专项升级为 `always`/`high_risk`/`full_access` 并将旧 `disabled` 迁移为 `always`）、统一实时事件与历史消息 ID 及 `tool.start` 归属。<br>**Client & macOS 打包**：集成 `file_selector`/`desktop_drop`/`pasteboard`，实现 `@` 工作区文件补全、`/` 命令菜单与多选/拖放/剪贴板附件、非视觉模型发图拦截与提交失败草稿保留；新增输入框权限菜单、修复首轮提交竞态覆盖与工具卡片状态展示；新增 `scripts/bundle-macos-runtime.sh` + Xcode Build Phase 自动嵌入 Node.js 26 与精简生产 Runtime 并签名，优先从包内加载并补齐 GUI `PATH`。 | **代码与自动化验证通过**（见下方实测与未验证项说明） |
| **工程清理** | Client 启动时传入真实应用版本，诊断页不再显示默认值；用户可见中文统一走 ARB，移除冗余的压缩提示状态；根 README、客户端 README、架构文档、协议文档同步实际进度；`message-attachments.ts` 的历史附件映射、`session-events.ts` 的内容提取拆为独立纯函数模块，并明确协议文档为附件限制的语义来源。 | 已完成，双端格式、静态检查、构建与测试通过 |
| **设计规范系统（DS 1.0）** | 新增 `docs/design-system.md` 与 `docs/prototypes/qingluan-design-system.html`，建立设计原则、三层令牌、图标体系、组件与布局规范、差距分析与调整方向；`docs/handoff/` 提供 P0/P1/P2 工程交付资产（Dart 令牌、7 个 I4 SVG、映射表、组件规格、QA 清单）。 | 文档与资产已交付 |
| **视觉规范首轮落地（P0/P1 部分）** | 建立 `app/tokens.dart`（间距/圆角/阴影/动效/字体栈具名常量）；`theme.dart` 补全 L2 表面令牌至 23 项并接入字体栈与排版阶梯；引入 `flutter_svg ^2.5.1`，新增 `app/icons.dart` 语义入口并注册 7 个 I4 SVG 资产，替换发送、新建会话、工作区、工具审批等高频图标；输入区改双层细边框 + `QingluanElevation.md`；状态芯片补图标与状态色，`design-system.md` 差距状态同步更新。 | 格式、静态检查与 25 项测试通过；当时受 SPM 环境限制，后续构建复验见下 |
| **视觉规范第二轮落地（可见改造）** | 引入 `lucide_icons_flutter ^4.0.5`（MIT、IconData）全量替换 78 处通用图标，零残留 Material Icons；37 处散落圆角收敛到 `QingluanRadius`；5 处 InkWell 接入 hover/pressed 令牌；发射台按 v5.9 重做（品牌头 + 3 条快捷提示，点击填入草稿并同步输入框，新增 ARB 文案与 widget 测试）；消息区底部 96px 渐变淡出层由 `timelineAwayFromBottomProvider` 驱动，接入 `QingluanMotion`。`QingluanSurfaceColors` 拆出 `surface_colors.dart`（theme.dart 291→98 行）。`design-system.md`、`architecture.md`、`icon-mapping.md` 同步。 | 格式、静态检查与 26 项测试通过（含新增发射台交互测试）；后续构建复验见下 |
| **阶段 4B-3 首批（助手与资源管理）** | **Runtime**：新增 `assistants` 表与 `sessions.assistant_id`（迁移 v3）；`AssistantStore` 提供助手 CRUD、内置默认助手保护、复制与名称唯一校验；`resolveAssistantDefaults` 将会话显式选择 > 助手默认 > 应用默认的模型与思考深度写入轮次快照，助手提示词经 `appendSystemPrompt` 注入，`skillIds` 通过 `skillsOverride` 过滤可用技能；新增 `/api/assistants`、`/api/resources`（技能/扩展/包发现、本地安装与卸载、启停、`/reload`）及 `resources.reloaded` 事件。<br>**Client**：设置工作台新增「自定义」分组下的助手与扩展面板（助手列表/编辑/复制/删除、技能多选、模型跟随应用默认；扩展包导入/卸载、技能与扩展启停、重载状态提示），首批发射台输入区新增助手选择（当时联动清空模型覆盖，现已改为保留显式选择）。 | 格式、静态检查与 Runtime 29/29、Client 38 通过（+3 跳过） |
| **阶段 4C（Windows 部分）** | Win32 桌面工程、按 DPI 的最小窗口、包内 Node.js 与生产 Runtime、按用户 Inno Setup 安装程序；安装、覆盖升级、卸载保留用户数据、启动与退出已在本机验证。 | 安装包未签名；干净系统、ARM64、原生拖放/粘贴/IME、物理缩放拖动及 macOS/Linux 实机交互未完成 |
| **阶段 4C-1（Linux 本地验收）** | GTK x64 原生 Release、包内 Runtime、900×600 窗口约束及普通关窗；仓库外带空格目录运行通过。 | PR #12 三项 CI 通过并合入 main；实机交互、发行版兼容与安装分发待完成 |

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
- **macOS Release 实窗口 GUI 巡检与公证分发**：macOS Release 独立打包、签名校验与脱仓运行时启动已验证，待补 Finder 双击实窗口 GUI 视觉巡检及公证分发验证；Pi SDK 1.8.0 升级和退出链路未在 macOS 复验。
- **Windows 与 Linux 桌面构建与打包**：Windows x64 原生构建、仓库外启动/退出、按用户安装程序的安装/覆盖升级/卸载保留数据已在本机验证；安装包签名、干净系统、ARM64、原生拖放/系统粘贴/IME 和物理缩放拖动仍待验收。Linux x64 原生 Release、包内 Runtime E2E、仓库外运行及 Xvfb 下正常关窗通过；原生 CI 已接入并通过；实机交互和安装分发待完成。
- **外部真实 LLM 服务商与系统钥匙串安全存储**：当前验证基于本地模拟 SSE 服务商完成；真实远程服务商模型响应差异与 OS 原生安全凭据存储（macOS Keychain、Windows Credential Manager 等）待补。Pi 1.8.0 已提供可注入 `CredentialStore` 的入口，但迁移尚未实现。
- **阶段 4B-4 合并与阶段 4C 能力**：扩展包管理 PR #5 已通过三平台 CI；扩展命令与交互请求、独立包更新管理留待 v1.1。命令面板、快捷键、会话内查找、数据管理与脱敏诊断已通过三平台 CI 并合入 main；4B 专项收口 PR #11 已通过三平台 CI 并合并。Linux 最小窗口约束已在 X11 验证，三平台分发验收仍待完成。macOS 与 Windows 最小窗口已调整为 `900×600`；Windows 已在 150% 缩放下核对最小跟踪尺寸，窄窗检视器改为浮窗卡片，物理拖动与 macOS 实机仍待验收。
- **视觉性能与无障碍验收**：局部模糊待性能实测，菜单与弹层阴影、屏幕阅读器、系统缩放和三平台视觉巡检仍需专项验收。

### 已确认的后续决策

- **Markdown 与代码块渲染**（`P01-07`）：当时选择 `flutter_markdown` 并按 M3 主题定制代码块。原包停维后已迁移至社区维护的 `flutter_markdown_plus`，见下方依赖升级记录。
- **关闭窗口时的任务处理**（`P08-14`）：使用「返回应用 / 停止任务并退出」，默认返回应用，不做退出后后台继续运行；重启同样明确提示会停止任务。Windows 已在原生窗口验证，macOS 待实机复验。
- **Windows / Linux 平台工程**：在阶段 4C 推进。Windows 与 Linux 已加入工程和打包规则；Linux x64 本地原生验收与 PR #12 原生 CI 通过，已合入 main。

### 工程清理复验

清理后重新实测：Runtime `format:check`、`lint`、`typecheck`、`build` 通过，`npm test` 18/18、`npm run test:spikes` 26/26；Client `dart format` 无变更、`flutter analyze` 无问题，默认 `flutter test` **25 通过 + 3 跳过**（新增应用版本与 pubspec 一致性测试；跳过的仍是双进程 E2E 与两项 SP-10 进程测试，需环境变量）。未重新运行 `flutter build macos --release`、实窗口 GUI 巡检、Windows/Linux 构建、真实服务商请求或性能测量。

### 设计与实现核查修正（2026-11-29）

- Git 列表限制在所选工作区，未跟踪文件预览校验真实路径并限制读取大小。变更按本轮开始前的快照分组，分组只表示检测时间。
- Runtime 接入请求体校验，保留业务错误码。服务商有活动任务时，客户端和 Runtime 都锁定配置与凭据修改。
- 窄窗优先给输入区留空间，可主动打开检视器并在宽窗恢复原有宽度。固定模型不可用时保留选择并提示切换，思考档位显示与提交一致。
- 支持引用消息到草稿、显示工具输出截断、展开文件目录并复制相对路径。同步深浅主题语义色、输入区阴影、等宽字体及标题字号规则。已拆分超过行数上限的工作台测试。
- Runtime 格式、Lint、类型检查、构建与集成测试通过（26/26），Pi 预研测试 26/26。客户端格式、静态检查及测试通过（39/39，包含真实 Dart ↔ Node 双进程用例）。
- macOS Debug 和 Release 均通过构建。Debug 实窗口在深浅主题下核查 1024×768 布局及打开检视器的操作，输入区与操作按钮完整可见。Release 主程序与包内 Node 均包含 arm64、x86_64 两种架构，最低系统版本为 13.5。签名校验通过，Apple Silicon 原生与 Rosetta 下均脱离源码目录启动包内 Runtime。物理 Intel Mac 与公证分发待验收。

### 阶段 4B-3 首批复验（2026-11-29）

- Runtime：`format:check`、`lint`、`typecheck`、`build` 通过；`npm test` **29/29**（新增助手 CRUD 名称校验/内置保护/复制、助手默认模型与提示词在提交时生效并写入轮次快照、资源目录本地安装/卸载/重载 3 项）。
- Client：`dart format` 无变更、`flutter analyze` 无问题、`flutter test` **38 通过 + 3 跳过**（新增助手与扩展面板渲染、内置助手不可删除、导入与重载入口 2 项）。
- 视觉核查：以 1200×900 浅色主题渲染助手与扩展面板快照，确认标题栏、卡片、开关与操作按钮无重叠、溢出或截断；测试环境缺少中文字体，字形以占位方块呈现，未作为字体验收依据。真实 macOS 窗口巡检仍待补。

### 阶段 4B-3 首批修正（2026-11-30）

- 助手技能在 Pi 补齐来源后按完整标识过滤；工作区技能还绑定发现路径，不替换成同名资源。会话命令目录在资源重载前后使用相同过滤规则。旧工作区技能标识需重新选择，用户级选择不变。
- `/api/resources` 保留配置停用的技能与扩展（`enabled: false`），启停后即时反映配置；已打开会话可在空闲后通过 `/reload` 应用新配置。
- 输入区底部留白不再透出消息，「回到底部」按钮不受渐变覆盖。发送或审批成功后，仅对应会话回到最新位置；销毁时间线时清理回调，不更新可观察状态。
- 助手与资源目录跟随当前会话或未提交草稿的工作区；自由对话不继承其他草稿的工作区。助手编辑器可移除不可用技能，并保留、标注不可用默认模型。会话摘要补全 `assistantId`。
- 分离会话管理操作与输入区工具栏构建；涉及的手写文件低于 500 行硬上限，较大的 `session-manager.ts`、`composer.dart` 和 `assistants_pane.dart` 仍处于预警区间。
- Runtime：格式、Lint、类型检查、构建通过；集成测试 **31/31**，Pi 预研 **26/26**。
- Client：格式和静态检查通过；测试 **42/42**，包含 Dart ↔ Node 双进程用例与 SP-10 进程用例，无跳过。组件交互覆盖回到底部、发送和审批、不可用模型展示与技能移除。
- macOS：Debug、Release 构建通过。一次增量 Release 构建的外层签名校验失败；移出旧 `.app` 并单独重建后，原产物与脱仓副本均通过 `codesign --verify --deep --strict`。主程序与包内 Node 均为 arm64 / x86_64，脱仓副本在极简 `PATH` 下通过 Runtime 就绪、健康检查与正常退出验证。
- 当前会话未获得截屏与界面自动化权限，本次未完成 macOS 实窗口视觉巡检；Windows/Linux 平台、公证分发与真实远程服务商均未复验。

### 对话工作台专项（2026-11-30）

- 暂停阶段 4B-3 余项。本轮完成助手 Markdown 正文、横向表格与代码复制、图片缩略图和放大预览；外部图片须主动加载。返回按钮靠近输入框上沿，首要操作固定在底栏右下角。
- 工具权限改为「每次询问（默认）／自动审批／完全访问」。完全访问仅会话级、需提示确认，不随草稿切换目录、分叉或延续到新会话；旧 `disabled` 迁移为 `always`。Runtime 在接受消息时冻结本轮审批策略，工作区信任及系统权限不变。
- Runtime：格式、Lint、类型检查、构建通过；集成测试 **39/39**，Pi 预研 **26/26**。Client：格式、静态分析及 **45/45** 项测试通过，包含 Dart ↔ Node 双进程测试。
- macOS Debug／Release 构建、Release 深度签名和包内 Runtime 冒烟通过。通过原生暗色发射台截图核对输入框底栏和默认权限；系统未授予界面自动化权限，完成对话、图片和权限菜单的实际组件交互测试，未在原生窗口点击复验。
- 使用本地 OpenAI 兼容模型在临时数据目录验证两轮真实请求：Markdown 回复含标题、表格和代码围栏；图片续聊识别测试图颜色，历史保留原始附件。另一次真实回复尝试调用工具时，Runtime 按默认档位挂起并等待审批。测试未改动开发者现有数据或设置。

### 依赖升级与桌面布局（2026-11-30）

- Markdown 迁移至社区维护的 `flutter_markdown_plus` 1.0.12，移除已停维的原包。按新版图片回调适配，保留代码复制、横向表格、文字选择及外部图片须主动加载的边界。
- Runtime 升级至 [Pi SDK 1.7.0](https://github.com/earendil-works/pi/releases/tag/v1.7.0)（2026-11-27 发布）。上游移除安装／更新上报及对应开关，其他分析设施仍存在；不等同于没有任何遥测或网络请求。握手与诊断显示当前版本，缺失时不伪造旧版本。
- 对话输入框居中，最大宽度 680px，消息阅读宽度不变。外观页改为最大 720px 的紧凑设置组，开关行用圆角悬停；侧栏略收窄。
- 格式、静态检查与构建通过；Runtime **40/40** 集成用例、Pi **26/26** 预研用例、Client **45/45** 用例（含真实 Dart ↔ Node 双进程）通过。用本地模型复验 Markdown 流式回复与图片续聊，历史保留原始附件。
- macOS Debug／Release 构建通过，Release 深度签名、包内 Runtime 就绪、健康检查及退出通过。原生临时入口截图核对浅色外观页布局；悬停、开关点击和宽窄输入框通过组件测试，未在系统界面用鼠标复验。Windows／Linux 未执行。

### 开发期 CI（2026-11-30）

- 新增 [GitHub Actions CI](../.github/workflows/ci.yml)，对 `main` 的拉取请求、推送和手动触发执行双端检查，包括真实 Dart ↔ Node 进程测试。Runtime 编译只服务于测试，不生成桌面应用包。
- 客户端仍在完善，暂不接入桌面构建矩阵、签名、公证、产物上传或自动发布。阶段 4B-3 及后续平台交付范围不变。

### 工程结构整理与文档同步（2026-11-30）

- **最小职责拆分**：消除全仓全部 9 个 `>= 400` 行严重预警文件与 3 个逼近/超过 100 行的函数。Runtime 拆出 `agent/session-execution.ts`、`settings/custom-providers.ts`、局部 `registerApiRoutes`，并将 `attachments-and-commands.test.ts` 拆为 `attachments.test.ts` 与 `commands-and-skills.test.ts`；Client 拆出 `composer_submit.dart`、`composer_suggestion_panel.dart`、`workbench_banners.dart`、`assistant_editor_dialog.dart`、`install_package_dialog.dart`，利用 `chat_detail_merge.dart` 分离详情合并逻辑，拆分 `reduceChatSessionEvent`、`models_pane` 默认模型卡片与 `phase_4b2_test.dart`。当前全仓手写 `.ts` / `.dart` 源文件及测试文件均 `< 400` 行（Runtime 源码仅 `session-events.ts` 361 行、`session-context.ts` 309 行处于 300–399 预警区间；Client 源码 16 个文件处于 300–382 行预警区间），函数 `< 100` 行，类 `< 400` 行，Flutter `build()` `< 150` 行。
- **硬编码与冗余清理**：Runtime 抽取 `fs-utils.ts`、`request-schemas.ts` 与 `SETTINGS_KEYS`，`PI_SDK_VERSION` 改从已安装的 `@earendil-works/pi-coding-agent` 包元数据读取，补充超时/截断/长度/默认令牌等具名常量，合并历史内容提取并清理未用导出与死方法；Client 清理未用/重复 ARB 键并迁移界面可见中文至 `app_zh.arb`，`tool_call_card.dart` 改用 `QingluanFonts.mono`，统一 `context.surfaces`、`activeWorkspaceId`、`providerApiOptions`、`runtimeConnectionLabel` 与 `thinkingLevelLabel`，移除未用状态字段与重复测试桩。
- **文档与代码对齐**：以现有代码为准同步 `docs/architecture.md`、`docs/protocol.md`、`docs/design-system.md`、`docs/handoff/README.md`、`docs/handoff/component-specs.md`、`docs/handoff/icon-mapping.md` 与本页（修订已升级的 `disabled` 权限旧描述及设计令牌/布局实测数值）。
- **验证与未复验范围**：在 Linux/WSL2 环境（Node.js `26.12.1`、Flutter `3.50.1` / Dart `3.14.0`）实测 Runtime `format:check`、`lint`、`typecheck`、`build`、`npm test`（**41/41**，含新增 40 字符上限助手更新拒绝与复制截断唯一性用例）、`npm run test:spikes`（**26/26**）全部通过；Client `flutter gen-l10n`、`dart format --output=none --set-exit-if-changed lib test`（98 文件）、`flutter analyze --no-pub`（0 问题）、`flutter test --no-pub --reporter expanded`（**45/45**，含真实 Dart ↔ Node 双进程 E2E）全部通过。本轮未重新执行 macOS 构建/签名/实窗口 GUI 巡检及 Windows/Linux 打包。

### Windows 桌面工程（2026-12-04）

- 使用锁定版本 Flutter 生成 Win32 工程，集成品牌图标、青鸾标题和按 DPI 计算的最小内容区（当时为 1024×768，2026-12-05 调整为 900×600）。正常关闭窗口时等待 Runtime 退出；有任务运行时的退出确认仍待实现。
- Profile／Release 安装步骤按目标架构校验官方 Node.js 归档，在 `qingluan.exe` 同目录放置 `node.exe`、生产 Runtime 和桌面依赖。已单独执行 CMake 打包脚本，生成 x64 与 ARM64 Runtime。x64 包内 Node 与 Runtime 脱离仓库通过 Dart ↔ Node 测试；首次并行验证有一次等待就绪超时，单独复跑通过，整包冷启动仍待验收。ARM64 核对二进制架构，未执行。
- Windows 客户端格式、静态分析与 **47/47** 测试通过，包括附件选择、包内路径和启动与退出重叠时的子进程清理。Runtime 格式、静态检查、构建及 **26/26** 项预研测试通过；集成测试 **37/41** 通过，4 项因本机不允许创建符号链接失败，未跳过或放宽断言。
- 当时本机仍未安装 Visual Studio C++ 工具链，也未启用开发人员模式，`flutter build windows --release` 在插件符号链接检查处停止；原生编译、真实窗口尺寸和交互、完整目录脱仓启动、签名与安装程序均未验收。构建步骤见[客户端 README](../apps/client/README.md)。后续已在工具链就绪后完成原生构建和安装程序验证，见下方 2026-12-05 记录。

### Windows 启动、退出与压缩反馈复验（2026-12-04）

- Windows x64 Debug／Release 原生构建通过。Release 在开发机和脱离仓库的完整目录中均能启动内置 `node.exe`。实测一次 Runtime 在应用启动约 42 秒后才开始监听，重建后另一次超过 60 秒未就绪。Windows 就绪等待上限调整为 2 分钟，其他平台不变。修正后用本机现有数据启动，约 33 秒就绪；在就绪前关窗也能取消启动并清理进程。冷启动较慢的原因当时未定位，未覆盖未安装开发工具的干净系统；2026-12-05 的分段测量见下。
- 原 Release 收到 `WM_CLOSE` 能正常停止 Runtime，但强制结束客户端会留下 Node；`flutter run` 的 `q` 走进程终止而非正常关窗。保留 HTTP 优雅关闭，并以 Client 专用 stdin 管道关闭作为异常退出兜底。原生复测关窗、强制结束及 `flutter run` 按 `q`，均确认所属 Node 进程退出。
- 附件测试改用官方文件选择平台接口替身，mise 路径按原生分隔符构造。手动压缩失败只保留会话时间线恢复卡；1264×581 的组件测试验证不重复弹出底部提示，发送按钮仍可命中。
- Runtime 格式、静态检查、构建、集成测试 **42/42**（含符号链接与父进程管道关闭用例）及预研 **26/26** 通过；Client 格式、静态分析和测试 **48/48** 通过。150% 缩放下，原生 `WM_GETMINMAXINFO` 回报 1558×1208 px 最小外框（含边框与标题栏）。屏幕锁定，未操作资源管理器物理拖放、系统图片粘贴、微软拼音候选确认或鼠标拖动窗口；未复验 macOS。

### Pi SDK 1.8.0 与依赖安全（2026-12-05）

- Runtime 升级至 [Pi SDK 1.8.0](https://github.com/earendil-works/pi/releases/tag/v1.8.0)（2026-12-03 发布）。已核对破坏性变更：本仓库的 `SessionManager.open` 均显式传入 `sessionsDir`；未使用 `getShellConfig()`，未依赖 OpenRouter 图片 API 重命名；MCP 未启用。
- `npm audit` 由升级前的 1 high / 3 critical 降为 **0**。Pi 1.8.0 仍固定 `minimatch` 11.0.9，另以 `overrides` 固定到 11.0.10，修复 GHSA-3924-r96c-gp9w；打包产物已确认使用 11.0.10。
- 修复测试子进程继承外部 `QINGLUAN_CLIENT_STDIN=1` 导致的就绪握手误失败；在青鸾自身会话内运行 Runtime 测试时不再被父进程管道标记干扰。
- Runtime `format:check`、`lint`、`typecheck`、`build` 通过，集成测试 **42/42**、预研 **26/26**；Client 格式与静态分析通过，测试 **48/48**；使用打包后的 `node.exe` 与 `runtime/dist/main.js` 复跑双进程 E2E **2/2**。macOS 未在本轮复验。
- 剩余的 `flutter pub outdated` 仅为常规版本更新（`desktop_drop` 0.9.2、`go_router` 18.1.5、`material_ui` 1.12.0 等），未发现安全公告；暂不在发布前升级。

### Windows x64 安装程序与冷启动分段（2026-12-05）

- 新增 `apps/client/windows/installer/qingluan.iss` 与 `scripts/build-windows-installer.ps1`，使用 Inno Setup 7.1.1 生成按用户安装程序（无需管理员）。产物 `Qingluan-<version>-x64-setup.exe` 约 53.3 MB，安装到 `%LOCALAPPDATA%\Programs\Qingluan`，创建开始菜单「青鸾」快捷方式；用户数据仍在 `%APPDATA%\Qingluan`，卸载不删除。安装包当前未签名。
- 本机实测：1.0.0 静默安装成功；用 1.0.1 安装包覆盖安装（应用二进制未变，仅验证安装器升级路径）后注册版本为 1.0.1、仅保留一个卸载项；卸载后安装目录、快捷方式和卸载项均移除，测试数据目录中的标记文件与 SQLite 保留，现有 `%APPDATA%\Qingluan` 文件数 12 → 12 未变。安装版使用包内 `node.exe`，关窗后 Runtime 约 0.4–0.5 秒退出。
- 冷启动分段（150% 缩放、已安装目录）：首次运行窗口约 1.9 秒出现、node 进程约 0.7 秒启动，Runtime 从 spawn 到监听 **16.9 秒**；同一安装随后两次为 **2.45–2.6 秒**。覆盖升级文件后的首次运行 Runtime 启动 **17.8 秒**。窗口均在 2.4 秒内出现，慢点集中在 Runtime 进程首次加载，判断与系统或安全软件扫描、文件缓存有关；尚未在干净系统或关闭安全软件条件下复测。
- 窗口缩放（当时规范）：150% DPI 下请求 1024×768 物理像素时，原生最小外框为 1558×1208、客户区 1536×1152（1024×768 逻辑像素）；1800×1208 物理窗口下布局完整。2026-12-05 已调整为 900×600，见下。
- 系统剪贴板 Ctrl+V 已在原生窗口通过合成键盘事件验证，中文「青鸾粘贴验收」与 ASCII 均正确进入草稿；未用真实键盘手工复验。原生拖放、微软拼音 IME、鼠标物理拖动窗口仍需人工验收。
- 未完成：安装包签名、SmartScreen、干净 Windows、ARM64；macOS 退出链路未复验。

### 窄窗尺寸与检视器浮窗（2026-12-05）

- Windows 与 macOS 最小内容区由 1024×768 调整为 **900×600**。Windows 150% DPI 下请求 600×400 物理像素时，原生最小外框 **1372×956**、客户区 **1350×900**（900×600 逻辑像素），可放入 1920×1080 与 1366×768@100% 的可用区域。macOS 仅修改配置，未实机复验。
- 检视器在宽度不足以停靠时改为右侧浮窗卡片（最大 420 逻辑像素，圆角、描边、阴影），保留侧栏与检视器打开状态，不再静默隐藏或自动收起侧栏；宽窗恢复停靠并保留用户宽度，关闭按钮与顶栏切换状态同步。
- 输入区工具条把附件按钮并入可换行选项组，900×600 下附件仍在首行，不再单独落到第二行。
- Client `dart format`、`flutter analyze` 通过，测试 **48/48**，新增 900×600 布局与浮窗/停靠切换回归；Windows Release 重新构建并在 900×600 下截图核对。
- 安装包 `Qingluan-1.0.0-x64-setup.exe` 已用新构建重建，安装机制未变，未再次执行干净系统安装。macOS 未构建；物理拖动、系统缩放与真实键盘交互仍未验收。

### 窗口居中、侧栏状态与设置（2026-12-05）

- Windows 首次打开按主屏可用区域居中，初始尺寸受可用区域约束，仍保留 900×600 最小内容区。150% DPI 原生验证窗口中心与工作区中心一致（两轴偏差 0px）；macOS 沿用现有居中逻辑，未复验。
- 侧栏执行中与已完成分别显示播放图标和圆形对勾，并提供悬停状态说明；空白会话不再同时在顶栏和发射台显示同一标题。同一条助手消息内连续成功的工具调用默认折叠，失败、运行中或审批不折叠进成功分组。
- 模型页移除服务商 Chip 列表，使用可搜索下拉并支持全部／已配置、模型名称或 ID、启用状态筛选；空间允许时默认模型和思考深度同排。服务商导航支持搜索，已配置优先并显示滚动条；设置内容列（不含导航）最大 720px。
- 新增可选启动计时。Windows x64 重建后的第一次实测：窗口约 2.0 秒出现，Client 启动子进程耗时 55ms，Runtime 从配置导入到服务及 SDK 模块导入结束约 28.8 秒（该段累计 CPU 时长增加约 2.3 秒），随后初始化约 2.7 秒、开始监听约 0.06 秒；握手约 31.7 秒。两次热启动握手约 2.5–2.6 秒。慢点已定位到模块加载，尚未确认底层 I/O 等待来自文件缓存、系统扫描还是其他因素；未改超时阈值或安全设置。
- Windows Release 构建通过，在 900×600 原生窗口截图核对发射台、模型页和服务商页；Client 格式、静态分析、测试 **52/52**（含设置筛选、图标状态切换及工具分组）；Runtime 格式、静态检查、构建、集成测试 **42/42** 通过。按用户安装包已重建（53.4 MB、未签名），未重跑安装升级与卸载。

### Windows 冷启动文件 I/O 复查（2026-12-05）

- 保持同一套 x64 Release（Node.js 26.13.1、Pi SDK 1.8.0），每次使用临时数据目录。完整 Release 复制到新目录后，首次 Client 握手约 **24.0 秒**，同目录第二次约 **2.3 秒**。未禁用安全软件，未更改超时。
- 使用 Node 官方 `node.fs.sync` 跟踪，单独用同一个 `node.exe` 启动 Runtime：新复制的 Runtime 文件首次就绪约 **15.8 秒**，1,898 次同步 `open` 累计 **13.0 秒**；同目录再启约 **1.9 秒**，同样的 1,898 次 `open` 累计约 **54 毫秒**。新的目录若通过 NTFS 硬链接指向已访问过的同一批文件，就绪约 **2.1 秒**，`open` 累计约 **66 毫秒**。耗时差异主要在新文件的首次打开，不是目录名、读取文件内容、SQLite 或模型请求。
- 单独导入 Pi SDK 公共入口（不启动青鸾服务）：新复制的一份依赖首次导入约 **12.3 秒**，1,570 次同步 `open` 累计约 **10.3 秒**；已访问过的文件导入约 **1.4 秒**。此对照说明 Pi SDK 的依赖加载即可复现主要延迟。Windows Defender 实时防护处于开启状态，但当前非管理员权限无法启动 WPR 的 FileIO 与 Defender 扫描跟踪，当日尚未取得文件系统层证据；后续归因见下节。

### Windows 冷启动归因：Defender 实时打开扫描（2026-12-06）

- 解锁并经管理员授权，仅对记录器提权；使用 Microsoft Defender 性能记录与 Node `node.fs.sync` 同时采集，以普通用户运行同一 `node.exe`、同一份 Runtime 和临时数据目录。新复制依赖首次启动 **41.8 秒**（PID 1648），同目录再启 **2.4 秒**（PID 3332）；两次均有 1,898 次 Node 同步打开，累计 **36.86 秒 → 76 毫秒**。
- Defender 为首次启动的 PID 在该副本的 `runtime/node_modules` 下记录 **1,928 次**未跳过的 `RealTimeScan / OnOpen`，累计 **36.34 秒**，这些扫描区间互不重叠；第二次启动同范围内 **0 次**。按时间戳对齐，同步文件打开和扫描区间约 **33.6 秒**重叠（约占首次打开耗时 **91%**）。扫描耗时最高的是 `typebox`（约 10.0 秒）、`@earendil-works/pi-coding-agent`（约 6.0 秒）和 `@earendil-works/pi-ai`（约 3.1 秒）。由此确认：在该机器和这次复现中，Defender 对新依赖文件执行的实时打开扫描是冷启动的主要原因，不是会话数据库或模型请求。
- 跟踪已停止，未修改 Defender 设置、超时或应用代码；原始 ETL 与节点轨迹只保存在本机。该结论不代表其他 Windows 环境的所有慢启动都来自 Defender。下一步在防护保持开启的条件下，评估减少就绪前实际打开的模块文件，并以新复制目录的首次启动时间验收，不以热启动代替。

### Windows 安装包 Runtime 冷启动优化（2026-12-06）

- Windows Profile／Release 打包仅调整暂存副本的 Pi SDK 包根导出，使用锁定版本 1.8.0 随包发布的合并入口。生产依赖与版本不变，开发态、macOS 和 TypeScript 编译流程不变；未改 Defender 设置、启动超时或就绪定义。
- Defender 开启、同批新目录对照：用同一个最终 Release 的 `node.exe` 和 Runtime，仅切换 Pi SDK 入口，同步打开由 **1,898 次降至 399 次**，Runtime 就绪由 **54.7 秒降至 6.6 秒**。高系统负载下的原型配对为 **97.7 秒 → 19.0 秒**，另一次高负载合并入口样本约 34 秒；耗时随主机负载变化，不作为固定上限。原生 Windows x64 重新构建后首轮 Client 握手 **17.6 秒**，关窗后 Runtime 正常退出。
- Runtime 格式、Lint、类型检查、构建通过；开发态及使用合并入口的完整集成测试各 **42/42**。最终 Release 的 Dart ↔ Node 双进程测试 **2/2**。Windows x64 安装包已用最终产物重建（53.4 MB，未签名）；本轮未重新安装。ARM64、macOS 和干净安装环境未实测。

### 桌面优先交互修复（2026-12-06）

- 窄窗检视器限制在输入区上方，发送／停止保持可用；Esc 关闭并恢复焦点。宽窗继续停靠，保留用户宽度与侧栏状态。新建对话打开浮窗时仍保留草稿和输入。
- 侧栏折叠和设置往返保留可见搜索条件，支持清除与无匹配提示。未保存的服务商设置或密钥输入在切换服务商、切换设置分类及返回对话前需确认，密钥输入不额外持久化。
- 关窗、主动退出或重启前实时核对任务状态；有任务或状态未知时默认返回应用，确认才关闭 Runtime。重启的新进程尚未就绪时仍可取消启动并退出。
- Client 格式、静态分析及测试 **58/58** 通过。Windows x64 Release 在 150% 缩放、900×600 原生窗口检查浮窗与输入区，用本地模拟模型确立一项实际活跃任务：正常关窗弹出确认，取消后任务进程继续运行，确认后客户端和 Node 都退出。Windows 安装包已重建，未签名，本轮未重新安装。未实机验收 macOS、真实 IME 或系统图片粘贴。

### 桌面启动页（2026-12-07）

- 首次打开先显示青鸾启动页，沿用内置 Runtime 进程管理；WebSocket 首次连接成功后立即展开工作台，不等标识动画播完。进入工作台后的断连或重启继续显示当前界面，不退回启动页。
- 青鸾标识上移淡入一次，下方显示真实状态与不定进度；减少动效时只显示静态标识和文字。首次启动失败留在原页，支持查看错误详情及重试。
- Windows x64 Release 构建、900×600 原生窗口截图及交互通过。使用临时数据与包内 Runtime，模拟启动延迟和首次错误：可确认就绪前看不到工作台、重试成功后出现工作台、启动中关窗后没有残留 Node。客户端格式、静态分析和测试 **61/61**（首次并行构建时双进程测试超时，构建结束后以 `--concurrency=2` 复跑通过）。Windows 安装包已重建，未签名，本轮未重装；macOS 未实机复验。

### Windows 启动转场掉帧修正（2026-12-07）

- 同一 Windows Profile 对照采样：在 150% 缩放下，连接后首批帧偶发明显栅格化等待。原整窗淡入加缩放的三轮峰值约 0.43–0.53 秒，改成纯色遮罩淡出的三轮峰值仍约 0.35–0.57 秒；不把遮罩当作性能修复，也不归因于 Runtime 启动慢。
- 保留启动页标识入场与等待反馈，取消启动页退出和工作台初次进入的整窗动画。连接后直接呈现工作台；设置与对话往返沿用原有路由。没有增加等待、改超时或更换渲染后端。
- Client 格式、静态分析和测试 **61/61** 通过，新增工作台首次路由零转场时长断言。Windows x64 Release 在独立目录构建，900×600 原生窗口确认启动页切入工作台及启动中关窗清理 Node；未中断正在运行的旧版。安装包已重建，未签名，本轮未重装；macOS 未实机复验。

### 启动页预载工作区与会话列表（2026-12-07）

- WebSocket 首次连通后在启动页并行加载工作区与会话列表，两份列表就绪再显示工作台；失败留在原页，重试只重新请求列表。启动保持新建对话，旧会话正文按需读取；不恢复整窗转场或增加等待。
- 初次列表加载由启动页负责，进入工作台后由既有重连流程刷新；避免首屏重复拉取，忽略旧连接返回的列表。组件回归验证两个请求都须完成、首次各请求一次、不预载正文和失败可重试。
- Client 格式、静态分析及 **63/63** 项测试通过；Windows x64 Release 构建、正常启动与退出通过。另以延迟会话响应的独立临时数据夹具，原生 900×600 窗口确认加载提示与历史列表已在工作台出现时可见。Windows 安装包已重建，未签名、未重装；macOS 未实机复验。

### 桌面视觉验收专项（初轮交付，2026-12-08）

- 以 v5.9 和 `431dc40` 为基线，保留接手时的面板、侧栏、气泡及交互调整。统一正式会话阅读／输入列宽 760px、发射台 680px；复验检视器宽窗停靠、窄窗浮窗和焦点恢复；外观页按 224px 导航、860px 主体收敛。四个逻辑尺寸的深浅主题共 38 组原型／Flutter 渲染对照，差异见[设计 QA 清单](handoff/design-qa-checklist.md#专项复验记录2026-12-08)。
- 真实 Flutter／Node／Pi 回环走查通过：新建、添加工作区、流式、拒绝不落盘、允许才写入、Git 差异和文件预览、切换工作区及恢复会话和草稿、续聊与停止。修复切换后旧工作区文件正文残留、单行文件误记两行、添加首工作区和断连时审批快照归并等问题；停止请求和 Runtime 确认的停止状态分开显示。未改变权限策略、协议或依赖。
- Client 格式、静态分析和最终默认回归 **73/73** 通过；独立截图测试 **2/2**、Runtime 工作台走查 **1/1**。Runtime 格式、Lint、类型、构建通过；默认测试 **44/44**、预研 **26/26**。Windows x64 Release 构建与包内 Runtime **9/9** 通过；两套主题下独立窗口正常关窗后包内 Node 均退出。
- 当前桌面捕获未取得 Flutter 内容，Windows 双主题四尺寸原生画面、宿主输入法／粘贴／拖放／文件选择、macOS/Linux 及真实外部模型仍未验证。长会话性能、系统对比度和无障碍不由截图推定。证据、构建和改动留在独立工作树，未提交、合并或推送；详见[交付报告](handoff/desktop-visual-acceptance.md)。

### 最终整改与合并准备（专项独立验收通过，2026-12-08）

- **P0-1 主动停止语义**：Runtime 与 Client 基于结构化 `stopReason === 'aborted'`、会话状态及 `agent_settled.aborted` 区分主动停止与执行失败，不匹配英文错误文案；通过 `qingluan:message-aborted` / `qingluan:approval-resolution` 持久化停止与被阻断审批终态。Client `MessageOutcomeBanner` 对主动停止显示中性「已停止生成」并可按需展开「诊断信息」，保留已生成正文与工具记录；工具调用新增 `cancelled` 终态且拒绝／取消终态不被晚到的 `tool.end` 覆盖。
- **P0-2 工具审批体验**：拆分独立 `approval_request_card.dart` 与 `approval_param_view.dart`；协议载荷新增可选真实 `cwd`、`approvalPolicy` 及 `approval.resolved.toolCallId`。卡片展示工具名、真实工作目录、当前策略与明确权限边界（「工具以当前应用进程权限运行，审批不等同于操作系统沙箱。」）、可读可复制 Shell 命令／文件写入预览、可切换完整 JSON 参数，以及允许、拒绝（含可选原因）与停止任务；等待审批时工具条显示 `等待审批`（`pending_approval`）。
- **P1-3 工作台顶栏**：新增 `workbench_top_bar.dart`，恢复真实工作区、Git 分支与变更入口按钮；复用 Inspector 数据流并按 `(workspaceId, sessionId)` 缓存与静默加载，避免轮询及 `context.updated` 引发的重复 `git/status` 请求；非 Git 仓库或自由对话隐藏 Git 元素，窄窗按重要性依次收缩。
- **P1-4 Git 检视器**：Runtime 隔离 `staged` 与未跟踪文件 Diff；Client 拆分 `git_diff_viewer.dart`，将同时存在暂存／工作区变更的文件展开为独立条目并标注 `暂存区` / `工作区` / `未跟踪`，增强选中态（主色左指示条 + 底色 + 描边）、目录／文件名分层显示、复制差异与整行红绿高亮；刷新后自动清除已失效的 Diff 预览。
- **P1-5 输入框与 P1-6 Markdown**：收敛 `QingluanElevation.composer` / `composerDark` 与内边距（保留 760px / 680px 列宽与发送／停止行为）；修复 `message_markdown.dart` 因独立 `material_ui` 主题导致 `flutter_markdown_plus` 默认回退丢失字体栈与深浅主题色的问题，并实证测试字体 `wqy-zenhei.ttc` 不含 `U+2022` 而 Windows 原生 `msyh.ttc` 包含 `U+2022`。
- **P2 设置视觉密度**：拆分 `settings_nav.dart` 与 `settings_theme.dart`，统一按钮、开关、搜索框、下拉框、分段按钮与筛选芯片的圆角、高度与 `QingluanFonts.sans` 字体栈，统一各设置页标题为 `titleLarge`（20px / w600）；保留 860px 外观内容区与全部既有功能。
- **验证与独立证据（`apps/client/build/visual-qa/rectify-20261208/`，原有验收资产完整保留）**：
  - Runtime：`format:check`、`lint`、`typecheck`、`build` 通过，集成／单元测试 **47/47** 通过。
  - Client：`dart format --output=none --set-exit-if-changed`（120 文件 0 变更）、`flutter analyze`（0 issue）、完整测试 **81/81** 通过（含双进程 E2E 与 SP-10，0 失败 0 跳过）。
  - 真实 Runtime 工作台走查 `tool/runtime_workbench_test.dart` **1/1** 通过（6 张检查点截图）；四尺寸深浅主题截图 `tool/visual_qa_capture_test.dart` **2/2** 通过（38 张 PNG + 15 张对比拼图，使用 `msyh.ttc` + `consola.ttf`）。
  - Windows x64 Release 已重建并校验归档至 `rectify-20261208/Qingluan-Windows-x64-Release-rectified.zip`（18,477 项，89 MB）；包内 Runtime E2E **9/9** 通过；`WindowsWindowQa.exe` 浅／深主题均正常启动、拉起包内 `node.exe`、初始化隔离 SQLite 并在 `WM_CLOSE` 后 `client_exit=0`、`child_exited=true` 无残留进程。
  - 仍未实测项：当前非交互式 Windows 桌面 GDI 捕获仍返回空客户区（`interior_sample_colors=2`）且桌面高度钳制在 600px，未取得 Windows 原生合成画面与 >600px 原生缩放截图；真实外部模型服务商、宿主 IME／粘贴／拖放、macOS/Linux 实窗口与安装包签名均未实测。工作树改动未提交、未合并、未推送。

- 独立验收：最终整改关键回归 25/25、Flutter 静态分析 0 问题、Dart 格式检查 120 文件 0 变更；核查停止、审批、检视器、Markdown 和设置的渲染截图。Windows 构建输入清单 316 项全部一致，Release ZIP SHA-256 一致。专项通过，不等同于发布验收。
- 集成：Windows PR #2 已合入 main（`3546e3c`），三项 CI 均通过。视觉专项已在 `feat/desktop-visual-acceptance` 形成完整提交 `3539641`，接入最新 main 时无冲突。最终集成验证及 PR 结果以 GitHub 实际检查为准；原生交互、真实外部模型及发布安全门槛仍待完成。

- 集成后本地复验（Node.js 26.13.1、锁定 Flutter SDK）：Client 格式与静态分析通过，完整回归 81/81；Runtime 格式、Lint、类型、构建通过，默认测试 47/47、预研 26/26；独立 Runtime 工作台走查 1/1。跨平台 CI 与自动合并结果以 PR 检查为准。

### 阶段 4B-3 助手生命周期（2026-12-08）

- 视觉专项 PR #3 已自动合并至 main（`3f49ac3`），Linux、macOS、Windows 三项 CI 均通过。本轮以该提交为基线，独立分支 `feat/session-assistant-lifecycle`。
- Runtime：会话绑定更新、忙碌会话保护、助手配置变更后的空闲按需恢复同一 Pi JSONL；迁移 v5 分离显式覆盖与执行快照，兼容旧会话选择；新增轮次助手元数据，保留历史名称；技能命令目录遵循助手配置。
- Client：正式会话输入区复用助手选择器，切换保留草稿、附件与原会话；模型和思考深度可恢复继承；禁止忙碌时切换、删除使用中的助手；历史回复显示助手与模型。
- Node.js 26.13.1：格式、Lint、类型、构建通过；完整测试 49/49（新增 2 项真实 Runtime + 回环模型生命周期回归），预研 26/26。Flutter：格式检查 121 文件 0 变更、静态分析 0 问题、完整测试 84/84（新增 3 项助手交互回归）。模拟 API 的深浅主题截图走查 2/2 通过，新证据保存在本地 `apps/client/build/visual-qa/assistant-lifecycle-20261208/`；核查 900×600 与 1280×800 的菜单、选择、继承、历史助手名称和草稿，窄窗长名称自然换行。此项不等同于原生窗口、真实外部模型或正式发布验收。
- 真实 Flutter 工作台 + Node/Pi + HTTP/WS + Git 的独立回环模型走查 1/1 通过，覆盖流式输出、拒绝和允许、Git 变更、续聊与停止；证据保存在上述目录的 `runtime/` 子目录。
- 本轮不新增包管理器、独立 Agent 进程、扩展来源或额外依赖；跨平台 CI、真实服务商和原生宿主交互待实际验证。

### 阶段 4B-3 扩展包管理闭环（2026-12-08）

- 助手生命周期 PR #4 的 Linux、Windows、macOS CI 全部通过并合入 main（`52fc298`）；扩展包分支 `feat/extension-package-management` 已快进至该基线。
- Runtime：复用 Pi 1.8.0 包管理器实现 npm/Git/本地来源与固定版本/标签安装、可信工作区配置、包内技能与扩展独立筛选；安装、卸载和重载要求相关任务空闲，资源配置变更串行执行。卸载按来源与范围清理助手技能引用，保留本地导入源、其他选择及历史；迁移 v6 区分 null 全部技能与显式空列表。
- Client：来源类型与目录选择、风险提示、安装等待状态；包内资源展开、真实版本和关联助手、卸载确认、启停后保留展开状态及待重载提示。未引入额外依赖。
- Runtime 格式、Lint、类型、构建、默认测试 52/52 与 SDK 预研 26/26 通过；新增 3 项回归使用真实 Pi 包管理器、本地临时 npm HTTP 注册表与 Git HTTP 仓库，覆盖实际安装卸载、固定版本与标签、独立启停、作用域隔离和最后一个技能引用移除。Client 最终完整回归 86/86（包括新增扩展交互，专项 3/3），格式与静态分析通过；真实 Runtime 工作台回环模型走查 1/1 通过（流式输出、审批拒绝与允许、Git、续聊与停止）。深浅主题视觉走查 2/2；`apps/client/build/visual-qa/extension-packages-20261208/` 保存 60 张截图（14 张扩展专项），包含 900×600 与 1280×800 的包内列表、导入和卸载确认。
- macOS/Windows 打包随 Node 携带 npm，运行环境优先使用内置 Node/npm，Git 使用系统 Git。新增发布产物 npm CLI 启动检查；本机为 WSL/Linux；PR #5 后续 Linux、macOS、Windows CI 全部通过并自动合并至 `992568a`。真实第三方网络安装、原生目录选择、系统凭据与发布验收仍未验证。包更新管理、扩展命令与 UI 交互留待 v1.1；扩展独立搜索及高级管理仍属后续完善。

### 阶段 4B-4 首批：全局命令面板与快捷键（2026-12-08）

- 基于已合并的扩展包 PR #5（`992568a`），Client 使用 Flutter Actions/Shortcuts 实现窗口内命令面板、真实会话与工作区搜索、常用操作、键盘导航及设置直达。未改变 Pi 命令或 Runtime 协议，无新增依赖。
- 新建、搜索、侧栏支持平台修饰键与字母/数字录制、重复和常用系统/文本编辑保留键校验、取消及恢复默认，保存到已有本地偏好文件。命令面板保留草稿、未保存设置确认与取消后的焦点；输入法组合态不执行命令。
- Client 完整回归 91/91（新增 5 项），格式、静态分析通过；修复新增设置分类导致 900×600 导航末项不可见的回归。深浅主题视觉走查 2/2，74 张截图（14 张命令及快捷键专项），位于 `apps/client/build/visual-qa/desktop-commands-final-20261208/`。真实 macOS/Windows/Linux 系统快捷键、IME 和屏幕阅读器待实机验证。PR #6 的 Linux、Windows CI 通过；macOS 作业两次未分配到托管 Runner 即被取消。GitHub 检查注释明确指出 macOS ARM64 Runner 容量不足，非代码失败。

### 阶段 4B-4 第二批：会话内查找（2026-12-08）

- 在当前会话顶栏与 Cmd/Ctrl+F 入口接入查找栏。字面关键词不区分大小写，按消息计数，摘要高亮首个命中词，前后循环定位并标记选中消息。不改变 Markdown 渲染、复制、引用或工具执行；不搜索隐藏思考、工具参数和附件。
- 保留懒加载、原有滚动偏移和草稿。针对已实际布局的 Sliver 子项逐段定位，切换会话或新查询取消过期定位；流式新增命中保持原选择，Esc 关闭恢复焦点。无新增依赖或 Runtime 协议变更。
- Client 完整回归 94/94（新增 3 项），格式与静态分析通过；专项覆盖 84 条不同高度的消息、远距离前后定位、流式更新、会话切换与草稿焦点。首次视觉走查后修正摘要换行截断与标记间距。最新深浅主题走查证据位于 `apps/client/build/visual-qa/conversation-find-final-20261208/`；PR #7 基于 PR #6；4B-4 三批功能保留独立提交，在最终数据管理分支统一对 main 执行三平台 CI，避免因 ARM64 Runner 容量不足重复排队。原 CI 与自动合并门槛保持不变；真实原生 Cmd/Ctrl+F、IME 与极长会话性能待验证。

### 阶段 4B-4 第三批：数据管理与脱敏诊断（2026-12-08）

- 设置增加实际会话、归档和未发送草稿计数及归档查看入口；清空归档需确认数量与范围，逐项调用已有删除 API 的 `archivedOnly=true` 保护选项，Runtime 重新校验归档与忙碌状态，成功删除指定 JSONL、索引及客户端聊天、滚动与草稿缓存。保留已恢复会话、未归档会话、独立分叉、新建草稿和工作区文件；反馈实际清理及未清理数，断连或离开页面停止发起新删除请求。无批量接口、无新增依赖。
- 诊断摘要读取当前连接及本次诊断 API 计数，查询失败明确未知；仅复制白名单版本、平台、模式、状态和计数，预览确认后写入剪贴板，不包含凭据、地址端口、PID、路径、错误、日志与会话。使用模拟剪贴板验证准确复制及取消；原生剪贴板仍待验收。
- Runtime 类型检查、Lint、构建、53/53（新增 1 项）、SDK 预研 26/26，Client 格式、静态分析、97/97（新增 3 项）通过；验证实际 JSONL 删除、恢复状态拒绝、保留独立分叉与工作区文件、部分失败、草稿缓存清理及窄窗设置导航。深浅主题视觉走查 2/2，通过 102 张截图（数据与诊断专项 20 张）；真实 Runtime 工作台回环模型走查 1/1 通过，另保留 6 张截图。证据位于 `apps/client/build/visual-qa/data-diagnostics-20261208/`，其中 UI 走查采用模拟数据和平台环境（非原生窗口）；工作台走查使用真实 Node/Pi、HTTP/WS 和 Git，仅模型服务由回环 SSE 模拟。归档删除测试只使用临时测试历史，没有操作真实用户数据。

### 工作区目录选择修复（2026-12-09）

- 侧栏及新建对话共用的添加工作区弹窗接入现有 `file_selector` 系统目录选择器，保留手动输入，取消或失败保留路径和名称，成功选择后仍须确认添加；选择期间避免重复调用及提交。Runtime 目录校验及草稿行为不变，无新增依赖。
- Client 专项 7/7、全量 98/98、格式、静态分析、深浅主题视觉 2/2 通过。900×600 两张新增弹窗截图位于 `apps/client/build/visual-qa/workspace-picker-20261209/`；目录选择采用平台接口替身验证，原生系统选择窗口仍待实机验收。

### 4B 专项收口（2026-12-09）

- 基于 main `c9fdd0b`，分支 `fix/desktop-4b-closure`。保护历史及执行目录：有关联会话的工作区不能移除；旧孤立会话及缺失目录会话只读，可直接添加目标目录创建延续会话，不自动迁移历史或删除真实数据。
- 自定义模型编辑固定服务商和模型 ID，保留启停状态；删除需确认；服务端校验忙碌状态。用量统计复用 Pi 持久化历史，统一正常与只读统计口径，显示缓存 Token，计价缺失时费用未知。
- 扩展资源补齐独立 Markdown/.ts/.js 文件引用管理、搜索、范围筛选、真实目录检查与关联助手提示。移除引用保留源文件；用户级扩展适用于自由对话，项目资源仍受信任门控，禁止的内置扩展不启用。重载事件在资源变更完成后同步 Client。无新增依赖或数据库表。
- Runtime 57/57（新增 4 项）、SDK 26/26、类型、Lint、格式与构建通过；Client 模型与资源专项 5/5、静态分析通过。Client 完整回归 100/100，深浅主题视觉走查 2/2（104 张截图，资源专项 14 张）；实际核对 900×600 浅色资源页、1280×800 深色资源页、900×600 深色导入弹窗，未见布局溢出。证据位于 `apps/client/build/visual-qa/closure-20261209/`，为 Widget 截图而非原生系统窗口。全量 Client 回归含真实双进程 E2E；本轮未重复执行真实 Runtime 工作台视觉走查。测试仅使用临时历史、资源和模拟服务商。
- 剩余首版建议：原地工作区重定位、用户自定义会话排序筛选、扩展依赖及工具归属详情、用户/项目配置有效值详情、单轮费用细分及通知仍未实现或未完成评审；不改变已批准版本范围。实际原生文件选择及第三方扩展兼容性仍待实机验收。

### 4C-1 Linux 桌面工程（2026-12-09）

- 以 PR #11 合并后的 main `37e818f` 为基线，新建 `feat/linux-desktop`。使用锁定 Flutter 3.50.1 官方 Linux 模板及既有标识、图标；默认 1280×800、最小 900×600。Flutter GTK FlView 处理普通关窗并沿用 Client 既有退出流程。无新增 Dart/Node 依赖。
- CMake Profile/Release 调用 `scripts/bundle-linux-runtime.sh`，核对锁定 Node 26.13.1 与 Flutter 目标架构，复制对应 Node、npm/npx 与许可证，使用独立 npm ci --omit=dev --ignore-scripts 安装生产依赖，保留 Pi 1.8.0 原生包入口。运行时优先使用所选 Node 目录，Git 使用系统 Git。
- 用户安装所需原生工具链后，Ubuntu 24.04.3 WSL2 的 Flutter Doctor Linux 检查通过；Clang 18.1.3、CMake 3.28.3、Ninja 1.11.1、GTK 3.24.41。Linux x64 Release 实际构建通过，整目录约 379 MiB，位于 `apps/client/build/linux/x64/release/bundle/`，动态库检查未见缺失。Client 格式、静态分析、完整回归 102/102（路径测试新增 2 项）、包内 Runtime E2E 3/3 通过。
- Xvfb/Openbox 原生窗口冒烟通过：验证 900×600 最小尺寸、临时数据 SQLite 创建、实际包内 Node 子进程、普通关窗及子进程退出；完整 Release 复制到仓库外带空格的临时目录再次通过。未使用真实用户数据。此为虚拟显示环境下的原生窗口检查，不代替 Linux 物理桌面、活动任务关窗、输入法、系统剪贴板、拖放、文件选择、无障碍、视觉、其他发行版与 ARM64 验收。
- PR #12 首次 CI（`48252954086`）：macOS、Windows 通过；Linux Release 构建、包内 Runtime E2E 3/3、握手及 900×600 窗口提示通过，但普通关窗时客户端在 Xvfb/Mesa 软件 OpenGL 环境段错误（退出码 139）。现象与 [Flutter 上游关闭时崩溃报告](https://github.com/flutter/flutter/issues/132404#issuecomment-6923438805) 相似，没有本次调用栈，根因未确认。
- Xvfb 冒烟改用 Flutter 自带的软件渲染，不再通过 Mesa 模拟 OpenGL；CI 连续执行三次，每次使用独立虚拟屏幕与临时数据，仍核对实际包内进程、窗口最小尺寸、普通关窗、客户端零退出码与 Runtime 退出。正式版默认渲染不变；这不代表 OpenGL、Wayland 或实机关窗问题已解决。
- 同步远端 main（`22d2956`），保留对话工作台、通用组件主题和输入区修复的进度记录。macOS 本地复验：双端格式、静态检查、Runtime 构建、Client 锁文件校验通过，Client 137/137（含真实双进程）、Runtime 60/60、Pi 预研 26/26 全部通过。Linux 虚拟显示复验由 PR CI 执行；工作流变更必须人工合并。
- 第一次 GitHub 复验（`48318883045`）的 Linux Release 构建和包内 E2E 3/3 通过，软件渲染启动时因 Impeller 文本无法由 Skia 绘制而中止。对照锁定 Flutter 3.50.1 源码，Linux runner 仅在显式选用软件渲染时通过 `FlDartProject` 关闭 Impeller；默认仍使用原渲染路径。冒烟脚本保留启动阶段的真实崩溃退出码。
- 第二次 GitHub 复验（`48321703653`）：Linux Release、包内 Runtime E2E 3/3 与 Xvfb/Skia 连续三次普通关窗通过，客户端和内置 Runtime 均正常退出；Windows 通过，macOS ARM64 托管作业因未分配 runner 取消，macOS 本地 Release 构建与包内 E2E 3/3 通过。PR #15 合入 `1d34e65` 后同步主干，按新基线运行三项 CI。

### 通用组件主题专项（2026-12-09）

- 保留官方 Material 3 与 `material_ui`，以 `app/tokens.dart`、语义色和 `app/component_theme.dart` 统一弹窗、菜单、下拉框、输入框、按钮、开关、复选框、分段选择、Chip、Tooltip、SnackBar 与滚动条。移除设置页独立主题；不新增组件库、依赖或 Runtime 协议。
- 20 处业务确认及表单弹窗统一使用保留官方 AlertDialog 行为的轻量布局封装；9 处固定选项在首轮迁移至官方 DropdownMenu 后独立复验发现同值标签更新滞后及默认尺寸过高，改由 `QingluanSelect` 受控组合官方菜单、输入装饰和按钮。可搜索提供商选择保留官方 DropdownMenu，固定选中标签从当前选项派生、继承模型保留 null、菜单与触发器等宽并滚动定位已选项；统一 Lucide 箭头及图标按钮密度。聊天输入区保留专属无边框样式。已同步设计系统、组件规格、QA 清单、设计系统展示页、产品设计、架构与开发约束；v5.9 封版原型仍为历史基线。
- 首轮迁移专项回归 22/22 通过；完成弹窗封装后，客户端现有全量回归 94 项通过、4 项因本机未配置 Node.js 26.13.1 而跳过，无失败；新增深浅主题组件专项测试 2/2 通过，Flutter 静态分析通过。深浅主题模拟视觉走查 2/2 通过，104 张 PNG 位于 `apps/client/build/visual-qa/component-theme-20261209/`，已抽查添加工作区弹窗、工作区菜单和模型设置的实际 Widget 渲染。截图未加载真实中文字体，不作为字体验收证据；Material elevation 阴影为原型阴影的近似实现。跨平台原生窗口、DPI、键盘/IME、辅助技术和原生构建仍待验证。
- 整改后新增固定选择受控状态、长列表定位、键盘选择及焦点恢复测试，并以真实模型设置页验证同值可用性和名称刷新；原有提供商检索及扩展导入回归保留。配置 Node.js 26.13.1 后全量 Client 104/104（含 Client ↔ Runtime 双进程闭环）通过，零失败、零跳过；138 个 Dart 文件格式检查与静态分析通过。深浅主题 Widget 截图复验 2/2，共 120 张，使用本机中文/等宽字体、真实投影及鼠标输入，截图位于 `apps/client/build/visual-qa/component-theme-desktop-20261209/`，覆盖固定及可搜索下拉在 900×600、1280×800 的实际渲染。PR #10 首轮提交 `44639e1` 三平台 CI 通过；该结果不替代整改提交的 CI。原生 DPI、系统输入、辅助技术及原生窗口仍待实机复验。

- 主干集成复验：合并 PR #11 的 main `37e818f`，解决 8 个文件的冲突，完整保留模型编辑、资源文件导入及范围筛选、缺失工作区恢复和历史保护；新增业务组件纳入现有主题，当前 23 处业务弹窗、10 处固定选择器使用共享组件。Runtime 代码和协议与 main 一致。首次 Runtime 回归发现本机依赖实际为 Pi 1.7.0，`npm ci` 恢复锁定 1.8.0 后 Runtime 57/57、SDK 26/26、格式、Lint、类型和构建全部通过；Client 专项 14/14、完整回归 106/106（含真实双进程 E2E）、140 个 Dart 文件格式与静态分析、深浅主题截图 2/2 均通过，零失败、零跳过。120 张真实字体和投影的 Widget 截图位于 `apps/client/build/visual-qa/component-theme-integrated-20261209/`；抽查新增资源筛选、导入菜单和模型选择器无溢出。当时 Windows 桌面工作区域仅 960×552，无法完成规定的原生四尺寸验收；未将 Widget 或 CI 构建视为原生视觉通过。

- Windows 原生复验：用户将显示恢复至 1920×1080、96 DPI，可用区域 1920×1032。集成提交 `f371973` 三平台 CI（[运行记录](https://github.com/lighterEB/qingluan/actions/runs/48246185348)）全部通过；同提交在独立 NTFS 暂存目录使用锁定 Flutter 3.50.1、Node 26.13.1 构建 x64 Release 成功。深浅主题各用独立临时数据启动包内 Runtime，900×600、1024×768、1280×800、1440×900 客户区精确匹配，8 张原生发射台截图均有有效内容、无可见布局溢出；普通关窗两端退出正常。证据位于 `apps/client/build/visual-qa/component-theme-native-20261209/`（含 `windows-build.log`、`native-window-capture.log`、`windows-native-capture/overview.png`）。两次正常窗口激活未取得前台焦点，UI Automation 仅暴露 FLUTTERVIEW 容器，没有执行组件鼠标键盘操作；弹窗和下拉原生交互、其他 DPI、IME 与辅助技术仍待复验。当时深色模式原生 Windows 标题栏仍为浅色，列入后续整改。未覆盖现有安装或用户数据。

- Windows 标题栏整改：Flutter 根部 `WindowsFrameTheme` 按实际生效亮度调用 `qingluan/window` 平台通道，Windows Runner 使用 DWM `DWMWA_USE_IMMERSIVE_DARK_MODE`，不再由系统颜色变化覆盖应用的显式外观设置。保留系统原生标题栏及窗口按钮，不引入依赖或 Runtime 协议变更。专项 12/12、Client 全量 108/108（含双进程 E2E，零失败、零跳过）、142 个 Dart 文件格式与静态分析、本机 Windows x64 Release 均通过；四尺寸深浅主题原生发射台 8 张截图复验，DWM 属性分别为 0/1，标题栏实际像素为 RGB(243,243,243)/RGB(32,32,32)，两端普通关窗正常退出。证据：`apps/client/build/visual-qa/component-theme-native-20261209/frame-theme-native/overview.png`、`frame-theme-native.log`、`windows-frame-build.log`。应用运行中切换及跟随系统通过 Widget 平台通道回归，实窗仅验证按保存主题启动；MSAA 探测未取得可安全操作的测试窗口子控件，原生弹窗、选择器鼠标键盘交互及运行中主题切换仍未完成。未调整 OS 安全策略、未操作其他窗口、未覆盖用户数据。

### 桌面应用图标统一圆角整改（2026-12-10）

- 以 `origin/main`（`619fa13`）为基线，独立分支 `fix/unified-rounded-app-icons`。基于已确认透明底主标识 `assets/brand/logo.png` 统一重制三端桌面应用图标，采用浅色云白微渐变（`#FAFDFC` → `#EBF3F1`）、淡青灰细描边（`#CAD7D5`）的连续超椭圆（squircle）透明圆角底板；≤ 32 px 适当收紧外边距并放大主体比例，改善任务栏与标题栏辨识度。
- 更新 `assets/icons/app-icon-{16,24,32,48,64,128,256,512,1024}.png`（Linux 桌面端自动复用 `app-icon-256.png`），同步生成 7 层 32 位 PNG-in-ICO 的 `assets/icons/app-icon.ico` 与 `apps/client/windows/runner/resources/app_icon.ico`（SHA-256 一致，Windows 安装脚本 `qingluan.iss` 自动复用）。
- 替换 `apps/client/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{16,32,64,128,256,512,1024}.png`（清除原残留的 Flutter 默认占位图标）并重建 11 chunk 的 `assets/icons/app-icon.icns`，按 macOS HIG 预留约 10% 透明外边距并附柔和落影。应用内透明底 `logo.png` / `logo-white.png`、iOS 不透明 `ios-app-icon-1024.png` 与 Android 自适应图层保持不变。同步更新 `assets/design/brand-guidelines.md` 与 `assets/design/brand-preview.png`。
- 已通过脚本校验全部 PNG/ICO/ICNS 尺寸、RGBA 四角透明通道、ICO 7 层解包与 `Contents.json` 一致性，并对直接从落盘文件生成的深浅背景与任务栏/Dock 终稿验收图完成视觉复核。Windows 任务栏/桌面、macOS Dock/Finder 与 Linux 物理桌面的原生实机显示效果仍待打包或合入后复验。

### 对外分发门槛（未完成）

- **退出策略**：已接入查询和确认。Windows 原生验证正常关窗和活动任务确认，Linux 普通关窗及子进程退出已在 Xvfb 验证；待复验 macOS 关窗与 Cmd+Q、Linux 活动任务/取消关窗及三平台异常状态实机覆盖。
- **安装与签名**：Windows 安装/覆盖升级/卸载保留数据已在开发机验证，待代码签名、干净系统、ARM64；macOS 公证与 Linux 安装包未完成。
- **系统凭据存储**：Pi 1.8.0 的 `ModelRuntime.create` 接受 `CredentialStore`，可用 `AuthStorage.fromStorage` 接入系统凭据；当前仍为明文 `agent/auth.json`。Windows Credential Manager 单条通用凭据约 2560 字节，需按服务商分条或采用 DPAPI 加密文件，待选型与三平台验证。
- **真实远程服务商**：尚未完成真实远程服务商端到端验收，需要可用的端点与凭据。
- **平台交互与无障碍**：Windows 原生拖放、粘贴、IME、物理缩放/拖动、干净系统；macOS/Linux 原生视觉与实机交互（Linux 虚拟显示正常关窗已通过）；屏幕阅读器、系统缩放和性能测量。

## 待完成与下一阶段

| 阶段 | 工作与验收重点 |
| --- | --- |
| **阶段 4B-3（已合并）** | PR #4 与 #5 三平台 CI 通过；助手生命周期、npm/Git/本地包安装、包内独立启停、卸载引用清理完成。扩展命令、交互请求、包更新管理为 v1.1 建议。 |
| **阶段 4B-4（已合并）** | PR #8 三平台 CI 通过；全局命令面板、快捷键、会话内查找、归档数据管理、脱敏诊断摘要已交付。PR #9 目录选择修复已合并。 |
| **4B 专项收口（已合并）** | 工作区会话边界、模型编辑、历史用量、独立资源导入与重载同步；Runtime 57/57、SDK 26/26、Client 专项 5/5、完整回归 100/100、视觉 2/2 均通过；PR #11 三平台 CI 通过并合并至 `37e818f`。 |
| **通用组件主题专项** | 已整合 PR #11，Runtime 57/57、SDK 26/26、Client 108/108、深浅主题视觉 2/2 通过；集成代码三平台 CI、Windows 标题栏整改本机 Release、深浅启动页四尺寸与退出通过；整改提交 CI、原生弹窗/菜单与运行中主题切换及其他 DPI 待验收。 |
| **4C-1 Linux 桌面工程** | GTK x64 工程、窗口约束、内置 Runtime 打包与原生 CI 接入；WSL2 本地验收及 GitHub Xvfb/Skia 启动、关窗三次复验通过；PR #12 三项 CI 通过并合入 main（`24cdb6c`）；默认渲染实机验收仍待完成。 |
| **阶段 4C 与发布验收** | macOS/Windows/Linux 内置 Node.js 打包、`flutter build` 三平台构建与实窗口视觉验收、安装程序签名与干净系统验证、OS 安全凭据存储、真实服务商端到端验收、退出策略及无障碍/性能验收。 |

### 自动化交付配置与协作流程收敛（2026-12-07 / 2026-12-09）

- PR #1 已通过 Linux 双端检查、macOS 原生构建及包内 Runtime 双进程测试；Windows 工程未在该 PR 中，原生步骤按预期跳过。官方 Flutter 归档 SHA-256、YAML、Bash 与 actionlint 已核验。配置已合入 main（`a3deb87`）。
- Windows PR #2 的 Linux 双端检查、macOS 与 Windows 原生构建及包内 Runtime 测试均通过，自动合并已完成（`3546e3c`）。
- 2026-12-09 起修订 `AGENTS.md` 与 `docs/development.md`：按任务类型分层文档阅读清单、独立 worktree、首次推送即创建或关联 PR、最新基线复验，以及分支清理规则。原拟新增的自定义源分支兜底删除逻辑已移除，避免重复 GitHub 原生功能及误删新提交。
- 2026-12-14 PR #22 四项公开托管检查全部通过后合入 `05ca9b0`，仓库原生分支保护与 Auto Merge 已启用，旧自定义自动合并保持停用。PR #16 同步公开协作规范，保留工作树隔离及清理要求。待当前提交重新验收。

### 自托管 CI 恢复（2026-12-10）

- Linux、Windows 检查迁移到专用自托管 runner，仅对私有仓库内的受信任分支运行；macOS 保留 GitHub 托管 runner，三项作业与人工审查要求不变。接入验证以恢复分支 PR 的实际 CI 结果为准。
- Windows Runtime 测试关闭服务后，对临时文件的短时占用使用 Node.js 有界清理重试；独占文件探针验证了原清理报 `EBUSY`、修复后能完成清理，持续失败仍会让测试报错。该调整不涉及发行包或运行时业务逻辑。
- 本机等价验收通过：Linux、Windows 各通过 Runtime 集成 62 项、预研 26 项、Client 148 项、原生 Release 与包内 Runtime 3 项；Linux 另通过三次原生窗口与 Runtime 退出检查。本机结果不替代 GitHub 调度或 macOS 验收。

### 单机混合 CI 策略（2026-12-11）

- PR #20 的 `53bea2f` 自托管 Linux 与 Windows 均取得实际 GitHub CI 成功结果，macOS 托管 runner 未分配而取消；这不构成 macOS 验收通过。
- 调整为日常双平台、关键变更和完整手动/标签验收三平台；路径规则保守分类，CI scope 及自动合并门禁同步调整，工作流修改保留人工审查。macOS 仍使用 GitHub 托管环境，不额外部署物理设备。分类规则测试、YAML / Bash 语法、actionlint、7 种调度场景及 8 种自动合并结果组合检查均通过；新策略的实际 GitHub 调度及构建结果以 PR 最新提交的验收为准。

## 维护方式

每个阶段完成时更新本页的当前阶段、成果、验证及剩余事项，并同步受影响的专项规范和实现。完成适用检查后及时提交并推送，确认远端已接收；失败或未完成时如实记录实际状态。详见[开发与工程规范](development.md#依赖git-与交付)。
