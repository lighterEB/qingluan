# OpenCode 对话信息流与微动效机制源码调研报告

> 调研基准：`anomalyco/opencode`（`dev` 分支，2026-12-26）与青鸾当前客户端 `main`（`79f38ca`）。  
> 目标：源码级拆解 OpenCode 的「信息平滑下沉」「思考/工具展开与折叠模型」「状态文字滚动动效」「任务执行闪烁/扫光动效」，并与青鸾现有代码逐项对照，为接下来的工作台系统设计（含侧栏、输入框、玻璃材质）提供可靠依据。  
> 配套原型：[v7 交互原型](../prototypes/qingluan-v7-draft.html)（仅用于调研与交互评审，不代表正式客户端实现或验收结论）。

---

## 1. 四大核心机制源码拆解与现状对比

| 维度 | OpenCode 真实实现 | 青鸾当前实现 | 体验差距根因 |
| --- | --- | --- | --- |
| **信息平滑下沉** | 三层协同：**Adaptive Drip 连续漏桶滴流**（60/120Hz）+ **行高无回弹弹簧生长**（`0.32s`）+ **回合结束落地交接**（`Working -> Actions` 等视觉落定再切）+ **语义三档行距**（`32/20/16pt`） | [streaming_markdown.dart](../../apps/client/lib/features/chat/streaming_markdown.dart) 固定 `48ms` 3 步硬切；[message_markdown.dart](../../apps/client/lib/features/chat/message_markdown.dart) 仅新顶级块做 `-4px / 160ms` 轻落；统一 `18px` 间距 | 段内换行增长呈离散跳变，无显墨过渡、无行高弹簧、无回合落地交接，显得生硬且「一顿一顿」 |
| **思考与工具去折叠** | **7 类别 × 独立位置/展开策略**（`Shell`/`Edit`/`Thinking`/`Subagents`/`Notices`/`Tools`/`Commentary`）+ 5 档预设；活跃思考实时提取标题滚显；折叠箭头仅悬停/展开出现 | [assistant_turn.dart](../../apps/client/lib/features/chat/assistant_turn.dart) 单一布尔 `foldTools` 一刀切全折进顶行；展开后思考为无引导线裸灰字、工具为无图标纯文字 | 默认全折叠像黑箱；即使改为默认展开，当前视觉缺少图标、引导线与层级区分，直接展开会显得凌乱 |
| **状态文字滚动动效** | **线性羽化滚筒 `Drum`/`TextReveal`**：`0.36s` 临界阻尼弹簧 + 上下 `8pt` 渐隐羽化遮罩 + 宽度先导（`0.78x`）+ 前缀延续原地拉宽 + **`Steady` 防抖**（稳定 `250ms` 才切、至少停留 `500ms`） | [turn_activity_bar.dart](../../apps/client/lib/features/chat/turn_activity_bar.dart) `_RollingPhase`：`160ms` `ClipRect` 硬切 + 整体透明度；无羽化、无防抖、无宽度过渡 | 切换过快且边缘硬切；工具密集时文字疯狂闪烁跳变，观感焦躁 |
| **任务执行闪烁动效** | **双层克制动效**：① **Text Shimmer 柔光横扫**（`145 pt/s`、`140pt` 软光带、`0.85` 峰值强度，跨文案切换不断相位）；② **Soft Radar `5×5` 点阵雷达**（`1.8s` 周期、顺时针带 `48%` 缓动拖尾、全列表共享同一相位时钟） | [turn_activity_bar.dart](../../apps/client/lib/features/chat/turn_activity_bar.dart) 一个完全静止的 `6px` 实心圆点 | 执行态完全静态，缺少正在运转的生命感与呼吸节奏 |

---

## 2. 机制详解

### 2.1 信息平滑下沉（Smooth Settling）

OpenCode 的「平滑下沉」不是靠单一的 `scrollToBottom` 动画，而是由 **滴流控制 + 排版防抖 + 弹簧生长 + 落地交接** 四部分共同构成的：

```mermaid
stateDiagram-v2
    [*] --> Streaming: 收到首个流式片段
    Streaming --> HoldingTable: 尾行是未闭合 Markdown 表格
    HoldingTable --> Streaming: 收到换行或超过 180ms
    Streaming --> Draining: 回合结束 / 卡顿超 250ms
    Draining --> Inking: 90ms 线性排空缓冲
    Inking --> Settling: 末批字符显墨完成
    Settling --> Settled: 行高弹簧落地(看门狗 280ms)，Working 交接为操作栏
```

