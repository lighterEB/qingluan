import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench/workbench_test_support.dart';

class _SkillRuntime extends FakeRuntimeState {
  final List<String> deletedSkills = [];
  final List<Map<String, dynamic>> resources = [
    {
      'id': 'user:local:release-check:/tmp/agent/skills/release-check/SKILL.md',
      'kind': 'skill',
      'name': 'release-check',
      'description': '发布检查清单',
      'scope': 'user',
      'source': 'local',
      'origin': 'top-level',
      'enabled': true,
      'loaded': true,
      'removable': false,
      'path': '/tmp/agent/skills/release-check/SKILL.md',
    },
  ];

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
      if (request.method == 'GET' && path == '/api/resources') {
        return _json({
          'resources': {
            'skills': resources,
            'extensions': const [],
            'packages': const [],
            'diagnostics': const [],
          },
        });
      }
      if (request.method == 'DELETE' &&
          path.startsWith('/api/skills/custom/')) {
        final name = Uri.decodeComponent(path.split('/').last);
        deletedSkills.add(name);
        resources.removeWhere((item) => item['name'] == name);
        return http.Response('', 204);
      }
      final forwarded = http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..bodyBytes = request.bodyBytes;
      return http.Response.fromStream(await fallback.send(forwarded));
    });
  }
}

void main() {
  testWidgets('技能删除需二次确认，取消不删除且确认后调用删除接口', (tester) async {
    final fake = _SkillRuntime();
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('技能管理'));
    await tester.pumpAndSettle();
    expect(find.text('release-check'), findsWidgets);

    final deleteButton = find.widgetWithText(OutlinedButton, '删除');
    await tester.ensureVisible(deleteButton);
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('仅移除受管理的 SKILL.md'), findsOneWidget);
    expect(fake.deletedSkills, isEmpty);

    final dialog = find.byType(AlertDialog);
    await tester.tap(
      find.descendant(
        of: dialog,
        matching: find.widgetWithText(TextButton, '取消'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(fake.deletedSkills, isEmpty);
    expect(fake.resources, hasLength(1));
    expect(find.text('release-check'), findsWidgets);

    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, '删除'),
      ),
    );
    await tester.pumpAndSettle();
    expect(fake.deletedSkills, ['release-check']);
    expect(fake.resources, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
