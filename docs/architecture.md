# 架构与技术栈规范

## 产品与范围

青鸾（Qingluan）是以 DaWaltz 产品经验为参考、独立实现的开源 AI Agent 应用，以 Pi 为内置内核，而非连接外部 Pi 服务的图形客户端。采用 MIT License 公开源码（当前处于 Alpha 阶段，正式安装包尚未发布）。只复用有权公开的设计和代码，不引入泄漏或未获授权的第三方源码。

当前本地桌面目标平台：macOS、Windows、Linux。桌面端是可独立安装和运行的完整青鸾应用。Android、iOS 移动端及多设备远程访问延期，不纳入当前开发、构建、分发与验收；后续根据实际需求重新确定范围。应用主体界面不使用 Electron、WebView 或嵌入浏览器。

## 固定技术栈

保持核心技术栈稳定；变更前须说明理由并获得明确批准。具体依赖版本及 SDK 补丁在首次初始化并完成兼容验证后通过版本文件和锁文件锁定；安全补丁经过验证后可更新。

| 层级 | 选型与当前锁定基线 |
| --- | --- |
| 客户端 | Flutter 3.50.1 Stable / Dart 3.14.0 |
| 对话时间线 | `super_sliver_list_fork` 0.5.1（MIT，`super_sliver_list` 分支，适配 Flutter 3.50）；保留 Flutter `CustomScrollView` / `ScrollController`，按索引懒布局可变高度行，跳转后以实际布局和消息 ID 校验。原生 `SliverList` 千轮跨距跳转实测存在全量中间布局代价，故引入此单一客户端依赖；无新增平台插件或 Runtime 协议。 |
| 对话富文本 | `flutter_markdown_plus` 1.0.12（社区维护）、`markdown`（^7.3.0，锁文件 7.3.1）；代码块采用纯 Dart `re_highlight` 0.0.3（MIT、Highlight.js 语法规则），不使用 WebView 或代码编辑器；网页链接由 `url_launcher`（^6.3.2，锁文件 6.3.3）打开 |
| HTML 静态产物 | `html` 0.15.7 解析、`flutter_widget_from_html_core` 0.17.2 原生 Widget 渲染；仅允许静态显示标签与受限行内样式。浏览器预览由 Client 独立短时回环 HTTP 服务提供清理后的快照、内联样式表及限制性 CSP；不使用 WebView，不接入 Runtime HTTP 路由。 |
| UI | Material Design 3、官方 `material_ui` 包（^1.1.0，锁文件 1.11.1） |
| 图标 | I4 混合体系：官方 `flutter_svg`（^2.5.1）渲染 7 个核心 SVG；`lucide_icons_flutter`（^4.0.5，MIT，IconData）承载全部通用图标，锁文件已同步 |
| 文件与剪贴板 | `desktop_drop`（^0.8.4）、`file_selector`（^1.1.0）、`pasteboard`（^0.6.2） |
| 状态 | `flutter_riverpod`（^3.5.0） |
| 路由 | `go_router`（^18.1.4） |
| 通信 | `http`（^1.6.0）、`web_socket_channel`（^3.0.3） |
| 国际化基础设施 | Flutter gen-l10n / ARB（默认简体中文，不提前扩充语言） |
| 客户端检查与测试 | `flutter_lints`、`flutter_test`（含真实 Dart ↔ Node 双进程用例） |
| Runtime | Node.js 26 LTS（26.13.1）、TypeScript 6.0.3（兼容 `typescript-eslint@8.74.0`）、ESM |
| HTTP 与 WS | Fastify 5.12.8、`@fastify/websocket` 11.3.7 |
| 请求校验 | Fastify JSON Schema / Ajv |
| Agent | `@earendil-works/pi-coding-agent` 1.10.0 官方 SDK（同版本显式声明直接导入的 `@earendil-works/pi-agent-core`、`@earendil-works/pi-ai` 及 `@earendil-works/pi-mcp`） |
| 数据库 | SQLite、`node:sqlite`（`DatabaseSync`）、参数化原生 SQL |
| 日志 | Fastify / Pino |
| Runtime 检查与测试 | ESLint 10.15.0 + `typescript-eslint` 8.74.0、Prettier 3.10.1、`node:test`、`node:assert/strict` |
| 工具链 | mise（Node 版本）、Flutter CLI、npm、pub、Git |

