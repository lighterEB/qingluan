# 组件精确规格（交付草案）

适用：P1 核心体验还原及通用组件主题专项。数值取自 v5.9 原型，工程按此实现即可对齐交互基线。
单位：逻辑像素。圆角/阴影/间距引用 `apps/client/lib/app/tokens.dart` 的具名令牌，正式定义见 `docs/design-system.md` 第 2 节。

## 1. 悬浮输入区（ComposerSurface）

对应实现：`apps/client/lib/features/chat/composer_surface.dart` 与 `composer_actions.dart`。

| 属性 | 规格 |
| --- | --- |
| 容器圆角 | `QingluanRadius.input`（22px） |
| 边框 | 双层：外层 `borderStrong` 1px，内层 `borderSubtle` 1px（内边距 1px 形成双线）；完全访问权限外层使用错误语义色 |
| 抬升 | 浅色用 `QingluanElevation.composer`，深色用 `composerDark`（对齐 v5.9 原型外圈过渡环 + 克制低透明度投影） |
| 内边距 | 内层 left 14 / top 10 / right 14 / bottom 8，另有双层边框；对话区停靠槽顶部留白 4px |
| 背景 | `surfaces.subtle`，中性 |
| 聚焦行为 | 指针聚焦**不改变**边框色与背景；仅保留键盘 Tab 焦点提示 |
| 宽度 | 正式对话与时间线同列、上限 760px；发射台上限 680px，随窗口收缩 |
| 最小高度 | 文本区最小 42px，随输入增高至约 150px 上限后内部滚动 |
| 发送/停止 | 单一 32px 圆形图标按钮，固定右下；允许提交=发送图标，执行中/待审批=停止图标，停止中禁用 |

底栏选项使用无边框按钮，悬停、按压与键盘焦点沿用组件主题。横向间距 4px，右侧主操作及引导、排队不参与左侧选项的宽度分配。左侧可用宽度小于 600 时，助手和思考只显示 32×32 的图标按钮，工作区与模型隐藏图标。工作区和模型各按剩余空间收缩，宽度上限 180；长名称单行省略，悬停可查全文，菜单仍可操作。

验收要点：鼠标移入输入框外框不变色；输入多行到上限后内部滚动；执行中按钮变停止且状态真实。`/` 与 `@` 候选浮在输入框上方，不撑高底栏；完全访问时保持红色外框。

## 2. 状态语义（StatusChip / 横幅 / 审批卡）

现有状态芯片使用中性底色，以图标和文字表示状态。下表记录语义容器参考，供横幅与审批卡对照。

| 状态 | 语义角色 | 文字色 | 图标 | 容器 |
| --- | --- | --- | --- | --- |
| 运行中 / 停止中 | primary | onPrimaryContainer | 核心/通用 | primaryContainer |
| 等待审批 | tertiary | onTertiaryContainer | `icon-tool-approval.svg` | tertiaryContainer |
| 已完成 | success | `onSuccessContainer`（新增令牌） | circle-check | successContainer |
| 执行失败 / 连接异常 | error | onErrorContainer | triangle-alert | errorContainer |
| 空闲 / 已停止 | 中性 | `surfaces.inkMuted` | chat-bubble | `surfaces.subtle` |

统一约束：
- 状态芯片圆角 `QingluanRadius.xs`（4px），padding 7/2，字号 11（label-small），带 1px border
- 状态**不只靠颜色表达**：侧栏复用顶栏图标语义，并提供悬停提示及可访问的状态名称
- 横幅（连接异常、工作区缺失、可信确认）语义容器色 + 图标 + 明确操作按钮，通栏铺满主舞台宽度
- 项目可信横幅必须写明"信任不等于跳过工具审批或系统沙箱"

验收要点：深浅主题下每档状态文字与背景对比度 ≥ 4.5:1；关闭颜色后仍能区分状态。

活跃轮次使用单个 `TurnActivityBar`，阶段文字优先、模型信息弹性省略并提供完整 tooltip；仅依据实际事件展示具体阶段，重连缺失阶段时显示「执行中」。终态提示归位是客户端展示状态，不修改会话历史。
## 3. 新建对话发射台（LaunchPad）

对应实现：`launch_pad.dart` 沿用 v5.9 的紧凑品牌头、输入区和三条快捷提示。

