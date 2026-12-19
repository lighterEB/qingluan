import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';

({String label, V4PillTone tone}) providerStatus(
  AppLocalizations l10n,
  ProviderItem provider,
) {
  if (!provider.configured) {
    return (label: l10n.providerNotConfigured, tone: V4PillTone.neutral);
  }
  if (!provider.enabled) {
    return (label: l10n.providerStatusDisabled, tone: V4PillTone.neutral);
  }
  return switch (provider.lastCheck?.ok) {
    null => (label: l10n.providerConfigured, tone: V4PillTone.neutral),
    false => (label: l10n.providerStatusCheckFailed, tone: V4PillTone.danger),
    true => (label: l10n.providerStatusConnected, tone: V4PillTone.success),
  };
}

/// 目录页服务商分组。分组仅用于界面归类，不代表推荐排序。
enum ProviderGroup { configured, vendor, gateway, plan, custom }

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

ProviderGroup providerGroupOf(ProviderItem provider) {
  if (provider.configured) return ProviderGroup.configured;
  if (provider.isCustom) return ProviderGroup.custom;
  return _providerGroupById[provider.id] ?? ProviderGroup.custom;
}

/// 目录页分组的显示顺序。
const providerGroupOrder = <ProviderGroup>[
  ProviderGroup.configured,
  ProviderGroup.vendor,
  ProviderGroup.gateway,
  ProviderGroup.plan,
  ProviderGroup.custom,
];
