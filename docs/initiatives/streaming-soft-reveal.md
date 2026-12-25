# 助手信息流分批呈现与平滑下沉实施方案

状态：**待评审，未实施**。代码基线：`main@79f38ca`。本文是客户端施工单，不替代[产品设计规范](../design.md)和[视觉设计系统](../design-system.md)中的现行行为。

## 1. 要交付的体验

助手的第一段可用文字立即出现。之后客户端照常接收消息，等到一句话、一个短语或一行代码可以一起阅读时再更新正文。**只有刚增加的内容从稍高处淡入、向下落定。** 已经读到的字不反复变淡，整条消息不挪动。用户上滚时让出滚动控制权；结束、停止或出错时不再等动画。

以已挂载的正文 `已定位：` 为例，以下时间从显示层收到第一笔追加开始算，不是模型请求耗时：

| 时间 | 客户端收到的内容 | 窗口中看到的变化 |
| --- | --- | --- |
| 0、24、48 ms | 依次追加 `问题来自`、`信息流的刷新`、`方式。` | `已定位：` 保持原样，不逐字补齐 |
| 80 ms | 形成完整短句 | 一次排入 `问题来自信息流的刷新方式。`，只有这段新文字开始下沉淡入 |
| 112 ms | 追加 `我会` | 继续接收，不打断上一批，不提前启动下一次动画 |
| 136 ms | 收到完成消息，最终正文以 `我会调整。` 结尾 | 当次构建就显示最终全文，取消计时和未完成的动效，不再补播 `我会` |

**范围**：只处理当前会话末尾、正在生成的助手正式正文。思考摘要、工具、审批、重试、停止状态继续按真实事件显示。整窗材质、侧栏、顶栏、发射台、输入框、检视器、菜单和弹窗属于独立视觉设计任务；本项不改这些组件的外观，也不依赖任何玻璃效果。

## 2. 施工入口与现状

下文未写目录的 Dart 源文件均在 [`apps/client/lib/features/chat/`](../../apps/client/lib/features/chat/)，测试和专项路径相对 [`apps/client/`](../../apps/client/)。遇到行号变化按类名、方法名定位。

```text
Runtime session-events.ts → ChatNotifier._handleWsEvent
  ├─ message.delta → ChatDeltaBuffer → ChatState.withDeltas → applyCoalescedDeltas
  └─ message.start / message.complete → 先刷新增量，再由 reduceChatSessionEvent 处理
  → TimelineMessageItem.text                                 实际收到的正文
  → ConversationStage → MessageTimeline → TimelineMessageList
  → AssistantTurn → MessageBubble → AssistantMessageBlock
  → _StreamingMarkdownState._visible → MessageMarkdown              本次提交给 Markdown 的正文
  → _MessageMarkdownBody.build → _MessageBlocks               只负责新增范围的动效
  → ScrollMetricsNotification → MessageTimeline               按原阅读意图处理高度变化
```

| 已核对的代码 | 现状与问题 | 施工决策 |
| --- | --- | --- |
| [Runtime 事件桥](../../apps/runtime/src/agent/session-events.ts)、`chat_provider.dart`、`chat_delta_buffer.dart` | 接收层空闲后的首包立即下发，后续默认 24 ms 合并，非增量事件前先刷新。断连、加载详情也有刷新边界 | 原样保留。不能把接收周期改成 100 ms，也不在 Runtime 增加显示队列 |
| [`streaming_markdown.dart`](../../apps/client/lib/features/chat/streaming_markdown.dart) 的 `didUpdateWidget`、`_advance` | 每 48 ms 按剩余 UTF-16 长度估算步长，目标分三步赶上；连续小包仍会频繁改变正文 | 删除按长度追赶的逻辑，改为有截止时间的批次决策 |
| [`message_markdown.dart`](../../apps/client/lib/features/chat/message_markdown.dart) 的 `_MessageBlocksState` | 按顶层子项数量增加判断新块。同段追加通常不增块；`_animatedBlocks` 会保留已入场的索引 | 改为只记录当前批次。区分新块和已存在段落的新增字形 |
| `flutter_markdown_plus` 1.0.12 的 `lib/src/widget.dart`、`builder.dart` | `data` 或样式变更会触发整篇解析；插件会合并相邻行内片段，生成可选文字和独立间距。源码偏移不等于屏幕文字偏移 | 保留单个 `MarkdownBody` 和现有 GFM 渲染。动画帧不得修改 `data`，不把每批切成一个 Markdown 文档 |
| `message_timeline.dart`、`timeline_smooth_scroll.dart` | 已有懒布局、阅读锚点、连续阻尼跟随和滚轮中断；显示层晚于消息状态更新 | 继续用实际布局尺寸变化驱动跟随，不新增滚动控制器 |

