# Bun Runtime 迁移验证

基线 `918e64f`，2026-12-22，本地工作树。运行契约见[通信协议](../protocol.md)，构建见[客户端说明](../../apps/client/README.md)。产品版本、Pi 1.10.0、Fastify、SQLite 表结构和会话格式不因更换引擎改变。

## 现行实现

- `mise.toml` 和 `apps/runtime/package.json` 锁定 Bun 1.5.0。由原 npm 锁文件迁移 `bun.lock`，冻结安装。原锁文件的 262 个安装路径对应 261 个不同包名与版本组合，逐项对照完整性摘要无差异。Bun 执行 TypeScript、ESLint、Prettier 和测试；`node:test`、`node:sqlite` 等是 Bun 兼容接口，不运行 Node 进程。
- [构建入口](../../apps/runtime/build.mjs)校验 Bun 和 Pi 版本，编译正式源码及两个 Worker，不复制或改写业务代码。编译时嵌入 QuickJS；随包分发 Photon WASM、Pi SDK 的 `package.json` 和许可声明。Pi 从可执行文件旁的元数据读取真实版本，不再调用缺失的 `findPackageJSON`。SDK 的 Worker 路径约定升级时需复验。
- [代理](../../apps/runtime/src/settings/proxy-environment.ts)遵循 [Bun fetch 环境变量规则](https://bun.com/docs/runtime/networking/fetch)，替代无效的 undici dispatcher。配置与切换代理保留回环直连，清空后恢复继承值。
- Pi 未指定 `npmCommand` 时，[资源管理](../../apps/runtime/src/resources/package-command.ts)按进程设置命令，不保存绝对路径。编译模式以 `--package-manager bun` 启动独立子进程，再以 `BUN_BE_BUN=1` 复用同一文件的 [Bun CLI](https://bun.com/docs/compiler/executables#act-as-the-bun-cli)。不再需要预研用的符号链接。不能使用移除 CLI 的裁剪构建。第三方脚本显式依赖 `node` 或 `npx` 的情况不在此兼容范围内。
- Flutter 直接启动包内二进制。正式构建默认使用青鸾原数据目录，不继承旧 `QingluanBunSpike21` 预研目录。测试用临时 HOME 和 `QINGLUAN_DATA_DIR`，不要让多个实例共用同一目录。

## 本机复验

macOS Intel，Flutter 3.50.1 / Dart 3.14.0、Xcode 26.6、Bun 1.5.0。仅使用临时数据和本地回环模型。无 Node/npm 的 PATH 下完成冻结安装、构建和测试。测试驱动使用 Bun，不依赖全局 npm 或 Pi。

```sh
# apps/runtime
bun install --frozen-lockfile --ignore-scripts
bun run typecheck
bun run check:spikes
bun run lint
bun run format:check
bun run build
bun run test
bun run test:spikes
# macOS / Linux：将该变量改为目标包内二进制绝对路径可复验实际产物
QINGLUAN_RUNTIME_PATH="$PWD/dist/qingluan-runtime" bun test --timeout=30000 ./spikes/bun/smoke.ts
```

| 验证 | 结果 |
| --- | --- |
| Runtime / Pi 预研 | 141/141、26/26 |
| Flutter | 230/230；其中双进程及启动路径 10 项另行复验 |
| macOS Release | 原生 x86_64，Impeller 关闭；临时签名严格检查通过。整包复制至仓库外带中文和空格的目录，验证客户端握手、包内进程身份、临时数据库、正常退出及进程清理 |
| 编译产物专项 | 4/4。会话、真实审批写文件、流式增量、重启回读、HTTP 和管道退出；独立代理；动态扩展、图片 Worker、QuickJS 调用 stdio MCP；本地注册表安装带 ESM 依赖的扩展、发现和卸载 |

## 数据回读与回退

在同一个临时数据目录顺序启动迁移前 Node 26.13.1 产物、Bun Release 包内 Runtime、旧 Node 产物、Bun 产物。每次关闭前确认任务完成，下一次读取原会话 ID 和历史，再经回环模型追加一轮。四次消息数依次为 2、4、6、8，配置与会话均可继续使用。旧产物仅作为一次性迁移对照，不进入 CI 或分发。该验证不覆盖真实用户数据、并发写入或应用安装升级。

## 预研对照与遗留风险

迁移前同一 Intel 机器用带计时点的 Flutter 客户端各预热一次，交替启动五轮，工作台首帧回调中位数从 1984 ms 降至 1229 ms。旧测试包仅用于比较，不能作为当前版本冷启动或其他平台的验收结果。原临时源码补丁和测试包生成器已移除。

Windows、Linux、Apple Silicon、旧用户数据升级与回退、真实代理和模型、原生模块及依赖安装脚本、长时间稳定性、分发签名和公证未验收。Bun [上游许可说明](../../apps/runtime/licenses/bun-1.5.0.md)涉及静态链接 JavaScriptCore 的 LGPL 义务，随包复制声明不等于满足全部分发要求。不得以此次本地构建替代 CI 和发布审批。
