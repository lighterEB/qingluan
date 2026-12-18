import 'settings_models.dart';

/// 目录页服务商分组。分组仅用于界面归类，不代表推荐排序。
enum ProviderGroup {
  connected,
  vendor,
  gateway,
  plan,
  preset,
  custom,
}

const _providerGroupById = <String, ProviderGroup>{
  'amazon-bedrock': ProviderGroup.vendor,
  'anthropic': ProviderGroup.vendor,
  'ant-ling': ProviderGroup.vendor,
  'azure': ProviderGroup.vendor,
  'baseten': ProviderGroup.vendor,
  'cerebras': ProviderGroup.vendor,
  'deepseek': ProviderGroup.vendor,
  'fireworks': ProviderGroup.vendor,
  'github-copilot': ProviderGroup.vendor,
  'google': ProviderGroup.vendor,
  'google-vertex': ProviderGroup.vendor,
  'groq': ProviderGroup.vendor,
  'huggingface': ProviderGroup.vendor,
  'kimi-coding': ProviderGroup.vendor,
  'meta': ProviderGroup.vendor,
  'minimax': ProviderGroup.vendor,
  'minimax-cn': ProviderGroup.vendor,
  'mistral': ProviderGroup.vendor,
  'moonshotai': ProviderGroup.vendor,
  'moonshotai-cn': ProviderGroup.vendor,
  'nvidia': ProviderGroup.vendor,
  'openai': ProviderGroup.vendor,
  'qwen-token-plan': ProviderGroup.vendor,
  'qwen-token-plan-cn': ProviderGroup.vendor,
  'qwen-token-plan-individual': ProviderGroup.vendor,
  'qwen-token-plan-individual-cn': ProviderGroup.vendor,
  'together': ProviderGroup.vendor,
  'typesafe': ProviderGroup.vendor,
  'xai': ProviderGroup.vendor,
  'xiaomi': ProviderGroup.vendor,
  'xiaomi-token-plan-ams': ProviderGroup.vendor,
  'xiaomi-token-plan-cn': ProviderGroup.vendor,
  'xiaomi-token-plan-sgp': ProviderGroup.vendor,
  'zai': ProviderGroup.vendor,
  'zai-coding-cn': ProviderGroup.vendor,
  'cloudflare-ai-gateway': ProviderGroup.gateway,
  'cloudflare-workers-ai': ProviderGroup.gateway,
  'openrouter': ProviderGroup.gateway,
  'vercel-ai-gateway': ProviderGroup.gateway,
  'google-ai-ultra': ProviderGroup.plan,
  'openai-codex': ProviderGroup.plan,
  'opencode': ProviderGroup.plan,
  'opencode-go': ProviderGroup.plan,
  'radius': ProviderGroup.plan,
};

/// 服务商在目录页中的分组；已配置服务商统一归入「已连接」。
ProviderGroup providerGroupOf(ProviderItem provider) {
  if (provider.configured) return ProviderGroup.connected;
  if (provider.isCustom) return ProviderGroup.custom;
  return _providerGroupById[provider.id] ?? ProviderGroup.custom;
}

/// 目录页分组的显示顺序。
const providerGroupOrder = <ProviderGroup>[
  ProviderGroup.connected,
  ProviderGroup.vendor,
  ProviderGroup.gateway,
  ProviderGroup.plan,
  ProviderGroup.preset,
  ProviderGroup.custom,
];
