import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../settings/settings_models.dart';
import '../workspace/workspace_models.dart';
import 'composer_attachments.dart';
import 'composer_triggers.dart';

class ComposerActions extends StatelessWidget {
  const ComposerActions({
    super.key,
    required this.session,
    required this.enabled,
    required this.permissionEnabled,
    required this.draft,
    required this.approvalPolicy,
    required this.workspaces,
    required this.availableModels,
    required this.activeModel,
    required this.thinkingLevel,
    required this.onModel,
    required this.onThinking,
    required this.onApprovalPolicy,
    required this.onPick,
    required this.onStop,
    required this.onSubmit,
  });

  final SessionSummary? session;
  final bool enabled;
  final bool permissionEnabled;
  final DraftState draft;
  final String approvalPolicy;
  final List<WorkspaceItem> workspaces;
  final List<ModelItem> availableModels;
  final ModelItem? activeModel;
  final String thinkingLevel;
  final ValueChanged<ModelItem> onModel;
  final ValueChanged<String> onThinking;
  final ValueChanged<String> onApprovalPolicy;
  final VoidCallback? onPick;
  final VoidCallback? onStop;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    final session = this.session;
    final activeModel = this.activeModel;
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final isBusy = session != null && session.status.isBusy;
    final isStopping =
        session != null && session.status == SessionRunStatus.stopping;
    return Row(
      children: [
        ComposerAttachmentButton(onPick: onPick),
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ComposerWorkspaceTrigger(
                session: session,
                enabled: enabled,
                draft: draft,
                workspaces: workspaces,
              ),
              ComposerPermissionTrigger(
                selected: approvalPolicy,
                enabled: permissionEnabled,
                onSelected: onApprovalPolicy,
              ),
              ComposerModelTrigger(
                available: enabled ? availableModels : const [],
                active: activeModel,
                onSelected: onModel,
              ),
              if (activeModel != null &&
                  activeModel.reasoning &&
                  activeModel.thinkingLevels.length > 1)
                ComposerThinkingTrigger(
                  activeModel: activeModel,
                  enabled: enabled,
                  currentLevel: thinkingLevel,
                  onSelected: onThinking,
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          onPressed: isBusy ? (isStopping ? null : onStop) : onSubmit,
          tooltip: isBusy
              ? (isStopping ? l10n.stopping : l10n.stopExecution)
              : l10n.send,
          style: IconButton.styleFrom(
            backgroundColor: isBusy ? scheme.error : scheme.primary,
            foregroundColor: isBusy ? scheme.onError : scheme.onPrimary,
          ),
          icon: Icon(
            isBusy ? Icons.stop_rounded : Icons.arrow_upward_rounded,
            size: 18,
          ),
        ),
      ],
    );
  }
}

class ComposerSurface extends StatelessWidget {
  const ComposerSurface({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.editable,
    required this.input,
    required this.onRemoveReference,
    required this.onRemoveAttachment,
    required this.activeModel,
    required this.showNoModel,
    required this.actions,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool editable;
  final DraftState input;
  final ValueChanged<String> onRemoveReference;
  final ValueChanged<String> onRemoveAttachment;
  final ModelItem? activeModel;
  final bool showNoModel;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Container(
      decoration: BoxDecoration(
        color: surfaces.sheet,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: surfaces.borderStrong),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ComposerAttachments(
            fileRefs: input.fileRefs,
            attachments: input.attachments,
            onRemoveReference: editable ? onRemoveReference : null,
            onRemoveAttachment: editable ? onRemoveAttachment : null,
            imagesUnsupported:
                activeModel?.supportsImages == false &&
                input.attachments.any(
                  (attachment) => attachment.kind == 'image',
                ),
          ),
          TextField(
            controller: controller,
            focusNode: focusNode,
            minLines: 1,
            maxLines: 7,
            readOnly: !editable,
            decoration: InputDecoration(
              hintText: AppLocalizations.of(context)!.composerPlaceholder,
              border: InputBorder.none,
              focusedBorder: InputBorder.none,
              enabledBorder: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
            ),
          ),
          if (showNoModel) const ComposerNoModelNotice(),
          const SizedBox(height: 4),
          actions,
        ],
      ),
    );
  }
}

ModelItem? resolveComposerModel(
  DraftState input,
  List<ModelItem> available,
  RuntimeSettingsData settings,
) {
  if (input.modelProvider != null && input.modelId != null) {
    return available
        .where(
          (model) =>
              model.providerId == input.modelProvider &&
              model.modelId == input.modelId,
        )
        .firstOrNull;
  }
  if (settings.defaultModelMode == 'fixed') {
    return available
        .where(
          (model) =>
              model.providerId == settings.defaultModelProvider &&
              model.modelId == settings.defaultModelId,
        )
        .firstOrNull;
  }
  return available.firstOrNull;
}
