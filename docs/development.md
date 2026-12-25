# 开发与工程规范

## 工程原则

KISS：以最简单的实现满足当前正确性、性能和可维护性要求。YAGNI：不为假设中的数据库替换、分布式部署或跨内核多 Agent 适配框架预先设计（已获批落地的 Pi 原生同进程子代理协作边界见[架构与技术栈](architecture.md)）。高内聚低耦合：相关职责放在一起，模块间采用明确直接的调用。适度 DRY：统一真正重复的业务规则，不因代码外观相似而抽象。优先标准库、运行时和框架官方能力、成熟依赖，最后自行实现。

## 职责、文件大小与重构拆分

按实际业务职责拆分：网络、业务、状态、渲染分离；大型 Widget 按交互职责拆分；Agent 生命周期、事件、持久化各归其位。避免单文件同时管理多个不相关功能、巨型类和巨型函数，也避免只为转发参数的文件和中间层。即使未达到行数限制，职责混杂或明显重复的代码也应及时重构。

### 文件大小限制

以下规则适用于普通手写 Dart 和 TypeScript 源代码（包括手写测试代码）。行数以正常格式化后的物理行数为准，包含注释和空行。

| 文件行数 | 级别 | 处理要求 |
| --- | --- | --- |
| 200 行以内 | 正常 | 无额外要求 |
| 201～299 行 | 合理 | 保持职责集中 |
| 300～400 行 | 预警 | 审查是否存在可独立拆分的职责 |
| 401～499 行 | 严重预警 | 新增功能前优先拆分，防止继续膨胀 |
| 500 行及以上 | 强制拆分 | 必须重构至低于上限，不得继续堆砌功能或以超限状态交付 |

300 行是预警起点，500 行是强制拆分阈值；普通文件最多 499 行。修改前评估现有规模和新增代码影响，预计达到上限时先安排合理拆分；不等待文件膨胀后再处理。

### 函数、类与组件大小

| 对象 | 推荐范围 | 强制拆分阈值 |
| --- | --- | --- |
| 普通函数或方法 | 40 行以内 | 100 行 |
| Flutter Widget 的 build() 方法 | 80 行以内 | 150 行 |
| 单个类 | 200 行以内 | 400 行 |
| 普通源代码文件 | 300 行以内（达到 300 行进入预警） | 500 行 |

阈值均为达到即触发；普通函数最多 99 行，Flutter build() 最多 149 行（作为声明式布局的专项例外，不适用普通函数的 100 行限制），类最多 399 行。普通函数超过 60 行时应审查复杂度。函数、方法和类按其完整声明的物理行跨度计数，嵌套内容、注释和空行不扣除。

禁止压缩语句、删除必要注释、规避格式化、随意关闭检查或更改统计口径来满足行数限制。

### 重构触发条件

达到强制阈值必须拆分；未达到阈值但出现以下实际问题时，也应在相关任务中进行必要重构：

- 一个模块、类或函数承担多个不相关职责。
- 同一业务规则存在重复实现，修改一处容易遗漏其他位置。
- UI、网络访问、状态管理和业务处理混杂。
- 存在大量重复校验、无效兜底、无意义抽象或废弃实现。
- 出现循环依赖或不合理的跨模块访问。
- 简单功能变更需要修改大量不相关文件。

与当前任务无关的重构不擅自扩大范围；涉及大规模或跨模块变更时，先说明实际问题和最小方案。

### 拆分方式与执行

以独立职责、业务含义及实际变更原因划分模块。例如大型 Agent 会话文件可根据真实职责拆为会话生命周期、事件处理、历史管理与 API 路由等。不要预先创建所有示例模块，也不要机械拆为 part1、part2、helper、utils 等职责不明的文件。

1. 分析：明确现有职责、重复逻辑、依赖关系和超限位置。
2. 设计：确定最小拆分方案，优先复用现有模块。
3. 实施：保持原有业务行为、外部协议及必要安全边界，不在纯重构中夹带功能修改。
4. 清理：删除被替代的实现、无用依赖、失效导入和重复代码，不引入无意义转发层。
5. 验证：格式化后复查行数与职责，执行相关静态检查、构建、必要的行为回归测试；UI 重构按设计规范进行实际界面验证。未执行的验证必须说明。

拆分以降低理解和维护成本为目的，不为了减少行数增加目录层级、接口、工厂、适配器、过多小函数或无实际职责的文件。

### 例外

自动生成代码、第三方原样引入代码、国际化资源、SQL 迁移以及确需完整维护的声明式数据或协议定义不适用普通手写源代码的行数限制。例外仅限对应内容，不能将普通业务逻辑归类为数据定义或生成代码来规避限制。