核心源码依据（`packages/desktop/crates/session-view/src/`）：
1. **Adaptive Drip（`line_reveal/drip.rs`）**：按屏幕刷新率（60Hz / ProMotion 120Hz，软件渲染降频 `<=30Hz`）平滑释放已接收的流式字符；遇到未闭合的表格行最长暂存 `180ms`，避免表格列宽来回跳动；回合结束时用 `90ms` 线性排空尾缓冲再进入 `Inking` 柔和显墨，避免最后一大段文字突然砸出来。
2. **无回弹弹簧生长（`knobs.rs`）**：行高增长与展开统一使用临界阻尼弹簧（`bounce = 0.0`），`ROW_GROWTH = 0.32s`，回合尾部过渡 `ACTIONS_TAIL = 0.34s`。
3. **回合落地交接（`working/handoff.rs`）**：回合完成后不是立刻销毁状态行并弹出底部「复制/元信息」，而是进入 `Handoff::Settling`，等最后一条正文视觉生长稳定（或触发 `280ms` 看门狗）后再把状态行平滑交接为操作栏，彻底消除「正文还在往下掉、底部按钮已经跳出来」的撕裂感。
4. **语义三档垂直节奏（`timeline/rhythm.rs`）**：
   - 用户消息 / 不同角色块之间：`32pt`（`L`）
   - 助手正文与执行活动行之间：`20pt`（`M`）
   - 同类执行活动行之间：`16pt`（`S`）
   - 且由新到达的行携带自身上方间距，避免新行加入时反推已落定行发生抖动。
5. **自动滚动锁底（`packages/ui/src/hooks/create-auto-scroll.tsx`）**：
   - 仅在未离底时锁底，到达后保持 `300ms` 驻留接续；
   - **嵌套可滚动区（代码块、工具输出）内部滚轮不触发脱离主时间线跟随**；
   - 用户划选文本时自动暂停跟随，松开并滚回底部再恢复。

> **青鸾现有优势可保留**：青鸾在 [timeline_smooth_scroll.dart](../../apps/client/lib/features/chat/timeline_smooth_scroll.dart) 中已经写好了临界阻尼自动跟随（`_FollowEndMotion`）与桌面离散滚轮平滑插值，底座很好；真正缺的是上层的**流式显墨/生长节奏、嵌套滚动保护、三档语义间距与落地交接**。

---

### 2.2 思考与工具调用「去折叠」状态设计

源码依据：`packages/desktop/crates/opencode-runtime/src/detail.rs`、`session-view/src/disclosure.rs`、`packages/ui/src/components/collapsible.css`。

OpenCode 将 Agent 执行过程细分为 **7 类**，每类支持 **独立成行（`Separate`）/ 归组（`Grouped`）/ 隐藏（`Hidden`）**，其中 `Shell`、`Edit`、`Thinking` 额外支持 **默认展开 / 折叠详情**：

| 预设档位 | Shell（命令） | Edit（读写改） | Thinking（思考） | Subagents | Tools（检索等） | Commentary |
| --- | --- | --- | --- | --- | --- | --- |
| `Everything` | 独立 + 展开 | 独立 + 展开 | 独立 + 展开 | 独立 | 独立 | 独立 |
| `Detailed` | 独立 + 展开 | 独立 + 展开 | 归组 | 独立 | 归组 | 独立 |
| `Compact` | 归组 | 归组 | 归组（活跃时滚动标题） | 独立 | 归组 | 独立 |
| `Quiet` | 隐藏 | 归组 | 隐藏 | 独立 | 隐藏 | 独立 |

**对青鸾「默认思考与工具调用去折叠」的关键启示**：
- 用户期望「默认去折叠」，意味着**打开对话或执行任务时，思考过程和工具调用步骤应直接可见、形成清晰的执行时间线**，而不是全部藏进一句「读取 2 次 · 命令 1 次」背后让用户每次手动点开。
- 但**「默认去折叠」绝不等于「铺满整屏的原始 JSON 和万行终端日志」**，合理的两层展开结构是：
  1. **步骤层（默认展开，去外层大折叠）**：思考块与每一条工具调用直接按真实时间顺序呈现在信息流中，带左侧细引导线、语义图标与实时状态指示；
  2. **内容层（按信息密度智能收放）**：
     - **思考块**：执行中实时展示（带限高柔和滚动或最新段落可见，或顶部提取小标题），结束后保持轻量展开或一键收起；
     - **工具调用行**：单行精简卡片/轨道直接呈现「图标 + 动作动词 + 目标路径/命令 + 状态/耗时」，仅把**冗长的终端输出、Diff 详情、完整 JSON 参数**保留为行内二级折叠（错误/需审批项自动展开）。
- 同时借鉴 `collapsible.css`：二级展开箭头平时隐藏（`opacity: 0`），悬停或已展开时淡入，大幅降低视觉噪音。