**不要把本地成果当成主干代码。** 主干的 `StreamingMarkdown` 仍只有 `animate`，关闭动效会连带绕过滚动合并。未合并的性能工作树 `qingluan-latency` 已拆出 `streaming` 与 `reducedMotion`，并合并设置返回期间的刷新；`qingluan-glass` 包含这部分修改。两者仍按 48 ms 和三步追赶，均不是本方案的实现。

开工时从最新 `origin/main` 建具名分支和独立工作树，先核对以上差异。已有本地集成改动时逐段对照，保留 `onQuote` 成功回执、审批卡键及草稿保护，不整文件覆盖。下文列出了不依赖本地工作树也能实施的行为和用例。

## 3. 功能分工与施工顺序

| 编号 | 功能 | 主要改动 | 依赖与完成标志 |
| --- | --- | --- | --- |
| S1 | 区分实时正文、历史快照与终态 | `chat_models.dart`、`chat_event_reducer.dart`、`timeline_message_list.dart`、`assistant_message_block.dart` | 先做。只有真实追加可进入批处理，减少动效不等于停止接收 |
| S2 | 自适应分批、字素与自然边界 | 新增 `streaming_batch.dart`，替换 `streaming_markdown.dart` 的计时逻辑 | 纯决策可与 S1 并行。慢流有截止时间，快流不积压 |
| S3 | 滚动、设置返回、减少动效 | `streaming_markdown.dart`；复用 `timeline_smooth_scroll.dart`、`lib/app/router.dart` | 接在 S1、S2 后。先验收无动画的显示节奏和阅读位置 |
| S4 | 新段落、标题等整块下沉 | `message_markdown.dart` 的 `_MessageMarkdownBody`、`_MessageBlocksState` | 与 S2 约定显示参数后可并行。只有新增块参与当前动画 |
| S5 | 同一段内新文字下沉 | 新增 `streaming_text_reveal.dart`，由 `_MessageBlocks` 接入 | 先用普通段落验证局部绘制，再接 S4 的同一个动画时钟；不能只做新段落 |
| S6 | 列表、代码、链接及选择行为 | `message_markdown.dart`、`message_code_block.dart`、`message_links.dart`、`message_image.dart` | 主要是复用和回归。复杂结构不能准确分区时只合批，不移动旧内容 |
| S7 | 跟随最新、离底阅读、查找与切换 | `timeline_smooth_scroll.dart`；核对 `message_timeline.dart`、`timeline_find_scroll.dart`、`conversation_stage.dart` | S3～S6 联调。不抢滚动、不重复跟随、不重播历史 |
| S8 | 回归与交付 | 第 8 节列出的测试、设计说明和本地应用 | 行为检查与原生手感分开记录，不以构建成功代替体验验收 |

S2、S4 分别负责「何时更新文字」和「如何绘制文字」。`StreamingMarkdown` 的改动由同一人合入，避免两套计时器；S4、S5 共用一个动效实现，不保留旧版块动画并行播放。

## 4. S1：确认哪些内容可以等待