普通手写源代码确实无法合理拆分时，必须说明具体文件、原因与影响，取得明确批准后才允许例外；AI Agent 不得自行豁免。

### 检查与落地

工程初始化后，TypeScript 使用 ESLint 自带规则落实普通文件及函数的硬性限制：

```javascript
rules: {
  'max-lines': ['error', { max: 499, skipBlankLines: false, skipComments: false }],
  'max-lines-per-function': ['error', { max: 99, skipBlankLines: false, skipComments: false, IIFEs: true }],
}
```

仅对明确的例外文件设置适用范围。300 行预警、类大小及其他职责要求纳入代码审查；Dart 采用同一文件阈值和相应函数、Widget、类限制，通过代码审查及必要的简单行数检查落实，不引入额外检查框架。不为了规则通过而改变正确的业务行为。

这些具体阈值是青鸾项目的工程约定，不是 Dart、Flutter 或 ESLint 的统一强制标准。

## 抽象与防御性编程

- 只有存在真实的多实现、公共业务规则、平台差异或第三方调用管理需求时才引入抽象。没有实际职责的接口、工厂、策略、适配器、DTO/Mapper、转发 Service 不得引入。
- 输入在外部信任边界校验一次，可信内部类型和已验证业务对象不重复校验。必要业务不变量、数据库约束及权限检查必须保留。
- 仅在可以恢复、转换为明确业务错误或释放资源时捕获异常。不要捕获后原样抛出并重复记录。
- 不用默认值掩盖数据库、权限、配置损坏等真实错误，不吞异常，不静默伪装成功，不无限重试。
- 用户输入错误返回可处理错误；逻辑错误暴露并修复；不可恢复错误终止对应操作。边界统一处理异常和日志，不层层转译。
- 所有外部输入、身份认证、文件授权、工具执行风险、资源释放仍须按真实信任边界处理，不得以精简代码为由删除必要措施。

## 硬编码与配置

禁止不合理的硬编码，但不禁止所有字面量。根据数据的来源、业务含义、变化频率和使用范围选择配置、具名常量、类型定义或直接字面量。

- 禁止将真实 API 密钥、访问令牌、密码等凭据写入源码、版本控制中的配置或测试数据。凭据通过适当的安全存储或运行时注入获取，不输出到日志。
- 不硬编码开发者的个人目录、特定设备地址、部署环境、可变服务地址、端口或绝对路径。通过实际配置、工作区选择、运行环境和平台 API 获取。必要的默认值集中在对应配置模块，允许按真实需求覆盖。
- 模型选择、服务商地址、用户可调的模型参数等来自实际配置或服务商、Pi 提供的模型信息，不将某个模型或服务商写死为唯一选择。不重复维护 Pi 已提供的模型目录。
- 有业务含义的超时时间、重试次数、数量限制等使用语义明确且带必要单位的具名常量；确需由用户或部署环境调整时再提供配置项。不因配置缺失而静默使用不安全或不正确的值。
- 业务状态、协议事件类型、错误码和反复出现的业务标识，在所属模块统一定义，优先使用枚举、字符串字面量联合类型或语言提供的等效机制。遵循外部协议既有字段和值，不擅自转换或重复定义。
- 文件路径拼接、用户目录、系统目录及平台差异优先使用标准库和平台 API；仅在确有平台差异时维护必要的分支，不把单一操作系统的路径或命令当作通用实现。
- UI 文案使用现有国际化资源；颜色、排版、组件样式遵守产品设计规范。不得在各页面重复散落业务文案或同一主题样式。通用 Material 组件外观统一由 `apps/client/lib/app/component_theme.dart` 配置；业务页面仅覆盖独立语义样式。官方主题无法覆盖的通用弹窗布局使用 `QingluanAlertDialog`；固定选择使用受控 `QingluanSelect`，标签从调用方提供的当前值与选项派生，不通过 Key 重建或延时同步弥补重复状态。确需文本过滤的选择保留官方 DropdownMenu。
- 正式产品的数据和运行状态必须来自实际业务，不使用固定示例数据、模拟响应或写死的成功状态冒充真实功能。测试数据、明确隔离的预览和示例可使用必要的固定值。

具名常量应放在其所属职责和最小合理作用域内；仅在存在共享需求时跨模块复用。语义清晰的局部字面量（如列表索引、简单增量、一次性局部布局间距）可直接使用，例如 `const SizedBox(height: 8)`，但不得用局部字面量绕过统一主题和实际业务规则。

不为消除字面量而建立庞大的全局常量文件、额外配置框架或无实际意义的抽象；不把所有固定值变成环境变量或用户设置。配置是为了真实的变化需求，常量是为了表达稳定的业务含义。

