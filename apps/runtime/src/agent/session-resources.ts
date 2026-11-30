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
import type { ManagedSession } from './session-types.js';
import { isDirectory } from './session-types.js';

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
