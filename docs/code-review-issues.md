# 代码审计问题台账

- 审计基线：`main` / `0eca036`（2026-12-17）→ 整改合入基线：`main` / `fb27ab1`（2026-12-18）
- 产品版本：`0.1.0-alpha.1`
- 审计范围：Client、Runtime、Pi SDK 集成、数据库与持久化、MCP/Codemode/Skills、模型服务商、桌面交互、构建与 CI/CD
- 记录原则：只记录已检查到的源码路径、SDK 行为、自动化测试和实际 CI 证据；实机/签名/第三方真实端点在取得实测证据前明确标记为未验收
- 状态分层（CR-011）：
  - `已合并·自动化验证`：已在 `main` 合入修复代码与回归测试，并通过 GitHub Actions 五项必需检查；
  - `文档已同步`：规范、协议、进度与台账已完成同步；
  - 任何条目均**不**因代码合并或自动化 CI 通过而宣称“实机已验收”或“已可正式发布”；下文保留阶段 0 原始静态审计正文作历史溯源，并在「索引」与文末「整改闭环汇总」记录实际合入 PR 与验收边界。
- 修复记录：阶段 1～8 全部 62 项代码/测试/文案条目（`CR-001`～`CR-008`、`CR-012`～`CR-064` 及追加条目 `CR-065`）已由 PR `#54`–`#70` 合入 `main`（`fb27ab1`）；`CR-009`～`CR-011` 由阶段 8 文档同步 PR 收口。

## 优先级统计

| 优先级 | 数量 | 说明 |
| --- | ---: | --- |
| P1 | 17 | 用户数据丢失/覆盖、权限与信任一致性、核心执行可靠性（17/17 已合并·自动化验证） |
| P2 | 42 | 配置/状态一致性、异常恢复、体验与工程质量风险（含追加条目 CR-065；40 项代码已合并·自动化验证，2 项文档已同步） |
| P3 | 6 | 维护性、文案、文档边界和依赖卫生（5 项代码已合并·自动化验证，1 项文档已同步） |
| 合计 | 65 | 原始 64 项 + 追加 CR-065；按根因合并为 18 个代码 PR + 阶段 8 文档 PR 闭环 |

## 索引

| 编号 | 优先级 | 模块 | 状态 | 合入 PR / 提交 | 问题 |
| --- | --- | --- | --- | --- | --- |
| CR-001 | P1 | Runtime / 多 Agent | 已合并·自动化验证 | PR `#59` (`27b7698`) | 嵌套调度可能死锁 |
| CR-002 | P1 | Runtime / 多 Agent | 已合并·自动化验证 | PR `#59` (`27b7698`) | 初始化期间可能丢失取消信号 |
| CR-003 | P2 | Runtime / 多 Agent | 已合并·自动化验证 | PR `#59` (`27b7698`) | 子代理用量与费用只上报最后一轮 |
| CR-004 | P2 | Runtime / 多 Agent | 已合并·自动化验证 | PR `#59` (`27b7698`) | 运行记录与调度状态缺少回收 |
| CR-005 | P2 | Runtime / 多 Agent | 已合并·自动化验证 | PR `#59` (`27b7698`) | 流水线模板可能二次替换 |
| CR-006 | P2 | Client / 更新 | 已合并·自动化验证 | PR `#60` (`5db9d87`) | 下载缺少流式大小上限检查 |
| CR-007 | P3 | Client / 更新 | 已合并·自动化验证 | PR `#60` (`5db9d87`) | 更新只查询前 30 条发布记录 |
| CR-008 | P3 | Runtime / 多 Agent | 已合并·自动化验证 | PR `#59` (`27b7698`) | 调度器职责集中、接近文件上限 |
| CR-009 | P2 | 文档 | 文档已同步 | 阶段 8 文档 PR | 进度/协议与最新基线不同步 |
| CR-010 | P3 | 文档 | 文档已同步 | 阶段 8 文档 PR | 多 Agent 架构边界描述待澄清 |
| CR-011 | P2 | 文档 | 文档已同步 | 阶段 8 文档 PR | 已实现、已合并与实机验收混写 |
| CR-012 | P2 | Client / 助手 | 已合并·自动化验证 | PR `#63` (`f3cabb8`) | 角色约束与完全访问呈现冲突 |
| CR-013 | P2 | Client / 助手 | 已合并·自动化验证 | PR `#63` (`f3cabb8`) | 可用工具列表未体现角色限制 |
| CR-014 | P2 | Client / 助手 | 已合并·自动化验证 | PR `#63` (`f3cabb8`) | 助手拒绝原因描述不准确 |
| CR-015 | P1 | Runtime / 助手 | 已合并·自动化验证 | PR `#63` (`f3cabb8`) | 主助手工具白名单未应用 |
| CR-016 | P1 | Runtime / 助手 | 已合并·自动化验证 | PR `#63` + `#54` (`ffa570f`) | 不可作为主助手的角色仍可选择 |
| CR-017 | P1 | Runtime / 模型 | 已合并·自动化验证 | PR `#59` (`27b7698`) | 子代理模型选择逻辑与主会话不一致 |
| CR-018 | P1 | Runtime / 多 Agent | 已合并·自动化验证 | PR `#59` (`27b7698`) | 独立子代理未纳入会话忙碌管理 |
| CR-019 | P1 | Runtime / 多 Agent | 已合并·自动化验证 | PR `#59` (`27b7698`) | 子代理模型失败可能被标记为成功 |
| CR-020 | P1 | Runtime / 多 Agent | 已合并·自动化验证 | PR `#63` + `#59` (`27b7698`) | 归档会话仍可启动协作任务 |
| CR-021 | P2 | Client / Runtime | 已合并·自动化验证 | PR `#65` (`5e47bd1`) | 长任务超时时间不一致 |
| CR-022 | P2 | Client / 协作 | 已合并·自动化验证 | PR `#65` (`5e47bd1`) | 切换会话时子代理快照可能串线 |
| CR-023 | P2 | Runtime / 多 Agent | 已合并·自动化验证 | PR `#59` (`27b7698`) | 角色并发与费用限制未落实 |
| CR-024 | P2 | Runtime / Git | 已合并·自动化验证 | PR `#61` (`8ed3054`) | 工作区重复检查发生在 Git 操作之后 |
| CR-025 | P2 | Runtime / Git | 已合并·自动化验证 | PR `#61` (`8ed3054`) | 仓库地址可能持久化敏感凭据 |
| CR-026 | P2 | Client / 协作 | 已合并·自动化验证 | PR `#63` (`f3cabb8`) | 流水线结束后可能清空新输入 |
| CR-027 | P1 | Runtime / MCP | 已合并·自动化验证 | PR `#57` (`4abc9dc`) | 编辑或启停 MCP 可能丢失原配置 |
| CR-028 | P1 | Runtime / 信任 | 已合并·自动化验证 | PR `#59` (`27b7698`) | 子代理可能沿用旧的信任状态 |
| CR-029 | P1 | Runtime / 会话 | 已合并·自动化验证 | PR `#54` (`ffa570f`) | 提交失败的消息仍可能改变审批策略 |
| CR-030 | P1 | Runtime / 审批 | 已合并·自动化验证 | PR `#54` (`ffa570f`) | 重连后待审批请求可能不可见 |
| CR-031 | P2 | Client / MCP | 已合并·自动化验证 | PR `#70` (`9292153`) | 工作区 MCP 管理入口未完整接入 |
| CR-032 | P2 | Runtime / MCP | 已合并·自动化验证 | PR `#70` (`9292153`) | MCP 文件更新缺少串行与原子写入 |
| CR-033 | P2 | Runtime / 资源 | 已合并·自动化验证 | PR `#59` (`27b7698`) | 运行中任务结束后可能沿用旧配置 |
| CR-034 | P2 | Runtime / 审批 | 已合并·自动化验证 | PR `#63` (`f3cabb8`) | 多审批请求时状态过早恢复运行中 |
| CR-035 | P2 | Runtime / 生命周期 | 已合并·自动化验证 | PR `#59` (`27b7698`) | 活跃任务统计不完整 |
| CR-036 | P2 | Runtime / 生命周期 | 已合并·自动化验证 | PR `#59` (`27b7698`) | 关闭时未等待独立子代理清理 |
| CR-037 | P2 | Client / MCP | 已合并·自动化验证 | PR `#70` (`9292153`) | MCP 参数按空格拆分破坏参数边界 |
| CR-038 | P3 | Client / MCP | 已合并·自动化验证 | PR `#70` + `#68` (`12b0652`) | 一次性探测被展示为持续连接状态 |
| CR-039 | P1 | Runtime / 技能 | 已合并·自动化验证 | PR `#55` (`eeb5d98`) | 新建同名技能覆盖已有文件 |
| CR-040 | P1 | Runtime / 技能 | 已合并·自动化验证 | PR `#55` (`eeb5d98`) | 删除技能递归删除整个目录 |
| CR-041 | P1 | Runtime / 会话 | 已合并·自动化验证 | PR `#54` (`ffa570f`) | 历史文件缺失时 SDK 生成新会话 ID |
| CR-042 | P2 | Runtime / 升级 | 已合并·自动化验证 | PR `#58` (`5a45395`) | 旧版同名助手导致内置角色初始化冲突 |
| CR-043 | P2 | Runtime / 角色 | 已合并·自动化验证 | PR `#59` (`27b7698`) | 删除助手后流水线角色引用未处理 |
| CR-044 | P2 | Runtime / 会话 | 已合并·自动化验证 | PR `#54` (`ffa570f`) | 分叉未严格限定已完成回复 |
| CR-045 | P2 | Runtime / 会话 | 已合并·自动化验证 | PR `#54` (`ffa570f`) | 跨工作区延续存在状态竞争 |
| CR-046 | P2 | Runtime / 存储 | 已合并·自动化验证 | PR `#54` (`ffa570f`) | 文件与 SQLite 变更缺少失败补偿 |
| CR-047 | P2 | Runtime / 会话 | 已合并·自动化验证 | PR `#54` (`ffa570f`) | 复合 PATCH 请求可能部分成功 |
| CR-048 | P2 | Runtime / 队列 | 已合并·自动化验证 | PR `#54` (`ffa570f`) | 队列请求的不支持字段被静默移除 |
| CR-049 | P2 | Client / 恢复 | 已合并·自动化验证 | PR `#65` (`5e47bd1`) | 历史上下文溢出错误反复触发提示 |
| CR-050 | P2 | Client / 技能 | 已合并·自动化验证 | PR `#67` (`d6f46ac`) | 工作区技能正文无法读取且失败被隐藏 |
| CR-051 | P2 | Runtime / 服务商 | 已合并·自动化验证 | PR `#58` (`5a45395`) | 服务商多存储写入可能部分成功 |
| CR-052 | P2 | Runtime / 服务商 | 已合并·自动化验证 | PR `#58` (`5a45395`) | 过期连接检查结果可能覆盖新配置 |
| CR-053 | P2 | Runtime / 模型 | 已合并·自动化验证 | PR `#58` (`5a45395`) | 重建同 ID 服务商/模型继承停用状态 |
| CR-054 | P2 | Runtime / 模型 | 已合并·自动化验证 | PR `#58` (`5a45395`) | 模型配置入口校验规则不一致 |
| CR-055 | P2 | Runtime / 网络 | 已合并·自动化验证 | PR `#66` (`fe62305`) | 代理配置缺少实际网络生效验证 |
| CR-056 | P2 | Client / 助手 | 已合并·自动化验证 | PR `#58` (`5a45395`) | 模型 ID 含 `::` 时可能被错误清除 |
| CR-057 | P1 | Client / 提示词 | 已合并·自动化验证 | PR `#56` (`defdd80`) | 未加载完成时保存可能删除提示词文件 |
| CR-058 | P1 | Runtime / 模板 | 已合并·自动化验证 | PR `#61` (`8ed3054`) | 新建同名提示词模板覆盖原文件 |
| CR-059 | P2 | Client / 提示词 | 已合并·自动化验证 | PR `#69` (`fb27ab1`) | 追加/替换模式与实际保存语义不一致 |
| CR-060 | P2 | Client / 设置 | 已合并·自动化验证 | PR `#65` + `#70` (`9292153`) | 异步刷新可能由旧结果覆盖新结果 |
| CR-061 | P2 | Client / 设置 | 已合并·自动化验证 | PR `#68` + `#69` (`fb27ab1`) | 缺少未保存保护与断线状态控制 |
| CR-062 | P3 | Client / 文案 | 已合并·自动化验证 | PR `#68` (`12b0652`) | 散落硬编码文案与术语不一致 |
| CR-063 | P2 | 工程规范 | 已合并·自动化验证 | PR `#64` (`3a560e1`) | 文件、类、build 方法超过硬性限制 |
| CR-064 | P3 | Runtime / 依赖 | 已合并·自动化验证 | PR `#64` (`3a560e1`) | 直接使用未声明的传递依赖 |
| CR-065 | P2 | Client / 对话 | 已合并·自动化验证 | PR `#62` (`ea148b1`) | 助手中间消息悬停错误显示复制引用操作（Issue `#53`） |

