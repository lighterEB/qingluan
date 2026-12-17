import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/mcp_dialogs.dart';
import 'package:qingluan/features/settings/mcp_provider.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

const _endpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4997,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.10.0',
  pid: 44,
);

class _ActiveWorkspaceSessionsNotifier extends SessionsNotifier {
  @override
  SessionsState build() =>
      SessionsState(draft: DraftState(workspaceId: 'ws-alpha'));
}

http.Response _json(Map<String, dynamic> body, [int status = 200]) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  testWidgets(
    'CR-037 preserves args containing spaces and quotes as structured items when editing MCP server',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Map<String, dynamic>? savedPayload;
      final client = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/mcp/servers') {
          return _json({'servers': [], 'settings': {}});
        }
        if (request.method == 'PUT' &&
            request.url.path == '/api/mcp/servers/spaced-srv') {
          savedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return _json({'server': {}});
        }
        return _json({});
      });

      final api = RuntimeApiClient(_endpoint, client: client);
      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(api),
          sessionsProvider.overrideWith(_ActiveWorkspaceSessionsNotifier.new),
        ],
      );
      addTearDown(container.dispose);

      const server = McpServerItem(
        name: 'spaced-srv',
        scope: 'workspace',
        transport: 'stdio',
        enabled: true,
        exposure: 'codemode',
        description: 'old desc',
        command: 'node',
        args: ['C:\\Program Files\\My App\\server.js', '--label="hello world"'],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: [
              ...AppLocalizations.localizationsDelegates,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildQingluanTheme(Brightness.light),
            home: const Scaffold(body: McpServerDialog(server: server)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Add a third arg with spaces and save without corrupting existing args
      await tester.tap(find.byKey(const Key('mcp_add_arg_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('mcp_arg_field_2')),
        '--dir=/tmp/my folder',
      );
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(savedPayload, isNotNull);
      expect(savedPayload!['scope'], 'workspace');
      expect(savedPayload!['workspaceId'], 'ws-alpha');
      final config = savedPayload!['config'] as Map<String, dynamic>;
      expect(config['args'], [
        'C:\\Program Files\\My App\\server.js',
        '--label="hello world"',
        '--dir=/tmp/my folder',
      ]);
    },
  );

  test('CR-031 & CR-038 McpNotifier forwards workspaceId across CRUD/probe and invalidates cached probe on edit', () async {
    final recorded = <String, dynamic>{};
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/api/mcp/servers') {
        recorded['listWorkspaceId'] =
            request.url.queryParameters['workspaceId'];
        return _json({'servers': [], 'settings': {}});
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/mcp/servers/ws-mcp/probe') {
        recorded['probeBody'] = jsonDecode(request.body);
        return _json({
          'result': {'ok': true, 'latencyMs': 18, 'tools': []},
        });
      }
      if (request.method == 'PUT' &&
          request.url.path == '/api/mcp/servers/ws-mcp') {
        recorded['putBody'] = jsonDecode(request.body);
        return _json({'server': {}});
      }
      if (request.method == 'DELETE' &&
          request.url.path == '/api/mcp/servers/ws-mcp') {
        recorded['deleteQuery'] = request.url.queryParameters;
        return http.Response('', 204);
      }
      return _json({});
    });

    final api = RuntimeApiClient(_endpoint, client: client);
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(api),
        sessionsProvider.overrideWith(_ActiveWorkspaceSessionsNotifier.new),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(mcpProvider.notifier);
    await notifier.refresh();
    expect(recorded['listWorkspaceId'], 'ws-alpha');

    await notifier.probeServer('ws-mcp');
    expect((recorded['probeBody'] as Map)['workspaceId'], 'ws-alpha');
    expect(container.read(mcpProvider).probeByServer['ws-mcp']?.ok, isTrue);

    // Editing invalidates stale probe result and forwards workspaceId
    await notifier.saveServer(
      name: 'ws-mcp',
      scope: 'workspace',
      config: {'description': 'updated'},
    );
    expect((recorded['putBody'] as Map)['workspaceId'], 'ws-alpha');
    expect(container.read(mcpProvider).probeByServer['ws-mcp'], isNull);

    await notifier.deleteServer('ws-mcp', scope: 'workspace');
    expect((recorded['deleteQuery'] as Map)['workspaceId'], 'ws-alpha');
    expect((recorded['deleteQuery'] as Map)['scope'], 'workspace');
  });
}
