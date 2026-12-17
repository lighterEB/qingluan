import { createReadStream } from 'node:fs';
import { stat } from 'node:fs/promises';
import { createInterface } from 'node:readline';

import { SessionManager } from '@earendil-works/pi-coding-agent';

import type { SessionRecord } from '../database/session-store.js';
import { ServiceError } from '../settings/provider-service.js';

export type SessionHistoryInspection =
  | { readonly status: 'ok'; readonly sessionId: string }
  | { readonly status: 'missing' }
  | { readonly status: 'empty' }
  | { readonly status: 'invalid'; readonly reason: string };

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function isMissingFileError(error: unknown): boolean {
  return (
    error instanceof Error &&
    'code' in error &&
    (error as NodeJS.ErrnoException).code === 'ENOENT'
  );
}

export async function inspectSessionHistoryFile(
  filePath: string,
): Promise<SessionHistoryInspection> {
  let fileSize: number;
  try {
    fileSize = (await stat(filePath)).size;
  } catch (error) {
    if (isMissingFileError(error)) return { status: 'missing' };
    return { status: 'invalid', reason: '无法读取会话历史文件' };
  }
  if (fileSize === 0) return { status: 'empty' };

  const stream = createReadStream(filePath, { encoding: 'utf8' });
  const lines = createInterface({ input: stream, crlfDelay: Infinity });
  try {
    let headerId: string | null = null;
    let lineNumber = 0;
    for await (const line of lines) {
      lineNumber += 1;
      if (!line.trim()) continue;
      let entry: unknown;
      try {
        entry = JSON.parse(line);
      } catch {
        return {
          status: 'invalid',
          reason: `第 ${lineNumber} 行不是有效 JSON`,
        };
      }
      if (!isRecord(entry)) {
        return {
          status: 'invalid',
          reason: `第 ${lineNumber} 行不是有效会话记录`,
        };
      }
      if (headerId === null) {
        if (
          entry.type !== 'session' ||
          typeof entry.id !== 'string' ||
          entry.id.length === 0
        ) {
          return {
            status: 'invalid',
            reason: '缺少有效的会话文件头',
          };
        }
        headerId = entry.id;
      }
    }
    if (headerId === null) return { status: 'empty' };
    return { status: 'ok', sessionId: headerId };
  } catch {
    return { status: 'invalid', reason: '无法读取会话历史文件' };
  } finally {
    lines.close();
    stream.destroy();
  }
}

export async function assertSessionHistoryConsistent(
  record: SessionRecord,
): Promise<void> {
  const inspection = await inspectSessionHistoryFile(record.sessionFile);
  switch (inspection.status) {
    case 'ok':
      if (inspection.sessionId === record.id) return;
      throw new ServiceError(
        409,
        'session_id_mismatch',
        '会话历史文件与索引记录的会话 ID 不一致',
      );
    case 'missing':
      throw new ServiceError(
        409,
        'session_file_missing',
        '会话历史文件不存在，会话索引已保留',
      );
    case 'empty':
      throw new ServiceError(
        409,
        'session_file_invalid',
        '会话历史文件为空或缺少有效会话头',
      );
    case 'invalid':
      throw new ServiceError(
        409,
        'session_file_invalid',
        `会话历史文件已损坏：${inspection.reason}`,
      );
  }
}

export async function openConsistentSessionManager(
  record: SessionRecord,
  sessionsDir?: string,
): Promise<SessionManager> {
  await assertSessionHistoryConsistent(record);
  const sessionManager = SessionManager.open(record.sessionFile, sessionsDir);
  if (sessionManager.getSessionId() !== record.id) {
    throw new ServiceError(
      409,
      'session_id_mismatch',
      '会话历史文件与索引记录的会话 ID 不一致',
    );
  }
  return sessionManager;
}
