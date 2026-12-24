# Client 与 Runtime 通信约束与已实装契约

本文记录青鸾桌面客户端与内置 Runtime 之间已实装并验收的本地桌面通信契约，以及后续演进的安全与同步约束。当前产品按 0.x 持续演进，能力与范围以实际实现和验收为准；未实装能力（例如多设备远程访问、SSH 远程工作区、移动端客户端与应用内自动替换安装）不在本文中宣称为已交付，也不预设固定版本边界。

## 进程连接与生命周期握手

- 桌面 Client 直接启动内置 Bun 独立编译的 Runtime，不传 JS 入口，不依赖系统解释器。macOS 路径为 `.app/Contents/Resources/runtime/qingluan-runtime`，Windows／Linux 为主程序旁的 `runtime/qingluan-runtime.exe` 或 `runtime/qingluan-runtime`。缺少包内二进制时发布构建报错，不从工作目录搜索。
- Debug 和测试可通过 `QINGLUAN_RUNTIME_PATH` 指定可执行文件；Debug 还可查找仓库的 `apps/runtime/dist/qingluan-runtime[.exe]`。Client 清除继承的 `BUN_BE_BUN`、`PI_PACKAGE_DIR`，不向 PATH 注入解释器；macOS 保留 GUI 的常用工具路径。`--version` 输出产品版本，`--package-manager bun` 仅供独立包管理子进程使用，不参与握手。
- 启动时 Client 通过环境变量传递随机生成的一次性凭据与配置：
  - `QINGLUAN_RUNTIME_TOKEN`：32 字节十六进制 Bearer token（仅限当前子进程会话有效）。
  - `QINGLUAN_PORT`：默认 `0`（由内核自动分配本机空闲端口，仅监听 `127.0.0.1`）。
  - `QINGLUAN_DATA_DIR` / `QINGLUAN_LOG_LEVEL`：运行数据目录与日志级别（默认输出至 stderr）。
  - `QINGLUAN_APP_VERSION`：Client 的完整产品版本（由 VERSION 派生）。Runtime 使用自身同源编译版本报告真实值；如果 Client 提供的版本与之不一致，启动失败，需重新构建两端。该字段不是独立协议版本。
  - `QINGLUAN_STARTUP_TRACE=1`：显式启用启动计时。Runtime 将入口、模块加载、服务初始化和监听阶段的耗时写到 stderr，Client 一并记录子进程启动和就绪握手；不改动 stdout 契约，不记录凭据、路径或会话内容。
  - `QINGLUAN_CLIENT_STDIN=1`：Client 持有子进程的专用 stdin 管道，不通过它发送命令。管道关闭表示启动 Runtime 的 Client 已退出；Runtime 自行清理并退出，超时则结束进程。HTTP 或 WebSocket 断开不触发此流程。
- Runtime 启动就绪后向 stdout 输出单行 JSON 握手信息：
  ```json
  {"type":"ready","host":"127.0.0.1","port":12345,"pid":67890,"version":"0.1.0-alpha.2","piVersion":"1.10.0"}
  ```
- Client 收到 `ready` 后连接 WebSocket `/ws`。初次启动时，WebSocket 连通后 Client 并行请求 `GET /api/workspaces` 和 `GET /api/sessions`，两份列表都载入后才进入工作台。列表失败可在启动页重新请求，不重启 Runtime；旧会话正文仍按需获取。启动页不改变握手或超时。Windows 为冷启动最多等待 2 分钟，其他平台为 20 秒。进入工作台后的重连保留当前页面，通过 `GET /api/health` 检查已有 Runtime。
- 正常退出优先调用 `POST /api/runtime/shutdown` 等待子进程关闭（超时后尝试终止进程）。Windows 和 macOS 正常退出、或由诊断页触发重启前，Client 重新请求 `/api/diagnostics` 核对活跃任务，不使用缓存计数。WebSocket 断开但本地子进程仍在时，尝试使用已有地址和凭据查询。状态未知或存在活跃任务时，需用户明确确认后才关闭 Runtime；若 Runtime 尚未就绪（含重启后的新进程），可取消启动并清理子进程，不等待就绪超时。非预期退出触发重连或错误横幅，Client **不根据连接断开推断 Agent 已停止**。

## 安全与鉴权边界

- **Loopback 绑定**：Runtime HTTP 与 WebSocket 服务严格监听 `127.0.0.1`；当前本地桌面模式不暴露外部网卡或远程端口。
- **HTTP 与 WS 鉴权**（`apps/runtime/src/transport/auth.ts`）：
  - 所有 `/api/*` HTTP 请求与 `/ws` 握手均校验 `Authorization: Bearer <token>`；缺失或无效返回 `401`（`{ "error": "unauthorized", "message": "..." }`）。
  - 若携带 `Origin`，只接受主机为 `127.0.0.1`、`localhost` 或 `[::1]` 的 HTTP/HTTPS 来源，其他来源返回 `403 forbidden_origin`。相同规则适用于 WS 握手。
- **凭据不回传**：服务商 API Key 仅保存在本机 Runtime 数据目录 `agent/auth.json` 中，`/api/providers` 仅返回 `configured` 与 `authSource` 等非秘密元数据，不在响应或日志中回传完整密钥。
- **路径与权限边界**：工作区文件列表、预览与 Git 查询通过 `realpath` 防止路径越界。自由对话使用独立 `free-chat` 工作目录，不加载项目上下文和项目扩展；用户级扩展按 Pi 配置加载。主会话运行时原生启用 `createMcpExtension`、`createCodemodeExtension`、`createToolSearchExtension` 并按主助手配置应用 `allowedTools` 工具白名单；子代理内存会话显式禁用这三个内置扩展并沿用角色工具白名单与动态工作区信任状态。会话级工具权限为 `always`（默认，每次询问）、`high_risk`（自动审批：工作目录内的常规文件读写与编辑自动执行；命令、未知工具、隐藏路径和越界等情况仍需审批）、`lead_auto`（主代理自动审批：红线与串接命令绝不放行，其余按白名单与工作区安全规则放行）、`full_access`（完全访问：不经过青鸾工具审批）。完全访问不改变角色工具白名单、扩展拦截、工作区信任和系统权限；审批不是操作系统沙箱。旧数据库中的 `disabled` 迁移为 `always`。
- **消息附件与文件引用边界**：Fastify HTTP 请求体上限设为 `32 MiB`；消息附件校验数量（≤ 6）、单张图片（≤ 10 MiB，仅允许 PNG/JPEG/GIF/WEBP 魔数与 strict base64）、单个文本附件（≤ 256 KiB，仅允许有效 UTF-8 且拒绝二进制控制字节）与合计大小（≤ 20 MiB）；工作区文件引用（`fileRefs` ≤ 8）仅允许工作区会话，经 `realpath` 越界校验并以单文件 64 KiB 流式 UTF-8 截断读取；`/` 动态技能列表严格受项目可信状态约束。上述限制以本文件为唯一语义来源：Client 用于提前提示，Runtime 在信任边界执行权威校验，两端常量须与此保持一致。

