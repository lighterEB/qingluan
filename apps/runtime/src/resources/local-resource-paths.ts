import { homedir } from 'node:os';
import { resolve } from 'node:path';

import type { SettingsManager } from '@earendil-works/pi-coding-agent';

export type LocalResourceKind = 'skill' | 'extension';

export function localResourcePaths(
  settings: SettingsManager,
  project: boolean,
  kind: LocalResourceKind,
): string[] {
  const scoped = project
    ? settings.getProjectSettings()
    : settings.getGlobalSettings();
  return [
    ...(kind === 'skill' ? (scoped.skills ?? []) : (scoped.extensions ?? [])),
  ];
}

export function setLocalResourcePaths(
  settings: SettingsManager,
  project: boolean,
  kind: LocalResourceKind,
  paths: string[],
): void {
  if (kind === 'skill') {
    if (project) settings.setProjectSkillPaths(paths);
    else settings.setSkillPaths(paths);
  } else {
    if (project) settings.setProjectExtensionPaths(paths);
    else settings.setExtensionPaths(paths);
  }
}

// Direct entries are references; glob/override entries are not import sources.
export function isDirectResourcePath(
  entry: string,
  base: string,
  path: string,
): boolean {
  if (/^[+!-]|[*?]/.test(entry)) return false;
  const expanded = entry.startsWith('~/')
    ? resolve(homedir(), entry.slice(2))
    : entry;
  return resolve(base, expanded) === resolve(path);
}

export function withoutResourcePath(
  entries: string[],
  base: string,
  path: string,
): string[] {
  return entries.filter(
    (entry) => !isDirectResourcePath(entry.replace(/^[+!-]/, ''), base, path),
  );
}
