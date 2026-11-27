import { timingSafeEqual } from 'node:crypto';
import type { FastifyReply, FastifyRequest } from 'fastify';

export function verifyToken(provided: string, expected: string): boolean {
  const a = Buffer.from(provided, 'utf8');
  const b = Buffer.from(expected, 'utf8');
  if (a.length !== b.length) return false;
  return timingSafeEqual(a, b);
}

export function extractBearerToken(
  authorizationHeader: string | undefined,
): string | null {
  if (!authorizationHeader) return null;
  const match = /^Bearer\s+(.+)$/i.exec(authorizationHeader.trim());
  return match ? match[1].trim() : null;
}

export function isAllowedOrigin(origin: string | undefined): boolean {
  if (!origin) return true;
  try {
    const parsed = new URL(origin);
    return (
      (parsed.protocol === 'http:' || parsed.protocol === 'https:') &&
      (parsed.hostname === '127.0.0.1' ||
        parsed.hostname === 'localhost' ||
        parsed.hostname === '::1')
    );
  } catch {
    return false;
  }
}

export function createAuthHook(expectedToken: string) {
  return async function authOnRequest(
    request: FastifyRequest,
    reply: FastifyReply,
  ): Promise<void> {
    if (!isAllowedOrigin(request.headers.origin)) {
      await reply.code(403).send({
        error: 'forbidden_origin',
        message: '不允许的请求来源',
      });
      return;
    }

    const token = extractBearerToken(request.headers.authorization);
    if (!token || !verifyToken(token, expectedToken)) {
      await reply.code(401).send({
        error: 'unauthorized',
        message: '连接凭据无效',
      });
    }
  };
}