### 4.1 区分来源，不猜测消息状态

1. `chat_models.dart` → `TimelineMessageItem`：增加仅客户端使用的 `bool textFromDelta`，默认 `false`，不读取或写入 JSON。`copyWith` 只改思考、工具等字段时保留该值；换成其他来源的正文时重置。它表示**最近一次正文的来源**，不表示任务是否运行。
2. `chat_event_reducer.dart` → `applyCoalescedDeltas()`：只在实际拼接 `kind == 'text'` 的分支置 `true`，不改变原拼接顺序、过滤或阶段更新。`message.start`、`message.complete` 从原有消息构造路径得到 `false`。`chat_detail_merge.dart` 的详情重建也按快照处理；保留原来的忙碌会话合并规则。这样，同一 ID 的较长快照即使以旧文开头也不会被当作一批新字；完成事件缺少 `stopReason` 时也能立即收尾。
3. `TimelineMessageList._buildItem()`：保留 `connected`、选中会话为 `SessionRunStatus.running` 和 `identical(message, rows.last.last)` 的判断，再要求 `message.textFromDelta`。不要改用 `isBusy`，它还包括等待审批和停止中。
4. `MessageBubble.build()` 保留 `streaming && !searchMatched` 与 `ValueKey((sessionId, message.id))`。`AssistantMessageBlock.build()` 将 `animate` 拆成 `streaming: streaming && msg.stopReason == null && !msg.hasError`、`reducedMotion: MediaQuery.disableAnimationsOf(context)`。已有拆分则直接复用。`text`、`onOpenHtml` 和页脚数据源不变。

只传正文来源，不把动画进度、显示游标、计时器或缓存写进 Riverpod。`chat_provider.dart`、`chat_event_reducer.dart` 和 `message_timeline.dart` 在基线分别为 457、453、440 行；不向这些文件加入显示算法。事件归并处只标记来源，若职责扩大，按[工程规范](../development.md)先拆分。

### 4.2 `StreamingMarkdown` 的更新顺序

| 触发条件，按优先级处理 | 显示动作 |
| --- | --- |
| 首次挂载、空正文首次变为可显示文字、历史懒加载、切回会话 | 直接以当前安全正文初始化，无动画、无计时器 |
| 不再流式、搜索命中、断连、停止中、完成、失败、取消或 `toolUse` 结束本条消息 | 取消待办，立即用当前消息全文替换；动画归位。即使新旧 `widget.text` 相同也执行，因为 `_visible` 可能还没跟上 |
| 正文缩短或不再以**上一份收到的正文**开头 | 丢弃旧批次，直接采用新快照。不能只与 `_visible` 比，否则可能补回已撤销的字 |
| 正文不变，仅主题、折叠状态、工具或父组件重建 | 不开新批次，不重启动画；动效偏好、路由可见性变化单独处理 |
| 同一消息持续追加 | 按 S2、S3 处理；只更新本地显示前缀，不回写消息 |
| 组件销毁 | 取消 `Timer`，解除滚动和动画监听，释放控制器和临时绘制资源；旧回调不得访问下一个会话 |

停止按钮的请求回执不是任务终态。界面按现有 `session.status` 和消息事件收尾，不伪造 `aborted`。完成正文可能与此前增量不同，以状态层最后给出的正文为准，不能把完成消息再拼一遍。

## 5. S2、S3：短暂缓存，整批提交

### 5.1 批次规则

`streaming_batch.dart` 只放时间、字素阈值和纯决策函数 `decideStreamingBatch()`。输入为 `target`、`visibleEnd` 和本批到达的检查点，返回 Dart 记录 `({int end, Duration? nextAt})`。`end` 是本次展示前缀的 UTF-16 结束偏移，不变表示继续等；`nextAt` 是相对本批起点的下一个检查点，`null` 表示本批结束。这里不持有 `BuildContext`、`Timer` 或消息列表。