| 区域 | 规格 |
| --- | --- |
| 整体 | 居中滚动容器，内容最大宽度 680px；窄窗打开检视器时，输入区在底部跨整列，品牌头与快捷提示在左侧独立滚动，文字允许换行 |
| Logo | 28×28，与标题同一行，按主题选 `logo.png` 或 `logo-white.png` |
| 产品名 | 19px、字重 600，色 `surfaces.ink` |
| 副标题 | 12.5px，色 `surfaces.inkMuted`，文案用 ARB |
| 间距 | Logo 与标题间隔 10px，副标题与输入区间隔 18px |
| 输入区工具栏 | 复用 `ChatComposer` 的工作区、助手、权限、模型与思考选项 |
| 快捷提示 | 三条，点击填入草稿 |

验收要点：新建对话后输入区工具栏可见工作区、模型选择；工作区菜单可添加首个本地工作区，添加成功后选中且保留草稿；无可用模型时发送禁用。不出现"请先安装/连接服务"类误导文案。 900×600 检视器开启时，品牌说明、快捷提示及输入操作均不得被遮挡。

---

## 4. 桌面启动页（StartupScreen）

- 同一原生窗口居中显示现有青鸾主标识（112×112 逻辑像素），浅色用彩色标识，深色用反白标识。标识轻微上移并淡入一次，状态文字下方是不定进度，不显示百分比。
- 首次连接成功后，启动页改为「正在加载会话…」；工作区和会话列表都就绪后，工作台直接出现，不叠加整窗动画，也不等待标识入场结束。启用减少动效时，标识与状态为静态。
- 启动或列表加载失败时停止等待指示，保留重试与错误详情。列表失败时重试读取，不重启 Runtime；进入工作台后的重连不再经过启动页。

## 5. 通用组件主题（2026-12-09）

入口：`apps/client/lib/app/theme.dart` → `app/component_theme.dart`。`QingluanAlertDialog` 补齐官方 DialogThemeData 未覆盖的标题与正文内边距，保留官方 AlertDialog；`QingluanSelect` 组合官方 MenuAnchor、MenuItemButton、TextButton 与 InputDecorator，统一固定选择的状态、尺寸与交互。

| 组件 | 工程映射与数值 |
| --- | --- |
| Dialog | raised / borderStrong；圆角 10；elevation 12；外距 16；标题字号 15、字重 600；正文 13 |
| Dialog 内容布局 | 标题横向 18、顶部 16（含图标时单独排布）；正文横向 18、上下 14；操作区左右 18、底部 16 |
| MenuAnchor / PopupMenu | raised / borderStrong；圆角 8；内距 4；elevation 4；菜单项最小高 30、圆角 4、字号 12.5 |
| QingluanSelect / DropdownMenu | 固定选择受控、可搜索选择沿用官方过滤机制；菜单上限 300；固定菜单与触发器等宽；统一 Lucide 展开/收起图标；默认字号下选择器与单行输入高度差不超过 4，不强制固定高度 |
| TextField | 圆角 6、最小高 34、横向 10 / 纵向 8；焦点和错误描边使用 ColorScheme |
| Button / Switch / Checkbox / SegmentedButton / Chip | 应用主题统一尺寸、形状和状态；主/描边按钮最小高 32，文字按钮最小高 30；图标按钮最小 32×32、内距 4 |
| Tooltip / SnackBar / Scrollbar | 应用主题统一形状、颜色、文字和反馈 |

上述 elevation 为官方 Material 投影对 v5.9 CSS 阴影的近似映射，非像素等价。原型封版不变；深浅主题实窗验收前不能标记视觉完全一致。页面不得再引入局部设置专用主题。模型不可用选项保持 disabled，助手继承默认模型保留 null 值语义，已有可搜索提供商选择器保留检索行为。

固定选择的标签始终由当前 value/options 派生；同值名称或可用性变化立即反映，不依赖 Key 重建、延时同步或双份选中状态。方向键只导航，Enter 确认才提交新值；Esc 或点击外部关闭不提交。打开长菜单时选中项滚动至可视范围，关闭后恢复触发器焦点。长文本省略，文本缩放允许控件自然增高。

## 6. 对话消息元信息与执行过程（2026-12-10）

- 用户气泡外和助手末段元信息使用 11px `inkMuted`，不使用整行额外透明度；`sheet` 背景对比度至少 4.5:1。复制和引用就地反馈，完整时间及已有模型、Token、思考档位与耗时可通过悬停查看。
- 思考内容淡底及左边线，工具输出和审批仍按真实执行顺序展示；仅在 SDK 提供 `durationMs` 时展示单条消息或工具耗时，不将其标为整轮耗时。

## 落地顺序建议（P1 内部）
1. 状态语义（改动集中、收益明确）
2. 输入区双层边框 + 悬浮层
3. 发射台布局与交互核对

每完成一项，在 `design-system.md` 第 8.1 节把对应差距标记已消除并注明版本日期。
