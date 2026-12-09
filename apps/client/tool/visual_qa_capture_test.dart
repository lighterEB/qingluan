import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/approval_request_card.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/composer_triggers.dart';
import 'package:qingluan/features/chat/conversation_stage.dart';
import 'package:qingluan/features/chat/launch_pad.dart';
import 'package:qingluan/features/inspector/changes_tab.dart';
import 'package:qingluan/features/inspector/files_tab.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/settings_screen.dart';

import '../test/workbench/workbench_test_support.dart';
import 'qa_frames.dart';
import 'data_diagnostics_capture.dart';

const _captureBoundaryKey = Key('visual-qa-boundary');
const _windowSizes = [
  Size(900, 600),
  Size(1024, 768),
  Size(1280, 800),
  Size(1440, 900),
];
const _referenceSize = Size(1280, 800);
const _fixtureFile = 'session-recovery.ts';

String _viewport(Size size) => '${size.width.toInt()}x${size.height.toInt()}';

class _VisualRuntime extends FakeRuntimeState {
  static const _turnChange = {
    'path': 'src/session/$_fixtureFile',
    'indexStatus': 'M',
    'workTreeStatus': ' ',
    'staged': true,
    'untracked': false,
  };
  static const _workspaceChange = {
    'path': 'README.md',
    'indexStatus': ' ',
    'workTreeStatus': 'M',
    'staged': false,
    'untracked': false,
  };

