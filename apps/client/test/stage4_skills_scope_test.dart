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
import 'package:qingluan/features/settings/skills_pane.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

const _endpoint = RuntimeEndpoint(
  host: '127.0.0.1',
  port: 4998,
  token: 'test-token',
  version: '1.0.0-dev',
  piVersion: '1.10.0',
  pid: 43,
);

class _WorkspaceSessionsNotifier extends SessionsNotifier {
  @override
  SessionsState build() =>
      SessionsState(draft: DraftState(workspaceId: 'ws-trusted-1'));
}

http.Response _json(Map<String, dynamic> body, [int status = 200]) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  testWidgets(
    'CR-050 passes workspaceId to /api/skills/content and renders real body with runtime editable flag',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final contentRequests = <Uri>[];
      final client = MockClient((request) async {
        if (request.url.path == '/api/resources') {
          return _json({
            'resources': {
              'packages': [],
              'skills': [
                {
                  'id': 'skill:ws-deploy',
                  'kind': 'skill',
                  'name': 'ws-deploy',
                  'description': '仅简介占位',
                  'path': '/tmp/ws/.pi/skills/ws-deploy/SKILL.md',
                  'scope': 'workspace',
                  'origin': 'project',
                  'enabled': true,
                  'removable': false,
                },
              ],
              'extensions': [],
              'diagnostics': [],
            },
          });
        }
        if (request.url.path == '/api/skills/content') {
          contentRequests.add(request.url);
          expect(request.url.queryParameters['workspaceId'], 'ws-trusted-1');
          return _json({
            'skill': {
              'name': 'ws-deploy',
              'description': '仅简介占位',
              'path': '/tmp/ws/.pi/skills/ws-deploy/SKILL.md',
              'scope': 'workspace',
              'editable': false,
              'raw': '---\nname: ws-deploy\n---\n# 真实工作区技能正文',
              'body': '# 真实工作区技能正文',
            },
          });
        }
        return _json({});
      });

      final api = RuntimeApiClient(_endpoint, client: client);
      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(api),
          sessionsProvider.overrideWith(_WorkspaceSessionsNotifier.new),
        ],
      );
      addTearDown(container.dispose);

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
            home: const Scaffold(body: SkillsPane()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(contentRequests, isNotEmpty);
      expect(find.text('# 真实工作区技能正文'), findsOneWidget);
      // Runtime returned editable=false -> edit/delete actions are hidden
      expect(find.text('编辑技能'), findsNothing);
    },
  );

  testWidgets(
    'CR-050 shows explicit load error and disables edit when /api/skills/content fails',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var failNext = true;
      final client = MockClient((request) async {
        if (request.url.path == '/api/resources') {
          return _json({
            'resources': {
              'packages': [],
              'skills': [
                {
                  'id': 'skill:user-note',
                  'kind': 'skill',
                  'name': 'user-note',
                  'description': '描述不应充当正文',
                  'path': '/tmp/agent/skills/user-note/SKILL.md',
                  'scope': 'user',
                  'origin': 'local',
                  'enabled': true,
                  'removable': true,
                },
              ],
              'extensions': [],
              'diagnostics': [],
            },
          });
        }
        if (request.url.path == '/api/skills/content') {
          if (failNext) {
            return _json({
              'error': 'skill_not_found',
              'message': '工作区未信任或技能文件不可读',
            }, 404);
          }
          return _json({
            'skill': {
              'name': 'user-note',
              'description': '描述不应充当正文',
              'path': '/tmp/agent/skills/user-note/SKILL.md',
              'scope': 'user',
              'editable': true,
              'raw': '---\nname: user-note\n---\n# 恢复后的真实正文',
              'body': '# 恢复后的真实正文',
            },
          });
        }
        return _json({});
      });

      final api = RuntimeApiClient(_endpoint, client: client);
      final container = ProviderContainer(
        overrides: [
          runtimeAutoStartProvider.overrideWithValue(false),
          runtimeApiProvider.overrideWithValue(api),
          sessionsProvider.overrideWith(_WorkspaceSessionsNotifier.new),
        ],
      );
      addTearDown(container.dispose);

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
            home: const Scaffold(body: SkillsPane()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Shows real error instead of pretending description is the body; edit button disabled/hidden
      expect(find.text('工作区未信任或技能文件不可读'), findsOneWidget);
      expect(find.text('重新加载'), findsOneWidget);
      expect(find.text('编辑技能'), findsNothing);

      // Retry after error resolves restores body and editable actions
      failNext = false;
      await tester.tap(find.text('重新加载'));
      await tester.pumpAndSettle();
      expect(find.text('# 恢复后的真实正文'), findsOneWidget);
      expect(find.text('编辑技能'), findsOneWidget);
    },
  );
}
