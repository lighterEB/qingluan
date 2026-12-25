import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/chat_event_reducer.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/turn_activity_bar.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

import 'qa_frames.dart';

void main() {
  QaScreenshotBinding();
  setUpAll(loadQaFonts);
  testWidgets('单行状态从思考向下切换到工具阶段', (tester) async {
    final key = GlobalKey();
    Widget host(String phase) => MaterialApp(
      theme: buildQingluanTheme(Brightness.dark),
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: key,
            child: Material(
              child: SizedBox(
                width: 400,
                height: 52,
                child: TurnActivityBar(
                  status: SessionRunStatus.running,
                  chatState: SessionChatState(
                    activity: SessionActivitySnapshot(
                      phase: phase,
                      toolName: 'read',
                      modelId: 'demo',
                    ),
                  ),
                  messages: const [],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(host('thinking'));
    await tester.pump();
    await tester.pumpWidget(host('preparing_tool'));
    for (final ms in [32, 160]) {
      await tester.pump(Duration(milliseconds: ms));
      await saveQaFrame(
        tester,
        find.byKey(key),
        Directory('build/visual-qa/workspace'),
        'activity-$ms',
      );
    }
  });
}
