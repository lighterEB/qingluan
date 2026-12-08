import { isAbsolute, relative, sep } from 'node:path';

import type { Skill } from '@earendil-works/pi-coding-agent';

export function skillStableId(
  scope: string,
  source: string,
  name: string,
  path: string,
): string {
  return scope === 'project'
    ? JSON.stringify([scope, source, name, path])
    : `${scope}:${source}:${name}`;
}

export function stableSkillId(skill: Skill): string {
  return skillStableId(
    skill.sourceInfo.scope,
    skill.sourceInfo.source,
    skill.name,
    skill.filePath,
  );
}

// The user ID stores the package source verbatim; project IDs additionally
// include the actual skill path, so equal sources in different workspaces
// cannot be mistaken for one another.
export function packageSkillMatcher(
  scope: 'user' | 'project',
  source: string,
  root: string | undefined,
): (id: string) => boolean {
  if (scope === 'user') {
    return (id) =>
      id.startsWith('user:') && id.slice(5, id.lastIndexOf(':')) === source;
  }
  return (id) => {
    if (!root || !id.startsWith('[')) return false;
    let parts: unknown;
    try {
      parts = JSON.parse(id);
    } catch {
      return false;
    }
    if (
      !Array.isArray(parts) ||
      parts[0] !== 'project' ||
      parts[1] !== source ||
      typeof parts[3] !== 'string'
    )
      return false;
    const path = relative(root, parts[3]);
    return path !== '..' && !path.startsWith('..' + sep) && !isAbsolute(path);
  };
}
