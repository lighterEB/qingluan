# SP-07 上下文、用量与压缩

2026-11-27，Pi 1.6.1 / Node.js 26.13.1 / Linux x64。关联 P03-01~06/09。代码：[07-context.test.ts](../../../../apps/runtime/spikes/07-context.test.ts)。真实 SDK 使用本机 SSE 及合成 usage 数值；不代表实际模型用量或摘要质量。

## 实测结果

| 项目 | 结果 |
| --- | --- |
| 用量 | fixture 提供 input=23/output=4，getSessionStats 聚合为 total=27、cost=0；getContextUsage 返回 tokens=27、contextWindow=8192 |
| 手动压缩 | session.compact(customInstructions) 发起真实摘要请求并追加 compaction entry，保留所有原有 entry；返回 summary、firstKeptEntryId、tokensBefore、usage |
| 压缩后上下文 | 立即 getContextUsage 返回 tokens=null、percent=null；后续真实请求携带摘要及近期消息，不携带已压缩早期原文；下一条模型响应后恢复已知用量 |
| 自动压缩 | fixture 报告 8004 tokens、contextWindow 8192；reserveTokens=512、keepRecentTokens=32，真实触发 threshold 压缩、摘要请求和成功 compaction_end；仅为实验阈值 |
| 摘要失败 | 401 导致手动 compact 拒绝并发出 errorMessage；没有新增假成功 checkpoint，原历史保留、会话空闲可继续 |
| 回归 | 新增 3 个测试，累计 22 个通过；格式、类型及编译通过 |

```sh
cd apps/runtime
mise exec -- npm run spike:07
mise exec -- npm run test:spikes
```

## 产品影响

使用 SDK 的会话统计和上下文估算；两者不是同一指标：会话累计用量包含历史及摘要请求，上下文占用是当前模型可见路径估计。压缩后未知时显示未知，不虚构下降百分比；保留原历史，展示真实 compaction_start/end、失败和结果。首版沿用 SDK 自动压缩默认策略及手动压缩，测试参数不写入产品默认。不自行实现摘要算法或覆盖原 JSONL。实际供应商 usage、缓存/费用映射、模型超限自动恢复、取消/分支摘要与真实摘要质量待验收；费用估算不等于实收账单。

依据：[Compaction](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/compaction.md)、[SDK](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sdk.md)、[Settings](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/settings.md)。