初始参数如下。时间从**最早一笔尚未显示的追加**进入组件起算，不含接收层 24 ms 窗口、主线程阻塞或屏幕刷新等待。新字到达只能更新目标，不能把截止时间往后推。

| 检查点 | 决策，按表内顺序执行 |
| --- | --- |
| 80 ms | 积压达到 40 个字素时整批赶上，不按 40 字硬切。否则优先取含正文的完整行，或累计至少 12 个字素后的最后一个句末或短语边界。边界后若还有零散文字，先提交到该边界，余下部分在原批的 180 ms 截止点补齐。没有合适边界则等到 120 ms |
| 120 ms | 仅处理 80 ms 未提交的批次。已有至少 12 个字素、完整短句或完整行时提交；只有零散短字、未完的结构标记时继续等。此时不再人为切出一小段尾巴 |
| 180 ms | 普通显示的最晚检查点。一次提交全部已收到的安全正文，不为凑字数、等句号或等围栏闭合继续等待 |
| 240 ms | 只用于 S3 的手动滚动或返回转场。整批赶上，不播放积压动画。这个上限独立于普通批次时长，不是五个新的 80～120 ms 周期 |

- 12～40 是阅读节奏的目标，不是数据截断上限。用待显示源文本的非空白字素估算，不为精确统计屏幕字符再跑一次 Markdown 解析。只检查新尾部，达到快速赶上阈值即可停止计数。
- 通过既有 `CharacterRange.at(target, visibleEnd)` 和 `moveNext()` 取得合法边界。候选优先换行、`。！？`、英文句末及其紧随的闭引号；逗号、分号、单词间空格可作短语边界。不要在数字小数点、网址或连续反引号中强拆。结构不确定时等待下一检查点，不自行补齐 Markdown。
- 流式目标末尾若只有 UTF-16 高代理，沿用 `_target` 暂扣这一单元，低代理抵达后再展示。若后续组合音标、肤色或零宽连接符扩展了已显示的最后一个字素，按新完整字素更新，受影响处不重播。不能预知未来的增量，只保证不主动切开当前已知字素。
- 突发长文只交给 Markdown 一次，不为了营造流式感拆成多屏动画。源文本中的缩进、空行、围栏和尾随空格必须原样保留。不能对实际展示的字符串 `trim()`。

### 5.2 `streaming_markdown.dart` 的具体替换

删除 `_interval`、`_catchUpSteps`、`_step`、`_deferredTicks` 及不再需要的 `dart:math`。保留 `_visible`、`widget._target` 和至多一个一次性 `Timer`。将 `_target` 的代理对保护条件从 `animate` 改为 `streaming`，不要用 `reducedMotion` 控制。另记本批检查点、是否受交互保护以及本批可用的入场距离。不要另存一份逐包字符串队列。

```text
收到更新：
  工作台不可见 → 取消显示计时和动效，等恢复时读取最新状态
  先处理 4.2 的直出与重置条件；若没有待显示内容，不安排计时
  已受保护或正在滚动、返回 → 以原批起点锁定 240 ms 检查点
  否则若减少动效 → 立即直出
  否则若有新内容且没有计时器 → 安排 80 ms 检查点

检查点到达：
  清除当前计时器引用，读取最新目标；重新检查流式资格和交互状态
  受保护且未到 240 ms → 只安排剩余等待时间，不能从此刻再等 240 ms
  已到保护截止点 → 无动效直出全部
  否则 → 执行批次决策；仅当 end 前进时更新 _visible 和本批动效参数
  若仍有余量 → 按 nextAt 继续本批；否则清掉本批状态，空闲时不轮询
```

在 `didUpdateWidget` 中直接修改本次构建要用的字段，定时回调真正提交新内容时才调用 `setState`。回调读取 `widget._target`，不捕获设置计时器时的旧文本。用检查点差值安排下一次计时，例如从 80 ms 转到 120 ms 只再等 40 ms；期间进入保护只标记，不因新包取消重排。每批最多一次自然切分；有余量但后续没有任何新事件，也必须按时补齐。

