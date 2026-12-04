import type { buildRuntimeServer } from './server.js';

const SHUTDOWN_TIMEOUT_MS = 8_000;

async function main(): Promise<void> {
  let closing = false;
  let initializing: ReturnType<typeof buildRuntimeServer> | null = null;

  const shutdown = async (signal: string) => {
    if (closing) return;
    closing = true;
    // A terminated Client can no longer force the process to exit if cleanup stalls.
    setTimeout(() => process.exit(1), SHUTDOWN_TIMEOUT_MS).unref();
    process.stderr.write(`Qingluan runtime shutting down (${signal})\n`);
    try {
      const server = await initializing;
      await server?.close();
      process.exit(0);
    } catch (error) {
      process.stderr.write(
        `Runtime shutdown error: ${error instanceof Error ? error.message : String(error)}\n`,
      );
      process.exit(1);
    }
  };

  process.once('SIGTERM', () => void shutdown('SIGTERM'));
  process.once('SIGINT', () => void shutdown('SIGINT'));

  // Register before loading the SDK, which can be slow on a cold start.
  if (process.env.QINGLUAN_CLIENT_STDIN === '1') {
    const onClientPipeClosed = () => void shutdown('CLIENT_PIPE_CLOSED');
    process.stdin.once('end', onClientPipeClosed);
    process.stdin.once('error', onClientPipeClosed);
    process.stdout.on('error', onClientPipeClosed);
    process.stderr.on('error', onClientPipeClosed);
    process.stdin.resume();
  }

  const { loadRuntimeConfig } = await import('./config.js');
  const { buildRuntimeServer: createServer } = await import('./server.js');
  if (closing) return;

  const config = loadRuntimeConfig();
  initializing = createServer(config, {
    onShutdownRequest: () => void shutdown('HTTP_SHUTDOWN'),
  });
  const server = await initializing;
  if (closing) return;

  const address = await server.app.listen({
    host: '127.0.0.1',
    port: config.port,
  });
  if (closing) return;
  const port = Number(new URL(address).port);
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
