import { readFileSync, writeFileSync } from 'node:fs';

const read = (path) =>
  readFileSync(new URL('../' + path, import.meta.url), 'utf8').replace(/\r\n/g, '\n');
const version = read('VERSION').trim();
const match = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-(alpha|beta|rc)\.([1-9]\d*))?$/.exec(version);
if (!match || match.slice(1, 4).some((part) => Number(part) > 65535)) {
  throw new Error('VERSION must be a Qingluan release version (e.g. 0.1.0-alpha.1)');
}
const nativeVersion = match.slice(1, 4).join('.');
const mode = process.argv[2] ?? '--check';
if (!['--check', '--sync'].includes(mode)) {
  throw new Error('Usage: node scripts/version.mjs [--check|--sync]');
}

const pubspecPath = 'apps/client/pubspec.yaml';
const pubspec = read(pubspecPath);
if (!/^version: .*$/m.test(pubspec)) {
  throw new Error('pubspec.yaml has no version field');
}
const files = new Map([
  [pubspecPath, pubspec.replace(/^version: .*$/m, 'version: ' + nativeVersion + '+1')],
  ['apps/client/lib/core/app_version.dart',
    '// Generated from VERSION by scripts/version.mjs.\nconst String appVersion = \''
    + version + '\';\n'],
  ['apps/runtime/src/app-version.ts',
    '// Generated from VERSION by scripts/version.mjs.\nexport const APP_VERSION = \''
    + version + '\';\n'],
]);

let stale = false;
for (const [path, expected] of files) {
  if (read(path) === expected) continue;
  if (mode === '--sync') {
    writeFileSync(new URL('../' + path, import.meta.url), expected);
    console.log('Updated ' + path);
  } else {
    console.error('Version drift: ' + path);
    stale = true;
  }
}
if (stale) {
  console.error('Run node scripts/version.mjs --sync in an authorized version change.');
  process.exitCode = 1;
} else {
  console.log('Qingluan ' + version + ' (native ' + nativeVersion + ')');
}
