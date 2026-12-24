import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/streaming_markdown.dart';

void main() {
  testWidgets('流式新段落轻微下沉，前文不动；减少动效时直接显示', (tester) async {
    var text = '第一段已生成';
    Future<void> show({bool reduced = false}) => tester.pumpWidget(
      MaterialApp(
        theme: buildQingluanTheme(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: child!,
        ),
        home: Scaffold(
          body: StreamingMarkdown(
            text: text,
            animate: !reduced,
            onOpenHtml: (_) {},
          ),
        ),
      ),
    );
    await show();
    final first = find.text('第一段已生成', findRichText: true).first;
    final firstPosition = tester.getTopLeft(first);

    text += '\n\n新增段落';
    await show();
    await tester.pump(const Duration(milliseconds: 96));
    final appended = find.byWidgetPredicate(
      (widget) =>
          widget is EditableText && widget.controller.text.startsWith('新增'),
    );
    final startingPosition = tester.getTopLeft(appended);
    await tester.pump(const Duration(milliseconds: 32));
    expect(tester.getTopLeft(appended).dy, greaterThan(startingPosition.dy));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(first), firstPosition);
    expect(find.text('新增段落', findRichText: true), findsWidgets);

    text += '\n\n直接显示';
    await show(reduced: true);
    final latest = find.text('直接显示', findRichText: true).first;
    final reducedPosition = tester.getTopLeft(latest);
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getTopLeft(latest), reducedPosition);
  });
}
