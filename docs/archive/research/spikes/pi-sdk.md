# Pi SDK 核心技术预研

功能范围与语义依据 [功能映射与设计基线](../../../feature-matrix.md)。所有预研代码独立于正式业务工程，不以模拟模型测试代替真实服务商验收。

## 任务索引

| 编号 | 验证范围 | 状态 |
| --- | --- | --- |
| SP-01 | 最小 SDK、会话创建、流式事件与空闲释放 | 已通过（本机模拟模型） |
| SP-02 | 执行生命周期、停止、取消、异常与重试 | 已通过（5 个本机模拟场景） |
| SP-03 | 持久化、恢复、多会话隔离与运行时切换 | 已通过（3 个本机模拟场景） |
| SP-04 | Tree、Fork、Clone、cwd 及跨项目历史延续 | 已通过（4 个本机模拟场景） |
| SP-05 | [工具、审批拦截与项目信任](sp-05-tools.md) | 已通过（4 个本机场景） |
| SP-06 | [模型与认证](sp-06-models.md) | 已通过（2 个本机场景） |
| SP-07 | [上下文与压缩](sp-07-context.md) | 已通过（3 个本机场景） |
| SP-08 | [资源管理与重载](sp-08-resources.md) | 已通过（2 个本机场景） |
| SP-09 | [Steering、Follow-up 与 MCP](sp-09-queues-mcp.md) | 已通过（2 个本机场景，v1.1 边界） |
| SP-10 | [Flutter 桌面基线、进程管理、渲染与平台输入](sp-10-flutter.md) | 部分通过（3 个新增测试，原生平台验收待补） |

## SP-01 基础接入

关联 P01-01/02/03、P02-01/05、P04-01/04、P08-14。2026-11-26，Linux x64 环境。预研锁定 Node.js 26.13.1、npm 11.20.0、@earendil-works/pi-coding-agent 1.6.1、TypeScript 7.0.2、@types/node 26.6.11、Prettier 3.10.1。锁文件固定依赖，正式生产 SDK 版本仍须完成后续兼容预研再确认。

代码：[01-basic-session.test.ts](../../../../apps/runtime/spikes/01-basic-session.test.ts)。

### 复现

仓库根目录的 mise.toml 已指定 Node 版本。先检查并信任该项目配置，安装指定版本，再执行：

```sh
mise install
cd apps/runtime
mise exec -- node --version
mise exec -- npm ci
mise exec -- npm run format:check
mise exec -- npm run check:spikes
mise exec -- npm run spike:01
```

本次 mise 下载 tar.gz 超时，改为从 Node 官方发行目录下载同版本 Linux x64 tar.xz，对照官方 SHASUMS256.txt 校验通过并临时运行；不更改项目 Node 基线。先用已有 Node 22.22.0 解析并安装依赖生成锁文件，随后在实际 Node 26.13.1 上重新执行 npm ci、格式、严格源码类型检查、编译和测试，最终全部通过。npm ci 提示一个传递依赖废弃及 protobufjs 安装脚本未列入允许列表；未额外放行脚本，后续正式打包须核对安装脚本及平台依赖。

### 实验边界

- 测试在临时目录内创建工作目录与 agentDir，使用 SessionManager.inMemory、SettingsManager.inMemory、DefaultResourceLoader 与 ModelRuntime.create；禁用外部扩展、技能、模板、主题、上下文文件和全部工具（noTools: 'all'）。
- 本机 HTTP 服务绑定 127.0.0.1 随机端口，提供确定性 OpenAI Chat Completions SSE 响应。Pi 自身从临时 models.json 注册模型并真实发 HTTP 请求、解析 SSE、执行 Agent Loop；测试只替换模型服务端，不替换 SDK 会话或事件。虚构密钥仅用于本地 fixture，没有外部模型请求或费用。
- 流式内容为两个片段 Hello 和 Qingluan.，模型端用量字段也是 fixture 数据，不是实际推理用量。
- 测试断言会话初始为空、HTTP 请求包含用户消息及 stream=true、增量拼接与最终回复一致、事件顺序、完成后空闲。取消订阅后再次 prompt，验证旧订阅未收到新事件。finally 释放空闲会话、关闭临时服务并清理目录；测试进程正常退出。
- Pi 的已发布声明文件在 NodeNext 下存在 JSON 导入属性及 Node path.PlatformPath 类型兼容错误；采用与上游 tsconfig.base.json 一致的 skipLibCheck: true，仅跳过依赖声明文件检查，自有 TypeScript 源码 strict/noUnusedLocals/noUnusedParameters 保留，未使用 any 断言、ts-ignore 或修改依赖文件。正式工程应持续评估上游修复；正式 ESLint 规则与业务构建尚未初始化。

