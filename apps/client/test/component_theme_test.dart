import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/alert_dialog.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/app/tokens.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('弹窗与下拉菜单继承统一组件主题 ($brightness)', (tester) async {
      final theme = buildQingluanTheme(brightness);
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => QingluanAlertDialog(
                      title: const Text('配置模型'),
                      content: SizedBox(
                        width: 280,
                        child: DropdownMenu<String>(
                          selectOnly: true,
                          expandedInsets: EdgeInsets.zero,
                          initialSelection: 'default',
                          dropdownMenuEntries: const [
                            DropdownMenuEntry(value: 'default', label: '默认'),
                            DropdownMenuEntry(
                              value: 'disabled',
                              label: '不可用',
                              enabled: false,
                            ),
                            DropdownMenuEntry(value: 'custom', label: '自定义'),
                          ],
                          onSelected: (value) => selected = value,
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('完成'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('打开'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      final context = tester.element(dialog);
      final surfaces = context.surfaces;
      final dialogTheme = DialogTheme.of(context);
      expect(dialogTheme.backgroundColor, surfaces.raised);
      expect(
        (dialogTheme.shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(QingluanRadius.lg),
      );
      expect(
        tester.widget<AlertDialog>(dialog).titlePadding,
        const EdgeInsets.fromLTRB(18, QingluanSpacing.lg, 18, 0),
      );
      await tester.tap(find.byType(DropdownMenu<String>));
      await tester.pumpAndSettle();
      expect(find.text('不可用'), findsOneWidget);
      await tester.tap(find.text('不可用'));
      await tester.pumpAndSettle();
      expect(selected, isNull);
      await tester.tap(find.text('自定义'));
      await tester.pumpAndSettle();
      expect(selected, 'custom');
      expect(
        MenuTheme.of(context).style?.backgroundColor?.resolve({}),
        surfaces.raised,
      );
      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
