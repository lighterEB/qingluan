import { open, stat } from 'node:fs/promises';

import { ServiceError } from './settings/provider-service.js';

export const BINARY_PROBE_BYTES = 8 * 1024;

export interface BoundedFileRead {
  readonly buffer: Buffer;
  readonly size: number;
  readonly truncated: boolean;
  readonly isBinary: boolean;
}

export async function isDirectory(dirPath: string): Promise<boolean> {
  try {
    return (await stat(dirPath)).isDirectory();
  } catch {
    return false;
  }
}

export async function readBoundedFile(
  filePath: string,
  maxBytes: number,
  nonFileError: { code: string; message: string } = {
    code: 'not_a_file',
    message: '目标路径不是普通文件',
  },
): Promise<BoundedFileRead> {
  const info = await stat(filePath);
  if (!info.isFile()) {
    throw new ServiceError(400, nonFileError.code, nonFileError.message);
  }
  const handle = await open(filePath, 'r');
  try {
    const openedInfo = await handle.stat();
    if (!openedInfo.isFile()) {
      throw new ServiceError(400, nonFileError.code, nonFileError.message);
    }
    const targetBytes = Math.min(openedInfo.size, maxBytes);
    const buffer = Buffer.allocUnsafe(targetBytes);
    let bytesRead = 0;
    while (bytesRead < targetBytes) {
      const result = await handle.read(
        buffer,
        bytesRead,
        targetBytes - bytesRead,
        bytesRead,
      );
      if (result.bytesRead === 0) break;
      bytesRead += result.bytesRead;
    }
    const content = buffer.subarray(0, bytesRead);
    const probeLen = Math.min(bytesRead, BINARY_PROBE_BYTES);
    return {
      buffer: content,
      size: openedInfo.size,
      truncated: openedInfo.size > maxBytes,
      isBinary: content.subarray(0, probeLen).includes(0),
    };
  } finally {
    await handle.close();
  }
}