### 5.3 交互保护

| 场景 | 代码入口与做法 | 不允许的结果 |
| --- | --- | --- |
| 鼠标滚轮、触控板、拖动 | `isReadingTimeline(Scrollable.maybeOf(context)?.position)` 在入批和检查点都检查；复用现有 96 ms 滚轮静默期。进入保护后本批只在原 240 ms 截止点合并一次；正在播放的文字直接落定 | 每个滚轮事件重置计时，或把自动跟随误当手动阅读 |
| 系统减少动效 | 正常阅读立即显示，不做 80～180 ms 的节奏等待；手动滚动和返回保护仍有效。开关切换时停止正在播放的动画 | 用 `!reducedMotion` 关闭整条性能优化路径 |
| 设置完全覆盖 | 保留 `lib/app/router.dart` 的父子路由。Riverpod 3.5.0 会随 `TickerMode` 暂停不可见消费者的订阅；组件在 `didChangeDependencies` 检查 `TickerMode.valuesOf(context).enabled`，主动取消已排好的显示计时。隐藏不等于断连 | 误认为停用 ticker 会自动取消 Dart `Timer`，或为隐藏页新开消息监听 |
| 从设置返回 | 恢复时比较最新目标与 `_visible`，不能只等下一条增量。`ModalRoute.of(context)?.secondaryAnimation?.status == AnimationStatus.reverse` 时合并本次返回和转场内追加，触发后锁定本批保护。没有转场则直接对齐恢复的快照。终态在可见后的首次构建优先直出 | 退出 160 ms 转场时多次重解析，或按积压字数慢慢回放 |

## 6. S4～S6：把动画限制在新内容上

### 6.1 动效契约

`StreamingMarkdown → MessageMarkdown → _MessageMarkdownBody → _MessageBlocks`：将 `animateNewBlocks` 替换为可空的本批 `revealDistance`，单位为逻辑像素。`null` 表示静态显示或立即落定；有值也只有 `text` 确实追加时才开始新动画。未提交的增量不能清空或重启正在播放的批次。

| 项目 | 首版取值与实现 |
| --- | --- |
| 时长和曲线 | 复用 `lib/app/tokens.dart` 的 `QingluanMotion.standard`（160 ms），本效果用 `Curves.easeOutCubic`，不修改全局曲线 |
| 位移与透明度 | `p = curve.transform(t)`，`dy = -distance × (1 - p)`，`opacity = p`。普通距离 4 px，自动跟随活动中 2 px；无横移、缩放、弹跳或模糊 |
| 布局 | 先按本批最终文字排版，再改变绘制位置和透明度。不能逐帧改变高度、行距、外边距或列表偏移 |
| 连续到批 | 一条活动回复共用一个按需创建的 `AnimationController`。下一批到达时上一批立即按最终位置绘制，替换目标后从零开始新批；不排队，不让上一批跟着归零 |
| 取消 | 终态、替换、减少动效、手动阅读、隐藏及用户开始选择时立即落定。完成后释放本批范围和临时绘制数据；历史消息不启动 ticker |

### 6.2 S4：新段落和结构块

1. 在 `_MessageBlocksState.didUpdateWidget()` 删除长期累积的 `_animatedBlocks`。只在可动画的纯追加中计算本次新增的顶层范围；保存上一批末块作为交界。插件将间距作为 `SizedBox` 返回，保留其布局但不播放动画。
2. 新增段落、标题、独立引用和新列表组按实际块共同入场，不逐项错峰。若一次提交既补完旧段又新开一段，旧段交给 S5，新块走本节，互不重复。表格成形、标题重解释等导致旧块结构改变时，不仅凭数量增长就给旧内容套动画。
3. 用稳定的子树和共享进度做局部 `Transform.translate`、`Opacity`，把插件生成的块传给 `AnimatedBuilder.child` 或等价的绘制层。不要用批次号重建旧块，不要在动画结束时因移除包装而重置代码折叠或焦点。禁用整篇 `AnimatedSwitcher`、整条消息淡入和每块独立控制器。

