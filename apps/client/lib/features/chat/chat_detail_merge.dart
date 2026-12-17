import '../session/session_models.dart';
import 'attachment_models.dart';
import 'chat_event_reducer.dart';
import 'chat_models.dart';
import 'session_queue.dart';

bool hasActiveContextOverflow(
  SessionSummary session,
  List<TimelineMessageItem> messages,
) {
  if (session.status == SessionRunStatus.failed &&
      isContextOverflowErrorMessage(session.errorMessage)) {
    return true;
  }
  for (var i = messages.length - 1; i >= 0; i -= 1) {
    final msg = messages[i];
    if (msg.role == 'compaction') return false;
    if (msg.role != 'assistant' || msg.isAborted) continue;
    if (isContextOverflowErrorMessage(msg.errorMessage)) return true;
    if (msg.stopReason != null && !msg.hasError) return false;
  }
  return false;
}

SessionChatState mergeSessionDetailState(
  Map<String, dynamic> data, {
  required SessionSummary session,
  required SessionChatState existing,
  Set<String>? approvalIdsAtRequest,
  SessionQueueSnapshot? queueAtRequest,
  Set<String> resolvedApprovalIds = const {},
}) {
  final messages = (data['messages'] as List<dynamic>? ?? const [])
      .map((e) => TimelineMessageItem.fromJson(e as Map<String, dynamic>))
      .toList(growable: false);
  final approvals = (data['pendingApprovals'] as List<dynamic>? ?? const [])
      .map((e) => PendingApprovalItem.fromJson(e as Map<String, dynamic>))
      .where((approval) => !resolvedApprovalIds.contains(approval.approvalId))
      .toList(growable: false);
  final busy = session.status.isBusy;
  final resolvedMessages = busy
      ? mergeBusyTimelineMessages(messages, existing.messages)
      : messages;
  // GET covers approvals already known when the request started. Only WS
  // approvals that arrived during the request can supplement that snapshot.
  final localApprovals = approvalIdsAtRequest == null
      ? (busy ? existing.pendingApprovals : const <PendingApprovalItem>[])
      : existing.pendingApprovals.where(
          (approval) => !approvalIdsAtRequest.contains(approval.approvalId),
        );
  final resolvedApprovals = mergePendingApprovals(
    approvals,
    localApprovals.where(
      (approval) => !resolvedApprovalIds.contains(approval.approvalId),
    ),
  );
  final pendingToolIds = {
    for (final item in resolvedApprovals)
      if (item.toolCallId.isNotEmpty) item.toolCallId,
  };
  final syncedMessages = pendingToolIds.isEmpty
      ? resolvedMessages
      : resolvedMessages
            .map(
              (msg) => msg.toolCalls.isEmpty
                  ? msg
                  : msg.copyWith(
                      toolCalls: msg.toolCalls
                          .map(
                            (call) =>
                                call.status == 'running' &&
                                    pendingToolIds.contains(call.id)
                                ? call.copyWith(status: 'pending_approval')
                                : call,
                          )
                          .toList(growable: false),
                    ),
            )
            .toList(growable: false);
  return SessionChatState(
    messages: syncedMessages,
    pendingApprovals: resolvedApprovals,
    queue: queueAtRequest != null && !identical(queueAtRequest, existing.queue)
        ? existing.queue
        : SessionQueueSnapshot.fromJson(data['queue'] as Map<String, dynamic>?),
    activity: busy ? existing.activity : null,
    retryAttempt: busy ? existing.retryAttempt : null,
    compacting: existing.compacting,
    compactionError: existing.compactionError,
    contextOverflow:
        (busy && existing.contextOverflow) ||
        hasActiveContextOverflow(session, syncedMessages),
    loading: false,
  );
}

({String text, List<ComposerAttachment> attachments})? buildRetryUserPayload(
  List<TimelineMessageItem> messages,
) {
  for (var i = messages.length - 1; i >= 0; i--) {
    final msg = messages[i];
    final hasImage = msg.attachments.any(
      (attachment) =>
          attachment.kind == 'image' && attachment.imageBytes != null,
    );
    if (msg.role != 'user' || (msg.text.trim().isEmpty && !hasImage)) {
      continue;
    }
    final attachments = <ComposerAttachment>[];
    for (var index = 0; index < msg.attachments.length; index++) {
      final attachment = msg.attachments[index];
      final imageBytes = attachment.kind == 'image'
          ? attachment.imageBytes
          : null;
      if (imageBytes == null) continue;
      attachments.add(
        ComposerAttachment.fromBytes(
          id: '${msg.id}-$index',
          name: attachment.name,
          mimeType: attachment.mimeType,
          bytes: imageBytes,
        ),
      );
    }
    return (text: msg.text, attachments: attachments);
  }
  return null;
}