## HTTP REST 契约（已实装）

错误响应统一格式：`{ "error": "<code_snake_case>", "message": "<中文错误描述>" }`。

HTTP 路由使用 JSON Schema 校验请求体。缺少必填字段或字段类型错误返回 `400 bad_request`。无法解析的媒体类型按 HTTP 请求错误处理。业务校验仍返回对应错误码，例如 `invalid_policy`、`unsupported_attachment` 和 `empty_message`。

- `GET /api/prompts/global` → `{ global: { appendSystem, appendSystemPath, systemOverride, systemOverridePath, personalRules, personalRulesPath } }`（读写 `agentDir` 下的 `APPEND_SYSTEM.md`、`SYSTEM.md` 与 `AGENTS.md`）
- `PUT /api/prompts/global`（`{ appendSystem?, systemOverride?, personalRules? }`）→ `{ global }`（仅修改显式传入的字段，省略字段保持原文件不变；传空字符串时移除对应覆盖文件；空闲会话立即释放，忙碌会话登记待重建标记于结算后重建，并广播 `resources.reloaded`）
- `GET /api/prompts/preview?workspaceId=&assistantId=` → `{ preview: { layers, composedPreview, totalChars } }`（复用 Pi `DefaultResourceLoader` 返回真实生效分层与字符数）
- `GET /api/prompts/templates?workspaceId=` → `{ templates: PromptTemplateDto[] }`（发现个人 `agentDir/prompts/*.md` 及已信任工作区 `.pi/prompts/*.md`）
- `POST /api/prompts/templates`（`{ name, description?, argumentHint?, content }`）→ `201 { template }`（独占创建，同名已存在返回 `409 template_exists` 且不覆盖原文件；名称格式非法返回 `400 invalid_template_name`，与内置 `/new`、`/name`、`/compact` 冲突返回 `400 reserved_template_name`，空正文返回 `400 empty_template_content`）
- `PUT /api/prompts/templates/:name`（`{ description?, argumentHint?, content }`）/ `DELETE /api/prompts/templates/:name` → 管理个人提示词模板（更新要求目标已存在，不存在返回 `404 template_not_found`；删除返回 `204`），并与 `GET /api/commands`（`source: "prompt"`）及 Pi 原生模板展开联动。

### 系统与生命周期
- `GET /api/health` → `{ status: "ok", version, piVersion, pid }`
- `POST /api/runtime/shutdown` → `202 { shuttingDown: true }` 并触发服务与数据库优雅关闭

### 工作区、文件、信任与 Git 检视
- `GET /api/workspaces` → `{ workspaces: WorkspaceItem[] }`（附带 `exists` 目录实际存在性、`hasProtectedResources`、`trustStatus: "trusted" | "denied" | "session_denied" | "undecided"`、`needsTrustPrompt`）
- `POST /api/workspaces`（`{ path, name? }`）→ `201 { workspace }`
- `PUT /api/workspaces/:id/trust`（`{ decision: "trust" | "deny" | "deny_once" | "reset" }`）→ `200 { workspace }`（忙碌工作区返回 `409 workspace_busy`；空闲时同步刷新工作区已打开会话的可信资源）
- `DELETE /api/workspaces/:id` → `204`（存在忙碌会话或相关新会话提交时返回 `409 workspace_busy`；存在任何关联会话（含归档）时返回 `409 workspace_has_sessions`，不改写历史 cwd、不删除磁盘文件）
- `GET /api/workspaces/:id/files?q=` → `{ entries: WorkspaceFileEntry[], truncated: boolean }`
- `GET /api/workspaces/:id/file-content?path=` → `{ preview: FilePreviewResult }`（文本截断上限 256 KiB，识别二进制文件）
- `GET /api/workspaces/:id/git/status?sessionId=` → `{ status: GitStatusResult }`（`turnChanges` 为与该轮开始前快照相比有变化的文件，包含用户或其他任务同期修改；`workspaceChanges` 为其他工作区变更；非仓库返回 `isGitRepo: false`）
- `GET /api/workspaces/:id/git/diff?path=&staged=` → `{ diff: GitDiffResult }`

