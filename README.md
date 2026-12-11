# 青鸾 · Qingluan

![青鸾](assets/brand/logo-horizontal.svg)

基于 Pi 内核、原生渲染的轻量跨平台 AI Agent。

青鸾参考 DaWaltz 的产品经验独立开发，面向个人 AI 对话与 Agent 工作。v1.0.0 首版仅面向桌面端（macOS、Windows、Linux）；移动端（Android、iOS）延期。

当前处于 0.x Alpha 开发阶段，目标版本见 [VERSION](VERSION)，尚未正式发布。日常开发不递增版本；阶段性验收后集中发布，见[版本变更记录](CHANGELOG.md)和[发布规范](docs/release-management.md)。

## 产品架构

- 桌面端为完整应用，统一安装、启动、配置与升级，内置 Flutter 客户端、Node.js 运行环境和直接集成 Pi SDK 的青鸾运行时（Runtime）。
- 客户端与 Runtime 在工程上是独立进程，通过 HTTP / WebSocket 通信；用户无需自行安装 Pi 或 Node.js，也无需手动启动服务或配置本地端口。
- 首版仅支持桌面本地使用。多设备远程访问和移动端作为后续可选方向，不纳入首版开发与验收。
- 主体界面使用 Flutter 原生渲染，不采用 Electron 或 WebView。

已实现流式对话、工具审批、`@` 文件引用、`/` 动态命令、附件输入、上下文压缩、检视器与设置。阶段 4B-3 已加入助手设置、会话内切换助手与模型/思考深度继承、技能与扩展目录、npm/Git/本地扩展包安装与卸载、包内资源独立启停、助手技能引用清理和资源重载。阶段 4B-4 已接入全局命令面板、会话与工作区搜索，以及可录制、冲突检测和本地持久化的桌面快捷键、当前会话正文查找与消息定位、归档数据管理及本地脱敏诊断摘要。4B 收口完善工作区历史保护与缺失恢复、自定义模型编辑及删除确认、真实历史 Token/缓存和费用参考、独立资源文件导入/移除及搜索筛选。当前可构建 macOS 13.5 及以上版本。Windows x64 已验证原生构建、启动与退出，以及按用户安装程序的安装、覆盖升级和卸载保留用户数据；安装包尚未签名，干净系统、原生拖放、剪贴板和输入法仍待验收；Linux x64 已在 Ubuntu 24.04 WSL2 完成原生 Release 构建、仓库外启动及虚拟显示环境下的正常关窗验收；其他发行版、安装程序及实机交互仍待验收。三平台构建产物按各自规则集成对应架构的 Node.js、npm 和生产 Runtime；Git 来源安装需要可用的系统 Git。构建方式见[客户端 README](apps/client/README.md)，验收范围见[开发进度](docs/progress.md)。开发期仓库保持私有，待 v1.0.0 成熟后公开。

对话支持按用户请求聚合执行过程、Markdown 回复、代码语法高亮与行号、长工具输出折叠和复制、图片预览、会话内导航尺与查找、HTML 源码和静态预览，以及 Pi 原生执行中引导和后续文本队列。队列不支持附件与跨重启恢复，HTML 不执行脚本；时间线支持可变高度行的索引式懒布局；千轮历史和真实 Pi 续聊本地复验记录及平台验收边界见[开发进度](docs/progress.md)。工具权限默认「每次询问」，可按会话改用「自动审批」或「完全访问」；完全访问需确认，不改变工作区信任或系统权限。

## 品牌资产

青黛金色青鸾标识及 v1.0 静态品牌资产已入库，见[品牌资产](assets/README.md)。v5.9 桌面交互原型已封版。应用以现有青鸾标识呈现启动状态，首次连通内置 Runtime 后先加载工作区和会话列表，再显示工作台。

## 开发文档



[GitHub Actions CI](.github/workflows/ci.yml) 对 `main` 的拉取请求和推送执行 Linux、Windows 自托管测试与原生构建；涉及 macOS 或跨平台关键变更、完整手动验收及版本标签时追加 GitHub 托管 macOS 验证。通过检查且显式授权的 PR 由[自动合并工作流](.github/workflows/auto-merge.yml)处理；配置及限制见[开发与工程规范](docs/development.md)。不自动发布应用。

人工开发者及 AI Coding Agent 应先阅读 [AGENTS.md](AGENTS.md)。

- [架构与技术栈](docs/architecture.md)
- [开发与工程规范](docs/development.md)
- [版本管理与发布规范](docs/release-management.md)
- [产品设计规范](docs/design.md)
- [设计规范系统](docs/design-system.md)
- [中文语言与产品文案规范](docs/copywriting.md)
- [通信协议约束](docs/protocol.md)
- [开发进度与待办](docs/progress.md)
- [功能映射与设计基线](docs/feature-matrix.md)
- [Pi SDK 技术预研](docs/spikes/pi-sdk.md)


- [桌面交互原型（v5.9 HTML 演示，已封版）](docs/prototypes/qingluan-v5-draft.html)
- [桌面交互研究与后续细化计划](docs/agent-desktop-ux-research.md)

代码、协议、设计、配置和规范发生变化时，应在同一开发任务中同步所有受影响的文档与实现。每个阶段完成后及时更新开发进度，完成适用验收后提交并推送，核对远端状态。详见[开发与工程规范](docs/development.md)。

## License

[MIT](LICENSE)