## 通用编码风格

以下约束适用于 Dart 和 TypeScript 自有业务代码；语言、框架及外部协议已有约定时，遵守其原生约定。

### 命名与职责

- 使用准确的英文业务词汇，同一概念使用一致的名称。类型通常用名词，执行动作的函数用动词或动词短语，如 `createSession`、`cancelRun`。
- 布尔值优先用正向、明确的名称，如 `isConnected`、`hasChanges`、`canEdit`；集合使用能表达元素内容的复数名称。具有时间或容量含义的数值明确单位。
- 避免无意义缩写、匈牙利命名法和含糊的 `data`、`info`、`handle` 等名称。Manager、Helper、Utils 等名称并非绝对禁止，但不得成为职责不清的代码容器。循环索引等局部变量可使用惯常简写。
- 函数只承担一个清楚的职责；减少长参数列表及含义不明的布尔位置参数。参数确实较多或属于同一业务概念时使用具名参数或对象，不为单个参数创建类型和包装层。
- 优先直接函数、简单数据结构与组合；有明确状态、生命周期或行为封装需求时使用类。没有实际需求不引入继承层级、静态工具类或设计模式。

### 控制流、集合与数据

- 优先采用清晰的顺序控制流，合理使用提前返回减少嵌套。不为追求短代码而堆叠三元表达式、复杂逻辑取反或难以阅读的链式调用。
- 多个真实业务状态可用 switch、枚举或可辨识联合类型表达，利用编译器发现遗漏的分支。不以无条件 default 或任意默认状态掩盖遗漏。
- 使用标准集合操作，简单循环与 map/filter 等按可读性选择。避免重复遍历、无意义的集合复制和只转发参数的回调；不为理论性能手工重写标准库。
- 优先不可变引用及不可变的共享业务状态；限制可变数据的作用域，避免多个模块同时修改同一状态。局部构造、必要缓存等真实场景允许可变数据，不机械深拷贝或冻结所有对象。
- 区分不存在、空值、空集合、失败和成功。仅在有明确业务含义时使用默认值；不以空对象、空字符串或空列表掩盖异常。
- 模块只导出实际需要的 API，不暴露内部可变状态。避免循环依赖、无实际价值的 barrel 文件及依赖反向穿透业务层。相关文件通过直接 import 协作。

### 异步与并发

优先 async/await 表达实际异步流程。存在先后依赖时顺序等待，独立且适合并发的工作才并行执行；不对数量无界的任务一次性启动全部并发，不为小任务提前引入复杂调度器。

每项异步任务必须有明确的所有者及完成、失败、取消语义。Future / Promise 不得无意丢弃；明确的后台任务也要处理错误和释放资源，不能以 void、unawaited 或空 catch 掩盖失败。只在实际需要的请求或任务边界设置超时、取消及重试，不层层重复。连接断开、UI 销毁不等同于 Agent 停止，执行生命周期由 Runtime 与 Pi 管理；桌面 Client 负责内置 Runtime 的进程生命周期，不将进程管理与 Agent 任务管理混为一谈。

## Dart / Flutter

