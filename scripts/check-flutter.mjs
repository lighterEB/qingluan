import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const version = JSON.parse(readFileSync(0, 'utf8'));
assert.equal(version.frameworkVersion, process.env.FLUTTER_VERSION);
assert.equal(version.dartSdkVersion, process.env.DART_VERSION);
