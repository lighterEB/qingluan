import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench_test_support.dart';

class _RefreshRuntime extends FakeRuntimeState {
  bool refreshed = false;
  bool failRefresh = false;
  Map<String, dynamic>? imported;
  int refreshCalls = 0;

  http.Response _json(Map<String, dynamic> body, {int status = 200}) =>
      http.Response(
        jsonEncode(body),
        status,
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
              'id': 'gateway',
              'name': 'Gateway',
              'api': 'openai-responses',
              'directoryProtocol': 'anthropic',
              'baseUrl': 'https://example.com/v1',
              'isCustom': true,
              'configured': true,
              'enabled': true,
              'modelCount': imported == null ? 1 : 2,
              'authSource': 'api_key',
            },
          ],
        });
      }
      if (path == '/api/models') {
        return _json({
          'models': [
            {
              'providerId': 'gateway',
              'modelId': 'old',
              'name': 'Original',
              'isCustom': true,
              'enabled': true,
              'available': !refreshed,
              'discovered': true,
              'directoryMissing': refreshed,
              'contextWindow': 32000,
              'maxTokens': 4096,
            },
            if (imported != null)
              {
                'providerId': 'gateway',
                'modelId': 'new-a',
                'name': 'New A',
                'isCustom': true,
                'enabled': true,
                'available': true,
                'discovered': true,
                'contextWindow': 32000,
                'maxTokens': 4096,
              },
          ],
        });
      }
      if (path == '/api/providers/gateway/refresh') {
        refreshCalls++;
        expect(request.body, isEmpty);
        if (failRefresh) {
          return _json({
            'error': 'model_discovery_failed',
            'message': '目录暂不可用',
          }, status: 502);
        }
        refreshed = true;
        return _json({
          'models': [
            {
              'id': 'new-a',
              'name': 'New A',
              'capabilities': {
                'contextWindow': 32000,
                'supportsImages': true,
                'reasoning': true,
              },
            },
            {'id': 'new-b', 'name': 'New B'},
          ],
          'refreshedAt': '2026-12-11T00:00:00.000Z',
          'missingCount': 1,
        });
      }
      if (path == '/api/providers/gateway/import-models') {
        imported = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('', 204);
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
  testWidgets('刷新目录保留旧模型，明确选择新模型才导入，失败保留结果', (tester) async {
    final fake = _RefreshRuntime();
    await pumpWorkbench(tester, fake, size: const Size(900, 600));
    await _tap(tester, find.text('设置'));
    await _tap(tester, find.widgetWithText(ListTile, '模型服务商'));
    await _tap(tester, find.text('Gateway'));
    await _tap(tester, find.text('模型列表'));
    await _tap(tester, find.text('刷新目录'));
    expect(find.text('导入新增模型'), findsOneWidget);
    expect(fake.imported, isNull);
    await _tap(tester, find.widgetWithText(TextButton, '取消'));
    expect(find.text('Original'), findsOneWidget);
    expect(find.text('目录未返回 · 不可用'), findsOneWidget);
    expect(fake.imported, isNull);
    await _tap(tester, find.text('刷新目录'));
    final dialog = find.byType(AlertDialog);
    await _tap(tester, find.widgetWithText(CheckboxListTile, 'New A'));
    final fields = find.descendant(
      of: dialog,
      matching: find.byType(TextField),
    );
    expect(fields, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.textContaining('上下文上限 32000')),
      findsOneWidget,
    );
    await tester.ensureVisible(fields);
    await tester.enterText(fields, '4096');
    await _tap(tester, find.widgetWithText(FilledButton, '添加'));
    expect(fake.imported!['refreshedAt'], '2026-12-11T00:00:00.000Z');
    final model = (fake.imported!['models'] as List).single;
    expect(model['id'], 'new-a');
    expect(model['contextWindow'], 32000);
    expect(model['maxTokens'], 4096);
    expect(model['reasoning'], isTrue);
    expect(model['supportsImages'], isTrue);
    expect(model['capabilitiesFromDirectory'], isTrue);
    expect(find.text('New A'), findsOneWidget);
    expect(find.text('New B'), findsNothing);
    fake.failRefresh = true;
    await _tap(tester, find.text('刷新目录'));
    expect(find.textContaining('目录暂不可用'), findsOneWidget);
    expect(find.text('Original'), findsOneWidget);
    expect(find.text('New A'), findsOneWidget);
    expect(find.text('目录未返回 · 不可用'), findsOneWidget);
    expect(fake.refreshCalls, 3);
    expect(tester.takeException(), isNull);
  });
}