Node.js 26.13.1 在 mise 配置与 Runtime 包元数据中锁定。TypeScript 6.0.3 符合 `typescript-eslint@8.74.0` 的版本约束。macOS Release 包最低系统版本为 13.5，并按主程序架构嵌入同版 Node.js 与生产 Runtime。Windows 的 CMake 安装步骤在 Profile／Release 目录中放置目标架构的官方 `node.exe`、生产 Runtime 和桌面依赖；仅在发布暂存目录让 Pi SDK 的包根入口指向同版本随附的合并产物，减少冷启动时触发实时扫描的文件。开发态、macOS 及 Linux 不改写 Pi 依赖，Runtime 仍由 `tsc` 编译。Linux 使用 Flutter GTK runner，CMake 在 Profile／Release 的可迁移 bundle 中放置与目标架构一致的锁定 Node.js、配套 npm/npx、生产 Runtime、Flutter 库、图标与许可文件。Ubuntu 24.04 x64 WSL2 原生构建、包内双进程、仓库外带空格目录启动及虚拟显示环境正常关窗已通过；不要求用户安装 Node/Pi，不宣称所有发行版兼容。Windows x64 已验证整包在本机脱离仓库启动，并使用 Inno Setup 生成按用户安装程序（`%LOCALAPPDATA%\Programs\Qingluan`），安装、覆盖升级和卸载保留 `%APPDATA%\Qingluan` 用户数据已在本机验证。签名、干净系统测试和 ARM64 实机验证待完成。各阶段的验证范围和待验收项见[开发进度](progress.md)。

macOS 单架构构建在引擎初始化前通过 `FLTEnableImpeller` 选择渲染后端：Intel 使用 Skia（Metal），Apple Silicon 使用 Impeller。该构建期配置规避用户实测的旧 Intel Mac 着色器编译卡死，不引入运行时 GPU 探测、额外渲染进程或业务协议变更；仍使用锁定 Flutter 版本。

