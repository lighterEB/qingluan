import '../chat/attachment_models.dart';
import '../workspace/workspace_models.dart';

enum SessionRunStatus {
  idle,
  running,
  waitingApproval,
  stopping,
  stopped,
  completed,
  failed;

  static SessionRunStatus fromWire(String? raw) {
    return switch (raw) {
      'running' => SessionRunStatus.running,
      'waiting_approval' => SessionRunStatus.waitingApproval,
      'stopping' => SessionRunStatus.stopping,
      'stopped' => SessionRunStatus.stopped,
      'completed' => SessionRunStatus.completed,
      'failed' => SessionRunStatus.failed,
      _ => SessionRunStatus.idle,
    };
  }

  bool get isBusy =>
      this == SessionRunStatus.running ||
      this == SessionRunStatus.waitingApproval ||
      this == SessionRunStatus.stopping;
}

class SessionSummary {
  const SessionSummary({
    required this.id,
    required this.title,
    required this.workspaceId,
    required this.cwd,
    required this.archived,
    required this.modelProvider,
    required this.modelId,
    required this.thinkingLevel,
    required this.assistantId,
    required this.parentSessionId,
    required this.createdAt,
    required this.updatedAt,
    required this.status,
    required this.errorMessage,
    required this.workspaceMissing,
    required this.pendingApprovalsCount,
    this.approvalPolicy,
    this.modelOverrideProvider,
    this.modelOverrideId,
    this.thinkingOverride,
  });

  final String id;
  final String title;
  final String? workspaceId;
  final String cwd;
  final bool archived;
  final String? modelProvider;
  final String? modelId;
  final String? thinkingLevel;
  final String? assistantId;
  final String? parentSessionId;
  final String createdAt;
  final String updatedAt;
  final SessionRunStatus status;
  final String? errorMessage;
  final bool workspaceMissing;
  final int pendingApprovalsCount;
  final String? approvalPolicy;

  final String? modelOverrideProvider;
  final String? modelOverrideId;
  final String? thinkingOverride;

  bool get isFreeChat => workspaceId == null && !workspaceMissing;

  factory SessionSummary.fromJson(Map<String, dynamic> json) {
    return SessionSummary(
      id: json['id'] as String,
      title: json['title'] as String? ?? '新对话',
      workspaceId: json['workspaceId'] as String?,
      cwd: json['cwd'] as String? ?? '',
      archived: json['archived'] as bool? ?? false,
      modelProvider: json['modelProvider'] as String?,
      modelId: json['modelId'] as String?,
      thinkingLevel: json['thinkingLevel'] as String?,
      assistantId: json['assistantId'] as String?,
      parentSessionId: json['parentSessionId'] as String?,
      createdAt: json['createdAt'] as String? ?? '',
      updatedAt: json['updatedAt'] as String? ?? '',
      status: SessionRunStatus.fromWire(json['status'] as String?),
      errorMessage: json['errorMessage'] as String?,
      workspaceMissing: json['workspaceMissing'] as bool? ?? false,
      pendingApprovalsCount: json['pendingApprovalsCount'] as int? ?? 0,
      approvalPolicy: json['approvalPolicy'] as String?,
      modelOverrideProvider: json['modelOverrideProvider'] as String?,
      modelOverrideId: json['modelOverrideId'] as String?,
      thinkingOverride: json['thinkingOverride'] as String?,
    );
  }

  SessionSummary copyWith({
    String? title,
    bool? archived,
    SessionRunStatus? status,
    String? errorMessage,
    bool clearError = false,
    int? pendingApprovalsCount,
  }) {
    return SessionSummary(
      id: id,
      title: title ?? this.title,
      workspaceId: workspaceId,
      cwd: cwd,
      archived: archived ?? this.archived,
      modelProvider: modelProvider,
      modelId: modelId,
      thinkingLevel: thinkingLevel,
      assistantId: assistantId,
      parentSessionId: parentSessionId,
      createdAt: createdAt,
      updatedAt: updatedAt,
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      workspaceMissing: workspaceMissing,
      pendingApprovalsCount:
          pendingApprovalsCount ?? this.pendingApprovalsCount,
      approvalPolicy: approvalPolicy,
      modelOverrideProvider: modelOverrideProvider,
      modelOverrideId: modelOverrideId,
      thinkingOverride: thinkingOverride,
    );
  }
}

/// A local choice is not a queued message. Identical text can be staged twice.
class PendingMessage {
  PendingMessage(this.text);
  final String text;
}