### 会话、执行流与审批
- `GET /api/sessions` → `{ sessions: SessionSummaryDto[] }`（缺失目录或旧版本遗留的空工作区 ID 与非自由对话 cwd 组合标记 `workspaceMissing: true`，历史可读，禁止按自由对话继续执行；可显式选择目标工作区创建延续会话）
- `POST /api/sessions/submit`（`{ text, workspaceId?, assistantId?, modelProvider?, modelId?, thinkingLevel?, approvalPolicy?: "always" | "high_risk" | "lead_auto" | "full_access", attachments?: IncomingAttachment[], fileRefs?: string[] }`）→ `201 SessionDetailDto`（首条消息即新建正式会话并开始执行；助手默认模型/思考深度在无显式选择时生效并写入会话快照；空消息返回 `400 empty_message`，无效权限策略返回 `400 invalid_policy`，助手不存在返回 `400 assistant_not_found`，`canBePrimary=false` 角色返回 `400 assistant_not_primary`，模型不支持图片返回 `400 model_no_image_support`，附件不合法返回 `400 unsupported_attachment`，自由对话引用文件返回 `400 workspace_required`，二进制文件返回 `400 binary_file_not_supported`，工作区路径越界返回 `403`）
- `GET /api/sessions/:id` → `SessionDetailDto`（`{ session, messages, pendingApprovals, queue }`；`queue` 为 `{ steering: string[], followUp: string[], returned: string[] }`；`pendingApprovals` 始终直接查询权威审批门控，不依赖主会话运行时当前是否已加载；历史 JSONL 缺失、空文件、损坏或 header ID 与索引不一致时显式报错且不创建新会话文件）
- `GET /api/sessions/diagnostics` → `{ diagnostics }`，返回索引缺失文件、孤立 JSONL 与未知文件诊断结果，只读不删除任何文件。
- `PATCH /api/sessions/:id`（`{ title?, archived?, assistantId?: string | null, approvalPolicy?: "always" | "high_risk" | "lead_auto" | "full_access" }`）→ `{ session }`（先统一校验全部传入字段并在单一 SQLite 事务提交，避免部分成功；空标题返回 `400 invalid_title`，无效策略（含 `null`）返回 `400 invalid_policy`，忙碌返回 `409 session_busy`；策略或助手变更作用于后续轮次，并同时推送 `session.updated` 与 `context.updated`；`assistantId: null` 表示默认助手，无效助手返回 `400 assistant_not_found`，不可作为主助手的角色返回 `400 assistant_not_primary`，归档会话切换助手返回 `409 session_archived`）
- `DELETE /api/sessions/:id`（可选查询参数 `archivedOnly=true|false`，省略保持原单会话删除语义）→ `204`（先将 JSONL 移至同目录临时名，再删 SQLite 索引并清理临时文件；索引失败时自动恢复原文件，不删除工作区文件或其他独立会话）。`archivedOnly=true` 在 Runtime 校验目标仍为归档，否则返回 `409 session_not_archived`；忙碌返回 `409 session_busy`，其他参数值返回 `400`。删除期间复用会话操作保留机制，成功后清除对应客户端草稿、聊天及滚动缓存。批量归档清理由 Client 按确认的 ID 逐项调用，不新增批量接口。
- `POST /api/sessions/:id/messages`（`{ text, modelProvider?, modelId?, thinkingLevel?, approvalPolicy?: "always" | "high_risk" | "lead_auto" | "full_access", attachments?: IncomingAttachment[], fileRefs?: string[] }`）→ `202 { accepted: true }`（已归档返回 `409 session_archived`，忙碌返回 `409 session_busy`，工作区缺失返回 `409 workspace_missing`；输入校验同首条消息。所有校验和模型/附件准备通过后，才在单一 SQLite 事务中写入本轮审批策略与模型选择，失败请求不改变会话原审批策略。每轮接受时确定有效工具权限；与本轮同时发生的设置变更不影响已接受任务。分叉或延续产生的新会话不继承 `full_access`。）
- 首轮与续聊的模型、思考深度遵循会话显式覆盖 → 助手默认 → 应用默认。续聊省略字段保留原覆盖，`modelProvider`、`modelId` 同时传 `null` 清除模型覆盖，`thinkingLevel: null` 清除思考深度覆盖；模型覆盖必须为完整的服务商与模型组合，否则返回 `400 invalid_model_selection`。会话切换助手不清除显式覆盖。
- `POST /api/sessions/:id/stop` → `{ stopped: true }`（调用 `session.abort()` 并释放等待中的审批拦截，不自动回滚已完成文件写入）
- `POST /api/sessions/:id/queue`（`{ mode: "steer" | "followUp", text: string }`）→ `202 { disposition: "queued" | "handled" }`。仅执行中或等待审批且 Pi 原生运行仍活跃时接受非空普通文本，沿用当前执行配置；`handled` 表示输入已由扩展处理。在 JSON Schema 裁剪前显式拒绝除 `mode`/`text` 外的附加字段（如附件、文件引用、模型或权限覆盖，返回 `400 unsupported_queue_fields`）；同时拒绝归档（`409 session_archived`）、无可排队执行或重复提交处理中（`409 queue_unavailable`），以及空消息或以 `/` 开头的消息（`400 invalid_queue_message`）。队列顺序由 Pi 决定，不绕过工具审批。客户端「发送后选择」的待选文字不属于队列，仅在明确选择后或按用户已选的直接发送偏好调用此接口。
- `POST /api/sessions/:id/queue/retrieve` → `{ messages: string[] }`。取回本会话已返回的文本和 Pi 尚未消费的引导/后续队列文本，清空这些待处理项，不停止当前执行、不自动提交；归档返回 `409 session_archived`，队列处理中或停止中返回 `409 queue_busy`。停止或执行结算时将尚未消费的原生队列清除并放入 `returned`；已消费的消息仍以真实消息事件和历史为准。`returned` 仅存在于当前 Runtime 进程内，不承诺重启恢复或请求丢失后的重复取回。
- `POST /api/sessions/:id/approvals/:approvalId`（`{ decision: "allow" | "deny", reason?, addToWhitelist?: boolean }`）→ `{ resolved: true }`（当 `decision: "allow"` 且 `addToWhitelist: true` 时，仅允许将非红线、无管道串接的可安全前缀规则写入自动审批白名单；红线或不安全规则返回 `400 redline_not_whitelistable`，无法提取安全规则返回 `400 not_whitelistable`；审批不存在或已处理返回 `404 approval_not_found`）
- `GET /api/auto-approval/rules` → `{ rules: AutoApprovalRuleRecord[], redlines: Array<{ id, label }> }`（获取自动审批白名单规则与不可绕过的强制拦截红线列表）
- `POST /api/auto-approval/rules`（`{ pattern, kind?: "command_prefix" | "tool_name" }`）→ `201 { rule }`（拒绝空白、红线或含串接符号的规则，返回 `400 invalid_auto_approval_rule`）
- `PATCH /api/auto-approval/rules/:id`（`{ enabled?, pattern? }`）→ `200 { rule }`
- `DELETE /api/auto-approval/rules/:id` → `204`
- WebSocket 事件新增 `tool.auto_approved`（`{ sessionId, toolCallId, toolName, reason, rulePattern? }`）；`TimelineToolCall` 新增可选 `autoApproved` / `autoApprovalReason` 并随历史元数据持久留痕；`PendingApprovalPayload` 新增可选 `isRedline` / `suggestedWhitelistPattern` / `suggestedWhitelistKind`；工具权限策略新增 `lead_auto`（主代理自动审批，可作为全局默认或会话策略）。
- `POST /api/sessions/:id/fork`（`{ entryId? }`）→ `201 SessionDetailDto`（基于 Pi 原生树分叉生成新独立会话；默认与显式节点共用已完成助手回复校验，拒绝 `aborted` / `error` / `toolUse`、中止元数据标记及非助手节点，返回 `400 invalid_fork_entry` 或 `400 nothing_to_fork`；指定 `entryId` 不存在返回 `404 entry_not_found`；全程持有会话操作保留锁，SQLite 写失败时仅清理本次新建文件）
- `POST /api/sessions/:id/continue-in-workspace`（`{ workspaceId, archiveSource? }`）→ `201 SessionDetailDto`（通过 `forkFrom` 绑定目标工作目录并可选在单一事务中归档原自由对话；全程持有会话操作保留锁，事务失败时清理新建文件）
- `GET /api/sessions/:id/context` → `{ context: SessionContextDto }`（上下文占用、`contextBreakdown`、会话累计统计、当前可用工具及已加载上下文/系统提示词文件元数据 `kind` / `scope`。`contextBreakdown` 在上下文用量为正时返回 `total`、原始估算 `estimated`、校准状态 `accuracy`、压缩阈值 `compactAt`（关闭或不可用为 null）、分类估算 `items[{id, group, tokens, count, details}]`。`details` 按占用降序最多 12 条，每条含投影序号 `source`（0 表示系统配置）、简短标签 `label` 和估算 `tokens`。可关联的消息附 `messageId?`，工具结果与调用配对后附 `messageId?` 和 `toolCallId?`。消息 ID 与同一会话详情的映射一致；投影内容被编辑、来源缺失时不提供对应链接。客户端只从当前会话已有历史中按 ID 查看，不通过该接口传输思考正文、系统提示词正文或工具输出。分类（`terminal`、`thinking`、`messages`、`files`、`code`、`otherTools`、`notices`、`tools`、`system`、`skills`、`mcp`、`unclassified`）和当前分支最近 200 次有用量的有效模型响应 `timeline[{index,tokens,cumulative,cache,input,reset,category,categories}]`。`index` 从 1 开始，`cumulative` 为该次上下文总量，`cache` 为缓存读取，`tokens` 为相邻差值，首条与压缩、编辑或切换模型后的基线为 null，重建基线时 `reset=true`；`input` 包含输入与缓存读写，`categories` 是相邻响应间关联的活动类别，`category` 取首个类别或消息。分类使用 Pi `estimateTokens` 估算投影内容，不足归入未归类；超出不多于 5% 时按比例调整（默认 `estimate`），超过 5% 至 15% 标 `adjusted`，超过 15% 标 `mismatch` 并保留估算、隐藏比例，不改变 `contextUsage` 原始值，无法估算或总量未知时为 `null`。累计统计读取 Pi 持久化历史，包含输入、输出、缓存读写 Token；`stats.cost` 为 USD 参考值或 `null`，缺少完整计价信息不填零。目录不可用或运行时恢复失败时仍读取历史统计，`contextUsage: null`、`contextBreakdown: null`，工具及上下文文件列表为空。）
- `GET /api/sessions/:id/context-file?path=` → `{ file: ContextFilePreviewDto }`（仅允许读取该会话已加载列表白名单内的文件，256 KiB 截断）
- `POST /api/sessions/:id/compact`（`{ instructions? }`）→ `200 { compaction: { summary, firstKeptEntryId, tokensBefore } }`（空闲、未归档、工作区存在时触发手动上下文压缩；失败保留原历史并返回 `400 compaction_failed`）
- `GET /api/commands?workspaceId=&sessionId=&assistantId=` → `{ commands: CommandCatalogItem[] }`（每项含 `name`、`command`、`description`、`source: "builtin" | "prompt" | "skill"`、可选 `scope: "user" | "workspace"`、`argHint` 与 `available`；返回内置 `/new`、`/name`、`/compact`，当前作用域发现的可信提示词模板 `/模板名` 及按助手技能选择过滤的 Pi `/skill:<name>` 命令；新草稿可传 `assistantId`，正式会话以自身绑定及运行中的配置为准）

