# Client 与 Host 通信约束

当前仅确定协议设计原则；尚未开发业务 API，不提前固定所有路由、事件名称和字段。具体契约随真实功能实现及验证后补充到本文。

## 通信模型

- 本地和远程模式共享 HTTP + WebSocket 协议，不维护两套 API。
- HTTP 用于请求响应式查询和操作；WebSocket 用于流式 Agent 事件、状态更新和实时交互。
- Host 为 Pi 执行状态与会话索引的事实来源，Client 不根据网络断开推断 Agent 已停止。
- 请求校验、身份认证与业务授权在 Host 外部入口完成；内部可信类型不重复校验。
- 事件模型仅包含当前客户端实际需要的字段；合理区分消息增量、完整状态与工具执行结果。不得提前设计分布式事件总线、消息队列或通用事件溯源系统。
- 重连后以 Host 当前状态和可恢复历史为准，避免重复启动任务或虚假完成；按已实现功能补充最小必要的标识及重连契约。
- 停止任务、连接关闭和任务完成具有不同语义，必须明确真实执行结果。
- 不直接透传不需要的内部对象、凭据及敏感数据。错误应能识别具体操作和失败原因；不吞掉未知异常。

## 安全边界

本地 Host 默认仅监听 loopback，使用连接凭据。远程访问必须显式启用，使用 HTTPS / WSS、身份验证及资源授权；WebSocket 握手和需要权限的消息同样校验。对浏览器等存在跨站风险的接入校验适用的 Origin。外部路径访问与授权工作区、工具审批及敏感操作必须落实必要限制；路径校验不等于操作系统沙箱，Shell 仍可能拥有 Host 进程权限，不得作出虚假隔离承诺。

凭据由 Host 持有，日志和错误响应不泄露密钥。默认不给远程网络匿名暴露执行接口。协议的扩展依据真实需求，不为了理论边缘场景增加额外握手、版本协商或恢复机制。

## 参考资料

- [Fastify Validation and Serialization](https://fastify.dev/docs/latest/Reference/Validation-and-Serialization/)
- [OWASP WebSocket Security Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/WebSocket_Security_Cheat_Sheet.html)
