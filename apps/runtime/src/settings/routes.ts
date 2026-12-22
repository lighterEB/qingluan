import type { FastifyInstance } from 'fastify';

import type { RuntimeConfig } from '../config.js';
import {
  SETTINGS_KEYS,
  type ApprovalPolicy,
  type CustomModelInput,
  type ModelDirectoryProtocol,
  type DefaultModelSetting,
  type ProjectResourcePolicy,
  type SettingsStore,
  type ThinkingLevelSetting,
} from '../database/settings-store.js';
import { ProviderService, ServiceError } from './provider-service.js';
import { validateThinkingLevel } from './provider-types.js';
import { parseGlobalApprovalPolicy } from './approval-policy.js';
import {
  discoverProviderModels,
  type DiscoverModelsInput,
} from './provider-discovery.js';
import {
  addCustomModelBodySchema,
  createProviderBodySchema,
  discoverModelsBodySchema,
  importDirectoryModelsBodySchema,
  modelMembershipBodySchema,
  setModelEnabledBodySchema,
  setProviderApiKeyBodySchema,
  updateAppSettingsBodySchema,
  updateProviderBodySchema,
} from './request-schemas.js';

export interface SettingsRouteDeps {
  readonly config: RuntimeConfig;
  readonly settingsStore: SettingsStore;
  readonly providerService: ProviderService;
  readonly isBusyWithProvider: (providerId: string) => boolean;
  readonly getActiveTaskCount: () => number;
}

function assertProviderNotBusy(
  providerId: string,
  deps: SettingsRouteDeps,
): void {
  if (deps.isBusyWithProvider(providerId)) {
    throw new ServiceError(
      409,
      'provider_busy',
      '该服务商有任务正在运行，暂不可更改配置',
    );
  }
}

function registerProviderRoutes(
  app: FastifyInstance,
  deps: SettingsRouteDeps,
): void {
  app.get('/api/providers', async () => ({
    providers: deps.providerService.listProviders(),
  }));

  app.post<{
    Body: {
      id: string;
      name: string;
      api: string;
      baseUrl: string;
      apiKey?: string;
      directoryProtocol?: ModelDirectoryProtocol;
      models?: CustomModelInput[];
    };
  }>(
    '/api/providers',
    { schema: { body: createProviderBodySchema } },
    async (request, reply) => {
      const provider = await deps.providerService.addCustomProvider(
        request.body,
      );
      return reply.code(201).send({ provider });
    },
  );

  app.patch<{
    Params: { id: string };
    Body: {
      name?: string;
      api?: string;
      baseUrl?: string;
      enabled?: boolean;
      directoryProtocol?: ModelDirectoryProtocol;
    };
  }>(
    '/api/providers/:id',
    { schema: { body: updateProviderBodySchema } },
    async (request) => {
      assertProviderNotBusy(request.params.id, deps);
      return {
        provider: await deps.providerService.updateProvider(
          request.params.id,
          request.body,
        ),
      };
    },
  );

  app.delete<{ Params: { id: string } }>(
    '/api/providers/:id',
    async (request, reply) => {
      await deps.providerService.deleteCustomProvider(
        request.params.id,
        deps.isBusyWithProvider,
      );
      return reply.code(204).send();
    },
  );

  app.put<{ Params: { id: string }; Body: { apiKey: string } }>(
    '/api/providers/:id/api-key',
    { schema: { body: setProviderApiKeyBodySchema } },
    async (request) => {
      assertProviderNotBusy(request.params.id, deps);
      return {
        provider: await deps.providerService.setApiKey(
          request.params.id,
          request.body.apiKey,
        ),
      };
    },
  );

  app.delete<{ Params: { id: string } }>(
    '/api/providers/:id/api-key',
    async (request) => {
      assertProviderNotBusy(request.params.id, deps);
      return {
        provider: await deps.providerService.removeApiKey(request.params.id),
      };
    },
  );

  app.post<{ Params: { id: string } }>(
    '/api/providers/:id/check',
    async (request) => ({
      result: await deps.providerService.checkConnection(request.params.id),
    }),
  );
}

function registerDirectoryRoutes(
  app: FastifyInstance,
  deps: SettingsRouteDeps,
): void {
  app.post<{ Body: DiscoverModelsInput }>(
    '/api/providers/discover',
    { schema: { body: discoverModelsBodySchema } },
    async (request) => ({
      models: await discoverProviderModels(request.body),
    }),
  );

  app.post<{ Params: { id: string } }>(
    '/api/providers/:id/refresh',
    async (request) => {
      const id = request.params.id;
      assertProviderNotBusy(id, deps);
      return deps.providerService.refreshDirectory(id, () =>
        assertProviderNotBusy(id, deps),
      );
    },
  );

  app.post<{
    Params: { id: string };
    Body: { models: CustomModelInput[]; refreshedAt: string };
  }>(
    '/api/providers/:id/import-models',
    { schema: { body: importDirectoryModelsBodySchema } },
    async (request, reply) => {
      const id = request.params.id;
      assertProviderNotBusy(id, deps);
      await deps.providerService.importDirectory(
        id,
        request.body.models,
        request.body.refreshedAt,
      );
      return reply.code(204).send();
    },
  );
}

