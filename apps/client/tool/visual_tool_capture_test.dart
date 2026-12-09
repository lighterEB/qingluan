import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/tool_call_card.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

import 'qa_frames.dart';

const _boundary = Key('tool-qa-boundary');
const _calls = [
  ToolCallItem(
    id: 'read',
    name: 'read',
    input: {
      'path': 'src/session/session-recovery.ts',
      'offset': 20,
      'limit': 80,
    },
    output: 'return remoteState;',
    status: 'completed',
  ),
  ToolCallItem(
    id: 'search',
    name: 'grep',
    input: {'pattern': 'recovery', 'path': 'src', 'glob': '*.ts'},
    output: 'src/session/session-recovery.ts:20: recovery',
    status: 'completed',
  ),
  ToolCallItem(
    id: 'edit',
    name: 'edit',
    input: {
      'path': 'src/session/session-recovery.ts',
      'edits': [
        {'oldText': 'return cachedState;', 'newText': 'return remoteState;'},
      ],
    },
    output: 'Successfully replaced 1 block(s).',
    status: 'completed',
  ),
];

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await saveQaFrame(
    tester,
    find.byKey(_boundary),
    Directory(
      Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ?? 'build/visual-qa',
    ),
    name,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadQaFonts);

  for (final brightness in Brightness.values) {
    testWidgets('capture ${brightness.name} tool states', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 600);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final output = [
        '\x1b[32mPASS\x1b[0m session-recovery.test.ts',
        '\x1b[31;1mFAIL\x1b[0m reconnect.test.ts',
        ...List.generate(14, (i) => '  test result ${i + 1}'),
      ].join('\n');
      await tester.pumpWidget(
        RepaintBoundary(
          key: _boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('zh', 'CN'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: buildQingluanTheme(brightness),
            home: Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 420,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final call in _calls)
                          ToolCallAccordion(key: ValueKey(call.id), call: call),
                        ToolCallAccordion(
                          call: ToolCallItem(
                            id: 'shell',
                            name: 'bash',
                            input: const {'command': 'npm test', 'timeout': 60},
                            output: output,
                            status: 'failed',
                            isError: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await _capture(tester, 'tool-summary-${brightness.name}');
      await tester.tap(find.text('grep'));
      await _capture(tester, 'tool-search-${brightness.name}');
      await tester.tap(find.text('grep'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('bash'));
      await tester.pumpAndSettle();
      final expand = find.text('展开全部内容');
      expect(expand, findsOneWidget);
      await tester.ensureVisible(expand);
      await _capture(tester, 'tool-shell-${brightness.name}');
      await tester.tap(expand);
      await tester.pumpAndSettle();
      expect(find.text('收起内容'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
