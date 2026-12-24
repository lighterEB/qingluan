import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/terminal_output.dart';
import 'package:qingluan/features/chat/tool_call_card.dart';
import 'package:qingluan/features/chat/tool_call_details.dart';
import 'package:qingluan/features/chat/tool_text_section.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';
import 'package:qingluan/l10n/generated/app_localizations_zh.dart';

Widget _app(ToolCallItem call, Brightness brightness) => MaterialApp(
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
        width: 340,
        child: SingleChildScrollView(child: ToolCallAccordion(call: call)),
      ),
    ),
  ),
);

ToolCallItem _call(
  String name,
  Map<String, dynamic> input, {
  String? output,
  String status = 'completed',
  bool truncated = false,
}) => ToolCallItem(
  id: 'call',
  name: name,
  input: input,
  output: output,
  status: status,
  isError: status == 'failed',
  truncated: truncated,
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _sectionText(WidgetTester tester, String key) {
  final finder = find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(SelectableText),
  );
  return tester.widget<SelectableText>(finder).textSpan!.toPlainText();
}

void main() {
  test('原生工具摘要只使用真实请求参数，扩展工具保留原始名称与参数', () {
    final l10n = AppLocalizationsZh();
    final read = toolCallPreview(
      _call('read', {'path': 'src/Main.java', 'offset': 12, 'limit': 20}),
      l10n,
    );
    expect(read.primary, 'src/Main.java');
    expect(read.summary, 'src/Main.java · 起始行 12 · 最多 20 行');
    final edit = toolCallPreview(
      _call('edit', {
        'path': 'src/Main.java',
        'edits': [
          {'oldText': 'old', 'newText': 'new'},
        ],
      }),
      l10n,
    );
    expect(edit.note, '请求替换 1 处');
    final grep = toolCallPreview(
      _call('grep', {'pattern': 'session', 'path': 'src', 'glob': '*.dart'}),
      l10n,
    );
    expect(grep.primary, 'session');
    expect(grep.note, '搜索范围: src · glob: *.dart');
    expect(
      toolCallPreview(_call('find', {'pattern': '*.java'}), l10n).primary,
      '*.java',
    );
    expect(toolCallPreview(_call('ls', {'path': '.'}), l10n).primary, '.');
    expect(
      toolCallPreview(_call('write', {'path': 'a.txt'}), l10n).primary,
      'a.txt',
    );
    expect(
      toolCallPreview(
        _call('powershell', {'command': 'Get-ChildItem'}),
        l10n,
      ).shell,
      isTrue,
    );
    expect(
      toolCallPreview(_call('mcp_custom', {'query': 'test'}), l10n).primary,
      isNull,
    );
  });

  test('长输出预览限制行数和字符数，不拆分代理对', () {
    final text = List.generate(20, (i) => 'line $i').join('\n');
    expect(text.substring(0, toolTextPreviewEnd(text)).split('\n').length, 12);
    final long = '${'a' * 1999}😀end';
    expect(toolTextPreviewEnd(long), 1999);
    expect(toolTextPreviewEnd('short'), 5);
  });

  test('ANSI 日志保留可读正文，基础颜色、粗体和重置随主题变化', () {
    const text = '\x1b[31;1mERROR\x1b[0m normal \x1b[32mOK\x1b[39m!';
    const style = TextStyle(color: Color(0xff888888));
    final light = terminalOutputSpan(text, style, false);
    final dark = terminalOutputSpan(text, style, true);
    expect(light.toPlainText(), 'ERROR normal OK!');
    expect(dark.toPlainText(), light.toPlainText());
    expect(plainTerminalOutput(text), light.toPlainText());
    final first = light.children!.first as TextSpan;
    expect(first.style!.fontWeight, FontWeight.bold);
    expect(
      first.style!.color,
      isNot((dark.children!.first as TextSpan).style!.color),
    );
    expect((light.children![1] as TextSpan).style!.color, style.color);
    expect(plainTerminalOutput('\x1b]0;title\x07hello\x1b[2J'), 'hello');
    expect(plainTerminalOutput('text\x1b[31'), 'text');
    expect(
      terminalOutputSpan('text\x1b[31', style, false).toPlainText(),
      'text',
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets('Shell 独立复制、折叠和流式输出（$brightness）', (tester) async {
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
      final output = List.generate(
        20,
        (i) => '\x1b[32mline $i\x1b[0m',
      ).join('\n');
      const command = 'npm test -- --reporter expanded';
      final call = _call(
        'bash',
        {'command': command, 'timeout': 60},
        status: 'running',
        output: output,
      );
      await tester.pumpWidget(_app(call, brightness));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Shell'));
      expect(find.text('命令'), findsOneWidget);
      expect(find.text('输入参数'), findsNothing);
      expect(_sectionText(tester, 'tool_primary'), command);
      expect(_sectionText(tester, 'tool_output').split('\n').length, 12);
      await _tap(tester, find.byTooltip('复制命令'));
      expect(clipboard, command);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('查看完整参数'));
      expect(
        _sectionText(tester, 'tool_parameters'),
        const JsonEncoder.withIndent('  ').convert(call.input),
      );
      await _tap(tester, find.byTooltip('复制参数'));
      expect(clipboard, const JsonEncoder.withIndent('  ').convert(call.input));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('收起完整参数'));
      await _tap(tester, find.byTooltip('复制输出'));
      expect(clipboard, plainTerminalOutput(output));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('展开全部内容'));
      expect(_sectionText(tester, 'tool_output'), plainTerminalOutput(output));
      await tester.pumpWidget(
        _app(
          call.copyWith(
            output: '$output\nlast result',
            status: 'failed',
            isError: true,
            truncated: true,
          ),
          brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        _sectionText(tester, 'tool_output'),
        '${plainTerminalOutput(output)}\nlast result',
      );
      expect(find.text('执行失败'), findsOneWidget);
      expect(find.text('工具输出已截断。'), findsOneWidget);
      await _tap(tester, find.text('收起内容'));
      expect(_sectionText(tester, 'tool_output').split('\n').length, 12);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('扩展工具无专用格式时仍显示完整参数和返回内容', (tester) async {
    final call = _call('mcp_custom', {'query': 'hello'}, output: 'result');
    await tester.pumpWidget(_app(call, Brightness.light));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('mcp_custom'));
    expect(find.text('查看完整参数'), findsNothing);
    expect(_sectionText(tester, 'tool_parameters'), '{\n  "query": "hello"\n}');
    expect(_sectionText(tester, 'tool_output'), 'result');
    expect(tester.takeException(), isNull);
  });
}
