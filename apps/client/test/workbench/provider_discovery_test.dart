import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench_test_support.dart';

class _DirectoryRuntime extends FakeRuntimeState {
  final requests = <Map<String, dynamic>>[];
  Map<String, dynamic>? saved;

  @override
  MockClient buildClient() {
    final fallback = super.buildClient();
    return MockClient((request) async {
      if (request.method == 'POST') {
        final path = request.url.path;
        if (path == '/api/providers/discover' || path == '/api/providers') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          requests.add(body);
          if (path.endsWith('/discover')) {
            return http.Response(
              jsonEncode({
                'models': [
                  {'id': 'gateway/model-a', 'name': 'Model A'},
                  {'id': 'gateway/model-b', 'name': 'Model B'},
                  for (var i = 0; i < 6; i++)
                    {'id': 'extra-$i', 'name': 'Extra $i'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          saved = body;
          return http.Response('{}', 201);
        }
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
  testWidgets('自定义端点发现模型后只保存选中模型与明确确认的规格', (tester) async {
    final fake = _DirectoryRuntime();
    await pumpWorkbench(tester, fake, size: const Size(900, 600));
    await _tap(tester, find.text('设置'));
    await _tap(tester, find.widgetWithText(ListTile, '模型服务'));
    await _tap(tester, find.text('添加自定义服务商'));
    final dialog = find.byType(AlertDialog);
    Finder field(String label) => find.descendant(
      of: dialog,
      matching: find.widgetWithText(TextField, label),
    );
    await tester.enterText(field('服务地址'), 'https://api.example.com/v1');
    expect(
      tester.widget<TextField>(field('服务商标识')).controller!.text,
      'api-example-com',
    );
    expect(
      tester.widget<TextField>(field('显示名称')).controller!.text,
      'api.example.com',
    );
    await tester.enterText(field('服务商标识'), 'gateway');
    await tester.enterText(field('显示名称'), 'My Gateway');
    await tester.enterText(field('服务地址'), 'https://gateway.example/v1');
    await _tap(
      tester,
      find.descendant(of: dialog, matching: find.text('openai-completions')),
    );
    await _tap(
      tester,
      find.widgetWithText(MenuItemButton, 'anthropic-messages'),
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Anthropic')),
      findsOneWidget,
    );
    await _tap(
      tester,
      find.descendant(of: dialog, matching: find.text('Anthropic')),
    );
    await _tap(tester, find.widgetWithText(MenuItemButton, 'OpenAI'));
    await tester.enterText(field('API Key'), 'synthetic-key');
    await _tap(tester, find.widgetWithText(OutlinedButton, '获取模型'));
    expect(fake.requests.single['directoryProtocol'], 'openai');
    expect(fake.saved, isNull);
    final search = field('搜索模型名称或 ID');
    await tester.enterText(search, 'model-a');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('全选匹配项'));
    await tester.enterText(search, 'extra');
    await tester.pumpAndSettle();
    expect(find.text('已选 1 个'), findsOneWidget);
    expect(find.text('Model A'), findsNothing);
    final labels = tester
        .widgetList<TextField>(
          find.descendant(of: dialog, matching: find.byType(TextField)),
        )
        .map((f) => f.decoration?.labelText)
        .whereType<String>()
        .toList();
    expect(labels, hasLength(2));
    final contextField = field(labels.first);
    final outputField = field(labels.last);
    expect(tester.widget<TextField>(contextField).controller!.text, isEmpty);
    expect(tester.widget<TextField>(outputField).controller!.text, isEmpty);
    await tester.ensureVisible(contextField);
    await tester.enterText(contextField, '32000');
    await tester.ensureVisible(outputField);
    await tester.enterText(outputField, '4096');
    await _tap(tester, find.widgetWithText(FilledButton, '添加'));
    final saved = fake.saved!;
    expect(saved['id'], 'gateway');
    expect(saved['name'], 'My Gateway');
    expect(saved['api'], 'anthropic-messages');
    expect(saved['directoryProtocol'], 'openai');
    final models = saved['models'] as List<dynamic>;
    expect(models, hasLength(1));
    expect(models.single, {
      'id': 'gateway/model-a',
      'name': 'Model A',
      'reasoning': false,
      'discovered': true,
      'supportsImages': false,
      'thinkingLevels': ['off'],
      'contextWindow': 32000,
      'maxTokens': 4096,
    });
    expect(tester.takeException(), isNull);
  });
}
