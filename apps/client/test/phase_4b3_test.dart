import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/select.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/features/settings/assistant_models.dart';
import 'package:qingluan/features/settings/assistants_pane.dart';
import 'package:qingluan/features/settings/assistants_provider.dart';
import 'package:qingluan/features/settings/resource_models.dart';
import 'package:qingluan/features/settings/resources_pane.dart';
import 'package:qingluan/features/settings/resources_provider.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

class _AssistantsFixture extends AssistantsNotifier {
  @override
  AssistantsState build() => const AssistantsState(
    assistants: [
      AssistantItem(
        id: 'builtin-default',
        name: '默认助手',
        description: '',
        icon: 'bot',
        systemPrompt: '',
        modelProvider: null,
        modelId: null,
        thinkingLevel: null,
        skillIds: null,
        isBuiltin: true,
        createdAt: '',
        updatedAt: '',
      ),
      AssistantItem(
        id: 'assistant-1',
        name: '研究助手',
        description: '擅长资料整理',
        icon: 'bot',
        systemPrompt: '简洁回答',
        modelProvider: 'p1',
        modelId: 'm1',
        thinkingLevel: 'off',
        skillIds: ['user:local:demo', 'project:auto:old-skill'],
        isBuiltin: false,
        createdAt: '',
        updatedAt: '',
      ),
    ],
    skills: [
      SkillCandidate(
        id: 'user:local:demo',
        name: 'demo',
        description: '演示技能',
        source: 'local',
        scope: 'user',
        available: true,
      ),
    ],
    loading: false,
  );
}

class _ResourcesFixture extends ResourcesNotifier {
  @override
  ResourcesState build() => const ResourcesState(
    catalog: ResourceCatalog(
      skills: [
        ResourceItem(
          id: 'user:local:demo',
          kind: 'skill',
          name: 'demo',
          description: '演示技能',
          source: 'local',
          scope: 'user',
          origin: 'top-level',
          enabled: true,
          path: '/tmp/demo/SKILL.md',
        ),
      ],
      extensions: [
        ResourceItem(
          id: 'user:local:ext',
          kind: 'extension',
          name: 'fixture-ext',
          description: 'local',
          source: 'local',
          scope: 'user',
          origin: 'package',
          enabled: true,
          path: '/tmp/demo/extension.ts',
        ),
      ],
      packages: [
        InstalledPackage(
          source: '/tmp/demo',
          scope: 'user',
          filtered: false,
          installedPath: '/tmp/demo',
        ),
      ],
    ),
    loading: false,
  );
}

Widget _buildTestApp(ProviderContainer container, Widget body) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('zh', 'CN'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildQingluanTheme(Brightness.dark),
      home: Scaffold(body: body),
    ),
  );
}

