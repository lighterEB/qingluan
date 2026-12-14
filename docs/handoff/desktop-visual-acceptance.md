# 桌面视觉与核心链路复验 · 2026-12-08

**结论：可交付独立审查，尚未完成三平台发布验收。** 四尺寸深浅主题的 Flutter 渲染对照、核心 Agent 回环走查、客户端／Runtime 回归、Windows x64 Release 构建及正常关窗均已通过。Windows 原生显示与宿主输入、macOS/Linux、真实外部模型仍未验证。

> 本报告第 1–6 节为首次交付记录；2026-12-08 最终整改与独立验收结果见第 7 节和开发进度，旧截图、测试数和 Git 状态仅作历史记录。

> 2026-12-10 对话窗口精修后，新增阶段栏、消息元信息、窄窗发射台和输入补全的验收口径见 [组件规格](component-specs.md)、[QA 清单](design-qa-checklist.md) 及 [开发进度](../progress.md)。本报告继续保留原基线与实测记录，不代表新分支已完成原生验收。
基线：正式设计 [v5.9 HTML](../prototypes/qingluan-v5-draft.html)，代码 `431dc40`。渲染截图中的模型、分支、状态和用量不作为产品能力证据；核心走查只有模型响应是模拟的。

## 1. 改动及前后差异

| 区域 | 接手／复现 | 复验结果 |
| --- | --- | --- |
| 会话和发射台 | 已有圆角主面板、侧栏密度、自适应气泡等首批改动；正文与输入框的边界不齐 | 保留首批改动；正文、审批与输入同用 760px 上限，发射台 680px。发送／停止保持 32px 固定末端、返回底部 34px；窄窗工具项可换行，不挤占主操作。 |
| 首次工作区 | 输入区菜单只能选已有工作区 | 可发起添加、成功后选中新工作区，并保留原草稿与附件。 |
| 设置和字体 | 右栏内容未按原型限宽居中，窄窗模型项占宽；部分文字层级未统一继承字体栈 | 设置导航 224px、外观主体最大 860px，窄窗可访问设置与模型菜单。将系统字体栈用于整套文字样式，代码仍用等宽栈。 |
| 会话和停止 | 较早详情和失效 API 可带回旧状态，断连期间解决的审批可能残留；提交停止时界面先行宣告停止中 | 会话详情按请求与连接区分；以 Runtime 快照清理审批、保留并发新事件。停止请求可重试、同会话在途去重，以 Runtime 事件显示停止中／已停止。 |
| 检视器 | 工作区切换后仍显示上一个工作区文件正文；单行新文件因结尾换行显示 `+2`，真实 `+++`/`---` 行可能误当文件头 | 文件树和预览随工作区切换，Git 变更与上下文随会话；旧读结果不覆盖新目标。真实走查见 `e2e-note.txt (+1 / -0)`；空行、无结尾换行及补丁标记前缀有回归。 |

