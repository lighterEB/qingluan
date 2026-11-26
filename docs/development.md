# 开发与工程规范

## 工程原则

KISS：以最简单的实现满足当前正确性、性能和可维护性要求。YAGNI：不为可能出现的多 Agent、数据库替换、分布式部署等假设预先设计。高内聚低耦合：相关职责放在一起，模块间采用明确直接的调用。适度 DRY：统一真正重复的业务规则，不因代码外观相似而抽象。优先标准库、运行时和框架官方能力、成熟依赖，最后自行实现。

## 职责和文件拆分

按变更原因及职责拆分：网络、业务、状态、渲染分离；大型 Widget 按交互职责拆；Agent 生命周期、事件、持久化各归其位。避免单文件同时管理多个不相关功能、巨型类和巨型函数，也避免只为转发参数的文件和中间层。

以下为审查参考，不是 lint 或强制机械阈值：

| 对象 | 建议及审查 |
| --- | --- |
| 普通文件 | 50～300 行；超过 300 行检查职责 |
| 复杂文件 | 300～500 行检查是否可按职责拆分 |
| 超过 500 行 | 原则上拆分或说明合理保留原因 |
| 普通函数 | 5～40 行；超过 60 行审查复杂度 |
| Widget | 20～150 行，复杂交互按职责拆分 |

生成代码、数据表、必要 SQL 迁移等可例外。不要为达到行数而拆碎代码，也不要求所有模块采用相同目录。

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
- UI 文案使用现有国际化资源；颜色、排版、组件样式遵守产品设计规范。不得在各页面重复散落业务文案或同一主题样式。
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

每项异步任务必须有明确的所有者及完成、失败、取消语义。Future / Promise 不得无意丢弃；明确的后台任务也要处理错误和释放资源，不能以 void、unawaited 或空 catch 掩盖失败。只在实际需要的请求或任务边界设置超时、取消及重试，不层层重复。连接断开、UI 销毁不等同于 Agent 停止，执行生命周期由 Host 与 Pi 管理。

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

## TypeScript / Node.js

以 TypeScript Handbook、Node.js API 文档为语言和运行时依据，Google TypeScript Style Guide 作为风格参考，不照搬 Google 内部工程约定。ESM，package.json 使用 type: module。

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
- 正式 Host 使用 tsc 编译为 JavaScript 再由 Node.js 运行；NodeNext 下自有相对 ESM 导入使用编译产物对应的 .js 扩展名，不依赖隐式目录索引、开发加载器或打包器解析规则。不要仅依赖 Node.js 的 TypeScript 类型擦除作为类型检查。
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

- Host 请求及事件处理避免同步文件 I/O、同步子进程及长时间 CPU 操作，使用 Node.js 的异步 API；启动初始化等不影响交互的短操作可按实际情况使用同步 API。
- 需要支持取消的操作优先复用 Pi 的取消能力以及底层支持的 AbortSignal / AbortController；取消必须传递给实际任务，不能只改变客户端显示。使用 Promise.all 仅在任务独立、并发量可控且失败语义匹配时；不要使用 async forEach 误以为会等待所有操作完成。
- 对事件监听、定时器、WebSocket、文件句柄和子进程明确生命周期，在完成、失败、取消或 Host 关闭时按实际所有权释放。不要每层都重复清理同一资源。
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
- Host API、WS 协议、重连后真实状态、权限和工作区访问。
- 工具审批（实现后）、业务持久化及迁移、重要 Bug 的回归。
- 复杂业务规则及关键跨模块集成；少量真正需要的端到端验证。

通常不测试 getter/setter、普通 DTO 构造、简单参数转发、静态 UI、标准库/第三方已有行为、Mock 预设返回值。避免绑定内部调用顺序、无实际风险的边缘枚举和大量脆弱快照测试。测试应观察业务结果。

Flutter 使用 flutter_test 与必要的 integration_test；Host 使用 node:test、node:assert/strict。默认使用可控模型替身，不依赖付费模型；实际 Pi 和模型连接按需单独集成验证。界面修改需要实际运行检查布局和交互，不以编译通过代替视觉验证。

## 依赖、Git 与交付

提交 pubspec.lock 和 package-lock.json；CI 使用 npm ci。锁定经过验证的 SDK 与核心依赖版本，新增依赖先检查功能价值、维护状态、许可、性能和标准库替代方案。不提前建立复杂构建工具链。核心技术变更记录原因，必要时建立 ADR；普通依赖更新不要求 ADR。

采用 main 主干和短期 feat/、fix/、refactor/ 分支，不使用复杂 Git Flow。提交采用 Conventional Commits，如 feat(agent): add session support。单次提交保持明确意图；不提交凭据、用户数据、构建产物或无权公开的源码。

交付检查：功能正确性、命名与编码风格、类型及异步生命周期、职责拆分、无多余抽象与防御、有效测试、性能、依赖及冗余、不合理的硬编码、安全、UI/UX。运行受影响的格式化、静态检查、构建和测试，明确未执行项；不宣称未经验证的结果。控制改动范围，不夹带无关重构。

## 参考资料

- [Effective Dart](https://dart.dev/effective-dart)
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
- [Node.js 测试运行器](https://nodejs.org/api/test.html)
- [Fastify 验证与序列化](https://fastify.dev/docs/latest/Reference/Validation-and-Serialization/)
- [The Practical Test Pyramid](https://martinfowler.com/articles/practical-test-pyramid.html)
- [YAGNI](https://martinfowler.com/bliki/Yagni.html)
- [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/)