---

### 2.3 状态文字描述滚动动效（Vertical Masked Drum）

源码依据：`packages/ui/src/components/text-reveal.css`、`text-reveal-machine.ts`、`packages/desktop/crates/opencode-ui/src/roll.rs`、`drum.rs`、`session-view/src/working/steady.rs`。

OpenCode 的状态文字滚动之所以看着极其丝滑、不像普通上下翻页，核心靠 4 个精确参数：
1. **无回弹临界阻尼弹簧**：`duration = 0.36s, bounce = 0.0`（对应 Motion.dev `visualDuration = 0.30s`）。
2. **上下渐变羽化窗口（非硬裁切）**：在文字行上下各留 `8pt` 线性渐隐区（Web 侧 `17%` of `300%` 渐变遮罩），文字在静止位 100% 不透明，滚动切换时旧词穿过羽化区柔化离场、新词穿过羽化区柔化进场。
3. **宽度先导 + 前缀延续**：容器宽度同步弹簧过渡（速度 `0.78x`，约 `0.28s`），尾部留 `12pt` 横向羽化；若是同前缀增长（如「正在读取」→「正在读取 `sidebar.dart`」），直接原地平滑拉宽，不做无意义的垂直翻滚。
4. **防抖与最短驻留（`Steady` 状态机）**：
   - `STATUS_SETTLE = 250ms`：新状态必须稳定维持 `250ms` 才滚动更新，过滤掉毫秒级瞬态闪烁；
   - `STATUS_DWELL = 500ms`：已展示状态至少停留 `500ms` 再切下一条；
   - 紧急状态（等待审批、重试、停止中）立刻抢占，不排队。
5. **实时思考标题滚动**：当模型进入思考阶段，从思考正文中抽取最新加粗/标题短句，在「思考中」右侧以独立滚筒跟随更新（错峰 `30ms` 进场）。

---

### 2.4 任务执行闪烁 / 扫光动效（Shimmer + Soft Radar）

源码依据：`packages/ui/src/typography/text-shimmer/`、`packages/ui/src/components/spinner-radar.ts`、`packages/desktop/crates/session-view/src/working/sweep.rs`。

OpenCode 刻意避免廉价的整块呼吸闪烁，而是用**两件极克制的单色微动效**建立「正在执行」的生命力：

1. **文字柔光扫过（Text Shimmer / Sweep）**：
   - 底色为次级灰 `inkSecondary`/`muted`，一道 `140pt` 宽、边缘全软（`softness = 1.0`）的亮带以 **`145 pt/s` 恒定速度**从左向右扫过文字，峰值向主文字色混合 `85%`（等待人工/Shell 确认时加速到 `190 pt/s`）。
   - **相位连续（`finish_pass`）**：当状态文字滚筒切换新词时，正在扫过的高光带按当前位置和速度平滑扫完本趟，**不会闪一下跳回起点**。
   - **系统减少动效兜底**：开启 Reduce Motion 时直接定格为清晰高对比文字，不停留在半明半暗的中间帧。
2. **Soft Radar `5×5` 微点阵雷达指示器**：
   - `16×16` 逻辑像素网格内排布 `5×5` 圆角微点（点宽 `2pt`、间距 `3pt`），中心点常亮，外围两圈方环顺时针扫过一道带 `48%` 缓动拖尾的亮头（静默点透明度 `0.2`，循环周期 `1.8s`）。
   - **全局同相**：侧栏运行中会话、顶栏状态、信息流底部状态行、子代理卡片共享同一个时钟相位，多个并发任务同时在跑时视觉整齐统一、不乱闪。

---

### 2.5 延伸观察：输入框、玻璃效果与侧栏的系统配合

结合你上一轮提出的「侧栏、输入框、玻璃效果」，OpenCode 与现代桌面工作台的共性设计规律非常明确：

1. **玻璃效果必须有「真实底层内容」**：
   - OpenCode 在 `knobs.rs` 中将时间线延伸到输入框顶缘并用 `COMPOSER_FADE`（`20pt`）柔化边缘；仅在真正悬浮于滚动内容之上的层（如 `Frosted circle` 按钮或悬浮输入壳体）使用真实局部毛玻璃（`BackdropFilter`），**从不使用不透明彩色渐变假装玻璃**。
   - 对青鸾（Flutter 桌面端）而言：把 [conversation_stage.dart](../../apps/client/lib/features/chat/conversation_stage.dart) 从 `Column` 改为 `Stack`，让消息流真实滚过悬浮输入框下方（底部加等高 `padding` 保证末条不被遮挡），再给输入框壳体、回到底部胶囊、顶栏浮层施以**低饱和中性半透明 + 适度 `BackdropFilter`（如 `sigma 14~18`）+ 极细顶部 0.5px 镜面高光边**，同时保留 Intel Mac（Skia）或系统降低透明度时的自动实色优雅降级。
