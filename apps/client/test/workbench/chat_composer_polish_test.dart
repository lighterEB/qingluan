import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/composer_suggestion_panel.dart';
import 'package:qingluan/features/chat/composer_triggers.dart';
import 'package:qingluan/features/chat/launch_pad.dart';
import 'package:qingluan/features/session/session_provider.dart';

import 'workbench_test_support.dart';

void main() {
  testWidgets('完全访问只标记权限入口，不改变输入区材质', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({
        'id': 'full',
        'title': '完全访问会话',
        'status': 'idle',
        'approvalPolicy': 'full_access',
      });
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('full');
    await container.read(chatProvider.notifier).loadSession('full');
    await tester.pumpAndSettle();

    final frame = tester.widget<Container>(
      find.byKey(const Key('composer_surface_frame')),
    );
    final decoration = frame.decoration! as BoxDecoration;
    final context = tester.element(
      find.byKey(const Key('composer_surface_frame')),
    );
    expect(
      (decoration.border! as Border).top.color,
      context.surfaces.borderStrong,
    );
    final permission = tester.widget<TextButton>(
      find.byKey(const Key('composer_permission_menu')),
    );
    final warningText = permission.style!.foregroundColor!.resolve({})!;
    expect(warningText, Theme.of(context).colorScheme.onTertiaryContainer);
    final contrast =
        (context.surfaces.sheet.computeLuminance() + 0.05) /
        (warningText.computeLuminance() + 0.05);
    expect(contrast, greaterThanOrEqualTo(4.5));
    expect(find.text('完全访问'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('命令补全面板浮于输入区上方，不撑高底部 Dock', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 's1', 'title': '补全测试', 'status': 'idle'})
      ..commands.addAll(const [
        {
          'command': '/compact',
          'description': '压缩上下文',
          'source': 'builtin',
          'available': true,
        },
        {
          'command': '/name',
          'description': '重命名会话',
          'source': 'builtin',
          'available': true,
        },
      ]);
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    container.read(sessionsProvider.notifier).selectSession('s1');
    await container.read(chatProvider.notifier).loadSession('s1');
    await tester.pumpAndSettle();

    final dockFinder = find.byKey(const Key('conversation_composer_dock'));
    final beforeHeight = tester.getRect(dockFinder).height;

    final field = find.byType(TextField).last;
    await tester.tap(field);
    await tester.enterText(field, '/');
    await tester.pumpAndSettle();

    expect(find.byType(ComposerSuggestionPanel), findsOneWidget);
    expect(find.text('/compact'), findsOneWidget);
    final afterHeight = tester.getRect(dockFinder).height;
    expect(afterHeight, closeTo(beforeHeight, 1));
    expect(
      tester.getRect(find.byType(ComposerSuggestionPanel)).bottom,
      lessThanOrEqualTo(tester.getRect(dockFinder).top + 20),
    );
  });

  testWidgets('窄窗检视器不遮挡发射台引导、快捷提示与输入区', (tester) async {
    final fake = FakeRuntimeState();
    await pumpWorkbench(tester, fake, size: const Size(900, 600));
    expect(find.byType(LaunchPad), findsOneWidget);
    expect(find.text('青鸾'), findsOneWidget);

    await tester.tap(find.byTooltip('切换检视器'));
    await tester.pumpAndSettle();
    final panel = find.byKey(const Key('inspector_overlay'));
    expect(panel, findsOneWidget);
    expect(find.text('青鸾'), findsOneWidget);
    final prompt = find.text('审查变更');
    final subtitle = find.text('今天想做什么？');
    expect(
      tester.getRect(prompt).right,
      lessThanOrEqualTo(tester.getRect(panel).left),
    );
    expect(
      tester.getRect(subtitle).right,
      lessThanOrEqualTo(tester.getRect(panel).left),
    );
    expect(prompt.hitTestable(), findsOneWidget);
    await tester.tap(prompt);
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(TextField, '请审查当前工作区的变更，按风险排序并列出回归测试建议。'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('composer_primary_action')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('助手菜单含管理入口，超过 8 个模型时显示搜索过滤并过滤选项', (tester) async {
    final fake = FakeRuntimeState()
      ..extraModels.addAll([
        for (var i = 0; i < 9; i++)
          {
            'providerId': i.isEven ? 'openai' : 'anthropic',
            'modelId': 'model-$i',
            'name': 'Model $i',
            'enabled': true,
            'available': true,
            'reasoning': true,
            'thinkingLevels': ['off', 'medium', 'high'],
            'supportsImages': true,
            'contextWindow': 128000,
            'maxTokens': 16384,
          },
      ]);
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));

    await tester.tap(find.byType(ComposerAssistantTrigger));
    await tester.pumpAndSettle();
    expect(find.text('管理助手'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ComposerModelTrigger));
    await tester.pumpAndSettle();

    final search = find.byKey(const Key('composer_model_search'));
    expect(search, findsOneWidget);
    await tester.enterText(search, 'model-8');
    await tester.pumpAndSettle();
    expect(find.text('Model 8 (openai)'), findsOneWidget);
    expect(find.text('Model 0 (openai)'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('已有消息时重新加载静默刷新，不触发加载态闪烁', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({'id': 's1', 'title': '刷新会话', 'status': 'completed'})
      ..messagesBySession['s1'] = [
        {
          'id': 'u1',
          'role': 'user',
          'text': '历史提问',
          'timestamp': '2026-12-09T02:15:00Z',
        },
        {
          'id': 'a1',
          'role': 'assistant',
          'text': '历史回答',
          'timestamp': '2026-12-09T02:15:02Z',
          'stopReason': 'stop',
        },
      ];
    final container = await pumpWorkbench(tester, fake);
    container.read(sessionsProvider.notifier).selectSession('s1');
    await container.read(chatProvider.notifier).loadSession('s1');
    await tester.pumpAndSettle();

    final loadingStates = <bool>[];
    final sub = container.listen(chatProvider, (prev, next) {
      final was = prev?.forSession('s1').loading ?? false;
      final now = next.forSession('s1').loading;
      if (was != now) loadingStates.add(now);
    });
    addTearDown(sub.close);

    await container.read(chatProvider.notifier).loadSession('s1');
    await tester.pumpAndSettle();
    expect(loadingStates, isEmpty);
    expect(find.byKey(const Key('timeline_loading_indicator')), findsNothing);
    expect(find.text('历史回答', findRichText: true), findsOneWidget);
  });
}
