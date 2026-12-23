import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/select.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/settings/resources_provider.dart';

import 'workbench_test_support.dart';

class _ClosureRuntime extends FakeRuntimeState {
  int resourceReads = 0;
  final modelChanges = <Map<String, dynamic>>[];
  int modelChecks = 0;
  final resourceChanges = <Map<String, dynamic>>[];
  final resources = <Map<String, dynamic>>[
    {
      'id': 's',
      'name': 'Review skill',
      'kind': 'skill',
      'description': 'User skill',
      'scope': 'user',
      'source': 'local',
      'origin': 'top-level',
      'enabled': true,
      'loaded': true,
      'removable': true,
      'path': '/tmp/review/SKILL.md',
      'referencingAssistants': ['Review assistant'],
    },
    {
      'id': 'e',
      'name': 'Broken extension',
      'kind': 'extension',
      'description': '',
      'scope': 'workspace',
      'source': 'local',
      'origin': 'top-level',
      'enabled': true,
      'loaded': false,
      'removable': true,
      'path': '/tmp/broken.js',
    },
  ];
  Map<String, dynamic>? customModel = {
    'providerId': 'custom',
    'modelId': 'fixed-id',
    'name': 'Original model',
    'api': 'openai-completions',
    'isCustom': true,
    'enabled': true,
    'available': true,
    'reasoning': true,
    'supportsImages': true,
    'thinkingLevels': ['off', 'low'],
    'thinkingLevelMap': {'low': 'minimal'},
    'compat': {'supportsStore': false},
    'contextWindow': 16384,
    'maxTokens': 512,
  };

