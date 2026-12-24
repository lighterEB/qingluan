import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/message_bubble.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

Widget _app(ValueNotifier<Widget> content) => ProviderScope(
  child: MaterialApp(
    locale: const Locale('zh', 'CN'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    theme: buildQingluanTheme(Brightness.light),
    home: Scaffold(
      body: SingleChildScrollView(
        child: ValueListenableBuilder(
          valueListenable: content,
          builder: (_, child, _) => child,
        ),
      ),
    ),
  ),
);

Widget _message(
  String text, {
  String? stopReason,
  String session = 'a',
  bool reduced = false,
  bool streaming = true,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduced),
  child: MessageBubble(
    sessionId: session,
    streaming: streaming,
    message: TimelineMessageItem(
      id: 'answer',
      role: 'assistant',
      text: text,
      timestamp: '2026-01-01T00:00:00Z',
      stopReason: stopReason,
    ),
  ),
);

String _shown(WidgetTester tester) =>
    tester.widget<MarkdownBody>(find.bySubtype<MarkdownBody>()).data;

void main() {
  _testStreamBoundaries();
  testWidgets('可见长正文合并高频追加，结束时 Markdown 与原文相同', (tester) async {
    var text = '${'**检查** `code` 与正文。\n\n' * 8}结论';
    final content = ValueNotifier(_message(text));
    addTearDown(content.dispose);
    await tester.pumpWidget(_app(content));
    await tester.pumpAndSettle();
    var previous = _shown(tester);
    var changes = 0;
    for (var i = 0; i < 40; i++) {
      text += ' 更新$i';
      content.value = _message(text);
      await tester.pump(const Duration(milliseconds: 24));
      final visible = _shown(tester);
      if (visible != previous) changes++;
      expect(text.startsWith(visible), isTrue);
      previous = visible;
    }
    content.value = _message(text, stopReason: 'stop');
    await tester.pump();
    if (_shown(tester) != previous) changes++;
    expect(changes, inInclusiveRange(2, 25));
    expect(_shown(tester), text);
  });

  testWidgets('追加按字素推进，大段积压加速追赶并保留完整 Markdown', (tester) async {
    const start = '**说明**\n\n';
    final content = ValueNotifier(_message(start));
    addTearDown(content.dispose);
    await tester.pumpWidget(_app(content));
    expect(_shown(tester), start);
    final text =
        '$start${'👩🏽‍💻e\u0301🇨🇳' * 20}\n\n```dart\nfinal n = 1;\n```';
    content.value = _message(text);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final first = _shown(tester);
    expect(first.length, inExclusiveRange(start.length + 20, text.length));
    expect(text.characters.take(first.characters.length).toString(), first);
    await tester.pump(const Duration(milliseconds: 50));
    final second = _shown(tester);
    expect(second.length, greaterThan(first.length));
    expect(text.characters.take(second.characters.length).toString(), second);
    await tester.pump(const Duration(milliseconds: 60));
    expect(_shown(tester), text);
    expect(find.byKey(const Key('code_source')), findsOneWidget);
  });

  testWidgets('跨增量代理对在完整到达后才显示', (tester) async {
    final content = ValueNotifier(_message('你好'));
    addTearDown(content.dispose);
    await tester.pumpWidget(_app(content));
    content.value = _message('你好\ud83d');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_shown(tester), '你好');
    content.value = _message('你好😀');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_shown(tester), '你好😀');
  });
}

void _testStreamBoundaries() {
  testWidgets('停止、终态替换、减弱动效、切会话及销毁不遗留待播放内容', (tester) async {
    final content = ValueNotifier(_message('开头'));
    addTearDown(content.dispose);
    await tester.pumpWidget(_app(content));
    for (final update in <Widget Function(String)>[
      (text) => _message(text, stopReason: 'aborted'),
      (text) => _message(text, streaming: false),
      (text) => _message(text, reduced: true),
      (text) => _message(text, session: 'b'),
    ]) {
      final before = _shown(tester);
      final target = '$before追加';
      content.value = _message(target);
      await tester.pump();
      expect(_shown(tester), before);
      content.value = update(target);
      await tester.pump();
      expect(_shown(tester), target);
      await tester.pump(const Duration(milliseconds: 200));
      expect(_shown(tester), target);
    }
    content.value = _message('${_shown(tester)}追加', session: 'b');
    await tester.pump();
    content.value = _message('修正后的快照', session: 'b');
    await tester.pump();
    expect(_shown(tester), '修正后的快照');
    content.value = _message('修正后的快照追加', session: 'b');
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
