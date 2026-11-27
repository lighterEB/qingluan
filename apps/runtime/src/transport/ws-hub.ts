import type { RuntimeWsEvent } from './events.js';

export interface WsClientSocket {
  readonly readyState: number;
  send(data: string): void;
  close(code?: number, data?: string): void;
  once(event: 'close' | 'error', listener: () => void): unknown;
}

const WS_OPEN_STATE = 1;

export class WsHub {
  private readonly clients = new Set<WsClientSocket>();

  add(socket: WsClientSocket, initialEvent?: RuntimeWsEvent): void {
    this.clients.add(socket);
    socket.once('close', () => {
      this.clients.delete(socket);
    });
    socket.once('error', () => {
      this.clients.delete(socket);
    });
    if (initialEvent && socket.readyState === WS_OPEN_STATE) {
      socket.send(JSON.stringify(initialEvent));
    }
  }

  broadcast(event: RuntimeWsEvent): void {
    const payload = JSON.stringify(event);
    for (const socket of this.clients) {
      if (socket.readyState === WS_OPEN_STATE) {
        socket.send(payload);
      }
    }
  }

  closeAll(): void {
    for (const socket of this.clients) {
      socket.close(1001, 'Runtime shutting down');
    }
    this.clients.clear();
  }
}
