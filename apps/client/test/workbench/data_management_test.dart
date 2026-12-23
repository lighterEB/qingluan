import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_models.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/session/session_composer_drafts.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/diagnostics_summary.dart';

import 'workbench_test_support.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('归档清理确认、实际删除与部分失败，保留其他会话和草稿', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.addAll([
        {'id': 'old', 'title': '归档甲', 'archived': true, 'status': 'completed'},
        {
          'id': 'restored',
          'title': '归档乙',
          'archived': true,
          'status': 'completed',
        },
        {
          'id': 'active',
          'title': '保留分叉',
          'parentSessionId': 'old',
          'status': 'completed',
        },
      ])
      ..messagesBySession['old'] = [
        {
          'id': 'old-message',
          'role': 'user',
          'text': '已归档正文',
          'timestamp': '2026-12-08T00:00:00Z',
        },
      ]
      ..restoredBeforeDelete.add('restored');
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    final sessions = container.read(sessionsProvider.notifier);
    sessions.updateDraftText('新建草稿');
    final drafts = container.read(sessionComposerDraftsProvider);
    drafts['old'] = DraftState(text: '待删除草稿');
    drafts['active'] = DraftState(text: '保留草稿');
    drafts['restored'] = DraftState(text: '恢复草稿');
    sessions.saveScrollOffset('old', 42);
    await _tap(tester, find.text('设置'));
    await _tap(tester, find.widgetWithText(ListTile, '数据管理'));
    expect(find.widgetWithText(ListTile, '对话总数'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, '已归档'),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    await _tap(tester, find.text('查看归档'));
    await _tap(tester, find.widgetWithText(ListTile, '归档甲'));
    expect(container.read(sessionsProvider).selectedSessionId, 'old');
    expect(find.text('已归档正文'), findsOneWidget);
    expect(container.read(chatProvider).bySession.containsKey('old'), isTrue);
    await _tap(tester, find.text('设置'));
    await _tap(tester, find.widgetWithText(ListTile, '数据管理'));
    await _tap(tester, find.text('清空归档'));
    expect(find.text('清空已归档对话？'), findsOneWidget);
    await _tap(tester, find.widgetWithText(TextButton, '取消'));
    expect(fake.archiveOnlyDeleteRequests, isEmpty);
    await _tap(tester, find.text('清空归档'));
    await _tap(tester, find.widgetWithText(FilledButton, '清空归档'));
    expect(fake.archiveOnlyDeleteRequests, ['old', 'restored']);
    expect(fake.deletedSessionIds, ['old']);
    expect(find.text('已清理 1 个，未清理 1 个'), findsOneWidget);
    final state = container.read(sessionsProvider);
    expect(state.sessions.map((session) => session.id), ['restored', 'active']);
    expect(state.sessions.every((session) => !session.archived), isTrue);
    expect(state.selectedSessionId, isNull);
    expect(state.draft.text, '新建草稿');
    expect(container.read(sessionScrollStoreProvider).offsetFor('old'), isNull);
    expect(drafts.containsKey('old'), isFalse);
    expect(drafts['active']!.text, '保留草稿');
    expect(drafts['restored']!.text, '恢复草稿');
    expect(container.read(chatProvider).bySession.containsKey('old'), isFalse);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '清空归档'))
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('诊断预览重新读取任务数，取消不复制，确认复制精确预览', (tester) async {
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
    final fake = FakeRuntimeState();
    await pumpWorkbench(tester, fake);
    await _tap(tester, find.text('设置'));
    await _tap(tester, find.widgetWithText(ListTile, '关于青鸾'));
    expect(find.text('状态与诊断'), findsOneWidget);
    final priorRequests = fake.diagnosticsRequests;
    fake.activeTasks = 7;
    await _tap(tester, find.text('复制脱敏诊断摘要'));
    expect(fake.diagnosticsRequests, greaterThan(priorRequests));
    final text = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(SelectableText),
    );
    final preview = tester.widget<SelectableText>(text).data!;
    expect(preview, contains('Active tasks: 7'));
    expect(preview, isNot(contains('test-token')));
    expect(preview, isNot(contains('127.0.0.1')));
    expect(preview, isNot(contains('4545')));
    expect(clipboard, isNull);
    await _tap(tester, find.widgetWithText(TextButton, '取消'));
    expect(clipboard, isNull);
    await _tap(tester, find.text('复制脱敏诊断摘要'));
    await _tap(tester, find.widgetWithText(FilledButton, '复制'));
    expect(clipboard, preview);
    expect(find.text('已复制诊断摘要'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('诊断摘要不采集任意字符串或路径，无法查询时明确未知', () {
    const connection = RuntimeConnectionState(
      phase: RuntimeConnectionPhase.error,
      endpoint: RuntimeEndpoint(
        host: 'private.example.test',
        port: 4545,
        token: 'fake-secret',
        version: '/private/token',
        piVersion: '1.8.0',
        pid: 789,
      ),
      errorMessage: 'secret raw error /home/user',
    );
    final summary = buildDiagnosticsSummary(
      connection: connection,
      platform: TargetPlatform.windows,
      diagnostics: null,
    );
    expect(summary, contains('Active tasks: unknown'));
    expect(summary, contains('Runtime: unknown'));
    expect(summary, contains('Pi: 1.8.0'));
    for (final value in [
      'private.example.test',
      '4545',
      'fake-secret',
      '/private/token',
      '789',
      'secret raw error',
      '/home/user',
    ]) {
      expect(summary, isNot(contains(value)));
    }
  });
}