### 6.3 S5：同一段追加，不能让整段再落一次

这是本项与主干已有动效的关键区别。先验证 `已定位：` 后追加一整句，再验证同段换行。两种情况都要看到局部入场，不能用新增空段落代替。

1. **确定范围。** 在 `streaming_text_reveal.dart` 用 `StreamingTextReveal`（`SingleChildRenderObjectWidget` / `RenderProxyBox`）包住流式正文末尾的普通文本块，保留插件原有子树。自首次显示就记录该块实际渲染的纯文本，不保留旧控件引用。新文字严格以前文开头、样式与排版条件稳定时，用两者的 UTF-16 长度形成 `TextSelection`。不要拿 Markdown 源码长度给 `**粗体**`、链接或转义后的可见文字定位。
2. **取得真实位置。** 仅在新批完成布局后的首次绘制时，在该块内定位唯一的 `RenderEditable`，用 `getBoxesForSelection()` 取得新增范围逐行矩形，转换到本块坐标。不得遍历整条时间线或依赖插件私有类、固定子节点下标。
3. **只画新增区域。** 对普通单一样式文本，通过 `getLineAtOffset()` 确定受影响的实际行，保留行内前文供字形排版。按 `RenderEditable.text` 的样式、方向、缩放和行距，用临时 `TextPainter` 排版这些行，核对新增矩形后再启用效果。通过 `PaintingContext.pushClipPath` 将新增区域从原控件的绘制范围中扣除，前文照常绘制；临时画笔只画裁出的新字，再施加位移和透明度。动画监听只触发 `markNeedsPaint()`，不逐帧排版，不对整篇建立离屏图层。完成帧移除裁剪，直接绘制原控件并释放画笔。
4. **保持可操作。** 绘制层不增加第二个 `SelectableText`、语义节点、焦点或手势识别器。按下指针、开始选中、宽度或文字缩放变化时先结束局部效果，让原控件按最终位置接收操作。不得缓存上一次解析产生的链接识别器。
5. **明确降级。** 多个可选区域、混合方向、嵌入图片、字素跨越旧边界、旧文被 Markdown 重解释、几何不一致或已有活动选区时，本批直接显示，不把整段改成淡入。先核对普通中文、英文和跨行段落确实走到局部绘制；若这些场景只能降级，S5 就没有完成。若额外排版造成实测回退，暂停该绘制方案，保留合批成果并记录问题，不把静态追加当成已验收的下沉效果。

### 6.4 S6：不同内容的呈现方式

| 内容 | 实施方式与保留行为 |
| --- | --- |
| 普通正文、标题 | 同段走 S5，新块走 S4。孤立的 `#`、`-`、序号前缀优先等正文，最长不超过普通截止点 |
| 列表、任务项、引用、表格 | 优先在完整行处提交。已有列表追加一项不重播整个列表；不能独立识别新增项时按批静态更新。保留编号、复选标记、引用边线和表格横滚 |
| 围栏代码、长代码 | 优先随完整行更新；很长的单行按截止点呈现。不要逐字高亮或让整个旧代码框移动。复用 `_CodeBlockBuilder`、`MessageCodeBlock`、`_NumberedCodeSourceState._resolveSpan()`；保留 24 行折叠、48,000 字符高亮上限、行号、换行偏好和完整源码复制 |
| 链接、图片、HTML | 保留 `openMessageLink` 的确认逻辑、`ExternalMessageImage` 的主动加载、`onOpenHtml` 的点击时快照。不能拆开链接后重新绑定、自动访问资源或让已打开的产物随正文变动 |
| 思考、工具、审批、错误 | `AssistantTurn`、`TurnActivityBar._activityLabel()`、`_RollingPhase`、审批卡和 `MessageOutcomeBanner` 不接入正文计时器。工具开始、等待审批或停止不能等正文动画结束才显示 |

