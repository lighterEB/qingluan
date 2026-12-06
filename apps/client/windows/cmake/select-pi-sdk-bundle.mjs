import { access, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';

const sdk = '@earendil-works/pi-coding-agent';
const sdkRoot = join('node_modules', sdk);
const manifestPath = join(sdkRoot, 'package.json');
const bundledEntry = './dist/bundle/index.js';
const runtime = JSON.parse(await readFile('package.json', 'utf8'));
const manifest = JSON.parse(await readFile(manifestPath, 'utf8'));
const rootExport = manifest.exports?.['.'];

// Use Pi's own SDK bundle in the packaged copy only. Its location is not
// part of the public exports, so reassess this step when upgrading Pi.
if (
  manifest.version !== runtime.dependencies[sdk] ||
  rootExport?.import !== './dist/index.js'
) {
  throw new Error(`${sdk}: bundled SDK entry selection needs review`);
}
await access(join(sdkRoot, bundledEntry));
rootExport.import = bundledEntry;
await writeFile(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`);
