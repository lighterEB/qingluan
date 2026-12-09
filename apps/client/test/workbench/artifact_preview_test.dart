import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/inspector/artifact_tab.dart';
import 'package:qingluan/features/inspector/html_artifact.dart';
import 'package:qingluan/features/inspector/inspector_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

const _source =
    '<h2>独立预览标题</h2><p style="color: red">HTML 正文</p><script>NOT_VISIBLE</script>';
Finder get _sourceView => find.byKey(const Key('artifact_source'));
Finder get _renderedView => find.byKey(const Key('artifact_rendered'));

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('HTML 围栏默认源码，独立预览、复制原文、切换会话清理', (tester) async {
    String? clipboard;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final fake = FakeRuntimeState()
      ..sessions.addAll([
        {'id': 'html', 'title': 'HTML 产物', 'status': 'completed'},
        {'id': 'other', 'title': '另一会话', 'status': 'completed'},
      ])
      ..messagesBySession['html'] = [
        {
          'id': 'u1',
          'role': 'user',
          'text': '生成 HTML',
          'timestamp': '2026-12-09T00:00:00Z',
        },
        {
          'id': 'a1',
          'role': 'assistant',
          'text': '```html\n$_source\n```',
          'stopReason': 'stop',
          'timestamp': '2026-12-09T00:00:01Z',
        },
      ];
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(1280, 800),
    );
    container.read(sessionsProvider.notifier).selectSession('html');
    await container.read(chatProvider.notifier).loadSession('html');
    await tester.pumpAndSettle();
    expect(container.read(sessionsProvider).inspectorOpen, isFalse);
    await _tap(tester, find.text('查看产物'));
    expect(container.read(inspectorProvider).tab, InspectorTab.artifact);
    expect(_sourceView, findsOneWidget);
    expect(_renderedView, findsNothing);
    final source = container.read(inspectorProvider).selectedArtifact!.source;
    await _tap(tester, find.text('预览'));
    expect(_renderedView, findsOneWidget);
    expect(_sourceView, findsNothing);
    expect(
      find.descendant(
        of: _renderedView,
        matching: find.textContaining('独立预览标题', findRichText: true),
      ),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: _renderedView,
        matching: find.textContaining('NOT_VISIBLE', findRichText: true),
      ),
      findsNothing,
    );
    await _tap(tester, find.text('源码'));
    expect(_sourceView, findsOneWidget);
    final tooltip = find.descendant(
      of: find.byType(HtmlArtifactView),
      matching: find.byTooltip('复制代码'),
    );
    expect(tooltip, findsOneWidget);
    await _tap(tester, tooltip);
    expect(clipboard, source);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(900, 600);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspector_overlay')), findsOneWidget);
    await _tap(tester, find.text('预览'));
    expect(_renderedView, findsOneWidget);
    container.read(sessionsProvider.notifier).selectSession('other');
    await container.read(chatProvider.notifier).loadSession('other');
    await tester.pumpAndSettle();
    expect(container.read(inspectorProvider).selectedArtifact, isNull);
    expect(_renderedView, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('工作区 HTML 通过现有文件接口刷新，截断时禁用渲染', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({
        'id': 'file',
        'title': '文件产物',
        'status': 'completed',
        'workspaceId': 'ws-1',
      })
      ..filePreviews['index.html'] = {
        'path': 'index.html',
        'content': '<p>原始内容</p>',
        'size': 22,
        'isBinary': false,
        'truncated': false,
      };
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(1280, 800),
    );
    container.read(sessionsProvider.notifier).selectSession('file');
    await container.read(chatProvider.notifier).loadSession('file');
    await tester.pumpAndSettle();
    final inspector = container.read(inspectorProvider.notifier);
    container.read(sessionsProvider.notifier).setInspectorOpen(true);
    inspector.setTab(InspectorTab.files);
    await inspector.loadFilePreview('ws-1', 'index.html');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('查看产物'));
    expect(_sourceView, findsOneWidget);
    await _tap(tester, find.text('预览'));
    expect(_renderedView, findsOneWidget);
    fake.filePreviews['index.html']!['content'] = '<p>更新后的内容</p>';
    await _tap(tester, find.byTooltip('重新读取文件'));
    expect(
      find.descendant(
        of: _renderedView,
        matching: find.textContaining('更新后的内容', findRichText: true),
      ),
      findsWidgets,
    );
    fake.filePreviews['index.html']!['truncated'] = true;
    await _tap(tester, find.byTooltip('重新读取文件'));
    expect(_renderedView, findsNothing);
    expect(_sourceView, findsOneWidget);
    expect(
      container.read(inspectorProvider).selectedArtifact!.canPreview,
      isFalse,
    );
    final open = tester.widget<IconButton>(
      find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == '在浏览器打开静态预览',
      ),
    );
    expect(open.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  test('HTML identification requires an explicit supported fence or file extension', () {
    expect(isHtmlLanguage('HTML'), isTrue);
    expect(isHtmlLanguage('xml'), isFalse);
    expect(isHtmlPath('docs/INDEX.HTM'), isTrue);
    expect(isHtmlPath('index.html.txt'), isFalse);
  });
}
