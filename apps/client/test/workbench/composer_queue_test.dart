import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/chat_detail_merge.dart';
import 'package:qingluan/features/chat/chat_event_reducer.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/composer_submit.dart';
import 'package:qingluan/features/chat/session_queue.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

Finder get _composer => find.byType(TextField).last;
Finder get _primary => find.byKey(const Key('composer_primary_action'));
Finder get _panel => find.byKey(const Key('composer_queue_panel'));

Map<String, dynamic> _session(String id, String status) => {
  'id': id,
  'title': id,
  'status': status,
};

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await _settle(tester);
}

void main() {
  test('detail snapshots do not overwrite newer native queue events', () {
    const initial = SessionChatState(
      queue: SessionQueueSnapshot(steering: ['引导']),
    );
    final updated = reduceChatSessionEvent(initial, {
      'type': 'session.queue',
      'queue': {
        'steering': [],
        'followUp': ['下一问'],
        'returned': [],
      },
    });
    final merged = mergeSessionDetailState(
      {
        'messages': [],
        'queue': {
          'steering': ['引导'],
          'followUp': [],
          'returned': [],
        },
      },
      session: SessionSummary.fromJson(_session('run', 'running')),
      existing: updated,
      queueAtRequest: initial.queue,
    );
    expect(merged.queue.steering, isEmpty);
    expect(merged.queue.followUp, ['下一问']);
    expect(merged.messages, isEmpty);
    final fresh = mergeSessionDetailState(
      {
        'messages': [],
        'queue': {
          'steering': [],
          'followUp': [],
          'returned': ['恢复'],
        },
      },
      session: SessionSummary.fromJson(_session('run', 'stopped')),
      existing: merged,
      queueAtRequest: merged.queue,
    );
    expect(fresh.queue.returned, ['恢复']);
  });

  test('queue input must be explicit plain text in an active execution', () {
    bool allowed(DraftState draft, String status, {bool connected = true}) =>
        canQueueComposerInput(
          canEdit: true,
          connected: connected,
          session: SessionSummary.fromJson(_session('run', status)),
          input: draft,
        );
    expect(allowed(DraftState(text: '引导'), 'running'), isTrue);
    expect(allowed(DraftState(text: '引导'), 'waiting_approval'), isTrue);
    expect(allowed(DraftState(text: '引导'), 'stopping'), isFalse);
    expect(allowed(DraftState(text: '引导'), 'completed'), isFalse);
    expect(
      allowed(DraftState(text: '引导'), 'running', connected: false),
      isFalse,
    );
    expect(allowed(DraftState(text: ' /skill:foo'), 'running'), isFalse);
    expect(
      allowed(DraftState(text: '引导', fileRefs: ['a.txt']), 'running'),
      isFalse,
    );
  });

  test('旧偏好默认先选择，显式后续消息偏好可以保存', () {
    final previous = AppearanceSettings.fromJson({'compactMode': true});
    expect(previous.followUpBehavior, FollowUpBehavior.choose);
    final changed = AppearanceSettings.fromJson(
      previous
          .copyWith(
            followUpBehavior: FollowUpBehavior.queue,
            modifiedEnter: true,
          )
          .toJson(),
    );
    expect(changed.followUpBehavior, FollowUpBehavior.queue);
    expect(changed.modifiedEnter, isTrue);
    expect(changed.compactMode, isTrue);
  });

  testWidgets('直接引导和排队只影响之后发送的文本，待选内容可在结束后取回', (tester) async {
    final fake = FakeRuntimeState()..sessions.add(_session('run', 'running'));
    final container = await pumpWorkbench(tester, fake);
    final sessions = container.read(sessionsProvider.notifier);
    sessions.selectSession('run');
    await container.read(chatProvider.notifier).loadSession('run');
    await _settle(tester);
    for (final mode in FollowUpBehavior.values) {
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(followUpBehavior: mode));
      await tester.enterText(_composer, mode.name);
      await _settle(tester);
      await _tap(tester, _primary);
    }
    expect(fake.queueRequests.map((item) => item['mode']), [
      'steer',
      'followUp',
    ]);
    expect(fake.stopCount, 0);
    sessions.applyStatusEvent(
      sessionId: 'run',
      status: SessionRunStatus.completed,
    );
    await _settle(tester);
    await tester.enterText(_composer, '新草稿');
    await _tap(tester, find.byTooltip('放回草稿'));
    expect(
      tester.widget<TextField>(_composer).controller!.text,
      'choose\n\n新草稿',
    );
  });

  testWidgets('相同内容可分别选择，切换会话后不会混入另一份草稿', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.addAll([
        _session('a', 'waiting_approval'),
        _session('b', 'completed'),
      ]);
    final container = await pumpWorkbench(tester, fake);
    final sessions = container.read(sessionsProvider.notifier);
    sessions.selectSession('a');
    await _settle(tester);
    for (var i = 0; i < 2; i++) {
      await tester.enterText(_composer, '同一条');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _settle(tester);
    }
    expect(find.text('待选择'), findsNWidgets(2));
    await _tap(tester, find.text('引导').first);
    expect(find.text('待选择'), findsOneWidget);
    sessions.selectSession('b');
    await _settle(tester);
    expect(find.text('待选择'), findsNothing);
    sessions.selectSession('a');
    await _settle(tester);
    await _tap(tester, find.byTooltip('放回草稿'));
    expect(tester.widget<TextField>(_composer).controller!.text, '同一条');
    expect(fake.queueRequests.single['sessionId'], 'a');
  });

  testWidgets(
    'busy composer separates steering and follow-up, retains failed drafts and retrieves stopped queue',
    (tester) async {
      final fake = FakeRuntimeState()
        ..sessions.addAll([
          _session('run', 'running'),
          _session('other', 'completed'),
        ]);
      final container = await pumpWorkbench(
        tester,
        fake,
        size: const Size(900, 600),
      );
      final sessions = container.read(sessionsProvider.notifier);
      final chat = container.read(chatProvider.notifier);
      final runtime = container.read(runtimeControllerProvider.notifier);
      Future<void> emitQueue() async {
        runtime.emitEventForTest({
          'type': 'session.queue',
          'sessionId': 'run',
          'queue': fake.queueFor('run'),
        });
        await _settle(tester);
      }

      sessions.selectSession('run');
      await chat.loadSession('run');
      await _settle(tester);
      expect(find.byTooltip('停止执行'), findsOneWidget);
      await tester.enterText(_composer, '引导内容');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _settle(tester);
      expect(fake.queueRequests, isEmpty);
      expect(fake.stopCount, 0);
      expect(fake.messageCount, 0);
      await _tap(tester, find.text('引导'));
      expect(fake.queueRequests.single, {
        'sessionId': 'run',
        'text': '引导内容',
        'mode': 'steer',
      });
      expect(tester.widget<TextField>(_composer).controller!.text, isEmpty);
      await emitQueue();
      expect(_panel, findsOneWidget);
      expect(find.text('引导 1 条'), findsOneWidget);
      expect(container.read(chatProvider).forSession('run').messages, isEmpty);
      await tester.enterText(_composer, '后续内容');
      await _settle(tester);
      fake.rejectQueue = true;
      await _tap(tester, _primary);
      await _tap(tester, find.text('排队'));
      expect(find.text('后续内容'), findsOneWidget);
      expect(find.text('待选择'), findsOneWidget);
      fake.rejectQueue = false;
      await _tap(tester, find.text('排队'));
      expect(fake.queueRequests.last['mode'], 'followUp');
      await emitQueue();
      expect(find.text('引导 1 条 · 排队 1 条'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('composer_queue_expand')));
      expect(find.text('引导 · 引导内容'), findsOneWidget);
      expect(find.text('排队 · 后续内容'), findsOneWidget);
      await tester.enterText(_composer, '尚未提交的草稿');
      await _settle(tester);
      await _tap(tester, find.byKey(const Key('composer_stop_with_draft')));
      expect(fake.stopCount, 1);
      fake.sessions.first['status'] = 'stopped';
      await emitQueue();
      runtime.emitEventForTest({
        'type': 'session.status',
        'sessionId': 'run',
        'status': 'stopped',
      });
      await tester.pumpAndSettle();
      expect(find.text('待取回 2 条'), findsOneWidget);
      sessions.selectSession('other');
      await chat.loadSession('other');
      await tester.pumpAndSettle();
      expect(_panel, findsNothing);
      await tester.enterText(_composer, '另一会话草稿');
      sessions.selectSession('run');
      await chat.loadSession('run');
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_composer).controller!.text, '尚未提交的草稿');
      await _tap(tester, find.byKey(const Key('composer_queue_retrieve')));
      await emitQueue();
      expect(_panel, findsNothing);
      expect(
        tester.widget<TextField>(_composer).controller!.text,
        '引导内容\n\n后续内容\n\n尚未提交的草稿',
      );
      expect(fake.messageCount, 0);
      sessions.selectSession('other');
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_composer).controller!.text, '另一会话草稿');
      expect(tester.takeException(), isNull);
    },
  );
}
