import { spawnSync } from 'node:child_process';

import { APP_VERSION } from './app-version.js';

// Pi 根据命令参数中的 bun 识别包管理器。仅 CLI 子进程切换模式。
const [, , command, manager, ...args] = process.argv;
if (command === '--package-manager' && manager === 'bun') {
  const child = spawnSync(process.execPath, args, {
    env: { ...process.env, BUN_BE_BUN: '1' },
    stdio: 'inherit',
    windowsHide: true,
  });
  if (child.error) throw child.error;
  process.exit(child.status ?? 1);
}
if (command === '--version') {
  console.log(APP_VERSION);
  process.exit(0);
}

await import('./main.js');
