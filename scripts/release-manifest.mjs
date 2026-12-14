import { createHash } from 'node:crypto';
import { createReadStream, readFileSync, statSync, writeFileSync } from 'node:fs';
import { basename, dirname, join } from 'node:path';
import { execFileSync } from 'node:child_process';

const [target, packagePath] = process.argv.slice(2);
if (!['linux-x64', 'windows-x64', 'macos-arm64', 'macos-x64'].includes(target) || !packagePath) {
  throw new Error('Usage: node scripts/release-manifest.mjs <target> <package>');
}
const sha = createHash('sha256');
for await (const chunk of createReadStream(packagePath)) sha.update(chunk);
const digest = sha.digest('hex');
const version = readFileSync('VERSION', 'utf8').trim();
const file = basename(packagePath);
const source = execFileSync('git', ['rev-parse', 'HEAD'], { encoding: 'utf8' }).trim();
const manifest = {
  version, source, target, file, sha256: digest,
  bytes: statSync(packagePath).size,
  node: process.versions.node,
  runId: process.env.GITHUB_RUN_ID ?? null,
  runAttempt: process.env.GITHUB_RUN_ATTEMPT ?? null,
  distributionSigned: false,
};
writeFileSync(join(dirname(packagePath), 'build-manifest.json'), JSON.stringify(manifest, null, 2) + '\n');
writeFileSync(join(dirname(packagePath), 'SHA256SUMS'), digest + '  ' + file + '\n');
console.log(JSON.stringify(manifest, null, 2));