### 助手与资源管理
- `GET /api/assistants` → `{ assistants: AssistantDto[] }`（内置默认助手始终存在且不可删除、不可重命名；返回角色记录含 `description`、`icon`、`systemPrompt`、`modelProvider`/`modelId`/`thinkingLevel`、`skillIds`、`allowedTools`、`mcpServers`、`canBePrimary`、`canBeDelegated`、`maxConcurrency`、`maxCostUsd`、`roleCategory`、`isBuiltin` 等；名称非空且唯一且不超过 40 字符）
- `POST /api/assistants`（`{ name, description?, icon?, systemPrompt?, modelProvider?, modelId?, thinkingLevel?, skillIds?: string[] | null, allowedTools?: string[] | null, mcpServers?: string[] | null, canBePrimary?, canBeDelegated?, maxConcurrency?, maxCostUsd?, roleCategory? }`）→ `201 { assistant }`（空名称或超过 40 个字符返回 `400 invalid_assistant_name`，重名返回 `409 assistant_name_taken`；`maxConcurrency` 范围为 1–8）
- `PATCH /api/assistants/:id` → `{ assistant }`（部分字段更新；不存在返回 `404 assistant_not_found`，内置助手改名返回 `400 builtin_assistant_immutable`，名称为空或超过 40 个字符返回 `400 invalid_assistant_name`，重名返回 `409 assistant_name_taken`；配置保存后通知关联会话 `context.updated`，已接受的任务仍使用原配置）
- `POST /api/assistants/:id/duplicate` → `201 { assistant }`（不存在返回 `404 assistant_not_found`；自动生成不重名副本并复制全部角色配置）
- `DELETE /api/assistants/:id` → `204`（不存在返回 `404 assistant_not_found`，内置助手 `400 builtin_assistant_immutable`；相关会话或相关角色任务忙碌时返回 `409 session_busy`；被协作流水线引用时返回 `409 assistant_referenced_by_pipeline`；删除后绑定该助手的会话回落到默认助手，历史、草稿和显式覆盖不受影响）
- 角色池扩展字段：`allowedTools`（工具白名单，`null` 表示默认全工具，空数组表示禁用工具，主会话与子代理均严格应用）、`mcpServers`、`canBePrimary`（新建与切换主会话强制校验）、`canBeDelegated`、`maxConcurrency`（1–8，按单会话该角色实际并发上限 `min(4, maxConcurrency)` 参与调度）、`maxCostUsd`（单次子代理运行累计已知费用超过上限时中止并标记失败）与 `roleCategory`；数据库迁移 v8 预置 8 个统一内置角色（`builtin-default` 及代码评审、架构设计、排障调试、产品设计、深度研究、数据分析、构建运维），升级存在同名用户助手时按稳定 ID 初始化并保留用户数据。
- `skillIds`：`null` 表示全部当前可用技能，数组表示显式选择（`[]` 表示不使用技能），PATCH 省略表示保持原选择。迁移 v6 将旧版空数组转换为 `null`，防止卸载最后一个已选技能时扩大技能范围。
- `GET /api/assistants/resources?workspaceId=` → `{ resources: SkillCandidateDto[] }`（仅返回当前作用域实际发现的技能，受项目可信状态约束）
  - `id` 为不透明标识。工作区技能绑定到发现路径；旧版工作区技能标识不再生效，需在助手设置中重新选择。用户级技能标识保持不变。同名资源不替代原选择。
