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

## Dart / Flutter

遵循 Effective Dart。文件 snake_case.dart，类型 UpperCamelCase，方法和变量 lowerCamelCase。优先 final / const 和有意义的类型推断，避免 dynamic、无依据的 ! 和类型转换；使用 Future、Stream、async/await。使用 dart format、flutter analyze 和项目 lint。build() 只负责构建界面，不执行网络、文件等副作用。不要将 Java 编程习惯机械移植到 Dart。

## TypeScript / Node.js

ESM，package.json 使用 type: module。文件名 kebab-case.ts，类型 PascalCase，函数及变量 camelCase。优先函数、简单对象及不可变值；只有确需维护对象状态或生命周期时使用 class。禁用无依据的 any、类型断言和 @ts-ignore；第三方未知数据先验证再使用。基础 tsconfig：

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

使用 ESLint、Prettier、TypeScript 类型检查；不能以禁用规则或降低类型要求代替修复。具体测试构建配置按工程需求设置，不机械扩充。

## 注释和清理

代码标识符使用英文，项目规范使用简体中文。注释解释不明显的原因、约束、协议和取舍，不逐行复述代码。不留废弃注释代码、无用变量、空模块或不再使用的依赖。改变行为同时更新对应文档。涉及第三方 API 先查当前版本官方资料。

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

交付检查：功能正确性、职责拆分、无多余抽象与防御、有效测试、性能、依赖及冗余、安全、UI/UX。运行受影响的格式化、静态检查、构建和测试，明确未执行项；不宣称未经验证的结果。控制改动范围，不夹带无关重构。

## 参考资料

- [Effective Dart](https://dart.dev/effective-dart)
- [Flutter 性能建议](https://docs.flutter.dev/perf/best-practices)
- [TypeScript TSConfig](https://www.typescriptlang.org/tsconfig/)
- [Node.js 测试运行器](https://nodejs.org/api/test.html)
- [Fastify 验证与序列化](https://fastify.dev/docs/latest/Reference/Validation-and-Serialization/)
- [The Practical Test Pyramid](https://martinfowler.com/articles/practical-test-pyramid.html)
- [YAGNI](https://martinfowler.com/bliki/Yagni.html)
- [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/)
