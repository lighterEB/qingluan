# 版本管理与发布规范

## 产品版本

根目录 [VERSION](../VERSION) 是青鸾的唯一产品版本来源。版本遵循 [SemVer 2.0.0](https://semver.org/lang/zh-CN/)，项目允许 `MAJOR.MINOR.PATCH` 和 `-alpha.N`、`-beta.N`、`-rc.N`，N 从 1 开始。青鸾长期以 0.x 演进，既可预发布，也可发布面向日常使用的常规版本。`0.9.0` 之后可进入 `0.10.0`，不预设 1.0 的日期或前置版本。

- 普通功能、修复、重构、测试、文档和 PR 合并不递增产品版本。将有交付价值的改动累积到待发布区，阶段性验收后集中发布。
- 每个目标版本可按风险选择 Alpha、Beta、RC 中的部分或全部阶段，也可直接常规发布。已发布的同阶段预览迭代递增序号；进入新阶段从 1 开始。无后缀为常规版本，如 `0.1.0-rc.1` → `0.1.0`。跳过预发布不等于跳过验收。
- 0.x 的兼容性修复和小幅改进递增 PATCH；重要功能或必要的不兼容调整递增 MINOR，PATCH 归零。进入 1.0 后，兼容修复、新功能与不兼容变更分别递增 PATCH、MINOR、MAJOR。
- 不按 Commit、PR、日历周期或构建次数发布。仅已发布版本发生安全漏洞、数据丢失、无法启动或核心能力严重故障时考虑紧急发布。

## 版本来源和构建

`bun scripts/version.mjs --check` 检查版本派生文件；经授权修改 VERSION 后使用 `bun scripts/version.mjs --sync` 更新派生值。派生文件随源码提交以支持直接使用 Flutter 和 Bun 的构建命令，不手工修改。

| 位置 | 内容 |
| --- | --- |
| VERSION | 完整产品版本（如 0.1.0-alpha.1） |
| Client app_version.dart | 完整版本，界面及诊断显示 |
| Runtime app-version.ts | 完整版本，握手及诊断 |
| Flutter pubspec.yaml | 数字版本（如 0.1.0+1），本地默认构建编号 1 |
| macOS Info.plist / Windows Runner.rc | 由 Flutter 构建参数提供原生版本 |
| Windows 安装包 | VERSION 的完整版本；拒绝与当前版本不一致的 Runtime 或可执行文件数字版本 |
| Runtime 私有 npm 包、Pi 依赖、协议、数据库 Schema | 各自独立维护，不随产品版本递增 |

原生字段仅使用三段数字及平台可接受的构建编号；Windows 文件版本四段数值各不超过 65535。预发布后缀保留在产品版本和安装包命名中。产品版本、构建编号、Git Commit 不混用；Flutter 的 Release 编译模式不表示正式发布。后续发布流水线须提供构建编号和完整源码 SHA，开发构建可用 `0.1.0-alpha.1+dev.128.619fa13` 标识；构建元数据不参与 SemVer 优先级。当前阶段的本地默认编号不代表全局唯一构建 ID。

官方依据：[Flutter macOS 版本](https://docs.flutter.dev/deployment/macos#updating-the-apps-version-number)、[Flutter Windows 版本](https://docs.flutter.dev/deployment/windows#updating-the-apps-version-number)。

## 分支、审批与变更记录

延续 main 主干、短期 feat/、fix/、refactor/、docs/、chore/ 分支与 PR 验收。仅在明确授权准备发布时使用短期 release/ 分支修改 VERSION；首次版本规范迁移为单独的 chore/version-management 专项。hotfix/ 可从已发布 Tag 创建，修复同步回 main。

普通 PR 不修改 VERSION 及其派生值，不创建 Tag 或 Release。包含 VERSION 或工作流变更的 PR 必须人工审查和合并，不启用 GitHub 原生 Auto Merge。CI 检查派生值一致性，所有 PR 均遵守 main 的必需检查与最新基线规则，见 [开发规范](development.md)。人工与 Agent 同样遵守，不以 PR 合并授权代替正式发布授权。

在 [CHANGELOG.md](../CHANGELOG.md) 的 Unreleased 区记录重要 Added、Changed、Fixed、Removed、Deprecated、Security 变更。只记录有交付价值或兼容性影响的事项，不记录每个 Commit。首次正式交付之前不虚构发布记录。发布准备时将待发布内容归入明确版本和日期；注明已知限制与迁移风险。

## 发布阶段和门槛

| 阶段 | 门槛 |
| --- | --- |
| Development | 日常 CI 和本地测试构建，不创建 Release |
| Alpha | 核心功能阶段可体验、基本启动退出与数据保护验证 |
| Beta | 核心对话、模型、会话、工作区、计划内扩展能力基本完整 |
| RC | 功能范围冻结；安装升级、平台、协议、数据与安全验收 |
| 常规发布（含 0.x） | 目标平台及当前范围全部验收；无阻塞性缺陷，文档一致 |

方向见[滚动路线图](roadmap.md)，不构成发布授权。只有核心交互、架构、数据模型与扩展接口经过长期使用验证，能明确承担兼容性承诺时，才单独评估 1.0。仍须验证三个桌面平台、模型与 Agent 核心交互、MCP 和技能、凭据与会话数据保护、安装升级与卸载及文档和设计一致性。

## 发布候选流水线

公开仓库 CI 保留四架构原生验收；同仓库 `release/` PR 只演练打包，不上传候选。版本 PR 合并前须取得候选归档授权。公开 `main` 推送前后根 `VERSION` 内容变化时，直接由该次 [CI](../.github/workflows/ci.yml) 打包并归档四个目标的安装包、同名 `.sha256` 和 `.manifest.json`，保留 14 天。普通推送不归档，Tag 推送不再触发全量构建。

只重跑失败的作业；同一运行内重跑的架构替换自己的归档，其他架构沿用成功产物。以同一运行 ID 和源码 SHA 为准，记录各清单的实际尝试次数。因归档过期、修复后版本号未变等原因确需重新生成整批候选时，经授权从公开 `main` 手动触发 [Release candidate](../.github/workflows/release.yml)，不拼接不同运行。候选归档不是更新源，构建工作流无权创建 Tag 或 Release。

| 目标 | 构建环境 | 候选文件 |
| --- | --- | --- |
| Windows x64 | windows-2025 | `Qingluan-<version>-x64-setup.exe` |
| macOS Apple Silicon | macos-26 | `Qingluan-<version>-macos-arm64.dmg` |
| macOS Intel x86_64 | macos-26-intel | `Qingluan-<version>-macos-x64.dmg` |
| Linux x64 | ubuntu-24.04 | `Qingluan-<version>-linux-x64.tar.gz` |

macOS 使用单架构原生构建，核验 app 与独立 Runtime 架构，并验证 DMG 可挂载及包内 Runtime 可执行。CI 同时核验生成的 macOS 应用 `FLTEnableImpeller` 的布尔类型和值：Apple Silicon 为 true，Intel 为 false，以规避已发现的 Intel 启动卡死。配置核验不能代替旧显卡实机启动复验。Windows 使用官方固定版本及 SHA-256 的 Inno Setup 7.1.1 编译安装器。Linux 归档完整 bundle。首次 Intel 支持以实际通过 CI 及安装验收为准。候选的清单记录完整 SHA、版本、目标、文件大小、SHA-256、Bun 版本（`bun` 字段，旧清单的 `node` 仅供历史追溯）、运行 ID 和尝试次数；原生构建编号暂沿用 1，不作为唯一构建 ID。仍需补齐第三方分发许可、实际安装与升级、签名及兼容性检查。未获分发授权前不运行正式候选归档或公开发布。

1. 用户确定发布范围与目标版本，从最新已验证 main 建立 `release/` PR，更新 VERSION、派生值和 CHANGELOG。变更记录须有唯一的 `## [版本号] - 日期` 小节，正文直接作为发布说明。在 `docs/releases/<版本号>/THIRD-PARTY-NOTICES.txt` 放入本版经审查的许可、对应源码和重链接说明；工作流附加最终源码链接。不自动沿用上版声明。打包演练和候选归档在调度原生构建前运行 `python3 -B .github/publish.py --check-inputs`，只核对材料存在、非空和变更记录章节，不代替人工许可审查。
2. PR 人工审查，完成综合验收并固定源码 Commit。所有目标平台从同一 Commit 构建。
3. 记录版本合并提交的主干 CI 运行 ID，确认该次全部检查成功，复用原始候选，不另起一轮构建；核对完整版本、原生版本、包内 Runtime、安装启动升级和退出。实际签名和系统兼容性按发布范围验收，生成 SHA-256 和构建清单。
4. 完成候选验收并取得正式发布授权后，在受保护的公开 `main` 手动运行 [Publish verified release](../.github/workflows/publish.yml)。填 `run_id` 和 `confirm_tag`（必须为 `v` 加当前 VERSION）。一次操作完成核验、草稿、上传、建 Tag 和公开发布。`alpha`、`beta`、`rc` 自动设为预发布，不设为 Latest；无后缀版本为常规发布。人工合并不等同于正式发布授权。
5. 核对远端 Tag、Release、产物与 CHANGELOG 对应；后续修复进入下一版本。禁止移动已发布 Tag 或覆盖发布文件。

### 核验与失败恢复

- `confirm_tag` 留空只读核验候选，不建草稿或 Tag，不触发任何编译。正式发布已经包含全部候选检查，无需额外先跑一次只读流程。命令行入口：`gh workflow run publish.yml --ref main -f run_id=<运行编号>`，仅获正式授权后再追加 `-f confirm_tag=v<版本号>`。运行编号来自 Actions 运行页面的 `/runs/` 后一段，不是 Job ID。
- 只接受本仓库当前主干 SHA 的成功 CI 推送或手动补建。检查五个作业实际完成、四个归档步骤成功、归档摘要、唯一文件集、版本、架构、来源提交、运行与尝试编号、Bun 版本、大小、SHA-256 和签名状态。下载到临时目录，只读取预期文件，不执行产物。主干前进、候选重跑或归档过期均需重新核对。
- 草稿上传后逐项比对 GitHub 返回的大小和摘要，确认无缺失才创建 Tag 并发布。若上传失败，重新运行相同发布任务，只补同一候选、同一尝试、同一说明的草稿缺件。已发布、摘要冲突、其他来源草稿或无配套草稿的同名 Tag 均停止，交人工排查；不自动删改历史。

产物命名含完整产品版本、平台和架构。应用内更新第一阶段直接读取公开 GitHub Releases API，不使用 Actions Artifacts；预览版本默认接收预发布及常规版本，常规版本只接收常规版本。按 SemVer 选择高于当前版本的发布，匹配当前操作系统与 CPU 架构，后台下载安装包并要求同名 `.sha256` 侧车文件，校验 SHA-256 后保存到应用缓存。每个 Release 必须同时上传四架构安装包、各自的 `.sha256` 和 `.manifest.json`，名称不得重复。当前实现只负责检查、下载和完整性校验，尚不替换应用或自动安装；安装、退出与重启另行验收。发布审批与版本准备审批分离，工作流核对四份候选清单属于同一版本、同一 Commit、同一成功的候选运行，使用原始产物发布并额外附上第三方声明，不重新构建。

Bun 独立产物须附带匹配版本的许可声明；公开分发前核对静态链接 JavaScriptCore 的 LGPL 义务、可重链接材料和全部内嵌依赖的通知要求。旧版 Node 验收不替代 Bun 三平台验收；迁移期间须保留旧包及独立数据备份验证升级与回退。

## 更新与兼容性

按预发布标记区分渠道，不按主版本是否为 0 判断。Development 构建仅供内部测试。按 SemVer 判断升级，不能以时间、字符串排序或构建元数据代替产品版本优先级。版本回退前必须核对数据迁移及用户数据兼容性；同版本不得替换已交付产物。安装包保持应用标识与用户数据位置不变。

Windows 安装器使用同一 AppId 支持当前用户和全用户模式；默认由普通用户安装，机器级安装需 UAC 授权。覆盖更新保留安装范围与目录，不擅自切换权限；安装器不启动应用。用户如需切换范围，先卸载原安装，个人数据保留。不得通过跨账户提权枚举或清理其他用户的个人安装。正式更新流程需由运行中的普通权限 Client 正常停止并退出 Runtime，验证下载完整性后调用匹配安装范围的安装器，避免静默终止活跃任务或以管理员权限重启 Agent。详见[客户端构建说明](../apps/client/README.md#windows-安装程序)。

0.x 允许调整内部接口，但不得静默丢失或损坏用户数据。协议变化须同步两端；涉及会话、工作区、设置、助手、资源引用或凭据时，先用旧数据验证迁移、失败恢复与实际覆盖升级。失败须保留原数据并明确报错，不扩大凭据暴露范围。在变更记录和发布说明中交代不兼容影响、迁移步骤、已知限制与回退条件。

初次迁移前没有 GitHub Release 或远端 Tag，但曾用 1.0.0/1.0.1 数字版本进行本机安装测试。已有开发安装的降级覆盖与数据保护需要实际验证，不能仅凭未公开发布推断已兼容。
