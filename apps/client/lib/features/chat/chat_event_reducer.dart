import 'chat_delta_buffer.dart';
import 'chat_models.dart';
import 'session_queue.dart';

typedef SessionRetryAttempt = ({int attempt, int maxAttempts});

class SessionChatState {
  const SessionChatState({
    this.messages = const [],
    this.pendingApprovals = const [],
    this.queue = const SessionQueueSnapshot(),
    this.activity,
    this.retryAttempt,
    this.compacting = false,
    this.compactionError,
    this.contextOverflow = false,
    this.loading = false,
  });

  final List<TimelineMessageItem> messages;
  final List<PendingApprovalItem> pendingApprovals;
  final SessionQueueSnapshot queue;
  final SessionActivitySnapshot? activity;
  final SessionRetryAttempt? retryAttempt;
  final bool compacting;
  final String? compactionError;
  final bool contextOverflow;
  final bool loading;

  SessionChatState copyWith({
    List<TimelineMessageItem>? messages,
    List<PendingApprovalItem>? pendingApprovals,
    SessionQueueSnapshot? queue,
    SessionActivitySnapshot? activity,
    bool clearActivity = false,
    SessionRetryAttempt? retryAttempt,
    bool clearRetry = false,
    bool? compacting,
    String? compactionError,
    bool clearCompactionError = false,
    bool? contextOverflow,
    bool? loading,
  }) {
    return SessionChatState(
      messages: messages ?? this.messages,
      pendingApprovals: pendingApprovals ?? this.pendingApprovals,
      queue: queue ?? this.queue,
      activity: clearActivity ? null : (activity ?? this.activity),
      retryAttempt: clearRetry ? null : (retryAttempt ?? this.retryAttempt),
      compacting: compacting ?? this.compacting,
      compactionError: clearCompactionError
          ? null
          : (compactionError ?? this.compactionError),
      contextOverflow: contextOverflow ?? this.contextOverflow,
      loading: loading ?? this.loading,
    );
  }
}

bool isContextOverflowErrorMessage(String? message) {
  if (message == null || message.trim().isEmpty) return false;
  final lower = message.toLowerCase();
  return lower.contains('context_length') ||
      lower.contains('context window') ||
      lower.contains('maximum context') ||
      lower.contains('too many tokens') ||
      lower.contains('token limit') ||
      lower.contains('prompt is too long') ||
      lower.contains('上下文超限');
}

SessionChatState reduceChatSessionEvent(
  SessionChatState current,
  Map<String, dynamic> event,
) {
  final type = event['type'] as String?;
  switch (type) {
    case 'session.queue':
      return current.copyWith(
        queue: SessionQueueSnapshot.fromJson(
          event['queue'] as Map<String, dynamic>?,
        ),
      );
    case 'session.activity':
      final nextActivity = SessionActivitySnapshot.fromJson(event);
      return nextActivity == current.activity
          ? current
          : current.copyWith(activity: nextActivity);
    case 'message.start':
    case 'message.delta':
    case 'message.complete':
      return _reduceMessageEvent(current, type!, event);
    case 'tool.start':
      return _appendToolCall(current, event);
    case 'tool.update':
      return _updateToolCall(
        current,
        event['toolCallId'] as String? ?? '',
        (call) => call.copyWith(output: event['output'] as String? ?? ''),
      );
    case 'tool.end':
      final isError = event['isError'] as bool? ?? false;
      return _updateToolCall(
        current,
        event['toolCallId'] as String? ?? '',
        (call) => call.copyWith(
          output: event['output'] as String? ?? '',
          isError: isError,
          truncated: event['truncated'] as bool? ?? false,
          durationMs: event['durationMs'] as int?,
          status: (call.status == 'denied' || call.status == 'cancelled')
              ? call.status
              : (isError ? 'failed' : 'completed'),
        ),
        allowBlocked: true,
      );
    case 'tool.auto_approved':
      return _updateToolCall(
        current,
        event['toolCallId'] as String? ?? '',
        (call) => call.copyWith(
          autoApproved: true,
          autoApprovalReason: event['reason'] as String? ?? '',
        ),
        allowBlocked: true,
      );
    case 'approval.requested':
    case 'approval.resolved':
    case 'session.retry':
      return _reduceApprovalAndRetryEvent(current, type!, event);
    case 'session.compaction':
      return _reduceCompactionEvent(current, event);
    default:
      return current;
  }
}

SessionChatState applyCoalescedDeltas(
  SessionChatState current,
  Iterable<CoalescedDelta> deltas,
) {
  List<TimelineMessageItem>? updated;
  var activity = current.activity;
  for (final item in deltas) {
    if (item.delta.isEmpty) continue;
    final list = updated ?? current.messages;
    final index = list.lastIndexWhere((m) => m.id == item.messageId);
    if (index == -1) continue;
    final target = list[index];
    if (target.stopReason != null || target.errorMessage != null) continue;
    updated ??= [...current.messages];
    updated[index] = item.kind == 'thinking'
        ? target.copyWith(thinking: '${target.thinking ?? ''}${item.delta}')
        : target.copyWith(text: '${target.text}${item.delta}');
    final phase = item.kind == 'thinking' ? 'thinking' : 'responding';
    if (activity?.phase != phase) {
      activity = SessionActivitySnapshot(
        phase: phase,
        modelProvider: activity?.modelProvider ?? target.modelProvider,
        modelId: activity?.modelId ?? target.modelId,
        thinkingLevel: activity?.thinkingLevel ?? target.thinkingLevel,
      );
    }
  }
  if (updated == null) return current;
  return current.copyWith(messages: updated, activity: activity);
}

