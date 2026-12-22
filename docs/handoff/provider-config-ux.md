# 模型服务商配置体验重构（设计提案）

状态：**目录、详情与部分目录能力解析已实现，完整向导、能力实测和 OAuth 未实现**。下文保留原提案，不代表排期或验收结论；配套原型见 [模型服务商配置原型](../prototypes/qingluan-provider-config-draft.html)（示例数据，不连接真实服务）。

- 当前实现：随包品牌 SVG、宽窗列表和连接详情、窄窗分级浏览、目录能力及来源展示。服务商详情可直达筛选后的全局列表。全局默认设置与跨服务商筛选已移至独立「模型」页。自定义端点沿用添加弹窗，按模型应用目录规格，仅由用户补充缺少的上限；实现位于 `apps/client/lib/features/settings/provider_*.dart` 与 `apps/runtime/src/settings/model-directory-capabilities.ts`。
- 目录解析当前读取已核实的 OpenRouter 与 Gemini 字段；未解析到的字段仍需确认或手动填写，不猜测模型能力。Ollama `api/show` 需要逐模型请求，尚未接入批量目录刷新。

## 1. 目标与范围

- 目标一：用户能在不查阅文档的情况下认出服务商。44 个 Pi 内置服务商目前只有文字条目，无法快速区分。
- 目标二：从「打开设置」到「能用模型发起对话」的路径收敛为：选服务商 → 填密钥 → 选模型 → 完成，四步内完成，不需要理解 API 类型、目录协议等概念。
- 范围：设置 → 模型服务（目录页、详情页、连接向导）与服务商图标体系。
- 不在本次范围：助手与资源管理、远程与移动端、模型目录自建、配置导入导出、OAuth 浏览器登录（Pi 已具备该能力，列入 v1.1）。

## 2. 现状与问题

| 现状 | 位置 | 问题 |
| --- | --- | --- |
| 左列 200px 纯文字条目，标题 + 「已配置 · N 个模型」 | `features/settings/provider_navigation.dart` | 44 个内置服务商无法靠图形识别；条目与分组混排，已配置服务商靠排序置顶 |
| 目录页与详情页左右分栏，详情内再用分段控件切「模型 / 连接」 | `providers_pane.dart`、`model_service_header.dart` | 认证状态、检测结果、模型数量分散在三处；服务商一多，左列成为滚动瓶颈 |
| 添加服务商需手填 ID、名称、API 类型、地址、目录协议 | `provider_dialogs.dart` | 用户要先知道服务商 ID 与接口类型才能填；多数场景其实只是「填一个密钥」 |
| 密钥保存、连接检查、模型导入分散为独立动作 | `provider_detail_panel.dart`、`models_pane.dart` | 保存后不知道是否可用；连接检查结果只在页脚一行文字 |
| 无「获取密钥」「控制台」入口 | — | 用户要自己去官网找密钥 |
| 无 OAuth 登录 | — | Pi 已为 10 个服务商提供 OAuth 能力（anthropic、openai、openai-codex、github-copilot、google-ai-ultra、kimi-coding、meta、openrouter、radius、xai），订阅制账号无法接入 |
| 首次无模型时只有发射台一条跳转文案 | `features/chat/launch_pad.dart` | 没有就近的配置入口，也没有服务商推荐位 |

## 3. 参考与取舍

以下结论基于 2026-12-17 实际访问的公开资料。

