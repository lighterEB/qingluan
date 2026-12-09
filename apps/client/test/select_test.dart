import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/select.dart';
import 'package:qingluan/app/theme.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('受控选择器刷新、取消、焦点与密度 ($brightness)', (tester) async {
      final choices = <String?>[];
      String? value = 'model';
      String modelName = '不可用模型';
      bool available = false;
      bool enabled = true;
      double scale = 1;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildQingluanTheme(brightness),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 260,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    update = setState;
                    return MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(scale)),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          QingluanSelect<String?>(
                            value: value,
                            label: '默认模型',
                            enabled: enabled,
                            options: [
                              const QingluanSelectOption(
                                value: null,
                                label: '跟随默认',
                              ),
                              QingluanSelectOption(
                                value: 'model',
                                label: modelName,
                                enabled: available,
                              ),
                              const QingluanSelectOption(
                                value: 'long',
                                label: 'A very long model name that must stay inside the available menu width on desktop',
                              ),
                              const QingluanSelectOption(
                                value: 'disabled',
                                label: '禁用项',
                                enabled: false,
                              ),
                            ],
                            onChanged: (next) {
                              choices.add(next);
                              setState(() => value = next);
                            },
                          ),
                          const SizedBox(height: 8),
                          const TextField(
                            decoration: InputDecoration(labelText: '名称'),
                          ),
                          const SizedBox(height: 8),
                          DropdownMenu<String>(
                            width: 260,
                            inputDecorationTheme: Theme.of(context)
                                .dropdownMenuTheme
                                .inputDecorationTheme,
                            enableFilter: true,
                            initialSelection: 'all',
                            label: const Text('搜索'),
                            dropdownMenuEntries: const [
                              DropdownMenuEntry(value: 'all', label: '全部'),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final select = find.byType(QingluanSelect<String?>);
      final button = find.descendant(
        of: select,
        matching: find.byType(TextButton),
      );
      final input = find.widgetWithText(TextField, '名称');
      final search = find.byType(DropdownMenu<String>);
      Finder selectedText(String text) =>
          find.descendant(of: select, matching: find.text(text));
      Finder option(String text) => find.widgetWithText(MenuItemButton, text);
      final fieldHeight = tester.getSize(input).height;
      expect(tester.getSize(select).height, closeTo(fieldHeight, 4));
      expect(tester.getSize(search).height, closeTo(fieldHeight, 4));
      expect(tester.getSize(select).height, lessThan(48));
      expect(selectedText('不可用模型'), findsOneWidget);

      update(() {
        modelName = '已恢复模型';
        available = true;
      });
      await tester.pumpAndSettle();
      expect(selectedText('已恢复模型'), findsOneWidget);
      expect(choices, isEmpty);

      final focus = tester.widget<TextButton>(button).focusNode!;
      focus.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(option('已恢复模型'), findsOneWidget);
      expect(
        tester.getSize(option('跟随默认')).width,
        closeTo(tester.getSize(select).width - 8, 2),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(option('已恢复模型'), findsNothing);
      expect(selectedText('已恢复模型'), findsOneWidget);
      expect(choices, isEmpty);
      expect(focus.hasFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(choices, [null]);
      expect(selectedText('跟随默认'), findsOneWidget);

      await tester.tap(select);
      await tester.pumpAndSettle();
      await tester.tap(option('禁用项'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(choices, [null]);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(option('禁用项'), findsNothing);
      expect(selectedText('跟随默认'), findsOneWidget);

      update(() {
        enabled = false;
        scale = 1.5;
      });
      await tester.pumpAndSettle();
      expect(tester.widget<TextButton>(button).onPressed, isNull);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('长列表打开时定位选中项，菜单有界且可滚动', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildQingluanTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 240,
              child: QingluanSelect<int>(
                value: 35,
                label: '模型',
                options: [
                  for (var i = 0; i < 40; i++)
                    QingluanSelectOption(value: i, label: 'Model $i'),
                ],
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(QingluanSelect<int>));
    await tester.pumpAndSettle();
    final current = find.widgetWithText(MenuItemButton, 'Model 35');
    expect(current.hitTestable(), findsOneWidget);
    final scrollable = find
        .ancestor(of: current, matching: find.byType(Scrollable))
        .first;
    expect(
      tester.getSize(scrollable).height,
      lessThanOrEqualTo(qingluanSelectMenuHeight),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(current, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
