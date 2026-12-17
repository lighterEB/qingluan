import type { AutoApprovalRuleRecord } from '../database/auto-approval-store.js';
import type {
  PipelineRecord,
  PipelineStep,
} from '../database/pipeline-store.js';
import type { ApprovalPolicy } from '../database/settings-store.js';
import type { SubagentRunPayload } from '../transport/events.js';
import type { RunSubagentInput } from './subagent-orchestrator.js';

export function renderPipelineTemplate(
  template: string,
  input: string,
  previousOutput: string,
): string {
  return template.replace(
    /\{\{(input|previous)\}\}/g,
    (_match, token: string) => (token === 'input' ? input : previousOutput),
  );
}

export function groupPipelineSteps(
  steps: readonly PipelineStep[],
): PipelineStep[][] {
  const groups: PipelineStep[][] = [];
  for (const step of steps) {
    const prev = groups.at(-1);
    if (
      step.parallelGroup &&
      prev &&
      prev[0]?.parallelGroup === step.parallelGroup
    ) {
      prev.push(step);
    } else {
      groups.push([step]);
    }
  }
  return groups;
}

export interface PipelineExecutionOptions {
  readonly pipeline: PipelineRecord;
  readonly input: string;
  readonly parentSessionId: string;
  readonly cwd: string;
  readonly isWorkspaceSession: boolean;
  readonly isProjectTrusted: boolean;
  readonly getIsProjectTrusted?: () => boolean;
  readonly parentModel?: {
    readonly providerId: string;
    readonly modelId: string;
  };
  readonly getPolicy: () => ApprovalPolicy;
  readonly listAutoApprovalRules: () => readonly AutoApprovalRuleRecord[];
  readonly onUsage?: RunSubagentInput['onUsage'];
}

export async function executePipeline(
  options: PipelineExecutionOptions,
  runSubagent: (input: RunSubagentInput) => Promise<SubagentRunPayload>,
): Promise<{ runs: SubagentRunPayload[]; finalOutput: string }> {
  const runs: SubagentRunPayload[] = [];
  let previousOutput = '';
  for (const group of groupPipelineSteps(options.pipeline.steps)) {
    const groupRuns = await Promise.all(
      group.map((step) =>
        runSubagent({
          parentSessionId: options.parentSessionId,
          cwd: options.cwd,
          isWorkspaceSession: options.isWorkspaceSession,
          isProjectTrusted: options.isProjectTrusted,
          ...(options.getIsProjectTrusted
            ? { getIsProjectTrusted: options.getIsProjectTrusted }
            : {}),
          ...(options.parentModel ? { parentModel: options.parentModel } : {}),
          roleId: step.roleId,
          task: renderPipelineTemplate(
            step.promptTemplate,
            options.input,
            previousOutput,
          ),
          depth: 1,
          pipelineId: options.pipeline.id,
          stepLabel: step.label,
          getPolicy: options.getPolicy,
          listAutoApprovalRules: options.listAutoApprovalRules,
          onUsage: options.onUsage,
        }),
      ),
    );
    runs.push(...groupRuns);
    const failed = groupRuns.find((run) => run.status !== 'completed');
    if (failed) return { runs, finalOutput: failed.errorMessage ?? '' };
    previousOutput = groupRuns
      .map((run) => `[${run.stepLabel ?? run.roleName}]\n${run.output ?? ''}`)
      .join('\n\n');
  }
  return { runs, finalOutput: previousOutput };
}
