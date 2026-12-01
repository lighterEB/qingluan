import { mkdir } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { homedir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const piPackageJson = require(
  join(
    dirname(
      fileURLToPath(import.meta.resolve('@earendil-works/pi-coding-agent')),
    ),
    '..',
    'package.json',
  ),
) as { version: string };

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

  const appVersion = env.QINGLUAN_APP_VERSION?.trim() || '1.0.0-dev';

  return {
    token,
    dataDir,
    agentDir: join(dataDir, 'agent'),
    sessionsDir: join(dataDir, 'sessions'),
    freeChatDir: join(dataDir, 'free-chat'),
    dbPath: join(dataDir, 'qingluan.sqlite'),
    port,
    appVersion,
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
