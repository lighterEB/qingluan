# SP-10 Flutter 桌面基线

验证日期：2026-11-27。关联 [功能映射与设计基线](../../../feature-matrix.md) 阶段 2、[运行架构](../../../architecture.md)、[协议](../../../protocol.md) 与现有 HTML v5.8.1 候选。**基础能力通过，原生平台验收待补**。不将预研测试组件作为正式 Client，不改动功能分层与原型。

## 环境与范围

- WSL Ubuntu 24.04.3、Linux x64；使用官方 Flutter 3.50.1 tag（框架提交 ae9b586f34a8443573f82ef57c3bf914a908cbf7，Dart 3.14.0），临时 SDK 目录，完成 Linux precache。仓库已有 material_ui 1.11.1 锁文件；pub get --enforce-lockfile 成功且锁文件未改动。
- Node.js 26.13.1，沿用 Runtime 预研的独立本机环境。进程测试启动真实 Node 子进程及 loopback HTTP 服务，不调用真实模型，也不是正式 Fastify / WebSocket Runtime。
- 保留现有 macOS Flutter 初始工程与计数器示例，只新增测试；未安装系统构建依赖、未新增插件、未生成 Windows/Linux 平台工程。

## 实测结果

| 检查 | 结果 |
| --- | --- |
| material_ui / M3 | 直接使用独立 material_ui 包、MaterialApp、ThemeData、ColorScheme、TextField、IconButton；useMaterial3 断言通过 |
| 中文本地化 | GlobalMaterialLocalizations.delegates 在 zh_CN 下返回中文 Material 文案；独立临时工程 gen-l10n 从中文 ARB 生成发送文案成功。生成的 app_localizations.dart 仍引用旧 GlobalMaterialLocalizations/GlobalCupertinoLocalizations，dart analyze 报两条 deprecated_member_use info；正式工程应验证生成器与新代理组合，不将过时代理复制进业务代码 |
| 布局及流式内容 | 1440×900、1280×800、1024×768 各深浅主题；101 条固定高度测试消息、悬浮宽度约束、底部留白、末尾增量更新及阅读位置不被更新夺走均通过。不是实际 Markdown 长文本或生产滚动状态机验收 |
| 模糊与渲染 | ClipRRect + BackdropFilter + 半透明 Material，实际 Flutter 测试引擎生成 1024×768 图像；未测原生 GPU 帧时、字体与真实窗口视觉质量 |
| 键盘 | 输入框获焦、Tab 到发送按钮、发送 tooltip、Enter 触发一次回调；屏幕阅读器、IME、全局快捷键与完整可访问性待验收 |
| 进程生命周期 | Dart Process.start 启动 Node、解析 stdout 就绪端口、HttpClient 连接真实 loopback 服务、stdin 发送退出命令、等待 exitCode=0；异常启动 exitCode=23 且无就绪输出可区分。测试有超时及 finally 清理，不代表正式鉴权/WS、异常重启或进程树回收已实现 |
| 工程检查 | dart format、flutter analyze 无问题，flutter test 共 4 个测试通过（新增 3 个 SP-10，原有 1 个回归），无跳过；Runtime 仍保持 26 个预研集成测试 |

## 复现

使用 Flutter 3.50.1 与已验证的 Node.js 26.13.1，进入 apps/client：

```sh
flutter pub get --enforce-lockfile
export QINGLUAN_SPIKE_NODE=/path/to/node
dart format --output=none --set-exit-if-changed test/spikes
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
```

其中 [组件与渲染测试](../../../../apps/client/test/spikes/desktop_components_test.dart) 和 [进程测试](../../../../apps/client/test/spikes/runtime_process_test.dart) 为可重复运行的预研代码。未设置 QINGLUAN_SPIKE_NODE 时进程测试明确跳过，不能据此宣称进程能力通过。

gen-l10n 另在临时目录验证：建立 Dart SDK ^3.14.0、flutter 与 flutter_localizations SDK 依赖、intl: any、flutter.generate: true 的最小 pubspec.yaml；在 lib/l10n/app_zh.arb 写入 {"@@locale":"zh","send":"发送","@send":{"description":"Send"}}。执行 flutter pub get --offline，再执行 flutter gen-l10n --arb-dir=lib/l10n --template-arb-file=app_zh.arb --output-localization-file=app_localizations.dart --output-dir=lib/l10n/generated。确认生成文件及 send getter；dart analyze lib/l10n/generated 退出 0，但有上述两条弃用提示。实验目录已清理，不增加生产依赖。

## 设计收敛与剩余边界

- 现有桌面分进程方案及 M3 技术方向具备基础可行性；就绪通知、任务结束、连接断开、进程退出分别建模，正式最小协议待双端实现。测试示例的 stdin quit 不预定正式退出协议，生产 loopback API 仍需认证。
- 原型阶段仅针对 v1.0 核心缺口定向收口；不把测试 fixture 移植为业务 UI。正式开发需要真实长消息渲染、流式订阅、滚动策略与窗口测量；输入附件、原生文件选择、剪贴板图片、I4 图标依赖最终选型尚未验证。
- 当前 WSL flutter doctor 缺 clang++、CMake、Ninja、GTK 3 开发库；没有实际桌面构建或 GUI 运行结果。macOS/Windows/Linux 原生窗口、GPU 模糊性能、系统文件/图片交互、无障碍、打包和内置 Node 生命周期须在对应平台实测，不得用本机 Widget 测试替代。
- SP-01～SP-09 已通过各自本机隔离测试范围，SP-10 部分通过。十项均已建立证据和未验收边界；后续先定向原型收口及视觉终审，原生环境补验与本地化迁移问题仍是进入正式工程时的显式待办。外部真实供应商、安全凭据存储、正式 Runtime 与三平台端到端验收均未完成。
