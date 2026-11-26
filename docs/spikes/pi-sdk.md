# Pi SDK 核心技术预研

功能范围与语义依据 [功能映射与设计基线](../feature-matrix.md)。所有预研代码独立于正式业务工程，不以模拟模型测试代替真实服务商验收。

## 任务索引

| 编号 | 验证范围 | 状态 |
| --- | --- | --- |
| SP-01 | 最小 SDK、会话创建、流式事件与空闲释放 | 已通过（本机模拟模型） |
| SP-02 | 执行生命周期、停止、取消、异常与重试 | 已通过（5 个本机模拟场景） |
| SP-03 | 持久化、恢复、多会话隔离与运行时切换 | 下一项 |
| SP-04 | Tree、Fork、Clone、cwd 及跨项目历史延续 | 待验证 |
| SP-05 | 工具、审批拦截与项目信任 | 待验证 |
| SP-06 | 模型目录、API Key、兼容服务商及动态思考档位 | 待验证 |
| SP-07 | Token、费用、上下文与压缩 | 待验证 |
| SP-08 | Skills、Extensions、Packages、资源重载 | 待验证 |
| SP-09 | Steering、Follow-up、MCP 等 v1.1 能力边界 | 待验证 |
| SP-10 | Flutter 桌面基线、进程管理、渲染与平台输入 | 待验证 |

## SP-01 基础接入

关联 P01-01/02/03、P02-01/05、P04-01/04、P08-14。2026-11-26，Linux x64 环境。预研锁定 Node.js 26.13.1、npm 11.20.0、@earendil-works/pi-coding-agent 1.6.1、TypeScript 7.0.2、@types/node 26.6.11、Prettier 3.10.1。锁文件固定依赖，正式生产 SDK 版本仍须完成后续兼容预研再确认。

代码：[01-basic-session.test.ts](../../apps/runtime/spikes/01-basic-session.test.ts)。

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

关联 P01-01/02/03、P08-02/14、Q01-13。2026-11-26，沿用 SP-01 的 Node.js 26.13.1、Pi SDK 1.6.1 和 Linux x64 环境，未调整依赖版本。代码：[02-execution-lifecycle.test.ts](../../apps/runtime/spikes/02-execution-lifecycle.test.ts)，与 SP-01 共享 [local-model.ts](../../apps/runtime/spikes/local-model.ts) 的本机模型服务与隔离会话创建；仅抽取实际重复的测试设施，不引入正式业务架构。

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

## 下一步 SP-03

验证原生会话持久化与重开恢复、多个独立会话的隔离、AgentSessionRuntime 替换会话与订阅重新绑定。区分产品界面切换与 SDK 会话替换；切换界面不得误停正在运行的任务。分叉、克隆与跨 cwd 迁移语义留在 SP-04。
