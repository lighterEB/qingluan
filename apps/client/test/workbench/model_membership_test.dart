import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench_test_support.dart';

class _Catalog extends FakeRuntimeState {
  bool managed = false;
  bool enabled = false;
  final changes = <String>[];

  @override
  MockClient buildClient() {
    final fallback = super.buildClient();
    return MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/providers') {
        return http.Response(
          jsonEncode({
            'providers': [
              {'id': 'alpha', 'name': 'Alpha', 'configured': true},
              {'id': 'other', 'name': 'Other', 'configured': false},
            ],
          }),
          200,
        );
      }
      if (path == '/api/models') {
        return http.Response(
          jsonEncode({
            'models': [
              {
                'providerId': 'alpha',
                'modelId': 'alpha-one',
                'name': 'Alpha One',
                'managed': managed,
                'enabled': enabled,
                'available': enabled,
              },
              {
                'providerId': 'other',
                'modelId': 'other-one',
                'name': 'Other One',
                'managed': false,
                'enabled': false,
              },
            ],
          }),
          200,
        );
      }
      if (path == '/api/models/alpha/alpha-one/membership' &&
          request.method == 'PUT') {
        managed = jsonDecode(request.body)['managed'] as bool;
        enabled = managed;
        changes.add('managed:$managed');
        return http.Response('', 204);
      }
      if (path == '/api/models/alpha/alpha-one' && request.method == 'PATCH') {
        enabled = jsonDecode(request.body)['enabled'] as bool;
        changes.add('enabled:$enabled');
        return http.Response('{}', 200);
      }
      final forwarded = http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..bodyBytes = request.bodyBytes;
      return http.Response.fromStream(await fallback.send(forwarded));
    });
  }
}

void main() {
  testWidgets('目录按需添加、开关停用、确认移除后可以重新添加', (tester) async {
    final fake = _Catalog();
    await pumpWorkbench(tester, fake, size: const Size(900, 600));
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.text('设置'));
    await tap(find.text('模型'));
    expect(find.text('尚未添加模型'), findsOneWidget);
    await tap(find.text('添加模型'));
    expect(find.text('Other One'), findsNothing);
    await tap(find.text('添加'));
    expect(find.text('已添加'), findsOneWidget);
    await tap(find.text('关闭'));
    expect(find.text('Alpha One'), findsOneWidget);
    await tap(find.byType(Switch));
    expect(find.text('Alpha One'), findsOneWidget);
    expect(find.text('暂无可用模型'), findsOneWidget);
    await tap(find.byTooltip('更多操作'));
    await tap(find.text('移除模型'));
    expect(fake.changes, ['managed:true', 'enabled:false']);
    await tap(find.widgetWithText(FilledButton, '移除模型'));
    expect(find.text('尚未添加模型'), findsOneWidget);
    await tap(find.text('添加模型'));
    await tap(find.text('添加'));
    expect(fake.changes, [
      'managed:true',
      'enabled:false',
      'managed:false',
      'managed:true',
    ]);
  });
}