## P1 条目

### CR-001 多 Agent 嵌套调度可能死锁

- 优先级 / 类型：P1 / 并发调度
- 状态 / 证据：待复现；源码路径确认槽位由父会话统一计数，父子任务可能互相等待。
- 涉及文件：`apps/runtime/src/agent/subagent-orchestrator.ts:23-24,118-154,190-202,223-257,280-282`
- 问题：父任务占用 4 个并发槽位后，子任务继续复用同一会话槽位并排队等待。
- 影响：协作流水线可能长期卡住，需要用户手动中断。
- 根因：按会话计数并同时把嵌套任务计入同一队列，没有避免父子等待环。
- 修复方向：区分父子任务的槽位获取策略，或避免父任务占位等待子任务；保持总并发上限。
- 回归验收：4 个一级任务同时发起嵌套委派仍能在有限时间内完成；停止任务能释放全部等待者。
- 修复记录：未修复；待构造最小并发复现。

### CR-002 子代理初始化期间可能丢失取消信号

- 优先级 / 类型：P1 / 取消与生命周期
- 状态 / 证据：待复现；监听器在 `openChildSession` 之后才注册，初始化期间的取消事件可能已经触发。
- 涉及文件：`apps/runtime/src/agent/subagent-orchestrator.ts:215-227`、`apps/runtime/src/agent/subagent-runner.ts:194-230`
- 问题：`session.prompt` 之前的长异步初始化阶段可能错过取消。
- 影响：用户停止后子代理仍可能继续调用模型或执行工具。
- 根因：只依赖后续 `addEventListener`，没有在初始化前后检查取消状态。
- 修复方向：在槽位、会话初始化、prompt 前检查 `signal.aborted`；确保已创建 session 在取消路径 dispose。
- 回归验收：在初始化每个异步点触发取消，不产生后续模型/工具调用，资源释放。
- 修复记录：未修复；待注入延迟做最小复现。

### CR-015 主助手工具白名单未应用

- 优先级 / 类型：P1 / 权限边界
- 状态 / 证据：已确认；`AssistantDefaults` 未包含 `allowedTools`，主会话创建未传工具范围；子代理路径已传。
- 涉及文件：`apps/runtime/src/agent/assistant-config.ts:12-39`、`apps/runtime/src/agent/session-runtime-factory.ts:189-202`、`apps/runtime/src/agent/subagent-runner.ts:178-180`、`apps/runtime/src/database/builtin-roles.ts:13-37`
- 问题：代码评审、架构设计等角色的只读工具配置只靠系统提示词约束。
- 影响：主助手可能出现超越角色配置的工具调用；上下文面板显示“可用工具”与角色配置不一致。
- 根因：主会话的助手默认配置 DTO 丢失工具白名单字段。
- 修复方向：在 `AssistantDefaults` 保留角色工具范围并在主会话初始化应用；核对扩展工具和 `delegate` 的边界。
- 回归验收：真实主会话请求的 tools 列表与角色配置一致；角色变更后的空闲会话按新配置重建。
- 修复记录：未修复；与 CR-012～014 合并整改。

### CR-016 主助手资格限制未生效

- 优先级 / 类型：P1 / 权限与角色配置
- 状态 / 证据：已确认；客户端选择器和 Runtime 新建/切换路径未统一检查 `canBePrimary`。
- 涉及文件：`apps/client/lib/features/chat/launch_pad.dart:24-35`、`apps/client/lib/features/chat/launch_pad_assistants.dart:27-35`、`apps/runtime/src/agent/assistant-config.ts:21-39`、`apps/runtime/src/agent/session-dispatch.ts:143-154`、`apps/runtime/src/agent/session-administration.ts:98-115`
- 问题：角色可配置 `canBePrimary=false`，但仍能被选用为主助手。
- 影响：角色资格配置没有形成执行约束，用户对助手的可见范围产生误判。
- 根因：字段已持久化，但执行层和选择器未复用同一资格规则。
- 修复方向：选择器过滤、Runtime 新建/切换最终校验；明确已有会话绑定变更后的处理。
- 回归验收：不可作为主助手的角色不会出现在主助手选择器，直接 API 调用被拒绝或回退规则明确。
- 修复记录：未修复；与角色权限专项一起处理。

### CR-017 子代理模型选择逻辑与主会话不一致

- 优先级 / 类型：P1 / 模型可用性与配置
- 状态 / 证据：已确认；子代理直接取 `getAvailable()[0]`，主会话走 `resolveEffectiveModel` 与青鸾 `disabledModels`。
- 涉及文件：`apps/runtime/src/agent/subagent-runner.ts:160-174`、`apps/runtime/src/settings/provider-service.ts:265-283`、`apps/runtime/src/settings/provider-types.ts:269-275`
- 问题：子代理可能绕过全局默认模型、父会话模型或青鸾禁用模型规则。
- 影响：子代理实际模型/费用与用户选择不一致，潜在使用用户禁用的服务商。
- 根因：子代理没有复用 `ProviderService.resolveEffectiveModel` 的统一解析。
- 修复方向：定义并统一“角色显式模型 > 父会话模型 > 全局默认模型 > 可用模型”的规则；显式配置失效时返回明确错误，不静默切换服务商。
- 回归验收：多服务商、默认模型、禁用模型和父会话覆盖组合均按规则选择并上报实际模型。
- 修复记录：未修复；与 CR-023、模型服务商专项联动。

### CR-018 独立子代理未纳入会话忙碌状态管理

- 优先级 / 类型：P1 / 任务生命周期
- 状态 / 证据：已确认；`isManagedSessionBusy` 只看主会话 `managed` 状态与预约，不看 orchestrator 的运行中任务。
- 涉及文件：`apps/runtime/src/agent/session-execution.ts:48-109`、`apps/runtime/src/agent/session-manager.ts:200-216`、`apps/runtime/src/agent/multi-agent-routes.ts:134-188`、`apps/runtime/src/agent/session-administration.ts:126-146`
- 问题：主会话 idle 但独立子代理/流水线运行时，系统可能判定会话空闲。
- 影响：删除会话、改信任、换助手、改审批策略、卸载扩展、修改服务商等操作可能与运行中的任务冲突。
- 根因：独立协作任务与主会话生命周期没有统一的所有者和忙碌来源。
- 修复方向：将 orchestrator 的活跃任务纳入统一忙碌查询与资源协调，不新增调度框架。
- 回归验收：独立任务执行中所有受限操作返回正确冲突；任务结束后状态恢复。
- 修复记录：未修复；与 CR-035、CR-036 合并。

### CR-019 子代理模型失败可能被标记为成功

