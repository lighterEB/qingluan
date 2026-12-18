# 开发进度

更新于 2026-12-18。当前目标是 **0.1 基础与可靠性**，开发版本 [`0.1.0-alpha.1`](../VERSION)，尚无公开安装包。代码已合并、自动化通过、实机验收和可发布是不同状态。

## 当前工作

- 桌面本地模式已有 Flutter 客户端和内置 Node.js / Pi SDK 1.10.0 Runtime。对话、工作区、模型、审批、助手协作、技能、提示词模板与 MCP 的实现范围见[能力矩阵](feature-matrix.md)。
- 审计整改进入文档核对和发布前验收，跟踪 [#52](https://github.com/lighterEB/qingluan/issues/52)。下方未验证项不因代码合入或 Issue 关闭而自动通过。
- [文档治理](README.md)：长期 0.x 规则和能力矩阵已随 [#72](https://github.com/lighterEB/qingluan/pull/72) 合入。早期研究、原型、令牌草案及开源切换清单转入[历史归档](archive/README.md)；现行设计与验收清单独立维护。审计台账保留至 #52 验收收口。
- 下一阶段仅评估 [0.2 场景化与精细化](roadmap.md)，尚未批准任务模板开发。移动端和远程访问仍不在当前范围。

## 审计与验证依据

以 `0eca036` 为审计起点，至 `fb27ab1`，原始 CR-001～064 和追加的 CR-065 共 65 项。62 项代码、测试及文案整改已合入；CR-009～011 的协议、架构边界与验收分层由 [#71](https://github.com/lighterEB/qingluan/pull/71) 同步。逐项结论、提交及原始发现见[问题台账索引](code-review-issues.md#索引)，分阶段范围见[整改计划](remediation-plan.md)。

| 范围 | 已有证据 | 不能据此推断 |
| --- | --- | --- |
| 审计基线与代码整改 | [审计记录](code-audit.md)及 #71 汇总：#37、#54～70 已合入，记录了 CI 范围检查、Runtime 与 Client、Windows、macOS 和 macOS Intel 五项检查 | 历史 CI 不等于当前提交已完成全部验收 |
| 运行与交互 | 已有本地回环、临时数据、Widget 和截图验证，具体条件见[历次验收记录](https://github.com/lighterEB/qingluan/blob/fb27ab1a9a0ff273ae84a7ad784dce3c066c993c/docs/progress.md) | 模拟服务和截图不能代替真实网关或物理桌面 |
| 更新与分发 | 已实现 GitHub Releases 检查、按平台下载及 SHA-256 校验；候选流水线覆盖四种目标架构 | 不自动替换程序或重启；Actions 归档不是公开发布或应用内更新源 |

## 发布前仍需验证

1. **真实服务**：第三方模型目录、短文本验证、端到端推理、网络代理生效与失败恢复。凭据仍保存在本地 `agent/auth.json`，未接入操作系统凭据库。
2. **桌面交互**：Windows x64、macOS Apple Silicon / Intel 和 Linux x64 实窗；核对窄窗、缩放、主题、输入法、拖放、右键、滚轮与触控板、无障碍、关窗和进程退出。Intel 构建关闭 Impeller 的检查不能代替旧硬件启动验证。
3. **安装和数据**：干净系统安装、覆盖升级、卸载保留数据与退出清理；复验 Windows 双安装范围和旧开发安装的版本回退风险。详见[升级兼容要求](release-management.md#更新与兼容性)。
4. **分发条件**：核实 macOS 签名与公证、Windows 代码签名及 SmartScreen、第三方依赖和素材的许可与分发权。按当前依赖清单重新核对 Runtime、Flutter SDK、品牌和字体的许可文件及版权声明，不沿用开源切换时的扫描结论。未完成验收或未获授权不得发布。

阶段结束时替换过期状态，补充可复核的证据与剩余风险。完整过程留在 Git、PR 和专项台账，不再逐次追加开发流水。