## 7. S7：滚动和阅读位置

- **自动跟随**：在 `timeline_smooth_scroll.dart` 的 `isReadingTimeline()` 旁增加 `isFollowingTimeline(ScrollPosition?)`，沿用相同的类型判断，读取 `isFollowingEnd`，供 S4 选取距离。只读活动，不用 `extentAfter == 0` 代替跟随意图。保留 `LinearWheelScrollController.followToEnd()`、`_FollowEndMotion` 的连续收敛和约 300 ms 驻留。
- **高度变化**：`_MessageTimelineState.didUpdateWidget()` 接收到消息时，正文可能尚未显示。提交后由 `_onMetricsChanged()` 处理外层纵向高度变化，`_followToLatest()` 复用同一滚动活动。子组件不得每批调用 `jumpTo`、`animateTo` 或 `ensureVisible`，也不按动画帧发滚动通知。
- **用户接管**：保留 `_onWheelDelta()`、`_onUserScroll()`、`cancelFollow()`。在活动入场期间监听当前 `ScrollPosition.isScrollingNotifier`，结合 `isReadingTimeline()` 判断是否应立即落定；更换位置或销毁时解绑。手势结束只恢复普通合批，不擅自恢复自动跟随。离底后沿用 `preserveTimelineReadingAnchor()` 和「有新内容」，用户回到底部后再按原偏好跟随。
- **查找和会话切换**：`ConversationStageState._syncMatches()` 按消息原文搜索，不按 `_visible` 搜索。命中尚未显示的文字时先直出该消息，再由现有 `_navigate()` 定位；关闭查找不补播。保留 `MessageTimeline` 的会话键、`AssistantTurn` 的消息键和 `SuperSliverList.separated` 懒挂载，切回会话从当前正文及原锚点恢复。
- **不扩大优化范围**：`_updateRows()`、`groupTimelineMessages()`、`timelineTurnAnchors()` 仍可能随接收批次执行。本次减少的是正文显示更新，不等于消除了所有列表计算。除非复测定位到这些函数，不新增全局缓存、增量索引或调度框架。

## 8. S8：验证与交付

### 8.1 只验证有回归风险的行为

| 入口 | 需要保留或调整的断言 |
| --- | --- |
| `test/chat_event_reducer_test.dart`、`test/chat_provider_race_test.dart` | 正文增量与思考交替，工具更新不丢正文来源；同 ID 较长快照和无 `stopReason` 的完成消息按非增量处理。保留合并顺序和终态覆盖 |
| `test/assistant_streaming_test.dart` | 替换「50 ms 已显示一部分、再过 50 ms 继续增长」等旧三步追赶断言。以第 1 节时序、短尾到 180 ms 自行补齐、突发长文一次赶上、连续来包不顺延为准。保留 `👩🏽‍💻`、`é`、`🇨🇳`、跨包代理对、非前缀修正、销毁和最终全文相等 |
| `test/workbench/streaming_text_motion_test.dart` | 按 S1 更新构造参数，分开验证新段和同段。检查开始、中间、结束三帧的新增范围、位移和透明度，旧文坐标不变。同段要检查局部绘制指令，不能只测 `EditableText` 的左上角，它本来就不应移动。后批覆盖前批不重播。动画帧之间 `MarkdownBody.data` 不变。减少动效滚动中，正文相同但转为终态仍立即补齐 |
| `test/message_rendering_test.dart`、`test/message_links_test.dart` | 校验右键、全选、复制、链接、窄窗换行、列表和代码折叠。静态渲染沿用原测试，新增检查集中在流式转静态的交界 |
| `test/workbench/timeline_smooth_follow_test.dart`、`conversation_find_test.dart`、`timeline_ruler_test.dart` | 连续追加不重启跟随；轻滚离底后不被拉回；查找可命中尚未展示的正文；切会话、返回最新和关闭自动跟随均保持原行为 |
| `tool/conversation_latency_test.dart` | 同一份 1000 轮、末条 80 段、30 次滚动与追加的场景覆盖普通和减少动效。保留 1～3 次显示更新的检查，目标接近既有 1 次；停滚后无缺字，不改变原阅读位置 |
| `tool/settings_streaming_test.dart`（主干需补入） | 设置完全覆盖时追加 30 次，显示更新 0 次；返回的 16 个 16 ms 模拟帧内前 12 帧继续追加，目标仅更新 1 次。核对工作台实例相同、阅读偏移误差不超过 1 px、下一批继续显示 |

