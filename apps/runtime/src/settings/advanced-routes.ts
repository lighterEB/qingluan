import type { FastifyInstance } from 'fastify';

import {
  DEFAULT_ADVANCED_SETTINGS,
  normalizeAdvancedSettings,
  SETTINGS_KEYS,
  type RuntimeAdvancedSettings,
  type SettingsStore,
} from '../database/settings-store.js';

export function applyProxyEnvironment(httpProxy: string): void {
  const trimmed = httpProxy.trim();
  if (trimmed) {
    process.env.HTTP_PROXY = trimmed;
    process.env.HTTPS_PROXY = trimmed;
  } else {
    delete process.env.HTTP_PROXY;
    delete process.env.HTTPS_PROXY;
  }
}

export function loadAdvancedSettings(
  settingsStore: SettingsStore,
): RuntimeAdvancedSettings {
  return normalizeAdvancedSettings(
    settingsStore.getJson<Partial<RuntimeAdvancedSettings>>(
      SETTINGS_KEYS.advancedSettings,
      DEFAULT_ADVANCED_SETTINGS,
    ),
  );
}

const patchAdvancedSchema = {
  type: 'object',
  properties: {
    compactionEnabled: { type: 'boolean' },
    compactionReserveTokens: { type: 'integer', minimum: 0, maximum: 200000 },
    compactionKeepRecentTokens: {
      type: 'integer',
      minimum: 0,
      maximum: 200000,
    },
    cacheWarming: { enum: ['off', 'streaming', 'idle'] },
    transport: { enum: ['auto', 'sse', 'websocket', 'websocket-cached'] },
    retryEnabled: { type: 'boolean' },
    retryMaxRetries: { type: 'integer', minimum: 0, maximum: 10 },
    httpProxy: { type: 'string' },
  },
} as const;

export function registerAdvancedSettingsRoutes(
  app: FastifyInstance,
  deps: {
    settingsStore: SettingsStore;
    onAdvancedChanged: () => Promise<void>;
  },
): void {
  app.get('/api/settings/advanced', async () => ({
    advanced: loadAdvancedSettings(deps.settingsStore),
  }));

  app.patch<{ Body: Partial<RuntimeAdvancedSettings> }>(
    '/api/settings/advanced',
    { schema: { body: patchAdvancedSchema } },
    async (request) => {
      const current = loadAdvancedSettings(deps.settingsStore);
      const next = normalizeAdvancedSettings({ ...current, ...request.body });
      deps.settingsStore.setJson(SETTINGS_KEYS.advancedSettings, next);
      applyProxyEnvironment(next.httpProxy);
      await deps.onAdvancedChanged();
      return { advanced: next };
    },
  );
}