原型与实现不是逐像素等同。三列对照可见输入框由内缩改为与正文对齐，侧栏与正文起点基本不变；Flutter 输入框略高、阴影更明显，Markdown 列表标记样式也不同。900×600 会话截图的顶部只露出较早用户气泡的下半部，向上阅读与回到最新位置另有 Widget 操作回归。原型的「显示预览条」是演示控制，不是产品入口。顶栏和菜单未复制原型的示例分支或统计；审批保留停止和可选拒绝原因。Git 用纵向分组与只读补丁，不做编辑器式行号；文件和上下文按真实 API 内容组织。设置保留现有思考显隐与三档字号；快捷键、数据管理仍属阶段 4B-4。停止视图保留 Runtime 的英文原始诊断 `Request was aborted`，界面状态为中文「已停止」。见[验收清单](design-qa-checklist.md#专项复验记录2026-12-08)。

## 2. 文件与实现

| 范围 | 关键文件（相对仓库根目录） |
| --- | --- |
| 视觉和交互 | `apps/client/lib/app/{theme,tokens}.dart`，`features/chat/{composer,composer_actions,composer_triggers,conversation_stage,launch_pad,message_bubble,message_timeline,workbench_screen}.dart`，`features/session/sidebar.dart`，`features/settings/{appearance_pane,settings_screen}.dart`，对应中文 ARB 与生成文件。`features/` 路径位于 `apps/client/lib/`。 |
| 状态与检视 | `apps/client/lib/features/chat/{chat_provider,chat_detail_merge}.dart`，`features/session/session_provider.dart`，`features/inspector/{inspector_provider,changes_tab}.dart`，`apps/runtime/src/git/git-service.ts`。未新增协议、依赖或权限档。 |
| 可复验测试 | Client `test/chat_provider_race_test.dart`、`test/settings_and_inspector_test.dart`、`test/runtime_e2e_test.dart`、`test/workbench*`、附件及设置相关回归；Runtime `test/git-inspector.test.ts`。共用的回环上游见 `apps/client/test/support/local_model_fixture.dart`。 |
| 独立工具 | `apps/client/tool/{qa_frames,visual_qa_capture_test,runtime_workbench_test}.dart`。截图、字体加载和走查不进入默认测试集；Windows 窗口与配对用的本地辅助程序保存在证据目录，不打入应用。 |
| 规范与进度 | [架构](../architecture.md)、[产品设计](../design.md)、[设计系统](../design-system.md)、[组件规格](component-specs.md)、[功能映射](../feature-matrix.md)、[开发进度](../progress.md)、[客户端 README](../../apps/client/README.md)与验收清单。 |

完整文件清单见本地证据 `review-scope.txt`。接手前的改动另存 `intake.patch`、`intake-status.txt` 和 `intake-capture.dart.txt`；首批改动与本轮变更有重叠，不将合计差异冒称本轮从零实现。

## 3. 最终命令与结果

测试使用锁定 SDK：Flutter `3.50.1`、Dart `3.14.0`、Node.js `26.13.1`。Client 命令在 `apps/client`；Runtime 命令在 `apps/runtime`。走查与双进程测试用独立临时数据、独立 `PI_CODING_AGENT_DIR`、显式 `QINGLUAN_NODE_PATH` 与 `QINGLUAN_RUNTIME_ENTRY`；SP-10 设 `QINGLUAN_SPIKE_NODE`。复验命令和环境说明见客户端 README 与验收清单。

| 检查 | 命令 | 结果／日志（在 `apps/client/build/visual-qa/evidence/`） |
| --- | --- | --- |
| Client 格式 | `dart format --output=none --set-exit-if-changed lib test tool` | 113 文件、0 改动，`review-client-format.log` |
| Client 分析 | `flutter analyze --no-pub` | 无问题，`review-client-analyze.log` |
| Client 默认回归 | `flutter test --no-pub --concurrency=2 --reporter expanded` | **73/73**、0 跳过，含真实 Dart–Node 双进程测试；`review-client-tests.log` |
| 渲染对照 | `flutter test --no-pub --concurrency=1 --reporter expanded tool/visual_qa_capture_test.dart`；`python3 build/visual-qa/evidence/pair_screenshots.py` | **2/2**，38 对原图通过完整性校验，10 张分组总览；`final-client-{visual,pair}.log` |
| 工作台走查 | `flutter test --no-pub --concurrency=1 --reporter expanded tool/runtime_workbench_test.dart` | **1/1**，六帧均为 1280×800；`final-client-workbench.log` |
| Runtime | `npm run format:check`、`npm run lint`、`npm run typecheck`、`npm run build`、`npm test`、`npm run test:spikes` | 均退出 0；**44/44** 默认、**26/26** 预研，0 跳过；`final-runtime-*.log` |
| Windows 构建 | Windows `flutter.bat build windows --release --no-pub`，独立 NTFS 暂存目录 | x64 Release 成功，`windows-delivery-{stage,build}.log`、`windows-delivery-inputs.json` |
| Windows 包内 Runtime | Windows `flutter.bat test --no-pub --concurrency=1 --reporter expanded test/spikes/runtime_process_test.dart test/runtime_e2e_test.dart`，使用上述 Release 的 Node 和 Runtime | **9/9**；`windows-delivery-packaged.log` |

走查通过的因果链：流式文本先到、此时无审批卡或文件；收到审批后核对工具参数，拒绝时磁盘没有目标文件；下一轮允许后核对文件实际字节及 Git 数字；打开文件检视，切换工作区后旧正文消失，回到历史会话后内容与当前树正确，返回新建对话草稿仍在；同一会话可续聊，停止后收到「已停止」。客户端还覆盖迟到详情、断连期间审批归并、停止失败可重试、窄窗控制、Markdown、滚动与草稿；不把这些受控响应测试称作真实断网复现。Runtime 默认测试覆盖会话重命名、归档、分叉、删除及并发停止隔离，不代表每个原生管理入口都走查过。

收尾按职责拆分五个测试文件中超限的注册函数和事件布置，不改用例行为。将提取的代码内联后，与旧快照逐字比对：26 个用例及其夹具、断言全部相同。受影响的 32 个手写 Dart 文件和两个 TypeScript 文件没有触及文件、类、函数或 `build()` 的硬上限；423 行的 `settings_screen.dart` 仍处于严重预警区，新增功能前应优先拆分。记录见 `review-dart-spans.log`、`review-typescript-spans.log` 和 `review-test-parity.log`。截图、走查和 Windows 构建之后未改生产源码，也未改这些门禁所运行的测试或夹具。

保留失败证据：`intake-analyze.log`（接手静态分析）、`delivery-client-analyze.log`（终验前的 Dart 大括号 lint）、`git-lines-red.log`（`2 !== 1`、`0 !== 1`）、`git-view-red.log`、`inspector-switch-red.log`（可见旧预览）。后续独立日志证明复验通过，没有改弱断言。Windows 曾遇到捕获空画面、尺寸收缩和脚本前置检查失败（`windows-delivery-window.rc` 为 2）；用显式 Windows 参数另行验证生命周期。`mise` 的未信任提示未通过修改用户配置消除，验证选用显式 SDK 路径并逐项检查退出码。

## 4. 截图、构建与原生证据

本地证据根目录 `apps/client/build/visual-qa/`（不参与应用打包、不进入 Git；保留在专项树）。独立审查前勿在专项树执行 `flutter clean`，以免移除证据。

- `comparison/reviewed/manifest.json`：38 对的场景、主题、尺寸、两个原图路径及 SHA-256。主场景是会话／发射台／外观，均四尺寸 `900×600`、`1024×768`、`1280×800`、`1440×900`，各深浅主题。详情场景见[验收清单](design-qa-checklist.md)；`grid-*.png` 是总览，`intake-to-reviewed-conversation-{light,dark}.png` 是接手、最终及原型三列对照（从左至右：原型、接手、最终）。接手时未捕获发射台，不补造前图。
- `prototype/` 和 `client-final.lw5T6T/`：原型及最终 Flutter 原图。Flutter 场景用可控会话、API 和实际加载的字体；原型页面以浏览器实际操作采集。它们不等同任务执行或原生窗口。
- `workbench-final.aSgZo0/`：`00-workspace`、`01-streaming`、`02-approval`、`03-git-diff`、`04-file-preview`、`05-stopped`。拒绝产生的真实失败工具记录保留在图中。
- `Qingluan-Windows-x64-Release.zip`：完整未签名 Release 目录，含 `qingluan.exe`、Flutter 数据／DLL、`node.exe` 和生产 Runtime。18,477 个文件通过 ZIP CRC；五个关键文件的 SHA-256 与被测 Release 一致，Git 服务也与已验证的 Runtime 编译输出一致。308 个暂存输入与构建清单匹配，当前树仅上述五个未打包的测试文件有差异。校验见 `evidence/windows-delivery-{inputs.json,release.sha256,archive.sha256,archive-integrity.log}` 与 `evidence/review-windows-artifact.log`。不是安装程序；本轮未重装、签名或覆盖现用实例。需保留整包结构。
- `evidence/windows-delivery-lifecycle.log`：在 Windows 以深浅两套临时数据启动独立 EXE；核对自己的 Node 子进程与父 PID、包内路径，普通关窗后两者干净退出。`windows-native-diagnostic/` 仅存上一次目标窗口捕获的空白诊断帧，不计为 UI 图证。原生显示探测 `evidence/windows-post-git-display.log` 记录同会话 `LogonUI` 和 960×600 屏幕，较大目标尺寸实际高度为 600；不据此诊断 Flutter 未渲染，或修改登录、分辨率和 OS 安全设置。

## 5. 风险和剩余验收

1. Windows 需在已解锁且能容纳测试尺寸的交互会话中验收四尺寸双主题、实际窗口缩放和 DPI；另测中文 IME、系统剪贴板、拖放、原生文件选择与 Tab 顺序。这些不由 Widget 拟合推定。
2. 本轮未重测 macOS 构建或交互，仓库尚无 Linux runner；WSL 测试不是 Linux 原生窗口验收。干净系统、签名、公证和 ARM64 不在已验收范围。
3. 未接第三方模型或切断真实网络；断连归并已做受控回归，真实远程提供商表现和原生断网需另验。长对话和局部模糊须实测帧耗，WCAG 对比度、屏幕阅读器、系统文字缩放和减少动效尚无本轮完整证据。

## 6. 工作树与建议提交划分

工作树 `/home/huspc/.webcodex-worktrees/qingluan-b6d68128`，`HEAD` 分离在 `431dc40`，41 个已跟踪文件有未暂存修改，5 个文件未跟踪，`git diff --check` 通过。主仓 `/home/huspc/projects/qingluan` 的 `main` 在 `7c3152a`，工作区干净。现有 `origin/main` 与 `431dc40` 各有独有提交（工作树基线侧 13 个，远端跟踪引用侧 2 个）；以 `431dc40` 为本轮审查基线，不将分歧历史算入本轮改动。未提交、合并、推送或更新用户安装。独立审查待用户安排；本报告不是独立审查结论。

建议审查后分为四个可复验提交：

1. 工作台、输入区与设置视觉调整（含相关 Widget 断言，保留接手改动的溯源）。
2. 会话详情、审批、停止及工作区检视绑定（含竞态和草稿回归）。同文件有两类改动时按 hunk 分开。
3. Runtime Git 计数、Flutter 差异行显示与两端回归。
4. 独立走查、截图工具、证据索引和规范同步。大图和 Release 不入源码历史。

## 7. 最终整改与独立验收（2026-12-08）

最终整改覆盖主动停止、真实审批上下文、顶栏、Git 检视器、输入框、Markdown 与设置。独立核查截图、执行 25 项关键回归、静态分析及格式检查均通过。Windows Release 的 316 项输入哈希和归档哈希匹配。最新证据位于 `apps/client/build/visual-qa/rectify-20261208/`，包括四尺寸深浅主题渲染、六帧 Runtime 走查和 `Qingluan-Windows-x64-Release-rectified.zip`。最终交付测试结果及未验证范围见[开发进度](../progress.md)。

Windows PR #2 已合入 main（`3546e3c`）。视觉专项全部 78 个文件已提交为 `3539641`（`feat/desktop-visual-acceptance`）；采用完整专项提交保留 Client、Runtime、协议和测试的原子一致性。接入最新 main 无冲突。构建及截图保留本地，未纳入提交。最终合并取决于集成验证和 CI，不将本专项通过等同于正式发布通过。

接入 main 后独立复跑：Client 81/81、Runtime 47/47、预研 26/26、Runtime 工作台走查 1/1；格式、静态分析、类型检查与 Runtime 构建全部通过。使用锁定工具链，工作台走查使用独立临时数据及回环模型。新证据保存在本地 `apps/client/build/visual-qa/integrated-20261208/`。跨平台 CI 待 PR 实际检查。