- 优先级 / 类型：P1 / 执行结果一致性
- 状态 / 证据：已确认（源码链路）；已核对 Pi SDK `pi-agent-core` 的 `handleRunFailure` 会生成 `stopReason: error` 的助手消息而非必然抛异常。集成复现待补。
- 涉及文件：`apps/runtime/src/agent/subagent-runner.ts:194-242`、`apps/runtime/src/agent/subagent-orchestrator.ts:258-269,324-329`、`apps/runtime/node_modules/@earendil-works/pi-agent-core/dist/agent.js:361-386`、`apps/runtime/src/agent/session-events.ts:188-201`
- 问题：子代理只以 Promise 是否抛错判断失败，未检查最终 `stopReason`/`errorMessage`。
- 影响：模型请求失败可能被记录为 completed，后续流水线继续使用空结果或部分文本。
- 根因：子代理没有复用主会话对 SDK 最终执行结果的归一化。
- 修复方向：检查最终有效助手消息的结束原因，区分 completed/failed/cancelled；失败阻止依赖步骤；避免把自动重试中间错误误判为最终失败。
- 回归验收：模拟模型返回 error、取消和正常结束，状态、事件和后续步骤均正确。
- 修复记录：未修复；待加入可控模型失败集成测试。

### CR-020 归档会话仍可启动协作任务

- 优先级 / 类型：P1 / 会话状态边界
- 状态 / 证据：已确认；普通消息明确拒绝 archived，但 multi-agent 路由 `resolveSession` 未检查归档和工作区可用性。
- 涉及文件：`apps/runtime/src/agent/multi-agent-routes.ts:105-127,170-188`、`apps/runtime/src/agent/session-dispatch.ts:247-252`、`apps/runtime/src/agent/session-runtime-registry.ts:97-111`、`apps/client/lib/features/inspector/subagents_tab.dart:42-63`
- 问题：协作面板或直接 API 可在归档会话启动新的子代理/流水线。
- 影响：归档只读语义被破坏，可能产生新历史或费用。
- 根因：只读检查分散在单条消息链路，协作入口没有复用统一前置条件。
- 修复方向：查询历史快照保持可用；启动新子代理/流水线统一检查未归档、工作区存在及可执行状态；客户端同步禁用入口。
- 回归验收：归档、工作区缺失、停止/失败状态下的协作启动均被正确拒绝。
- 修复记录：未修复；与 CR-029 一并处理会话执行前置条件。

### CR-027 编辑或启停 MCP 可能丢失原配置

- 优先级 / 类型：P1 / 用户配置数据
- 状态 / 证据：已确认；DTO 只返回环境变量/请求头键名，客户端 `toMutableConfig` 重新构造对象，Runtime `upsertServer` 整条替换。
- 涉及文件：`apps/client/lib/features/settings/mcp_provider.dart:6-80`、`apps/client/lib/features/settings/mcp_dialogs.dart:52-76`、`apps/client/lib/features/settings/mcp_pane.dart:54-70,155-162`、`apps/runtime/src/mcp/mcp-service.ts:94-114,190-207`
- 问题：只切换 enabled 或暴露策略时可能丢失 `env`、`headers`、`cwd`、`oauth`、`auth`、`timeout`、`toolExposure` 等未回传字段。
- 影响：正常设置操作可能使原有 MCP 服务无法连接。
- 根因：把敏感信息过滤后的只读 DTO 当成完整可写配置。
- 修复方向：已有服务采用字段级 PATCH 语义；保留未修改原始字段；不向客户端返回敏感值；明确清空与省略的区别。
- 回归验收：带 env/headers 的服务在启停、改暴露策略、改描述后原配置完整保留并可连接。
- 修复记录：未修复；阶段 1 优先处理。

### CR-028 子代理可能沿用旧的工作区信任状态

- 优先级 / 类型：P1 / 信任边界
- 状态 / 证据：待复现；委派扩展工厂在会话创建时捕获 `isProjectTrusted`，信任变更只刷新主会话设置，没有看到更新工厂捕获值。
- 涉及文件：`apps/runtime/src/agent/session-runtime-registry.ts:170-197`、`apps/runtime/src/agent/session-context.ts:301-344`、`apps/runtime/src/agent/subagent-orchestrator.ts:190-202,243-255`、`apps/runtime/src/agent/subagent-runner.ts:102-109`
- 问题：主会话与子代理可能对同一工作区使用不同可信状态。
- 影响：信任被撤销后新子代理可能仍加载项目资源，或信任后仍不加载。
- 根因：把可变信任状态快照固化在扩展工厂闭包中。
- 修复方向：子代理创建时读取当前有效信任状态；或信任变更后重建受影响空闲运行时；保持各层级判断一致。
- 回归验收：信任、始终拒绝、仅本次拒绝、重置后，主助手与嵌套子代理加载行为一致。
- 修复记录：未修复；待记录 Pi 资源加载日志复现。

### CR-029 提交失败的消息仍可能改变审批策略

- 优先级 / 类型：P1 / 配置一致性
- 状态 / 证据：已确认；`dispatchFollowUpMessage` 在校验附件、工作区和模型之前就执行 `applyApprovalPolicyOverride` 并写数据库。
- 涉及文件：`apps/runtime/src/agent/session-dispatch.ts:226-280`
- 问题：消息因附件、模型或工作区校验失败时，会话审批策略可能已经持久化变更。
- 影响：用户看到发送失败，但后续权限设置已经改变，和“接受消息时确定有效权限”的协议语义不一致。
- 根因：配置写入与消息接受缺少原子边界。
- 修复方向：先完成所有校验并准备本轮配置，确认接受后再持久化策略与模型选择。
- 回归验收：各类失败请求不改变会话审批策略；成功请求一次性生效。
- 修复记录：未修复；阶段 2 处理。

### CR-030 断线重连后待审批请求可能不可见

- 优先级 / 类型：P1 / 审批可恢复性
- 状态 / 证据：已确认；`querySessionDetail` 在 `managed` 不存在时返回空 `pendingApprovals`，但独立子代理可由审批队列持有请求。
- 涉及文件：`apps/runtime/src/agent/session-queries.ts:85-116`、`apps/runtime/src/agent/session-types.ts:150-158`、`apps/runtime/src/agent/subagent-runner.ts:110-136`、`apps/client/lib/features/chat/chat_detail_merge.dart:18-39`、`apps/client/lib/features/chat/chat_workspace_sync.dart:10-23`
- 问题：会话摘要显示存在审批，详情却无待审批；重连后客户端以详情快照合并可能丢失真实审批卡片。
- 影响：子代理停留在等待审批，用户无法操作。
- 根因：审批快照被错误地绑定到主会话是否加载。
- 修复方向：审批队列独立于 `managed` 查询；详情和摘要共用同一权威来源。
- 回归验收：独立流水线产生审批后，断线重连、切换会话、重开详情仍能看到并允许/拒绝。
- 修复记录：未修复；阶段 2 处理。

### CR-039 新建同名技能覆盖已有文件

- 优先级 / 类型：P1 / 用户数据保护
- 状态 / 证据：已确认；POST 新建与 PUT 更新共用 `writeUserSkillFile`，只执行 `mkdir(..., recursive:true)` 后 `writeFile`，没有存在性检查。
- 涉及文件：`apps/runtime/src/resources/skill-editor-routes.ts:50-74,111-143`、`apps/client/lib/features/settings/skill_editor_dialog.dart:43-69`
- 问题：再次创建同名技能会直接覆盖已有 `SKILL.md`。
- 影响：用户自行编写的技能指令和说明可能丢失。
- 根因：创建和更新共享覆盖写入语义。
- 修复方向：创建使用独占语义（如 `wx`/`O_EXCL` 或等价事务），已存在返回 `409 skill_exists`；更新要求目标存在；并发创建需保持冲突保护。
- 回归验收：重复创建返回错误且原文件逐字节不变；更新不存在技能不创建新文件；并发创建只有一个成功。
- 修复记录：未修复；阶段 1 优先处理。

### CR-040 删除技能递归删除整个目录

- 优先级 / 类型：P1 / 用户文件保护
- 状态 / 证据：已确认；DELETE 使用 `rm(join(userSkillsRoot(), name), { recursive: true, force: true })`；客户端仅按 `scope/origin` 决定展示删除，没有按本次删除范围二次确认。
- 涉及文件：`apps/runtime/src/resources/skill-editor-routes.ts:146-155`、`apps/client/lib/features/settings/skills_pane.dart:80-85,272,345-367`、`docs/design.md:78`
- 问题：删除技能会连同技能目录中的脚本、参考资料、资源一起删除；与设计规范中“移除手工导入/自动发现资源不删除源文件”的规则不一致。
- 影响：用户文件可能被误删，尤其是手动放入技能目录的辅助文件。
- 根因：把技能名称映射到整个目录递归删除，没有区分受管理文件与用户文件。
- 修复方向：明确技能来源和管理范围；只删除明确受管理的 `SKILL.md`，目录为空再清理；增加删除确认；不递归删除未知文件。
- 回归验收：目录内存在额外文件时删除技能保留额外文件；取消确认无变化；手工导入技能移除后源文件仍在。
- 修复记录：未修复；阶段 1 优先处理。

### CR-041 历史文件缺失时 SDK 生成新会话 ID

- 优先级 / 类型：P1 / 会话数据完整性
- 状态 / 证据：已确认（SDK 源码）；`SessionManager.open` 对不存在的文件执行 `newSession()`；Runtime 随后按 `managed.sessionId` 注册和查询。
- 涉及文件：`apps/runtime/src/agent/session-runtime-registry.ts:136-159,222-223`、`apps/runtime/src/agent/session-queries.ts:108-115`、`apps/runtime/src/agent/session-context.ts:159`、`apps/runtime/src/agent/session-execution.ts:142-144`、`apps/runtime/node_modules/@earendil-works/pi-coding-agent/dist/core/session-manager.js:687-725`
- 问题：SQLite 索引中的旧 ID 与 SDK 新建会话 ID 不一致，`managed.sessionId` 可能找不到数据库记录；缺失历史可能被误当成空会话。
- 影响：历史“消失”、续聊失败、索引与运行实例不一致，异常流程可能留下无效记录。
- 根因：恢复已有会话与新建会话共用无保护的 `SessionManager.open`，没有先验证文件、header 和 ID。
- 修复方向：恢复前检查文件存在性、内容有效性和 ID 一致性；缺失/损坏明确报错，不静默创建新会话；保留原索引等待恢复或用户处理。
- 回归验收：文件不存在、空文件、损坏文件、header ID 不一致均不会被当作正常空会话；正常文件恢复保持同一 ID。
- 修复记录：未修复；阶段 1 优先处理。

