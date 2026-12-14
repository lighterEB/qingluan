// Opt-in: actual Flutter/Node/Pi/HTTP/WS/Git; only the loopback model is fake.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/app.dart';
import 'package:qingluan/core/runtime/runtime_api_client.dart';
import 'package:qingluan/core/runtime/runtime_process.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/approval_request_card.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/composer_surface.dart';
import 'package:qingluan/features/chat/composer_triggers.dart';
import 'package:qingluan/features/chat/launch_pad.dart';
import 'package:qingluan/features/inspector/changes_tab.dart';
import 'package:qingluan/features/inspector/files_tab.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/session/sidebar.dart';
import 'package:qingluan/features/settings/assistants_provider.dart';

import '../test/support/local_model_fixture.dart';
import 'qa_frames.dart';

class _LocalRuntimeBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

void main() {
  _LocalRuntimeBinding();
  setUpAll(loadQaFonts);
  _registerRuntimeWorkbenchWalkthrough();
}

const _frame = Key('runtime-qa-frame');
const _primary = Key('composer_primary_action');
final _composer = find.descendant(
  of: find.byType(ComposerSurface),
  matching: find.byType(TextField),
);

void _registerRuntimeWorkbenchWalkthrough() {
  testWidgets('真实 Runtime 工作台：流式输出、拒绝和允许、Git、续聊与停止', (tester) async {
    final env = Platform.environment;
    expect(
      env['PI_CODING_AGENT_DIR'],
      isNotEmpty,
      reason: 'Use an isolated Pi directory',
    );
    expect(env['QINGLUAN_NODE_PATH'], isNotEmpty);
    expect(env['QINGLUAN_RUNTIME_ENTRY'], isNotEmpty);
    final root = Directory.systemTemp.createTempSync('qingluan-workbench-qa-');
    final workspace = Directory(
      '${root.path}${Platform.pathSeparator}workspace',
    )..createSync();
    final model = LocalModelFixture()..holdTool = true;
    final manager = RuntimeProcessManager(
      nodeExecutableOverride: env['QINGLUAN_NODE_PATH'],
      runtimeEntryOverride: env['QINGLUAN_RUNTIME_ENTRY'],
      dataDirOverride: '${root.path}${Platform.pathSeparator}data',
    );
    final container = ProviderContainer(
      overrides: [
        runtimeProcessManagerProvider.overrideWithValue(manager),
        appearanceStorageProvider.overrideWithValue(
          FileAppearanceStorage(
            filePath: '${root.path}${Platform.pathSeparator}appearance.json',
          ),
        ),
      ],
    );
    try {
      await tester.runAsync(() async {
        final git = await Process.run('git', [
          'init',
          '--quiet',
          workspace.path,
        ]);
        expect(git.exitCode, 0, reason: '${git.stderr}');
        await model.start();
        final api = RuntimeApiClient(await manager.start());
        try {
          await configureLocalModel(api, model.baseUri);
        } finally {
          api.close();
        }
      });
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _frame,
          child: UncontrolledProviderScope(
            container: container,
            child: const QingluanApp(),
          ),
        ),
      );
      await _until(tester, find.byType(LaunchPad));
      await _addWorkspace(tester, workspace.path);
      await _until(tester, find.text('每次询问'));
      await _checkpoint(tester, '00-workspace');
      final file = File(
        '${workspace.path}${Platform.pathSeparator}$localFileName',
      );
      await _verifyApproval(tester, container, model, file);
      final session = container.read(sessionsProvider).selectedSession!;
      expect(session.workspaceId, isNotNull);
      await _verifyInspector(tester, root, session.title);
      await _submit(tester, '后续问题：文件写入完成了吗？');
      await _until(
        tester,
        find.textContaining(localFollowUpReply, findRichText: true),
      );
      await _until(tester, find.text('已完成'));
      expect(container.read(sessionsProvider).selectedSessionId, session.id);
      await _submit(tester, '执行慢速任务');
      await _until(tester, find.textContaining('开始处理慢速任务', findRichText: true));
      await _tap(tester, find.byTooltip('停止执行'));
      await _until(tester, find.text('已停止'));
      await _until(tester, find.byKey(const Key('message_stopped_banner')));
      expect(find.byKey(const Key('message_error_banner')), findsNothing);
      expect(find.text('已停止生成'), findsOneWidget);
      expect(
        find.textContaining('开始处理慢速任务', findRichText: true),
        findsOneWidget,
      );
      await _checkpoint(tester, '05-stopped');
      expect(file.readAsStringSync(), localFileContent);
    } on TestFailure catch (error) {
      final session = container.read(sessionsProvider).selectedSession;
      final chat = container.read(chatProvider).forSession(session?.id);
      final messages = chat.messages
          .map((m) => '${m.role} ${m.id}: ${m.text} (${m.stopReason})')
          .join('\n');
      final scroll = find.byKey(const Key('message_timeline_scroll'));
      final position = scroll.evaluate().isEmpty
          ? null
          : tester.widget<CustomScrollView>(scroll).controller?.position;
      fail(
        '$error\nModel requests: ${model.chatRequests}; selected: ${session?.status.name} ${session?.errorMessage}; session messages: ${chat.messages.length}; Runtime stderr: ${manager.stderrTail}\n$messages\nScroll: ${position?.pixels}/${position?.maxScrollExtent}',
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await tester.runAsync(() async {
        await manager.dispose();
        await model.close();
        await root.delete(recursive: true);
      });
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}

Future<void> _addWorkspace(
  WidgetTester tester,
  String path, {
  String name = localWorkspaceName,
}) async {
  await _tap(tester, find.widgetWithText(OutlinedButton, '新建对话'));
  await _tap(
    tester,
    find.descendant(
      of: find.byType(ComposerWorkspaceTrigger),
      matching: find.byType(TextButton),
    ),
  );
  await _tap(tester, find.widgetWithText(MenuItemButton, '添加工作区'));
  final pathInput = find.widgetWithText(TextField, '目录路径');
  await _until(tester, pathInput);
  await tester.enterText(pathInput, path);
  await tester.enterText(find.widgetWithText(TextField, '工作区名称'), name);
  await _tap(tester, find.widgetWithText(FilledButton, '添加'));
  final trigger = find.descendant(
    of: find.byType(ComposerWorkspaceTrigger),
    matching: find.widgetWithText(TextButton, name),
  );
  // The dialog result selects the workspace before the exit animation ends.
  await _waitFor(
    tester,
    () =>
        find.byType(AlertDialog).evaluate().isEmpty &&
        trigger.hitTestable().evaluate().isNotEmpty,
    'workspace dialog dismissed and new workspace selected',
  );
}

Future<void> _verifyApproval(
  WidgetTester tester,
  ProviderContainer container,
  LocalModelFixture model,
  File file,
) async {
  await _waitFor(
    tester,
    () => !container.read(assistantsProvider).loading,
    'workspace assistant list loaded',
  );
  await _submit(tester, '创建文件 $localFileName（先验证拒绝）');
  await _until(
    tester,
    find.textContaining(localStreamIntro, findRichText: true),
  );
  expect(find.byType(ApprovalRequestCard), findsNothing);
  expect(file.existsSync(), isFalse);
  await _checkpoint(tester, '01-streaming');
  model.releaseTool();
  final approval = find.byType(ApprovalRequestCard);
  await _until(tester, approval);
  expect(
    find.descendant(of: approval, matching: find.textContaining(localFileName)),
    findsWidgets,
  );
  expect(
    find.descendant(
      of: approval,
      matching: find.textContaining(file.parent.path),
    ),
    findsOneWidget,
  );
  expect(find.text('工具审批 · write'), findsOneWidget);
  await _tap(tester, find.byKey(const Key('approval_toggle_full_params')));
  expect(
    find.descendant(
      of: approval,
      matching: find.textContaining('"path": "$localFileName"'),
    ),
    findsOneWidget,
  );
  await _tap(tester, find.byKey(const Key('approval_toggle_full_params')));
  expect(file.existsSync(), isFalse);
  await _checkpoint(tester, '02-approval');
  await _tap(tester, find.widgetWithText(OutlinedButton, '拒绝'));
  await _until(tester, find.text('已完成'));
  expect(find.text('已拒绝'), findsOneWidget);
  expect(file.existsSync(), isFalse);
  expect(approval, findsNothing);

  await _submit(tester, '创建文件 $localFileName（写入验收）');
  await _until(tester, approval);
  expect(file.existsSync(), isFalse);
  await _tap(tester, find.text('允许'));
  await _until(tester, find.text('已完成'));
  expect(approval, findsNothing);
  expect(file.readAsStringSync(), localFileContent);
}

Future<void> _verifyInspector(
  WidgetTester tester,
  Directory root,
  String sessionTitle,
) async {
  await _tap(tester, find.byTooltip('切换检视器'));
  final change = find.descendant(
    of: find.byType(ChangesTab),
    matching: find.text(localFileName),
  );
  await _tap(tester, change);
  await _until(tester, find.text('+${localFileContent.trimRight()}'));
  final diffViewer = find.byKey(const Key('git_diff_viewer'));
  expect(
    find.descendant(of: diffViewer, matching: find.text(localFileName)),
    findsOneWidget,
  );
  expect(
    find.descendant(of: diffViewer, matching: find.text('+1')),
    findsOneWidget,
  );
  expect(
    find.descendant(of: diffViewer, matching: find.text('-0')),
    findsOneWidget,
  );
  await _checkpoint(tester, '03-git-diff');
  await _tap(tester, find.text('文件'));
  await _tap(
    tester,
    find.descendant(
      of: find.byType(FilesTab),
      matching: find.text(localFileName),
    ),
  );
  await _until(tester, find.text(localFileContent));
  await _checkpoint(tester, '04-file-preview');

  const otherFile = 'other-note.txt';
  final other = Directory('${root.path}${Platform.pathSeparator}other')
    ..createSync();
  File('${other.path}/$otherFile').writeAsStringSync('other workspace\n');
  await _addWorkspace(tester, other.path, name: 'other-ws');
  expect(find.text(localFileContent), findsNothing);
  await _until(tester, find.text(otherFile));

  const draftText = '另一工作区的草稿';
  await tester.enterText(_composer, draftText);
  final savedSession = find.descendant(
    of: find.byType(WorkbenchSidebar),
    matching: find.text(sessionTitle),
  );
  await _tap(tester, savedSession);
  expect(find.text(otherFile), findsNothing);
  await _until(tester, find.text(localFileName));
  expect(find.text('已完成'), findsNothing);
  await _tap(tester, find.widgetWithText(OutlinedButton, '新建对话'));
  await _until(tester, find.text(draftText));
  await _tap(tester, savedSession);
  await _tap(tester, find.byTooltip('切换检视器'));
}

Future<void> _submit(WidgetTester tester, String input) async {
  await _until(tester, _composer);
  await tester.enterText(_composer, input);
  await tester.pump();
  final primary = find.byWidgetPredicate(
    (widget) =>
        widget is IconButton &&
        widget.key == _primary &&
        widget.tooltip == '发送' &&
        widget.onPressed != null,
    description: 'enabled send button',
  );
  await _tap(tester, primary);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  final target = finder.hitTestable();
  await _until(tester, target);
  await tester.tap(target.first);
  await tester.pump(const Duration(milliseconds: 180));
}

Future<void> _until(WidgetTester tester, Finder finder) =>
    _waitFor(tester, () => finder.evaluate().isNotEmpty, '$finder');

Future<void> _waitFor(
  WidgetTester tester,
  bool Function() ready,
  String step,
) async {
  final deadline = Stopwatch()..start();
  while (deadline.elapsed < const Duration(seconds: 15)) {
    if (ready()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 30));
    expect(tester.takeException(), isNull);
  }
  expect(ready(), isTrue, reason: 'Did not reach $step');
}

Future<void> _checkpoint(WidgetTester tester, String name) async {
  expect(tester.takeException(), isNull);
  final output = Platform.environment['QINGLUAN_QA_OUTPUT_DIR'];
  if (output == null) return;
  await tester.pump();
  await saveQaFrame(tester, find.byKey(_frame), Directory(output), name);
}
