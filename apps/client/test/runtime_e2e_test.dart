import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qingluan/core/app_version.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_process.dart';
import 'package:qingluan/core/runtime/runtime_ws_client.dart';

import 'support/local_model_fixture.dart';

void main() {
  final nodePath =
      Platform.environment['QINGLUAN_NODE_PATH'] ??
      Platform.environment['QINGLUAN_SPIKE_NODE'];
  final runtimeEntry = File(
    Platform.environment['QINGLUAN_RUNTIME_ENTRY'] ?? '../runtime/dist/main.js',
  );
  final skipReason = (nodePath == null || nodePath.isEmpty)
      ? '需要设置 QINGLUAN_NODE_PATH (Node >= 26) 运行双进程 E2E 测试'
      : (!runtimeEntry.existsSync()
            ? '未找到 apps/runtime/dist/main.js，请先构建 Runtime'
            : null);

  final bundleRoot = runtimeEntry.absolute.parent.parent.parent;
  final expectedBundledNode = File.fromUri(
    bundleRoot.uri.resolve(
      Platform.isWindows
          ? 'node.exe'
          : Platform.isMacOS
          ? 'node/node'
          : 'node',
    ),
  );
  if (nodePath != null &&
      File(nodePath).absolute.path == expectedBundledNode.path) {
    test('Release 内置 npm CLI 可由包内 Node 独立启动', () async {
      final npm = File.fromUri(
        expectedBundledNode.parent.uri.resolve(
          'node_modules/npm/bin/npm-cli.js',
        ),
      );
      expect(npm.existsSync(), isTrue);
      final version = await Process.run(nodePath, [npm.path, '--version']);
      expect(version.exitCode, 0, reason: version.stderr.toString());
      expect(
        version.stdout.toString().trim(),
        matches(RegExp(r'^\d+\.\d+\.\d+')),
      );
    });
  }

  test(
    '双进程 Client <-> Runtime 全闭环 E2E',
    skip: skipReason,
    timeout: const Timeout(Duration(seconds: 45)),
    () => _runE2eScenario(nodePath!, runtimeEntry.absolute.path),
  );

  test('启动和退出重叠时 Runtime 不会留在后台', skip: skipReason, () async {
    final dataDir = await Directory.systemTemp.createTemp('qingluan-exit-');
    addTearDown(() => dataDir.delete(recursive: true));
    final manager = RuntimeProcessManager(
      nodeExecutableOverride: nodePath,
      runtimeEntryOverride: runtimeEntry.absolute.path,
      dataDirOverride: dataDir.path,
    );
    addTearDown(manager.dispose);

    final startup = expectLater(manager.start(), throwsStateError);
    await manager.shutdown();
    await startup;
    expect(manager.endpoint, isNull);
  });
}

Future<void> _runE2eScenario(String nodePath, String entryPath) async {
  final tempRoot = await Directory.systemTemp.createTemp('qingluan-e2e-');
  final dataDir = Directory('${tempRoot.path}/data')..createSync();
  final wsDir = Directory('${tempRoot.path}/workspace')..createSync();
  final sseServer = LocalModelFixture();
  await sseServer.start();

  final manager = RuntimeProcessManager(
    nodeExecutableOverride: nodePath,
    runtimeEntryOverride: entryPath,
    dataDirOverride: dataDir.path,
  );
  try {
    final endpoint = await manager.start();
    expect(endpoint.version, appVersion);
    final api = RuntimeApiClient(endpoint);
    final ws = RuntimeWsClient(endpoint);
    final events = <Map<String, dynamic>>[];
    final sub = ws.events.listen(events.add);
    try {
      await ws.connect();
      await configureLocalModel(api, sseServer.baseUri);
      final result = await api.postJson('/api/workspaces', {
        'path': wsDir.path,
        'name': localWorkspaceName,
      });
      final wsId =
          (result['workspace'] as Map<String, dynamic>)['id'] as String;
      final wsSessionId = await _verifyFreeChatAndContinue(api, events, wsId);
      await _verifyWorkspaceWriteApprovalAndStop(
        api,
        events,
        wsId,
        wsDir.path,
        wsSessionId,
      );
    } on TimeoutException {
      fail(
        'Model requests: ${sseServer.chatRequests}; events: ${events.map((event) => [event['type'], event['status'], event['errorMessage']]).toList()}; Runtime stderr: ${manager.stderrTail}',
      );
    } finally {
      await sub.cancel();
      await ws.dispose();
      api.close();
    }
    await manager.shutdown();
    expect(manager.endpoint, isNull);
  } finally {
    await manager.dispose();
    await sseServer.close();
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  }
}