- `GET /api/resources?workspaceId=` → `{ resources: { skills, extensions, packages, diagnostics } }`（来源、作用范围、配置启用状态与加载诊断；包条目包含 `source`、`scope`、`filtered`、`installedPath`、`version`（清单声明版本或 null）、`referencingAssistants`。资源条目额外返回 `loaded`（本次目录加载检查结果）、`removable`（可移除的独立文件引用）、`referencingAssistants`；`enabled` 为配置状态，不代表某个已打开会话实际生效。启停不改变已打开的会话运行时；任务空闲后可重载。）
- `POST /api/resources/install`（`{ source, scope: "user" | "workspace", workspaceId?, local? }`）→ `{ installed: true }`（`source` 支持 `npm:包名@版本`、Git URL/`git:` 来源及本地目录，`local` 显式区分本地与远程。`400 invalid_source`、`400 source_not_found`、`400 install_failed`；工作区级变更要求 `workspaceId` 且工作区可信。安装成功后相关空闲运行时按需重建。）
- `POST /api/resources/remove`（同上结构）→ `{ removed: true, affectedAssistantIds: string[] }`（未找到 `404 package_not_found`；原生卸载成功后清理所属作用域的助手技能引用，保留其他技能及本地导入源、会话历史）
- `POST /api/resources/import-file`（`{ kind: "skill" | "extension", path, scope: "user" | "workspace", workspaceId? }`）→ `{ imported: true }`。选择绝对路径技能 Markdown 文件或扩展 .ts/.js 文件；技能经 Pi 检查，重复同范围来源不重复写入。无效文件返回 `400 invalid_source` 或 `400 invalid_skill`。
- `POST /api/resources/remove-file`（同上）→ `{ removed: true, affectedAssistantIds: string[] }`。只移除手工配置的文件路径及对应助手技能引用，不删除源文件；非可移除引用返回 `404 resource_not_imported`。两接口沿用包变更的忙碌、串行和信任约束。
- `POST /api/resources/toggle`（`{ kind: "skill" | "extension", path, source?, enabled, scope, workspaceId? }`）→ `{ updated: true }`（保存指定资源的原生筛选配置，下一次资源目录查询返回对应 `enabled` 状态；未找到可管理资源 `404 resource_not_found`）
- `POST /api/resources/reload` → `{ reloaded: boolean, reason?: "busy", activeTasks }`（有运行中任务时返回忙碌状态；准备或打开运行时与资源变更冲突时返回 `409 session_busy` 或 `409 resources_busy`。成功后释放空闲会话运行时并在下次使用按新配置重建。）
- `GET /api/mcp/servers`（`?workspaceId=`）→ `{ servers, settings: { autoEnableCodemode, codemodeMode, codemodeInlineBudget } }`；读取 `agentDir/mcp.json` 与已信任工作区 `.pi/mcp.json`，服务摘要返回 `name`、`scope`、`transport`（`stdio`/`http`）、`enabled`、`exposure`、`description`、`command`/`args`/`url`、`timeout`、`protocol`、`toolExposure`、`configPath` 及 `envKeys`/`headerKeys`（只返回键名，不回传 secret 值）。`PUT /api/mcp/servers/:name`（`{ scope?: "user" | "workspace", workspaceId?, config }`）→ `{ server }`，按配置文件路径互斥锁 + 同目录临时文件原子替换写入，对已有服务采用字段级合并（保留未回传的 `env`/`headers`/`cwd`/`oauth`/`auth`/`timeout`/`toolExposure` 等原始字段，显式传 `null` 或空值清空，显式拒绝旧 SSE 传输），支持 Stdio 或 Streamable HTTP 服务配置及四档暴露策略 `codemode` / `deferred` / `direct` / `hidden` 与单工具 `toolExposure`；`DELETE /api/mcp/servers/:name`（`?scope=&workspaceId=`）移除配置并返回 `204`；`POST /api/mcp/import`（`{ rawJson, scope?, workspaceId? }`）导入标准 `mcpServers` JSON 并返回 `{ imported: string[] }`；`POST /api/mcp/servers/:name/probe`（`{ workspaceId? }`）使用 `@earendil-works/pi-mcp` 执行单次连通测试并返回 `{ result: { ok, latencyMs, serverName?, serverVersion?, tools, error? } }`（探测后关闭客户端连接，不代表持续连接态）；`PATCH /api/mcp/settings` 更新 `autoEnableCodemode` / `codemodeMode`（`on` / `only`）/ `codemodeInlineBudget` 并返回 `{ settings }`。工作区级配置要求 `workspaceId` 且工作区可信（未选择返回 `400 workspace_required`，目录缺失返回 `409 workspace_missing`，未信任返回 `403 workspace_untrusted`）。会话运行时原生启用 `createMcpExtension`、`createCodemodeExtension`、`createToolSearchExtension`；子代理内存会话禁用这三个内置扩展。
- `GET /api/skills/content?path=&workspaceId=` → `{ skill: { name, description, path, scope, editable, raw, body } }`（仅读取已发现技能，未找到返回 `404 skill_not_found`；仅受管 `agentDir/skills/<name>/SKILL.md` 返回 `editable: true`）；`POST /api/skills/custom`（`{ name, description, content }`）→ `201 { name, path }` 独占创建（名称需匹配小写字母、数字与连字符的 1–64 字符标识，否则返回 `400 invalid_skill_name`；重名返回 `409 skill_exists` 不覆盖）、`PUT /api/skills/custom/:name`（`{ description, content }`）→ `{ name, path }` 仅更新已存在技能（缺失返回 `404 skill_not_found`）、`DELETE /api/skills/custom/:name` → `204` 仅移除受管 `SKILL.md` 并在目录为空时清理空目录（保留目录内用户辅助文件）。
- `GET/POST/PATCH/DELETE /api/pipelines` 管理协作流水线（迁移 v8 预置「规划 → 实现 → 评审」与「定位 → 修复 → 核验」，内置流水线禁止删除；名称非空且唯一 `409 pipeline_name_taken`，步骤 1–8 条 `400 invalid_pipeline_steps`，同 `parallelGroup` 的步骤并发执行）；创建与修改校验每个步骤角色存在且可委派（缺失返回 `404 subagent_role_not_found`，未开启委派返回 `400 subagent_role_not_delegable`），启动前预检全部步骤，失败不执行任何步骤。`GET /api/sessions/:id/subagents` 返回 `{ runs }` 当前会话子代理运行快照（归档会话仍可读）；`POST /api/sessions/:id/subagents`（`{ roleId, task, context? }`）→ `{ run }` 与 `POST /api/sessions/:id/pipelines/:pipelineId/run`（`{ input }`）→ `{ runs, finalOutput }` 在单进程隔离 `AgentSession` 中调度子代理，拒绝归档会话（`409 session_archived`）、目录缺失工作区（`409 workspace_missing`）及关闭中运行时（`503 runtime_shutting_down`），支持显式 `{{input}}` / `{{previous}}` 单次模板替换（用户输入中的同名 token 和 `$&` 保持原样）；子代理模型遵循「角色显式模型 > 父会话模型 > 全局默认 > 可用模型」并遵守禁用规则，工作区信任状态按启动时实时状态读取；`POST /api/sessions/:id/subagents/:runId/cancel` 取消指定运行中子代理并返回 `{ cancelled: boolean }`，停止父会话时级联取消全部活跃子代理并释放调度等待者。会话原生注册 `delegate` 工具（`executionMode: "parallel"`），受最大嵌套深度 2 层、并发上限 4、父级审批策略与 `pi.appendUsage()` 费用归集约束：父任务等待嵌套子任务时暂停占用槽位，子任务结束后恢复，避免父子槽位互等；取消在槽位获取、会话初始化和提示词发送前均生效并释放已创建会话。子代理按最终有效助手消息的 `stopReason` / `errorMessage` 区分 `completed`、`failed` 与 `cancelled`，自动重试的中间错误不作为最终失败；任一步骤失败停止后续步骤。用量按每次模型调用累计上报，缺少完整计价信息时省略 `costUsd` 而不是填报 0。独立子代理运行期间，父会话计入忙碌与 `activeTasks`，相应会话/工作区/服务商受限操作返回 `409 session_busy` / `workspace_busy` / `provider_busy`，任务结束后恢复；Runtime 关闭时有序取消并有界等待子代理清理完成。
- 安装、卸载和重载要求相关任务空闲（用户级为全局，工作区级为相应工作区），正在接受新会话或准备消息时亦会拒绝冲突操作；资源配置变更串行执行，忙碌错误 `409 session_busy`/`409 resources_busy`。工作区缺失或未选择返回 `400`，未信任返回 `409 workspace_untrusted`。不承诺热替换已接受的任务。

