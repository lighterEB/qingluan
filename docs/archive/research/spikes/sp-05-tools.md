# SP-05 工具、审批与项目信任

2026-11-27。Pi 1.6.1 / Node.js 26.13.1 / Linux x64。关联 P05-01/03/04/05/07/10、Q01-10。仅使用临时目录、真实 SDK 与本机模拟模型，不执行外部任务。

## 验证与复现

- [05-tools.test.ts](../../../../apps/runtime/spikes/05-tools.test.ts)：模型 SSE 返回真实 tool_calls，SDK 执行实际 write/read/edit/bash；首个 write 在异步 tool_call 审批返回前不写入，批准后执行。拒绝另一 write 返回 block/reason，文件未创建，错误结果进入下一轮模型请求，Agent 继续完成。
- 审批中停止：扩展处理器监听 ctx.signal 的 abort 并结束等待；session.abort 与原 prompt 完成、settled.aborted=true、未产生文件或后续模型请求。不能让宿主审批 Promise 无期限等待。
- 实际 Shell 执行中停止：命令已写入 started.txt，abort 后未生成 finished.txt；已完成写入保持。不可承诺撤销外部副作用。
- [05-project-trust.test.ts](../../../../apps/runtime/spikes/05-project-trust.test.ts)：ProjectTrustStore 保存拒绝/信任、撤销；SettingsManager.setProjectTrusted 与资源 reload 实际控制项目技能和扩展发现。未信任时 AGENTS.md 仍被加载，信任不是沙箱或工具批准。
- 本轮 4 个测试，累计 17 个全通过；格式、严格源码类型及编译通过。

```sh
cd apps/runtime
mise exec -- npm ci
mise exec -- npm run spike:05
mise exec -- npm run test:spikes
```

## 设计约束

复用 SDK tool_call 扩展钩子，按实际调用 ID、工具名、参数呈现审批；批准后执行，拒绝由真实工具错误回流。钩子能修改 input 且 SDK 不在后续重新校验，须验证扩展顺序及最终执行参数，不能将 UI 文本当授权依据。停止必须让待审批处理器响应 AbortSignal，并等待真实 settle。使用 Pi 原生可信存储与资源加载规则；宿主决定何时询问、记录、撤销，拒绝不加载受保护项目资源；不要把信任等同于 OS 隔离。普通对话及项目工具集合仍由青鸾明确决定。未验证恶意扩展隔离、所有工具取消、并发文件写入、Windows Shell、项目可信交互完整策略、路径边界及真实 HTTP/WS 审批。

依据：[SDK](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sdk.md)、[Extensions](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/extensions.md)、[Security](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/security.md)。
