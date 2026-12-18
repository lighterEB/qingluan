import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fake_runtime_fixtures.dart';
import 'fake_runtime_routes.dart';

class FakeRuntimeState {
  int submitCount = 0;
  int messageCount = 0;
  int stopCount = 0;
  int approvalCount = 0;
  String? lastApprovalDecision;
  bool lastApprovalAddToWhitelist = false;
  String approvalPolicy = 'always';
  final List<Map<String, dynamic>> autoApprovalRules = [
    {
      'id': 'builtin-git-status',
      'pattern': 'git status',
      'kind': 'command_prefix',
      'enabled': true,
      'builtin': true,
    },
    {
      'id': 'builtin-npm-test',
      'pattern': 'npm test',
      'kind': 'command_prefix',
      'enabled': true,
      'builtin': true,
    },
  ];
  final List<Map<String, dynamic>> autoApprovalRedlines = [
    {'id': 'git_force_push', 'label': '强制推送 Git 分支'},
  ];
  int sessionPolicyPatchCount = 0;
  String? lastSessionPolicy;
  Map<String, dynamic>? lastSubmitBody;
  Map<String, dynamic>? lastMessageBody;
  bool hasModels = true;
  int? activeTasks = 0;
  int diagnosticsRequests = 0;
  final deletedSessionIds = <String>[];
  final restoredBeforeDelete = <String>{};
  final archiveOnlyDeleteRequests = <String>[];
  final List<Map<String, dynamic>> sessions = [];
  final List<Map<String, dynamic>> assistants = [
    {'id': 'builtin-default', 'name': '默认助手', 'isBuiltin': true},
  ];
  final List<Map<String, dynamic>> extraModels = [];
  final List<Map<String, dynamic>> commands = [];
  int sessionAssistantPatchCount = 0;
  bool rejectAssistantPatch = false;
  final Map<String, List<Map<String, dynamic>>> messagesBySession = {};
  final Map<String, Map<String, dynamic>> filePreviews = {};
  final queuesBySession = <String, Map<String, List<String>>>{};
  final queueRequests = <Map<String, dynamic>>[];
  bool rejectQueue = false;

  Map<String, List<String>> queueFor(String id) => queuesBySession.putIfAbsent(
    id,
    () => {'steering': [], 'followUp': [], 'returned': []},
  );

  final List<Map<String, dynamic>> workspaces = [
    {
      'id': 'ws-1',
      'name': 'demo-repo',
      'path': '/tmp/demo-repo',
      'exists': true,
      'createdAt': '2026-01-01T00:00:00Z',
    },
  ];

  MockClient buildClient() {
    return MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'DELETE' && path.startsWith('/api/sessions/')) {
        return handleFakeDelete(this, request);
      }
      if (request.method == 'PATCH') {
        return handleFakePatch(this, path, request.body);
      }
      if (request.method == 'POST') {
        return handleFakePost(this, path, request.body);
      }
      if (path.endsWith('/file-content')) {
        final file = filePreviews[request.url.queryParameters['path']];
        return file == null
            ? http.Response('{}', 404)
            : fakeJsonResponse({'preview': file});
      }
      return handleFakeGet(this, path);
    });
  }
}
