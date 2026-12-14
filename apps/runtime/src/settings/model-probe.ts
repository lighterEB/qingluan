import type { Api, Model } from '@earendil-works/pi-ai';
import type { ModelRuntime } from '@earendil-works/pi-coding-agent';

export interface ModelCheckResult {
  readonly ok: boolean;
  readonly latencyMs: number;
  readonly message: string;
  readonly checkedAt: string;
}

export async function probeModel(
  runtime: ModelRuntime,
  model: Model<Api>,
): Promise<ModelCheckResult> {
  const started = Date.now();
  const signal = AbortSignal.timeout(12_000);
  let ok = false;
  let message = '模型调用失败，请检查凭据、模型 ID 与协议配置';
  try {
    const result = await runtime.completeSimple(
      model,
      {
        messages: [
          { role: 'user', content: 'Reply with OK.', timestamp: started },
        ],
      },
      {
        maxTokens: Math.min(32, model.maxTokens),
        signal,
      },
    );
    ok =
      !signal.aborted &&
      (result.stopReason === 'stop' || result.stopReason === 'length') &&
      result.content.some(
        (part) => part.type === 'text' && part.text.trim().length > 0,
      );
    if (ok) {
      message = '文本推理请求成功';
    } else if (signal.aborted) {
      message = '模型调用超时';
    } else if (result.stopReason === 'stop' || result.stopReason === 'length') {
      message = '模型未返回有效文本，请检查模型或输出限制';
    }
  } catch {
    if (signal.aborted) message = '模型调用超时';
  }
  return {
    ok,
    message,
    latencyMs: Date.now() - started,
    checkedAt: new Date().toISOString(),
  };
}
