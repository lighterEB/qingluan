import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench/workbench_test_support.dart';

void main() {
  testWidgets('从模型进入管理服务商，返回前保护密钥，确认放弃后不恢复输入', (tester) async {
    await pumpWorkbench(tester, FakeRuntimeState());
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('设置');
    await tap('模型');
    await tap('管理服务商');
    await tap('更换密钥');
    final field = find.widgetWithText(TextField, 'API Key');
    await tester.enterText(field, 'unsaved-fixture');
    await tap('返回模型列表');
    await tap('取消');
    expect(tester.widget<TextField>(field).controller!.text, 'unsaved-fixture');
    await tap('返回模型列表');
    await tap('放弃');
    await tap('管理服务商');
    await tap('更换密钥');
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
  });

  testWidgets('切换设置分类和返回工作台都需确认放弃未保存密钥', (tester) async {
    await pumpWorkbench(tester, FakeRuntimeState(), size: const Size(900, 600));
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('模型服务商'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OpenAI'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'API Key');
    await tester.tap(find.text('更换密钥'));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'test-unsaved-input');

    await tester.tap(find.text('查看模型'));
    await tester.pumpAndSettle();
    expect(find.text('放弃未保存的修改？'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '取消'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(field).controller!.text,
      'test-unsaved-input',
    );

    await tester.tap(find.text('返回应用'));
    await tester.pumpAndSettle();
    expect(find.text('放弃未保存的修改？'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '放弃'));
    await tester.pumpAndSettle();
    expect(find.text('今天想做什么？'), findsOneWidget);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('模型服务商'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OpenAI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('更换密钥'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
  });
}