  @override
  MockClient buildClient() {
    final fallback = super.buildClient();
    return MockClient((request) async {
      final fixture = switch (request.url.path) {
        '/api/resources' => {
          'resources': {
            'packages': [
              {
                'source': 'npm:@example/review-tools@1.0.0',
                'scope': 'user',
                'version': '1.0.0',
                'installedPath': '/home/demo/.pi/agent/npm/node_modules/@example/review-tools',
                'referencingAssistants': ['代码审查助手'],
              },
            ],
            'skills': [
              {
                'id': 'skill-fixture',
                'name': 'review-code',
                'kind': 'skill',
                'description': '审查代码变更并定位问题',
                'source': 'npm:@example/review-tools@1.0.0',
                'scope': 'user',
                'origin': 'package',
                'enabled': true,
                'path': '/tmp/review-code/SKILL.md',
              },
              {
                'id': 'skill-disabled',
                'name': 'write-notes',
                'kind': 'skill',
                'description': '整理开发笔记',
                'source': 'npm:@example/review-tools@1.0.0',
                'scope': 'user',
                'origin': 'package',
                'enabled': false,
                'path': '/tmp/write-notes/SKILL.md',
              },
            ],
          },
        },
        '/api/workspaces/ws-1/git/status' => {
          'status': {
            'isGitRepo': true,
            'branch': 'main',
            'turnChanges': [_turnChange],
            'workspaceChanges': [_workspaceChange],
          },
        },
        '/api/workspaces/ws-1/git/diff' => {
          'diff': {
            'path': request.url.queryParameters['path'] ?? _fixtureFile,
            'diff':
                '--- a/src/session/$_fixtureFile\n'
                '+++ b/src/session/$_fixtureFile\n'
                '@@ -1 +1 @@\n'
                '-return cachedState;\n'
                '+return remoteState;\n',
            'additions': 1,
            'deletions': 1,
          },
        },
        '/api/workspaces/ws-1/files' => {
          'entries': [
            {'path': 'README.md', 'name': 'README.md', 'size': 12},
            {'path': _fixtureFile, 'name': _fixtureFile, 'size': 19},
          ],
        },
        '/api/workspaces/ws-1/file-content' => {
          'preview': {
            'path': _fixtureFile,
            'size': 19,
            'content': 'return remoteState;',
          },
        },
        _ => null,
      };
      if (fixture == null) {
        // MockClient has already finalized the incoming request.
        final forwarded = http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..bodyBytes = request.bodyBytes;
        return http.Response.fromStream(await fallback.send(forwarded));
      }
      return http.Response(
        jsonEncode(fixture),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await saveQaFrame(
    tester,
    find.byKey(_captureBoundaryKey),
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
    testWidgets('capture ${theme.name} workbench states', (tester) async {
      final fake = _VisualRuntime()
        ..assistants.add({
          'id': 'review-assistant',
          'name': '代码审查助手',
          'modelProvider': 'openai',
          'modelId': 'gpt-4o-mini',
          'thinkingLevel': 'high',
        })
        ..sessions.addAll([
          {
            'id': 'review',
            'assistantId': 'builtin-default',
            'title': '重构会话状态恢复逻辑',
            'workspaceId': 'ws-1',
            'status': 'completed',
            'modelProvider': 'openai',
            'modelId': 'gpt-4o-mini',
          },
          {
            'id': 'running',
            'title': '排查 WebSocket 断连重连',
            'workspaceId': 'ws-1',
            'status': 'running',
          },
          {'id': 'second', 'title': '整理周报与文档链接检查', 'status': 'failed'},
          {
            'id': 'archived',
            'title': '已完成的文档归档',
            'status': 'completed',
            'archived': true,
          },
        ])
        ..messagesBySession['review'] = [
          {
            'id': 'm1',
            'role': 'user',
            'text': '检查会话恢复逻辑并补充测试。',
            'timestamp': '2026-12-07T00:00:00Z',
          },
          {
            'id': 'm2',
            'role': 'assistant',
            'text': '已拆分连接状态与执行状态，并补齐重连后的终态回执校对：\n\n- 检查 `session-recovery.ts` 中的状态恢复逻辑。\n- 保留会话草稿，避免断线重连时覆盖。\n\n接下来需要运行测试验证重连场景。\n\n```sh\nnpm test\n```',
            'timestamp': '2026-12-07T00:00:00Z',
            'modelProvider': 'openai',
            'modelId': 'gpt-4o-mini',
            'stopReason': 'stop',
            'assistantId': 'builtin-default',
            'assistantName': '默认助手',
            'toolCalls': [
              for (final path in [_fixtureFile, 'README.md'])
                {
                  'id': 'read-$path',
                  'name': 'read',
                  'input': {'path': path},
                  'output': '读取完成',
                  'status': 'completed',
                },
            ],
          },
        ];
      final container = await pumpWorkbench(
        tester,
        fake,
        captureBoundaryKey: _captureBoundaryKey,
      );
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(themeMode: theme));
      container.read(sessionsProvider.notifier).selectSession('review');
      await container.read(chatProvider.notifier).loadSession('review');
      await tester.pumpAndSettle();
      expect(find.byType(ConversationStage), findsOneWidget);
      expect(find.text('检查会话恢复逻辑并补充测试。'), findsOneWidget);
      await _captureSizes(tester, 'conversation', theme.name);

      for (final size in [_windowSizes.first, _referenceSize]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await _tap(tester, find.byTooltip('在对话中查找'));
        final input = find.byKey(const Key('conversation_find_input'));
        await tester.enterText(input, '恢复逻辑');
        await _capture(
          tester,
          'client-conversation-find-${_viewport(size)}-${theme.name}',
        );
        await _tap(tester, find.byTooltip('下一条匹配消息'));
        await _capture(
          tester,
          'client-conversation-find-next-${_viewport(size)}-${theme.name}',
        );
        await _tap(tester, find.byTooltip('关闭对话查找'));
      }
      await _captureDesktopCommands(tester, theme.name);
      await _captureAssistantSwitch(tester, theme.name);
      tester.view.physicalSize = _referenceSize;
      await _captureInspector(tester, theme.name);
      final runtime = container.read(runtimeControllerProvider.notifier);
      runtime.emitEventForTest({
        'type': 'session.status',
        'sessionId': 'review',
        'status': 'waiting_approval',
      });
      runtime.emitEventForTest({
        'type': 'approval.requested',
        'sessionId': 'review',
        'approval': {
          'approvalId': 'a1',
          'sessionId': 'review',
          'toolCallId': 'c1',
          'toolName': 'bash',
          'input': {'command': 'npm test -- --test-name-pattern=recovery'},
          'summary': '运行会话恢复测试',
          'isHighRisk': true,
          'cwd': '/tmp/demo-repo',
          'approvalPolicy': 'always',
        },
      });
      await tester.pumpAndSettle();
      expect(find.byType(ApprovalRequestCard), findsOneWidget);
      expect(find.text('允许').hitTestable(), findsOneWidget);
      await _capture(tester, 'client-approval-1280x800-${theme.name}');
      await _captureLaunchAndSettings(tester, theme.name);
    });
  }
}

Future<void> _captureSizes(
  WidgetTester tester,
  String scene,
  String theme,
) async {
  for (final size in _windowSizes) {
    tester.view.physicalSize = size;
    await _capture(tester, 'client-$scene-${_viewport(size)}-$theme');
  }
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  final reachable = target.hitTestable();
  expect(reachable, findsWidgets, reason: '$target must be reachable');
  await tester.tap(reachable.first);
  await tester.pumpAndSettle();
}

Future<void> _captureDesktopCommands(WidgetTester tester, String theme) async {
  for (final size in [_windowSizes.first, _referenceSize]) {
    tester.view.physicalSize = size;
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip(RegExp(r'^搜索对话与命令 \(')));
    final search = find.byKey(const Key('command_palette_search'));
    expect(search, findsOneWidget);
    await _capture(tester, 'client-command-palette-${_viewport(size)}-$theme');
    await tester.enterText(search, 'demo-repo');
    await _capture(tester, 'client-command-search-${_viewport(size)}-$theme');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(search, findsNothing);
  }
}

Future<void> _captureAssistantSwitch(WidgetTester tester, String theme) async {
  final assistant = find.byType(ComposerAssistantTrigger);
  tester.view.physicalSize = _windowSizes.first;
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, '继续检查边界条件');
  await tester.pumpAndSettle();
  await _tap(tester, assistant);
  expect(
    find.widgetWithText(MenuItemButton, '代码审查助手').hitTestable(),
    findsOneWidget,
  );
  await _capture(tester, 'client-assistant-menu-900x600-$theme');
  await _tap(tester, find.widgetWithText(MenuItemButton, '代码审查助手'));
  expect(
    tester.widget<ComposerAssistantTrigger>(assistant).assistantId,
    'review-assistant',
  );
  expect(
    tester.widget<TextField>(find.byType(TextField).last).controller!.text,
    '继续检查边界条件',
  );
  expect(
    tester
        .widget<ComposerThinkingTrigger>(find.byType(ComposerThinkingTrigger))
        .currentLevel,
    'high',
  );
  await _capture(tester, 'client-assistant-selected-900x600-$theme');
  await _tap(tester, find.byType(ComposerModelTrigger));
  expect(
    find.widgetWithText(MenuItemButton, '跟随助手默认').hitTestable(),
    findsOneWidget,
  );
  await _capture(tester, 'client-assistant-inherit-900x600-$theme');
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
  tester.view.physicalSize = _referenceSize;
  await _capture(tester, 'client-assistant-selected-1280x800-$theme');
  expect(tester.takeException(), isNull);
}

Future<void> _captureInspector(WidgetTester tester, String theme) async {
  await tester.pumpAndSettle();
  await _tap(tester, find.byTooltip('切换检视器'));
  await _tap(
    tester,
    find.descendant(
      of: find.byType(ChangesTab),
      matching: find.text(_fixtureFile),
    ),
  );
  expect(find.textContaining('+return remoteState;'), findsOneWidget);
  await _capture(tester, 'client-changes-1280x800-$theme');

  await _tap(tester, find.text('文件'));
  await _tap(
    tester,
    find.descendant(
      of: find.byType(FilesTab),
      matching: find.text(_fixtureFile),
    ),
  );
  expect(find.text('return remoteState;'), findsOneWidget);
  await _capture(tester, 'client-files-1280x800-$theme');

  await _tap(tester, find.text('上下文'));
  expect(find.text('本会话可用工具'), findsOneWidget);
  await _capture(tester, 'client-context-1280x800-$theme');
  await _tap(tester, find.byTooltip('切换检视器'));
}

Future<void> _captureLaunchAndSettings(
  WidgetTester tester,
  String theme,
) async {
  await _tap(tester, find.text('新建对话'));
  expect(find.byType(LaunchPad), findsOneWidget);
  await _captureSizes(tester, 'launch', theme);
  tester.view.physicalSize = _windowSizes.first;
  await tester.pumpAndSettle();
  await _tap(
    tester,
    find.descendant(
      of: find.byType(ComposerWorkspaceTrigger),
      matching: find.byType(TextButton),
    ),
  );
  expect(
    find.widgetWithText(MenuItemButton, 'demo-repo').hitTestable(),
    findsOneWidget,
  );
  expect(
    find.widgetWithText(MenuItemButton, '添加工作区').hitTestable(),
    findsOneWidget,
  );
  await _capture(tester, 'client-workspace-menu-900x600-$theme');
  await _tap(tester, find.widgetWithText(MenuItemButton, '添加工作区'));
  expect(
    find
        .descendant(of: find.byType(AlertDialog), matching: find.text('选择目录'))
        .hitTestable(),
    findsOneWidget,
  );
  await _capture(tester, 'client-workspace-directory-picker-900x600-$theme');
  await _tap(tester, find.widgetWithText(TextButton, '取消'));
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
  expect(find.widgetWithText(MenuItemButton, 'demo-repo'), findsNothing);

  await _tap(tester, find.text('设置'));
  expect(find.byType(SettingsScreen), findsOneWidget);
  expect(find.text('对话字号'), findsOneWidget);
  await _captureSizes(tester, 'settings', theme);
  tester.view.physicalSize = _referenceSize;
  await tester.pumpAndSettle();
  for (final (label, section) in [('模型服务商', 'providers'), ('模型', 'models')]) {
    await _tap(
      tester,
      find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.text(label),
      ),
    );
    await _capture(tester, 'client-settings-$section-1280x800-$theme');
  }
  await _captureResourceSettings(tester, theme);
  await _tap(tester, find.text('快捷键'));
  await _capture(tester, 'client-shortcuts-1280x800-$theme');
  tester.view.physicalSize = _windowSizes.first;
  await _capture(tester, 'client-shortcuts-900x600-$theme');
  await _tap(tester, find.byKey(const ValueKey('record-shortcut-search')));
  await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
  await _capture(tester, 'client-shortcut-conflict-900x600-$theme');
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
  await captureDataAndDiagnostics(tester, theme, _capture);
  await _tap(tester, find.text('返回对话'));
  expect(find.byType(SettingsScreen), findsNothing);
}

