import { loadRuntimeConfig } from './config.js';
import { buildRuntimeServer } from './server.js';

async function main(): Promise<void> {
  const config = loadRuntimeConfig();
  let closing = false;
  let serverRef: Awaited<ReturnType<typeof buildRuntimeServer>> | null = null;

  const shutdown = async (signal: string) => {
    if (closing) return;
    closing = true;
    process.stderr.write(`Qingluan runtime shutting down (${signal})\n`);
    try {
      await serverRef?.close();
      process.exit(0);
    } catch (error) {
      process.stderr.write(
        `Runtime shutdown error: ${error instanceof Error ? error.message : String(error)}\n`,
      );
      process.exit(1);
    }
  };

  serverRef = await buildRuntimeServer(config, {
    onShutdownRequest: () => {
      void shutdown('HTTP_SHUTDOWN');
    },
  });

  process.once('SIGTERM', () => void shutdown('SIGTERM'));
  process.once('SIGINT', () => void shutdown('SIGINT'));

  const address = await serverRef.app.listen({
    host: '127.0.0.1',
    port: config.port,
  });
  const parsed = new URL(address);
  const port = Number(parsed.port);

  process.stdout.write(
    `${JSON.stringify({
      type: 'ready',
      host: '127.0.0.1',
      port,
      pid: process.pid,
      version: config.appVersion,
      piVersion: config.piVersion,
    })}\n`,
  );
}

main().catch((error) => {
  process.stderr.write(
    `Qingluan runtime failed to start: ${error instanceof Error ? (error.stack ?? error.message) : String(error)}\n`,
  );
  process.exit(1);
});