### CR-057 未加载完成时保存可能删除全局提示词文件

- 优先级 / 类型：P1 / 用户配置数据
- 状态 / 证据：已确认；页面初始控制器为空，保存按钮只检查 `_saving`；`saveGlobal` 提交三个字段，Runtime 对空字符串执行 `unlink`。
- 涉及文件：`apps/client/lib/features/settings/prompts_pane.dart:22-55,64-76,129`、`apps/client/lib/features/settings/prompts_provider.dart:118-180,194-206`、`apps/runtime/src/prompts/prompt-service.ts:68-84,148-164`
- 问题：提示词读取尚未完成、部分失败或 Runtime 断开时点击保存，空编辑框可能被当作“主动清空”，删除 `AGENT_DIR/AGENTS.md`、`SYSTEM.md`、`APPEND_SYSTEM.md` 中已有文件。
- 影响：用户全局规则和系统提示词覆盖可能丢失；页面空白不能区分未加载和确实为空。
- 根因：缺少加载状态/字段已加载跟踪，保存 payload 总是覆盖全部字段。
- 修复方向：引入加载中/已加载/失败状态，未成功加载前禁止保存；只提交用户明确修改的字段；区分主动清空与未初始化；失败保留可重试状态。
- 回归验收：首屏立即保存不删除文件；预览或全局请求失败可恢复且不写空；主动清空只移除对应文件；加载迟到结果不覆盖用户输入。
- 修复记录：未修复；阶段 1 最高优先。

### CR-058 新建同名提示词模板覆盖原文件

- 优先级 / 类型：P1 / 用户配置数据
- 状态 / 证据：已确认；POST 与 PUT 共用 `saveTemplate`，仅 PUT 传 `mustExist: true`；创建不检查目标存在，最终 `writeFile` 覆盖。
- 涉及文件：`apps/runtime/src/prompts/routes.ts:82-113`、`apps/runtime/src/prompts/prompt-service.ts:227-281`、`apps/client/lib/features/settings/prompt_template_dialog.dart:43-64`
- 问题：同名称新建模板会覆盖已有模板正文。
- 影响：用户提示词模板内容丢失。
- 根因：创建与更新没有区分存在性前置条件。
- 修复方向：创建独占写入，重复返回 `409 template_exists`；更新要求存在；校验模板名称与保留命令。
- 回归验收：重复创建返回错误且原文件不变；更新不存在模板不创建；并发创建只有一个成功。
- 修复记录：未修复；与 CR-039 使用一致创建语义但保持各自业务实现。

## 其余条目（P2 / P3）

### CR-003 子代理用量与费用只上报最后一轮

- 优先级 / 类型：P2 / 用量统计
- 状态 / 证据：已确认；`summarizeSessionUsage` 累加全部助手消息，但 `rawUsage` 只保留最后一条助手消息；`onUsage` 上报 `rawUsage`。
- 涉及文件：`apps/runtime/src/agent/subagent-runner.ts:64-96,231-240`
- 影响：多轮模型调用时父会话只收到最后一条用量，子代理检视与费用统计不准确。
- 根因：汇总值用于本地返回，上报接口使用最后一条原始用量。
- 修复方向：按实际调用逐次上报或上报完整累计用量；明确父会话统计口径；独立流水线路由也需传递 `onUsage`（当前未传路径并入此条）。
- 回归验收：三轮模型调用后父会话统计等于全部调用之和；缺少费用时不伪造为 0。
- 修复记录：未修复。

### CR-004 运行记录与调度状态缺少明确回收

- 优先级 / 类型：P2 / 内存与历史生命周期
- 状态 / 证据：已确认；`SubagentOrchestrator` 在运行结束后保留 `runsBySession` 记录及输出，未见会话销毁清理全部状态。
- 涉及文件：`apps/runtime/src/agent/subagent-orchestrator.ts:53-59,156-188,258-289`
- 影响：长期运行和大量子代理任务时内存持续增长；空计数/等待队列也可能残留。
- 根因：运行控制对象、历史展示和等待状态混在同一个 Map 中，无会话回收边界。
- 修复方向：会话销毁时清理控制对象、等待者和计数；明确历史数据保留范围，区分控制态与展示态。
- 回归验收：删除/关闭会话后调度器无对应残留；历史展示仍满足产品要求。
- 修复记录：未修复；与 CR-018、CR-035 联动。

### CR-005 流水线模板可能二次替换

- 优先级 / 类型：P2 / 输入完整性
- 状态 / 证据：已确认；两步 `replaceAll('{{input}}', options.input).replaceAll('{{previous}}', previousOutput)` 会再次解释第一步插入的用户内容。
- 涉及文件：`apps/runtime/src/agent/subagent-orchestrator.ts:312-315`
- 影响：用户输入或上一步输出中的模板字面量/替换符被意外改写，编程任务中的代码片段可能失真。
- 根因：顺序字符串替换没有一次匹配和回调替换。
- 修复方向：使用单次正则匹配回调按 token 替换，避免解释插入内容。
- 回归验收：用户输入包含 `{{previous}}`、`$&` 等文本时保持原样。
- 修复记录：未修复。

### CR-006 下载缺少流式大小上限检查

- 优先级 / 类型：P2 / 下载完整性
- 状态 / 证据：已确认；响应无 `Content-Length` 时持续写 `.part`，下载结束才检查 received 与声明大小。
- 涉及文件：`apps/client/lib/features/settings/update_service.dart:157-192`
- 影响：异常响应可能写入超预期数据，占用磁盘和下载资源。
- 根因：超限检查只在下载完成后执行。
- 修复方向：写入前检查 `received + chunk.length > release.package.size` 并立即中止清理；保留现有 SHA-256 交叉校验。
- 回归验收：无 Content-Length 且超大响应、截断响应、正常响应均按预期处理且不保留部分文件。
- 修复记录：未修复。

### CR-007 更新只查询前 30 条发布记录

- 优先级 / 类型：P3 / 版本选择
- 状态 / 证据：已确认；GitHub Releases 请求固定 `per_page=30`，只筛选当前页。
- 涉及文件：`apps/client/lib/features/settings/update_service.dart:42-45`
- 影响：未来预览版数量超过 30 时，稳定版客户端可能看不到符合条件的正式版。
- 根因：没有按渠道/候选缺失情况分页。
- 修复方向：按渠道分页或当前页无候选时继续读取，保持 SemVer 比较。
- 回归验收：跨页稳定版/预览版选择正确，不因排序或时间误判。
- 修复记录：未修复；当前尚无正式 Release，可排入阶段 8。

### CR-008 调度器职责集中、接近文件上限

- 优先级 / 类型：P3 / 可维护性
- 状态 / 证据：已确认；`subagent-orchestrator.ts` 410 行，包含角色解析、槽位、队列、生命周期、嵌套扩展、流水线、工具注册和广播。达到 300 行预警但未达到 500 行文件硬限制。
- 涉及文件：`apps/runtime/src/agent/subagent-orchestrator.ts`、`docs/development.md:13-34`
- 影响：并发修复容易牵动多个不相关职责，后续维护风险较高。
- 根因：多 Agent 功能持续向单文件堆叠。
- 修复方向：在修复 CR-001/004 时按职责提取槽位管理、流水线执行等逻辑；不机械拆分。
- 回归验收：拆分后原有单进程隔离、事件与审批语义不变，相关文件低于预警阈值。
- 修复记录：未修复；属于优化建议。

### CR-009 进度/协议与最新基线不同步

- 优先级 / 类型：P2 / 文档同步
- 状态 / 证据：已确认；本阶段开始时 `docs/progress.md` 顶部仍写当前专项 `feat/v4-ui-parity`，而 PR #36 已合入 `main`；`docs/protocol.md:3` 仍以“MCP 管理与提示词模板未实装”举例，但后文已有相关 API。
- 涉及文件：`docs/progress.md:3`、`docs/protocol.md:3,31,101`、`docs/architecture.md`
- 影响：读者误判当前阶段和已交付能力，影响后续开发和验收。
- 根因：阶段合并后只更新局部章节，顶部总览和旧说明未同步。
- 修复方向：阶段 0 同步 progress 顶部；后续逐个修订协议过期描述，保留“未实装能力”边界说明但不使用已交付能力作为反例。
- 回归验收：文档当前阶段、主分支提交、协议适用范围与实际代码一致。
- 修复记录：阶段 0 已更新 `docs/progress.md` 当前基线与阶段记录；`docs/protocol.md` 过期说明仍待后续整改。

### CR-010 多 Agent 架构边界描述待澄清

- 优先级 / 类型：P3 / 架构文档
- 状态 / 证据：待产品决策；架构/开发文档保留“不为假设中的多 Agent 提前设计/不引入多 Agent 适配框架”，当前代码已实现同进程原生多 Agent 协作。
- 涉及文件：`docs/architecture.md:77`、`docs/development.md:5`、`docs/progress.md:21-24`
- 影响：开发者可能误判多 Agent 是禁止能力，或把已实现协作误当未来扩展。
- 根因：原始 YAGNI 边界与新增已批准能力没有分层说明。
- 修复方向：保留禁止跨内核/多框架适配层的原则，补充已落地的 Pi 原生同进程协作现状与边界；不将已有实现误写成新需求。
- 回归验收：架构、开发、进度三份文档的边界表述一致。
- 修复记录：未修复；阶段 8 文档整改。

### CR-011 已实现、已合并与实机验收混写

- 优先级 / 类型：P2 / 验收状态
- 状态 / 证据：已确认；进度文档同时记录大量合并和测试通过，也在“对外分发门槛（未完成）”列出真实模型、签名、干净系统、无障碍等未验证项；读者容易将“代码已合并”理解成发布验收完成。
- 涉及文件：`docs/progress.md`、`docs/release-management.md`
- 影响：发布判断、缺陷优先级和用户预期失准。
- 根因：历史验收记录缺少统一状态分层。
- 修复方向：后续按“已实现/已合并/自动化验证/实机验收/可发布”分层记录；保留历史事实，不删除已有证据。
- 回归验收：进度、发布规范与 GitHub 实际状态一致；未验证项明确列出。
- 修复记录：阶段 0 报告明确基线；全量历史章节待后续整理。

