import { lstat, realpath, stat } from 'node:fs/promises';
import { dirname, isAbsolute, relative, resolve, sep } from 'node:path';

function isOrdinaryPath(root: string, target: string): boolean {
  const path = relative(root, target);
  return (
    path !== '' &&
    !isAbsolute(path) &&
    path.split(sep).every((part) => !part.startsWith('.'))
  );
}

async function isSafeFilePath(
  cwd: string,
  path: string,
  canCreate: boolean,
): Promise<boolean> {
  const target = resolve(cwd, path);
  if (!isOrdinaryPath(resolve(cwd), target)) return false;
  try {
    const root = await realpath(cwd);
    let candidate = target;
    while (true) {
      try {
        // lstat distinguishes a missing target from a dangling symlink.
        await lstat(candidate);
        const resolved = await realpath(candidate);
        const metadata = await stat(resolved);
        if (candidate === target) {
          return metadata.isFile() && isOrdinaryPath(root, resolved);
        }
        return (
          metadata.isDirectory() &&
          (resolved === root || isOrdinaryPath(root, resolved))
        );
      } catch (error) {
        if (
          !canCreate ||
          !(error instanceof Error) ||
          !('code' in error) ||
          error.code !== 'ENOENT'
        ) {
          return false;
        }
        // A dangling symlink must not be treated as a new ordinary file.
        if ((await lstat(candidate).catch(() => null))?.isSymbolicLink()) {
          return false;
        }
        const parent = dirname(candidate);
        if (parent === candidate) return false;
        candidate = parent;
      }
    }
  } catch {
    // An unresolved path requires approval, not an implicit grant.
    return false;
  }
}

export async function isHighRiskToolCall(
  toolName: string,
  input: Record<string, unknown>,
  cwd: string,
): Promise<boolean> {
  if (toolName !== 'read' && toolName !== 'edit' && toolName !== 'write') {
    return true;
  }
  if (typeof input.path !== 'string' || input.path.trim() === '') return true;
  return !(await isSafeFilePath(cwd, input.path, toolName === 'write'));
}
