import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_provider.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';

const _frame = Key('chat-polish-qa-frame');

Directory _outputDir() => Directory(
  Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ??
      'build/visual-qa/chat-window-polish/',
);

FakeRuntimeState _seedState() => FakeRuntimeState()
  ..commands.addAll(const [
    {
      'command': '/compact',
      'description': '压缩当前会话上下文',
      'source': 'builtin',
      'available': true,
    },
    {
      'command': '/name',
      'description': '重命名当前会话',
      'source': 'builtin',
      'available': true,
    },
  ])
  ..sessions.addAll([
    {
      'id': 'rich',
      'title': '对话窗口优化方案走查',
      'workspaceId': 'ws-1',
      'status': 'completed',
      'modelId': 'gpt-5',
      'approvalPolicy': 'high_risk',
    },
    {
      'id': 'live',
      'title': '实时过程与完全访问检查',
      'workspaceId': 'ws-1',
      'status': 'running',
      'modelId': 'gpt-5',
      'approvalPolicy': 'full_access',
    },
    {
      'id': 'idle-clean',
      'title': '已归位历史会话',
      'workspaceId': 'ws-1',
      'status': 'idle',
      'modelId': 'gpt-5',
    },
  ])
  ..messagesBySession['rich'] = [
    {
      'id': 'u1',
      'role': 'user',
      'text': '请帮我核查一下滚动性能、时间戳和代码块配色是否对齐设计规范。',
      'timestamp': '2026-12-09T01:40:00Z',
    },
    {
      'id': 'a1',
      'role': 'assistant',
      'text': '我先读取对话时间线和令牌定义文件，确认具体差异。',
      'thinking': '1. 检查 message_timeline.dart 的滚动状态写入路径\n2. 对照 design-system.md 核对代码块表面颜色与工具栏按钮前景色',
      'timestamp': '2026-12-09T01:40:04Z',
      'assistantName': '默认助手',
      'modelId': 'gpt-5',
      'stopReason': 'toolUse',
      'toolCalls': [
        {
          'id': 'tc1',
          'name': 'read',
          'status': 'completed',
          'isError': false,
          'durationMs': 185,
          'input': {'path': 'apps/client/lib/app/tokens.dart'},
          'output': 'const conversationContentMaxWidth = 820.0;',
        },
      ],
    },
    {
      'id': 'a2',
      'role': 'assistant',
      'text': '核查完毕，关键改进如下：\n\n1. 滚动偏移改为非通知式内存存储，不再引发工作台整屏重建。\n2. 底部输入区工具栏统一使用中性次要色，发送按钮保持唯一主色焦点。\n\n```dart\nfinal inset = conversationContentInset(constraints.maxWidth);\n```',
      'timestamp': '2026-12-09T01:40:09Z',
      'assistantName': '默认助手',
      'modelId': 'gpt-5',
      'thinkingLevel': 'high',
      'durationMs': 1420,
      'usage': {
        'input': 1820,
        'output': 360,
        'cacheRead': 1200,
        'cacheWrite': 0,
        'totalTokens': 2180,
      },
      'stopReason': 'stop',
      'toolCalls': <Map<String, dynamic>>[],
    },
  ]
  ..messagesBySession['live'] = [
    {
      'id': 'ul1',
      'role': 'user',
      'text': '继续检查全部回归测试并汇总风险项',
      'timestamp': '2026-12-09T02:10:00Z',
    },
    {
      'id': 'al1',
      'role': 'assistant',
      'text': '正在核对所有端到端用例与构建产物…',
      'thinking': '汇总 Runtime 单测、Client Widget 测试和长历史懒布局基线',
      'timestamp': '2026-12-09T02:10:03Z',
      'assistantName': '默认助手',
      'modelId': 'gpt-5',
      'toolCalls': <Map<String, dynamic>>[],
    },
  ];

Future<void> _pumpFrames(WidgetTester tester, [int count = 8]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  QaScreenshotBinding();
  setUpAll(loadQaFonts);

  testWidgets('capture chat window polish screenshots', (tester) async {
    final out = _outputDir();
    final fake = _seedState();
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(1280, 800),
      captureBoundaryKey: _frame,
    );
    final sessions = container.read(sessionsProvider.notifier);
    final chat = container.read(chatProvider.notifier);

    // 1. 1280x800 浅色：含展开的思考/工具耗时、代码块、时间戳与元信息
    sessions.selectSession('rich');
    await chat.loadSession('rich');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('assistant_turn_toggle')));
    await tester.pumpAndSettle();
    await saveQaFrame(
      tester,
      find.byKey(_frame),
      out,
      '01-light-1280x800-rich',
    );

    // 2. 1280x800 浅色：命令补全浮层（验证不挤压 Dock）
    final input = find.byType(TextField).last;
    await tester.tap(input);
    await tester.enterText(input, '/');
    await tester.pumpAndSettle();
    await saveQaFrame(
      tester,
      find.byKey(_frame),
      out,
      '02-light-1280x800-suggestions',
    );
    await tester.enterText(input, '');
    await tester.pumpAndSettle();

    // 3. 1280×800：记录深浅主题的统一执行行和完全访问标记。
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.dark));
    sessions.selectSession('live');
    await chat.loadSession('live');
    container.read(runtimeControllerProvider.notifier).emitEventForTest({
      'type': 'session.activity',
      'sessionId': 'live',
      'phase': 'thinking',
      'modelId': 'gpt-5',
      'thinkingLevel': 'high',
    });
    await _pumpFrames(tester, 10);
    await saveQaFrame(
      tester,
      find.byKey(_frame),
      out,
      '03-dark-1280x800-live-full-access',
    );
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.light));
    await tester.pumpAndSettle();
    await saveQaFrame(
      tester,
      find.byKey(_frame),
      out,
      '03-light-1280x800-live-full-access',
    );
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.dark));

    // 4. 1080x768 深色：停靠检视器 + 已归位会话（顶栏无 idle 芯片）
    tester.view.physicalSize = const Size(1080, 768);
    sessions.selectSession('rich');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('切换检视器'));
    await tester.pumpAndSettle();
    await saveQaFrame(
      tester,
      find.byKey(_frame),
      out,
      '04-dark-1080x768-docked-inspector',
    );

    // 5. 900x600 浅色：LaunchPad + 浮窗检视器（保留品牌与引导）
    await container
        .read(appearanceProvider.notifier)
        .update(const AppearanceSettings(themeMode: ThemeMode.light));
    tester.view.physicalSize = const Size(900, 600);
    sessions.startNewDraft();
    await tester.pumpAndSettle();
    await saveQaFrame(
      tester,
      find.byKey(_frame),
      out,
      '05-light-900x600-launchpad-overlay',
    );

    // 6. 1440x900 浅色：宽屏居中阅读与已归位空闲顶栏
    await tester.tap(find.byTooltip('切换检视器'));
    tester.view.physicalSize = const Size(1440, 900);
    sessions.selectSession('rich');
    await tester.pumpAndSettle();
    await saveQaFrame(
      tester,
      find.byKey(_frame),
      out,
      '06-light-1440x900-wide',
    );
  });
}
