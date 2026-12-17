import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench/workbench_test_support.dart';

void main() {
  testWidgets('检视器协作页签展示协作流水线与子代理运行卡片', (tester) async {
    final fake = FakeRuntimeState()
      ..sessions.add({
        'id': 'sess-ws',
        'title': '工作区任务',
        'workspaceId': 'ws-1',
        'status': 'completed',
      });
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));

    await tester.tap(find.text('工作区任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('切换检视器'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('协作'));
    await tester.pumpAndSettle();

    expect(find.text('协作流水线'), findsOneWidget);
    expect(find.text('规划 → 实现 → 评审 (3)'), findsOneWidget);
    expect(find.text('代码评审'), findsOneWidget);
    expect(find.text('未发现高危风险。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('助手编辑弹窗展示主对话与子代理委派开关', (tester) async {
    final fake = FakeRuntimeState();
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('助手'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建助手'));
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text('可作为主对话助手')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('允许被主代理委派为子代理')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
