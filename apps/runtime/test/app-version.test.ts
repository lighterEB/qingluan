import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

import { loadRuntimeConfig } from '../src/config.js';

await test('Runtime reports its compiled product version', () => {
  const version = readFileSync(
    new URL('../../../../VERSION', import.meta.url),
    'utf8',
  ).trim();
  const env = { QINGLUAN_RUNTIME_TOKEN: 'fixture' };
  assert.equal(loadRuntimeConfig(env).appVersion, version);
  assert.equal(
    loadRuntimeConfig({ ...env, QINGLUAN_APP_VERSION: version }).appVersion,
    version,
  );
  assert.throws(
    () =>
      loadRuntimeConfig({
        ...env,
        QINGLUAN_APP_VERSION: '0.0.0',
      }),
    /does not match Runtime/,
  );
});