### 实测结果

| 验证 | 结果 |
| --- | --- |
| npm ci / Prettier / tsc | 通过 |
| SDK 注册本机模型，createAgentSession 与 prompt | 通过 |
| 真实 HTTP/SSE 文本增量及最终回复 | 通过 |
| 正常 run 的 agent_start、agent_end、agent_settled 顺序 | 通过，agent_settled.aborted 为 false |
| 历史消息角色 | system、user、assistant（初始空历史，首次 prompt 后生成系统消息） |
| 取消订阅，再次执行 | 通过，旧订阅未收到新事件 |
| 空闲 dispose、HTTP 关闭及测试退出 | 通过 |

观测事件序列（单次正常、无工具、无重试）：

```text
agent_start -> turn_start
-> message_start -> message_end
-> message_start -> message_end
-> message_start -> message_update -> message_update
-> message_update -> message_update -> message_end
-> turn_end -> agent_end -> agent_settled
```

文本增量：`["Hello ", "Qingluan."]`。最终一次完整验证：1 个集成测试通过，0 失败；本次只验证这一条最小可复现链路，不以测试数量推断整个 SDK 的完成率。

### 对青鸾设计的影响

- 原生支持：createAgentSession、prompt、subscribe、取消订阅、空闲 dispose；Runtime 无需自行实现 Agent Loop。
- 需要适配：message_update 的 text_delta 用于实时渲染，message_end 为完整消息依据（官方 SDK 文档）；系统消息与用户、助手、工具等消息须分类，不能将每条历史当作普通可见气泡。
- 结束语义：官方 SDK 明确 agent_end 只表示一次低层运行结束，可能继续重试或处理队列；agent_settled 表示不再自动继续。本轮确认正常路径二者先后顺序；不能据此认定所有结束均成功，异常、取消和重试须在 SP-02 实测后再定义产品终态。
- 正式 Runtime 仍未实现。AgentSessionRuntime 切换与销毁、活跃停止/取消、持久化、工具、真实服务商凭据、实际 Token 统计、压缩、三平台及 Flutter 原生渲染均不在 SP-01 验收范围。HTML 不修改；首版分层与原型覆盖状态不变。

