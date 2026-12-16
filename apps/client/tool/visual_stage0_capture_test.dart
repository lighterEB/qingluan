import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

const _boundary = Key('stage0-qa-boundary');

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await saveQaFrame(
    tester,
    find.byKey(_boundary),
    Directory(
      Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ?? 'build/stage0-qa',
    ),
    name,
  );
}

FakeRuntimeState _stage0FakeState() {
  return FakeRuntimeState()
    ..workspaces.single['name'] = 'qingluan'
    ..workspaces.add({
      'id': 'ws-2',
      'name': 'docs-site',
      'path': '/tmp/docs-site',
      'exists': true,
    })
    ..sessions.addAll([
      {
        'id': 's-1',
        'title': '重构主题配色与侧栏分组入口',
        'workspaceId': 'ws-1',
        'status': 'idle',
      },
      {
        'id': 's-2',
        'title': '自由问答：梳理本周待办',
        'workspaceId': null,
        'status': 'idle',
      },
    ])
    ..assistants.addAll([
      {
        'id': 'a-reviewer',
        'name': '代码审查',
        'description': '排查边界条件与回归风险',
        'icon': 'reviewer',
        'systemPrompt': '',
        'isBuiltin': false,
        'createdAt': '2026-12-01T00:00:00Z',
        'updatedAt': '2026-12-01T00:00:00Z',
      },
      {
        'id': 'a-architect',
        'name': '架构设计',
        'description': '模块拆分与接口协议评估',
        'icon': 'architect',
        'systemPrompt': '',
        'isBuiltin': false,
        'createdAt': '2026-12-01T00:00:00Z',
        'updatedAt': '2026-12-01T00:00:00Z',
      },
      {
        'id': 'a-debugger',
        'name': '故障排查',
        'description': '定位异常堆栈与复现路径',
        'icon': 'debugger',
        'systemPrompt': '',
        'isBuiltin': false,
        'createdAt': '2026-12-01T00:00:00Z',
        'updatedAt': '2026-12-01T00:00:00Z',
      },
    ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadQaFonts);

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('capture stage0 ${theme.name} launchpad and settings', (
      tester,
    ) async {
      final container = await pumpWorkbench(
        tester,
        _stage0FakeState(),
        size: const Size(1280, 800),
        captureBoundaryKey: _boundary,
      );
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(themeMode: theme));
      await _capture(tester, 'stage0-launchpad-1280x800-${theme.name}');

      tester.view.physicalSize = const Size(900, 600);
      await _capture(tester, 'stage0-launchpad-900x600-${theme.name}');

      tester.view.physicalSize = const Size(1280, 800);
      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('助手'));
      await _capture(
        tester,
        'stage0-settings-assistants-1280x800-${theme.name}',
      );
      expect(tester.takeException(), isNull);
    });
  }
}
