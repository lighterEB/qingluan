import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/message_code_block.dart';
import 'package:qingluan/features/chat/message_image.dart';
import 'package:qingluan/features/chat/message_markdown.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

Widget _app(Widget content, {Brightness brightness = Brightness.light}) =>
    ProviderScope(
      overrides: [
        appearanceStorageProvider.overrideWithValue(MemoryAppearanceStorage()),
      ],
      child: MaterialApp(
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
      ),
    );

void main() {
  test('语法高亮保留源码并区分主题、语言别名及 Diff', () {
    const style = TextStyle(color: Color(0xff555555));
    Set<Color> colors(TextSpan span) {
      final result = <Color>{};
      span.visitChildren((child) {
        final color = child.style?.color;
        if (color != null) result.add(color);
        return true;
      });
      return result;
    }

    const samples = {
      'java': 'public class Main { int n = 1; }',
      'rust': 'fn main() { let n = 1; }',
      'js': 'const greeting = "hello";',
      'python': 'def hello(): return 42',
      'sh': 'echo "hello"',
      'json': '{"enabled": true}',
      'diff': '@@ -1 +1 @@\n-old\n+new',
    };
    for (final entry in samples.entries) {
      for (final dark in [false, true]) {
        final span = highlightCode(entry.value, entry.key, style, dark);
        expect(span.toPlainText(), entry.value);
        expect(
          colors(span).difference({style.color}).length,
          greaterThan(0),
          reason: entry.key,
        );
      }
    }
    final light = highlightCode(samples['java']!, 'java', style, false);
    final dark = highlightCode(samples['java']!, 'java', style, true);
    expect(colors(light), isNot(colors(dark)));
    final unknown = highlightCode('plain text', 'unknown-fence', style, false);
    expect(unknown.toPlainText(), 'plain text');
    expect(unknown.children, isNull);
  });

  testWidgets('长代码默认折叠，行号对应可见源码，复制仍保留全文', (tester) async {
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
    final code = '${List.generate(30, (i) => 'int n$i = $i;').join('\n')}\n';
    await tester.pumpWidget(
      _app(MessageCodeBlock(code: code, language: 'java')),
    );
    await tester.pumpAndSettle();
    final source = find.byKey(const Key('code_source'));
    final numbers = find.byKey(const Key('code_line_numbers'));
    expect(
      tester
          .widget<SelectableText>(source)
          .textSpan!
          .toPlainText()
          .split('\n')
          .length,
      24,
    );
    expect(tester.widget<Text>(numbers).data!.split('\n').last, '24');
    await tester.tap(find.byTooltip('复制代码'));
    await tester.pumpAndSettle();
    expect(clipboard, code);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    final expand = find.text('展开全部 30 行');
    await tester.ensureVisible(expand);
    await tester.tap(expand);
    await tester.pumpAndSettle();
    expect(
      tester.widget<SelectableText>(source).textSpan!.toPlainText(),
      code.trimRight(),
    );
    expect(tester.widget<Text>(numbers).data!.split('\n').last, '30');
    final collapse = find.text('收起代码');
    await tester.ensureVisible(collapse);
    await tester.tap(collapse);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(numbers).data!.split('\n').last, '24');
    expect(tester.takeException(), isNull);
  });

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

  testWidgets(
    '消息正文右键菜单可关闭、全选和复制',
    (tester) async {
      String? clipboard;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        _app(const MessageMarkdown(text: '**Hello** world')),
      );
      await tester.pumpAndSettle();
      final position =
          tester.getTopLeft(find.byType(EditableText)) + const Offset(12, 8);
      Future<void> rightClick() async {
        await tester.tapAt(
          position,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
      }

      await rightClick();
      final mac =
          Theme.of(tester.element(find.byType(MessageMarkdown))).platform ==
          TargetPlatform.macOS;
      final action = find.text(mac ? '复制' : '全选');
      expect(action, findsOneWidget);
      await tester.tapAt(const Offset(500, 300), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(action, findsNothing);
      if (mac) {
        // Flutter 在 macOS 上通过 ⌘A 全选，右键菜单不提供全选项。
        await tester.tapAt(position, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      } else {
        await rightClick();
        await tester.tap(action, kind: PointerDeviceKind.mouse);
      }
      await tester.pumpAndSettle();
      await rightClick();
      await tester.tap(find.text('复制'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(clipboard, 'Hello world');
      expect(find.text('复制'), findsNothing);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    }),
  );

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
