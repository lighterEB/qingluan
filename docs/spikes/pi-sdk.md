# Pi SDK 核心技术预研

功能范围与语义依据 [功能映射与设计基线](../feature-matrix.md)。所有预研代码独立于正式业务工程，不以模拟模型测试代替真实服务商验收。

## 任务索引

| 编号 | 验证范围 | 状态 |
| --- | --- | --- |
| SP-01 | 最小 SDK、会话创建、流式事件与空闲释放 | 已通过（本机模拟模型） |
| SP-02 | 执行生命周期、停止、取消、异常与重试 | 下一项 |
| SP-03 | 持久化、恢复、多会话隔离与运行时切换 | 待验证 |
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

## 下一步 SP-02

复用本机可控服务端，覆盖正在生成时 abort、停止后空闲、模型错误与自动重试，记录 prompt 返回、agent_end、agent_settled、消息结束原因与请求取消的实际行为。不要将 SDK dispose 当作产品停止操作，也不提前制定 HTTP/WS 事件字段。