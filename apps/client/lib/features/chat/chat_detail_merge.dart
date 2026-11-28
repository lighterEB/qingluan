import 'chat_models.dart';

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
  List<PendingApprovalItem> localApprovals,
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
      final localIsTerminal = local.status != 'running';
      final serverIsTerminal = server.status != 'running';
      if (!localIsTerminal && serverIsTerminal) {
        merged[index] = server.copyWith(output: server.output ?? local.output);
      } else if (!localIsTerminal && local.output == null) {
        merged[index] = server;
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
