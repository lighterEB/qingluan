import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/features/chat/chat_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/features/chat/chat_event_reducer.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/timeline_notices.dart';
import 'package:qingluan/features/inspector/context_usage_card.dart';
import 'package:qingluan/features/inspector/inspector_models.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

class _Chat extends ChatNotifier {
  @override
  ChatState build() => const ChatState(
    bySession: {
      'demo': SessionChatState(
        messages: [
          TimelineMessageItem(
            id: 'a',
            role: 'assistant',
            text: '正文',
            timestamp: '',
            thinking: '可见摘要',
            toolCalls: [
              ToolCallItem(
                id: 't',
                name: 'bash',
                input: {'command': 'git status'},
                status: 'completed',
              ),
            ],
          ),
        ],
      ),
    },
  );
}

Widget _wrap(Widget child) => ProviderScope(
  overrides: [
    runtimeAutoStartProvider.overrideWithValue(false),
    chatProvider.overrideWith(_Chat.new),
  ],
  child: MaterialApp(
    theme: buildQingluanTheme(Brightness.light),
    localizationsDelegates: [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('zh'),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

TimelineMessageItem _errorOnly(String id, String error) => TimelineMessageItem(
  id: id,
  role: 'assistant',
  text: '',
  timestamp: '2026-12-23T00:00:00Z',
  stopReason: 'error',
  errorMessage: error,
);

void main() {
  test('自动重试开始时清理瞬时错误消息，保留已有正文', () {
    final state = SessionChatState(
      messages: [
        const TimelineMessageItem(
          id: 'a0',
          role: 'assistant',
          text: '已完成的回复',
          timestamp: '2026-12-23T00:00:00Z',
          stopReason: 'stop',
        ),
        _errorOnly('a1', 'ECONNRESET 1'),
        _errorOnly('a2', 'ECONNRESET 2'),
      ],
      retryAttempt: (attempt: 2, maxAttempts: 3),
    );
    final next = reduceChatSessionEvent(state, {
      'type': 'session.retry',
      'sessionId': 's1',
      'phase': 'start',
      'attempt': 3,
      'maxAttempts': 3,
    });
    expect(next.messages.map((m) => m.id), ['a0']);
    expect(next.retryAttempt, (attempt: 3, maxAttempts: 3));
  });

  testWidgets('连接错误横幅使用中文概要，原始诊断可展开', (tester) async {
    await tester.pumpWidget(
      _wrap(
        MessageOutcomeBanner(
          message: _errorOnly(
            'a1',
            'Connection error.: ECONNRESET: The socket connection was closed '
                'unexpectedly.',
          ),
        ),
      ),
    );
    expect(find.text('连接已中断'), findsOneWidget);
    expect(find.text('无法连接到模型服务，请检查网络后重试。'), findsOneWidget);
    expect(find.textContaining('ECONNRESET'), findsNothing);
    await tester.tap(find.text('诊断信息'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ECONNRESET'), findsOneWidget);
  });

  testWidgets('上下文卡片展示分段进度条、构成块与时间柱状图', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SizedBox(
          width: 380,
          child: ContextUsageCard(
            data: SessionContextData(
              sessionId: 'demo',
              userMessages: 1,
              assistantMessages: 2,
              cost: null,
              tokens: 900,
              contextWindow: 1000,
              percent: 90,
              inputTokens: 1200,
              outputTokens: 300,
              cacheReadTokens: 500,
              cacheWriteTokens: 100,
              totalTokens: 2100,
              contextBreakdown: SessionContextBreakdown(
                total: 900,
                items: [
                  SessionContextBreakdownItem(
                    id: 'terminal',
                    group: 'session',
                    tokens: 520,
                    count: 1,
                    details: [
                      ContextPart(source: 1, label: 'git diff', tokens: 520),
                    ],
                  ),
                  SessionContextBreakdownItem(
                    id: 'thinking',
                    group: 'session',
                    tokens: 270,
                    count: 1,
                    details: [
                      ContextPart(
                        source: 2,
                        label: '',
                        tokens: 270,
                        messageId: 'a',
                      ),
                    ],
                  ),
                  SessionContextBreakdownItem(
                    id: 'tools',
                    group: 'config',
                    tokens: 110,
                  ),
                ],
                timeline: [
                  SessionContextTimelinePoint(
                    tokens: null,
                    index: 1,
                    cache: 20,
                    input: 100,
                    cumulative: 400,
                    category: 'terminal',
                  ),
                  SessionContextTimelinePoint(
                    tokens: 500,
                    index: 2,
                    cache: 100,
                    input: 200,
                    cumulative: 900,
                    category: 'thinking',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('context_usage_card')), findsOneWidget);
    expect(find.byKey(const Key('context_usage_progress')), findsOneWidget);
    expect(find.byKey(const Key('context_breakdown_blocks')), findsOneWidget);
    expect(find.byKey(const Key('context_timeline_chart')), findsOneWidget);
    expect(find.textContaining('90%'), findsWidgets);
    expect(find.text('终端'), findsWidgets);
    expect(find.text('思考'), findsWidgets);
    expect(find.text('工具目录'), findsWidgets);
    expect(find.text('会话'), findsOneWidget);
    expect(find.text('配置与规则'), findsOneWidget);
    expect(find.text('随时间新增'), findsOneWidget);
    await tester.tap(find.text('缓存命中 40.00%'));
    await tester.pump();
    expect(find.textContaining('峰值 50%'), findsOneWidget);
    await tester.tap(find.text('终端').first);
    await tester.pumpAndSettle();
    expect(find.text('git diff'), findsOneWidget);
    expect(find.text('git status'), findsNothing);
    expect(find.byType(Dialog), findsNothing);
    final terminal = find.byKey(const ValueKey('context_row_terminal'));
    expect(
      tester.getTopLeft(find.text('git diff')).dy,
      greaterThan(tester.getBottomLeft(terminal).dy),
    );
    final row = find.byKey(const ValueKey('context_row_thinking'));
    Color fill(Finder f) => tester
        .widget<ColoredBox>(
          find.descendant(of: f, matching: find.byType(ColoredBox)).first,
        )
        .color;
    final selected = fill(terminal);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(row));
    await tester.pump();
    expect(fill(row), selected);
    expect(fill(terminal), isNot(selected));
    expect(find.text('git diff'), findsOneWidget);
    await mouse.moveTo(Offset.zero);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(fill(terminal), selected);
    await mouse.removePointer();
    await tester.tap(terminal);
    await tester.pumpAndSettle();
    expect(find.text('git diff'), findsNothing);
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('思考 #2'), findsOneWidget);
    expect(find.text('可见摘要'), findsNothing);
    await tester.tap(find.text('思考 #2'));
    await tester.pumpAndSettle();
    expect(find.textContaining('可见摘要', findRichText: true), findsWidgets);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('git status'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
