import 'dart:convert';
import 'dart:typed_data';

class TimelineMessageUsage {
  const TimelineMessageUsage({
    required this.input,
    required this.output,
    this.cacheRead = 0,
    this.cacheWrite = 0,
    this.reasoning,
    required this.totalTokens,
  });

  final int input;
  final int output;
  final int cacheRead;
  final int cacheWrite;
  final int? reasoning;
  final int totalTokens;

  static TimelineMessageUsage? tryFromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final input = json['input'];
    final output = json['output'];
    final total = json['totalTokens'];
    if (input is! int || output is! int || total is! int) return null;
    return TimelineMessageUsage(
      input: input,
      output: output,
      cacheRead: json['cacheRead'] as int? ?? 0,
      cacheWrite: json['cacheWrite'] as int? ?? 0,
      reasoning: json['reasoning'] as int?,
      totalTokens: total,
    );
  }
}

class SessionActivitySnapshot {
  const SessionActivitySnapshot({
    required this.phase,
    this.toolName,
    this.modelProvider,
    this.modelId,
    this.thinkingLevel,
  });

  final String phase;
  final String? toolName;
  final String? modelProvider;
  final String? modelId;
  final String? thinkingLevel;

  factory SessionActivitySnapshot.fromJson(Map<String, dynamic> json) {
    return SessionActivitySnapshot(
      phase: json['phase'] as String? ?? '',
      toolName: json['toolName'] as String?,
      modelProvider: json['modelProvider'] as String?,
      modelId: json['modelId'] as String?,
      thinkingLevel: json['thinkingLevel'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SessionActivitySnapshot &&
      other.phase == phase &&
      other.toolName == toolName &&
      other.modelProvider == modelProvider &&
      other.modelId == modelId &&
      other.thinkingLevel == thinkingLevel;

  @override
  int get hashCode =>
      Object.hash(phase, toolName, modelProvider, modelId, thinkingLevel);
}

class ToolCallItem {
  const ToolCallItem({
    required this.id,
    required this.name,
    required this.input,
    this.output,
    this.isError = false,
    this.truncated = false,
    this.durationMs,
    this.autoApproved = false,
    this.autoApprovalReason,
    required this.status,
  });

  final String id;
  final String name;
  final Map<String, dynamic> input;
  final String? output;
  final bool isError;
  final bool truncated;
  final int? durationMs;
  final bool autoApproved;
  final String? autoApprovalReason;
  final String status;

  bool get isSuccessful => status == 'completed' && !isError;

  factory ToolCallItem.fromJson(Map<String, dynamic> json) {
    return ToolCallItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      input: (json['input'] as Map<String, dynamic>?) ?? const {},
      output: json['output'] as String?,
      isError: json['isError'] as bool? ?? false,
      truncated: json['truncated'] as bool? ?? false,
      durationMs: json['durationMs'] as int?,
      autoApproved: json['autoApproved'] as bool? ?? false,
      autoApprovalReason: json['autoApprovalReason'] as String?,
      status: json['status'] as String? ?? 'running',
    );
  }

  ToolCallItem copyWith({
    String? output,
    bool? isError,
    bool? truncated,
    int? durationMs,
    bool? autoApproved,
    String? autoApprovalReason,
    String? status,
  }) {
    return ToolCallItem(
      id: id,
      name: name,
      input: input,
      output: output ?? this.output,
      isError: isError ?? this.isError,
      truncated: truncated ?? this.truncated,
      durationMs: durationMs ?? this.durationMs,
      autoApproved: autoApproved ?? this.autoApproved,
      autoApprovalReason: autoApprovalReason ?? this.autoApprovalReason,
      status: status ?? this.status,
    );
  }
}

class TimelineMessageItem {
  const TimelineMessageItem({
    required this.id,
    required this.role,
    required this.text,
    this.displayText,
    this.thinking,
    required this.timestamp,
    this.modelProvider,
    this.modelId,
    this.thinkingLevel,
    this.durationMs,
    this.usage,
    this.assistantId,
    this.assistantName,
    this.stopReason,
    this.errorMessage,
    this.toolCalls = const [],
    this.attachments = const [],
    this.fileRefs = const [],
  });

  final String id;
  final String role;
  final String text;
  final String? displayText;
  final String? thinking;
  final String timestamp;
  final String? modelProvider;
  final String? modelId;
  final String? thinkingLevel;
  final int? durationMs;
  final TimelineMessageUsage? usage;
  final String? assistantId;
  final String? assistantName;
  final String? stopReason;
  final String? errorMessage;
  final List<ToolCallItem> toolCalls;
  final List<TimelineAttachmentItem> attachments;
  final List<String> fileRefs;

  bool get isAborted => stopReason == 'aborted';
  bool get hasError =>
      stopReason == 'error' ||
      (!isAborted && errorMessage != null && errorMessage!.isNotEmpty);

  factory TimelineMessageItem.fromJson(Map<String, dynamic> json) {
    final calls = (json['toolCalls'] as List<dynamic>? ?? const [])
        .map((e) => ToolCallItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    final attachments = (json['attachments'] as List<dynamic>? ?? const [])
        .map((e) => TimelineAttachmentItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    return TimelineMessageItem(
      id: json['id'] as String? ?? '',
      role: json['role'] as String? ?? 'assistant',
      text: json['text'] as String? ?? '',
      displayText: json['displayText'] as String?,
      thinking: json['thinking'] as String?,
      timestamp: json['timestamp'] as String? ?? '',
      modelProvider: json['modelProvider'] as String?,
      modelId: json['modelId'] as String?,
      thinkingLevel: json['thinkingLevel'] as String?,
      durationMs: json['durationMs'] as int?,
      usage: TimelineMessageUsage.tryFromJson(
        json['usage'] as Map<String, dynamic>?,
      ),
      assistantId: json['assistantId'] as String?,
      assistantName: json['assistantName'] as String?,
      stopReason: json['stopReason'] as String?,
      errorMessage: json['errorMessage'] as String?,
      toolCalls: calls,
      attachments: attachments,
      fileRefs: (json['fileRefs'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(growable: false),
    );
  }

  TimelineMessageItem copyWith({
    String? text,
    String? displayText,
    String? thinking,
    String? thinkingLevel,
    int? durationMs,
    TimelineMessageUsage? usage,
    String? stopReason,
    String? errorMessage,
    List<ToolCallItem>? toolCalls,
    List<TimelineAttachmentItem>? attachments,
    List<String>? fileRefs,
  }) {
    return TimelineMessageItem(
      id: id,
      role: role,
      text: text ?? this.text,
      displayText: displayText ?? this.displayText,
      thinking: thinking ?? this.thinking,
      timestamp: timestamp,
      modelProvider: modelProvider,
      modelId: modelId,
      thinkingLevel: thinkingLevel ?? this.thinkingLevel,
      durationMs: durationMs ?? this.durationMs,
      usage: usage ?? this.usage,
      assistantId: assistantId,
      assistantName: assistantName,
      stopReason: stopReason ?? this.stopReason,
      errorMessage: errorMessage ?? this.errorMessage,
      toolCalls: toolCalls ?? this.toolCalls,
      attachments: attachments ?? this.attachments,
      fileRefs: fileRefs ?? this.fileRefs,
    );
  }
}

class TimelineAttachmentItem {
  TimelineAttachmentItem({
    required this.name,
    required this.kind,
    required this.mimeType,
    this.data,
    required this.size,
  });

  final String name;
  final String kind;
  final String mimeType;
  final String? data;
  final int size;
  late final Uint8List? imageBytes = _decodeImageBytes();

  factory TimelineAttachmentItem.fromJson(Map<String, dynamic> json) {
    return TimelineAttachmentItem(
      name: json['name'] as String? ?? '',
      kind: json['kind'] as String? ?? 'text',
      mimeType: json['mimeType'] as String? ?? 'text/plain',
      data: json['data'] as String?,
      size: json['size'] as int? ?? 0,
    );
  }

  Uint8List? _decodeImageBytes() {
    final encoded = data;
    if (kind != 'image' || encoded == null) return null;
    try {
      return base64Decode(encoded);
    } on FormatException {
      return null;
    }
  }
}

class PendingApprovalItem {
  const PendingApprovalItem({
    required this.approvalId,
    required this.sessionId,
    required this.toolCallId,
    required this.toolName,
    required this.input,
    required this.summary,
    required this.isHighRisk,
    this.isRedline = false,
    this.suggestedWhitelistPattern,
    this.suggestedWhitelistKind,
    this.cwd,
    this.approvalPolicy,
    required this.createdAt,
  });

  final String approvalId;
  final String sessionId;
  final String toolCallId;
  final String toolName;
  final Map<String, dynamic> input;
  final String summary;
  final bool isHighRisk;
  final bool isRedline;
  final String? suggestedWhitelistPattern;
  final String? suggestedWhitelistKind;
  final String? cwd;
  final String? approvalPolicy;
  final String createdAt;

  factory PendingApprovalItem.fromJson(Map<String, dynamic> json) {
    return PendingApprovalItem(
      approvalId: json['approvalId'] as String,
      sessionId: json['sessionId'] as String,
      toolCallId: json['toolCallId'] as String? ?? '',
      toolName: json['toolName'] as String? ?? '',
      input: (json['input'] as Map<String, dynamic>?) ?? const {},
      summary: json['summary'] as String? ?? '',
      isHighRisk: json['isHighRisk'] as bool? ?? true,
      isRedline: json['isRedline'] as bool? ?? false,
      suggestedWhitelistPattern: json['suggestedWhitelistPattern'] as String?,
      suggestedWhitelistKind: json['suggestedWhitelistKind'] as String?,
      cwd: json['cwd'] as String?,
      approvalPolicy: json['approvalPolicy'] as String?,
      createdAt: json['createdAt'] as String? ?? '',
    );
  }
}

class CommandMenuItem {
  const CommandMenuItem({
    required this.name,
    required this.command,
    required this.description,
    required this.source,
    required this.available,
    this.scope,
    this.argHint,
  });

  final String name;
  final String command;
  final String description;
  final String source;
  final String? scope;
  final String? argHint;
  final bool available;

  factory CommandMenuItem.fromJson(Map<String, dynamic> json) {
    return CommandMenuItem(
      name: json['name'] as String? ?? '',
      command: json['command'] as String? ?? '',
      description: json['description'] as String? ?? '',
      source: json['source'] as String? ?? '',
      scope: json['scope'] as String?,
      argHint: json['argHint'] as String?,
      available: json['available'] as bool? ?? false,
    );
  }
}