### CR-012 角色约束与完全访问呈现冲突

- 优先级 / 类型：P2 / 交互与权限表达
- 状态 / 证据：已确认（交互观察）；已开启完全访问并显示完整工具集时，代码评审助手仍按角色提示词拒绝修改类操作；界面没有提前说明角色只读约束。
- 涉及文件：`apps/client/lib/features/chat/launch_pad_assistants.dart:206-207`、`apps/client/lib/features/settings/assistant_drawer.dart`、`apps/runtime/src/database/builtin-roles.ts:28-39`
- 影响：用户误以为权限不足或工具失效。
- 根因：工具审批权限、工具可用范围与角色行为约束三个层次在 UI 中未区分。
- 修复方向：明确区分工具权限、审批策略、角色行为范围；在助手选择和权限区域显示限制；与 CR-015 的执行层修复同步。
- 回归验收：开启完全访问但选择只读角色时，界面说明角色限制且不给出“所有工具可用”的误导。
- 修复记录：未修复；阶段 2 与 CR-013/014/015 合并。

### CR-013 可用工具列表未体现角色限制

- 优先级 / 类型：P2 / 上下文与权限展示
- 状态 / 证据：已确认；上下文面板展示实际可用工具集合，但没有同时展示角色白名单/只读约束；与 CR-015 的真实执行缺陷相互独立。
- 涉及文件：`apps/client/lib/features/inspector/context_tab.dart`、`apps/runtime/src/agent/session-context.ts:174-195`、`apps/runtime/src/agent/assistant-config.ts`
- 影响：用户无法从界面判断角色是否限制工具调用。
- 根因：上下文返回的是会话工具列表，没有角色范围/审批策略的结构化说明。
- 修复方向：在权限与上下文面板标明“工具权限”“角色范围”“审批策略”；必要时根据实际生效列表过滤展示。
- 回归验收：代码评审等角色与实际工具集合一致，展示说明与执行一致。
- 修复记录：未修复；阶段 2。

### CR-014 助手拒绝原因描述不准确

- 优先级 / 类型：P2 / 交互文案
- 状态 / 证据：已确认（交互观察）；助手将角色行为约束描述为“只读权限限制”，没有区分工具不可用、审批拒绝、角色约束、系统权限和命令失败。
- 涉及文件：`apps/runtime/src/database/builtin-roles.ts:28-39`、`apps/client/lib/features/chat/composer.dart`、`docs/copywriting.md`
- 影响：用户误判为系统/Git/文件权限问题，产生错误排查路径。
- 根因：单次模型回答缺少统一分层说明，且系统提示词/产品文案未要求准确区分原因。
- 修复方向：明确原因分类；将产品提示和助手约束表述统一；不把未执行操作描述为执行失败。该条是体验问题，不单独归因为程序错误。
- 回归验收：切换角色/审批/命令失败场景时用户能得到可区分的原因提示。
- 修复记录：未修复；阶段 2。

### CR-021 长任务超时时间不一致

- 优先级 / 类型：P2 / 异步超时
- 状态 / 证据：已确认；客户端通用 POST 默认 20 秒，Git 操作 Runtime 超时 120 秒，流水线等待整个执行完成。
- 涉及文件：`apps/client/lib/core/runtime/runtime_api_client.dart:29-40`、`apps/client/lib/features/workspace/workspace_provider.dart:48-88`、`apps/client/lib/features/inspector/subagents_provider.dart:240-257`、`apps/runtime/src/workspace/git-workspace-service.ts:9-20`、`apps/runtime/src/agent/multi-agent-routes.ts:170-188`
- 影响：客户端可能报超时，但 Runtime 仍继续工作并最终成功；用户重试可能重复克隆或重复运行流水线。
- 根因：复用统一请求客户端超时，没有按任务生命周期区分或后台状态核对。
- 修复方向：Git 操作使用匹配超时；流水线启动不依赖短 HTTP 请求承载全程；超时后查询实际状态而非直接判定失败。
- 回归验收：>20 秒仍正常执行的操作在客户端显示真实结果；超时后不重复提交。
- 修复记录：未修复；阶段 5。

### CR-022 切换会话时子代理快照可能串线

- 优先级 / 类型：P2 / 异步竞态
- 状态 / 证据：待复现；`SubagentsNotifier.refresh` 在 `Future.wait` 返回后只检查 `ref.mounted`，未再次核对所选会话和请求代次。
- 涉及文件：`apps/client/lib/features/inspector/subagents_provider.dart:168-230`
- 影响：快速切换会话时旧会话结果覆盖新会话界面；旧 HTTP 快照也可能回退更新的 WebSocket 状态。
- 根因：缺少结果归属校验和请求排序。
- 修复方向：写回前核对 sessionId、Runtime 实例和代次；避免旧快照覆盖新状态。
- 回归验收：并发延迟下切换 A/B 会话，最终界面只显示当前会话的协作数据。
- 修复记录：未修复；待设计可控延迟测试复现。

### CR-023 角色并发与费用限制未落实

- 优先级 / 类型：P2 / 调度约束
- 状态 / 证据：已确认；数据库/API 保存 `maxConcurrency`、`maxCostUsd`，客户端展示最大并发，但 orchestrator 只使用固定 `MAX_SUBAGENT_CONCURRENCY=4`。
- 涉及文件：`apps/runtime/src/database/assistant-store.ts:20-23`、`apps/runtime/src/agent/assistant-routes.ts:43-48`、`apps/runtime/src/agent/subagent-orchestrator.ts:23-24,118-154`、`apps/client/lib/features/settings/assistant_drawer.dart:159`、`docs/protocol.md:103-104`
- 影响：用户/调用方认为角色限制已生效，但实际并发和费用不受控。
- 根因：字段已持久化但执行层未接入。
- 修复方向：如属于当前承诺，接入调度和费用上限并做真实行为测试；如未支持，应停止展示或明确标注尚未生效并同步协议。
- 回归验收：角色并发上限、费用上限或未支持状态与实际 UI/协议一致。
- 修复记录：未修复；阶段 3。

### CR-024 工作区重复检查发生在 Git 操作之后

- 优先级 / 类型：P2 / Git 操作副作用
- 状态 / 证据：已确认；clone/worktree 路由先执行 Git 操作，再检查 `workspaceStore.getByPath`。
- 涉及文件：`apps/runtime/src/workspace/routes.ts:98-106,136-144`
- 影响：目录已作为本地工作区存在时，可能先成功克隆/派生再返回 409，用户看到失败但目录/分支已发生变化。
- 根因：前置校验顺序错误。
- 修复方向：规范化目标路径并先查数据库，再执行 Git 副作用；保留写入后并发唯一性检查。
- 回归验收：冲突请求返回 409 时目标目录/仓库无变化。
- 修复记录：未修复；阶段 1。

### CR-025 仓库地址可能持久化敏感凭据

- 优先级 / 类型：P2 / 凭据保护
- 状态 / 证据：已确认（源码路径）；`repoUrl` 原样进入 `git clone` 并写入 `gitUrl` 和响应；Git 错误文本直接返回。
- 涉及文件：`apps/runtime/src/workspace/git-workspace-service.ts:22-26,54-81`、`apps/runtime/src/workspace/routes.ts:108-118`、`apps/runtime/src/database/workspace-store.ts:40,95`、`apps/client/lib/features/workspace/workspace_models.dart:41`
- 影响：含认证信息的 HTTPS URL 可能进入 SQLite、界面和错误提示；需要特定输入才能触发。
- 根因：未拒绝内嵌凭据地址，错误回传未脱敏。
- 修复方向：拒绝 URL 中凭据或使用 Git 凭据管理；元数据与错误提示脱敏；增加数据库/响应不包含敏感串的测试。
- 回归验收：带 user:pass 的输入不会进入持久化/响应/日志；Git 错误不泄露 token。
- 修复记录：未修复；阶段 1。

### CR-026 流水线结束后可能清空新输入

- 优先级 / 类型：P2 / 草稿保护
- 状态 / 证据：待复现；`runPipeline` 等待 HTTP 完成后调用 `_input.clear()`，运行期间输入框未禁编辑且没有内容版本判断。
- 涉及文件：`apps/client/lib/features/inspector/subagents_tab.dart:30-37,144-161`
- 影响：用户预填下一条任务时，旧流水线结束会清掉新草稿；离开页面后还存在控制器访问风险。
- 根因：异步完成清理未绑定提交时的文本版本和挂载状态。
- 修复方向：确认接受后清理已提交内容；只在文本未变化且 mounted 时清理；失败保留原输入。
- 回归验收：提交 A 后输入 B，A 完成不清除 B；页面销毁后无异常。
- 修复记录：未修复；待可控延迟组件测试复现。

### CR-031 工作区 MCP 管理入口未完整接入

- 优先级 / 类型：P2 / 工作区作用域
- 状态 / 证据：已确认；页面有全部/用户/工作区筛选，但客户端 `McpNotifier` 的读取、保存、删除、探测、导入多数请求未传 `workspaceId`；Runtime API 已要求/支持工作区上下文。
- 涉及文件：`apps/client/lib/features/settings/mcp_pane.dart:30-37,99-118`、`apps/client/lib/features/settings/mcp_provider.dart:172-239`、`apps/runtime/src/mcp/mcp-service.ts:125-179,356-371`、`apps/runtime/src/mcp/routes.ts`
- 影响：工作区级服务无法完整管理或误按用户级操作。
- 根因：客户端未持有当前工作区上下文，UI 筛选先于 API 接入。
- 修复方向：统一传递并校验 workspaceId；不支持的入口不要展示为可用。
- 回归验收：工作区级 MCP 列表、新增、编辑、探测、删除均作用于正确工作区；未信任工作区被拒。
- 修复记录：未修复；阶段 4。

### CR-032 MCP 文件更新缺少串行与原子写入