void main() {
  testWidgets('助手面板展示内置标记与创建入口，内置助手不可删除', (tester) async {
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(null),
        assistantsProvider.overrideWith(_AssistantsFixture.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildTestApp(container, const AssistantsPane()));
    await tester.pumpAndSettle();

    // 助手卡片与右侧常驻详情抽屉会同时呈现当前选中助手名称
    expect(find.text('默认助手'), findsWidgets);
    expect(find.text('研究助手'), findsOneWidget);
    expect(find.text('内置'), findsWidgets);
    expect(find.widgetWithText(FilledButton, '新建助手'), findsOneWidget);

    final deleteButtons = find.byTooltip('删除');
    expect(deleteButtons, findsNWidgets(2));
    final builtinDelete = tester.widget<IconButton>(
      find.ancestor(of: deleteButtons.first, matching: find.byType(IconButton)),
    );
    expect(builtinDelete.onPressed, isNull);

    await tester.tap(find.widgetWithText(FilledButton, '新建助手'));
    await tester.pumpAndSettle();
    expect(find.text('名称'), findsOneWidget);
    expect(find.text('提示词'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(TextButton, '取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('编辑助手').last);
    await tester.pumpAndSettle();
    expect(find.text('p1 / m1 · 不可用'), findsOneWidget);
    final unavailable = find.widgetWithText(InputChip, '不可用的技能');
    expect(unavailable, findsOneWidget);
    final demo = find.widgetWithText(FilterChip, 'demo');
    expect(tester.widget<FilterChip>(demo).selected, isTrue);
    await tester.ensureVisible(unavailable);
    await tester.pumpAndSettle();
    final remove = find.descendant(
      of: unavailable,
      matching: find.byType(Icon),
    );
    expect(remove.hitTestable(), findsOneWidget);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(unavailable, findsNothing);
    expect(tester.widget<FilterChip>(demo).selected, isTrue);
  });

  testWidgets('扩展面板展示包、技能与扩展，并提供导入与重载入口', (tester) async {
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(null),
        resourcesProvider.overrideWith(_ResourcesFixture.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_buildTestApp(container, const ResourcesPane()));
    await tester.pumpAndSettle();

    expect(find.text('扩展包'), findsOneWidget);
    expect(find.text('技能'), findsWidgets);
    expect(find.text('扩展'), findsWidgets);
    expect(find.text('/tmp/demo'), findsWidgets);
    expect(find.text('demo'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '导入资源'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '重载资源'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('扩展包安装来源、包内启停与卸载关联助手确认', (tester) async {
    final requests = <Map<String, dynamic>>[];
    const source = 'npm:fixture-tools@1.0.0';
    var installed = true;
    var skillEnabled = true;
    final api = RuntimeApiClient(
      const RuntimeEndpoint(
        host: '127.0.0.1',
        port: 1,
        token: 'fixture',
        version: '1',
        piVersion: '1.8.0',
        pid: 1,
      ),
      client: MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          requests.add({'path': path, ...body});
          if (path.endsWith('/toggle')) skillEnabled = body['enabled'] as bool;
          if (path.endsWith('/remove')) installed = false;
        }
        final result = switch (path) {
          '/api/resources' => {
            'resources': {
              'packages': [
                if (installed)
                  {
                    'source': source,
                    'scope': 'user',
                    'version': '1.0.0',
                    'installedPath': '/tmp/fixture',
                    'referencingAssistants': ['研究助手'],
                  },
              ],
              'skills': [
                if (installed)
                  {
                    'id': 'user:fixture:alpha',
                    'name': 'alpha',
                    'kind': 'skill',
                    'source': source,
                    'scope': 'user',
                    'origin': 'package',
                    'enabled': skillEnabled,
                    'path': '/tmp/fixture/skills/alpha/SKILL.md',
                  },
              ],
            },
          },
          '/api/assistants' => {'assistants': []},
          '/api/assistants/resources' => {'resources': []},
          '/api/workspaces' => {'workspaces': []},
          '/api/sessions' => {'sessions': []},
          _ => <String, dynamic>{},
        };
        return http.Response(
          jsonEncode(result),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final container = ProviderContainer(
      overrides: [
        runtimeAutoStartProvider.overrideWithValue(false),
        runtimeApiProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(api.close);
    await tester.pumpWidget(_buildTestApp(container, const ResourcesPane()));
    await tester.pumpAndSettle();
    await tester.tap(find.text(source));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(SwitchListTile, 'alpha'));
    await tester.tap(find.widgetWithText(SwitchListTile, 'alpha'));
    await tester.pumpAndSettle();
    expect(requests.last['enabled'], isFalse);
    expect(requests.last['source'], source);
    expect(find.text('配置已保存，重载后应用到已打开的会话。'), findsOneWidget);
    expect(
      tester
          .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'alpha'))
          .value,
      isFalse,
    );
    expect(find.widgetWithText(TextButton, '卸载'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(TextButton, '卸载'));
    await tester.tap(find.widgetWithText(TextButton, '卸载'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('研究助手'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, '卸载'));
    await tester.pumpAndSettle();
    expect(requests.last['path'], '/api/resources/remove');
    expect(find.text(source), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, '导入资源'));
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(QingluanSelect<String>),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'npm'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) => widget is TextField && widget.decoration?.labelText == '来源',
      ),
      'fixture-tools@1.0.0',
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '确认'))
          .onPressed,
      isNotNull,
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, '确认'));
    await tester.tap(find.widgetWithText(FilledButton, '确认'));
    await tester.pumpAndSettle();
    expect(requests.last, containsPair('source', source));
    expect(requests.last, containsPair('local', false));
    expect(requests.last, containsPair('scope', 'user'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
