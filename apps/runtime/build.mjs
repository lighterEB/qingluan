import { execFileSync } from 'node:child_process';
import { copyFileSync, mkdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import process from 'node:process';

const root = import.meta.dirname;
const metadata = (name) => JSON.parse(readFileSync(join(root, name), 'utf8'));
const { engines, dependencies } = metadata('package.json');
if (process.versions.bun !== engines.bun) {
  throw new Error(`Expected Bun ${engines.bun}`);
}
const sdk = '@earendil-works/pi-coding-agent';
const pkg = `node_modules/${sdk}/package.json`;
if (metadata(pkg).version !== dependencies[sdk]) {
  throw new Error('Pi SDK version mismatch');
}
const windows = process.platform === 'win32';
const licences = {
  'LICENSE.bun.md': `licenses/bun-${engines.bun}.md`,
  'LICENSE.photon.md': 'node_modules/@silvia-odwyer/photon-node/LICENSE.md',
  'LICENSE.quickjs-wasi': 'node_modules/quickjs-wasi/LICENSE',
};
const target = join(root, 'dist');
mkdirSync(target, { recursive: true });
execFileSync(
  process.execPath,
  [
    'build',
    'entry.mjs',
    'src/extensions/codemode/worker.ts',
    'src/utils/image-resize-worker.ts',
    '--compile',
    '--no-compile-autoload-dotenv',
    '--no-compile-autoload-bunfig',
    '--no-compile-autoload-package-json',
    ...(windows ? ['--windows-hide-console'] : []),
    '--outfile',
    join(target, windows ? 'qingluan-runtime.exe' : 'qingluan-runtime'),
  ],
  { cwd: root, stdio: 'inherit' },
);
// Pi 的 VERSION 和 Photon 在独立构建中都从可执行文件所在目录读取资源。
for (const [file, source] of Object.entries(licences)) {
  copyFileSync(join(root, source), join(target, file));
}
copyFileSync(join(root, pkg), join(target, 'package.json'));
copyFileSync(
  join(root, 'node_modules/@silvia-odwyer/photon-node/photon_rs_bg.wasm'),
  join(target, 'photon_rs_bg.wasm'),
);
