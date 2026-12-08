import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/features/chat/composer_triggers.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/session/session_provider.dart';
import 'package:qingluan/features/settings/assistants_provider.dart';

import 'workbench_test_support.dart';

FakeRuntimeState _fixture() => FakeRuntimeState()
  ..assistants.add({
    'id': 'research',
    'name': '研究助手',
    'modelProvider': 'openai',
    'modelId': 'research-model',
    'thinkingLevel': 'low',
  })
  ..extraModels.add({
    'providerId': 'openai',
    'modelId': 'research-model',
    'name': 'Research Model',
    'available': true,
    'enabled': true,
    'reasoning': true,
    'thinkingLevels': ['off', 'low', 'medium', 'high'],
    'contextWindow': 8192,
    'maxTokens': 1024,
  });

Future<void> _choose(WidgetTester tester, Finder menu, String label) async {
  await tester.tap(menu);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(MenuItemButton, label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('切换正式会话助手保留草稿，继承模型且不发送隐式覆盖', (tester) async {
    final fake = _fixture();
    final container = await pumpWorkbench(tester, fake);
    final assistant = find.byType(ComposerAssistantTrigger);
    final model = find.byType(ComposerModelTrigger);
    await tester.enterText(find.byType(TextField).last, '首轮问题');
    await tester.pump();
    await tester.tap(find.byTooltip('发送'));
    await tester.pumpAndSettle();
    expect(fake.submitCount, 1);
    expect(fake.lastSubmitBody!.containsKey('thinkingLevel'), isFalse);
    final id = fake.sessions.single['id'];
    await tester.enterText(find.byType(TextField).last, '尚未发送的草稿');
    await tester.pump();
    await _choose(tester, assistant, '研究助手');
    expect(fake.sessionAssistantPatchCount, 1);
    expect(container.read(sessionsProvider).selectedSession?.id, id);
    expect(
      container.read(sessionsProvider).selectedSession?.assistantId,
      'research',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller!.text,
      '尚未发送的草稿',
    );
    expect(
      tester.widget<ComposerModelTrigger>(model).active?.modelId,
      'research-model',
    );
    expect(
      tester
          .widget<ComposerThinkingTrigger>(find.byType(ComposerThinkingTrigger))
          .currentLevel,
      'low',
    );
    await tester.tap(find.byTooltip('发送'));
    await tester.pumpAndSettle();
    expect(fake.messageCount, 1);
    expect(fake.lastMessageBody?['text'], '尚未发送的草稿');
    for (final key in ['modelProvider', 'modelId', 'thinkingLevel']) {
      expect(fake.lastMessageBody!.containsKey(key), isTrue);
      expect(fake.lastMessageBody![key], isNull);
    }
    expect(fake.sessions.single['id'], id);
    expect(tester.takeException(), isNull);
  });

  testWidgets('显式选择跨助手保留，可恢复继承且忙碌时禁止切换', (tester) async {
    final fake = _fixture();
    final container = await pumpWorkbench(
      tester,
      fake,
      size: const Size(900, 600),
    );
    final assistant = find.byType(ComposerAssistantTrigger);
    final model = find.byType(ComposerModelTrigger);
    await _choose(tester, assistant, '研究助手');
    await _choose(tester, model, 'GPT-4o mini (openai)');
    await _choose(tester, assistant, '默认助手');
    await _choose(tester, assistant, '研究助手');
    expect(
      tester.widget<ComposerModelTrigger>(model).active?.modelId,
      'gpt-4o-mini',
    );
    await _choose(tester, model, '跟随助手默认');
    expect(
      tester.widget<ComposerModelTrigger>(model).active?.modelId,
      'research-model',
    );
    await tester.enterText(find.byType(TextField).last, '测试运行');
    await tester.pump();
    await tester.tap(find.byTooltip('发送'));
    await tester.pumpAndSettle();
    expect(fake.lastSubmitBody!['assistantId'], 'research');
    expect(fake.lastSubmitBody!.containsKey('modelId'), isFalse);
    container
        .read(sessionsProvider.notifier)
        .applyStatusEvent(
          sessionId: 'sess-1',
          status: SessionRunStatus.waitingApproval,
        );
    await tester.pump();
    expect(tester.widget<ComposerAssistantTrigger>(assistant).enabled, isFalse);
    expect(fake.sessionAssistantPatchCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('助手切换失败不丢草稿，配置更新改变继承模型', (tester) async {
    final fake = _fixture();
    final container = await pumpWorkbench(tester, fake);
    final assistant = find.byType(ComposerAssistantTrigger);
    final model = find.byType(ComposerModelTrigger);
    await _choose(tester, assistant, '研究助手');
    await tester.enterText(find.byType(TextField).last, 'first');
    await tester.pump();
    await tester.tap(find.byTooltip('发送'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '保留文本');
    fake.rejectAssistantPatch = true;
    await _choose(tester, assistant, '默认助手');
    expect(
      container.read(sessionsProvider).selectedSession?.assistantId,
      'research',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller!.text,
      '保留文本',
    );
    fake.assistants.last['modelId'] = 'gpt-4o-mini';
    await container.read(assistantsProvider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(
      tester.widget<ComposerModelTrigger>(model).active?.modelId,
      'gpt-4o-mini',
    );
    expect(tester.takeException(), isNull);
  });
}
