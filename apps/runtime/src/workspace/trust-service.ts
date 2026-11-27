import { existsSync } from 'node:fs';
import { resolve } from 'node:path';

import {
  hasTrustRequiringProjectResources,
  ProjectTrustStore,
} from '@earendil-works/pi-coding-agent';

import type { ProjectResourcePolicy } from '../database/settings-store.js';

export type TrustDecision = 'trust' | 'deny' | 'deny_once' | 'reset';

export type WorkspaceTrustStatus =
  'trusted' | 'denied' | 'session_denied' | 'undecided';

export interface WorkspaceTrustInfo {
  readonly hasProtectedResources: boolean;
  readonly trustStatus: WorkspaceTrustStatus;
  readonly needsTrustPrompt: boolean;
}

export class WorkspaceTrustService {
  private readonly trustStore: ProjectTrustStore;
  private readonly denyOncePaths = new Set<string>();

  constructor(agentDir: string) {
    this.trustStore = new ProjectTrustStore(agentDir);
  }

  getInfo(cwd: string, policy: ProjectResourcePolicy): WorkspaceTrustInfo {
    const normalized = resolve(cwd);
    if (!existsSync(normalized)) {
      return {
        hasProtectedResources: false,
        trustStatus: 'undecided',
        needsTrustPrompt: false,
      };
    }

    const hasProtectedResources = hasTrustRequiringProjectResources(normalized);
    const saved = this.trustStore.get(normalized);
    let trustStatus: WorkspaceTrustStatus;
    if (saved === true) {
      trustStatus = 'trusted';
    } else if (saved === false) {
      trustStatus = 'denied';
    } else if (this.denyOncePaths.has(normalized)) {
      trustStatus = 'session_denied';
    } else {
      trustStatus = 'undecided';
    }

    return {
      hasProtectedResources,
      trustStatus,
      needsTrustPrompt:
        hasProtectedResources &&
        trustStatus === 'undecided' &&
        policy === 'ask',
    };
  }

  isPathTrusted(cwd: string): boolean {
    return this.trustStore.get(resolve(cwd)) === true;
  }

  applyDecision(cwd: string, decision: TrustDecision): void {
    const normalized = resolve(cwd);
    switch (decision) {
      case 'trust':
        this.denyOncePaths.delete(normalized);
        this.trustStore.set(normalized, true);
        break;
      case 'deny':
        this.denyOncePaths.delete(normalized);
        this.trustStore.set(normalized, false);
        break;
      case 'deny_once':
        this.trustStore.set(normalized, null);
        this.denyOncePaths.add(normalized);
        break;
      case 'reset':
        this.denyOncePaths.delete(normalized);
        this.trustStore.set(normalized, null);
        break;
    }
  }
}
