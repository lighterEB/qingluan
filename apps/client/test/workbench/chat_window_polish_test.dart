import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/chat_delta_buffer.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/message_timestamp.dart';
import 'package:qingluan/features/chat/timeline_smooth_scroll.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/session/sidebar.dart';

import 'workbench_test_support.dart';

Map<String, dynamic> _msg(
  String id,
  String role,
  String text, {
  String timestamp = '2026-12-09T02:15:00Z',
  String? thinking,
  String? assistantName,
  String? modelId,
  String? thinkingLevel,
  int? durationMs,
  Map<String, dynamic>? usage,
  List<Map<String, dynamic>> toolCalls = const [],
}) => {
  'id': id,
  'role': role,
  'text': text,
  'timestamp': timestamp,
  'thinking': ?thinking,
  'assistantName': ?assistantName,
  'modelId': ?modelId,
  'thinkingLevel': ?thinkingLevel,
  'durationMs': ?durationMs,
  'usage': ?usage,
  'stopReason': role == 'assistant' ? 'stop' : null,
  'toolCalls': toolCalls,
};

void main() {
  test('formatMessageTimestamp 覆盖当日、同年、跨年与空值', () {
    final now = DateTime(2026, 12, 9, 15, 30);
    final sameDay = DateTime(2026, 12, 9, 9, 5, 4).toUtc().toIso8601String();
    final sameYear = DateTime(2026, 10, 3, 8, 7, 6).toUtc().toIso8601String();
    final prevYear = DateTime(2025, 11, 1, 20, 4, 9).toUtc().toIso8601String();
    expect(formatMessageTimestamp(sameDay, now: now)?.label, '09:05');
    expect(formatMessageTimestamp(sameYear, now: now)?.label, '10-03 08:07');
    expect(
      formatMessageTimestamp(prevYear, now: now)?.label,
      '2025-11-01 20:04',
    );
    expect(formatMessageTimestamp('', now: now), isNull);
    expect(formatMessageTimestamp('not-a-date', now: now), isNull);
    expect(formatDurationMs(420), '420ms');
    expect(formatDurationMs(1420), '1.4s');
    expect(formatDurationMs(65400), '1m 5s');
  });

  test('ChatDeltaBuffer 首包即时输出、窗口内高频合批，flush 立即清空', () async {
    final batches = <List<CoalescedDelta>>[];
    final buffer = ChatDeltaBuffer(
      onFlush: batches.add,
      interval: const Duration(milliseconds: 24),
    );
    buffer.add(sessionId: 's1', messageId: 'm1', kind: 'text', delta: '你');
    expect(batches.length, 1);
    expect(batches.single.single.delta, '你');

    buffer.add(sessionId: 's1', messageId: 'm1', kind: 'text', delta: '好');
    buffer.add(sessionId: 's1', messageId: 'm1', kind: 'text', delta: '，青鸾');
    expect(batches.length, 1);

    buffer.flush();
    expect(batches.length, 2);
    expect(batches[1].single.delta, '好，青鸾');

    buffer.add(sessionId: 's1', messageId: 'm1', kind: 'text', delta: '！');
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(batches.length, 3);
    expect(batches[2].single.delta, '！');
    buffer.dispose();
  });

  testWidgets('桌面离散滚轮线性平滑滚动且可被反向打断，精密小步幅与减少动效直通', (tester) async {
    final wheelEvents = <double>[];
    final scroll = LinearWheelScrollController(onWheelDelta: wheelEvents.add);
    addTearDown(scroll.dispose);

    Widget buildHost({bool disableAnimations = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: ListView.builder(
            controller: scroll,
            itemExtent: 80,
            itemCount: 40,
            itemBuilder: (_, i) => Text('row-$i'),
          ),
        ),
      ),
    );

    await tester.pumpWidget(buildHost());
    final center = tester.getCenter(find.byType(ListView));
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final mid = scroll.offset;
    expect(wheelEvents, [120.0]);
    expect(mid, greaterThan(0));
    expect(mid, lessThan(120));
    await tester.pump(const Duration(milliseconds: 140));
    expect(scroll.offset, closeTo(120, 1));

    // 反向滚轮立即反转目标而不继续往下滑
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, -120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(scroll.offset, lessThan(120));

    // 小步幅精密触控板直接跳转，不开启平滑动画
    final beforePrecision = scroll.offset;
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, 6)),
    );
    await tester.pump();
    expect(scroll.offset, closeTo(beforePrecision + 6, 0.1));

    // 减少动效时离散滚轮也直通
    await tester.pumpWidget(buildHost(disableAnimations: true));
    final beforeReduced = scroll.offset;
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, 100)),
    );
    await tester.pump();
    expect(scroll.offset, closeTo(beforeReduced + 100, 0.1));
  });

  testWidgets('终态切换会话归位空闲、新版本重新提醒、活跃态不变且历史保留', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.addAll([
        {'id': 'done', 'title': '已完成任务', 'status': 'completed'},
        {'id': 'fail', 'title': '失败任务', 'status': 'failed'},
        {'id': 'busy', 'title': '执行中任务', 'status': 'running'},
      ])
      ..messagesBySession['done'] = [
        _msg('u1', 'user', '检查代码'),
        _msg('a1', 'assistant', '检查已完成'),
      ]
      ..messagesBySession['fail'] = [
        _msg('u2', 'user', '构建项目'),
        {
          'id': 'a2',
          'role': 'assistant',
          'text': '',
          'timestamp': '2026-12-09T02:15:00Z',
          'stopReason': 'error',
          'errorMessage': '网络超时',
          'toolCalls': <Map<String, dynamic>>[],
        },
      ];
    final container = await pumpWorkbench(tester, fake);
    final sessions = container.read(sessionsProvider.notifier);

    // 滚动状态写入 SessionScrollStore 不触发 sessionsProvider 通知
    var notifications = 0;
    final sub = container.listen(sessionsProvider, (_, _) => notifications++);
    addTearDown(sub.close);
    container
        .read(sessionScrollStoreProvider)
        .save('done', 240, anchor: (messageId: 'u1', offset: 12));
    expect(notifications, 0);

    // 未查看的后台终态：completed 与 failed 保留提示
    expect(
      container
          .read(sessionsProvider)
          .sessions
          .firstWhere((s) => s.id == 'done')
          .status,
      SessionRunStatus.completed,
    );

    // 选中 done 查看期间先保留「已完成」
    sessions.selectSession('done');
    await container.read(chatProvider.notifier).loadSession('done');
    await tester.pumpAndSettle();
    expect(find.text('已完成'), findsWidgets);

    // 离开切换到 fail 后，done 归位 idle；刷新列表不复活旧终态
    sessions.selectSession('fail');
    await container.read(chatProvider.notifier).loadSession('fail');
    await tester.pumpAndSettle();
    expect(
      container
          .read(sessionsProvider)
          .sessions
          .firstWhere((s) => s.id == 'done')
          .status,
      SessionRunStatus.idle,
    );
    await sessions.refresh();
    await tester.pumpAndSettle();
    expect(
      container
          .read(sessionsProvider)
          .sessions
          .firstWhere((s) => s.id == 'done')
          .status,
      SessionRunStatus.idle,
    );

    // 离开 fail 到新建草稿，fail 也归位 idle，切回 fail 仍保留错误横幅，且顶栏不显示 idle 芯片
    sessions.startNewDraft();
    await tester.pumpAndSettle();
    expect(
      container
          .read(sessionsProvider)
          .sessions
          .firstWhere((s) => s.id == 'fail')
          .status,
      SessionRunStatus.idle,
    );
    sessions.selectSession('fail');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('message_error_banner')), findsOneWidget);
    expect(find.text('空闲'), findsNothing);

    // done 再次进入 running -> 再次 completed 后重新提示「已完成」
    final runtime = container.read(runtimeControllerProvider.notifier);
    runtime.emitEventForTest({
      'type': 'session.status',
      'sessionId': 'done',
      'status': 'running',
    });
    runtime.emitEventForTest({
      'type': 'session.status',
      'sessionId': 'done',
      'status': 'completed',
    });
    await tester.pumpAndSettle();
    expect(
      container
          .read(sessionsProvider)
          .sessions
          .firstWhere((s) => s.id == 'done')
          .status,
      SessionRunStatus.completed,
    );

    // running 切换会话绝不归位
    sessions.selectSession('busy');
    await tester.pump(const Duration(milliseconds: 200));
    sessions.selectSession('done');
    await tester.pumpAndSettle();
    expect(
      container
          .read(sessionsProvider)
          .sessions
          .firstWhere((s) => s.id == 'busy')
          .status,
      SessionRunStatus.running,
    );
    expect(
      find.descendant(
        of: find.byType(WorkbenchSidebar),
        matching: find.byTooltip('执行中'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('时间戳、就地复制反馈、思考工具层级与真实过程阶段展示', (tester) async {
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final fake = FakeRuntimeState()
      ..sessions.addAll([
        {
          'id': 'meta',
          'title': '详情会话',
          'status': 'completed',
          'modelId': 'gpt-5',
        },
        {
          'id': 'live',
          'title': '实时会话',
          'status': 'running',
          'modelId': 'gpt-5',
        },
      ])
      ..messagesBySession['meta'] = [
        _msg('u1', 'user', '解释一下架构'),
        _msg(
          'a1',
          'assistant',
          '中间说明',
          assistantName: '默认助手',
          modelId: 'gpt-5',
        ),
        _msg(
          'a2',
          'assistant',
          '最终答复\n\n```dart\nvoid main() {}\n```',
          assistantName: '默认助手',
          modelId: 'gpt-5',
          thinkingLevel: 'high',
          durationMs: 1420,
          usage: {
            'input': 100,
            'output': 50,
            'cacheRead': 20,
            'cacheWrite': 0,
            'totalTokens': 170,
          },
          toolCalls: [
            {
              'id': 'tc1',
              'name': 'read',
              'status': 'completed',
              'isError': false,
              'durationMs': 310,
              'input': {'path': 'README.md'},
              'output': 'hello',
            },
          ],
        ),
      ]
      ..messagesBySession['live'] = [_msg('ul', 'user', '分析仓库')];

    final container = await pumpWorkbench(tester, fake);
    final sessions = container.read(sessionsProvider.notifier);
    final chat = container.read(chatProvider.notifier);

    sessions.selectSession('meta');
    await chat.loadSession('meta');
    await tester.pumpAndSettle();

    // 用户气泡下方与助手末段均展示时间戳，且多段助手只显示 1 条元信息行
    expect(find.byKey(const Key('message_timestamp')), findsOneWidget);
    expect(find.byKey(const Key('assistant_meta_line')), findsOneWidget);
    expect(find.textContaining('1.4s'), findsOneWidget);

    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      await container
          .read(appearanceProvider.notifier)
          .update(AppearanceSettings(themeMode: mode));
      await tester.pumpAndSettle();
      for (final key in ['message_timestamp', 'assistant_meta_line']) {
        final finder = find.byKey(Key(key));
        final foreground = tester.widget<Text>(finder).style!.color!;
        final background = tester.element(finder).surfaces.sheet;
        final a = foreground.computeLuminance();
        final b = background.computeLuminance();
        final contrast = a > b
            ? (a + 0.05) / (b + 0.05)
            : (b + 0.05) / (a + 0.05);
        expect(contrast, greaterThanOrEqualTo(4.5));
        expect(
          find.ancestor(of: finder, matching: find.byType(AnimatedOpacity)),
          findsNothing,
        );
      }
    }

    // 展开工具过程可看到真实工具耗时
    await tester.tap(find.byKey(const Key('assistant_turn_toggle')));
    await tester.pumpAndSettle();
    final readTool = find.text('读取文件');
    await tester.tap(readTool);
    await tester.pumpAndSettle();
    expect(find.textContaining('310ms'), findsOneWidget);
    await tester.tap(readTool);
    await tester.pumpAndSettle();

    // 点击用户复制按钮：就地切对勾 + tooltip 变已复制，无 SnackBar，1.5s 后恢复
    final copyButtons = find.byTooltip('复制');
    expect(copyButtons, findsNWidgets(2));
    await tester.tap(copyButtons.first);
    await tester.pump();
    expect(copiedText, '解释一下架构');
    expect(find.byTooltip('已复制'), findsOneWidget);
    expect(find.byIcon(LucideIcons.check), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.byTooltip('已复制'), findsNothing);

    // 实时会话驱动 TurnActivityBar 展示真实阶段文案
    sessions.selectSession('live');
    await chat.loadSession('live');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('turn_activity_bar')), findsOneWidget);
    final bar = find.byKey(const Key('turn_activity_bar'));
    expect(
      find.descendant(of: bar, matching: find.text('执行中')),
      findsOneWidget,
    );
    expect(find.text('正在请求模型…'), findsNothing);

    final runtime = container.read(runtimeControllerProvider.notifier);
    runtime.emitEventForTest({
      'type': 'session.activity',
      'sessionId': 'live',
      'phase': 'requesting',
    });
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('正在请求模型…'), findsOneWidget);
    runtime.emitEventForTest({
      'type': 'session.activity',
      'sessionId': 'live',
      'phase': 'thinking',
      'modelId': 'gpt-5',
      'thinkingLevel': 'high',
    });
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('正在思考…'), findsOneWidget);
    expect(find.text('gpt-5 · 深度思考'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));

    runtime.emitEventForTest({
      'type': 'session.activity',
      'sessionId': 'live',
      'phase': 'preparing_tool',
      'toolName': 'read_file',
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    double phaseOffset(String label) => tester
        .widget<FractionalTranslation>(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byType(FractionalTranslation),
              )
              .first,
        )
        .translation
        .dy;
    expect(phaseOffset('正在思考…'), greaterThanOrEqualTo(0));
    expect(phaseOffset('正在准备调用 read_file…'), lessThan(0));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('正在思考…'), findsNothing);
    expect(find.text('正在准备调用 read_file…'), findsOneWidget);

    tester.view.physicalSize = const Size(1080, 768);
    sessions.setInspectorOpen(true);
    const longModel =
        'custom-provider/very-long-model-identifier-with-version-and-capabilities-2026-12-10';
    runtime.emitEventForTest({
      'type': 'session.activity',
      'sessionId': 'live',
      'phase': 'thinking',
      'modelId': longModel,
    });
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('正在思考…'), findsOneWidget);
    expect(find.byTooltip(longModel), findsNothing);
    expect(bar, findsOneWidget);
    expect(tester.takeException(), isNull);
    // 无思考无工具的助手轮次不渲染空执行过程行
    fake.sessions.add({'id': 'plain', 'title': '纯文本会话', 'status': 'completed'});
    fake.messagesBySession['plain'] = [
      _msg('up', 'user', '你好'),
      _msg('ap', 'assistant', '你好，有什么可以帮你？'),
    ];
    await sessions.refresh();
    sessions.selectSession('plain');
    await chat.loadSession('plain');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('assistant_turn_toggle')), findsNothing);
  });
}