List<TimelineMessageItem> mergeBusyTimelineMessages(
  List<TimelineMessageItem> serverMessages,
  List<TimelineMessageItem> localMessages,
) {
  final serverIndices = <String, int>{
    for (var index = 0; index < serverMessages.length; index++)
      serverMessages[index].id: index,
  };
  final localById = {for (final message in localMessages) message.id: message};
  final localOnlyBeforeServer = <int, List<TimelineMessageItem>>{};
  var nextServerIndex = -1;
  for (var index = localMessages.length - 1; index >= 0; index--) {
    final local = localMessages[index];
    final sharedIndex = serverIndices[local.id];
    if (sharedIndex != null) {
      nextServerIndex = sharedIndex;
      continue;
    }
    localOnlyBeforeServer.putIfAbsent(nextServerIndex, () => []).add(local);
  }

  final merged = <TimelineMessageItem>[];
  for (var index = 0; index < serverMessages.length; index++) {
    merged.addAll((localOnlyBeforeServer[index] ?? const []).reversed);
    final server = serverMessages[index];
    final local = localById[server.id];
    merged.add(local == null ? server : _mergeLocalMessage(local, server));
  }
  merged.addAll((localOnlyBeforeServer[-1] ?? const []).reversed);
  return merged;
}

List<PendingApprovalItem> mergePendingApprovals(
  List<PendingApprovalItem> serverApprovals,
  Iterable<PendingApprovalItem> localApprovals,
) {
  final merged = [...serverApprovals];
  final knownIds = merged.map((item) => item.approvalId).toSet();
  for (final local in localApprovals) {
    if (knownIds.add(local.approvalId)) merged.add(local);
  }
  return merged;
}

TimelineMessageItem _mergeLocalMessage(
  TimelineMessageItem local,
  TimelineMessageItem server,
) {
  return TimelineMessageItem(
    id: server.id,
    role: server.role,
    text: local.text.length >= server.text.length ? local.text : server.text,
    displayText: _preferNonEmpty(local.displayText, server.displayText),
    thinking: _preferLonger(local.thinking, server.thinking),
    timestamp: server.timestamp.isNotEmpty ? server.timestamp : local.timestamp,
    modelProvider: server.modelProvider ?? local.modelProvider,
    modelId: server.modelId ?? local.modelId,
    thinkingLevel: server.thinkingLevel ?? local.thinkingLevel,
    durationMs: server.durationMs ?? local.durationMs,
    usage: server.usage ?? local.usage,
    assistantId: server.assistantId ?? local.assistantId,
    assistantName: server.assistantName ?? local.assistantName,
    stopReason: server.stopReason ?? local.stopReason,
    errorMessage: server.errorMessage ?? local.errorMessage,
    toolCalls: _mergeToolCalls(local.toolCalls, server.toolCalls),
    attachments: local.attachments.length >= server.attachments.length
        ? local.attachments
        : server.attachments,
    fileRefs: local.fileRefs.length >= server.fileRefs.length
        ? local.fileRefs
        : server.fileRefs,
  );
}

List<ToolCallItem> _mergeToolCalls(
  List<ToolCallItem> localCalls,
  List<ToolCallItem> serverCalls,
) {
  final merged = [...localCalls];
  for (final server in serverCalls) {
    final index = merged.indexWhere((call) => call.id == server.id);
    if (index == -1) {
      merged.add(server);
    } else {
      final local = merged[index];
      final localIsTerminal = !isActiveToolCallStatus(local.status);
      final serverIsTerminal = !isActiveToolCallStatus(server.status);
      if (!localIsTerminal && serverIsTerminal) {
        merged[index] = server.copyWith(
          output: server.output ?? local.output,
          durationMs: server.durationMs ?? local.durationMs,
        );
      } else if (localIsTerminal &&
          (local.status == 'denied' || local.status == 'cancelled') &&
          local.output == null &&
          server.output != null) {
        merged[index] = local.copyWith(
          output: server.output,
          isError: server.isError,
          truncated: server.truncated,
          durationMs: server.durationMs ?? local.durationMs,
        );
      } else if (local.status == 'running' &&
          server.status == 'pending_approval') {
        merged[index] = server;
      } else if (!localIsTerminal && local.output == null) {
        merged[index] = server.status == 'running'
            ? server.copyWith(status: local.status)
            : server;
      }
    }
  }
  return merged;
}

String? _preferLonger(String? local, String? server) {
  if ((local?.length ?? 0) >= (server?.length ?? 0)) return local ?? server;
  return server;
}

String? _preferNonEmpty(String? local, String? server) {
  if (local != null && local.isNotEmpty) return local;
  return server;
}
