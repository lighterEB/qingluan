import 'package:flutter_test/flutter_test.dart';
import 'package:qingluan/features/settings/mcp_provider.dart';

void main() {
  test('MCP 编辑提交只包含变更字段，保留未回传配置', () {
    final server = McpServerItem.fromJson({
      'name': 'github',
      'scope': 'user',
      'transport': 'stdio',
      'enabled': true,
      'exposure': 'codemode',
      'description': 'GitHub 工具服务',
      'command': 'npx',
      'args': ['-y', '@modelcontextprotocol/server-github'],
      'envKeys': ['GITHUB_TOKEN'],
      'timeout': 90,
      'protocol': 'auto',
      'toolExposure': {'secret_tool': 'hidden'},
    });

    expect(server.toConfigPatch(enabled: false), {'enabled': false});
    expect(server.toConfigPatch(exposure: 'direct'), {'exposure': 'direct'});
    expect(server.toConfigPatch(toolExposure: const {}), {
      'toolExposure': <String, String>{},
    });
  });
}
