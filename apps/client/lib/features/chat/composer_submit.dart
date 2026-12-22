import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_providers.dart';
import '../session/session_composer_drafts.dart';
import '../session/session_models.dart';
import '../settings/settings_models.dart';
import '../settings/settings_provider.dart';
import '../settings/assistants_provider.dart';
import 'chat_provider.dart';
import 'composer_actions.dart';
import 'timeline_scroll_state.dart';
import 'session_queue.dart';
import 'session_queue_api.dart';

bool canSubmitComposerInput({
  required bool canEdit,
  required bool connected,
  required SessionSummary? session,
  required ModelItem? model,
  required String text,
  required DraftState input,
}) =>
    canEdit &&
    connected &&
    !(session?.status.isBusy ?? false) &&
    input.pending.isEmpty &&
    model != null &&
    (model.supportsImages ||
        !input.attachments.any((attachment) => attachment.kind == 'image')) &&
    (text.trim().isNotEmpty ||
        input.fileRefs.isNotEmpty ||
        input.attachments.isNotEmpty);

bool canQueueComposerInput({
  required bool canEdit,
  required bool connected,
  required SessionSummary? session,
  required DraftState input,
}) =>
    canEdit &&
    connected &&
    (session?.status == SessionRunStatus.running ||
        session?.status == SessionRunStatus.waitingApproval) &&
    input.text.trim().isNotEmpty &&
    !input.text.trimLeft().startsWith('/') &&
    input.attachments.isEmpty &&
    input.fileRefs.isEmpty;

Future<void> submitComposerMessage({
  required WidgetRef ref,
  required SessionSummary? session,
  required DraftState input,
  required String text,
  required bool canEdit,
  required Future<void> Function(Future<void> Function()) runInputAction,
  required VoidCallback onSubmittedForCurrentSession,
}) async {
  final bundle = ref.read(settingsBundleProvider);
  final assistant = ref
      .read(assistantsProvider)
      .assistantFor(session == null ? input.assistantId : session.assistantId);
  final model = resolveComposerModel(
    withAssistantDefaults(input, assistant),
    bundle.availableModels,
    bundle.settings,
  );
  final connected = ref.read(runtimeControllerProvider).isConnected;
  if (model == null ||
      !canSubmitComposerInput(
        canEdit: canEdit,
        connected: connected,
        session: session,
        model: model,
        text: text,
        input: input,
      )) {
    return;
  }
  final sessionId = session?.id;
  final chat = ref.read(chatProvider.notifier);
  final sessionDrafts = ref.read(sessionComposerDraftsProvider);
  final scroll = ref.read(timelineScrollCommandProvider.notifier);
  await runInputAction(() async {
    if (sessionId == null) {
      await chat.submitDraft();
    } else {
      await chat.sendMessage(
        sessionId,
        input.text,
        modelProvider: input.modelProvider,
        modelId: input.modelId,
        thinkingLevel: input.thinkingLevel,
        replaceSelection: true,
        attachments: input.attachments,
        fileRefs: input.fileRefs,
      );
      if (identical(sessionDrafts[sessionId], input)) {
        sessionDrafts[sessionId] = input.copyWith(
          text: '',
          attachments: const [],
          fileRefs: const [],
        );
      }
    }
    if (sessionId != null) scroll.trigger(sessionId);
    onSubmittedForCurrentSession();
  });
}

/// Queue delivery shares draft submission rules without coupling the API to UI.
Future<void> enqueueComposerMessage({
  required WidgetRef ref,
  required SessionSummary? session,
  required DraftState input,
  required bool canEdit,
  required QueueDelivery delivery,
  PendingMessage? pending,
  required Future<void> Function(Future<void> Function()) runInputAction,
  required void Function(String sessionId, String disposition) onQueued,
}) async {
  if (session == null ||
      !canQueueComposerInput(
        canEdit: canEdit,
        connected: ref.read(runtimeControllerProvider).isConnected,
        session: session,
        input: pending == null ? input : DraftState(text: pending.text),
      )) {
    return;
  }
  final sessionId = session.id;
  final drafts = ref.read(sessionComposerDraftsProvider);
  final queue = ref.read(sessionQueueApiProvider);
  await runInputAction(() async {
    final disposition = await queue.enqueue(
      sessionId,
      pending?.text ?? input.text,
      delivery,
    );
    final current = drafts[sessionId];
    if (pending != null && current != null) {
      drafts[sessionId] = current.copyWith(
        pending: current.pending.where((item) => item != pending),
      );
    } else if (identical(current, input)) {
      drafts[sessionId] = input.copyWith(text: '');
    }
    onQueued(sessionId, disposition);
  });
}

Future<void> retrieveComposerMessages({
  required WidgetRef ref,
  required SessionSummary? session,
  required DraftState input,
  required bool canEdit,
  required Future<void> Function(Future<void> Function()) runInputAction,
  required void Function(String sessionId) onRetrieved,
}) async {
  if (session == null || !canEdit) return;
  final sessionId = session.id;
  final drafts = ref.read(sessionComposerDraftsProvider);
  final queue = ref.read(sessionQueueApiProvider);
  await runInputAction(() async {
    final messages = await queue.retrieve(sessionId);
    if (messages.isEmpty) return;
    final current = drafts[sessionId] ?? input;
    drafts[sessionId] = current.copyWith(
      text: [
        ...messages,
        if (current.text.isNotEmpty) current.text,
      ].join('\n\n'),
    );
    onRetrieved(sessionId);
  });
}
