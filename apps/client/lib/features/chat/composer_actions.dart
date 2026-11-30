import 'package:material_ui/material_ui.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../settings/settings_models.dart';
import '../workspace/workspace_models.dart';
import 'composer_attachments.dart';
import 'composer_permission_menu.dart';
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
    required this.unavailableModelLabel,
    required this.thinkingLevel,
    required this.assistantId,
    required this.onAssistant,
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
  final String? unavailableModelLabel;
  final String thinkingLevel;
  final String? assistantId;
  final ValueChanged<String?> onAssistant;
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
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ComposerAttachmentButton(onPick: onPick),
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ComposerPermissionTrigger(
                key: ValueKey((session?.id, draft.workspaceId)),
                selected: approvalPolicy,
                enabled: permissionEnabled,
                onSelected: onApprovalPolicy,
              ),
              ComposerWorkspaceTrigger(
                session: session,
                enabled: enabled,
                draft: draft,
                workspaces: workspaces,
              ),
              if (session == null)
                ComposerAssistantTrigger(
                  assistantId: assistantId,
                  enabled: enabled,
                  onSelected: onAssistant,
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: ComposerModelTrigger(
                  available: enabled ? availableModels : const [],
                  active: activeModel,
                  unavailableLabel: unavailableModelLabel,
                  onSelected: onModel,
                ),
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
          key: const Key('composer_primary_action'),
          onPressed: isBusy ? (isStopping ? null : onStop) : onSubmit,
          tooltip: isBusy
              ? (isStopping ? l10n.stopping : l10n.stopExecution)
              : l10n.send,
          style: IconButton.styleFrom(
            backgroundColor: isBusy ? scheme.error : scheme.primary,
            foregroundColor: isBusy ? scheme.onError : scheme.onPrimary,
          ),
          icon: isBusy
              ? const Icon(LucideIcons.circleStop, size: 18)
              : QingluanIcon(
                  QingluanIcons.send,
                  size: 18,
                  color: scheme.onPrimary,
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
    required this.showUnavailableModel,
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
  final bool showUnavailableModel;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final shadows = Theme.of(context).brightness == Brightness.dark
        ? QingluanElevation.mdDark
        : QingluanElevation.md;
    return Container(
      decoration: BoxDecoration(
        color: surfaces.sheet,
        borderRadius: BorderRadius.circular(QingluanRadius.input),
        border: Border.all(color: surfaces.borderStrong),
        boxShadow: shadows,
      ),
      padding: const EdgeInsets.all(1),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(QingluanRadius.input - 1),
          border: Border.all(color: surfaces.borderSubtle),
        ),
        padding: const EdgeInsets.fromLTRB(13, 9, 9, 7),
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
            if (showUnavailableModel)
              const ComposerNoModelNotice(unavailableSelection: true),
            const SizedBox(height: 4),
            actions,
          ],
        ),
      ),
    );
  }
}

String? unavailableComposerModelLabel(
  DraftState input,
  List<ModelItem> models,
  List<ModelItem> available,
  RuntimeSettingsData settings,
) {
  final hasExplicitSelection =
      input.modelProvider != null && input.modelId != null;
  final providerId = hasExplicitSelection
      ? input.modelProvider
      : settings.defaultModelMode == 'fixed'
      ? settings.defaultModelProvider
      : null;
  final modelId = hasExplicitSelection
      ? input.modelId
      : settings.defaultModelMode == 'fixed'
      ? settings.defaultModelId
      : null;
  if (providerId == null || modelId == null) return null;
  if (available.any(
    (model) => model.providerId == providerId && model.modelId == modelId,
  )) {
    return null;
  }
  final model = models
      .where((item) => item.providerId == providerId && item.modelId == modelId)
      .firstOrNull;
  return '${model?.name ?? modelId} ($providerId)';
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