Windows 安装器沿用同一 AppId，提供仅当前用户与全用户安装范围；应用文件分别位于用户程序目录或 Program Files，Runtime、客户端与各用户数据的边界不变。安装范围选择、覆盖更新与卸载行为见[版本管理与发布规范](release-management.md#更新与兼容性)，实际验收见[开发进度](progress.md)。

默认不引入 Electron、WebView、NestJS、ORM、Redis、消息队列、Kubernetes、LangChain/LangGraph、Nx/Turborepo 或额外业务语言。只有真实需求与测量或明确技术依据才能推动新增技术，核心技术变更须经批准。

## 运行架构

采用产品一体化、进程分离式架构：Flutter 客户端 + 青鸾内置 Runtime（模块化单体）+ Pi SDK。进程隔离服务于跨语言集成及生命周期管理，不等于将产品拆成需分别部署的客户端和后端服务，也不为实现单进程而嵌入 Node.js 到 Flutter Engine。

```mermaid
flowchart TB
    subgraph Qingluan["青鸾桌面应用（统一安装、配置、升级）"]
        subgraph Client["进程 A：Flutter / Dart"]
            UI["原生界面"]
            PM["Runtime 生命周期管理"]
        end
        subgraph Runtime["进程 B：Node.js / TypeScript"]
            API["Fastify / WebSocket"]
            Biz["青鸾业务模块"]
            Pi["Pi SDK"]
            DB["SQLite"]
            API --> Biz
            Biz --> Pi
            Biz --> DB
        end
        UI <-->|HTTP / WebSocket| API
        PM -->|启动、状态检查、关闭| API
    end
    Pi --> Models["模型服务"]
    Pi --> Workspace["文件 / Shell / Git"]
```

### 产品形态与运行模式

- 桌面本地模式：青鸾先显示启动页并自动启动、通过 loopback HTTP / WebSocket 连接自身内置 Runtime，连接成功并载入工作区与会话列表后进入本地工作台；使用本机工作区。不要求用户自行安装或配置 Node.js、Pi CLI、独立 Agent 服务、本地服务地址或端口。
- 安装与升级：桌面端统一安装包分发客户端、对应平台的 Node.js 运行环境、配套 npm、编译后的 Runtime 及其必要依赖。客户端和 Runtime 作为同一版本发布与升级；Pi SDK 随 Runtime 集成，不由用户单独维护。
- 应用内更新：Client 直接访问公开 GitHub Releases API，不经过 Runtime；按当前版本的预发布属性选择预览或正式渠道，使用 SemVer 比较版本并匹配当前操作系统/CPU 架构。新版本在后台下载，使用同名 SHA-256 侧车文件验证后保存在应用缓存；当前阶段不退出应用、不替换安装目录、不自动安装。

- 当前不提供远程监听、配对、远程管理界面或移动端客户端。候选方向见[路线图](roadmap.md)。
- 仅实现本地业务协议，不为后续远程访问增加抽象或接口。多 Agent 协作已通过 Pi 原生同进程内存 `AgentSession` 与并行 `delegate` 工具（`SubagentOrchestrator`）在既有 Runtime 进程内直接实现，受最大嵌套深度 2、单会话并发上限 4、角色并发/费用约束及统一父级审批门控；仍禁止引入外部 Pi CLI 包装、TUI 输出解析、第三方多 Agent 编排/适配框架（如 LangChain/LangGraph）或额外进程桥接框架。

Client 与 Runtime 共享根目录 VERSION 派生的产品版本，原生数字版本由 Flutter 构建参数提供。Pi SDK、私有 npm 包及协议各自独立演进；具体版本与发布规则见[版本管理规范](release-management.md)。

### 进程职责与生命周期

| 组件 | 职责 |
| --- | --- |
| Client（Flutter / Dart） | 原生 UI、交互、客户端状态、消息渲染、工作区和 Git 检视、审批交互；桌面端负责启动、连接、观察及管理内置 Runtime 进程 |
| Runtime（Node.js / TypeScript） | API、连接管理、项目与会话索引、Pi 会话生命周期、事件转发、业务持久化、设置及凭据管理 |
| Pi SDK（Runtime 进程内部依赖） | 模型调用、Agent Loop、上下文管理、压缩、工具执行、原生会话、分支、Skills、Extensions 与原生资源管理；审批等按实际需求扩展，MCP、Codemode 与 Tool Search 由 Runtime 按配置显式加载 |

桌面客户端负责自动启动 Runtime、确认其就绪、建立本地连接及管理进程退出；使用 Dart 和平台已有的进程能力，按实际需要实现启动参数与连接凭据交接。Runtime 异常时反馈真实状态，提供必要的恢复操作，不以假数据冒充正常运行。关闭窗口、客户端断连、主动停止 Agent 任务和应用退出不是同一事件；不得因 UI 销毁或网络中断而误停 Agent。Runtime 通过 Client 持有的专用子进程管道感知 Client 被强制结束，并自行清理退出。正常退出和重启前核对活跃任务，必要时由用户确认停止；应用退出后不保留后台任务，不引入守护进程。具体交互见[产品设计](design.md)，连接与关闭流程见[通信协议](protocol.md)。

Client 按会话归并 WebSocket 事件与 HTTP 当前状态。重连后重新读取会话列表及当前会话详情；忽略旧连接的详情和同会话较早请求的结果。详情快照用于清理断连期间已处理的审批，同时保留等待快照时收到且未解决的新审批事件。停止操作经现有 API 交由 Runtime 处理，客户端不根据点击或 HTTP 返回自行声明已停止。检视器的文件数据绑定当前工作区，Git 本轮变更和上下文绑定当前会话；切换后不应用上一目标的迟到结果。`session.activity` 是实时展示信息，不新增持久化；断连清除过期阶段、重试和压缩提示，重连以真实会话/工具状态和新事件恢复。客户端已查看终态提示归位不修改 Runtime 的会话状态。

Pi 原生历史是 Agent 会话的事实来源；SQLite 保存项目、应用设置、会话索引及其他青鸾自身业务数据，不复制一份完整 Pi 会话历史。客户端采用统一会话模型，工作区可选，未绑定工作区的会话在桌面界面中称为「自由对话」。首条提交前的临时草稿由 Client 管理；自由对话显式「在工作区中继续」时由 Runtime 负责会话历史延续及工作目录绑定，只有成功后更新索引并建立目标会话。具体 Pi SDK 能力及迁移方案已通过预研验证方向，正式索引契约待实现验收。凭据由 Runtime 管理，不暴露给客户端、日志或普通导出。UI 不直接执行 Agent 或访问 Runtime 数据库。

[SP-03](archive/research/spikes/pi-sdk.md#sp-03-会话持久化并发与运行时切换)已在本机模拟模型上验证原生 JSONL 的延迟创建、同进程释放重建后恢复与独立会话并发隔离。一个 SDK AgentSessionRuntime 只拥有一个当前会话，原生替换先停止并释放旧会话；产品 UI 的切换不能直接触发原生替换。独立活动会话由同一青鸾 Runtime 进程管理，按实际需要复用 SDK 对象并订阅事件，不为每个会话建立独立进程、重复 Agent Loop 或额外调度系统。应用异常重启、跨 cwd 迁移和工具并发仍待验证。

[SP-04](archive/research/spikes/pi-sdk.md#sp-04-会话分支与工作目录)已验证跨 cwd 的原生 forkFrom 复制完整持久化历史且默认建立新身份、目标目录和父会话关系；原生 at Fork/Clone 只复制选定路径。临时 cwdOverride 不修改历史 header；纯树导航叶子不持久。产品迁移推荐以目标新会话延续，不手工改写 JSONL、不移动文件、不自动删除源会话；青鸾索引与草稿联动已有 Runtime 及 Client 回归；目录缺失与旧孤立工作区会话禁止恢复执行，仅允许基于原历史创建新的目标工作区会话；有关联历史的工作区禁止移除。当前交互见[产品设计规范](design.md)。



助手为青鸾的可复用业务配置，由 Runtime 管理，与 Pi 会话及 Agent 执行过程分离；不为每个助手启动独立进程或建立独立内核。有效模型、思考深度、提示词和技能由 Runtime 在接受消息时解析，按实际 Pi SDK 能力应用于本轮执行；SQLite 保存当前助手绑定、最近执行模型/思考深度和独立的会话显式覆盖（迁移 v5）。Runtime Registry 在空闲会话配置不一致时释放旧 Pi 会话并从原 JSONL 恢复同一 ID；执行中保留已加载的配置，不引入额外进程或调度器。Pi 自定义条目 `qingluan:turn-assistant` 保存轮次助手 ID 与名称，不复制完整 Pi 历史。

扩展管理优先复用 Pi 原生资源发现、包来源、范围配置、筛选和加载机制；Runtime 负责授权、实际操作、结果回执及助手资源引用协调，不重复维护包管理器。外部扩展可能以 Runtime 进程权限执行代码，不能将配置范围等同于操作系统沙箱。通过 Pi SDK 实现 npm/Git/本地目录包安装、包内筛选、范围隔离及卸载；工作区配置变更需要显式信任，相关包变更在任务空闲时串行执行，清理空闲运行时以便下一次使用按需重建。助手技能存储区分 null（全部可用技能）与显式列表（含空列表）；迁移 v6 保留旧空列表的全部技能语义。卸载按来源和作用域清理精确引用，不删除本地导入源。复用 SettingsManager 的用户/项目技能与扩展路径配置管理独立文件引用；实际目录检查和配置启用独立，Client 接收资源重载事件刷新相关目录和助手候选。自由对话允许用户级扩展，禁用的内置扩展及项目可信边界不变。macOS/Windows/Linux 包内携带 npm，Git 使用系统 Git。

Runtime 管理用户及可信项目的 MCP 配置，区分单次连通性测试和会话内工具加载。提示词模板按来源与信任范围发现，执行时按参数展开；不将模板视为权限授权。具体配置、重载和错误边界见[通信协议](protocol.md)。

模型服务商与模型管理优先复用 Pi 原生认证、模型目录、兼容服务商配置及模型能力信息。Runtime 管理凭据、连接检查、独立的模型目录查询和刷新、Pi 模型注册与短文本推理验证；以服务商和模型 ID 确定实际模型，在接受消息时解析有效配置。Client 按分组目录与服务商详情组织模型设置，使用[随包品牌图标](../apps/client/assets/brands/README.md)，不在客户端持久化真实密钥。目录协议与推理协议分离，Runtime 按模型解析目录中的上限与能力，刷新不覆盖已确认能力或启停状态；未知能力须明确配置，可选择唯一匹配的 Pi 目录参考。自定义模型编辑以服务商/模型 ID 为不可变键，由 Runtime 校验忙碌状态并更新参数。会话、助手与应用配置按优先级选择思考深度，不支持的档位按 Pi 实际能力回退。系统凭据安全存储、OAuth 刷新及外部服务兼容性仍需后续验收，不重复维护 Pi 完整模型目录。

内置模型目录和用户已添加的模型分开管理。`app_settings.managed_builtin_models` 保存内置模型键，不复制 Pi 模型定义。新建库从空集合开始；旧库缺少该键时，在 Pi 目录加载后一次性保留已配置服务商的现有内置目录和可匹配的既有引用（固定默认、停用记录、助手、会话及会话覆盖），以后不随目录扩大。自定义模型沿用已有配置。旧客户端不识别这一设置，回退时不会执行新的添加限制。

## 目录与职责

使用简单 Monorepo，不引入构建编排框架。以下是目标结构，按需求逐步创建，不提前生成空文件和空模块。

```text
qingluan/
  apps/
    client/             # Flutter 工程
      lib/
      test/
      pubspec.yaml
    runtime/            # 青鸾内置 Node.js / TypeScript 运行时
      src/
      test/
      spikes/
      package.json
      tsconfig.json
  assets/              # 品牌标识、图标、设计资料及动画资产（按实际收录）
  docs/
  scripts/
  .github/
  AGENTS.md
  LICENSE
  mise.toml
  README.md
```

### Client：按功能组织（Feature-first）

```text
lib/
  main.dart
  app/                  # 应用装配、启动页、路由、全局组件主题、弹窗布局、受控选择器、Windows 原生标题栏主题同步、颜色扩展、设计令牌与 I4 图标入口
  core/
    app_version.dart    # 从根目录 VERSION 派生的完整产品版本，启动时传给 Runtime
    runtime/            # 进程启动与路径解析、HTTP/WS 客户端、连接状态与事件路由
    storage/            # 本地外观与桌面快捷键偏好存储
  features/
    chat/               # 工作台与状态横幅、新建对话发射台、对话舞台、输入区与提交/@/命令补全浮层、全局命令面板及窗口内快捷操作、消息时间线、会话内正文查找及懒加载定位、消息气泡、工具调用卡、事件归约与详情合并
    workspace/          # 工作区管理、添加对话框与可信确认横幅
    session/            # 侧栏分组与操作弹窗、会话草稿与状态管理
    inspector/          # 文件树/Git 变更/上下文检视与上下文文件预览
    settings/           # 外观、快捷键、服务商与模型及编辑弹窗、权限与工作区信任、助手与编辑弹窗、扩展与包安装弹窗、归档数据管理与脱敏诊断
  l10n/                 # app_zh.arb 与 gen-l10n 生成产物
```

### Runtime：按业务模块组织

```text
src/
  main.ts               # 子进程入口，stdout 输出 ready 握手与优雅退出
  server.ts             # Fastify + WS 装配与数据库初始化
  server-hooks.ts       # 错误映射、鉴权钩子与系统路由
  config.ts             # 环境变量、数据目录与默认路径解析
  fs-utils.ts           # 目录检查、有界文件读取与二进制探测工具
  request-schemas.ts    # 跨路由复用的可空字段 JSON Schema 定义
  agent/                # Pi SDK 集成：会话协调/执行/管理/分叉、运行时注册与事件流、审批闸门与工具风险、命令目录、附件与历史映射、上下文与助手路由
  resources/            # Pi 技能/扩展/扩展包发现、npm/Git/本地安装卸载、独立文件引用、包内筛选、加载检查、引用协调与资源重载
  workspace/            # 工作区绑定、目录验证、可信策略、请求校验与路由
  files/                # 工作区文件列表、路径越界防护与文本预览
  git/                  # 以本轮开始前的快照分组，提供工作区 Git 差异预览
  settings/             # 内置/兼容服务商配置管理、API Key 管理、连接探针、模型启停、审批策略、请求校验与设置路由
  database/             # node:sqlite 连接、迁移与 workspace/session/settings/assistant 存储
  transport/            # Bearer/Origin 鉴权、事件类型定义与 WebSocket 广播中心
```

Pi SDK 调用集中于 agent 模块，按真实职责拆分；不要创建多套 Provider/Runtime/Factory/Adapter 抽象。路由可以直接调用简单查询函数，Service、Repository、DTO、Mapper 仅在有独立职责时设置。内部调用不人为套用 HTTP、事件总线或 RPC。

## 架构与实现一致性

本文件定义已确认的技术栈、产品架构和职责。架构决策、目录、依赖、进程生命周期或运行方式发生变化时，应在同一任务中同步本文、通信规范、开发约束、README 以及其他受影响的设计和实现。不得将未经批准的实现偏离直接改写成新规范。尚未验证的打包、兼容性及运行能力明确标注；正式实现后补齐验证结果。详细同步要求见[开发与工程规范](development.md)。

## 参考资料

- [Flutter 发布信息](https://docs.flutter.dev/release/whats-new)
- [Flutter 官方架构建议](https://docs.flutter.dev/app-architecture/recommendations)
- [Flutter Material 独立包迁移](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)
- [Node.js 26.13.1 LTS](https://nodejs.org/en/blog/release/v26.13.1/)
- [Node.js SQLite API](https://nodejs.org/docs/latest-v26.x/api/sqlite.html)
- [Pi 官方 npm 包](https://www.npmjs.com/package/@earendil-works/pi-coding-agent)
- [Pi 官方仓库](https://github.com/earendil-works/pi)
