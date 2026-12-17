import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench/workbench_test_support.dart';

void main() {
  testWidgets('设置-MCP 服务页展示服务卡片、暴露策略标签与 Codemode 设置', (tester) async {
    final fake = FakeRuntimeState();
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MCP 服务'));
    await tester.pumpAndSettle();

    expect(find.text('Codemode 与工具检索'), findsOneWidget);
    // 选中服务同时显示在卡片网格与右侧常驻详情抽屉
    expect(find.text('github'), findsWidgets);
    expect(find.text('stdio · codemode'), findsOneWidget);
    expect(find.text('导入 JSON'), findsOneWidget);
    expect(find.text('添加服务'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('设置-技能管理页展示独立技能入口与新建技能按钮', (tester) async {
    final fake = FakeRuntimeState();
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('技能管理'));
    await tester.pumpAndSettle();

    expect(find.text('新建技能'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
