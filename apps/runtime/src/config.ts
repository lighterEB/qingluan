import { mkdir } from 'node:fs/promises';
import { createRequire, findPackageJSON } from 'node:module';
import { homedir } from 'node:os';
import { join, resolve } from 'node:path';

import { APP_VERSION } from './app-version.js';

const piPackagePath = findPackageJSON(
  '@earendil-works/pi-coding-agent',
  import.meta.url,
);
if (!piPackagePath) throw new Error('Pi SDK package.json not found');
const piPackageJson = createRequire(import.meta.url)(piPackagePath) as {
  version: string;
};

export const PI_SDK_VERSION = piPackageJson.version;

export interface RuntimeConfig {
  readonly token: string;
  readonly dataDir: string;
  readonly agentDir: string;
  readonly sessionsDir: string;
  readonly freeChatDir: string;
  readonly dbPath: string;
  readonly port: number;
  readonly appVersion: string;
  readonly piVersion: string;
}

function resolveDefaultDataDir(): string {
  const home = homedir();
  if (process.platform === 'darwin') {
    return join(home, 'Library', 'Application Support', 'Qingluan');
  }
  if (process.platform === 'win32') {
    const appData = process.env.APPDATA ?? join(home, 'AppData', 'Roaming');
    return join(appData, 'Qingluan');
  }
  const xdgData = process.env.XDG_DATA_HOME ?? join(home, '.local', 'share');
  return join(xdgData, 'qingluan');
}

export function loadRuntimeConfig(
  env: NodeJS.ProcessEnv = process.env,
): RuntimeConfig {
  const token = env.QINGLUAN_RUNTIME_TOKEN?.trim();
  if (!token) {
    throw new Error('QINGLUAN_RUNTIME_TOKEN is required');
  }

  const rawDataDir = env.QINGLUAN_DATA_DIR?.trim();
  const dataDir = resolve(rawDataDir || resolveDefaultDataDir());

  const rawPort = env.QINGLUAN_PORT?.trim();
  const port = rawPort ? Number(rawPort) : 0;
  if (!Number.isInteger(port) || port < 0 || port > 65535) {
    throw new Error(`Invalid QINGLUAN_PORT: ${rawPort}`);
  }

  const clientVersion = env.QINGLUAN_APP_VERSION?.trim();
  if (clientVersion && clientVersion !== APP_VERSION) {
    throw new Error(
      `Client version ${clientVersion} does not match Runtime ${APP_VERSION}`,
    );
  }

  return {
    token,
    dataDir,
    agentDir: join(dataDir, 'agent'),
    sessionsDir: join(dataDir, 'sessions'),
    freeChatDir: join(dataDir, 'free-chat'),
    dbPath: join(dataDir, 'qingluan.sqlite'),
    port,
    appVersion: APP_VERSION,
    piVersion: PI_SDK_VERSION,
  };
}

export async function ensureRuntimeDirs(config: RuntimeConfig): Promise<void> {
  await Promise.all([
    mkdir(config.dataDir, { recursive: true }),
    mkdir(config.agentDir, { recursive: true }),
    mkdir(config.sessionsDir, { recursive: true }),
    mkdir(config.freeChatDir, { recursive: true }),
  ]);
}
