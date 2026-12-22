import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> captureDataAndDiagnostics(
  WidgetTester tester,
  String theme,
  Future<void> Function(WidgetTester, String) capture,
) async {
  Future<void> tap(Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  for (final size in [const Size(900, 600), const Size(1280, 800)]) {
    tester.view.physicalSize = size;
    await tester.pumpAndSettle();
    final viewport = '${size.width.toInt()}x${size.height.toInt()}';
    await tap(find.widgetWithText(ListTile, '数据管理'));
    await capture(tester, 'client-data-$viewport-$theme');
    await tap(find.text('查看归档'));
    await capture(tester, 'client-data-archive-$viewport-$theme');
    await tap(find.widgetWithText(TextButton, '取消'));
    await tap(find.text('清空归档'));
    await capture(tester, 'client-data-confirm-$viewport-$theme');
    await tap(find.widgetWithText(TextButton, '取消'));
    await tap(find.widgetWithText(ListTile, '关于青鸾'));
    await tap(find.text('状态与诊断'));
    await capture(tester, 'client-diagnostics-$viewport-$theme');
    await tap(find.text('复制脱敏诊断摘要'));
    await capture(tester, 'client-diagnostics-summary-$viewport-$theme');
    await tap(find.widgetWithText(TextButton, '取消'));
  }
}
