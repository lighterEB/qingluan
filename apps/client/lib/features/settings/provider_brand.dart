/// 模型服务商品牌图标映射。
///
/// 资产来自 `@lobehub/icons-static-svg`，许可与来源见 `apps/client/assets/brands/README.md`。
/// 未登记的服务商使用名称首字标识，不臆造图形。
class ProviderBrand {
  const ProviderBrand({required this.asset, required this.colored});

  /// 资产路径，相对 `apps/client/assets/`。
  final String asset;

  /// 彩色图形需放在浅色底容器中渲染；单色图形使用 currentColor 跟随主题。
  final bool colored;
}

/// 服务商图标资产（去重后共 33 个）。
const providerBrands = <String, ProviderBrand>{
  'amazon-bedrock': ProviderBrand(
    asset: 'assets/brands/amazon-bedrock.svg',
    colored: true,
  ),
  'ant-ling': ProviderBrand(asset: 'assets/brands/antgroup.svg', colored: true),
  'anthropic': ProviderBrand(
    asset: 'assets/brands/anthropic.svg',
    colored: false,
  ),
  'azure': ProviderBrand(asset: 'assets/brands/azure.svg', colored: true),
  'baseten': ProviderBrand(asset: 'assets/brands/baseten.svg', colored: false),
  'cerebras': ProviderBrand(asset: 'assets/brands/cerebras.svg', colored: true),
  'cloudflare-ai-gateway': ProviderBrand(
    asset: 'assets/brands/cloudflare.svg',
    colored: true,
  ),
  'cloudflare-workers-ai': ProviderBrand(
    asset: 'assets/brands/cloudflare.svg',
    colored: true,
  ),
  'deepinfra': ProviderBrand(
    asset: 'assets/brands/deepinfra.svg',
    colored: true,
  ),
  'deepseek': ProviderBrand(asset: 'assets/brands/deepseek.svg', colored: true),
  'doubao': ProviderBrand(asset: 'assets/brands/doubao.svg', colored: true),
  'fireworks': ProviderBrand(
    asset: 'assets/brands/fireworks.svg',
    colored: true,
  ),
  'github-copilot': ProviderBrand(
    asset: 'assets/brands/github-copilot.svg',
    colored: true,
  ),
  'google': ProviderBrand(asset: 'assets/brands/gemini.svg', colored: true),
  'google-ai-ultra': ProviderBrand(
    asset: 'assets/brands/gemini.svg',
    colored: true,
  ),
  'google-vertex': ProviderBrand(
    asset: 'assets/brands/google.svg',
    colored: true,
  ),
  'groq': ProviderBrand(asset: 'assets/brands/groq.svg', colored: false),
  'huggingface': ProviderBrand(
    asset: 'assets/brands/huggingface.svg',
    colored: true,
  ),
  'kimi-coding': ProviderBrand(asset: 'assets/brands/kimi.svg', colored: true),
  'lmstudio': ProviderBrand(
    asset: 'assets/brands/lmstudio.svg',
    colored: false,
  ),
  'meta': ProviderBrand(asset: 'assets/brands/meta.svg', colored: true),
  'minimax': ProviderBrand(asset: 'assets/brands/minimax.svg', colored: true),
  'minimax-cn': ProviderBrand(
    asset: 'assets/brands/minimax.svg',
    colored: true,
  ),
  'mistral': ProviderBrand(asset: 'assets/brands/mistral.svg', colored: true),
  'moonshotai': ProviderBrand(
    asset: 'assets/brands/moonshot.svg',
    colored: false,
  ),
  'moonshotai-cn': ProviderBrand(
    asset: 'assets/brands/moonshot.svg',
    colored: false,
  ),
  'nvidia': ProviderBrand(asset: 'assets/brands/nvidia.svg', colored: true),
  'ollama': ProviderBrand(asset: 'assets/brands/ollama.svg', colored: false),
  'openai': ProviderBrand(asset: 'assets/brands/openai.svg', colored: false),
  'openai-codex': ProviderBrand(
    asset: 'assets/brands/openai.svg',
    colored: false,
  ),
  'opencode': ProviderBrand(
    asset: 'assets/brands/opencode.svg',
    colored: false,
  ),
  'opencode-go': ProviderBrand(
    asset: 'assets/brands/opencode.svg',
    colored: false,
  ),
  'openrouter': ProviderBrand(
    asset: 'assets/brands/openrouter.svg',
    colored: true,
  ),
  'qwen-token-plan': ProviderBrand(
    asset: 'assets/brands/qwen.svg',
    colored: true,
  ),
  'qwen-token-plan-cn': ProviderBrand(
    asset: 'assets/brands/qwen.svg',
    colored: true,
  ),
  'qwen-token-plan-individual': ProviderBrand(
    asset: 'assets/brands/qwen.svg',
    colored: true,
  ),
  'qwen-token-plan-individual-cn': ProviderBrand(
    asset: 'assets/brands/qwen.svg',
    colored: true,
  ),
  'together': ProviderBrand(asset: 'assets/brands/together.svg', colored: true),
  'typesafe': ProviderBrand(
    asset: 'assets/brands/typesafe.svg',
    colored: false,
  ),
  'vercel-ai-gateway': ProviderBrand(
    asset: 'assets/brands/vercel.svg',
    colored: false,
  ),
  'xai': ProviderBrand(asset: 'assets/brands/xai.svg', colored: false),
  'zai': ProviderBrand(asset: 'assets/brands/zai.svg', colored: false),
  'zai-coding-cn': ProviderBrand(
    asset: 'assets/brands/zai.svg',
    colored: false,
  ),
};

/// 按服务商 ID 取品牌图标；未登记返回 null。
ProviderBrand? providerBrandFor(String providerId) =>
    providerBrands[providerId];

/// 按基础地址主机名匹配已知品牌图标，仅完全匹配时生效。
ProviderBrand? providerBrandForBaseUrl(String? baseUrl) {
  if (baseUrl == null || baseUrl.isEmpty) return null;
  final uri = Uri.tryParse(baseUrl);
  if (uri == null) return null;
  final host = uri.host;
  final providerId = _hostBrands[host] ?? _hostBrands['$host:${uri.port}'];
  return providerId == null ? null : providerBrands[providerId];
}

const _hostBrands = <String, String>{
  'api.anthropic.com': 'anthropic',
  'api.openai.com': 'openai',
  'api.deepseek.com': 'deepseek',
  'api.moonshot.cn': 'moonshotai-cn',
  'api.moonshot.ai': 'moonshotai',
  'api.mistral.ai': 'mistral',
  'api.together.xyz': 'together',
  'api.together.ai': 'together',
  'api.groq.com': 'groq',
  'api.x.ai': 'xai',
  'api.cerebras.ai': 'cerebras',
  'api.fireworks.ai': 'fireworks',
  'openrouter.ai': 'openrouter',
  'ai-gateway.vercel.sh': 'vercel-ai-gateway',
  'generativelanguage.googleapis.com': 'google',
  'inference.baseten.co': 'baseten',
  'router.huggingface.co': 'huggingface',
  'api.z.ai': 'zai',
  'open.bigmodel.cn': 'zai-coding-cn',
  'ark.cn-beijing.volces.com': 'doubao',
  'api.deepinfra.com': 'deepinfra',
  'localhost:11434': 'ollama',
  '127.0.0.1:11434': 'ollama',
  'localhost:1234': 'lmstudio',
  '127.0.0.1:1234': 'lmstudio',
};
