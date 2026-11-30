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
