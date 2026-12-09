import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/app/tokens.dart';
import 'package:qingluan/features/chat/message_markdown.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

import 'qa_frames.dart';

const _boundary = Key('code-qa-boundary');

Future<void> _capture(
  WidgetTester tester,
  Brightness brightness,
  Size size,
  String text,
  String scene,
) async {
  tester.view.physicalSize = size;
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
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: conversationContentMaxWidth,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: MessageMarkdown(text: text),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await saveQaFrame(
    tester,
    find.byKey(_boundary),
    Directory(
      Platform.environment['QINGLUAN_QA_OUTPUT_DIR'] ?? 'build/visual-qa',
    ),
    'code-$scene-${brightness.name}',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadQaFonts);
  for (final brightness in Brightness.values) {
    testWidgets('capture ${brightness.name} code and diff', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _capture(tester, brightness, const Size(1280, 800), '''
### 会话恢复逻辑

```java
public record SessionState(String id, boolean connected) {
    public String status() {
        return connected ? "ready" : "reconnecting";
    }
}
```

```diff
@@ -1 +1 @@
-return cachedState;
+return remoteState;
```
''', 'syntax-diff');
      expect(find.byKey(const Key('code_source')), findsNWidgets(2));
      final source = List.generate(
        30,
        (i) => 'final int value$i = $i;',
      ).join('\n');
      await _capture(
        tester,
        brightness,
        const Size(900, 600),
        '```java\n$source\n```',
        'folded',
      );
      expect(find.text('展开全部 30 行'), findsOneWidget);
    });
  }
}