class DraftState {
  factory DraftState({
    String text = '',
    String? workspaceId,
    String? assistantId,
    String? modelProvider,
    String? modelId,
    String? thinkingLevel,
    String? approvalPolicy,
    Iterable<ComposerAttachment> attachments = const [],
    Iterable<String> fileRefs = const [],
    Iterable<PendingMessage> pending = const [],
  }) {
    return DraftState._(
      text: text,
      workspaceId: workspaceId,
      assistantId: assistantId,
      modelProvider: modelProvider,
      modelId: modelId,
      thinkingLevel: thinkingLevel,
      approvalPolicy: approvalPolicy,
      attachments: List.unmodifiable(attachments),
      fileRefs: List.unmodifiable(fileRefs),
      pending: List.unmodifiable(pending),
    );
  }

  const DraftState._({
    this.text = '',
    this.workspaceId,
    this.assistantId,
    this.modelProvider,
    this.modelId,
    this.thinkingLevel,
    this.approvalPolicy,
    this.attachments = const [],
    this.fileRefs = const [],
    this.pending = const [],
  });

  static const empty = DraftState._();

  final String text;
  final String? workspaceId;
  final String? assistantId;
  final String? modelProvider;
  final String? modelId;
  final String? thinkingLevel;
  final String? approvalPolicy;
  final List<ComposerAttachment> attachments;
  final List<String> fileRefs;
  final List<PendingMessage> pending;

  bool get hasContent =>
      text.isNotEmpty ||
      fileRefs.isNotEmpty ||
      attachments.isNotEmpty ||
      pending.isNotEmpty;
  DraftState forWorkspace(String? id) {
    if (id == workspaceId) return this;
    return copyWith(
      workspaceId: id,
      clearWorkspace: id == null,
      fileRefs: const [],
      clearApprovalPolicy: approvalPolicy == 'full_access',
    );
  }

  DraftState withDefaults({
    String? workspaceId,
    String? assistantId,
    required List<WorkspaceItem> workspaces,
  }) {
    final draft = workspaceId == null
        ? this
        : forWorkspace(
            workspaces.any((w) => w.exists && w.id == workspaceId)
                ? workspaceId
                : null,
          );
    if (assistantId == null ||
        assistantId == draft.assistantId ||
        assistantId.isEmpty && draft.assistantId == null) {
      return draft;
    }
    return draft.copyWith(
      assistantId: assistantId,
      clearAssistant: assistantId.isEmpty,
    );
  }

  DraftState withAttachment(ComposerAttachment attachment) {
    if (attachments.any((item) => item.id == attachment.id)) return this;
    if (attachments.length >= attachmentCountLimit) {
      throw const ComposerAttachmentException(
        AttachmentValidationError.tooManyAttachments,
      );
    }
    final totalSize = attachments.fold<int>(
      attachment.size,
      (total, item) => total + item.size,
    );
    if (totalSize > attachmentTotalBytesLimit) {
      throw const ComposerAttachmentException(
        AttachmentValidationError.totalTooLarge,
      );
    }
    return copyWith(attachments: [...attachments, attachment]);
  }

  DraftState copyWith({
    String? text,
    String? workspaceId,
    bool clearWorkspace = false,
    String? assistantId,
    bool clearAssistant = false,
    String? modelProvider,
    String? modelId,
    bool clearModel = false,
    String? thinkingLevel,
    bool clearThinking = false,
    String? approvalPolicy,
    bool clearApprovalPolicy = false,
    Iterable<ComposerAttachment>? attachments,
    Iterable<String>? fileRefs,
    Iterable<PendingMessage>? pending,
  }) {
    return DraftState(
      text: text ?? this.text,
      workspaceId: clearWorkspace ? null : (workspaceId ?? this.workspaceId),
      assistantId: clearAssistant ? null : (assistantId ?? this.assistantId),
      modelProvider: clearModel ? null : (modelProvider ?? this.modelProvider),
      modelId: clearModel ? null : (modelId ?? this.modelId),
      thinkingLevel: clearThinking
          ? null
          : (thinkingLevel ?? this.thinkingLevel),
      approvalPolicy: clearApprovalPolicy
          ? null
          : (approvalPolicy ?? this.approvalPolicy),
      attachments: attachments ?? this.attachments,
      fileRefs: fileRefs ?? this.fileRefs,
      pending: pending ?? this.pending,
    );
  }
}