`qingluan-latency` 已有后两项的双模式与返回场景，可对照复用。主干[进度记录](../progress.md)中的 9 次降至 1 次以及本地减少动效的 21 次降至 1 次、返回的 4 次降至 1 次，都是**旧实现的 Widget 场景记录**。统计的是 `MarkdownBody.data` 的变化次数，不是原生帧率，也不是本方案的实测成绩。

### 8.2 推荐执行顺序

1. **S1～S3**：先让数据按新节奏显示，验证来源、边界、普通和减少动效下的滚动及设置返回。若终态缺字或计时不断顺延，不进入动效调试。
2. **S4～S6**：分别看新段、同段、代码和混排。既要验证新字在动，也要验证旧字不动。不要用静态截图或只检查最终字符串代替中间帧。
3. **S7～S8**：在同一份长会话里验证跟随、上滚、查找、切换和设置返回。若出现回退，先区分正文提交次数、Markdown 解析、额外段落排版和滚动活动，再针对实际耗时调整。

在 `apps/client` 下使用仓库锁定的 Flutter 与 Dart，准备依赖、格式化实际改动文件后，按阶段选用以下命令。后一个专项需先按表补入，不能在裸主干直接调用。

```sh
flutter analyze
flutter test --no-pub test/chat_event_reducer_test.dart test/chat_provider_race_test.dart test/assistant_streaming_test.dart
flutter test --no-pub test/workbench/streaming_text_motion_test.dart test/message_rendering_test.dart test/message_links_test.dart
flutter test --no-pub test/workbench/timeline_smooth_follow_test.dart test/workbench/conversation_find_test.dart test/workbench/timeline_ruler_test.dart
flutter test --no-pub --concurrency=1 tool/conversation_latency_test.dart tool/settings_streaming_test.dart
```

### 8.3 文档同步与实机交付

- 实施后同步 [产品设计「对话内容与滚动」](../design.md)、[视觉设计系统 4.3](../design-system.md)、[设计 QA 清单 E](../handoff/design-qa-checklist.md) 和[开发进度](../progress.md)。替换旧的「五个 48 ms 周期」「加速追赶」描述，写清同段动效的适用范围、降级条件和未验证项。协议、版本和发布记录不因本项变更。
- 按[客户端构建说明](../../apps/client/README.md)准备同架构 Bun 和内置 Runtime，在 macOS Intel 实施工作树的 `apps/client` 运行 `flutter build macos --release`。核对应用和包内 Runtime 的架构、可执行文件及签名，提供 `build/macos/Build/Products/Release/qingluan.app` 的实际绝对路径，不覆盖安装版，不代用户启动。
- 用户在独立应用里用真实模型生成含长段中文、列表和代码的回复：先看同段是否成批下沉，再用触控板上滚并停留、选择复制、从设置返回、回到底部，最后中途停止一次。重点是**没有逐字追赶感、正文不闪、滚动跟手、返回不回放、停止不拖尾**。原生体验未确认前，进度只写已完成的检查，不写「手感已通过」。
