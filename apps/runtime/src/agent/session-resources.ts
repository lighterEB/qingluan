import type { Skill } from '@earendil-works/pi-coding-agent';

import type { RuntimeConfig } from '../config.js';
import type { AssistantStore } from '../database/assistant-store.js';
import type { SessionRecord } from '../database/session-store.js';
import type { WorkspaceTrustService } from '../workspace/trust-service.js';
import {
  resolveAssistantDefaults,
  selectAssistantSkills,
} from './assistant-config.js';
import { loadDefaultSkills } from './command-catalog.js';
import { isDirectory } from '../fs-utils.js';
import { isDetachedWorkspace, type ManagedSession } from './session-types.js';

export async function loadSessionSkillsById(
  deps: {
    readonly managed: ReadonlyMap<string, ManagedSession>;
    readonly config: RuntimeConfig;
    readonly assistantStore: AssistantStore;
    readonly trustService: WorkspaceTrustService;
    getRecordOrThrow(sessionId: string): SessionRecord;
    ensureManagedSession(record: SessionRecord): Promise<ManagedSession>;
  },
  sessionId: string,
): Promise<Skill[]> {
  const record = deps.getRecordOrThrow(sessionId);
  if (isDetachedWorkspace(record, deps.config.freeChatDir)) return [];
  const managed = deps.managed.has(sessionId)
    ? await deps.ensureManagedSession(record)
    : undefined;
  return loadSessionSkills({
    record,
    managed,
    config: deps.config,
    assistantStore: deps.assistantStore,
    trustService: deps.trustService,
  });
}

export async function loadSessionSkills(options: {
  record: SessionRecord;
  managed?: ManagedSession;
  config: RuntimeConfig;
  assistantStore: AssistantStore;
  trustService: WorkspaceTrustService;
}): Promise<Skill[]> {
  if (options.managed) {
    return options.managed.runtime.session.resourceLoader.getSkills().skills;
  }
  const hasWorkspace = options.record.workspaceId !== null;
  const cwd =
    hasWorkspace && !(await isDirectory(options.record.cwd))
      ? options.config.freeChatDir
      : options.record.cwd;
  const skills = await loadDefaultSkills({
    cwd,
    agentDir: options.config.agentDir,
    projectTrusted:
      hasWorkspace &&
      cwd === options.record.cwd &&
      options.trustService.isPathTrusted(cwd),
  });
  const assistant = resolveAssistantDefaults(
    options.record.assistantId,
    options.assistantStore,
  );
  return selectAssistantSkills(skills, assistant.skillIds);
}
