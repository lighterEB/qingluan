import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/message_image.dart';
import 'package:qingluan/features/chat/message_markdown.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

Widget _app(Widget content, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      locale: const Locale('zh', 'CN'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildQingluanTheme(brightness),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 360,
            child: SingleChildScrollView(child: content),
          ),
        ),
      ),
    );

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('窄窗口渲染 Markdown、长代码和表格，并复制代码（$brightness）', (tester) async {
      String? clipboard;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final code = "print('${'a' * 100}')  ";
      await tester.pumpWidget(
        _app(
          MessageMarkdown(
            text:
                '''
## 本轮结果

**通过**，参见 [文档](https://example.org)。

- [x] 第一项

| 检查项 | 说明 |
| --- | --- |
| 测试 | ${'详细说明 ' * 24} |

```dart
$code
```

![示意图](https://example.org/image.png)
''',
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('本轮结果'), findsOneWidget);
      expect(find.byType(Table), findsOneWidget);
      expect(find.text('dart'), findsOneWidget);
      expect(find.byType(ExternalMessageImage), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      final copy = find.byTooltip('复制代码');
      await tester.ensureVisible(copy);
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(clipboard, '$code\n');
      expect(tester.takeException(), isNull);
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('有序、无序与嵌套列表标记继承青鸾字体栈与主题色（$brightness）', (tester) async {
      await tester.pumpWidget(
        _app(
          const MessageMarkdown(
            text: '''
- 无序第一项
  - 嵌套无序项
- 无序第二项

1. 有序第一项
   1. 嵌套有序项
2. 有序第二项
''',
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(MessageMarkdown));
      final surfaces = context.surfaces;
      final bulletFinder = find.byWidgetPredicate(
        (w) => w is Text && (w.data == '•' || w.data == '1.' || w.data == '2.'),
      );
      expect(bulletFinder, findsNWidgets(6));
      for (final element in bulletFinder.evaluate()) {
        final style = (element.widget as Text).style!;
        expect(style.color, surfaces.inkSecondary);
        expect(style.fontFamily, isNotNull);
        expect(style.fontFamily, 'PingFang SC');
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('图片缩略图打开可缩放预览并能关闭', (tester) async {
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAIAAAAlC+aJAAAAb0lEQVR4nO3PAQkAAAyE'
      'wO9feoshgnABdLep8QUNyPEFDcjxBQ3I8QUNyPEFDcjxBQ3I8QUNyPEFDcjxBQ3I8'
      'QUNyPEFDcjxBQ3I8QUNyPEFDcjxBQ3I8QUNyPEFDcjxBQ3I8QUNyPEFDcjxBQ3I'
      'Panc8OLDQitxAAAAAElFTkSuQmCC',
    );
    await tester.pumpWidget(
      _app(MessageImage(image: MemoryImage(bytes), label: '截图.png')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('预览图片'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.widgetWithText(Dialog, '截图.png'), findsOneWidget);
    expect(find.text('图片无法显示'), findsNothing);
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
