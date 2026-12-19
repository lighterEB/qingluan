# SP-06 模型与认证

2026-11-27，Pi SDK 1.6.1 / Node.js 26.13.1 / Linux x64。关联 P04-01/02/04/05/06/09、Q01-08。代码：[06-models.test.ts](../../../../apps/runtime/spikes/06-models.test.ts)。仅使用临时目录、合成凭据与本机 SSE 端点，不访问真实模型服务商。

## 实测

| 检查 | 结果 |
| --- | --- |
| 模型目录 | getModels 同时返回内置及 models.json 自定义模型；getAvailable(provider) 返回有认证的本地模型 |
| 认证状态 | checkAuth 与 getProviderAuthStatus 识别 models_json_key；不产生本机模型请求 |
| 临时凭据 | setRuntimeApiKey 生效，source=runtime；移除后回到原配置来源 |
| 持久 API Key | login(api_key) 通过 secret prompt 获取合成密钥，写入临时 auth.json；重建 ModelRuntime 后仍可解析；listCredentials 只返回 providerId/type；logout 删除该条存储凭据，models.json 配置仍可用 |
| 兼容模型 | SDK 实际向本机 OpenAI Completions 端点发送请求；认证检查与推理分别进行 |
| 动态思考档位 | 无 reasoning 的模型只有 off；自定义映射返回 off/low/high/xhigh；请求 max 被夹到 xhigh，换非思考模型后恢复 off |
| 运行验证 | 新增 2 个测试，累计 19 个通过；格式、类型、编译通过 |

```sh
cd apps/runtime
mise exec -- npm ci
mise exec -- npm run spike:06
mise exec -- npm run test:spikes
```

## 产品影响与边界

优先复用 ModelRuntime 目录、认证来源与 SDK 动态思考档位。凭据只由 Runtime 接收和保存；列表、诊断及 Client 状态仅使用非秘密元数据。内置默认 auth.json 实际保存明文 API Key，不能宣传为 OS 钥匙串或加密存储；正式阶段仍需验证安全存储与文件权限，且自定义端点应保持真实连接验证。将已配置/认证检查和实际推理探测分开，不能把 checkAuth 成功当成供应商在线或密钥可用。切换模型后读取实际档位与生效值，不硬编码档位，不在运行中修改该轮模型。测试不代表真实服务商兼容、推理参数效果、价格、OAuth、系统凭据库或网络安全已验收；OAuth 仍在 v1.1。

依据：[SDK](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sdk.md)、[Providers](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/providers.md)、[Models Configuration](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/models-configuration.md)、[ModelRuntime](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/src/core/model-runtime.ts)。