### 服务商、模型、应用设置与诊断
- `POST /api/providers/discover`（`{ baseUrl, directoryProtocol: "openai" | "anthropic", apiKey? }`）→ `{ models: [{ id, name, capabilities?: { contextWindow?, maxTokens?, reasoning?, supportsImages? } }] }`。使用与推理协议独立的模型目录协议，访问基础地址下的 `/models`，Anthropic 目录使用其版本头和分页参数；不跟随重定向。除 ID 与名称外，按条目解析 OpenRouter 格式的 `context_length`、`top_provider.max_completion_tokens`、`supported_parameters`、`architecture.input_modalities`，以及 Gemini `models[]` 格式的 `inputTokenLimit`、`outputTokenLimit`；按 `nextPageToken` 续取 `pageToken`，不新增认证协议。无效上限或超出上下文的输出上限不用于预填。缺失字段省略，保存前的发现操作不写入凭据、设置或 Pi 目录。无效目录、上游 HTTP 错误及超时返回明确错误，不回传上游正文或密钥。发现结果不代表模型实际可调用或已知能力。用户确认规格后复用 `POST /api/providers` 的 `models` 字段批量注册。
- 自定义服务商创建与修改接受 `directoryProtocol?: "openai" | "anthropic"`，创建时目录导入模型带 `discovered: true`，有解析字段时带 `capabilitiesFromDirectory: true`；旧记录无来源标记视为手动模型。服务商摘要返回目录协议与 `directoryRefreshedAt`（有成功刷新时）。`POST /api/providers/:id/refresh` 使用已保存地址、协议和 Runtime 凭据获取目录，返回 `{ models, refreshedAt, missingCount }`，其中 models 与发现接口结构相同，仅包含尚未注册的目录项；更新已发现模型的 `directoryMissing`，缺失项的 `available` 为 false，保留注册记录及启停。失败不更新目录。`POST /api/providers/:id/import-models` 接受 `{ refreshedAt, models }`（模型列表采用自定义模型结构），只导入当前目录中尚未注册且明确确认规格的模型；图片与思考能力以该次目录快照为准，缺失时关闭，不从请求推断思考档位。成功返回 204；过期、重复或不在目录中的模型返回 409；两项操作对忙碌服务商均返回 409。连接地址、目录协议及凭据变更使旧目录导入失效。模型摘要返回 `discovered` 和 `directoryMissing`，不回传凭据。
- `GET /api/providers` / `POST /api/providers` / `PATCH /api/providers/:id` / `DELETE /api/providers/:id`（存在使用该服务商的任务时，修改连接配置或删除服务商返回 `409 provider_busy`；`models.json` 采用同目录临时文件原子写入并在启动时自动修复损坏文件；SQLite、`models.json`、Runtime 刷新或 `auth.json` 写入中途失败时执行回滚补偿；删除服务商/模型时同步清理对应 `disabledProviders`/`disabledModels` 标记）
- `PUT /api/providers/:id/api-key` / `DELETE /api/providers/:id/api-key`（存在使用该服务商的任务时返回 `409 provider_busy`）
- `POST /api/providers/:id/check` → `{ result: { ok, statusCode, latencyMs, message, checkedAt } }`（使用非推理探针请求检查连通性与凭据，不暴露密钥，错误消息中的 URL 内嵌凭据自动脱敏；写回结果前校验配置版本与凭据状态，过期结果不覆盖新配置）
- `POST /api/models/:providerId/:modelId/check` → `{ result: { ok, latencyMs, message, checkedAt } }`。显式触发、使用 Pi 当前模型及认证，固定短文本输入、请求输出预算最多 32 Token、12 秒取消信号；不传工具、不创建会话、不保存响应正文或更改配置。模型不可用时返回 400，服务商忙碌时返回 409，实际推理失败返回 `ok: false` 与脱敏提示。此检查仅验证本次文本推理，不证明全部能力；结果不影响 `available`。
- `GET /api/models` 仍返回完整目录，`managed` 表示是否已添加。内置模型按服务商 ID 与模型 ID 保存添加关系；手动创建和明确导入的自定义模型直接视为已添加。未添加时 `enabled`、`available` 均为 false；已添加模型仍受服务商启停、模型启停、凭据和目录缺失状态约束。`GET /api/providers` 的 `modelCount` 为已添加数量，包含停用项。停用模型或移除密钥不取消添加关系。
- `PUT /api/models/:providerId/:modelId/membership`，请求 `{ managed: boolean }`，成功返回 204。添加内置模型需要服务商已配置；重复添加不重置启停。移除时同步清除该模型停用项，不改历史、固定默认值和助手绑定。拒绝不存在的模型（404 `model_not_found`）、自定义模型（400 `custom_model_membership`）、未配置时新增（400 `provider_not_configured`）和服务商忙碌（409 `provider_busy`）。未添加模型不能通过启停接口或设为固定默认模型绕过添加（400 `model_not_managed`）。
- `GET /api/models` / `POST /api/providers/:id/models` / `PUT /api/models/:providerId/:modelId` / `PATCH /api/models/:providerId/:modelId` / `DELETE /api/models/:providerId/:modelId`（批量创建、单模型、目录导入与默认设置共用统一参数校验：非法思考档位返回 `400 invalid_thinking_level`，非法上下文/输出上限返回 `400 invalid_model_limits`；模型摘要返回 `supportsImages: boolean`，源自 Pi `model.input` 是否包含 `'image'`；新增自定义模型支持 `supportsImages?: boolean`；`PATCH /api/models/:providerId/:modelId` 支持 `{ enabled: boolean }` 启停模型；PUT 使用新增自定义模型的参数结构，编辑名称、输入能力、思考档位、上下文与输出上限，不改变服务商和模型 ID（改 ID 返回 `400 model_id_immutable`），保留启停状态；忙碌服务商的编辑和删除返回 `409 provider_busy`）
- 模型摘要新增 `capabilitySource`（`pi`、`directory`、`manual`、`unconfirmed`；`directory` 仅表示存在目录解析字段，不代表推理验证通过），可选 `catalogReference`（唯一匹配模型 ID 与 API 的内置目录参考，包含来源服务商、输入能力、思考档位、上下文及输出上限和档位映射）、`thinkingLevelMap` 与 `compat`。自定义模型编辑保存后为手动配置；目录刷新不覆盖能力。模型写入支持 `thinkingLevelMap`（档位到非空服务商值的映射）及 `compat`（协议相关字段：Completions 支持 `supportsDeveloperRole`、`supportsStore`、`supportsReasoningEffort`、`supportsUsageInStreaming`、`maxTokensField`；Responses 支持 `supportsDeveloperRole`、`supportsMaxOutputTokens`），未设置项沿用 Pi 默认行为；与当前 API 无关的兼容项不投影。上下文与输出上限为正整数，编辑时输出上限不得超过上下文。思考档位包含 `off/minimal/low/medium/high/xhigh/max`，可用档位由 Pi 原生逻辑决定。
- `GET /api/settings` / `PATCH /api/settings`（`defaultModel`, `defaultThinkingLevel`, `approvalPolicy: "always" | "high_risk" | "lead_auto"`, `projectResourcePolicy: "ask" | "deny"`；默认 `approvalPolicy` 为 `"always"`，设置为 `full_access` 返回 `400 invalid_policy`，非法思考档位返回 `400 invalid_thinking_level`。）
- `GET /api/settings/advanced` / `PATCH /api/settings/advanced` 管理 Pi 运行与网络高级设置（`compactionEnabled`、`compactionReserveTokens`、`compactionKeepRecentTokens`、`cacheWarming: "off" | "streaming" | "idle"`、`transport: "auto" | "sse" | "websocket" | "websocket-cached"`、`retryEnabled`、`retryMaxRetries`、`httpProxy`）；`httpProxy` 校验仅允许 `http://` / `https://` URL（非法返回 `400 invalid_proxy_url`），保存后同步更新 Bun `fetch` 读取的大小写 HTTP/HTTPS 代理变量及 `no_proxy`/`NO_PROXY` 回环例外，清空时恢复继承的代理设置，仍有代理时保留回环直连；空闲会话立即释放，忙碌会话标记结算后重建。
- `POST /api/workspaces/git/clone`（`{ repoUrl, targetDir, name?, branch?, depth? }`）与 `POST /api/workspaces/git/worktree`（`{ repoPath, targetDir, branch, createBranch?, name? }`）支持从 Git 仓库克隆或派生 Worktree 创建工作区（数据库迁移 v9 记录 `sourceType` / `gitUrl` / `gitBranch` / `gitParentPath`）；在执行任何 Git 副作用前先规范化路径并检查是否已存在注册工作区（冲突返回 `409 workspace_exists`），目标目录非空返回 `409 target_dir_not_empty`，拒绝 `-` 前缀参数注入（`400 invalid_git_arg`），拒绝带内嵌用户名/密码/令牌凭据的仓库地址（`400 git_credentials_in_url`）并对 Git 报错文本脱敏。SSH 远程工作区留待下个工程阶段。
- `GET /api/diagnostics` → `{ diagnostics: { connected, runMode: "local", activeTasks, availableModels, appVersion, piVersion, pid } }`。脱敏复制由 Client 使用当前连接状态、版本、平台及本次实际查询的计数生成白名单摘要，不复制 PID、地址、端口、凭据、路径、原始错误、日志或会话；查询失败计数为未知，不自动上传。