Future<String> _verifyFreeChatAndContinue(
  RuntimeApiClient api,
  List<Map<String, dynamic>> events,
  String wsId,
) async {
  final freeRes = await api.postJson('/api/sessions/submit', {
    'text': '自由对话问候',
    'modelProvider': localProviderId,
    'modelId': localModelId,
  });
  final freeSessionId =
      (freeRes['session'] as Map<String, dynamic>)['id'] as String;
  await _waitUntil(
    () => events.any(
      (e) =>
          e['type'] == 'session.status' &&
          e['sessionId'] == freeSessionId &&
          e['status'] == 'completed',
    ),
  );
  expect(
    events.any(
      (e) =>
          e['type'] == 'message.delta' &&
          e['sessionId'] == freeSessionId &&
          (e['delta'] as String).contains('自由对话回复'),
    ),
    isTrue,
  );

  final contRes = await api.postJson(
    '/api/sessions/$freeSessionId/continue-in-workspace',
    {'workspaceId': wsId, 'archiveSource': false},
  );
  return (contRes['session'] as Map<String, dynamic>)['id'] as String;
}

Future<void> _verifyWorkspaceWriteApprovalAndStop(
  RuntimeApiClient api,
  List<Map<String, dynamic>> events,
  String wsId,
  String wsPath,
  String wsSessionId,
) async {
  await api.postJson('/api/sessions/$wsSessionId/messages', {
    'text': '创建文件 $localFileName',
    'modelProvider': localProviderId,
    'modelId': localModelId,
  });
  bool isTargetApproval(Map<String, dynamic> e) =>
      e['type'] == 'approval.requested' &&
      (e['approval'] as Map<String, dynamic>)['sessionId'] == wsSessionId;

  await _waitUntil(() => events.any(isTargetApproval));
  final approvalEvent = events.firstWhere(isTargetApproval);
  final approvalId =
      (approvalEvent['approval'] as Map<String, dynamic>)['approvalId']
          as String;
  await api.postJson('/api/sessions/$wsSessionId/approvals/$approvalId', {
    'decision': 'allow',
  });
  await _waitUntil(
    () => events.any(
      (e) =>
          e['type'] == 'session.status' &&
          e['sessionId'] == wsSessionId &&
          e['status'] == 'completed',
    ),
  );

  expect(File('$wsPath/$localFileName').readAsStringSync(), localFileContent);
  final filesRes = await api.getJson('/api/workspaces/$wsId/files');
  final entries = filesRes['entries'] as List<dynamic>;
  expect(entries.any((e) => (e as Map)['path'] == localFileName), isTrue);
  final ctxRes = await api.getJson('/api/sessions/$wsSessionId/context');
  final tools =
      (ctxRes['context'] as Map<String, dynamic>)['availableTools']
          as List<dynamic>;
  expect(tools.any((t) => (t as Map)['name'] == 'write'), isTrue);

  events.clear();
  await api.postJson('/api/sessions/$wsSessionId/messages', {
    'text': '执行慢速任务',
    'modelProvider': localProviderId,
    'modelId': localModelId,
  });
  await _waitUntil(
    () => events.any(
      (e) => e['type'] == 'message.delta' && e['sessionId'] == wsSessionId,
    ),
  );
  await api.postJson('/api/sessions/$wsSessionId/stop');
  await _waitUntil(
    () => events.any(
      (e) =>
          e['type'] == 'session.status' &&
          e['sessionId'] == wsSessionId &&
          e['status'] == 'stopped',
    ),
  );
}

Future<void> _waitUntil(
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 12),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (predicate()) return;
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }
  throw TimeoutException('Timed out waiting for condition', timeout);
}