以 [Effective Dart](https://dart.dev/effective-dart) 为主要语言规范，采用 Dart 的惯用写法，不机械移植 Java 风格。

### 命名、类型及模块

- 文件、目录、包名和 import 前缀使用 snake_case；类、枚举、扩展及类型使用 UpperCamelCase；方法、字段、参数、变量、常量使用 lowerCamelCase。下划线前缀用于 Dart 库级私有成员，不用于普通局部变量、参数。
- 优先 final；编译期常量用 const。局部类型清晰时使用推断，公开 API 的参数和返回类型明确；避免无必要的 dynamic、无依据的 !、as 与 late。用空安全、类型提升、模式匹配等表达真实类型。
- 使用集合字面量、字符串插值、命名参数等语言原生能力。普通字段和简单 getter 足够时不创建无意义的 get/set 方法或工具类。只有语义确实类似元组、且无需独立领域类型时才使用 record。
- 导入顺序：dart:、package:、相对路径，分组留空行，组内按字母排序；export 独立放在 import 之后。lib 内部优先相对导入；跨 lib 边界使用 package:，不得相对导入 ../lib 或直接导入其他包的 src 私有实现。生成代码遵循工具约定。
- 有实际需要时使用 /// 记录对外 API 的用途、约束和副作用，不为简单私有方法机械生成文档注释。

### Widget、状态与生命周期

- build() 用于声明界面，不直接发起网络、文件操作、写入业务状态或启动任务；允许框架规定的声明式订阅，例如 ref.watch 和 ref.listen 的注册。
- 无本地状态用 StatelessWidget；确需本地生命周期、控制器或瞬态交互状态时使用 StatefulWidget 或对应 Consumer 类型。可成为独立组件的界面优先提取 Widget 类，而不是堆积大量返回 Widget 的构建辅助方法；不拆分没有独立职责的简单布局。
- 优先 const 构造和 const Widget；大型列表使用 builder。限制状态订阅和重建范围，不为了减少重建滥用缓存、手写 Widget equality 或自定义渲染对象。
- Riverpod 使用 ref.watch 订阅状态，ref.read 用于一次性读取或用户操作，ref.listen 用于必要的副作用；不要用 read 替代 watch 以阻止正常更新。仅在实际需要时 select。局部 UI 状态优先组件自身管理，不把所有焦点、输入、展开状态放进全局 provider。
- 使用适合的 Provider、Notifier、AsyncNotifier 表达现有需求；按业务生命周期选择自动销毁、保活和 ref.onDispose。页面退出不能误停后台 Agent 会话；连接、订阅、计时器及 Controller 由实际拥有者释放。
- 异步间隔后访问 BuildContext 或调用 setState 时确认对象仍有效；不要长期保存 BuildContext，不添加与实际生命周期无关的重复 mounted 检查。
- 使用 Future、Stream 和 async/await；有明确取消需求时使用底层已有取消能力、订阅取消或连接关闭，不为每个 Future 发明取消框架。耗时 CPU 运算经测量确有 UI 卡顿时考虑 isolate，不默认引入。

### 格式与检查

由 dart format 管理缩进、换行与尾随逗号；采用官方默认格式（2 空格、目标行宽 80），字符串优先单引号，需插值或减少转义时按可读性选择。不手工对齐、不使用强制换行绕过格式化器。使用 flutter_lints、flutter analyze；按实际问题启用必要的官方 lint，不把全部可选 lint 打开。

## TypeScript / Bun

以 TypeScript Handbook、Bun 对应版本官方文档及其支持的 Node.js API 为依据，Google TypeScript Style Guide 作为风格参考，不照搬 Google 内部工程约定。ESM，package.json 使用 type: module。

### 命名、类型与函数

- 文件名 kebab-case.ts，类、类型、接口、枚举 PascalCase，函数、方法、属性和变量 camelCase；稳定且有明确业务含义的模块级常量可使用 UPPER_SNAKE_CASE，普通 const 变量仍用 camelCase。
- 优先 const，需要重新赋值时使用 let，不使用 var。使用 readonly 表达确有意义的只读接口，不因 const 是只读绑定而假定对象深层不可变。
- 不为接口添加 I 前缀，不用名称编码变量类型。明确公开业务函数的参数及必要返回类型，简单局部值允许推断。不滥用 class、静态工具类或抽象基类。
- 对具有对象契约的类型优先 interface；联合、交叉、元组等使用 type。简单状态使用字符串字面量联合，具有不同字段的事件使用可辨识联合，利用 switch 收窄与必要的穷尽检查。不制造复杂泛型或类型体操。
- 未知外部数据使用 unknown 并在信任边界通过既有 schema 或必要判断收窄；优先复用 SDK、框架的官方类型。禁止无依据 any、非空断言、双重断言及 @ts-ignore。不要为了类型检查通过而削弱类型。
- 比较使用 === / !==，除非已有明确且必要的语义理由；可选链与 ?? 仅在确实允许缺失时使用，不层层添加可选访问或默认值。

### 模块与构建

- Node.js 内置模块使用 node: 前缀；导入按内置、第三方、项目模块分组，组内保持清晰一致。优先命名导入和导出，仅在框架、第三方契约或工具配置需要时使用默认导出；纯类型使用 import type / export type。
- 使用 ESM，不混用 require、module.exports 或 TypeScript namespace。不要为每个目录建立统一导出文件或深层路径别名。
- 正式 Runtime 由 `bun build --compile` 构建。保留 NodeNext 下相对 ESM 导入的 `.js` 扩展名与可兼容的 `node:` API，使用 `tsc --noEmit` 检查类型。构建、检查、脚本及测试均由锁定的 Bun 执行，不依赖系统 Node 或 npm。
- 基础 tsconfig：

```json
{
  "compilerOptions": {
    "target": "ES2024",
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "strict": true,
    "noUnusedLocals": true,
    "noUnusedParameters": true,
    "verbatimModuleSyntax": true,
    "rootDir": "src",
    "outDir": "dist"
  }
}
```

具体测试与构建配置按实际工程需要设置，不机械扩充。

### 异步、运行时与资源

- Runtime 请求及事件处理避免同步文件 I/O、同步子进程及长时间 CPU 操作，使用 Bun 及其兼容的异步 API；启动初始化等不影响交互的短操作可按实际情况使用同步 API。
- 需要支持取消的操作优先复用 Pi 的取消能力以及底层支持的 AbortSignal / AbortController；取消必须传递给实际任务，不能只改变客户端显示。使用 Promise.all 仅在任务独立、并发量可控且失败语义匹配时；不要使用 async forEach 误以为会等待所有操作完成。
- 对事件监听、定时器、WebSocket、文件句柄和子进程明确生命周期，在完成、失败、取消或 Runtime 关闭时按实际所有权释放。不要每层都重复清理同一资源。
- 桌面 Client 使用 Dart 与平台已有的进程能力管理内置 Runtime，负责自动启动、就绪检查、连接、异常状态反馈与进程退出管理。不要求用户手动安装、启动或配置本地 Bun、Node.js、Pi 服务。具体窗口关闭、应用退出和后台任务策略按已确认需求实现；不得默认将断连当作取消任务，也不提前引入复杂守护进程。
- node:sqlite 的同步调用会占用事件循环：短小、范围明确的索引查询和短事务可直接执行；避免在实时事件处理路径运行大批量同步查询、扫描、迁移或长事务。确有可测瓶颈时再考虑分批、迁移时机或 worker，不提前设计数据库线程池。
- 使用 Fastify 现有生命周期、统一异常处理及 Pino 日志能力，不为每个模块创建一套日志、异常或请求上下文框架。

### 格式与检查

项目约定使用 Prettier 负责格式化：2 空格缩进、单引号、保留分号、支持处使用尾随逗号、printWidth 80（目标宽度而非硬上限）。JSON 和其他配置文件遵循自身语法及工具格式。ESLint 负责代码质量，TypeScript 由 tsc 检查类型；不要重复定义与 Prettier 冲突的格式规则。采用适用的 TypeScript ESLint 推荐规则及有价值的异步检查，不盲目开启全部规则。

## SQL 与日志

- SQLite 使用参数化 SQL 与预编译语句；不拼接外部输入。查询明确所需字段，按业务需要设计索引、唯一约束与短事务；动态标识符不能用普通参数绑定时，只允许预先定义的合法标识符。迁移独立、按顺序管理，不引入 ORM。
- 日志使用 Fastify/Pino 的结构化字段，标明实际操作、必要的会话或任务标识及错误。debug 用于诊断，info 用于有意义的状态，warn 用于需要关注但可继续的情况，error 用于实际失败；按项目实际日志级别配置，不逐行记录、每层重复记录或输出凭据、用户私密内容。错误日志保留必要堆栈和上下文，不将内部日志直接作为用户文案。

## 注释和清理

代码标识符使用英文，项目规范使用简体中文。注释解释不明显的原因、约束、协议和取舍，不逐行复述代码。公开契约必要时记录输入、输出、副作用或特殊错误；不要求每个类、参数和函数都写注释。不留废弃注释代码、无用变量、空模块或不再使用的依赖。改变行为同时更新对应文档。涉及第三方 API 先查当前版本官方资料。

## 性能

- 长会话、文件树采用惰性构建或按需读取；代码和 Git Diff 按需渲染。
- 流式消息合并适量 UI 更新，避免每个 Token 全局重建；稳定历史不反复解析 Markdown。
- 大文件和附件避免不必要的一次性载入；数据库使用参数化 SQL、必要索引与事务。
- 避免重复创建 Agent Session，正确释放订阅、连接及其他资源。
- 根据实际测量定位瓶颈；无证据不引入对象池、多级缓存、复杂调度或额外语言加速。

## 最小有效测试

测试保护真实的产品行为和回归风险，不追求数量、覆盖率或每类/每方法配套测试。不因测试需要引入不必要的生产代码抽象，也不降低断言、跳过测试或更改正确业务行为以获得通过结果。

优先验证：
- Pi 会话创建、发送消息、流式事件、停止及恢复原生历史。
- 桌面内置 Runtime 的启动、就绪、异常与退出管理，以及仅监听 loopback 的本地连接。当前不开发或验收移动端和远程访问。
- Runtime API、WS 协议、Client / Runtime 契约一致性、重连后真实状态、权限和工作区访问。
- 工具审批（实现后）、业务持久化及迁移、重要 Bug 的回归。
- 复杂业务规则及关键跨模块集成；少量真正需要的端到端验证。

通常不测试 getter/setter、普通 DTO 构造、简单参数转发、静态 UI、标准库/第三方已有行为、Mock 预设返回值。避免绑定内部调用顺序、无实际风险的边缘枚举和大量脆弱快照测试。测试应观察业务结果。

Flutter 使用 flutter_test 与必要的 integration_test；Runtime 使用 `bun test --isolate`，保留现有 `node:test` 与 `node:assert/strict` 兼容接口。默认使用可控模型替身，不依赖付费模型；实际 Pi 和模型连接按需单独集成验证。界面修改需要实际运行检查布局和交互，不以编译通过代替视觉验证。

## 文档与实现同步

文档与代码、设计和实际产品行为必须保持一致。同步更新是变更任务的一部分，不是可留待以后处理的额外工作。人工开发者与 AI Agent 均须执行。

### 变更影响范围

| 变更对象 | 需要同步检查及更新的内容（按实际影响） |
| --- | --- |
| 技术栈、依赖基线、目录、模块职责、进程架构 | architecture.md、AGENTS.md、development.md、README、受影响的代码和构建配置 |
| Client 或 Runtime 的 API、事件、类型、状态、错误及权限 | 另一端的相关实现、protocol.md、必要的集成或回归测试、受影响的文案及示例 |
| 启动、连接、关闭、后台任务、分发和升级 | architecture.md、protocol.md、design.md、README、对应实现及验证说明 |
| 产品方向、版本范围、发布及兼容策略 | roadmap.md、release-management.md、AGENTS.md 及受影响的流程与验证 |
| 产品功能、交互、视觉、品牌资产和中文术语 | feature-matrix.md、design.md、design-system.md、copywriting.md、受影响的原型或资产、ARB 文案、界面实现、README 或帮助文档 |
| 编码、测试、重构、安全和工程规则 | development.md、AGENTS.md、适用的工具配置及相关实现 |
| 公开行为、配置方式或使用流程 | README、相关说明、示例和帮助文档（如存在） |

### 执行规则

1. 修改前阅读当前规范和实现，检查跨模块、跨进程、跨文档的实际影响，不仅查看当前修改的文件。
2. 代码、协议、设计或规范任一侧发生变化时，主动更新其他受影响的实现和文档；同一个概念、路径、接口、参数、术语、示例及图示保持一致。没有影响的文档不做形式化改动。
3. 在同一开发任务、同一次提交或同一个 PR 内完成相关同步。无法同时实现时，明确标注未实现、待验证及剩余变更，不得将不兼容的状态作为已完成成果交付。
4. 规范与实际代码不一致时，先确认已批准的产品与工程决策、实际行为及偏差原因。代码错误按规范修复；已确认的需求或架构变更同步更新规范；未经批准的偏离不得通过改文档默许。
5. 提交前检查受影响的另一端契约、所有关联文档、目录示例和术语；删除过时描述、失效链接与已废弃示例。汇报修改范围、同步的文档、验证结果及未完成事项。
6. 文档遵循单一职责：各专项规范维护其权威定义，其他文档优先引用，不重复维护整套规则。无需额外的文档同步框架或无实际价值的同步测试。
7. 每个阶段完成时更新[进度快照](progress.md)，替换过期状态，保留实际成果、验收依据、未验证项和下一步。提交与测试流水留在 PR、CI 和 Git 历史，不逐条追加。候选原型、技术预研与正式业务实现分别标记，不以模拟结果或文档代替真实验收。
8. 按[文档索引](README.md)维护专项资料。结束时将有效决策同步到规范，遗留问题跟踪到 Issue，保留必要证据与可追溯链接。所有 0.x 版本同样适用工程质量、安全与迁移要求；候选方向不构成开发授权。


## 依赖、Git 与交付

产品版本与日常开发分离，根目录 VERSION 为唯一版本来源。构建前可运行 `bun scripts/version.mjs --check`；普通 PR 不递增版本。版本准备、CHANGELOG、人工合并、正式发布审批与验收规则见[版本管理与发布规范](release-management.md)。

提交 `pubspec.lock` 和 `apps/runtime/bun.lock`；CI 使用 `bun install --frozen-lockfile --ignore-scripts`。锁定经过验证的 SDK 与核心依赖版本，新增依赖先检查功能价值、维护状态、许可、性能和标准库替代方案。不提前建立复杂构建工具链。核心技术变更记录原因，必要时建立 ADR；普通依赖更新不要求 ADR。

使用 [GitHub Actions CI](../.github/workflows/ci.yml) 验收指向 `main` 的 PR、`main` 推送和手动触发。推送 Tag 不再重复编译相同提交。公开准备期间按仓库可见性过渡：

- 私有仓库：同仓库可信 PR 使用专用 Linux、Windows 自托管 runner（独立非管理员账号 `qingluan-ci`）；不执行 fork PR。CI scope 使用[变更范围规则](../.github/ci-scope.py) 判断是否追加托管 macOS。关键共享代码、原生 macOS、依赖、发布打包及未知路径默认三平台；重命名检查原路径与新路径。`macos-required` 标签强制追加；手动 `full=false` 仅供双平台诊断，默认手动构建要求三平台。
- 公开仓库：同仓库及 fork PR 均仅使用 GitHub 标准托管 runner（`ubuntu-24.04`、`windows-2025`、`macos-26`、`macos-26-intel`），始终验收四个架构，不受 `full` 或路径分类影响。公开前必须注销仓库及其他可访问的持久自托管 runner；工作流条件不是安全边界。CI 只读令牌、不持久化 checkout 凭据、不使用发布密钥、不通过 `pull_request_target` 执行 PR 代码。外部贡献者的运行审批由 GitHub 设置控制。
- 工作流及 CI 策略变更必须人工审查；发布前须对同一候选提交取得四个架构实际成功记录；未调度、取消、失败或不可用均不视为通过。
- Intel 托管 Runner 原生冷构建耗时较长，`Desktop (macos-intel)` 作业超时上限为 60 分钟；其他作业保持现有上限。不改变测试、打包校验或必需检查范围。


实际调度的架构使用与 `mise.toml` 同版的 Bun，执行 Runtime 集成与预研测试、Flutter 测试、原生 Release 构建、包内 Bun 版本及架构和双进程检查。Linux 额外检查两端格式与静态分析，并在 Xvfb 下连续三次检查窗口最小尺寸、普通关窗及 Runtime 子进程退出。CI 测试只使用本地模型替身，不读取模型密钥。Xvfb 软件渲染不代替实机交互验收。普通 CI 不打包和上传产物；同仓库发布准备 PR 只演练打包。获准的版本变更合入公开 `main` 后，由该次 CI 直接打包归档，不再要求独立重建。手动 Release candidate 仅用于补建。候选构建不做分发签名或自动发布，见[版本管理与发布规范](release-management.md)。

[发布工作流](../.github/workflows/publish.yml)不复用构建作业，不响应 PR 或 Tag，只允许在受保护的公开主干手动运行。默认仅能读取 Actions 和仓库内容。正式发布作业独立授予 `contents: write`，不使用个人令牌。执行发布前必须核实明确授权、安装验收和第三方许可。CI 运行 `python3 -B .github/test-ci-scope.py` 和 `python3 -B .github/test-release.py`，仅使用本地测试数据，不能用真实 Tag 或 Release 做测试。

公开模式在临时托管环境安装 Linux 原生依赖；Windows 使用独立临时目录并检查符号链接能力。[CI 准备脚本](../.github/prepare-ci.mjs)并行执行 Runtime 检查与 Flutter 官方 SDK 下载、摘要校验和解包。先比对归档 SHA-256，再解包并核对 Git 修订；两项均成功后才检查 Flutter/Dart 版本和解析锁定依赖。自托管环境仍使用预装 SDK。公开 Linux 作业通过 `python3 -B .github/test-prepare-ci.py` 离线验证准备流程和失败处理。客户端测试和原生 Release 构建分步计时，不并发写同一构建目录。macOS 作业将 Flutter 各构建目标的耗时写入日志，测量文件不进入候选包。保留四架构原生构建、测试及包内验收，不跨提交复用应用二进制。升级 SDK 时同步工作流版本、修订和四架构归档校验值。私有过渡配置仍保留，禁止将持久 Runner 注册回公开仓库。不得为通过检查而降低系统安全设置。

升级 Pi 时核对 Bun 入口、Worker 路径、WASM、静态扩展加载与包命令，复验编译产物的会话、工具审批和扩展安装。Windows 在 Defender 开启时复测首次启动，不得以开发态或热启动替代。

采用 main 主干和短期 `feat/`、`fix/`、`refactor/`、`docs/` 分支，不使用复杂 Git Flow。提交采用 Conventional Commits，如 `feat(agent): add session support`。单次提交保持明确意图；不提交凭据、用户数据、构建产物或无权公开的源码。

分支与工作树边界：
- 主仓库目录默认保持在干净的 `main`，不在主目录长期停留于功能分支开发。开始新任务前先执行 `git fetch origin --prune`，从最新 `origin/main` 创建具名短期分支；多个任务并行时各自使用独立 worktree（如 `git worktree add -b <branch> <path> origin/main`），不在 detached HEAD 上长期积累改动。
- 严禁修改、重置、切换或删除其他正在使用的 worktree；当前工作树内遇到无关未提交改动时保留并说明，不夹带进本次提交。

文档同步及适用验收通过后，按完整功能或修复、或用户指定的节奏集中形成可追溯的提交并按需推送；不要一有改动就提交、推送或创建、更新 PR。禁止直接向 `main` 提交或推送；若开发阶段处于 detached HEAD，提交推送前须先切出具名短期分支。提交前核对差异及暂存范围；推送后核对提交标识、远端分支及工作区状态。默认不强推、不擅自合并分支；遇到冲突、权限或网络问题如实报告，保留可恢复的本地提交，不宣称已推送。用户明确要求暂停提交、推送或仅保留工作树待审查时优先遵守，并记录未交付状态。


### PR、自动合并与收尾清理

- 不直接向 main 推送。阶段验收后推送短期分支，并在同一步通过 `gh pr create --base main --fill` 创建或关联 PR（尚在迭代或待验证时使用 `--draft`）；后续提交更新同一个 PR，避免遗留无 PR 追踪的远端分支。
- 公开仓库启用 GitHub 原生分支保护与 Auto Merge，旧自定义自动合并工作流保持停用。获得合并授权的普通 PR 可使用 `gh pr merge --auto --merge`；版本及工作流变更须人工审查合并。五项必需检查 `CI scope`、`Runtime and Client checks`、`Desktop (windows)`、`Desktop (macos)`、`Desktop (macos-intel)` 必须成功。严格要求最新 main 基线并通过 PR 合并，禁止强推、删除 main 或以跳过作业代替真实检查。
- 增删或重命名必需 Job 时，须同步检查并更新 GitHub 分支保护配置与工程规范；在不降低已有门禁的前提下验证新配置，人工审查合并。
- CI 失败、PR 变化、main 前进或合并冲突时不合并；由该 PR 的负责方同步最新 main、推送并复验。多个 PR 并行时按最新 main 重新验收。
- **合并或关闭后的清理**：
  - PR 合并后：使用仓库原生自动删除源分支设置。若远端源分支仍存在，先核对当前分支头已并入 main 且没有新的工作，再以核验的远端 SHA 为保护条件删除。同步本地干净 main，执行 `git fetch origin --prune`；确认对应独立 worktree 无未提交改动、无待留存验收证据、无正在执行的任务后，执行 `git worktree remove <path>` 并用 `git branch -d <branch>` 安全删除本地分支。
  - PR 关闭且确认不再继续时，先核实提交去向；已并入可使用 `git merge-base --is-ancestor` 核验。未并入的工作不得擅自清理。

交付检查：功能正确性、命名与编码风格、类型及异步生命周期、职责拆分及文件、函数和类的行数限制、无多余抽象与防御、有效测试、性能、依赖及冗余、不合理的硬编码、安全、UI/UX、Client / Runtime 一致性及相关文档同步。运行受影响的格式化、静态检查、构建和测试，明确未执行项；不宣称未经验证的结果。控制改动范围，不夹带无关重构。

## 参考资料

- [Effective Dart](https://dart.dev/effective-dart)
- [ESLint max-lines](https://eslint.org/docs/latest/rules/max-lines)
- [ESLint max-lines-per-function](https://eslint.org/docs/latest/rules/max-lines-per-function)
- [Dart 格式化工具](https://dart.dev/tools/dart-format)
- [Flutter BuildContext 生命周期](https://api.flutter.dev/flutter/widgets/BuildContext/mounted.html)
- [Riverpod Ref](https://riverpod.dev/docs/concepts2/refs)
- [Riverpod 自动销毁](https://riverpod.dev/docs/concepts2/auto_dispose)
- [TypeScript Handbook：类型收窄](https://www.typescriptlang.org/docs/handbook/2/narrowing.html)
- [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html)
- [Node.js ESM](https://nodejs.org/api/esm.html)
- [Node.js：避免阻塞事件循环](https://nodejs.org/learn/asynchronous-work/dont-block-the-event-loop)
- [Node.js AbortController](https://nodejs.org/api/globals.html#class-abortcontroller)
- [Node.js SQLite](https://nodejs.org/docs/latest-v26.x/api/sqlite.html)
- [Prettier 格式选项](https://prettier.io/docs/options.html)
- [Prettier 与 Linter 分工](https://prettier.io/docs/integrating-with-linters.html)
- [typescript-eslint：no-floating-promises](https://typescript-eslint.io/rules/no-floating-promises/)
- [Flutter 性能建议](https://docs.flutter.dev/perf/best-practices)
- [TypeScript TSConfig](https://www.typescriptlang.org/tsconfig/)
- [Bun 测试运行器](https://bun.com/docs/test)
- [Fastify 验证与序列化](https://fastify.dev/docs/latest/Reference/Validation-and-Serialization/)
- [The Practical Test Pyramid](https://martinfowler.com/articles/practical-test-pyramid.html)
- [YAGNI](https://martinfowler.com/bliki/Yagni.html)
- [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/)