## WebSocket 实时事件契约（/ws）

客户端连接 `/ws` 时携带相同 Bearer token；服务端立即推送 `runtime.ready`，随后广播会话及工具实时事件（`apps/runtime/src/transport/events.ts`）：

| 事件 `type` | 关键字段 | 语义 |
| --- | --- | --- |
| `runtime.ready` | `version, piVersion, activeSessions` | 握手建连及断线重连后下发各活跃会话真实运行状态 |
| `session.status` | `sessionId, status, errorMessage?` | 会话状态切换（`idle` / `running` / `waiting_approval` / `stopping` / `stopped` / `completed` / `failed`） |
| `session.updated` | `sessionId` | 会话元数据变更（重命名、归档、分叉、删除、延续）通知刷新列表 |
| `session.queue` | `sessionId, queue` | 本会话 Pi 实际引导/后续队列及已返回待取回文本的完整快照；队列项不提前插入历史；详情加载时保留请求发出后收到的更新 |
| `session.activity` | `sessionId, phase ("requesting" \| "thinking" \| "responding" \| "preparing_tool"), toolName?, modelProvider?, modelId?, thinkingLevel?` | 运行期间来自 Pi SDK 真实流式阶段事件的去重状态提示（请求模型、思考、生成、准备工具调用）；不构造虚拟进度 |
| `session.retry` | `sessionId, phase, attempt, maxAttempts?, success?, errorMessage?` | SDK 自动重试开始/结束进度提示 |
| `session.compaction` | `sessionId, phase ("start" \| "end"), reason ("manual" \| "threshold" \| "overflow"), summary?, tokensBefore?, aborted?, willRetry?, errorMessage?` | 自动或手动上下文压缩开始/结束与结果 |
| `message.start` | `sessionId, message` | 新消息开始进入时间线 |
| `message.delta` | `sessionId, messageId, kind ("text" \| "thinking"), delta` | 助手文本或思考过程流式增量 |
| `message.complete` | `sessionId, message` | 消息生成结束并落定完整内容及 stopReason |
| `tool.start` | `sessionId, messageId, toolCall` | 工具调用卡片启动 |
| `tool.update` | `sessionId, toolCallId, output` | 工具当前累计输出快照，客户端替换对应调用的输出 |
| `tool.end` | `sessionId, toolCallId, output, isError, truncated, durationMs?` | 工具调用结束（工具状态含 `running` / `pending_approval` / `completed` / `failed` / `denied` / `cancelled`）；`truncated` 依据 Pi 工具真实 `details.truncation.truncated`、搜索/目录数量上限或行截断元数据，历史映射使用同一规则，不按输出长度推断。`output` 保留 SDK 返回的文本，客户端折叠不改变截断标记；`durationMs` 仅透传 SDK/工具提供的真实耗时（非负毫秒），缺失时省略。 |
| `approval.requested` | `approval (PendingApprovalPayload)` | 每次询问，或自动审批检测到需确认的操作时，挂起对应工具调用并等待用户决定；载荷包含可选真实 `cwd` 与 `approvalPolicy` |
| `approval.resolved` | `sessionId, approvalId, toolCallId?, decision` | 审批完成（`allow` / `deny` / `cancelled`），可选附带关联 `toolCallId` 供客户端精确收敛工具状态 |
| `tool.auto_approved` | `sessionId, toolCallId, toolName, reason, rulePattern?` | 主代理自动审批按白名单或工作区安全规则自动放行工具调用；客户端据此更新工具状态并提示放行原因 |
| `context.updated` | `sessionId` | 上下文统计或加载文件更新 |
| `resources.reloaded` | — | 资源重载完成（配置变更锁释放后推送），客户端刷新资源目录与助手技能候选并更新重载反馈；已打开检视器按需刷新 |
| `subagent.spawned` | `sessionId, run (SubagentRunPayload)` | 子代理进入调度队列并开始跟踪 |
| `subagent.progress` | `sessionId, runId, status, previewText?, activeTool?` | 子代理进入运行态、调用工具或产出阶段性文本摘要 |
| `subagent.completed` | `sessionId, run (SubagentRunPayload)` | 子代理结束（`completed` / `failed` / `cancelled`），包含输出摘要、真实耗时与用量 |

