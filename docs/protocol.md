# Client 与 Runtime 通信约束

当前仅确定协议设计原则；尚未开发业务 API，不提前固定所有路由、事件名称和字段。具体契约随真实功能实现及验证后补充到本文。

## 进程连接与运行模式

- 桌面 Client 与 Runtime 为同一青鸾应用内的独立进程。Client 自动启动内置 Node.js Runtime；Pi SDK 直接集成在 Runtime 进程内部，不连接外部 Pi 服务或调用独立 Pi CLI。
- 默认本地连接使用 loopback HTTP / WebSocket。监听地址、端口和本地连接凭据由应用内部确定并交接，用户不需要手动配置。连接前确认 Runtime 实际就绪；启动失败、意外退出或连接中断应反映真实状态。
- 首版仅提供桌面本地模式，不实现远程监听、设备配对或移动端连接。Runtime 仅监听 loopback。
- 后续如实现远程访问，须显式启用及授权，通过 HTTPS / WSS 复用同一套 HTTP + WebSocket 业务协议，不维护两套业务 API 或另建 IPC 框架；首版不提前实现相关协议。

## 通信模型

- HTTP 用于请求响应式查询和操作；WebSocket 用于流式 Agent 事件、状态更新和实时交互。
- Runtime 为 Pi 执行状态与会话索引的事实来源，Client 不根据网络断开推断 Agent 已停止。
- 请求校验、身份认证与业务授权在 Runtime 外部入口完成；内部可信类型不重复校验。
- 事件模型仅包含当前客户端实际需要的字段；合理区分消息增量、完整状态与工具执行结果。不得提前设计分布式事件总线、消息队列或通用事件溯源系统。
- 重连后以 Runtime 当前状态和可恢复历史为准，避免重复启动任务或虚假完成；按已实现功能补充最小必要的标识及重连契约。
- 停止任务、连接关闭、Runtime 进程退出和任务完成具有不同语义，必须明确真实执行结果。不把关闭窗口等同于停止任务。
- 不直接透传不需要的内部对象、凭据及敏感数据。错误应能识别具体操作和失败原因；不吞掉未知异常。

## 安全边界

首版 Runtime 仅监听 loopback，使用连接凭据。进程属于同一应用并不意味着本地 API 可以取消认证；其他本地进程仍可能访问监听端口。WebSocket 握手和需要权限的消息同样校验。对浏览器等存在跨站风险的接入校验适用的 Origin。外部路径访问与授权工作区、工具审批及敏感操作必须落实必要限制；路径校验不等于操作系统沙箱，Shell 仍可能拥有 Runtime 进程权限，不得作出虚假隔离承诺。后续远程访问必须显式启用，使用 HTTPS / WSS、身份验证及资源授权。

凭据由 Runtime 持有，日志和错误响应不泄露密钥。默认不给远程网络匿名暴露执行接口。协议的扩展依据真实需求，不为了理论边缘场景增加额外握手、版本协商或恢复机制。

## 契约同步

API、请求与响应结构、事件字段、状态、错误、权限、取消和重连语义发生变化时，必须在同一开发任务中同步更新 Client 和 Runtime 对应实现、本文、必要测试及受影响的文案或示例。新增或调整实际契约时记录必要的字段、类型、行为和错误语义，不只修改一侧。桌面端 Client 与 Runtime 统一发布，远程多设备之间的兼容策略按实际需要确定；不提前设计复杂版本协商机制。未实现的契约明确为设计，不将文档视为已运行验证的证据。

## 参考资料

- [Fastify Validation and Serialization](https://fastify.dev/docs/latest/Reference/Validation-and-Serialization/)
- [OWASP WebSocket Security Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/WebSocket_Security_Cheat_Sheet.html)
