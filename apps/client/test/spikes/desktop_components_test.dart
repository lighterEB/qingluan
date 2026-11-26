import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('SP-10: Material 3 conversation layout and localizations', (
    tester,
  ) async {
    final scroll = ScrollController();
    final text = ValueNotifier<String>('流式内容');
    final fieldFocus = FocusNode();
    final sendFocus = FocusNode();
    final boundaryKey = GlobalKey();
    var sends = 0;
    addTearDown(() {
      scroll.dispose();
      text.dispose();
      fieldFocus.dispose();
      sendFocus.dispose();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1;

    for (final size in const [
      Size(1440, 900),
      Size(1280, 800),
      Size(1024, 768),
    ]) {
      tester.view.physicalSize = size;
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(
          _fixture(
            brightness,
            scroll,
            text,
            fieldFocus,
            sendFocus,
            boundaryKey,
            () => sends++,
          ),
        );
        await tester.pumpAndSettle();
        final composer = tester.getRect(find.byType(BackdropFilter));
        expect(composer.width, lessThanOrEqualTo(760));
        expect(composer.left, greaterThanOrEqualTo(0));
        expect(composer.bottom, lessThanOrEqualTo(size.height));
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump();
        expect(find.text(text.value), findsOneWidget);
        final latest = tester.getRect(find.text(text.value));
        expect(latest.bottom, lessThanOrEqualTo(composer.top));
        text.value = '更新 ${size.width} ${brightness.name}';
        await tester.pump();
        expect(find.text(text.value), findsOneWidget);
        scroll.jumpTo(120);
        await tester.pump();
        text.value = '继续更新';
        await tester.pump();
        expect(scroll.offset, 120);
        expect(tester.takeException(), isNull);
      }
    }

    fieldFocus.requestFocus();
    await tester.pump();
    expect(fieldFocus.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(sendFocus.hasFocus, isTrue);
    expect(find.byTooltip('发送'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(sends, 1);

    // Render the fixture through the actual Flutter test engine, not HTML.
    final image = await tester.runAsync(() async {
      final render =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      return render.toImage(pixelRatio: 1);
    });
    expect(image, isNotNull);
    expect(image!.width, 1024);
    expect(image.height, 768);
    image.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Widget _fixture(
  Brightness brightness,
  ScrollController scroll,
  ValueNotifier<String> text,
  FocusNode fieldFocus,
  FocusNode sendFocus,
  GlobalKey boundaryKey,
  VoidCallback onSend,
) {
  return MaterialApp(
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.teal,
        brightness: brightness,
      ),
    ),
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: Builder(
        builder: (context) {
          expect(Theme.of(context).useMaterial3, isTrue);
          expect(Localizations.localeOf(context).languageCode, 'zh');
          expect(MaterialLocalizations.of(context).okButtonLabel, isNot('OK'));
          return RepaintBoundary(
            key: boundaryKey,
            child: Stack(
              children: [
                ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.only(bottom: 120),
                  itemCount: 101,
                  itemExtent: 48,
                  itemBuilder: (context, index) {
                    if (index == 100) {
                      return ValueListenableBuilder<String>(
                        valueListenable: text,
                        builder: (context, value, child) =>
                            SizedBox(height: 48, child: Text(value)),
                      );
                    }
                    return SizedBox(height: 48, child: Text('消息 $index'));
                  },
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: BackdropFilter(
                          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Material(
                            color: Theme.of(context).colorScheme.surface
                                .withValues(alpha: 0.85),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      focusNode: fieldFocus,
                                      decoration: const InputDecoration(
                                        hintText: '输入问题或任务',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    focusNode: sendFocus,
                                    tooltip: '发送',
                                    onPressed: onSend,
                                    icon: const Icon(Icons.send),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