Future<void> _captureResourceSettings(WidgetTester tester, String theme) async {
  const source = 'npm:@example/review-tools@1.0.0';
  await _tap(
    tester,
    find.descendant(of: find.byType(SettingsScreen), matching: find.text('扩展')),
  );
  await _tap(tester, find.text(source));
  expect(find.text('review-code'), findsOneWidget);
  for (final size in [_windowSizes.first, _referenceSize]) {
    tester.view.physicalSize = size;
    await _capture(
      tester,
      'client-resources-expanded-${_viewport(size)}-$theme',
    );
    await _tap(tester, find.widgetWithText(FilledButton, '导入资源'));
    await _capture(tester, 'client-resources-local-${_viewport(size)}-$theme');
    await _tap(
      tester,
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(DropdownButtonFormField<String>),
          )
          .first,
    );
    await _tap(tester, find.text('npm'));
    await tester.enterText(
      find.byType(TextField).last,
      '@example/review-tools@1.0.0',
    );
    await _capture(tester, 'client-resources-npm-${_viewport(size)}-$theme');
    await _tap(tester, find.widgetWithText(TextButton, '取消'));
  }
  await tester.ensureVisible(find.widgetWithText(TextButton, '卸载'));
  await _tap(tester, find.widgetWithText(TextButton, '卸载'));
  await _capture(tester, 'client-resources-remove-1280x800-$theme');
  await _tap(tester, find.widgetWithText(TextButton, '取消'));
}
