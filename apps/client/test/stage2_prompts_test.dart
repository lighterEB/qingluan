import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench/workbench_test_support.dart';

void main() {
  testWidgets('设置-提示词与规则页展示常驻规则、生效层预览与提示词模板', (tester) async {
    final fake = FakeRuntimeState();
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('提示词与规则'));
    await tester.pumpAndSettle();

    expect(find.text('常驻规则'), findsOneWidget);
    expect(find.text('生效层合成预览'), findsOneWidget);
    expect(find.text('全局附加提示词（APPEND_SYSTEM.md）'), findsWidgets);

    await tester.tap(find.text('提示词模板'));
    await tester.pumpAndSettle();
    expect(find.text('/review [重点]'), findsOneWidget);
    expect(find.text('新建模板'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('输入区 / 补全展示提示词模板并支持回填命令', (tester) async {
    final fake = FakeRuntimeState()
      ..commands.add({
        'name': 'review',
        'command': '/review',
        'description': '代码变更审查',
        'source': 'prompt',
        'scope': 'user',
        'argHint': '[重点]',
        'available': true,
      });
    await pumpWorkbench(tester, fake, size: const Size(1280, 800));

    final field = find.byType(TextField).last;
    await tester.tap(field);
    await tester.enterText(field, '/rev');
    await tester.pumpAndSettle();

    expect(find.text('/review'), findsOneWidget);
    expect(find.text('模板'), findsOneWidget);
    await tester.tap(find.text('/review'));
    await tester.pumpAndSettle();

    final controller = tester.widget<TextField>(field).controller;
    expect(controller?.text, '/review ');
    expect(tester.takeException(), isNull);
  });
}
