import 'dart:io';

import 'package:flutter/gestures.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/assistant_turn.dart';
import 'package:qingluan/features/chat/chat_event_reducer.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:qingluan/features/chat/message_bubble.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/inspector/context_usage_card.dart';
import 'package:qingluan/features/inspector/inspector_models.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

import 'qa_frames.dart';

void main() {
  QaScreenshotBinding();
  setUpAll(loadQaFonts);
  for (final theme in Brightness.values) {
    testWidgets('workspace ${theme.name}', (tester) async {
      tester.view.physicalSize = const Size(1060, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      final data = _sample();
      final msg = _message();
      await _render(tester, theme, key, msg, data);
    });
  }
}

SessionContextData _sample() {
  const sizes = {
    'terminal': 45000,
    'thinking': 24000,
    'tools': 3000,
    'messages': 1800,
    'system': 600,
    'skills': 400,
    'unclassified': 2200,
  };
  return SessionContextData(
    sessionId: 'qa',
    tokens: 77000,
    contextWindow: 983000,
    percent: 7.83,
    userMessages: 3,
    assistantMessages: 35,
    inputTokens: 56,
    outputTokens: 12,
    totalTokens: 1012,
    cacheReadTokens: 944,
    cost: null,
    contextBreakdown: SessionContextBreakdown(
      total: 77000,
      compactAt: 960000,
      items: [
        for (final e in sizes.entries)
          SessionContextBreakdownItem(
            id: e.key,
            group: ['terminal', 'thinking', 'messages'].contains(e.key)
                ? 'session'
                : 'config',
            tokens: e.value,
            count: e.key == 'terminal' ? 3 : 1,
            details: e.key == 'terminal'
                ? [
                    const ContextPart(
                      source: 2,
                      label: 'flutter test',
                      messageId: 'm',
                      toolCallId: 'flutter test',
                      tokens: 24000,
                    ),
                    const ContextPart(
                      source: 3,
                      label: 'flutter analyze',
                      tokens: 19000,
                    ),
                    const ContextPart(
                      source: 4,
                      label: 'git status',
                      tokens: 2000,
                    ),
                  ]
                : [ContextPart(source: 1, label: '', tokens: e.value)],
          ),
      ],
      timeline: [
        for (int i = 1; i <= 35; i++)
          SessionContextTimelinePoint(
            index: i,
            cache: i * (i % 3 == 0 ? 14 : 32),
            input: i * 40,
            tokens: i == 1 ? null : i * 370 % 4100,
            cumulative: i * 2200,
            category: i % 3 == 0 ? 'thinking' : 'terminal',
          ),
      ],
    ),
  );
}

TimelineMessageItem _message() => TimelineMessageItem(
  id: 'm',
  role: 'assistant',
  text: '',
  timestamp: '',
  thinking: '示例摘要',
  toolCalls: [
    for (final cmd in ['git status', 'flutter analyze', 'flutter test'])
      ToolCallItem.fromJson({
        'name': 'bash',
        'id': cmd,
        'status': cmd == 'git status' ? 'failed' : 'completed',
        'input': {'command': cmd},
        'output': 'All tests passed!',
      }),
  ],
);

class _SampleChat extends ChatNotifier {
  @override
  ChatState build() => ChatState(
    bySession: {
      'qa': SessionChatState(messages: [_message()]),
    },
  );
}

Future<void> _render(
  WidgetTester tester,
  Brightness theme,
  Key key,
  TimelineMessageItem msg,
  SessionContextData data,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [chatProvider.overrideWith(_SampleChat.new)],
      child: MaterialApp(
        theme: buildQingluanTheme(theme),
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: RepaintBoundary(
          key: key,
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AssistantTurn(
                      messages: [msg],
                      buildMessage: (message, expanded, {showMeta = true}) =>
                          MessageBubble(
                            message: message,
                            executionExpanded: expanded,
                            showMeta: showMeta,
                          ),
                    ),
                  ),
                  SizedBox(
                    width: theme == Brightness.dark ? 540 : 272,
                    child: SingleChildScrollView(
                      child: ContextUsageCard(data: data),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('assistant_turn_toggle')));
  await tester.pumpAndSettle();
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer();
  final terminal = find.byKey(const ValueKey('context_row_terminal'));
  final tile = find.text('终端').first;
  await mouse.moveTo(
    tester.getCenter(theme == Brightness.dark ? tile : terminal),
  );
  await tester.pump();
  await saveQaFrame(
    tester,
    find.byKey(key),
    Directory('build/visual-qa/workspace'),
    theme.name,
  );
  await mouse.removePointer();
  await tester.tap(terminal);
  await tester.tap(find.text(theme == Brightness.dark ? '缓存' : '总计'));
  await tester.pumpAndSettle();
  await saveQaFrame(
    tester,
    find.byKey(key),
    Directory('build/visual-qa/workspace'),
    '${theme.name}-selected',
  );
  await tester.tap(find.text('flutter test').last);
  await tester.pumpAndSettle();
  expect(
    find.textContaining('All tests passed!', findRichText: true),
    findsWidgets,
  );
  await saveQaFrame(
    tester,
    find.byKey(key),
    Directory('build/visual-qa/workspace'),
    '${theme.name}-source',
  );
}
