import 'dart:convert';

import 'package:http/http.dart' as http;

http.Response fakeJsonResponse(Map<String, dynamic> data, [int status = 200]) {
  return http.Response(
    jsonEncode(data),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

http.Response fakeStaticSettingsGet(String path) {
  if (path == '/api/prompts/global') {
    return fakeJsonResponse({
      'global': {
        'appendSystem': '始终使用简体中文回答。',
        'appendSystemPath': '/tmp/agent/APPEND_SYSTEM.md',
        'systemOverride': '',
        'systemOverridePath': '/tmp/agent/SYSTEM.md',
        'personalRules': '先给结论再展开细节。',
        'personalRulesPath': '/tmp/agent/AGENTS.md',
      },
    });
  }
  if (path.startsWith('/api/prompts/templates')) {
    return fakeJsonResponse({
      'templates': [
        {
          'name': 'review',
          'command': '/review',
          'description': '代码变更审查',
          'argumentHint': '[重点]',
          'content': '请审查当前变更，关注：\$1',
          'scope': 'user',
          'filePath': '/tmp/agent/prompts/review.md',
          'editable': true,
        },
      ],
    });
  }
  if (path.startsWith('/api/prompts/preview')) {
    return fakeJsonResponse({
      'preview': {
        'layers': [
          {
            'kind': 'append_system',
            'label': '全局附加提示词（APPEND_SYSTEM.md）',
            'sourcePath': '/tmp/agent/APPEND_SYSTEM.md',
            'content': '始终使用简体中文回答。',
            'charCount': 11,
          },
        ],
        'composedPreview': '### 全局附加提示词\n始终使用简体中文回答。',
        'totalChars': 11,
      },
    });
  }
  if (path.startsWith('/api/mcp/servers')) {
    return fakeJsonResponse({
      'servers': [
        {
          'name': 'github',
          'scope': 'user',
          'transport': 'stdio',
          'enabled': true,
          'exposure': 'codemode',
          'description': 'GitHub 工具服务',
          'command': 'npx',
          'args': ['-y', '@modelcontextprotocol/server-github'],
          'timeout': 60,
          'protocol': 'auto',
          'configPath': '/tmp/agent/mcp.json',
        },
      ],
      'settings': {
        'autoEnableCodemode': true,
        'codemodeMode': 'on',
        'codemodeInlineBudget': 0,
      },
    });
  }
  if (path.startsWith('/api/skills/content')) {
    return fakeJsonResponse({
      'skill': {
        'name': 'release-check',
        'description': '发布检查清单',
        'path': '/tmp/agent/skills/release-check/SKILL.md',
        'scope': 'user',
        'editable': true,
        'raw': '---\nname: release-check\n---\n# Check',
        'body': '# Check',
      },
    });
  }
  if (path == '/api/pipelines') {
    return fakeJsonResponse({
      'pipelines': [
        {
          'id': 'builtin-plan-implement-review',
          'name': '规划 → 实现 → 评审',
          'description': '架构师梳理方案，主助手落地修改，代码评审把关风险',
          'steps': [
            {
              'roleId': 'builtin-architect',
              'label': '方案规划',
              'promptTemplate': '{{input}}',
            },
            {
              'roleId': 'builtin-default',
              'label': '落地实现',
              'promptTemplate': '{{previous}}',
            },
            {
              'roleId': 'builtin-reviewer',
              'label': '代码评审',
              'promptTemplate': '{{previous}}',
            },
          ],
          'isBuiltin': true,
        },
      ],
    });
  }
  if (path.endsWith('/subagents')) {
    return fakeJsonResponse({
      'runs': [
        {
          'id': 'run-1',
          'parentSessionId': 'sess-ws',
          'roleId': 'builtin-reviewer',
          'roleName': '代码评审',
          'roleIcon': 'reviewer',
          'task': '审查本次改动边界',
          'status': 'completed',
          'depth': 1,
          'output': '未发现高危风险。',
          'startedAt': '2026-12-16T08:00:00.000Z',
        },
      ],
    });
  }
  if (path == '/api/settings/advanced') {
    return fakeJsonResponse({
      'advanced': {
        'compactionEnabled': true,
        'compactionReserveTokens': 16384,
        'compactionKeepRecentTokens': 20000,
        'cacheWarming': 'off',
        'transport': 'auto',
        'retryEnabled': true,
        'retryMaxRetries': 3,
        'httpProxy': '',
      },
    });
  }
  return fakeJsonResponse({});
}

http.Response fakeProvidersResponse(bool hasModels) {
  return fakeJsonResponse({
    'providers': [
      {
        'id': 'openai',
        'name': 'OpenAI',
        'isCustom': false,
        'enabled': true,
        'api': 'openai-responses',
        'configured': hasModels,
        'authSource': hasModels ? 'api_key' : null,
        'modelCount': hasModels ? 1 : 0,
      },
    ],
  });
}

http.Response fakeModelsResponse(
  bool hasModels,
  List<Map<String, dynamic>> extraModels,
) {
  return fakeJsonResponse({
    'models': hasModels
        ? [
            {
              'providerId': 'openai',
              'modelId': 'gpt-4o-mini',
              'name': 'GPT-4o mini',
              'api': 'openai-responses',
              'isCustom': false,
              'enabled': true,
              'available': true,
              'reasoning': true,
              'thinkingLevels': ['off', 'low', 'medium', 'high'],
              'contextWindow': 128000,
              'maxTokens': 16384,
            },
            ...extraModels,
          ]
        : [],
  });
}