2. **输入框一体化收拢**：
   - 取消框内/框外两排割裂控件，将核心控制收拢为清晰的**单壳体 Dock**（队列/待选作为紧凑托盘无缝贴附在输入框上沿，参考 OpenCode `dock-surface="tray"`），且发送后保持连续输入体验、提供清晰克制的焦点边界。
3. **侧栏降噪与层级收放**：
   - 取消每行常驻 `...` 和每个工作区常驻 `×` 删除按钮，改为**悬停/聚焦渐显**；
   - 工作区分组支持**折叠/展开**与更清晰的层级缩进；
   - 弱化重复的默认助手头像列，改用轻量状态指示（运行中复用与信息流同相的 Soft Radar 微点阵）；
   - 顶部控件整合去硬框堆叠，支持侧栏可拖拽调宽。

---

## 3. Flutter 侧实现可行性与性能约束评估

以上机制在青鸾现有 **Flutter 3.50 + Material 3 + `super_sliver_list_fork`** 技术栈上**全部原生可实现，无需引入新的第三方渲染或动画库**：

| 能力 | Flutter 原生实现方案 | 关键性能与兼容性注意 |
| --- | --- | --- |
| 信息平滑下沉 | `Ticker` 驱动的自适应滴流器 + 段落行尾软显墨 + 临界阻尼行高弹簧 + `Handoff` 状态机；`ScrollNotification` 区分嵌套滚动 | 避免每次增量重建整篇 `MarkdownBody`（已可复用现有块级缓存思路，进一步按块稳定 key，只重算尾块） |
| 默认思考/工具去折叠 | 拆出独立 `ThinkingTimelineBlock` 与 `ToolStepRow`，默认直接渲染在轮次流中；保留偏好页「详细 / 紧凑」展示预设 | 保持长会话懒布局（Sliver），避免把所有工具长输出一次性全部撑开 |
| 状态文字滚筒 | `ShaderMask` 上下 `8px` 羽化 + `SpringSimulation(0.36s, ζ=1)` 纵向滚筒 + `AnimatedSize` 宽度先导 + `Steady`（`250ms/500ms`）状态机 | 全程基于组合层偏移，无文字重排；遵守 `MediaQuery.disableAnimationsOf(context)` |
| 扫光 + Soft Radar | `ShaderMask` 线性高光带（共享全局相位 `Listenable`）+ `CustomPainter` 绘制 `5×5` Soft Radar 点阵 | 单个共享 `AnimationController` 驱动全屏所有运行指示器，零多余 Widget 重建；Intel Skia 下纯向量绘制极轻 |
| 真局部玻璃 | `Stack` 让时间线贯穿输入框下方 + 局部 `ClipRRect` + `BackdropFilter` + 半透明中性色 + 顶部 0.5px 细高光 | 控制模糊区域仅限输入壳体/悬浮胶囊，不做全屏大面积实时模糊；Skia / 减少透明度模式下自动平滑回退到高质感半透明实色 |

---

## 4. 下一步建议路径

建议按「**先定系统设计 → 高保真可交互原型确认手感 → 同步规范 → 分阶段落地 Flutter**」推进，避免再走局部打补丁的老路：

1. **阶段 A：系统设计方案与可交互原型**
   - 统一敲定：空间布局（侧栏/顶栏/舞台/悬浮输入区）、玻璃材质令牌（深浅主题 + 降级规则）、信息流排版与默认去折叠的思考/工具模型、四大微动效精确参数（滴流、滚筒、扫光、Soft Radar）。
   - 输出一份可在浏览器直接体验的**高保真交互原型**（含模拟流式输出、平滑下沉、默认展开的思考与工具流、状态滚筒+扫光+雷达、真玻璃悬浮输入区、降噪侧栏、深浅主题切换），你亲自看手感并微调。
2. **阶段 B：同步设计规范文档**
   - 原型定稿后，同步修订 [design.md](../design.md) 与 [design-system.md](../design-system.md)，消除旧规范中「禁止毛玻璃」与「模拟玻璃」「默认全折」的规则冲突。
3. **阶段 C：Flutter 客户端分步重构落地**
   - 按模块拆 PR（如：① 空间层阶、真玻璃输入区与侧栏重构；② 信息流去折叠模型与视觉排版；③ 滴流平滑下沉 + 状态滚筒 + 扫光与 Soft Radar 动效），逐项实窗验手感与帧率。