说明：`TimelineMessage`（用于会话详情及 `message.start` / `message.complete`）支持可选 `displayText?: string` 与 `attachments?: TimelineAttachment[]`（图片附件包含 base64 `data` 供时间线缩略图展示，文本附件与工作区文件引用保留名称/路径与大小元数据，通过 Pi 自定义条目 `qingluan:message-attachments` 持久化），并可选透传 Pi/上游原生 `thinkingLevel?: string`、`durationMs?: number`、`usage?: TimelineMessageUsage`（`input`、`output`、`cacheRead`、`cacheWrite`、`reasoning?`、`totalTokens`），缺失时省略、不按消息时间差估算。实时与历史 `timestamp` 统一优先取 Pi 原始消息时间戳并归一化为 ISO 字符串。主动停止归一化与被阻断审批终态分别通过 Pi 自定义条目 `qingluan:message-aborted`、`qingluan:approval-resolution` 持久化，会话卸载重载后仍按结构化 `stopReason`（`'aborted'`）与工具状态（`'denied'` / `'cancelled'` / `'pending_approval'`）还原，不依赖匹配英文错误文案。`tool.start` 携带对应 assistant 的 `messageId`，`message.complete` 为 assistant 附带已提取的 `toolCalls`，且同一会话内历史快照与实时流式消息 ID 保持一致。会话摘要与详情的 `assistantId` 表示当前绑定，`modelProvider` / `modelId` / `thinkingLevel` 为最近执行的实际选择，`modelOverrideProvider` / `modelOverrideId` / `thinkingOverride` 表示持久化的显式覆盖（`null` 为继承）。新增轮次通过 Pi 自定义条目 `qingluan:turn-assistant` 保存助手 ID 与名称，历史及实时 assistant 消息可携带 `assistantId` / `assistantName`，不追溯填充旧历史。迁移 v5 将原会话的模型和思考深度实际值保留为显式覆盖，以免升级改变原有选择。

### 重连与状态再同步

- WebSocket 断开时，Client 进入 `reconnecting` 状态并以定时重连恢复；如进程已异常退出则显示错误横幅并提供「重新连接」入口（「重启运行环境」位于设置 → 关于青鸾 → 状态与诊断）。 Client 保留消息、草稿和最后已知会话状态，清除仅由实时事件得知的活动阶段、重试和压缩进行中提示；重新连接后不从缺失字段推断具体阶段，直到新的事件或实际工具状态可用。
- 每次重连成功后，Client 重新拉取当前连接下的真实状态：工作区、会话列表、服务商、模型、应用设置、诊断、助手与技能候选、资源目录、MCP 服务、提示词与模板、自动审批规则、高级设置及当前选中会话详情等，以 Runtime 真实状态为准，不丢失本地未发送草稿，也不重复启动已运行任务。

## 契约同步约束

API、请求与响应结构、事件字段、状态、错误、权限、取消和重连语义发生变化时，必须在同一开发任务中同步更新 Client 和 Runtime 对应实现、本文及受影响的测试。未实现的后续阶段能力保持明确边界，不提前宣称交付。
