import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/select.dart';
import 'package:qingluan/features/settings/settings_screen.dart';

Future<void> captureModelSelects(
  WidgetTester tester,
  String theme,
  Future<void> Function(WidgetTester, Finder) tap,
  Future<void> Function(WidgetTester, String) capture,
) async {
  for (final size in [const Size(900, 600), const Size(1280, 800)]) {
    tester.view.physicalSize = size;
    await tester.pumpAndSettle();
    final viewport = '${size.width.toInt()}x${size.height.toInt()}';
    await capture(tester, 'client-model-selects-$viewport-$theme');
    final model = find.byType(QingluanSelect<String>).first;
    await tester.ensureVisible(model);
    await tester.pumpAndSettle();
    await tap(tester, model);
    await capture(tester, 'client-model-select-menu-$viewport-$theme');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    final search = find.widgetWithText(TextField, '搜索服务商');
    await tester.ensureVisible(search);
    await tester.enterText(search, 'openai');
    await capture(tester, 'client-provider-search-$viewport-$theme');
    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  }
}

Future<void> captureResourceSettings(
  WidgetTester tester,
  String theme,
  Future<void> Function(WidgetTester, Finder) tap,
  Future<void> Function(WidgetTester, String) capture,
) async {
  const source = 'npm:@example/review-tools@1.0.0';
  await tap(
    tester,
    find.descendant(of: find.byType(SettingsScreen), matching: find.text('扩展')),
  );
  await tap(tester, find.text(source));
  expect(find.text('review-code'), findsOneWidget);
  for (final size in [const Size(900, 600), const Size(1280, 800)]) {
    tester.view.physicalSize = size;
    await capture(
      tester,
      'client-resources-expanded-${size.width.toInt()}x${size.height.toInt()}-$theme',
    );
    await tap(tester, find.widgetWithText(FilledButton, '导入资源'));
    await capture(
      tester,
      'client-resources-local-${size.width.toInt()}x${size.height.toInt()}-$theme',
    );
    await tap(
      tester,
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(QingluanSelect<String>),
          )
          .first,
    );
    await capture(
      tester,
      'client-source-menu-${size.width.toInt()}x${size.height.toInt()}-$theme',
    );
    await tap(tester, find.widgetWithText(MenuItemButton, 'npm'));
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) => widget is TextField && widget.decoration?.labelText == '来源',
      ),
      '@example/review-tools@1.0.0',
    );
    await capture(
      tester,
      'client-resources-npm-${size.width.toInt()}x${size.height.toInt()}-$theme',
    );
    await tap(tester, find.widgetWithText(TextButton, '取消'));
  }
  await tester.ensureVisible(find.widgetWithText(TextButton, '卸载'));
  await tap(tester, find.widgetWithText(TextButton, '卸载'));
  await capture(tester, 'client-resources-remove-1280x800-$theme');
  await tap(tester, find.widgetWithText(TextButton, '取消'));
}
