import { readdir } from 'node:fs/promises';
import { join, resolve } from 'node:path';

import type { SessionRecord, SessionStore } from '../database/session-store.js';
import { inspectSessionHistoryFile } from './session-history.js';

export interface SessionStorageDiagnostics {
  readonly indexedSessions: number;
  readonly missingHistoryFiles: Array<{
    readonly sessionId: string;
    readonly sessionFile: string;
  }>;
  readonly invalidHistoryFiles: Array<{
    readonly sessionId: string;
    readonly sessionFile: string;
    readonly reason: string;
  }>;
  readonly mismatchedHistoryFiles: Array<{
    readonly sessionId: string;
    readonly sessionFile: string;
    readonly headerSessionId: string;
  }>;
  readonly orphanFiles: Array<{
    readonly sessionFile: string;
    readonly headerSessionId: string | null;
  }>;
}

interface IndexedSessionFindings {
  readonly indexedPaths: Set<string>;
  readonly missingHistoryFiles: SessionStorageDiagnostics['missingHistoryFiles'];
  readonly invalidHistoryFiles: SessionStorageDiagnostics['invalidHistoryFiles'];
  readonly mismatchedHistoryFiles: SessionStorageDiagnostics['mismatchedHistoryFiles'];
}

function isMissingFileError(error: unknown): boolean {
  return (
    error instanceof Error &&
    'code' in error &&
    (error as NodeJS.ErrnoException).code === 'ENOENT'
  );
}

async function inspectIndexedSessions(
  records: readonly SessionRecord[],
): Promise<IndexedSessionFindings> {
  const indexedPaths = new Set<string>();
  const missingHistoryFiles: Array<{
    sessionId: string;
    sessionFile: string;
  }> = [];
  const invalidHistoryFiles: Array<{
    sessionId: string;
    sessionFile: string;
    reason: string;
  }> = [];
  const mismatchedHistoryFiles: Array<{
    sessionId: string;
    sessionFile: string;
    headerSessionId: string;
  }> = [];

  for (const record of records) {
    indexedPaths.add(resolve(record.sessionFile));
    const inspection = await inspectSessionHistoryFile(record.sessionFile);
    if (inspection.status === 'missing') {
      missingHistoryFiles.push({
        sessionId: record.id,
        sessionFile: record.sessionFile,
      });
    } else if (inspection.status === 'empty') {
      invalidHistoryFiles.push({
        sessionId: record.id,
        sessionFile: record.sessionFile,
        reason: '会话历史文件为空',
      });
    } else if (inspection.status === 'invalid') {
      invalidHistoryFiles.push({
        sessionId: record.id,
        sessionFile: record.sessionFile,
        reason: inspection.reason,
      });
    } else if (inspection.sessionId !== record.id) {
      mismatchedHistoryFiles.push({
        sessionId: record.id,
        sessionFile: record.sessionFile,
        headerSessionId: inspection.sessionId,
      });
    }
  }

  return {
    indexedPaths,
    missingHistoryFiles,
    invalidHistoryFiles,
    mismatchedHistoryFiles,
  };
}

async function inspectOrphanFiles(
  sessionsDir: string,
  indexedPaths: ReadonlySet<string>,
): Promise<SessionStorageDiagnostics['orphanFiles']> {
  let entries;
  try {
    entries = await readdir(sessionsDir, { withFileTypes: true });
  } catch (error) {
    if (isMissingFileError(error)) return [];
    throw error;
  }
  const orphanFiles: Array<{
    sessionFile: string;
    headerSessionId: string | null;
  }> = [];
  for (const entry of entries) {
    if (!entry.isFile()) continue;
    const sessionFile = join(sessionsDir, entry.name);
    if (indexedPaths.has(resolve(sessionFile))) continue;
    let headerSessionId: string | null = null;
    if (entry.name.endsWith('.jsonl')) {
      const inspection = await inspectSessionHistoryFile(sessionFile);
      if (inspection.status === 'ok') headerSessionId = inspection.sessionId;
    }
    orphanFiles.push({ sessionFile, headerSessionId });
  }
  return orphanFiles;
}

export async function diagnoseSessionStorage(
  sessionStore: SessionStore,
  sessionsDir: string,
): Promise<SessionStorageDiagnostics> {
  const records = sessionStore.list({ includeArchived: true });
  const indexed = await inspectIndexedSessions(records);
  const orphanFiles = await inspectOrphanFiles(
    sessionsDir,
    indexed.indexedPaths,
  );
  return {
    indexedSessions: records.length,
    missingHistoryFiles: [...indexed.missingHistoryFiles].sort((a, b) =>
      a.sessionId.localeCompare(b.sessionId),
    ),
    invalidHistoryFiles: [...indexed.invalidHistoryFiles].sort((a, b) =>
      a.sessionId.localeCompare(b.sessionId),
    ),
    mismatchedHistoryFiles: [...indexed.mismatchedHistoryFiles].sort((a, b) =>
      a.sessionId.localeCompare(b.sessionId),
    ),
    orphanFiles: [...orphanFiles].sort((a, b) =>
      a.sessionFile.localeCompare(b.sessionFile),
    ),
  };
}