function registerModelRoutes(
  app: FastifyInstance,
  deps: SettingsRouteDeps,
): void {
  app.get('/api/models', async () => ({
    models: deps.providerService.listModels(),
  }));

  app.put<{
    Params: { providerId: string; modelId: string };
    Body: { managed: boolean };
  }>(
    '/api/models/:providerId/:modelId/membership',
    { schema: { body: modelMembershipBodySchema } },
    async (request, reply) => {
      const { providerId, modelId } = request.params;
      assertProviderNotBusy(providerId, deps);
      deps.providerService.setModelManaged(
        providerId,
        modelId,
        request.body.managed,
      );
      return reply.code(204).send();
    },
  );

  app.post<{ Params: { providerId: string; modelId: string } }>(
    '/api/models/:providerId/:modelId/check',
    async (request) => {
      const { providerId, modelId } = request.params;
      assertProviderNotBusy(providerId, deps);
      return {
        result: await deps.providerService.checkModel(providerId, modelId),
      };
    },
  );

  app.post<{ Params: { id: string }; Body: CustomModelInput }>(
    '/api/providers/:id/models',
    { schema: { body: addCustomModelBodySchema } },
    async (request, reply) => {
      const model = await deps.providerService.addCustomModel(
        request.params.id,
        request.body,
      );
      return reply.code(201).send({ model });
    },
  );

  app.patch<{
    Params: { providerId: string; modelId: string };
    Body: { enabled: boolean };
  }>(
    '/api/models/:providerId/:modelId',
    { schema: { body: setModelEnabledBodySchema } },
    async (request) => ({
      model: deps.providerService.setModelEnabled(
        request.params.providerId,
        request.params.modelId,
        request.body.enabled,
      ),
    }),
  );

  app.put<{
    Params: { providerId: string; modelId: string };
    Body: CustomModelInput;
  }>(
    '/api/models/:providerId/:modelId',
    { schema: { body: addCustomModelBodySchema } },
    async (request) => {
      assertProviderNotBusy(request.params.providerId, deps);
      return {
        model: await deps.providerService.updateCustomModel(
          request.params.providerId,
          request.params.modelId,
          request.body,
        ),
      };
    },
  );

  app.delete<{ Params: { providerId: string; modelId: string } }>(
    '/api/models/:providerId/:modelId',
    async (request, reply) => {
      assertProviderNotBusy(request.params.providerId, deps);
      await deps.providerService.deleteCustomModel(
        request.params.providerId,
        request.params.modelId,
      );
      return reply.code(204).send();
    },
  );
}

function registerAppSettingsRoutes(
  app: FastifyInstance,
  deps: SettingsRouteDeps,
): void {
  app.get('/api/settings', async () => ({
    settings: deps.settingsStore.getSnapshot(),
  }));

  app.patch<{
    Body: {
      defaultModel?: DefaultModelSetting;
      defaultThinkingLevel?: ThinkingLevelSetting;
      approvalPolicy?: ApprovalPolicy | null;
      projectResourcePolicy?: ProjectResourcePolicy | null;
    };
  }>(
    '/api/settings',
    { schema: { body: updateAppSettingsBodySchema } },
    async (request) => {
      const body = request.body;
      const approvalPolicy =
        body.approvalPolicy === undefined
          ? undefined
          : parseGlobalApprovalPolicy(body.approvalPolicy);
      const defaultThinkingLevel =
        body.defaultThinkingLevel === undefined
          ? undefined
          : validateThinkingLevel(body.defaultThinkingLevel);
      if (
        body.projectResourcePolicy !== undefined &&
        body.projectResourcePolicy !== 'ask' &&
        body.projectResourcePolicy !== 'deny'
      ) {
        throw new ServiceError(400, 'invalid_policy', '无效的工作区资源策略');
      }
      if (body.defaultModel !== undefined) {
        const selection = body.defaultModel;
        if (selection.mode === 'fixed') {
          const model = deps.providerService
            .listModels()
            .find(
              (m) =>
                m.providerId === selection.providerId &&
                m.modelId === selection.modelId,
            );
          if (!model)
            throw new ServiceError(
              400,
              'model_not_found',
              '指定的默认模型不存在',
            );
          if (!model.managed)
            throw new ServiceError(
              400,
              'model_not_managed',
              '请先添加模型再设为默认模型',
            );
        }
        deps.settingsStore.setJson(
          SETTINGS_KEYS.defaultModel,
          body.defaultModel,
        );
      }
      if (defaultThinkingLevel !== undefined) {
        deps.settingsStore.setJson(
          SETTINGS_KEYS.defaultThinking,
          defaultThinkingLevel,
        );
      }
      if (approvalPolicy !== undefined) {
        deps.settingsStore.setJson(
          SETTINGS_KEYS.approvalPolicy,
          approvalPolicy,
        );
      }
      if (body.projectResourcePolicy !== undefined) {
        deps.settingsStore.setJson(
          SETTINGS_KEYS.projectResourcePolicy,
          body.projectResourcePolicy,
        );
      }
      return { settings: deps.settingsStore.getSnapshot() };
    },
  );
}

function registerDiagnosticsRoute(
  app: FastifyInstance,
  deps: SettingsRouteDeps,
): void {
  app.get('/api/diagnostics', async () => {
    const availableModels = deps.providerService
      .listModels()
      .filter((m) => m.available).length;
    return {
      diagnostics: {
        connected: true,
        runMode: 'local',
        activeTasks: deps.getActiveTaskCount(),
        availableModels,
        appVersion: deps.config.appVersion,
        piVersion: deps.config.piVersion,
        pid: process.pid,
      },
    };
  });
}

export function registerSettingsRoutes(
  app: FastifyInstance,
  deps: SettingsRouteDeps,
): void {
  registerProviderRoutes(app, deps);
  registerDirectoryRoutes(app, deps);
  registerModelRoutes(app, deps);
  registerAppSettingsRoutes(app, deps);
  registerDiagnosticsRoute(app, deps);
}
