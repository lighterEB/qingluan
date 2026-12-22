# 青鸾桌面客户端

Flutter 原生桌面客户端，按功能组织聊天、会话、检视器与设置；启动页自动拉起内置 Runtime，通过本地 HTTP / WebSocket 建立连接；首次连通后预载工作区和会话列表再进入工作台；启动或列表加载失败可在原页重试。仓库包含 macOS、Windows 与 Linux 桌面工程。Windows x64 与 Linux x64 已验证原生构建、启动与退出；Linux 的窗口验证使用 Ubuntu 24.04 WSL2 虚拟显示环境。实机交互仍有待验收项。

产品版本由仓库根目录 VERSION 决定；`pubspec.yaml` 仅保留派生数字版本及本地默认构建编号。构建前可在根目录执行 `node scripts/version.mjs --check` 检查一致性。完整版本显示于应用设置和诊断，版本规则见[发布规范](../../docs/release-management.md)。

快速导航：[前置环境](#前置环境) · [macOS](#macos-开发) · [Linux](#linux-开发与构建x64) · [Windows](#windows-开发与构建) · [Windows 安装程序](#windows-安装程序) · [验证与测试](#验证)

## 前置环境

- Flutter `3.50.1`（Dart `3.14.0`）
- Node.js `26.13.1`（根目录 `mise.toml` 锁定，可配合 `mise install` 或自行安装完整官方 Node 发行版）
- 对应平台的桌面原生构建工具链（Xcode / Visual Studio C++ / Linux GTK 3）

从源码克隆仓库后按下方对应平台步骤构建：

```bash
git clone https://github.com/lighterEB/qingluan.git
cd qingluan
```

## macOS 开发

准备 Flutter 3.50.1、Dart 3.14.0、Xcode 和 mise。在仓库根目录安装并构建运行时。

```sh
mise install
mise exec -- npm --prefix apps/runtime ci
mise exec -- npm --prefix apps/runtime run build
```

进入 `apps/client` 启动调试版。

```sh
flutter pub get
flutter run -d macos
```

## macOS Release

安装 Runtime 依赖后，在 `apps/client` 执行 `flutter build macos --release`。产物为 `build/macos/Build/Products/Release/qingluan.app`，最低系统版本为 macOS 13.5。构建需要获取与主程序架构对应的官方 Node.js 归档并校验 SHA-256，已校验的二进制会保存在本地构建缓存。发布包同时携带构建工具链对应版本的 npm。

首发分别提供 Apple Silicon 和 Intel 的单架构 DMG，不以通用二进制代替 Intel 实测。对应原生机器上，使用 `FLUTTER_XCODE_ARCHS=arm64` 或 `FLUTTER_XCODE_ARCHS=x86_64`，同时排除另一架构；在 Intel 上使用 Flutter 的 x64 SDK。CI 核验主程序、包内 Node 的 Mach-O 架构及实际执行的 `process.arch`。从根目录运行 `bash scripts/package-unix-release.sh macos-arm64` 或 `macos-x64` 可生成对应候选 DMG；`linux-x64` 生成 Linux 可运行目录压缩包。当前候选未进行 Developer ID 分发签名和 notarization，发布前须验证目标系统安装、启动和权限提示。

渲染后端按目标架构在 Xcode 构建期选择：`arm64` 单架构启用 Impeller，`x86_64` 单架构关闭 Impeller，回退到 Skia 的 Metal 后端（不是 CPU 软件渲染）。`Runner/Configs/AppInfo.xcconfig` 根据 `ARCHS` 选择 `Info.plist` 或 `Info-Intel.plist`，两份 plist 只在布尔型 `FLTEnableImpeller` 值上不同，避免字符串值造成 Flutter 3.50.1 构建工具类型错误。修改其他应用元数据时保持两份 plist 同步。CI 检查实际构建的 Info.plist 的布尔类型和值；旧 Intel GPU 的真实启动和操作仍须在故障机器复验。无需用户修改安装后的应用。

## 应用内更新

Release 构建在界面首帧后自动检查一次 GitHub Releases；设置 → 关于青鸾 → 版本与更新也可手动检查。当前 Alpha 版本使用预览渠道（预发布及正式版），稳定版只接收正式版。发现新版本后自动后台下载当前平台安装包，并校验同名 `.sha256` 文件；新版本提示仅在启动就绪后的工作台展示，手动检查直接在更新页反馈。下载文件保存在系统缓存目录，可从更新页打开所在目录。发布者必须把安装包及其 `.sha256`、`.manifest.json` 一起上传为 GitHub Release assets。Actions Artifacts 不作为更新源。当前版本仅实现检查、下载和完整性校验，不会自动替换应用或安装；安装与重启流程仍待独立开发和验收。

## Linux 开发与构建（x64）

使用 Ubuntu 24.04 x64 构建；按项目锁定 Flutter 与 Node.js（完整官方 Node 发行目录含配套 npm），准备 Linux 原生开发依赖：

```bash
sudo apt-get install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev
cd apps/runtime
npm ci
npm run build
cd ../client
flutter pub get --enforce-lockfile
flutter run -d linux
flutter build linux --release --no-pub
```

Release 产物为 `apps/client/build/linux/x64/release/bundle/`。整目录可复制至仓库外启动 `./qingluan`，不能只复制可执行文件；CMake 调用 `scripts/bundle-linux-runtime.sh` 编译 Runtime 并打包锁定版本的 Node、生产依赖、npm/npx 与许可文件。构建时可设置 `QINGLUAN_NODE_PATH` 指向完整 Node 发行版中的 node；运行时优先选用包内二进制并将其目录置于 PATH 前部。Debug 沿用开发环境的 Node 和 Runtime。目标系统需具备兼容的 GTK 3 与系统图形库；Git 来源安装使用系统 Git。Linux 用户数据默认位于 `${XDG_DATA_HOME:-$HOME/.local/share}/qingluan`。本轮不提供系统安装程序、桌面菜单注册或其他发行版兼容承诺。

原生窗口冒烟需 Xvfb、Openbox、wmctrl 与 x11-utils，执行：

```bash
xvfb-run -a -s '-screen 0 1600x1000x24' bash ../../scripts/smoke-linux-desktop.sh build/linux/x64/release/bundle
```

在 `apps/client` 执行上述命令。脚本使用临时数据和 Flutter 软件渲染，核对最小窗口尺寸、包内 Node 自动启动，以及普通关窗的客户端退出码和 Runtime 子进程退出。此测试不改变发布包的默认渲染，也不代替 OpenGL、Wayland、实机视觉和输入交互验收。

## Windows 开发与构建

准备 Flutter 3.50.1、mise 和 [Visual Studio 的 C++ 桌面开发工具链](https://docs.flutter.dev/platform-integration/windows/setup)（包括 MSVC、CMake 和 Windows SDK）。在 Windows 设置中启用开发人员模式，允许 Flutter 为插件创建符号链接。用 `flutter doctor -v` 确认 Visual Studio 检查通过。

在仓库根目录执行：

```powershell
mise install
mise exec -- npm --prefix apps/runtime ci
mise exec -- npm --prefix apps/runtime run build
cd apps/client
flutter pub get --enforce-lockfile
mise exec -- flutter run -d windows
```

Release 构建在 `apps/client` 执行：

```powershell
mise exec -- flutter build windows --release
```

x64 产物位于 `build/windows/x64/runner/Release/`。直接运行该目录下的 `qingluan.exe`；若使用快捷方式，请确认它指向新构建的产物而不是旧版本或 Debug 目录。分发时须保留整个目录，不能只复制 `qingluan.exe`。构建会校验目标架构的官方 Node.js 归档，并将 `node.exe`、`npm.cmd`、`node_modules/npm/`、`runtime/`（包含编译产物和生产依赖）、Flutter 数据和所需 DLL 放在应用目录。Windows 发布构建复用锁定版本 Pi SDK 随附的合并入口，以减少首次启动打开的文件数；不改动源码目录的依赖。不需要用户另装 Node.js、npm 或 Pi；Git 来源需要可用的系统 Git。首次构建需要下载归档。安装程序见下节；签名和干净系统上的启动验证尚未完成。

Windows 标题栏跟随青鸾实际生效的深浅主题（含跟随系统），由 Flutter 平台通道调用 Windows DWM 接口；保留原生窗口按钮及系统窗口行为。未通过自绘标题栏模拟系统控件。

### 排查 Windows 启动慢

在 `apps/client` 用 PowerShell 执行以下命令，并等到应用显示连接成功。排查时只需提供日志中以 `client.startup` 和 `runtime.startup` 开头的计时行。

```powershell
$env:QINGLUAN_STARTUP_TRACE = '1'
Start-Process .\build\windows\x64\runner\Release\qingluan.exe `
  -RedirectStandardError "$env:TEMP\qingluan-startup.log"
Remove-Item Env:QINGLUAN_STARTUP_TRACE
```

## Windows 安装程序

先构建 Release，再在仓库根目录执行：

```powershell
powershell -ExecutionPolicy Bypass -File scripts/build-windows-installer.ps1
```

需要 Inno Setup 7（`scoop install extras/inno-setup`）。产物位于 `apps/client/build/windows/installer/Qingluan-<version>-x64-setup.exe`，完整版本取自根目录 VERSION。安装包尚未签名，Windows SmartScreen 会提示。不得单独覆盖安装包版本；验证不同版本升级时须构建对应版本的真实 Client 和 Runtime。

首次安装可选择「仅为我安装」（默认，无需管理员权限，默认目录 `%LOCALAPPDATA%\Programs\Qingluan`）或「为所有用户安装」（需管理员授权，默认目录 `%ProgramFiles%\Qingluan`）。开始菜单与可选桌面快捷方式随安装范围创建。覆盖升级沿用原安装范围和目录；先正常退出青鸾再运行新安装包，无须卸载旧版。命令行部署支持 Inno Setup 的 `/CURRENTUSER` 和 `/ALLUSERS`，不得在更新时擅自改变范围。检测到另一范围已有安装时拒绝继续；如需主动切换，先卸载原安装，再选择新范围。在使用另一管理员账户提权的环境中，应先由原用户确认并处理其个人安装；安装器不枚举或删除其他用户的安装。

两种模式下，各用户配置、凭据与会话均保存在各自的 `%APPDATA%\Qingluan`；安装和卸载不删除这些数据。安装完成后从开始菜单或桌面快捷方式启动，安装器不直接启动 Agent，避免继承管理员权限。自动更新尚未实现。

## 助手与会话

新建对话和空闲会话均可选择助手。模型与思考深度可跟随助手默认，也可单独覆盖；选择随下一条消息保存。切换助手保留会话、草稿与附件，历史回复保留生成时的助手名称。编辑助手后后续轮次采用新配置，执行中和待审批时不可切换或删除当前助手。

## 验证

在 `apps/client` 执行 `flutter analyze` 和 `flutter test`。要执行真实双进程 E2E 和 SP-10 进程基线，先构建 Runtime，并将 `QINGLUAN_NODE_PATH` 与 `QINGLUAN_SPIKE_NODE` 指向仓库锁定版本的 Node.js。验收 Windows 包内 Runtime 时，可把 `QINGLUAN_NODE_PATH` 指向产物中的 `node.exe`、`QINGLUAN_RUNTIME_ENTRY` 指向产物中的 `runtime/dist/main.js`，然后运行 `flutter test --no-pub test/runtime_e2e_test.dart`。macOS/Windows/Linux 发布目录的 E2E 同时检查包内 Node 是否能启动所携带的 npm CLI；Linux 的 Node 为 Release 目录下的 `node`，Runtime 为 `runtime/dist/main.js`。

独立走查需显式运行，不进入默认 `flutter test`：

- `flutter test --no-pub tool/visual_qa_capture_test.dart`：使用模拟会话与 API 响应渲染深浅主题对照帧，包括正式会话助手切换、继承菜单及草稿保留。尺寸、图标及系统字体配置见[设计 QA 清单](../../docs/handoff/design-qa-checklist.md#可重复的截图复验)。
- `flutter test --no-pub --concurrency=1 tool/runtime_workbench_test.dart`：设定 `QINGLUAN_NODE_PATH`、`QINGLUAN_RUNTIME_ENTRY` 和指向新空目录的 `PI_CODING_AGENT_DIR`。使用临时工作区、真实 Flutter 工作台、Node/Pi、HTTP/WS 和 Git，仅用回环 SSE 模拟模型。覆盖新建、添加工作区、流式输出、审批拒绝和允许、磁盘写入、Git 统计、文件预览、切换工作区和恢复旧会话、保留草稿、续聊和停止；可用 `QINGLUAN_QA_OUTPUT_DIR` 保存各检查点。这个走查不是原生窗口或第三方模型服务商验收。

- `flutter test --no-pub tool/conversation_long_history_test.dart`：生成 1000 轮、2000 条可变高度历史及代码块，检查实际懒挂载、远距定位、流式阅读锚点、会话切换与返回最新；验证至少 90% 的列表项保持未测量，排除远距跳转时全量布局再销毁的旧问题；输出真实测试进程耗时、pump 次数、可见挂载数与 RSS。它不是原生帧率或应用内存基准，结果见开发进度。
- 专项视觉可分别执行 `tool/visual_code_capture_test.dart`、`tool/visual_tool_capture_test.dart`、`tool/visual_timeline_capture_test.dart`、`tool/visual_artifact_capture_test.dart` 和 `tool/visual_queue_capture_test.dart`；`tool/visual_artifact_browser_test.dart` 需通过 `QINGLUAN_QA_CHROME` 指向可用 Chrome，检查真实浏览器静态预览及外部资源隔离。当前 F 综合验收结果见[开发进度](../../docs/progress.md)。

开发前阅读 [项目约束](../../AGENTS.md)、[架构与技术栈](../../docs/architecture.md)、[产品设计规范](../../docs/design.md) 与[开发进度](../../docs/progress.md)。桌面交互以现行产品设计规范为准。[v5.9 HTML 原型](../../docs/prototypes/qingluan-v5-draft.html)仅用于追溯历史设计，不用于正式 Flutter 渲染。

## 已实现功能与交互说明

设置 → 模型服务商管理连接配置和模型目录，宽窗并排显示目录与详情，窄窗逐级进入。设置 → 模型只列出已添加模型，提供跨服务商筛选、规格详情、默认模型与离散思考档位。配置内置服务商后点击「添加模型」按需选择；停用后可重新启用，移除后可从目录重新添加。模型上限可选预设或输入精确数值。新增自定义服务商时可独立选择 OpenAI 或 Anthropic 模型目录协议，发现模型后确认上下文与输出上限并按需导入；也可手动注册。已保存端点支持手动刷新，保留已确认能力及启停；目录缺失项标记不可用，恢复后按原配置使用。模型编辑支持手动能力、Pi 目录参考、思考档位与适用协议的高级兼容字段。模型验证须用户确认，执行短文本请求，不创建会话或证明所有能力可用。

### 扩展资源管理

在设置 → 扩展中选择 npm（可带版本）、Git（可带标签或引用）或本地目录安装包，也可导入独立技能 Markdown 文件和扩展 .ts/.js 文件。资源搜索和作用域筛选使用实际目录；配置开关与本次目录检查的加载状态分开显示，失败可查看诊断。独立文件移除引用不删除源文件，并清理相关助手技能选择。工作区级安装、卸载及启停需先信任该工作区。展开扩展包可查看来源、配置范围、实际清单版本、包内技能和扩展、关联助手。安装及卸载需相关任务空闲，操作后相关会话按需重建；启停保存配置后可重载。卸载清理所选作用域的助手技能引用，不删除本地导入源或会话历史。外部包可执行代码，请确认来源可信；不是系统沙箱。npm/Git 网络安装回归使用临时回环注册表和 Git HTTP 仓库，详见 `apps/runtime/test/package-management.test.ts`。真实第三方来源的网络与认证取决于本机环境。
### 全局命令面板与快捷键

工作台顶栏及设置导航底部的命令按钮或 Cmd+K（macOS）/ Ctrl+K（Windows、Linux）打开命令面板；按会话标题、工作区、常用操作搜索，不包含归档会话，也不代替输入区的 Pi `/` 菜单。上下键选择，Enter 执行，Esc 关闭。设置 → 快捷键可重新录制新建对话、搜索和侧栏切换，检测重复及保留的系统/文本编辑键，恢复默认；与外观偏好一起保存到本地 `appearance.json`，不新增 Runtime 接口。Cmd/Ctrl+, 打开设置或聚焦设置搜索。原生系统快捷键冲突与输入法仍需实机验收。
### 会话内查找

当前会话顶栏搜索按钮或 Cmd+F（macOS）/ Ctrl+F（Windows、Linux）打开查找栏。按消息匹配不区分大小写的字面关键词，包含用户展示正文及助手 Markdown 源文本，不搜索思考过程、工具参数、附件或其他会话。每条命中消息计一次，摘要高亮首个命中词，前后按钮或 Enter / Shift+Enter 循环定位，Esc 关闭并恢复焦点。使用懒加载的时间线，不另建全文索引；切换会话清理查询。原生键盘与极长会话性能仍需实机验证。
### 数据管理与诊断

设置 → 偏好设置可调整新建对话位置、默认助手、发送按键、后续消息行为、默认审批、思考摘要、工具折叠、自动跟随、顶栏用量和自动压缩。外观页可预览主题，调整代码字号、自动换行、时间和轮次导航尺。执行中默认发送普通文字后再逐条选择引导或排队；也可显式改为直接引导或排队。待选文字仅在本次运行中保留，任务结束后可放回草稿。网络与运行提供重试、缓存预热、传输与代理设置。

设置 → 数据管理展示会话总数、归档数量与未发送草稿数；查看归档可进入历史会话，清空归档须确认，只删除确认时选定且 Runtime 仍确认归档的会话及其草稿和本地缓存，不删除工作区文件、其他会话或独立分叉。逐项清理，成功与未清理数量分别反馈；断连或离开页面时不继续发起新的删除请求。

设置 → 关于青鸾 → 状态与诊断 → 复制脱敏诊断摘要：重新查询实际任务数与可用模型数，无法查询时明确为 unknown；预览后确认才复制至本机剪贴板。仅输出版本、平台、连接状态、本地运行模式和计数，不复制凭据、端点地址、端口、PID、路径、原始错误、日志、会话或模型名称。不自动上传。原生剪贴板仍待实机复验。
### 添加工作区

侧栏或新建对话的工作区菜单打开「添加工作区」，点击「选择目录」调用系统目录选择器，也可手动输入目录路径。取消选择或选择器不可用时保留输入；确认添加后仍由 Runtime 校验目录。新建对话添加成功后自动选择该工作区，保留原草稿。
### 4B 收口行为

工作区包含关联会话（含归档）时不允许移除；旧版本遗留的孤立会话与缺失目录会话可读历史，不能继续原目录执行，恢复时可直接添加目标工作区并创建延续会话。模型设置支持自定义模型参数编辑，服务商和 ID 固定，删除需确认。上下文检视器显示 Pi 历史累计输入、输出、缓存读写 Token 和 USD 费用参考，计价不完整时明确未知；只读历史仍可显示累计统计。
