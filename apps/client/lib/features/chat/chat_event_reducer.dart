import 'chat_models.dart';

class SessionChatState {
  const SessionChatState({
    this.messages = const [],
    this.pendingApprovals = const [],
    this.retryNotice,
    this.compacting = false,
    this.compactionNotice,
    this.compactionError,
    this.contextOverflow = false,
    this.loading = false,
  });

  final List<TimelineMessageItem> messages;
  final List<PendingApprovalItem> pendingApprovals;
  final String? retryNotice;
  final bool compacting;
  final String? compactionNotice;
  final String? compactionError;
  final bool contextOverflow;
  final bool loading;

  SessionChatState copyWith({
    List<TimelineMessageItem>? messages,
    List<PendingApprovalItem>? pendingApprovals,
    String? retryNotice,
    bool clearRetry = false,
    bool? compacting,
    String? compactionNotice,
    bool clearCompactionNotice = false,
    String? compactionError,
    bool clearCompactionError = false,
    bool? contextOverflow,
    bool? loading,
  }) {
    return SessionChatState(
      messages: messages ?? this.messages,
      pendingApprovals: pendingApprovals ?? this.pendingApprovals,
      retryNotice: clearRetry ? null : (retryNotice ?? this.retryNotice),
      compacting: compacting ?? this.compacting,
      compactionNotice: clearCompactionNotice
          ? null
          : (compactionNotice ?? this.compactionNotice),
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
    case 'message.start':
      final msg = TimelineMessageItem.fromJson(
        event['message'] as Map<String, dynamic>,
      );
      return current.copyWith(messages: [...current.messages, msg]);
    case 'message.delta':
      final msgId = event['messageId'] as String?;
      final kind = event['kind'] as String?;
      final delta = event['delta'] as String? ?? '';
      if (msgId == null || delta.isEmpty) return current;
      final next = current.messages
          .map((m) {
            if (m.id != msgId) return m;
            if (kind == 'thinking') {
              return m.copyWith(thinking: '${m.thinking ?? ''}$delta');
            }
            return m.copyWith(text: '${m.text}$delta');
          })
          .toList(growable: false);
      return current.copyWith(messages: next);
    case 'message.complete':
      final completed = TimelineMessageItem.fromJson(
        event['message'] as Map<String, dynamic>,
      );
      final overflow =
          current.contextOverflow ||
          isContextOverflowErrorMessage(completed.errorMessage);
      final idx = current.messages.indexWhere((m) => m.id == completed.id);
      if (idx == -1) {
        return current.copyWith(
          messages: [...current.messages, completed],
          contextOverflow: overflow,
        );
      }
      final existing = current.messages[idx];
      final merged = completed.copyWith(toolCalls: existing.toolCalls);
      final next = [...current.messages];
      next[idx] = merged;
      return current.copyWith(messages: next, contextOverflow: overflow);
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
          status: isError ? 'failed' : 'completed',
        ),
      );
    case 'approval.requested':
      final item = PendingApprovalItem.fromJson(
        event['approval'] as Map<String, dynamic>,
      );
      if (current.pendingApprovals.any(
        (a) => a.approvalId == item.approvalId,
      )) {
        return current;
      }
      return current.copyWith(
        pendingApprovals: [...current.pendingApprovals, item],
      );
    case 'approval.resolved':
      final approvalId = event['approvalId'] as String?;
      return current.copyWith(
        pendingApprovals: current.pendingApprovals
            .where((a) => a.approvalId != approvalId)
            .toList(growable: false),
      );
    case 'session.retry':
      final phase = event['phase'] as String?;
      if (phase == 'start') {
        final attempt = event['attempt'] as int? ?? 1;
        final max = event['maxAttempts'] as int? ?? 1;
        return current.copyWith(retryNotice: '请求失败，正在第 $attempt/$max 次重试…');
      }
      return current.copyWith(clearRetry: true);
    case 'session.compaction':
      return _reduceCompactionEvent(current, event);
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
    return current.copyWith(
      compacting: true,
      compactionNotice: '正在压缩上下文…',
      clearCompactionError: true,
    );
  }
  if (phase == 'end') {
    final aborted = event['aborted'] as bool? ?? false;
    final errorMessage = event['errorMessage'] as String?;
    if (errorMessage != null && errorMessage.isNotEmpty) {
      return current.copyWith(
        compacting: false,
        clearCompactionNotice: true,
        compactionError: errorMessage,
      );
    }
    if (aborted) {
      return current.copyWith(compacting: false, clearCompactionNotice: true);
    }
    return current.copyWith(
      compacting: false,
      clearCompactionNotice: true,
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
  final call = ToolCallItem.fromJson(event['toolCall'] as Map<String, dynamic>);
  final msgId = event['messageId'] as String? ?? '';
  final messages = [...current.messages];
  var targetIndex = messages.lastIndexWhere((m) => m.id == msgId);
  if (targetIndex == -1) {
    targetIndex = messages.lastIndexWhere((m) => m.role == 'assistant');
  }
  if (targetIndex == -1) return current;
  final target = messages[targetIndex];
  messages[targetIndex] = target.copyWith(
    toolCalls: [...target.toolCalls, call],
  );
  return current.copyWith(messages: messages);
}

SessionChatState _updateToolCall(
  SessionChatState current,
  String toolCallId,
  ToolCallItem Function(ToolCallItem) update,
) {
  if (toolCallId.isEmpty) return current;
  final messages = current.messages
      .map((m) {
        if (!m.toolCalls.any((c) => c.id == toolCallId)) return m;
        final nextCalls = m.toolCalls
            .map((c) => c.id == toolCallId ? update(c) : c)
            .toList(growable: false);
        return m.copyWith(toolCalls: nextCalls);
      })
      .toList(growable: false);
  return current.copyWith(messages: messages);
}
