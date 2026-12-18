import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qingluan/app/theme.dart';
import 'package:qingluan/core/runtime/runtime_providers.dart';
import 'package:qingluan/core/storage/appearance_storage.dart';
import 'package:qingluan/features/chat/assistant_turn.dart';
import 'package:qingluan/features/chat/attachment_models.dart';
import 'package:qingluan/features/chat/chat_models.dart';
import 'package:qingluan/features/chat/composer_actions.dart';
import 'package:qingluan/features/chat/composer_triggers.dart';
import 'package:qingluan/features/chat/message_bubble.dart';
import 'package:qingluan/features/session/session_composer_drafts.dart';
import 'package:qingluan/features/session/session_models.dart';
import 'package:qingluan/features/settings/settings_models.dart';
import 'package:qingluan/l10n/generated/app_localizations.dart';

void main() {
  testWidgets('quote action adds a completed message draft request', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        appearanceStorageProvider.overrideWithValue(MemoryAppearanceStorage()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(_wrapApp(container, _userMessage()));

    await tester.tap(find.byTooltip('引用到草稿'));
    await tester.pump();
    expect(
      container.read(composerQuoteRequestProvider)?.sessionId,
      'session-1',
    );
    expect(container.read(composerQuoteRequestProvider)?.text, 'quoted text');

    await tester.pumpWidget(_wrapApp(container, _assistantMessage()));
    expect(find.byTooltip('引用到草稿'), findsNothing);

    await tester.pumpWidget(_wrapApp(container, _assistantMessage('stop')));
    expect(find.byTooltip('引用到草稿'), findsOneWidget);
    await tester.tap(find.byTooltip('引用到草稿'));
    await tester.pump();
    expect(
      container.read(composerQuoteRequestProvider)?.text,
      'assistant text',
    );
  });

  testWidgets(
    'CR-065 keeps copy and quote footer exclusively on final assistant reply across hover',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          appearanceStorageProvider.overrideWithValue(
            MemoryAppearanceStorage(),
          ),
        ],
      );
      addTearDown(container.dispose);

      final intermediate = const TimelineMessageItem(
        id: 'assistant-mid',
        role: 'assistant',
        text: '已提交 PR #38，正在检查后续状态。',
        timestamp: '2026-01-01T00:00:00Z',
        stopReason: 'toolUse',
      );
      final finalReply = const TimelineMessageItem(
        id: 'assistant-final',
        role: 'assistant',
        text: '全部检查已通过并合并完成。',
        timestamp: '2026-01-01T00:00:10Z',
        stopReason: 'stop',
        assistantName: '默认助手',
        modelId: 'fake-model',
      );

      await tester.pumpWidget(
        _wrapApp(
          container,
          AssistantTurn(
            messages: [intermediate, finalReply],
            buildMessage: (msg, expanded, {showMeta = true}) => MessageBubble(
              message: msg,
              sessionId: 'session-1',
              canQuote: true,
              executionExpanded: expanded,
              showMeta: showMeta,
            ),
          ),
        ),
      );

      expect(find.byTooltip('引用到草稿'), findsOneWidget);
      expect(find.byTooltip('复制'), findsOneWidget);
      expect(find.byKey(const Key('assistant_meta_line')), findsOneWidget);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(gesture.removePointer);
      await gesture.addPointer(location: Offset.zero);
      await tester.pump();

      await gesture.moveTo(tester.getCenter(find.textContaining('已提交 PR #38')));
      await tester.pump();
      expect(find.byTooltip('引用到草稿'), findsOneWidget);
      expect(find.byTooltip('复制'), findsOneWidget);

      await gesture.moveTo(tester.getCenter(find.textContaining('全部检查已通过')));
      await tester.pump();
      expect(find.byTooltip('引用到草稿'), findsOneWidget);
      expect(find.byTooltip('复制'), findsOneWidget);

      await gesture.moveTo(const Offset(5, 5));
      await tester.pump();
      expect(find.byTooltip('引用到草稿'), findsOneWidget);
      expect(find.byTooltip('复制'), findsOneWidget);

      // 流式输出中（stopReason == null）悬停也不显示复制/引用 footer
      await tester.pumpWidget(_wrapApp(container, _assistantMessage(null)));
      await gesture.moveTo(
        tester.getCenter(find.textContaining('assistant text')),
      );
      await tester.pump();
      expect(find.byTooltip('引用到草稿'), findsNothing);
      expect(find.byTooltip('复制'), findsNothing);
    },
  );

  test('fixed unavailable app model stays selected without auto fallback', () {
    final alternative = _model('available-model', available: true);
    final settings = RuntimeSettingsData(
      defaultModelMode: 'fixed',
      defaultModelProvider: 'provider',
      defaultModelId: 'removed-model',
    );

    expect(
      resolveComposerModel(DraftState.empty, [alternative], settings),
      isNull,
    );
    expect(
      unavailableComposerModelLabel(DraftState.empty, const [], [
        alternative,
      ], settings),
      'removed-model (provider)',
    );
  });

  test('unavailable explicit conversation model stays selected', () {
    final selected = DraftState(
      modelProvider: 'provider',
      modelId: 'removed-model',
    );
    final alternative = _model('available-model', available: true);

    expect(
      resolveComposerModel(selected, [
        alternative,
      ], const RuntimeSettingsData()),
      isNull,
    );
    expect(
      unavailableComposerModelLabel(selected, const [], [
        alternative,
      ], const RuntimeSettingsData()),
      'removed-model (provider)',
    );
  });

  test(
    'unsupported thinking depth resolves to the level sent for the turn',
    () {
      final model = _model(
        'reasoning-model',
        available: true,
        reasoning: true,
        thinkingLevels: const ['off', 'low'],
      );

      expect(effectiveComposerThinkingLevel(model, 'high'), 'off');
      expect(effectiveComposerThinkingLevel(model, 'low'), 'low');
    },
  );

  test(
    'quote appends to draft and retains attachments and file references',
    () {
      final attachment = ComposerAttachment.fromBytes(
        id: 'notes',
        name: 'notes.txt',
        bytes: [110, 111, 116, 101, 115],
      );
      final draft = DraftState(
        text: 'existing draft',
        attachments: [attachment],
        fileRefs: const ['README.md'],
      );

      final quotedDraft = draft.copyWith(
        text: appendQuotedText(draft.text, 'first line\nsecond line'),
      );

      expect(quotedDraft.text, 'existing draft\n\n> first line\n> second line');
      expect(quotedDraft.attachments.single.id, 'notes');
      expect(quotedDraft.fileRefs, ['README.md']);
    },
  );
}