- 优先级 / 类型：P2 / 配置完整性
- 状态 / 证据：已确认；多次 read/modify/write 独立执行，无统一串行锁或临时文件替换。
- 涉及文件：`apps/runtime/src/mcp/mcp-service.ts:66-89,204-206,220-230,243-257`
- 影响：并发更新可相互覆盖；写入中途退出可能留下半份 JSON。
- 根因：文件配置更新没有原子性和操作串行语义。
- 修复方向：复用现有资源配置协调机制串行化；写同目录临时文件后原子替换；失败保留旧文件。
- 回归验收：并发修改不同服务不丢失；模拟写入失败原文件仍可解析。
- 修复记录：未修复；阶段 1/MCP 专项。

### CR-033 运行中任务结束后可能沿用旧配置

- 优先级 / 类型：P2 / 资源配置生效
- 状态 / 证据：已确认；MCP/技能/提示词/高级设置变更调用 `notifyPromptsChanged`，仅销毁空闲会话并跳过忙碌会话，没有待重建标记。
- 涉及文件：`apps/runtime/src/server.ts:82,119,123,127`、`apps/runtime/src/agent/session-manager.ts:135-140,453-463`、`apps/runtime/src/agent/session-runtime-registry.ts:110-129`
- 影响：当前任务结束后下一轮仍可能使用旧配置，`resources.reloaded` 与真实加载状态不符。
- 根因：资源变更的延迟应用没有记录受影响会话。
- 修复方向：记录需要重建的会话；当前任务按旧配置完成，结算后或下一轮前重建；正确发布事件。
- 回归验收：任务运行中改配置，当前完成不受影响，下一轮使用新配置。
- 修复记录：未修复；阶段 4。

### CR-034 多审批请求时状态过早恢复运行中

- 优先级 / 类型：P2 / 审批状态
- 状态 / 证据：已确认；任一审批 resolved 时，只要 `ref.status == waiting_approval` 就改为 running，不检查该会话是否还有其他 pending 审批。
- 涉及文件：`apps/runtime/src/agent/session-runtime-factory.ts:325-353`、`apps/runtime/src/agent/approval-gate.ts:147-180,217-224`
- 影响：仍有审批等待时主会话显示运行中，状态与审批队列不一致。
- 根因：用单个审批事件推断整个会话运行状态。
- 修复方向：根据剩余审批数与真实运行状态汇总会话状态。
- 回归验收：两个并行审批，允许一个后仍有另一个时保持 waiting_approval。
- 修复记录：未修复；阶段 2。

### CR-035 活跃任务统计不完整

- 优先级 / 类型：P2 / 退出前任务识别
- 状态 / 证据：已确认；`getActiveTaskCount` 只统计 `managed` 中忙碌会话；协作独立任务、初始化中的任务等未完整计入；客户端退出前依赖该统计确认。
- 涉及文件：`apps/runtime/src/agent/session-manager.ts:200-210,224-234`、`apps/runtime/src/agent/session-execution.ts:48-70`、`apps/runtime/src/settings/routes.ts:345`、`apps/client/lib/core/runtime/runtime_providers.dart:152-203`
- 影响：仍有任务时可能显示 0，退出/重启确认被跳过；与 CR-018 共享生命周期根因。
- 根因：不同任务类型分散管理，诊断计数没有统一聚合。
- 修复方向：定义统一活跃任务口径，覆盖准备、运行、审批、停止、独立协作，避免重复计数。
- 回归验收：各类任务运行/排队/审批时统计非零；退出确认正确触发。
- 修复记录：未修复；阶段 4。

### CR-036 关闭时未等待独立子代理清理

- 优先级 / 类型：P2 / 进程生命周期
- 状态 / 证据：已确认；`disposeAll` 取消审批并释放主会话运行时，没有显式停止/等待 orchestrator 的独立任务；main 有 8 秒强制退出。
- 涉及文件：`apps/runtime/src/server.ts:228-236`、`apps/runtime/src/agent/session-manager.ts:470-480`、`apps/runtime/src/agent/subagent-orchestrator.ts:74-92`、`apps/runtime/src/main.ts:18-36`
- 影响：独立任务可能被强制中断，子会话/工具资源未有序释放；待实机确认残留工具进程。
- 根因：调度器未接入统一关闭顺序。
- 修复方向：关闭时拒绝新任务、取消排队/运行任务、有界等待清理，再关闭数据库；与 CR-018/035 统一。
- 回归验收：任务运行中退出仍按确认流程停止，日志显示子代理清理完成，无残留进程。
- 修复记录：未修复；阶段 4。

### CR-037 MCP 参数按空格拆分破坏参数边界

- 优先级 / 类型：P2 / 配置编辑
- 状态 / 证据：已确认；编辑表单将 `args` join 为空格，保存时按空白 split。
- 涉及文件：`apps/client/lib/features/settings/mcp_dialogs.dart:32-36,58-70`
- 影响：含空格路径、引号参数的 MCP 启动参数被改写，只改描述也会破坏服务。
- 根因：用可读文本格式往返表示参数数组。
- 修复方向：结构化逐项编辑参数；保持原始数组边界。
- 回归验收：带空格/引号参数保存后与原始数组一致且服务能启动。
- 修复记录：未修复；阶段 1/MCP 专项。

### CR-038 一次性探测被展示为持续连接状态

- 优先级 / 类型：P3 / 状态文案
- 状态 / 证据：已确认；客户端探测成功显示“已连接”，Runtime 探测在 finally 关闭客户端；结果按服务名缓存，编辑/重建同名服务未统一失效。
- 涉及文件：`apps/client/lib/features/settings/mcp_drawer.dart:47-71`、`apps/client/lib/features/settings/mcp_provider.dart:221-240`、`apps/runtime/src/mcp/mcp-service.ts:277-333`
- 影响：用户将一次性测试成功误认为当前持续连接。
- 根因：探测结果和连接状态共用文案与缓存键。
- 修复方向：改为“连接测试成功/上次测试成功”；配置变更清理旧结果。
- 回归验收：配置修改后不显示旧测试成功；未探测时不显示已连接。
- 修复记录：未修复；阶段 4。

### CR-042 旧版同名助手导致内置角色初始化冲突

- 优先级 / 类型：P2 / 升级兼容
- 状态 / 证据：待复现；旧库存在同名自定义助手时，新增内置角色用 `INSERT OR IGNORE`，但有 `idx_assistants_name` 唯一索引；结果取决于旧数据库实际名称。
- 涉及文件：`apps/runtime/src/database/migrations.ts:69,112-140`、`apps/runtime/src/database/assistant-store.ts:368-392`、`apps/runtime/src/database/builtin-roles.ts`、`apps/runtime/src/database/pipeline-store.ts:39-86`
- 影响：内置角色可能未创建，内置流水线引用 `builtin-reviewer` 等时失败。
- 根因：内置角色按 name 唯一命名初始化，与用户既有名称冲突时静默忽略。
- 修复方向：按稳定 ID 初始化；名称冲突时保留用户数据并明确迁移策略；初始化后校验关键内置角色。
- 回归验收：用旧版本真实数据库（含同名自定义助手）升级后，内置角色和流水线可用且用户助手保留。
- 修复记录：未修复；待构造旧数据库迁移夹具。

### CR-043 删除助手后流水线角色引用未处理

- 优先级 / 类型：P2 / 引用完整性
- 状态 / 证据：已确认；删除助手只回落 sessions 绑定，流水线 steps_json 引用未清理/校验；流水线保存只校验字段非空。
- 涉及文件：`apps/runtime/src/database/assistant-store.ts:334-354`、`apps/runtime/src/database/pipeline-store.ts:114-151`、`apps/runtime/src/agent/session-manager.ts:347-359`、`apps/runtime/src/agent/subagent-orchestrator.ts:292-330`
- 影响：流水线到执行时才失败，可能先运行前面步骤并产生费用。
- 根因：角色引用校验没有覆盖流水线和删除路径。
- 修复方向：创建/修改流水线时验证角色存在与可委派；删除前提示受影响流水线；启动前预检全部步骤；不静默替换角色。
- 回归验收：引用无效角色的流水线不能保存；删除被引用角色有明确处理且不中断已完成步骤之外的数据。
- 修复记录：未修复；阶段 3。

### CR-044 分叉未严格限定已完成回复

- 优先级 / 类型：P2 / 分叉语义
- 状态 / 证据：已确认；默认只过滤 `stopReason !== 'aborted'`，可能选择 error 或 toolUse 中间消息；显式 entryId 只检查存在；与设计规范“已完成的回复”不完全一致。
- 涉及文件：`apps/runtime/src/agent/session-branching.ts:21-28,43-55`、`apps/runtime/src/agent/history-mapper.ts:133-149`、`apps/runtime/src/agent/session-runtime-factory.ts:275-287`、`docs/design.md:42`
- 影响：从失败/中间状态分叉出缺少完整上下文的新会话。
- 根因：分叉节点判断仅为字符串过滤，没有统一业务函数。
- 修复方向：定义可验证的已完成助手回复规则，默认和显式节点共用；考虑持久化停止元数据；无有效节点返回明确错误。
- 回归验收：失败、主动停止、toolUse 中间消息不会被当作默认完成节点。
- 修复记录：未修复；阶段 5。

### CR-045 跨工作区延续存在状态竞争

- 优先级 / 类型：P2 / 异步竞态
- 状态 / 证据：待复现；`continueManagedInWorkspace` 在 `await resolveWorkspaceCwd` 前做 `assertNotBusy`，未持有会话保留。
- 涉及文件：`apps/runtime/src/agent/session-branching.ts:105-132`
- 影响：检查空闲后、创建延续前可能开始新消息；原会话归档/新会话创建与运行状态竞争。
- 根因：异步操作缺少会话级操作保留。
- 修复方向：复用会话操作预约覆盖目录检查、复制和索引写入；结束后重新核对状态并释放。
- 回归验收：延续过程中并发发送消息得到明确冲突或顺序结果，不产生双重绑定。
- 修复记录：未修复；待注入延迟复现。

### CR-046 文件与 SQLite 变更缺少失败补偿

