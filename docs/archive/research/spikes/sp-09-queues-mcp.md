# SP-09 Steering、Follow-up 与 MCP 能力边界

2026-11-27，Pi 1.6.1 / Node.js 26.13.1 / Linux x64。关联 P01-04~06、P07-01/08、P05-05。此项仅为 v1.1 边界预研，不扩大 v1.0。

## 实测

- [09-queues.test.ts](../../../../apps/runtime/spikes/09-queues.test.ts)：第一轮 SSE 生成时普通 prompt 未提供 streamingBehavior 被拒绝；steer/followUp 均返回 queued，SDK 提供两类队列、pendingMessageCount 及 clearQueue（返回待发送文本）。清空后重新加入两个消息；第一轮调用真实 read 工具，第二个 HTTP 模型请求包含工具结果与 Steering、不含 Follow-up；第三个请求才包含 Follow-up。共 3 个请求、1 次最终 agent_settled；被取回的文本从未送入模型。
- [09-mcp.test.ts](../../../../apps/runtime/spikes/09-mcp.test.ts)：只通过 pi.registerMcpServer 注册本机 stdio 服务器、未显式装载 MCP 扩展时，没有相应工具。加入 createMcpExtension 并 bindExtensions 后，真实子进程完成 MCP initialize/list/call；direct 暴露 echo，hidden 未声明；返回真实 fixture 文本到下一轮模型请求，tool_call 扩展钩子收到 MCP 工具名，运行时释放通过。
- 两个新增场景，累计 26 个测试通过。共享 SSE 工具调用测试设施仅抽取已有重复逻辑；不增加正式队列/扩展架构。

```sh
cd apps/runtime
mise exec -- npm run spike:09
mise exec -- npm run test:spikes
```

## 产品影响与边界

SDK 原生负责队列与交付顺序，未来 UI 区分两种消息和已接受/待处理状态，取回文本不代表图片及全部输入元数据已经可恢复（本轮仅文本）；需要保留原发送/停止规则。MCP 必须显式装载，注册配置不等于已连接，工具暴露不等于权限。MCP 原生调用经过 tool_call，青鸾需验证最终参数、拒绝及停止。只测试本机真实 stdio 与 direct/hidden；HTTP/OAuth、工具动态发现/重连、Codemode/Tool Search 的实际装载、资源模板、多个服务器并发、MCP 管理 TUI 到 Flutter 的映射尚未实测。首版不新增队列或 MCP 管理界面，后续 v1.1 再按真实需求设计。

依据：[SDK](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sdk.md)、[Usage](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/usage.md)、[MCP](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/mcp.md)。