ModelItem _model(
  String id, {
  required bool available,
  bool reasoning = false,
  List<String> thinkingLevels = const ['off'],
}) {
  return ModelItem(
    providerId: 'provider',
    modelId: id,
    name: id,
    api: 'openai-completions',
    isCustom: false,
    enabled: available,
    available: available,
    reasoning: reasoning,
    supportsImages: false,
    thinkingLevels: thinkingLevels,
    contextWindow: 128000,
    maxTokens: 8192,
  );
}

Widget _wrapApp(ProviderContainer container, Widget body) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('zh', 'CN'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildQingluanTheme(Brightness.light),
      home: Scaffold(body: body),
    ),
  );
}

MessageBubble _userMessage() => const MessageBubble(
  message: TimelineMessageItem(
    id: 'user-1',
    role: 'user',
    text: 'quoted text',
    timestamp: '2026-01-01T00:00:00Z',
  ),
  sessionId: 'session-1',
  canQuote: true,
);

MessageBubble _assistantMessage([String? stopReason]) => MessageBubble(
  message: TimelineMessageItem(
    id: 'assistant-1',
    role: 'assistant',
    text: 'assistant text',
    timestamp: '2026-01-01T00:00:00Z',
    stopReason: stopReason,
  ),
  sessionId: 'session-1',
  canQuote: true,
);
