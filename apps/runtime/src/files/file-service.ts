import { open, readdir, realpath, stat } from 'node:fs/promises';
import { join, relative, resolve, sep } from 'node:path';

import { ServiceError } from '../settings/provider-service.js';

const IGNORED_DIRS = new Set([
  '.git',
  'node_modules',
  '.dart_tool',
  'build',
  'dist',
  'dist-test',
  'dist-spikes',
]);

const MAX_LIST_ENTRIES = 600;
const MAX_PREVIEW_BYTES = 256 * 1024;
const BINARY_PROBE_BYTES = 8 * 1024;

export interface WorkspaceFileEntry {
  readonly path: string;
  readonly name: string;
  readonly isDirectory: boolean;
  readonly size: number | null;
}

export interface FilePreviewResult {
  readonly path: string;
  readonly size: number;
  readonly isBinary: boolean;
  readonly truncated: boolean;
  readonly content: string | null;
}

export async function resolveSafeWorkspacePath(
  workspaceRoot: string,
  relativePath: string,
): Promise<string> {
  const realRoot = await realpath(workspaceRoot);
  const candidate = resolve(realRoot, relativePath);
  const realTarget = await realpath(candidate).catch(() => null);
  if (!realTarget) {
    throw new ServiceError(404, 'file_not_found', '目标文件或目录不存在');
  }
  const withinRoot =
    realTarget === realRoot || realTarget.startsWith(realRoot + sep);
  if (!withinRoot) {
    throw new ServiceError(
      403,
      'path_out_of_bounds',
      '禁止访问工作区之外的路径',
    );
  }
  return realTarget;
}

export async function listWorkspaceFiles(
  workspaceRoot: string,
  query = '',
): Promise<{ entries: WorkspaceFileEntry[]; truncated: boolean }> {
  const realRoot = await realpath(workspaceRoot);
  const normalizedQuery = query.trim().toLowerCase();
  const entries: WorkspaceFileEntry[] = [];
  let truncated = false;

  async function walk(currentDir: string): Promise<void> {
    if (entries.length >= MAX_LIST_ENTRIES) {
      truncated = true;
      return;
    }
    const dirItems = await readdir(currentDir, { withFileTypes: true });
    dirItems.sort((a, b) => {
      if (a.isDirectory() !== b.isDirectory()) {
        return a.isDirectory() ? -1 : 1;
      }
      return a.name.localeCompare(b.name);
    });

    for (const item of dirItems) {
      if (entries.length >= MAX_LIST_ENTRIES) {
        truncated = true;
        return;
      }
      if (item.isDirectory() && IGNORED_DIRS.has(item.name)) {
        continue;
      }
      const fullPath = join(currentDir, item.name);
      const relPath = relative(realRoot, fullPath).split(sep).join('/');
      const isDir = item.isDirectory();
      if (!normalizedQuery || relPath.toLowerCase().includes(normalizedQuery)) {
        let size: number | null = null;
        if (item.isFile()) {
          const info = await stat(fullPath).catch(() => null);
          size = info?.size ?? null;
        }
        entries.push({
          path: relPath,
          name: item.name,
          isDirectory: isDir,
          size,
        });
      }
      if (isDir) {
        await walk(fullPath);
      }
    }
  }

  await walk(realRoot);
  return { entries, truncated };
}

export async function readWorkspaceFilePreview(
  workspaceRoot: string,
  relativePath: string,
): Promise<FilePreviewResult> {
  if (!relativePath.trim()) {
    throw new ServiceError(400, 'invalid_path', '文件路径不能为空');
  }
  const safePath = await resolveSafeWorkspacePath(workspaceRoot, relativePath);
  const info = await stat(safePath);
  if (!info.isFile()) {
    throw new ServiceError(400, 'not_a_file', '目标路径不是普通文件');
  }

  const handle = await open(safePath, 'r');
  try {
    const readSize = Math.min(info.size, MAX_PREVIEW_BYTES);
    const buffer = Buffer.allocUnsafe(readSize);
    if (readSize > 0) {
      await handle.read(buffer, 0, readSize, 0);
    }
    const probeLen = Math.min(readSize, BINARY_PROBE_BYTES);
    const isBinary = buffer.subarray(0, probeLen).includes(0);
    if (isBinary) {
      return {
        path: relativePath,
        size: info.size,
        isBinary: true,
        truncated: false,
        content: null,
      };
    }
    return {
      path: relativePath,
      size: info.size,
      isBinary: false,
      truncated: info.size > MAX_PREVIEW_BYTES,
      content: buffer.toString('utf8'),
    };
  } finally {
    await handle.close();
  }
}