- 优先级 / 类型：P2 / 持久化一致性
- 状态 / 证据：已确认；删除先 `rm(sessionFile)` 再 `sessionStore.delete`；分叉/延续先写 JSONL 再插索引；部分数据库步骤未组成事务。
- 涉及文件：`apps/runtime/src/agent/session-administration.ts:126-145`、`apps/runtime/src/agent/session-branching.ts:55-84,144-184`、`apps/runtime/src/database/session-store.ts`
- 影响：部分失败留下孤立 JSONL 或失去文件的索引；与 CR-041 组合会放大数据问题。
- 根因：文件系统与 SQLite 没有统一提交/补偿边界。
- 修复方向：数据库多写事务化；新建文件失败时只清理本次创建物；删除使用可恢复的临时移位并失败恢复；启动/操作时提供不一致状态诊断，不静默清理未知文件。
- 回归验收：模拟文件删除/写入失败和 SQLite 失败，恢复后无部分成功残留。
- 修复记录：未修复；阶段 1。

### CR-047 复合 PATCH 请求可能部分成功

- 优先级 / 类型：P2 / API 原子性
- 状态 / 证据：已确认；会话 PATCH 逐字段执行 title/archived/approvalPolicy/assistantId；后一个字段校验失败时前面已提交并广播。
- 涉及文件：`apps/runtime/src/agent/routes.ts:67-110`
- 影响：客户端收到失败，但部分状态已变化，界面与用户预期不一致。
- 根因：请求级校验与数据库提交没有统一边界。
- 修复方向：先验证目标字段和会话状态，再统一提交；避免部分成功后的多个中间广播。
- 回归验收：复合 PATCH 任一字段无效时数据库和事件不变；全部有效时一次生效。
- 修复记录：未修复；阶段 2。

### CR-048 队列请求的不支持字段被静默移除

- 优先级 / 类型：P2 / 请求校验
- 状态 / 证据：已确认；`queueMessageBodySchema` 设 `additionalProperties: false`，但 Fastify/AJV 默认 `removeAdditional: true`，仅覆盖 `coerceTypes: false` 的配置。
- 涉及文件：`apps/runtime/src/agent/request-schemas.ts:50-60`、`apps/runtime/src/server.ts:193-196`、`apps/runtime/src/agent/routes.ts:266-289`、`docs/protocol.md:70`、`apps/runtime/node_modules/@fastify/ajv-compiler/lib/default-ajv-options.js`
- 影响：误带附件、模型/权限字段的队列请求可能被裁剪后按纯文本接受，用户误以为完整提交。
- 根因：严格拒绝额外字段的协议意图未在运行时生效。
- 修复方向：在需要的路由明确拒绝额外属性，不盲目改变所有路由；对照协议补充验证测试。
- 回归验收：队列携带附件/权限/模型字段返回 400，不执行或静默成功。
- 修复记录：未修复；阶段 5。

### CR-049 历史上下文溢出错误反复触发提示

- 优先级 / 类型：P2 / 历史状态恢复
- 状态 / 证据：待复现；`mergeSessionDetailState` 用 `syncedMessages.any(...)` 检查全部历史错误，旧的溢出错误在压缩成功后重新加载时仍可能触发 `contextOverflow`。
- 涉及文件：`apps/client/lib/features/chat/chat_detail_merge.dart:72-78`、`apps/client/lib/features/chat/chat_provider.dart:350-390`、`apps/client/lib/features/chat/timeline_notices.dart:171-233`
- 影响：已恢复会话再次出现恢复卡片，用户重复压缩/重试。
- 根因：当前状态从全量历史任一错误推断，而不是最近有效执行/恢复节点。
- 修复方向：按最近执行和成功压缩/恢复判断当前状态，保留历史错误展示但不污染当前状态。
- 回归验收：溢出→压缩→正常多轮并重载后不再显示当前恢复提示。
- 修复记录：未修复；待构造历史夹具复现。

### CR-050 工作区技能正文无法读取且失败被隐藏

- 优先级 / 类型：P2 / 技能查看与反馈
- 状态 / 证据：已确认；列表带 workspaceId，正文请求不带；Runtime 未传时用 freeChatDir/untrusted 目录；客户端 catch 忽略并保留空正文。
- 涉及文件：`apps/client/lib/features/settings/skills_pane.dart:27-78`、`apps/client/lib/features/settings/resources_provider.dart:53-76`、`apps/runtime/src/resources/skill-editor-routes.ts:81-109`、`apps/runtime/src/resources/resource-catalog.ts:343-359`
- 影响：工作区技能列表能看到但详情失败；界面可能显示描述代替正文，编辑空白内容有覆盖风险。
- 根因：列表/详情上下文不一致，错误状态被空字符串吞掉。
- 修复方向：全部请求传一致 workspaceId；以 Runtime `editable` 为准；区分加载中/空/失败；加载失败禁止覆盖保存。
- 回归验收：已信任工作区技能显示真实正文；失败有明确提示；不因空正文覆盖源文件。
- 修复记录：未修复；阶段 4/7。

### CR-051 服务商多存储写入可能部分成功

- 优先级 / 类型：P2 / 配置一致性
- 状态 / 证据：已确认；新增/更新涉及 SQLite、`models.json`、ModelRuntime 刷新和 `auth.json`，分步执行，无失败恢复。
- 涉及文件：`apps/runtime/src/settings/custom-providers.ts:67-102,141-170`、`apps/runtime/src/settings/provider-types.ts:294-327`、`apps/runtime/src/settings/provider-service.ts:152-182`
- 影响：中途失败留下部分配置；客户端收到失败但本地已存在服务商/模型或凭据。
- 根因：多个存储位置之间没有明确提交边界与补偿。
- 修复方向：完整校验后写入；`models.json` 原子替换；启动/保存时校验 SQLite 与派生配置一致；失败按已执行步骤恢复。
- 回归验收：模拟 `models.json`/刷新/凭据失败后状态可恢复且用户得到明确错误。
- 修复记录：未修复；阶段 1/6。

### CR-052 过期连接检查结果可能覆盖新配置

- 优先级 / 类型：P2 / 异步竞态
- 状态 / 证据：待复现；`checkConnection` 等待探针后直接 `checkResults.set`；修改地址/凭据会清结果，但没有请求版本校验。
- 涉及文件：`apps/runtime/src/settings/provider-service.ts:176-182,202-207`、`apps/runtime/src/settings/custom-providers.ts:141-143`
- 影响：新配置显示旧地址/旧凭据的检查结果。
- 根因：异步结果缺少配置版本/凭据状态校验。
- 修复方向：写回结果前核对服务商配置版本和认证状态；复用目录刷新的失效思路。
- 回归验收：慢速旧探针返回不覆盖新配置结果。
- 修复记录：未修复；待延迟探针复现。

### CR-053 重建同 ID 服务商/模型继承停用状态

- 优先级 / 类型：P2 / 启停状态
- 状态 / 证据：已确认；删除服务商/模型清理配置和认证时未同步移除 `disabledProviders`/`disabledModels` 标记。
- 涉及文件：`apps/runtime/src/settings/custom-providers.ts:146-172,245-264`、`apps/runtime/src/settings/provider-service.ts:122-140,243-264`、`apps/runtime/src/database/settings-store.ts:81-87`
- 影响：用户删除后重新添加相同 ID，新配置仍被停用，表现为“保存了但不可用”。
- 根因：停用状态生命周期与服务商/模型生命周期不一致。
- 修复方向：删除时同步清理对应停用标记；保留历史会话/助手的显式选择，不静默改写。
- 回归验收：删除并重新创建同 ID 后默认为启用；历史绑定仍显示原配置不可用/可恢复。
- 修复记录：未修复；阶段 6。

### CR-054 模型配置入口校验规则不一致

- 优先级 / 类型：P2 / 输入校验
- 状态 / 证据：已确认；新增服务商批量 models 未复用单模型和目录导入对 limits/思考档位的统一业务校验；全局 `defaultThinkingLevel` 仅字符串 schema。
- 涉及文件：`apps/runtime/src/settings/custom-providers.ts:67-96,174-216`、`apps/runtime/src/settings/provider-directory.ts:106-146`、`apps/runtime/src/settings/request-schemas.ts:26-67,133`
- 影响：不同入口产生不一致模型配置；非法档位/参数可能进入目录。
- 根因：各入口分别校验，缺少复用的领域校验函数。
- 修复方向：统一模型参数与思考档位校验并覆盖批量创建、单模型、目录导入和设置更新。
- 回归验收：同一非法输入在所有入口返回一致错误码；有效输入正常保存。
- 修复记录：未修复；阶段 6。

### CR-055 代理配置缺少实际网络生效验证

- 优先级 / 类型：P2 / 网络配置
- 状态 / 证据：待复现；`applyProxyEnvironment` 只设置/删除 `HTTP_PROXY`/`HTTPS_PROXY`；未核对模型推理、目录发现、探针是否使用同一 dispatcher，也未保留继承系统值。
- 涉及文件：`apps/runtime/src/settings/advanced-routes.ts:11-19`、`apps/runtime/src/server.ts:150`、`apps/runtime/src/settings/provider-discovery.ts:103-114`、`apps/runtime/src/settings/provider-probe.ts:34-41`
- 影响：用户设置代理后实际请求可能不走代理，或清空应用代理后丢失原系统代理环境。
- 根因：环境变量修改与 Pi/Node 网络客户端初始化关系未验证，缺少明确代理状态模型。
- 修复方向：明确继承/自定义/关闭语义；核对并统一各请求入口的原生代理支持；使用本地代理做请求路径验证；不在诊断显示凭据。
- 回归验收：模型推理、目录发现、探针经可控代理或被明确直连；恢复配置不破坏原环境。
- 修复记录：未修复；需要实际运行取证。

### CR-056 模型 ID 含 `::` 时可能被错误清除

