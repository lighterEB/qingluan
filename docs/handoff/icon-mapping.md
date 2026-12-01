# I4 图标语义映射表

> 7 个核心 SVG 已注册到 `apps/client/assets/icons/`，新建会话、工作区、工具审批与发送通过 `QingluanIcon` 渲染。待处理、助手、扩展资产尚未使用。通用图标使用 `lucide_icons_flutter ^4.0.5`。

## 映射原则

- **7 个核心自定义图标**：新建会话、待处理、工作区、助手、扩展、工具审批、发送——用 `docs/handoff/icons/` 下的 SVG（24px 网格、1.75px 线宽、圆润连接）。导航激活态局部填充同一图形。
- **其余通用操作**：Lucide 线性图标（`lucide_icons_flutter ^4.0.5`，2px 描边；停止用 `circleStop`）。
- **品牌 Logo**：用已确认的 `assets/brand/`，不属于功能图标体系。
- 每个图标按钮保留 tooltip 与无障碍名称，不仅靠图形表达语义。

## 核心 7 图标（自定义 SVG）

| 语义 | 交付资产 | 原 Material 参考 | 设计位置 |
| --- | --- | --- | --- |
| 新建会话 | `icon-new-session.svg` | `Icons.add` / `Icons.add_comment_outlined` | 侧栏顶部、分组加号、移动/延续入口 |
| 待处理 | `icon-pending.svg` | `Icons.verified_user_outlined`（审批语义） | 待处理分组、审批入口 |
| 工作区 | `icon-workspace.svg` | `Icons.folder_outlined` / `Icons.folder_off_outlined` | 侧栏工作区分组、输入区归属、检视器 |
| 助手 | `icon-assistant.svg` | `Icons.psychology_outlined` | 输入区助手选择、设置自定义 |
| 扩展 | `icon-extension.svg` | `Icons.hub_outlined` | 设置扩展分类、扩展管理 |
| 工具审批 | `icon-tool-approval.svg` | `Icons.verified_user_outlined` | 审批卡、权限与安全 |
| 发送 | `icon-send.svg` | `Icons.arrow_upward_rounded` | 输入区发送按钮（停止用 `circleStop`） |

## 通用图标（建议 Lucide 名称）

| 语义 | 原 Material 参考 | 建议 Lucide | 设计位置 |
| --- | --- | --- | --- |
| 搜索 | `Icons.search` | `search` | 侧栏、设置搜索 |
| 关闭 | `Icons.close` | `x` | 检视器、对话框 |
| 停止 | `Icons.stop_rounded` | `circleStop` | 输入区停止按钮 |
| 复制 | `Icons.copy_outlined` | `copy` | 消息操作 |
| 附件 | `Icons.attach_file` | `paperclip` | 输入区工具栏 |
| 展开/收起 | `Icons.expand_more` / `chevron_right` | `chevron-down` / `chevron-right` | 思考区、分组、折叠卡 |
| 侧栏切换 | `Icons.menu_open` / `chevron_left` | `panel-left-open` / `chevron-left` | 顶栏 |
| 检视器切换 | `Icons.view_sidebar_outlined` | `panel-right` | 顶栏 |
| 更多 | `Icons.more_horiz` | `ellipsis` | 会话菜单 |
| 设置 | `Icons.settings_outlined` | `settings-2` | 侧栏底部 |
| 外观 | `Icons.palette_outlined` | `palette` | 设置导航 |
| 权限/安全 | `Icons.shield_outlined` | `shield` | 输入区、设置导航 |
| 诊断 | `Icons.monitor_heart_outlined` | `activity` | 设置导航 |
| 模型/思考 | `Icons.memory_outlined` / `psychology_outlined` | `brain-circuit` / `cpu` | 输入区工具栏 |
| 工作区缺失 | `Icons.folder_off_outlined` | `folder-x` | 缺失横幅 |
| 文件 | `Icons.insert_drive_file_outlined` / `description_outlined` | `file-text` | 引用芯片、附件 |
| 图片 | `Icons.image_outlined` | `image` | 图片附件 |
| 删除 | `Icons.delete_outline` | `trash-2` | 会话/助手删除 |
| 移动 | `Icons.drive_file_move_outline` | `folder-input` | 在工作区中继续 |
| 分叉 | `Icons.call_split` | `git-fork` | 从回复分叉 |
| 刷新/重连 | `Icons.refresh` / `restart_alt` | `rotate-cw` / `rotate-ccw` | 重连、重载 |
| 连接检查 | `Icons.network_check_outlined` | `wifi` | 服务商连接检查 |
| 压缩 | `Icons.compress_outlined` | `minimize-2` | 上下文压缩 |
| 警告 | `Icons.warning_amber_rounded` | `triangle-alert` | 连接异常横幅 |
| 同步异常 | `Icons.sync_problem_outlined` | `cloud-off` | 扩展加载失败 |
| 暂停 | `Icons.pause_circle_outline` | `circle-pause` | 停止中状态 |
| 完成 | `Icons.check_circle_outline` / `Icons.check` | `circle-check` / `check` | 完成态、勾选 |
| 禁用 | `Icons.block_outlined` | `ban` | 禁用态 |
| 向下 | `Icons.arrow_downward` | `arrow-down` | 回到底部 |
| 返回 | `Icons.arrow_back` | `arrow-left` | 设置返回 |

## Flutter 依赖

`flutter_svg` 渲染 I4 资产，`lucide_icons_flutter` 提供通用 `IconData`。版本与许可见[架构与技术栈](../architecture.md)。
