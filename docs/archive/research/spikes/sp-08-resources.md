# SP-08 Skills、Extensions、Packages 与重载

2026-11-27，Pi 1.6.1 / Node.js 26.13.1 / Linux x64。关联 P06-01/02/03/06/07/10/11/12/14/15、Q01-09。代码：[08-resources.test.ts](../../../../apps/runtime/spikes/08-resources.test.ts)。仅使用临时本地包和可信测试资源，无网络安装。

## 实测

- DefaultPackageManager.installAndPersist(localPath, { local: true }) 注册项目级本地包；SettingsManager.flush 后重建设置管理器，listConfiguredPackages 返回 scope/installedPath；resolve 返回启用状态、资源来源和 package 元数据。
- 本地 package.json 的 pi manifest 声明 extension 与 skill。DefaultResourceLoader.reload 发现两类资源。包配置 skills: [] 仅禁用技能，扩展保持加载。removeAndPersist 移除配置与资源引用，保留本地源文件；不存在的安装路径拒绝且不留下配置。
- /skill:fixture-skill 展开 SKILL.md 正文与参数，真实模型请求包含两者；注册的扩展命令由 prompt 分发，测试命令实际写入标记，未发模型请求。
- session.bindExtensions({ mode: 'json' }) 后 session.reload() 重建 ExtensionRunner；修改扩展源后的新命令生效、旧命令消失、会话 ID 不变。官方源码限制运行和压缩中重载。
- 2 个新增场景、累计 24 个测试通过；格式、类型、编译通过。

```sh
cd apps/runtime
mise exec -- npm run spike:08
mise exec -- npm run test:spikes
```

## 产品影响

优先使用 SDK 包管理、资源元数据及启用过滤，不自建独立插件注册表。区分配置启用、实际加载及失败；本地来源卸载仅移除配置，不删除原文件。资源列表/命令入口随实际加载更新；宿主重载应在相关任务结束后进行，重载不等于任意资源无损热更新。助手选择与资源范围、信任、引用清理仍需青鸾协调。未知 /skill 命令按 SDK 源码可能原样传递，UI 不得将未知项标为成功。npm/Git 网络安装、更新和卸载、包脚本安全、扩展自定义 UI、模板和三平台兼容性未实测；范围仍按功能基线，不能据本地包验证宣称远程包闭环完成。

依据：[Packages](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/packages.md)、[Skills](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/skills.md)、[Extensions](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/extensions.md)、[SDK](https://github.com/earendil-works/pi/blob/v1.6.1/packages/coding-agent/docs/sdk.md)。