| 来源 | 公开做法 | 青鸾取舍 |
| --- | --- | --- |
| [OpenCode 文档 · Providers](https://opencode.ai/docs/providers/) | 内置服务商与模型目录来自 models.dev；先 `/connect` 选服务商填凭据，再 `/models` 选模型；订阅登录与 API Key 并列 | 采用「先连服务商、再选模型」的两段式；不引入 models.dev 作为在线依赖，目录仍以 Pi 为准 |
| [Roo Code 文档 · OpenAI Compatible](https://docs.roocode.com/providers/openai-compatible) | 选服务商 → 填 Base URL、API Key、Model ID，按服务商给出字段与说明 | 采用「按服务商给不同字段」的做法；模型 ID 改为目录勾选优先 |
| [models.dev API](https://models.dev/api.json) | 330 个服务商的元数据：环境变量名、API 根地址、文档链接、模型清单 | 只作为客户端展示元数据的参考来源，不在运行时联网拉取，不替代 Pi 目录 |
| [@lobehub/icons-static-svg](https://github.com/lobehub/lobe-icons) 1.107.0（MIT） | 1000+ 品牌 SVG，含彩色与单色变体 | 采用为图标来源；仅收录实际使用的品牌，随仓库 vendor，不联网加载 |

## 4. 方案

### 4.1 信息架构

```
模型服务（目录页）
  ├─ 已连接 / 模型厂商 / 聚合与网关 / 订阅与计划 / 兼容端点 / 自定义
  ├─ 服务商详情页
  │    ├─ 模型（默认）
  │    └─ 连接
  └─ 连接向导（选服务商 → 填凭据 → 选模型 → 完成）
```

与现行「左列表 + 右详情」相比改为「目录页 + 详情页」：图标卡片需要横向空间，44 个服务商用两列文字列表在 900px 最小窗口下几乎不可用；详情页则获得完整宽度承载模型表。当前设置工作台已是「导航 + 内容页」两栏，目录页与详情页在导航之下切换，不需要新增一层壳。

底部常驻的全局默认模型与思考深度（`model_defaults_card.dart`）保留在目录页底部，详情页通过模型行的星标直接设为默认。

### 4.2 目录页

- 顶部一行：标题「模型服务」、搜索框（按名称与 ID 过滤）、「添加服务商」主按钮。
- 分组顺序：已连接 → 模型厂商 → 聚合与网关 → 订阅与计划 → 兼容端点 → 自定义。分组是界面分类，不是推荐排序。
- 卡片内容：品牌图标、名称、状态点 + 状态文案、模型数、启用开关（仅已连接服务商显示）。
- 状态文案：已连接 / 已停用 / 未配置 / 连接失败。状态点与文案同时出现，不只靠颜色。
- 未配置服务商显示「内置 N 个模型」，表示 Pi 目录中的数量，不代表可调用。
- 一个服务商都没有时，顶部显示一行提示「尚未连接模型服务商，选择一个服务商并填入密钥后即可开始对话。」，不做推荐位与营销文案。
- 「添加服务商」进入连接向导，可在向导第一步更换服务商。

### 4.3 图标体系

- 来源：`@lobehub/icons-static-svg` 1.107.0（MIT），随仓库 vendor 到 `apps/client/assets/brands/`，附来源版本与许可说明；不联网加载。
- 单色图标使用 `currentColor` 着色，随深浅主题变化；彩色图标按原样渲染，置于白色底容器，保证深色主题下同样清晰。
- 尺寸：外框 28×28，圆角 6（`QingluanRadius.sm`），内部图形 18×18；详情页头部 40×40、内部 24×24。
- 回退：没有品牌图形的服务商（如 `radius`）显示名称首字，不臆造图形；`xiaomi` 等以文字商标为主的品牌同样使用首字，避免小尺寸下不可辨认。
- 自定义服务商：按基础地址主机名匹配已知品牌域名（如 `api.deepseek.com` → DeepSeek），只在完全匹配时生效，否则使用首字。
- 品牌图形归各品牌方所有，仅用于标识对应服务商，许可与归属说明写入资产目录与 README。原型阶段的内联图标与许可文本见 `docs/prototypes/provider-icons.js` 与 `docs/prototypes/provider-icons.LICENSE`。

服务商与图标映射（Pi 内置 44 个）：

| 分组 | 服务商 ID → 图标 |
| --- | --- |
| 模型厂商 | `amazon-bedrock`→Bedrock、`ant-ling`→Ant Group、`anthropic`→Claude、`azure`→Azure、`baseten`→Baseten、`cerebras`→Cerebras、`deepseek`→DeepSeek、`fireworks`→Fireworks、`github-copilot`→Copilot、`google`→Gemini、`google-vertex`→Google、`groq`→Groq、`huggingface`→Hugging Face、`meta`→Meta、`mistral`→Mistral、`nvidia`→NVIDIA、`typesafe`→TypeSafe、`kimi-coding`→Kimi、`minimax`/`minimax-cn`→MiniMax、`moonshotai`/`moonshotai-cn`→Moonshot、`openai`→OpenAI、`qwen-token-plan*`→Qwen、`together`→Together、`xai`→xAI、`xiaomi*`→首字、`zai`/`zai-coding-cn`→Z.AI |
| 聚合与网关 | `openrouter`→OpenRouter、`vercel-ai-gateway`→Vercel、`cloudflare-ai-gateway`/`cloudflare-workers-ai`→Cloudflare |
| 订阅与计划 | `openai-codex`→OpenAI、`google-ai-ultra`→Gemini、`opencode`/`opencode-go`→OpenCode、`radius`→首字 |

### 4.4 连接向导

单弹窗三步，560px 宽，步骤条显示进度。任一步失败都保留已填内容，可原地修正后重试。

1. **连接**
   - 服务商摘要：图标、名称、地址、可用认证方式（API Key / 浏览器登录，后者仅在 Pi 提供 OAuth 时可选，且 v1.0 标记为未实现前不展示）。
   - 密钥输入：默认掩码，可切换明文；旁置「获取密钥」链接，跳转服务商控制台（使用系统浏览器打开）。
   - 环境变量提示：显示该服务商的环境变量名（例如 `ANTHROPIC_API_KEY`），并说明已从环境读取时不必再填。环境变量名来自 Pi 暴露的常量，实现时逐个核对。
   - 「测试连接」：调用现有 `POST /api/providers/:id/check`，展示成功/失败与耗时；失败给出可执行的原因，不显示原始异常。
2. **选择模型**
   - 内置服务商直接使用 Pi 目录；自定义服务商用现有 `POST /api/providers/discover` 拉取目录。
   - 列表按目录顺序展示名称与 ID，目录只返回 ID 与名称时标注「能力待确认」，不猜测上下文长度与思考档位。
   - 支持搜索、全选、清空；默认不预勾选，用户确认后再保存。
3. **完成**
   - 显示已连接的服务商名称与已启用模型数，提供「打开服务商」与「完成」。

自定义服务商走同一条向导，第一步替换为名称、标识、基础地址、目录协议四个字段。

### 4.5 详情页

- 头部：返回「模型服务」、40px 图标、名称、状态徽标、启用开关、更多菜单（删除自定义服务商、移除密钥等破坏性操作）。
- 概览三格：模型（可用数 / 已发现数）、最近检测（状态与耗时）、认证方式（API Key / 环境变量 / OAuth）。
- 模型页签：搜索、筛选（全部 / 已启用 / 不可用）、能力徽标（思考、图片输入）、上下文长度、来源（Pi 目录 / 目录导入 / 手动 / 能力待确认）、启用开关、设为默认、验证、编辑、删除。表头固定，避免长列表滚动后失去列义。
- 连接页签：认证卡片（当前状态、更换与移除密钥、获取密钥链接、环境变量说明）、地址与协议（内置服务商只读，自定义可改）、连接检查（结果与耗时）、删除自定义服务商。

### 4.6 能力、上下文与原生搜索的来源

模型上下文上限、输出上限、思考能力、图片输入这些字段，按可信度分层取用，越靠前越可信：

| 层级 | 来源 | 可获得的字段 | 适用 |
| --- | --- | --- | --- |
| L1 | Pi 内置目录 | 上下文上限、输出上限、思考能力、思考档位、输入模态、参考成本 | 44 个内置服务商，零填写 |
| L2 | 服务商目录接口的扩展字段 | 见下表 | 兼容端点与自建服务商 |
| L3 | Pi 目录唯一匹配参考（现有 `catalogReference` 机制） | 同 L1 | 自定义服务商指向同一上游模型 |
| L4 | 实测探测 | 文本、工具调用、图片输入、思考档位 | 目录不返回能力信息时 |
| L5 | 手动填写 | 全部 | 兜底 |

已核实的目录字段（2026-12-17 核对官方文档）：

| 服务商 | 接口 | 可用字段 |
| --- | --- | --- |
| Gemini | `GET /v1beta/models` | `inputTokenLimit`、`outputTokenLimit`、`supportedGenerationMethods` |
| OpenRouter | [`GET /api/v1/models`](https://openrouter.ai/docs/api/api-reference/models/get-models) | `context_length`、`top_provider.max_completion_tokens`、`supported_parameters`、`architecture.input_modalities` |
| Ollama | `POST /api/show` | `model_info` 中的 `*.context_length` |

vLLM、SGLang、LM Studio、LiteLLM 等自建与代理端点的等价字段未逐个核实，实现时先核对再启用对应解析器，不按推测写死字段名。

实测探测（L4）的最小请求：

- 文本：复用现有 `POST /api/models/:providerId/:modelId/check`（短文本、输出上限 32 Token、12 秒取消）
- 工具调用：发送只含一个函数的最小请求，看是否返回工具调用
- 图片输入：发送一张极小图片，看请求是否被接受
- 思考档位：按 Pi 实际档位尝试，观察是否回传推理内容；不支持的档位由 Pi 回退，因此以回传结果判断

探测结果写入模型的「能力来源」，失败项记为「不支持」，不猜测也不留空。

原生搜索单独处理：Anthropic web_search、OpenAI Responses web_search、Gemini google_search 都是服务商侧工具，而 Pi 1.8.0 的 `Tool` 类型只有 name、description、parameters，没有服务端工具形态，pi-ai 也未提供注入 provider 工具设置的入口（核对 `@earendil-works/pi-ai` 1.10.0 的 `types.d.ts` 与 `api/*`）。因此原生搜索不作为模型能力自动探测项：界面按实际接入情况标注，未接入时显示「未接入」，不给出可用的开关。若后续通过 Pi 扩展实现，则归入「服务商能力」放在连接页签，用一次带检索工具的最小请求判断是否返回检索引用。

避免每次填写的做法：

1. 能力与上限随模型记录持久化在 Runtime，以服务商 ID + 模型 ID 为键，一次填写长期有效；目录刷新只补缺失字段，不覆盖已确认值。
2. 目录导入改为「确认表格」：把解析到的上下文、上限与能力一次性列出并批量写入，用户只勾选，不再逐个填写。
3. 字段分层归属：地址、协议、凭据与兼容字段属服务商级；上下文与能力属模型级；思考档位映射按协议给默认模板，由 Pi 预置。
4. 刷新目录时为新增模型自动建档，字段来源标为「目录解析」，不确定项留空待确认，不阻塞模型使用。
5. 配置导出与导入（v1.1）：导出不含密钥的能力与启停配置，便于迁移。

界面呈现：模型行显示「上下文 200K · 输出上限 64K · 思考 · 图片输入」，并标注来源（Pi 目录 / 目录解析 / 实测 / 手动）；未知的字段显示「未知」。模型行的「探测」操作按项实测并回填，区分通过、不支持与失败。

### 4.7 状态语义

| 状态 | 文案 | 呈现 |
| --- | --- | --- |
| 已配置但未检测 | 已配置 | 中性状态点 + 文案 |
| 已启用且最近检测成功 | 连接正常 | 成功色状态点 + 文案 |
| 已连接但停用 | 已停用 | 中性状态点 + 文案 |
| 未配置凭据 | 未配置 | 中性状态点 + 文案 |
| 最近一次检测失败 | 连接失败 | 错误色状态点 + 文案 + 详情页保留失败原因 |
| 凭据来自环境变量 | 环境变量 | 认证格标注变量名 |

检测成功不等于全部模型可调用，界面保持这一区分：检测文案写「连接正常」，模型可调用性由模型行的验证结果说明。

### 4.8 界面文案

新增 ARB 条目（简体中文）：

| 键 | 值 |
| --- | --- |
| `providersTitle` | 模型服务 |
| `providerGroupConnected` | 已连接 |
| `providerGroupVendor` | 模型厂商 |
| `providerGroupGateway` | 聚合与网关 |
| `providerGroupPlan` | 订阅与计划 |
| `providerGroupPreset` | 兼容端点 |
| `providerGroupCustom` | 自定义 |
| `providerEmptyHint` | 尚未连接模型服务商，选择一个服务商并填入密钥后即可开始对话。 |
| `providerAddTitle` | 添加服务商 |
| `providerWizardStepConnect` | 连接 |
| `providerWizardStepModels` | 选择模型 |
| `providerWizardStepDone` | 完成 |
| `providerGetApiKey` | 获取密钥 |
| `providerTestConnection` | 测试连接 |
| `providerEnvHint` | 也可通过环境变量 {env} 提供 |
| `providerCapabilityUnconfirmed` | 能力待确认 |
| `providerSetDefault` | 设为默认 |
| `providerModelsStat` | {available} 个可用 · {discovered} 个已发现 |
| `providerBuiltinModelsStat` | 内置 {count} 个模型 |
| `providerCapabilitySourcePi` | Pi 目录 |
| `providerCapabilitySourceDirectory` | 目录解析 |
| `providerCapabilitySourceProbed` | 实测 |
| `providerCapabilitySourceManual` | 手动填写 |
| `providerCapabilityUnknown` | 未知 |
| `providerCapabilityNotSupported` | 不支持 |
| `providerNativeSearchNotAvailable` | 未接入 |
| `providerProbeAction` | 探测能力 |

「服务商」为统一术语（见[中文语言与产品文案规范](../copywriting.md)），不混用「提供商」「供应商」。

## 5. 数据与协议

现有接口已覆盖目录页与向导的 P0–P2：`GET/POST/PATCH/DELETE /api/providers`、`PUT/DELETE /api/providers/:id/api-key`、`POST /api/providers/:id/check`、`POST /api/providers/discover`、`POST /api/providers/:id/refresh`、`POST /api/providers/:id/import-models`、`GET /api/models` 等。

需要补充的服务商摘要字段（表现层所需，均可从 Pi 现有 provider 定义读取，不新增存储）：

| 字段 | 来源 | 用途 |
| --- | --- | --- |
| `baseUrl` | Pi provider 定义 | 目录页与向导显示真实地址；内置服务商当前已返回 |
| `authType` (`api_key` / `oauth`) | Pi `ProviderAuth` | 认证方式标签 |
| `oauthLoginLabel` | Pi `OAuthAuth.loginLabel` | 订阅登录按钮文案 |
| `envVarNames` | Pi 各 provider 的环境变量常量 | 环境变量提示 |

OAuth 浏览器登录需要新增 `POST /api/providers/:id/login` 与对应 WebSocket 事件（`auth_url`、`device_code`、`manual_code`、`progress`），列入 v1.1，不在本次实现范围。

## 6. 视觉规范增量

- 复用 `app/v4_surface.dart`、`app/v4_controls.dart` 已有组件：`V4PageHeader`、`V4TabsLine`、`V4SurfaceCard`、`V4Pill`、`V4CardIconBox`，不另建组件体系。
- 新增令牌：品牌图标容器尺寸 28 / 40、图形 18 / 24、状态点 7px、卡片圆角 8（`QingluanRadius.md`）、卡片间距 8、栅格最小列宽 210。
- 彩色图标容器固定白底 + `border-subtle` 描边；单色图标容器用 `subtle` 底 + `ink` 前景。
- 深浅主题均需实窗核对：彩色品牌标在深色主题的白底容器内不应过亮，单色图标在深色主题需改用浅色前景。

## 7. 实施阶段

| 阶段 | 内容 | 涉及文件 | 验收 |
| --- | --- | --- | --- |
| P0 图标与目录页 | vendor 品牌 SVG、品牌目录映射（ID → 图标 / 分类 / 环境变量 / 控制台链接）、目录页网格与分组、状态徽标 | `apps/client/assets/brands/`、新增 `features/settings/provider_brand_catalog.dart`、重写 `providers_pane.dart`、`provider_navigation.dart` | 图标渲染正确、深浅主题可读、900×600 最小窗口可用、`flutter analyze` 与测试通过 |
| P1 详情页重组 | 详情页头部与三格概览、模型表格、连接页签、设为默认 | `provider_detail_panel.dart`、`models_pane.dart`、`model_service_header.dart` | 信息层级核对、模型启停与默认行为不回退 |
| P2 连接向导 | 三步向导、内置服务商一键填密钥、目录勾选模型、获取密钥链接 | `provider_dialogs.dart`（新向导文件）、`settings_models.dart`、ARB | 断连与忙碌状态下禁用、失败可重试、未保存确认 |
| P2 目录解析 | 目录接口扩展字段解析（Gemini、OpenRouter、Ollama），导入时批量预填上下文与上限 | Runtime `settings/provider-directory.ts`、`provider-discovery.ts` | 解析结果与官方字段一致；未核实的端点不启用 |
| P3 能力实测 | 文本、工具调用、图片输入、思考档位的最小探测并回填 | Runtime 新增探测模块、Client 模型行「探测」 | 不支持项标记为不支持，不猜测 |
| P3 OAuth（v1.1） | 浏览器登录与设备码登录 | Runtime 新接口 + 协议 | 单独排期 |

每阶段同步 `docs/design.md`（设置与助手章节的服务商导航描述）、`docs/design-system.md`（图标体系增加品牌图标类）、`docs/feature-matrix.md`（P04-01～P04-04 备注）、`docs/protocol.md`（字段扩展）、`docs/progress.md` 与 ARB 文案。

## 8. 风险与未验证项

- Pi 未直接暴露各服务商的环境变量名与环境变量读取结果，需逐个核对后再展示，避免提示了实际不支持的变量。
- 自定义服务商按主机名匹配品牌图标存在误判可能，只做完全匹配，且用户可手动改用首字标识。
- 彩色品牌标在深色主题的白底容器可能显得突兀，需实窗核对后再定是否改为浅灰底。
- 44 个服务商的图标覆盖需逐一目视核对，文字商标类品牌改为首字标识。
- 模型目录能力信息仍以 Pi 目录为准，目录只返回 ID 与名称时保持「能力待确认」，不做推测。
- 目录与详情的 Widget 用例已迁移。深浅主题截图和本地目录替身不能代替原生窗口、真实服务商认证或在线目录验收，详见[当前进度](../progress.md)。
- 真实服务商端到端（填入真实密钥、检测、模型调用）仍未验收，属发布门槛事项。

## 9. 待确认决策

1. 目录页是否接受从「左列表 + 右详情」改为「目录页 + 详情页」。
2. 是否接受以 `@lobehub/icons-static-svg`（MIT）作为品牌图标来源，并 vendor 到仓库内。
3. OAuth 浏览器登录保留在 v1.1，还是提前到 v1.0（Pi 已支持，涉及新增 Runtime 接口与协议）。
4. 「兼容端点」预设（Ollama、LM Studio、豆包、DeepInfra 等客户端预设）是否纳入 v1.0；纳入则只提供地址与协议模板，不携带模型目录。
5. 未配置服务商是否显示「内置 N 个模型」，还是只显示「未配置」。
6. 是否在 v1.0 实现能力实测探测（文本、工具调用、图片输入、思考档位），还是只做目录解析加手动填写。