官方固定版本依据：[SDK](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sdk.md)、[模型配置](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/models-configuration.md)、[上游编译配置](https://github.com/earendil-works/pi/blob/v1.6.1/tsconfig.base.json)。

## SP-02 执行生命周期、停止与重试

关联 P01-01/02/03、P08-02/14、Q01-13。2026-11-26，沿用 SP-01 的 Node.js 26.13.1、Pi SDK 1.6.1 和 Linux x64 环境，未调整依赖版本。代码：[02-execution-lifecycle.test.ts](../../../../apps/runtime/spikes/02-execution-lifecycle.test.ts)，与 SP-01 共享 [local-model.ts](../../../../apps/runtime/spikes/local-model.ts) 的本机模型服务与隔离会话创建；仅抽取实际重复的测试设施，不引入正式业务架构。

### 复现与实验条件

```sh
cd apps/runtime
mise exec -- npm ci
mise exec -- npm run format:check
mise exec -- npm run check:spikes
mise exec -- npm run spike:02
mise exec -- npm run test:spikes
```

本轮沿用经官方校验的临时 Node.js 26.13.1 发行包。模型替身返回正常 SSE、保持流未结束以观测请求取消、HTTP 401 或 HTTP 503。全部工具、上下文压缩及缓存预热关闭；关闭 provider 层自动重试，以独立观察 AgentSession 层重试。实验将会话层重试上限设为 1、延时 20 ms，取消重试场景设为 2000 ms 以确定性地等待重试事件；这些是测试参数，不是产品默认设置。所有请求仅发往本地随机端口，不调用付费模型。

### 实测结果

`agent_end.willRetry`、`agent_settled.aborted`、助手 `message_end.stopReason` 及 `auto_retry_end.success` 实际数据：

| 场景 | HTTP 请求数 | 助手 stopReason 序列 | willRetry 序列 | settled.aborted | retry_end.success | prompt 返回 |
| --- | ---: | --- | --- | --- | --- | --- |
| 正常完成（SP-01 回归） | 1 | stop（SP-02 恢复场景也验证） | false | false | 无 | resolve |
| 活跃流停止 | 1 | aborted | false | true | 无 | resolve |
| 不可重试的 401 | 1 | error | false | false | 无 | resolve |
| 503 后恢复 | 2 | error、stop | true、false | false | true | resolve |
| 503 重试耗尽 | 2 | error、error | true、false | false | false | resolve |
| 503 后等待重试时取消 | 1 | error | true | true | false | resolve |

活跃流停止：观察到首个 text_delta 后调用 session.abort()，HTTP 服务端在正常 EOF 前收到 close；abort() 与原 prompt() 均 resolve，isIdle 为 true、isStreaming 为 false。随后在同一个 sessionId 再次 prompt，成功返回完整回复；不是通过销毁或新建会话假装恢复。重试取消：收到 auto_retry_start 后调用 abort()，未发出第二个 HTTP 请求；最后的助手消息仍为 error，但最终 settled.aborted 为 true。重试成功：前一轮 agent_end.willRetry 为 true，后续正常回复，最终才有一次 agent_settled。失败场景：prompt resolve，并不等价于成功；401 助手消息实际包含认证错误，重试耗尽最终仍为 error。五个 SP-02 场景与 SP-01 回归共 6 个测试通过。

### 对青鸾设计的影响

- 正常已接受的 Agent 执行，依据 agent_settled 与最终助手消息的 stopReason、错误信息以及实际运行状态归纳产品终态，不将 prompt resolve、任意 agent_end 或单一 aborted=false 当作成功。
- 停止通过 session.abort() 并等待原执行结束与空闲；已取消的重试即使保留最后一个 error 消息，也以 settled.aborted=true 判定取消。禁止使用 dispose() 作为普通停止。主动停止后保留同一会话及已取得的真实历史，不自动回滚文件操作。
- agent_end.willRetry=true 时仍为运行中；auto_retry_start/end 可用于提示重试状态，不能把暂时失败当作任务终态，也不额外叠加一套青鸾自动重试。v1.0 沿用 SDK 默认重试策略；高级设置仍按功能基线留到 v1.1。
- 测试验证了正常文本、模型 HTTP 错误、活跃流与会话层重试取消。实际工具执行中取消、审批等待、提交前拒绝/异常、其他 stopReason（如长度限制）、provider 层重试、队列、并发任务及进程退出须另行验证；目前不据这六种场景固化完整状态枚举或 HTTP/WS 字段。

官方依据：[SDK 生命周期与事件](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sdk.md)、[AgentSession 源码](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/src/core/agent-session.ts)、[设置](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/settings.md)。

## SP-03 会话持久化、并发与运行时切换

关联 P02-01/02/03/04/05、Q01-03/13、P08-14。2026-11-26，沿用 Pi SDK 1.6.1、Node.js 26.13.1、Linux x64 及本机 SSE 模拟模型。代码：[03-session-management.test.ts](../../../../apps/runtime/spikes/03-session-management.test.ts)。共享测试设施 local-model.ts 改用 SDK 自带 createAgentSessionServices、createAgentSessionFromServices、createAgentSessionRuntime，允许在同一测试中创建多个运行时、共享同一个 ModelRuntime，并通过 SDK 原生 dispose 释放；不引入业务会话容器、调度器或数据库。

### 复现

```sh
cd apps/runtime
mise exec -- npm ci
mise exec -- npm run format:check
mise exec -- npm run check:spikes
mise exec -- npm run spike:03
mise exec -- npm run test:spikes
```

### 实测结果

| 场景 | 实际行为 |
| --- | --- |
| 持久化会话创建与首次提交 | SessionManager.create(cwd, sessionDir) 分配 ID 与路径，空会话没有 JSONL 文件且不出现在 list；首条用户消息在模型流尚未结束时已写入 JSONL |
| 历史、名称与恢复 | 执行完成后 setSessionName，释放运行时，再通过 SessionManager.open(file) 创建新 SDK 对象；同一 ID、cwd、名称、活动叶子及历史消息均保持，list 返回同一条记录 |
| 恢复后的真实请求 | 后续 prompt 的实际 HTTP 请求携带第一条用户消息、第一条助手回复和新的用户输入；未创建另一份会话历史文件 |
| 两个持久化会话并发 | 同一进程、同一 cwd、共享 ModelRuntime；两个独立 AgentSessionRuntime 同时 streaming，各自拥有独立 ID、JSONL、模型请求与事件 |
| 停止隔离 | abort A 后 A settle.aborted=true，B 仍 streaming 且未发出 settled；B 继续完成且 aborted=false。两者请求和历史均不包含对方独有消息 |
| 原生运行时替换 | 活跃会话上调用 runtime.newSession() 会取消旧流、等待旧会话结束，旧用户消息和 aborted 助手消息保留在原 JSONL；beforeSessionInvalidate、setRebindSession 回调被调用，新旧对象及 ID 不同 |
| 重新绑定与恢复 | 新会话 prompt 不会通知旧订阅；空闲时 switchSession(旧文件) 创建不同 SDK 对象但恢复旧 ID 和 aborted 历史，重新触发宿主绑定回调；继续 prompt 不携带新会话的历史 |

新增 3 个场景测试，SP-01/02 回归均通过，共 9 个测试。所有模型请求仅连接 127.0.0.1 随机端口；会话文件仅位于临时目录，测试结束清理。复现仍是同一进程中释放并重建 SDK 对象，不等于已经完成整个应用退出重启、异常断电或真实服务商验证。共享 ModelRuntime 的测试仅涉及受控文本模型；不能据此承诺任意扩展、凭据刷新、同一文件并发写入或多进程安全。

### 对青鸾设计的影响

- 原生 JSONL 继续作为 Agent 历史事实来源，SQLite 只存青鸾自身的项目、会话索引及业务元数据。利用 Pi 首次会话消息才创建实际历史文件的机制，但单草稿、提交前校验与首次接受后的业务登记仍由青鸾负责。会话索引与 JSONL 文件的失败恢复、删除与归档一致性须在正式工程验证。
- 产品视图切换仅改变可见会话和 UI 订阅，不应停止后台任务。可为独立活动会话保留各自的 AgentSessionRuntime / AgentSession，按会话 ID 管理事件和停止；不为每个会话启动一个 Node.js 进程，不提前固定缓存或并发上限。
- AgentSessionRuntime 是单个当前会话的所有者，而非多会话调度器。源码表明 newSession、switchSession 等原生替换操作会先 abort、发出 shutdown、调用失效回调并 dispose 旧会话；创建替换对象失败时错误会向宿主传播，不能假定旧对象仍可继续使用。实际测试覆盖活跃 newSession、空闲 switchSession、旧订阅不接收新对象事件及重新绑定；替换失败恢复尚未实测。
- 分叉、克隆、树内历史导航、跨 cwd 延续及缺失工作目录的具体语义仍由 SP-04 验证；工具执行并发与项目权限隔离留待 SP-05，进程退出/重启及三平台打包留待后续验证。HTML 原型与功能分层不变。

官方固定版本依据：[SDK](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sdk.md)、[SessionManager](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/src/core/session-manager.ts)、[AgentSessionRuntime](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/src/core/agent-session-runtime.ts)、[Sessions](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sessions.md)。

## SP-04 会话分支与工作目录

关联 P02-05/06/07/08/09/17、Q01-05。2026-11-26，Pi SDK 1.6.1、Node.js 26.13.1、Linux x64。使用 SP-03 本机模拟模型、临时工作区及真实 Pi JSONL。新增 [04-session-branches.test.ts](../../../../apps/runtime/spikes/04-session-branches.test.ts) 和 [04-session-cwd.test.ts](../../../../apps/runtime/spikes/04-session-cwd.test.ts)，分别验证历史分支和目录绑定。

### 复现

```sh
cd apps/runtime
mise exec -- npm ci
mise exec -- npm run format:check
mise exec -- npm run check:spikes
mise exec -- npm run spike:04
mise exec -- npm run test:spikes
```

### 实测结果

| 操作 | SDK 方法 | 身份、历史与目录 |
| --- | --- | --- |
| Tree 选择用户消息 | session.navigateTree(userEntryId, { summarize: false }) | 同一 ID、同一 JSONL；活动叶子移动到用户节点之前，editorText 返回选中用户消息；不删原分支 |
| Tree 选择助手回复 | session.navigateTree(assistantEntryId, { summarize: false }) | 活动叶子位于选中回复；无 editorText；后续 prompt 追加新分支，仅发送活动路径 |
| Tree 仅导航后重开 | SessionManager.open(file) | 无新条目时导航不写 JSONL，重开恢复最后追加条目，而非仅在内存中选中的叶子；追加新消息后该分支成为重开路径 |
| 默认 Fork | runtime.fork(userEntryId) | 新 ID、独立 JSONL、原文件为 parentSession；包含选中用户节点之前的路径，不含该用户节点，selectedText 返回原文供编辑 |
| 包含回复的 Fork | runtime.fork(assistantEntryId, { position: 'at' }) | 新 ID、独立 JSONL；包含选中回复，不含之后的消息；不返回 selectedText |
| Clone | runtime.fork(activeLeafId, { position: 'at' }) | 与固定版本 CLI handleCloneCommand 一致；仅复制所选活动路径，不复制其他历史分支 |
| 跨 cwd 延续 | SessionManager.forkFrom(sourceFile, targetCwd, targetSessionDir) | 默认生成新 ID、新 JSONL；新 header 记录目标 cwd 和源文件 parentSession；复制源文件全部持久化条目，包括其他分支，重开叶子为最后追加节点，不继承未持久化的导航位置 |
| 缺失 cwd | runtime.switchSession(file) | MissingSessionCwdError；测试中当前宿主会话未被替换，原历史未改动 |
| 临时覆盖 cwd | runtime.switchSession(file, { cwdOverride: replacement }) | 保留源 ID 和原 JSONL，本次 SDK 使用新 cwd 并将新消息追加到原文件；源 header 仍为原目录，再次不带覆盖打开仍提示缺失 |
| 永久恢复到新目录 | SessionManager.forkFrom(file, replacement, sessionDir) | 新 ID 与目标 cwd，保留源文件；可以重开并继续历史 |

实际四个测试场景：Tree/Clone、before/at Fork、跨 cwd 完整历史复制、缺失 cwd 及临时/永久恢复，全部通过。直接比对模型 HTTP 请求确认历史包含/排除关系，比较源文件字节确认复制没有修改源历史；Tree/Clone 及跨 cwd 测试写入的工作区标记文件保持不变。所有模型请求仅连接本机临时端点，未启用工具或摘要调用。

### 对青鸾设计的影响

- P02-08 现有「从助手回复分叉」可以原生实现，使用 position: 'at' 并包含选中已完成回复，源会话和工作区保留。不要求用户先选择历史用户消息；默认 before Fork 与完整 Tree 的用户编辑分支语义分别保留证据，不新增 v1.0 重复入口。P02-09 克隆候选是整个当前活动路径的独立会话。原生 runtime.fork 会替换其宿主旧对象，正式工程应按 SP-03 区分独立会话管理与界面切换。
- Q01-05 原型「移动到项目」不可直接改 UI 归属或把临时 cwdOverride 当成持久迁移。推荐「在项目中继续」，使用 forkFrom 建立目标目录的新会话，保留源历史和身份，不自动删除源会话；待原型终审确认名称、原会话展示/归档、草稿与附件的保留或转移、索引登记和失败清理。此处是可行技术方案与待评审产品语义，不是已经实现的新交互。若要求原会话 ID 永久不变，当前实测不能支持该承诺。跨目录复制不迁移文件，也不意味着源历史中的路径或工具结果在目标工作区自动有效。
- P02-17 缺失目录的历史仍可读；建议允许取消、重新选择目录后创建独立会话，临时覆盖仅作为明确区分的备选（会追加至原历史，重新打开仍需选择），是否在首版呈现临时选项待终审。目标目录权限及项目可信必须按实际授权验证，不以历史继承替代。
- P02-05/06/07 需明确活动叶子持久化边界：Pi 的追加记录可持久化分支，但无新条目时仅内存导航不持久。v1.0 维持只读历史定位；将来实现完整 Tree 如需恢复精确导航位置，仅记录必要的叶子 ID 元数据并验证恢复，不复制整套历史。分支摘要、工具历史/压缩与跨 cwd 路径/信任的特殊情况尚未实测。

固定版本依据：[SDK](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sdk.md)、[Sessions](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sessions.md)、[SessionManager](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/src/core/session-manager.ts)、[AgentSessionRuntime](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/src/core/agent-session-runtime.ts)、[目录缺失处理](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/src/core/session-cwd.ts)、[CLI 克隆实现](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/src/modes/interactive/interactive-mode.ts)。

## SP-05～SP-10 独立记录

各项结果见本页任务索引所链接的独立文档。SP-01～SP-09 合计 26 个本机 SDK 集成测试通过；SP-10 的 3 个新增 Flutter/Dart 测试及 1 个既有回归通过，原生桌面能力尚未完全验收。后续按功能基线定向收口原型，保持正式工程与预研证据分离。