- 优先级 / 类型：P2 / 配置绑定
- 状态 / 证据：已确认；助手编辑器用 `_modelKey.split('::')` 且要求长度 2，其他位置使用第一个 `::` 拆分；含 `::` 的模型 ID 保存后可能变为空绑定。
- 涉及文件：`apps/client/lib/features/settings/assistant_editor_dialog.dart:48-50,77-104`、`apps/client/lib/features/settings/settings_models.dart:251`、`apps/client/lib/features/settings/model_defaults_card.dart:104-111`
- 影响：模型选择丢失，后续会话使用默认模型，费用/行为改变。
- 根因：文本分隔符往返解析不一致且未保留结构化字段。
- 修复方向：统一解析/编码或保存结构化 providerId/modelId；避免 split 全部。
- 回归验收：provider/model ID 含 `::` 的助手保存后绑定保持；清除模型操作仍明确可用。
- 修复记录：未修复；阶段 6。

### CR-059 追加/替换模式与实际保存语义不一致

- 优先级 / 类型：P2 / 产品语义
- 状态 / 证据：待产品决策；页面呈现互斥“追加指令/替换指令”，但两个文本域都保留且 `saveGlobal` 同时提交两个字段，Runtime 也可能同时加载两份文件。
- 涉及文件：`apps/client/lib/features/settings/prompts_pane.dart:41-55,64-74,289-332`、`apps/runtime/src/prompts/prompt-service.ts:148-164,329-355`
- 影响：用户不知道隐藏的另一份配置仍生效，切换模式后产生意外提示词。
- 根因：UI 互斥模式与 Pi 同时支持 `APPEND_SYSTEM.md`/`SYSTEM.md` 的能力未对齐。
- 修复方向：先确认产品语义。若允许并存，明确展示两个文件的生效状态；若强制二选一，切换时让用户确认另一份配置处理方式，不能静默删除。
- 回归验收：两种路径与 preview/实际模型请求一致；切换模式不丢失未确认内容。
- 修复记录：未修复；等待产品决策。

### CR-060 异步刷新可能由旧结果覆盖新结果

- 优先级 / 类型：P2 / 异步状态
- 状态 / 证据：待复现；设置、提示词、MCP、高级设置部分刷新在 `Future.wait` 返回后未核对 Runtime/请求代次/当前工作区；同仓库 `session_provider.dart` 已有较完善代次检查。
- 涉及文件：`apps/client/lib/features/settings/settings_provider.dart:25-53`、`apps/client/lib/features/settings/prompts_provider.dart:148-182`、`apps/client/lib/features/settings/mcp_provider.dart:172-185`、`apps/client/lib/features/settings/advanced_settings_card.dart:59-78`
- 影响：切换工作区/助手、断线重连或连续保存时，旧响应覆盖新状态。
- 根因：异步请求没有请求归属/代次校验。
- 修复方向：参考现有会话列表实现，按模块需要增加 Runtime 实例、代次、工作区/助手归属校验。
- 回归验收：延迟旧响应晚到时状态仍保持最新选择。
- 修复记录：未修复；待构造并发刷新测试。

### CR-061 缺少未保存保护与断线状态控制

- 优先级 / 类型：P2 / 编辑与连接状态
- 状态 / 证据：已确认；设置页整体只跟踪服务商未保存状态，提示词、个人规则、代理输入等没有统一离开确认；部分页面断线时仍可点击依赖 Runtime 的修改。
- 涉及文件：`apps/client/lib/features/settings/settings_screen.dart:62-81,310-324`、`apps/client/lib/features/settings/prompts_pane.dart`、`apps/client/lib/features/settings/permissions_pane.dart:23-54`、`apps/client/lib/features/settings/advanced_settings_card.dart:103-199`
- 影响：切换设置分类/返回对话丢失编辑内容；断线操作给出不明确失败或静默无反应。
- 根因：编辑状态和连接状态没有统一纳入设置页面生命周期。
- 修复方向：按页面实际编辑行为提供未保存确认；即时开关与文本表单区分；断线禁用依赖 Runtime 的变更；失败保留输入。
- 回归验收：有未保存内容时离开需确认；断线时禁止修改并显示原因；失败后可重试且输入未丢。
- 修复记录：未修复；阶段 7。

### CR-063 文件、类、build 方法超过硬性限制

- 优先级 / 类型：P2 / 工程规范
- 状态 / 证据：规范问题；按 2026-12-17 基线脚本统计，`apps/runtime/src/agent/session-manager.ts` 的 `QingluanSessionCoordinator` 416 行（上限 399）；`apps/client/test/workbench/workbench_test_support.dart` 605 行（文件上限 499），`FakeRuntimeState` 533 行、`_handleGet` 189 行、`_handlePost` 104 行；以下 Flutter `build()` 超过 149 行：`resources_pane.dart:61-222` 162、`tool_call_card.dart:25-184` 160、`assistant_editor_dialog.dart:120-274` 155、`changes_tab.dart:17-170` 154。
- 涉及文件：`docs/development.md:13-34`、`apps/runtime/src/agent/session-manager.ts`、`apps/client/test/workbench/workbench_test_support.dart`、`apps/client/lib/features/settings/resources_pane.dart`、`apps/client/lib/features/chat/tool_call_card.dart`、`apps/client/lib/features/settings/assistant_editor_dialog.dart`、`apps/client/lib/features/inspector/changes_tab.dart`
- 影响：工程规范存在可确认的超限项；文件/类/函数职责集中会增加回归风险。生产源文件按本次统计无 500 行及以上项，达到 500 行硬限制的是测试夹具文件。
- 根因：V4 界面和测试夹具持续增长，CI 只部分自动约束 ESLint，Dart 类/方法/文件也依赖人工检查。
- 修复方向：结合相关业务修复，按真实职责拆分会话协调、测试夹具、资源列表/工具卡详情/助手表单和变更视图；不压缩格式或删除必要注释。
- 回归验收：拆分后相关文件和对象低于硬性上限；行为回归、格式与静态检查通过。
- 修复记录：未修复；各整改阶段按文件职责顺手拆分。

## P3 条目

### CR-062 散落硬编码文案与术语不一致

- 优先级 / 类型：P3 / 文案规范
- 状态 / 证据：规范问题；存在直接写在 Widget 的中文文案、开发者表达和不一致术语，例如“在发射台与对话切角菜单中展示”“允许主代理并行派发子任务”“主 / 子共用”“低打断”“已连接”。
- 涉及文件：`apps/client/lib/features/settings/assistant_drawer.dart:132-159,198`、`apps/client/lib/features/settings/prompts_pane.dart:280-295`、`apps/client/lib/features/settings/permissions_pane.dart:120`、`apps/client/lib/features/settings/advanced_settings_card.dart:154-190`、`apps/client/lib/features/settings/mcp_drawer.dart:56-71`、`apps/client/lib/features/chat/launch_pad_assistants.dart:206-207`、`docs/copywriting.md:223-227`
- 影响：不同页面术语不统一，用户理解成本增加；后续本地化困难。
- 根因：V4 重做时直接写入临时中文文案，没有统一迁移到 ARB。
- 修复方向：统一纳入 `app_zh.arb`；使用“可在新建对话和助手菜单中选择”“允许其他助手委派任务”“可独立使用和接受委派”等自然准确文案；“低打断”删除或改为准确行为说明；探测状态使用“连接测试成功/上次测试成功”。
- 回归验收：相关页面文案来自 ARB；中英文资源生成、静态分析通过；实际窄窗无溢出。
- 修复记录：未修复；阶段 7。

### CR-064 直接使用未声明的传递依赖

- 优先级 / 类型：P3 / 依赖卫生
- 状态 / 证据：已确认；源码直接 `import type`/值导入 `@earendil-works/pi-ai`、`@earendil-works/pi-agent-core`，但 `apps/runtime/package.json` 只声明 `pi-coding-agent`、`pi-mcp`、Fastify 等，当前依赖通过 Pi SDK 传递获得。
- 涉及文件：`apps/runtime/package.json:29-35`、`apps/runtime/src/agent/session-dispatch.ts:1-2`、`apps/runtime/src/agent/session-runtime-factory.ts:2`、`apps/runtime/src/settings/model-capabilities.ts:1-7`、`apps/runtime/src/settings/provider-types.ts:1-7`、`apps/runtime/src/agent/subagent-runner.ts:1-9`
- 影响：SDK 升级或 npm 布局变化时，直接引用可能失效；依赖关系不透明。
- 根因：使用了 Pi SDK 的内部/传递包而未在包清单声明。
- 修复方向：优先使用 Pi SDK 官方根导出；确需直接依赖时显式声明并保持同版本，经过全新安装和生产依赖打包验证。
- 回归验收：`npm ci --omit=dev` 后构建/运行正常；依赖清单与直接导入一致。
- 修复记录：未修复；阶段 7。

### CR-065 助手中间消息悬停错误显示复制引用操作（Issue #53）

- 优先级 / 类型：P2 / 交互与状态
- 状态 / 证据：已合并·自动化验证（PR `#62` / `ea148b1`）。
- 涉及文件：`apps/client/lib/features/chat/assistant_message_block.dart`、`apps/client/test/assistant_streaming_test.dart`
- 修复记录：移除 `AssistantMessageBlock` 悬停局部状态并限定仅在最终可读完成回复展示复制/引用操作，经 Client Widget 回归与五项 CI 验证后合并，Issue `#53` 已关闭。

## 整改闭环汇总与剩余实机验收门槛（2026-12-18）

- **已合入与自动化验证**：截至 `main` / `fb27ab1`，上述 65 项条目中的全部 62 项代码/测试/文案整改均已合入 `main`（PR `#54`–`#70`），均通过 GitHub Actions 五项必需检查（`CI scope`、`Runtime and Client checks`、`Desktop (windows)`、`Desktop (macos)`、`Desktop (macos-intel)`）；`CR-009`～`CR-011` 由阶段 8 文档同步 PR 收口。上文各条目中的阶段 0 原始静态审计描述与「未修复」字样保留作基线溯源，实际闭环状态以上方「索引」表为准。
- **未验收的实机与正式发布门槛（未关闭）**：
  - 真实第三方模型服务商端点与真实代理网络端到端验证（自动测试仅使用本地回环模型服务与回环代理）；
  - macOS（ARM64/Intel）、Windows x64、Linux x64 物理实窗交互、干净系统安装/覆盖升级/卸载与旧硬件实测；
  - macOS 签名公证、Windows 签名、第三方许可证清单与开源权利终审（不递增 `VERSION`，不创建 Tag 或 Release）。
