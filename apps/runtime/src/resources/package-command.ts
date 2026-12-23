import type { SettingsManager } from '@earendil-works/pi-coding-agent';

// 仅覆盖当前实例，不将本机路径写入 Pi 配置。保留用户指定的包管理器。
export function configurePackageCommand(settings: SettingsManager): void {
  if (settings.getNpmCommand()?.length) return;
  const compiled =
    import.meta.url.includes('$bunfs') || /~BUN|%7EBUN/.test(import.meta.url);
  settings.applyOverrides({
    npmCommand: compiled
      ? [process.execPath, '--package-manager', 'bun']
      : [process.execPath],
  });
}