  http.Response _json(Map<String, dynamic> data) => http.Response(
    jsonEncode(data),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  @override
  MockClient buildClient() {
    final fallback = super.buildClient();
    return MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/providers') {
        return _json({
          'providers': [
            {
              'id': 'custom',
              'name': 'Custom Provider',
              'api': 'openai-completions',
              'isCustom': true,
              'configured': true,
              'enabled': true,
              'modelCount': customModel == null ? 0 : 1,
            },
          ],
        });
      }
      if (path == '/api/models') {
        return _json({
          'models': [?customModel],
        });
      }
      if (path == '/api/models/custom/fixed-id/check') {
        modelChecks++;
        return _json({
          'result': {
            'ok': modelChecks == 1,
            'message': modelChecks == 1 ? '文本推理请求成功' : '模型调用失败',
            'latencyMs': 120,
          },
        });
      }
      if (path == '/api/models/custom/fixed-id') {
        if (request.method == 'PUT') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          modelChanges.add(body);
          customModel = {...customModel!, ...body};
          return _json({'model': customModel});
        }
        if (request.method == 'DELETE') {
          modelChanges.add({'delete': true});
          customModel = null;
          return http.Response('', 204);
        }
      }
      if (path == '/api/resources') {
        resourceReads++;
        return _json({
          'resources': {
            'skills': resources
                .where((item) => item['kind'] == 'skill')
                .toList(),
            'extensions': resources
                .where((item) => item['kind'] == 'extension')
                .toList(),
          },
        });
      }
      if (path == '/api/resources/toggle' ||
          path == '/api/resources/remove-file' ||
          path == '/api/resources/import-file') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        resourceChanges.add({'route': path, ...body});
        if (path.endsWith('/toggle')) {
          final item = resources.firstWhere(
            (item) => item['path'] == body['path'],
          );
          item['enabled'] = body['enabled'];
          item['loaded'] = body['enabled'];
        } else if (path.endsWith('/remove-file')) {
          resources.removeWhere((item) => item['path'] == body['path']);
        } else {
          resources.add({
            'id': 'imported',
            'name': 'Imported skill',
            'kind': body['kind'],
            'path': body['path'],
            'scope': body['scope'],
            'source': 'local',
            'origin': 'top-level',
            'enabled': true,
            'loaded': true,
            'removable': true,
          });
        }
        return _json({'updated': true});
      }
      final forwarded = http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..bodyBytes = request.bodyBytes;
      return http.Response.fromStream(await fallback.send(forwarded));
    });
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('模型验证需显式确认，展示真实结果且不修改模型', (tester) async {
    final fake = _ClosureRuntime();
    await pumpWorkbench(tester, fake, size: const Size(900, 600));
    await _tap(tester, find.text('设置'));
    await _tap(tester, find.widgetWithText(ListTile, '模型服务商'));
    await _tap(tester, find.text('Custom Provider'));
    await _tap(tester, find.text('模型列表'));
    await _tap(tester, find.byTooltip('验证模型'));
    expect(fake.modelChecks, 0);
    await _tap(tester, find.widgetWithText(FilledButton, '发送测试请求'));
    expect(fake.modelChecks, 1);
    expect(find.text('文本推理请求成功'), findsOneWidget);
    expect(find.text('耗时 120 ms'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, '发送测试请求'));
    expect(fake.modelChecks, 2);
    expect(find.text('模型调用失败'), findsOneWidget);
    expect(fake.modelChanges, isEmpty);
    await _tap(tester, find.widgetWithText(TextButton, '取消'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('模型编辑保留身份和能力参数，删除确认取消不发请求', (tester) async {
    final fake = _ClosureRuntime();
    await pumpWorkbench(tester, fake, size: const Size(900, 600));
    await _tap(tester, find.text('设置'));
    await _tap(tester, find.widgetWithText(ListTile, '模型服务商'));
    await _tap(tester, find.text('Custom Provider'));
    await _tap(tester, find.text('模型列表'));
    final edit = find.byTooltip('编辑自定义模型');
    await _tap(tester, edit);
    final dialog = find.byType(AlertDialog);
    final name = find.descendant(
      of: dialog,
      matching: find.widgetWithText(TextField, '模型名称'),
    );
    final id = find.descendant(
      of: dialog,
      matching: find.widgetWithText(TextField, '模型 ID'),
    );
    expect(tester.widget<TextField>(id).readOnly, true);
    expect(tester.widget<TextField>(id).controller!.text, 'fixed-id');
    expect(tester.widget<TextField>(name).controller!.text, 'Original model');
    await _tap(tester, find.byTooltip('选择上下文上限预设'));
    await _tap(tester, find.text('128000'));
    final limit = find.widgetWithText(TextField, '上下文上限');
    expect(tester.widget<TextField>(limit).controller!.text, '128000');
    await tester.enterText(limit, '16384');
    await tester.enterText(name, 'Edited model');
    await _tap(tester, find.widgetWithText(FilledButton, '保存'));
    expect(fake.modelChanges.single['id'], 'fixed-id');
    expect(fake.modelChanges.single['name'], 'Edited model');
    expect(fake.modelChanges.single['contextWindow'], 16384);
    expect(fake.modelChanges.single['maxTokens'], 512);
    expect(fake.modelChanges.single['supportsImages'], true);
    expect(fake.modelChanges.single['thinkingLevels'], ['off', 'low']);
    expect(fake.modelChanges.single['thinkingLevelMap'], {'low': 'minimal'});
    expect(fake.modelChanges.single['compat'], {'supportsStore': false});
    expect(find.text('Edited model'), findsOneWidget);
    await _tap(tester, find.byTooltip('删除'));
    await _tap(tester, find.widgetWithText(TextButton, '取消'));
    expect(fake.modelChanges.length, 1);
    await _tap(tester, find.byTooltip('删除'));
    await _tap(tester, find.widgetWithText(FilledButton, '删除'));
    expect(fake.modelChanges.last, {'delete': true});
    expect(find.text('Edited model'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('资源搜索、作用范围、导入移除与重载事件刷新', (tester) async {
    final fake = _ClosureRuntime();
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    await _tap(tester, find.text('设置'));
    await _tap(tester, find.widgetWithText(ListTile, '扩展'));
    final search = find.byKey(const ValueKey('resource-search'));
    expect(find.text('Review skill'), findsOneWidget);
    await tester.enterText(search, 'broken');
    await tester.pumpAndSettle();
    expect(find.text('Review skill'), findsNothing);
    await tester.ensureVisible(find.text('Broken extension'));
    expect(find.text('Broken extension'), findsOneWidget);
    final filter = find.byType(QingluanSelect<String>);
    await _tap(tester, filter);
    await _tap(tester, find.widgetWithText(MenuItemButton, '用户级'));
    expect(find.text('Broken extension'), findsNothing);
    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    final row = find.widgetWithText(ListTile, 'Review skill');
    await _tap(tester, find.descendant(of: row, matching: find.byType(Switch)));
    expect(container.read(resourcesProvider).pendingReload, isTrue);
    final prior = fake.resourceReads;
    container.read(runtimeControllerProvider.notifier).emitEventForTest({
      'type': 'resources.reloaded',
    });
    await tester.pumpAndSettle();
    expect(fake.resourceReads, greaterThan(prior));
    expect(container.read(resourcesProvider).pendingReload, isFalse);
    expect(find.text('资源已重载'), findsOneWidget);
    await _tap(tester, find.byTooltip('移除引用'));
    expect(find.textContaining('Review assistant'), findsWidgets);
    await _tap(tester, find.widgetWithText(TextButton, '取消'));
    expect(fake.resourceChanges.length, 1);
    await _tap(tester, find.byTooltip('移除引用'));
    await _tap(tester, find.widgetWithText(FilledButton, '移除引用'));
    expect(fake.resourceChanges.last['path'], '/tmp/review/SKILL.md');
    expect(find.text('Review skill'), findsNothing);
    await _tap(tester, find.widgetWithText(FilledButton, '导入资源'));
    final dialog = find.byType(AlertDialog);
    final sourceType = find
        .descendant(of: dialog, matching: find.byType(QingluanSelect<String>))
        .first;
    await _tap(tester, sourceType);
    await _tap(tester, find.widgetWithText(MenuItemButton, '技能文件'));
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)),
      '/tmp/imported/SKILL.md',
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '确认'))
          .onPressed,
      isNotNull,
    );
    await _tap(tester, find.widgetWithText(FilledButton, '确认'));
    expect(fake.resourceChanges.last['route'], '/api/resources/import-file');
    expect(fake.resourceChanges.last['path'], '/tmp/imported/SKILL.md');
    expect(fake.resourceChanges.last['kind'], 'skill');
    expect(fake.resourceChanges.last['scope'], 'user');
    expect(
      container.read(resourcesProvider).catalog.skills.map((item) => item.name),
      contains('Imported skill'),
    );
    await tester.enterText(search, 'imported');
    await tester.pumpAndSettle();
    expect(find.text('Imported skill'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
