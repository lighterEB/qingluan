# 开发进度

更新于 2026-12-25。当前目标是 **0.1 基础与可靠性**，当前版本 [0.1.0-alpha.2](https://github.com/lighterEB/qingluan/releases/tag/v0.1.0-alpha.2) 已公开预发布。代码已合并、自动化通过、实机验收和可发布是不同状态。

## 当前工作

- 对话本地链接：修复助手 Markdown 中 `file:` 链接点击后无反馈。点按后显示实际路径，可定位文件，常见位图和 HTML 可在确认后用系统默认应用打开；其他协议和不可用目标会提示。相关回归 22/22，客户端全量 242/242（含真实 Bun 双进程），格式、静态分析和 macOS Debug 构建通过。macOS ARM64 独立测试窗口含浅深主题确认框，使用模拟鼠标点击和本地回环探针验证系统浏览器实际加载 HTML，并复验 Finder 定位。Windows/Linux 原生打开待验，未改 Runtime 协议或已安装应用。
- [对话工作区体验优化](initiatives/conversation-workspace-optimization.md)：输入区改为中性单描边、斜向反光与顶部高光的静态轻玻璃材质，「完全访问」风险提示保留在权限入口和确认弹窗。思考、工具详情和运行阶段共用单行入口；审批卡独立。阶段文字和流式新增 Markdown 块轻落，减少动效时直出。已核对深浅主题截图和阶段中间帧。近距跟随覆盖末行尚未布局的情况。上下文面板区分估算矩形树图与实际请求用量，提供三种趋势和 JSON 导出，附加统计和资源默认收起。分类色块、分段进度、分类行及新增图联动，明细按投影占用降序原位展开。有来源的明细支持原位查看消息及工具结果，已核对悬停、选中及窄面板工具来源截图，Runtime 全量 145 项通过。Flutter 3.50.1 静态分析、使用包内 Runtime 的客户端 242 项测试、Runtime 171 项测试及千轮对话专项通过。Apple Silicon 本地 Release 在独立数据目录启动、握手和退出通过；真实模型流式手感、原生输入法及改造前后帧时待测。
- 长回复性能：`tool/conversation_latency_test.dart` 在 1000 轮、末条 80 段、30 次连续滚动与增量事件中观察到 Markdown 显示更新从 9 次降至 1 次；设置返回复用工作台和原滚动位置。Widget 耗时不代表原生帧时，实机滚动、内存和 GPU 待复验。下一步的[助手信息流分批呈现与平滑下沉实施方案](initiatives/streaming-soft-reveal.md)已整理，待评审，尚未实施。
- 日常 CI 提速：[#84 的 CI](https://github.com/lighterEB/qingluan/actions/runs/51253123031) 中，macOS Intel 准备 SDK 用时 206 秒，Runtime 安装与检查用时 102 秒。两项改为并行，Flutter 依赖、客户端测试和原生构建分步计时。主干最近一次 Intel 作业从客户端测试结束到构建完成约 26 分钟，新增 Flutter 构建目标耗时记录，待托管环境复测。保留五项必需检查及发布校验。本机三轮各 235 项客户端测试均通过，耗时波动较大，暂不提高并发。Intel Release 构建已生成 9 项 Flutter 目标耗时，包内 Runtime 4 项、双进程 3 项通过。
- 设置页返回：服务商查看模型后可回原连接配置，反向管理服务商后恢复模型筛选。窄窗的模型目录、连接配置、服务商列表逐层返回，空状态和未保存保护已覆盖。相关 Widget 回归及截图走查 44 项、macOS Intel Release 包内双进程 3 项通过，未替换已安装应用。
- 模型管理第二阶段：内置目录按需添加、停用和移除，旧库首次保留当前已配置目录及可匹配的既有引用。全局模型行整行悬停，深浅主题截图已检查。客户端 232 项、Node 和 Bun 各 141 项通过；拆出诊断路由后两端各复验 8 项。Bun 2.1 本地包已验证启动退出及临时目录重启保留所选模型。未迁移真实用户数据，能力确认入口尚未调整。
- [工作台与设置 2.1](handoff/settings-21-implementation.md)：本地 Bun 预研工作树已并入 `feat/settings-21-local` 的原生客户端快照，包含偏好与外观、模型服务商分栏、全局模型列表、发射台和消息队列。macOS Intel 联合测试包已通过客户端 227 项、界面走查 4 项、包内双进程 2 项及独立数据目录启动退出检查。工作台与设置页往返采用 160 毫秒设置层淡入淡出，减少动效时直接切换；本次复验 33 项相关测试并抽查转场中间帧。2.1 是设计编号，已随 #83 合入并进入 Alpha 预发布。原生输入法、真实服务和其余设计差异待验。
- [Bun Runtime 迁移](research/bun-runtime.md)：本地工作树已切换到 Bun 1.5.0、`bun.lock` 与独立编译入口，移除预研源码替换。macOS Intel 在无 Node/npm 的 PATH 下构建，运行时 141 项、Pi 26 项、Flutter 230 项、编译包专项 4 项通过。启动测试改为直接验证独立进程及 CLI，不与旧版测试数相加。仓库外中文路径启动、握手和正常退出已复核；临时数据完成旧 Node 与新 Bun 顺序交替续聊回读。四架构主干 CI 和候选归档已通过。真实服务、安装升级回退和完整分发许可仍需持续核验。
- [模型服务商配置](handoff/provider-config-ux.md)：[#73](https://github.com/lighterEB/qingluan/pull/73) 接续 #77 交接快照，已合入 `main`（`4bc2bbc`）。分组目录、详情、断连与忙碌保护、模型目录解析和导入已通过自动化验证，不在此前构建的 Alpha 候选包中。完整连接向导、OAuth、工具与图片能力实测不在本轮范围。
- 发布流程第一阶段：[#83](https://github.com/lighterEB/qingluan/pull/83) 合入 `c2d5f9f`，四架构 [Bun 候选](https://github.com/lighterEB/qingluan/actions/runs/51232725708) 已用于公开预发布。相同 SHA 的独立候选和 Tag CI 各耗时约 23 分钟。[#84](https://github.com/lighterEB/qingluan/pull/84) 已合入，主干 [CI](https://github.com/lighterEB/qingluan/actions/runs/51269919952) 五项通过。版本合入时由主干 CI 归档，不再为 Tag 重建，保留手动补建。真实版本归档待下次获准发布时验证。
- 发布流程第二阶段：[候选核验与发布](../.github/workflows/publish.yml)默认只读，正式授权后使用同一运行的原始文件发布。已用上版四份归档复核 12 个文件，并离线模拟失败、补传和禁止覆盖。尚未用新工作流写入真实 Tag 或 Release，也未削减五项分支保护检查。
- 桌面本地模式使用 Flutter 客户端和内置 Bun / Pi SDK 1.10.0 Runtime。对话、工作区、模型、审批、助手协作、技能、提示词模板与 MCP 的实现范围见[能力矩阵](feature-matrix.md)。
- 审计整改：以 `0eca036` 为起点至 `fb27ab1`，原始 CR-001～064 及追加 CR-065 共 65 项中，62 项代码、测试及文案整改已合入；CR-009～011 的协议、架构边界与验收分层已由 [#71](https://github.com/lighterEB/qingluan/pull/71) 同步。跟踪 Issue [#52](https://github.com/lighterEB/qingluan/issues/52) 保持开启，用于跟踪尚未完成的真实服务、实机交互、安装升级、签名和许可验收，不因代码合入而视为通过。
- 文档治理：长期 0.x 规则与能力矩阵已随 [#72](https://github.com/lighterEB/qingluan/pull/72) 合入；[#74](https://github.com/lighterEB/qingluan/pull/74) 将早期技术预研、交互研究、两版原型、令牌草案和开源切换记录转入[历史归档](archive/README.md)，保留 v5.9 原型、实际图标、QA 清单及未验证的分发条件。现行规范与验收清单独立维护，审计台账保留至 #52 验收完成。
- 下一阶段仅评估 [0.2 场景化与精细化](roadmap.md)，尚未批准任务模板开发。移动端和远程访问仍不在当前范围。

## 下次功能改进待办

- macOS 应用名称改为「青鸾」，不要显示 `qingluan`。下次功能改进时一并处理，核对 Finder、启动台、Spotlight 和应用菜单的名称，保持 Bundle ID 与用户数据目录不变，验证覆盖升级后不会出现重复应用。本次仅记录，未改名。

## 审计与验证依据

逐项结论、修复提交及原始发现见[问题台账索引](code-review-issues.md#索引)，分阶段范围见[整改计划](remediation-plan.md)，审计基线见[审计记录](code-audit.md)。

| 范围 | 已有证据 | 不能据此推断 |
| --- | --- | --- |
| 模型服务商配置 | macOS ARM64 独立工作树：Client 220/220（含双进程）、Runtime 139/139、Pi 预研 26/26；双端格式与静态检查、Runtime 构建、macOS Debug 构建通过。`tool/visual_model_services_capture_test.dart` 深浅主题 2/2，覆盖 1280×800 和 900×600；[#73 五项 CI](https://github.com/lighterEB/qingluan/actions/runs/50461038131) 均通过 | 本地回环目录和 Widget 截图不代表真实网关或原生交互；本机未授权辅助功能和屏幕录制，原生交互待验 |
| 审计基线与代码整改 | #37、#54～70 已合入，记录了 CI 范围检查、Runtime 与 Client、Windows、macOS 和 macOS Intel 五项检查 | 历史 CI 不等于当前版本准备提交已完成全部验收 |
| 运行与交互 | 已有本地回环、临时数据、Widget 和截图验证，具体条件见[历次验收记录](https://github.com/lighterEB/qingluan/blob/fb27ab1a9a0ff273ae84a7ad784dce3c066c993c/docs/progress.md) | 模拟服务和截图不能代替真实网关或物理桌面 |
| 更新与分发 | 已实现 GitHub Releases 检查、按平台下载及 SHA-256 校验；候选流水线覆盖四种目标架构 | 不自动替换程序或重启；Actions 归档不是公开发布或应用内更新源 |

## 交互原型（待评审）

2026-12-19：[v6 工作台原型](prototypes/qingluan-v6-draft.html)已在 Chrome 无头模式复验浅色与深色主题，覆盖 900×600、980×600、981×600、1280×800。核对窄窗检视器开关、Esc 与焦点恢复、服务商切换及编辑后保存状态。原型仅使用页面内示例数据，不访问模型服务或写入文件；不代表正式客户端已支持文件编辑，也不替代 Alpha 实机验收。

## 发布前仍需验证

1. **真实服务**：第三方模型目录、短文本验证、端到端推理、网络代理生效与失败恢复。凭据仍保存在本地 `agent/auth.json`，未接入操作系统凭据库。
2. **桌面交互**：Windows x64、macOS Apple Silicon / Intel 和 Linux x64 实窗；核对窄窗、缩放、主题、输入法、拖放、右键、滚轮与触控板、无障碍、关窗和进程退出。Intel 构建关闭 Impeller 的检查不能代替旧硬件启动验证，仍缺物理 Intel Mac 实测。
3. **安装和数据**：干净系统安装、覆盖升级、卸载保留数据与退出清理；复验 Windows 双安装范围和旧开发安装的版本回退风险。曾用 1.0.0/1.0.1 数字版本进行本机安装测试，不能因尚未公开发布而推断兼容。应用内更新目前只下载并校验，不替换程序或重启。详见[升级兼容要求](release-management.md#更新与兼容性)。
4. **分发条件**：核实 macOS 签名与公证、Windows 代码签名及 SmartScreen。Bun 的 JavaScriptCore 静态链接和重链接材料仍需专项核验。以下为迁移前的旧包记录，不适用于 Bun：第三方依赖许可已在 [#52](https://github.com/lighterEB/qingluan/issues/52) 完成锁文件与上游源码核对（Runtime 179 项非开发依赖均为 MIT/Apache-2.0/BSD/ISC/BlueOak/0BSD，此前包内缺失根 `LICENSE` 的 14 项已逐一核对上游对应版本声明；Flutter 83 项非开发依赖含 1 项 Linux 间接依赖 `dbus@0.7.15` MPL-2.0，未修改源码并由 Flutter `NOTICES.Z` 收录；无捆绑第三方字体，三平台构建均随包携带项目与 Node.js 许可）。仍未完成正式签名公证与集中式 `THIRD_PARTY_NOTICES` 评估；正式公开发布须经明确授权。

阶段结束时替换过期状态，补充可复核的证据与剩余风险。完整过程留在 Git、PR 和专项台账，不再逐次追加开发流水。
