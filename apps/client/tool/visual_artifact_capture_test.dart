import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

const _boundary = Key('artifact-qa-boundary');
const _html = '''
<!doctype html>
<html lang="zh-CN">
<head>
  <style>h1 { letter-spacing: 2px; }</style>
</head>
<body>
  <section style="background-color: #eef5f5; color: #203b40; padding: 16px; border-radius: 8px">
    <h2 style="color: #087f8c">青鸾工作台</h2>
    <p>本轮任务已完成，以下是实际检查结果。</p>
    <ul>
      <li>源码与预览独立切换</li>
      <li>静态内容隔离</li>
      <li>工作区文件只读读取</li>
    </ul>
    <p style="font-weight: bold; color: #087f8c">3 项检查通过</p>
  </section>
  <h3>验收记录</h3>
  <table style="border: 1px solid #aabbbb">
    <tr><th>检查项</th><th>状态</th></tr>
    <tr><td>静态页面</td><td>通过</td></tr>
    <tr><td>脚本执行</td><td>禁用</td></tr>
  </table>
</body>
</html>
''';

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await saveQaFrame(
    tester,
    find.byKey(_boundary),
    Directory(
      Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ?? 'build/visual-qa',
    ),
    name,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadQaFonts);
  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('capture ${theme.name} artifact source and preview', (
      tester,
    ) async {
      final fake = FakeRuntimeState()
        ..sessions.add({
          'id': 'html',
          'title': 'HTML 产物验收',
          'status': 'completed',
        })
        ..messagesBySession['html'] = [
          {
            'id': 'u',
            'role': 'user',
            'text': '生成一份可查看的 HTML 验收结果',
            'timestamp': '2026-12-09T00:00:00Z',
          },
          {
            'id': 'a',
            'role': 'assistant',
            'text': '以下为单文件 HTML 产物。\n\n```html\n$_html```',
            'stopReason': 'stop',
            'timestamp': '2026-12-09T00:00:01Z',
          },
        ];
      final container = await pumpWorkbench(
        tester,
        fake,
        size: const Size(1280, 800),
        captureBoundaryKey: _boundary,
      );
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(themeMode: theme));
      container.read(sessionsProvider.notifier).selectSession('html');
      await container.read(chatProvider.notifier).loadSession('html');
      await tester.pumpAndSettle();
      final entry = find.text('查看产物');
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('artifact_source')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('artifact_source')),
          matching: find.byKey(const Key('code_line_numbers')),
        ),
        findsOneWidget,
      );
      await _capture(tester, 'artifact-source-1280x800-${theme.name}');
      await tester.tap(find.text('预览'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('artifact_rendered')), findsOneWidget);
      await _capture(tester, 'artifact-preview-1280x800-${theme.name}');
      tester.view.physicalSize = const Size(900, 600);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inspector_overlay')), findsOneWidget);
      await tester.tap(find.text('预览'));
      await tester.pumpAndSettle();
      await _capture(tester, 'artifact-preview-900x600-${theme.name}');
      expect(tester.takeException(), isNull);
    });
  }
}