SessionChatState _reduceMessageEvent(
  SessionChatState current,
  String type,
  Map<String, dynamic> event,
) {
  switch (type) {
    case 'message.start':
      final msg = TimelineMessageItem.fromJson(
        event['message'] as Map<String, dynamic>,
      );
      if (current.messages.any((existing) => existing.id == msg.id)) {
        return current;
      }
      return current.copyWith(messages: [...current.messages, msg]);
    case 'message.delta':
      final msgId = event['messageId'] as String?;
      final kind = event['kind'] as String? ?? 'text';
      final delta = event['delta'] as String? ?? '';
      if (msgId == null || delta.isEmpty) return current;
      return applyCoalescedDeltas(current, [
        (sessionId: '', messageId: msgId, kind: kind, delta: delta),
      ]);
    case 'message.complete':
      final completed = TimelineMessageItem.fromJson(
        event['message'] as Map<String, dynamic>,
      );
      final overflow =
          current.contextOverflow ||
          (!completed.isAborted &&
              isContextOverflowErrorMessage(completed.errorMessage));
      final pendingIds = _pendingToolCallIds(current.pendingApprovals);
      final normalizedCalls = _applyPendingStatus(
        completed.toolCalls,
        pendingIds,
      );
      final idx = current.messages.indexWhere((m) => m.id == completed.id);
      if (idx == -1) {
        return current.copyWith(
          messages: [
            ...current.messages,
            completed.copyWith(toolCalls: normalizedCalls),
          ],
          contextOverflow: overflow,
        );
      }
      final existing = current.messages[idx];
      final merged = completed.copyWith(
        toolCalls: _mergeCompletedToolCalls(
          existing.toolCalls,
          normalizedCalls,
        ),
      );
      final next = [...current.messages];
      next[idx] = merged;
      return current.copyWith(messages: next, contextOverflow: overflow);
    default:
      return current;
  }
}

SessionChatState _reduceApprovalAndRetryEvent(
  SessionChatState current,
  String type,
  Map<String, dynamic> event,
) {
  switch (type) {
    case 'approval.requested':
      final item = PendingApprovalItem.fromJson(
        event['approval'] as Map<String, dynamic>,
      );
      final nextState = _updateToolCall(
        current,
        item.toolCallId,
        (call) => call.copyWith(status: 'pending_approval'),
      );
      if (nextState.pendingApprovals.any(
        (a) => a.approvalId == item.approvalId,
      )) {
        return nextState;
      }
      return nextState.copyWith(
        pendingApprovals: [...nextState.pendingApprovals, item],
      );
    case 'approval.resolved':
      final approvalId = event['approvalId'] as String?;
      final decision = event['decision'] as String?;
      final matched = current.pendingApprovals
          .where((a) => a.approvalId == approvalId)
          .firstOrNull;
      final toolCallId =
          (event['toolCallId'] as String?) ?? matched?.toolCallId ?? '';
      var nextState = current.copyWith(
        pendingApprovals: current.pendingApprovals
            .where((a) => a.approvalId != approvalId)
            .toList(growable: false),
      );
      final nextToolStatus = switch (decision) {
        'allow' => 'running',
        'deny' => 'denied',
        'cancelled' => 'cancelled',
        _ => null,
      };
      if (toolCallId.isNotEmpty && nextToolStatus != null) {
        nextState = _updateToolCall(
          nextState,
          toolCallId,
          (call) => call.copyWith(status: nextToolStatus),
        );
      }
      return nextState;
    case 'session.retry':
      final phase = event['phase'] as String?;
      if (phase == 'start') {
        final attempt = event['attempt'] as int? ?? 1;
        final max = event['maxAttempts'] as int? ?? 1;
        return current.copyWith(
          messages: _withoutRetryErrors(current.messages),
          retryAttempt: (attempt: attempt, maxAttempts: max),
        );
      }
      return current.copyWith(clearRetry: true);
    default:
      return current;
  }
}

SessionChatState _reduceCompactionEvent(
  SessionChatState current,
  Map<String, dynamic> event,
) {
  final phase = event['phase'] as String?;
  if (phase == 'start') {
    return current.copyWith(compacting: true, clearCompactionError: true);
  }
  if (phase == 'end') {
    final aborted = event['aborted'] as bool? ?? false;
    final errorMessage = event['errorMessage'] as String?;
    if (errorMessage != null && errorMessage.isNotEmpty) {
      return current.copyWith(compacting: false, compactionError: errorMessage);
    }
    if (aborted) {
      return current.copyWith(compacting: false);
    }
    return current.copyWith(
      compacting: false,
      clearCompactionError: true,
      contextOverflow: false,
    );
  }
  return current;
}

