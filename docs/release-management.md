# 版本管理与发布规范

## 产品版本

根目录 [VERSION](../VERSION) 是青鸾的唯一产品版本来源。版本遵循 [SemVer 2.0.0](https://semver.org/lang/zh-CN/)，项目允许 `MAJOR.MINOR.PATCH` 和 `-alpha.N`、`-beta.N`、`-rc.N`，N 从 1 开始。0.x 为开发预览阶段；1.0.0 表示首个稳定桌面版本，不表示全部未来功能均已实现。

- 普通功能、修复、重构、测试、文档和 PR 合并不递增产品版本。将有交付价值的改动累积到待发布区，阶段性验收后集中发布。
- 初始目标为 0.1.0-alpha.1。在首次发布前可持续开发该目标，不重复递增。已发布后同阶段改进可递增预发布序号，例如 0.1.0-alpha.2；重要功能阶段可递增 MINOR 并重新从 alpha.1 或 beta.1 开始。Beta 由核心功能成熟度决定，不与固定 MINOR 绑定。
- 稳定版本的兼容性修复集中递增 PATCH，新功能递增 MINOR，不兼容变更递增 MAJOR。开发期不保证接口完全稳定，但不擅自损坏用户数据。
- 不按 Commit、PR、日历周期或构建次数发布。仅已发布版本发生安全漏洞、数据丢失、无法启动或核心能力严重故障时考虑紧急发布。

## 版本来源和构建

`node scripts/version.mjs --check` 检查版本派生文件；经授权修改 VERSION 后使用 `node scripts/version.mjs --sync` 更新派生值。派生文件随源码提交以支持直接使用 Flutter 和 npm 的原有构建命令，不手工修改。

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
| Stable | 目标平台全部满足验收要求；无阻塞性缺陷，文档一致 |

0.1.x 优先核心桌面体验，后续根据模型管理、Agent 工具与扩展、会话与工作区、稳定性等实际交付能力确定里程碑。不强制经历每个 MINOR，也不规定固定发布日期。[功能映射](feature-matrix.md) 的 v1.0/v1.1 是功能范围目标，不代表已经发布。移动端与远程访问仍不纳入桌面首版。

1.0.0 需验证三个承诺的桌面平台、模型和 Agent 核心交互、计划内 MCP/技能等扩展能力、可靠的凭据及会话数据、安装/升级/卸载、文档和设计一致性；未完成的后续需求不作为无限延迟正式版的理由。

## 发布候选流水线

普通 CI 按四个架构执行原生验收；`release/` 同仓库 PR 额外进行打包演练，不上传候选安装包。独立 [Release candidate](../.github/workflows/release.yml) 仅从公开 main 手动触发，复用同一套 CI 的锁定工具链及检查，生成各架构安装包、同名 `.sha256` 校验文件和 `.manifest.json` 构建清单，并归档为 Actions artifacts（14 天）。这些 Artifacts 仅供验收，不是应用内更新源；正式发布时须将同批文件作为 GitHub Release assets，保证名称唯一。工作流不创建 Tag 或 GitHub Release。

| 目标 | 构建环境 | 候选文件 |
| --- | --- | --- |
| Windows x64 | windows-2025 | `Qingluan-<version>-x64-setup.exe` |
| macOS Apple Silicon | macos-26 | `Qingluan-<version>-macos-arm64.dmg` |
| macOS Intel x86_64 | macos-26-intel | `Qingluan-<version>-macos-x64.dmg` |
| Linux x64 | ubuntu-24.04 | `Qingluan-<version>-linux-x64.tar.gz` |

macOS 使用单架构原生构建，核验 app 与 Node 架构，并验证 DMG 可挂载及包内 Node 可执行。CI 同时核验生成的 macOS 应用 `FLTEnableImpeller` 的布尔类型和值：Apple Silicon 为 true，Intel 为 false，以规避已发现的 Intel 启动卡死。配置核验不能代替旧显卡实机启动复验。Windows 使用官方固定版本及 SHA-256 的 Inno Setup 7.1.1 编译安装器。Linux 归档完整 bundle。首次 Intel 支持以实际通过 CI 及安装验收为准。候选的清单记录完整 SHA、版本、目标、文件大小、SHA-256、Node 版本、运行 ID 和尝试次数；原生构建编号暂沿用 1，不作为唯一构建 ID。仍需补齐第三方分发许可、实际安装与升级、签名及兼容性检查。未获分发授权前不运行正式候选归档或公开发布。

1. 用户确定发布范围与目标版本，从最新已验证 main 建立发布 PR，更新 VERSION、派生值及 CHANGELOG。
2. PR 人工审查，完成综合验收并固定源码 Commit。所有目标平台从同一 Commit 构建。
3. 使用对应锁定工具链生成安装或可迁移包；核对完整版本、原生版本、包内 Runtime、安装启动升级和退出。实际签名和系统兼容性按发布范围验收，生成 SHA-256 和构建清单。
4. 经用户明确授权后，从已验收 Commit 创建不可变 `v<version>` Tag，使用已验收的同批产物创建 GitHub Release；Alpha/Beta/RC 标记为预发布。禁止重建未经验证的产物替代已验收产物，禁止移动已发布 Tag 或覆盖发布文件。
5. 确认远端 Tag、Release、产物与 CHANGELOG 对应；后续修复进入下一版本。

产物命名含完整产品版本、平台和架构。应用内更新第一阶段直接读取公开 GitHub Releases API，不使用 Actions Artifacts；Alpha/预览版本默认接收预发布及正式版，稳定版只接收正式版。按 SemVer 选择高于当前版本的发布，匹配当前操作系统与 CPU 架构，后台下载安装包并要求同名 `.sha256` 侧车文件，校验 SHA-256 后保存到应用缓存。每个 Release 必须同时上传四架构安装包、各自的 `.sha256` 和 `.manifest.json`，名称不得重复。当前实现只负责检查、下载和完整性校验，尚不替换应用或自动安装；安装、退出与重启另行验收。发布审批与版本准备审批分离，维护者核对四份候选清单属于同一版本、同一 Commit、同一成功的候选运行，并使用原始产物发布，不重新构建。

## 更新与兼容性

未来 Stable 渠道只接收正式版，Preview 接收预发布及正式版，Development 用于内部测试，不混用。按 SemVer 判断升级，不能以时间、字符串排序或构建元数据代替产品版本优先级。版本回退前必须核对数据迁移及用户数据兼容性；同版本不得替换已交付产物。安装包保持应用标识与用户数据位置不变。

Windows 安装器使用同一 AppId 支持当前用户和全用户模式；默认由普通用户安装，机器级安装需 UAC 授权。覆盖更新保留安装范围与目录，不擅自切换权限；安装器不启动应用。用户如需切换范围，先卸载原安装，个人数据保留。不得通过跨账户提权枚举或清理其他用户的个人安装。正式更新流程需由运行中的普通权限 Client 正常停止并退出 Runtime，验证下载完整性后调用匹配安装范围的安装器，避免静默终止活跃任务或以管理员权限重启 Agent。详见[客户端构建说明](../apps/client/README.md#windows-安装程序)。

初次迁移前没有 GitHub Release 或远端 Tag，但曾用 1.0.0/1.0.1 数字版本进行本机安装测试。已有开发安装的降级覆盖与数据保护需要实际验证，不能仅凭未公开发布推断已兼容。