SessionChatState _appendToolCall(
  SessionChatState current,
  Map<String, dynamic> event,
) {
  var call = ToolCallItem.fromJson(event['toolCall'] as Map<String, dynamic>);
  if (call.status == 'running' &&
      _pendingToolCallIds(current.pendingApprovals).contains(call.id)) {
    call = call.copyWith(status: 'pending_approval');
  }
  final msgId = event['messageId'] as String? ?? '';
  final messages = [...current.messages];
  var targetIndex = messages.lastIndexWhere((m) => m.id == msgId);
  if (targetIndex == -1) {
    targetIndex = messages.lastIndexWhere((m) => m.role == 'assistant');
  }
  if (targetIndex == -1) return current;
  final target = messages[targetIndex];
  final callIndex = target.toolCalls.indexWhere((item) => item.id == call.id);
  final calls = [...target.toolCalls];
  if (callIndex == -1) {
    calls.add(call);
  } else {
    calls[callIndex] = _mergeToolCall(calls[callIndex], call);
  }
  messages[targetIndex] = target.copyWith(toolCalls: calls);
  return current.copyWith(messages: messages);
}

Set<String> _pendingToolCallIds(List<PendingApprovalItem> approvals) => {
  for (final item in approvals)
    if (item.toolCallId.isNotEmpty) item.toolCallId,
};

List<ToolCallItem> _applyPendingStatus(
  List<ToolCallItem> calls,
  Set<String> pendingIds,
) {
  if (pendingIds.isEmpty || calls.isEmpty) return calls;
  return calls
      .map(
        (call) => call.status == 'running' && pendingIds.contains(call.id)
            ? call.copyWith(status: 'pending_approval')
            : call,
      )
      .toList(growable: false);
}

bool isActiveToolCallStatus(String status) =>
    status == 'running' || status == 'pending_approval';

List<ToolCallItem> _mergeCompletedToolCalls(
  List<ToolCallItem> existing,
  List<ToolCallItem> completed,
) {
  final calls = [...existing];
  for (final incoming in completed) {
    final index = calls.indexWhere((item) => item.id == incoming.id);
    if (index == -1) {
      calls.add(incoming);
    } else {
      final current = calls[index];
      calls[index] = current.output != null || current.status != 'running'
          ? current
          : incoming;
    }
  }
  return calls;
}

ToolCallItem _mergeToolCall(ToolCallItem existing, ToolCallItem incoming) {
  final hasResolvedState =
      existing.output != null || !isActiveToolCallStatus(existing.status);
  return ToolCallItem(
    id: existing.id,
    name: existing.name.isNotEmpty ? existing.name : incoming.name,
    input: existing.input.isNotEmpty ? existing.input : incoming.input,
    output: existing.output ?? incoming.output,
    isError: hasResolvedState ? existing.isError : incoming.isError,
    truncated: hasResolvedState ? existing.truncated : incoming.truncated,
    durationMs: existing.durationMs ?? incoming.durationMs,
    autoApproved: existing.autoApproved || incoming.autoApproved,
    autoApprovalReason:
        existing.autoApprovalReason ?? incoming.autoApprovalReason,
    status: existing.status == 'running' ? incoming.status : existing.status,
  );
}

SessionChatState _updateToolCall(
  SessionChatState current,
  String toolCallId,
  ToolCallItem Function(ToolCallItem) update, {
  bool allowBlocked = false,
}) {
  if (toolCallId.isEmpty) return current;
  final messages = current.messages
      .map((m) {
        if (!m.toolCalls.any((c) => c.id == toolCallId)) return m;
        final nextCalls = m.toolCalls
            .map((c) {
              if (c.id != toolCallId) return c;
              final canUpdate =
                  isActiveToolCallStatus(c.status) ||
                  (allowBlocked &&
                      (c.status == 'denied' || c.status == 'cancelled'));
              return canUpdate ? update(c) : c;
            })
            .toList(growable: false);
        return m.copyWith(toolCalls: nextCalls);
      })
      .toList(growable: false);
  return current.copyWith(messages: messages);
}

/// 自动重试会把每次失败的瞬时消息留在流中，重试开始时清理末尾的纯错误消息，
/// 只保留最终结果；包含正文或工具记录的消息不在此清理。
List<TimelineMessageItem> _withoutRetryErrors(
  List<TimelineMessageItem> messages,
) {
  var end = messages.length;
  while (end > 0) {
    final msg = messages[end - 1];
    final transient =
        msg.role == 'assistant' &&
        msg.hasError &&
        msg.text.trim().isEmpty &&
        (msg.thinking?.trim().isEmpty ?? true) &&
        msg.toolCalls.isEmpty &&
        msg.attachments.isEmpty;
    if (!transient) break;
    end--;
  }
  return end == messages.length ? messages : messages.sublist(0, end);
}
