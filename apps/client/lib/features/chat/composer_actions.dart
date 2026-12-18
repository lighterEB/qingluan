import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../settings/assistant_models.dart';
import '../settings/assistants_provider.dart';
import '../settings/settings_models.dart';
import '../settings/settings_provider.dart';
import '../workspace/workspace_provider.dart';
import 'chat_provider.dart';
import 'composer_attachments.dart';
import 'composer_permission_menu.dart';
import 'composer_queue_panel.dart';
import 'composer_triggers.dart';

class ComposerActions extends ConsumerWidget {
  const ComposerActions({
    super.key,
    required this.session,
    required this.input,
    required this.enabled,
    required this.connected,
    required this.activeModel,
    required this.unavailableModelLabel,
    required this.onUpdateSessionInput,
    required this.onRunInputAction,
    required this.onPick,
    required this.onSubmit,
    this.onSteer,
    this.onFollowUp,
  });

  final SessionSummary? session;
  final DraftState input;
  final bool enabled;
  final bool connected;
  final ModelItem? activeModel;
  final String? unavailableModelLabel;
  final void Function(DraftState Function(DraftState)) onUpdateSessionInput;
  final Future<void> Function(Future<void> Function()) onRunInputAction;
  final VoidCallback? onPick;
  final VoidCallback? onSubmit;
  final VoidCallback? onSteer;
  final VoidCallback? onFollowUp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = this.session;
    final isBusy = session?.status.isBusy ?? false;
    final isStopping = session?.status == SessionRunStatus.stopping;
    return Row(
      children: [
        Expanded(
          child: _ComposerOptions(
            session: session,
            input: input,
            enabled: enabled,
            canChangePolicy:
                enabled && !isBusy && (session == null || connected),
            activeModel: activeModel,
            unavailableModelLabel: unavailableModelLabel,
            onUpdateSessionInput: onUpdateSessionInput,
            onRunInputAction: onRunInputAction,
            onPick: onPick,
          ),
        ),
        const SizedBox(width: QingluanSpacing.sm),
        if (isBusy && !isStopping)
          ComposerQueueActions(onSteer: onSteer, onFollowUp: onFollowUp),
        _ComposerPrimaryAction(
          isBusy: isBusy,
          isStopping: isStopping,
          connected: connected,
          onSubmit: onSubmit,
          onStop: session == null
              ? null
              : () => unawaited(
                  onRunInputAction(
                    () =>
                        ref.read(chatProvider.notifier).stopSession(session.id),
                  ),
                ),
        ),
      ],
    );
  }
}

class _ComposerOptions extends ConsumerWidget {
  const _ComposerOptions({
    required this.session,
    required this.input,
    required this.enabled,
    required this.canChangePolicy,
    required this.activeModel,
    required this.unavailableModelLabel,
    required this.onUpdateSessionInput,
    required this.onRunInputAction,
    required this.onPick,
  });

  static const _fullLabelWidth = 600.0;
  static const _maxLabelControlWidth = 180.0;

  final SessionSummary? session;
  final DraftState input;
  final bool enabled;
  final bool canChangePolicy;
  final ModelItem? activeModel;
  final String? unavailableModelLabel;
  final void Function(DraftState Function(DraftState)) onUpdateSessionInput;
  final Future<void> Function(Future<void> Function()) onRunInputAction;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = this.session;
    final activeModel = this.activeModel;
    final draft = ref.watch(
      sessionsProvider.select(
        (s) => session == null ? s.draft : DraftState.empty,
      ),
    );
    final workspaces = ref.watch(workspacesProvider);
    final bundle = ref.watch(settingsBundleProvider);
    final settings = bundle.settings;
    final sessions = ref.read(sessionsProvider.notifier);
    final approvalPolicy = session == null
        ? input.approvalPolicy ?? settings.approvalPolicy
        : session.approvalPolicy ?? settings.approvalPolicy;
    final assistantId = session == null
        ? draft.assistantId
        : session.assistantId;
    final assistant = ref.watch(assistantsProvider).assistantFor(assistantId);
    final requestedThinking =
        input.thinkingLevel ??
        assistant?.thinkingLevel ??
        settings.defaultThinkingLevel;
    final thinkingLevel = activeModel == null
        ? requestedThinking
        : effectiveComposerThinkingLevel(activeModel, requestedThinking);

    void selectPolicy(String policy) {
      if (policy == approvalPolicy) return;
      if (session == null) {
        sessions.updateDraftApprovalPolicy(policy);
      } else {
        unawaited(
          onRunInputAction(
            () => sessions.updateSessionApprovalPolicy(session.id, policy),
          ),
        );
      }
    }

    void selectAssistant(String? id) {
      if (id == (assistant?.id ?? assistantId)) return;
      if (session == null) {
        sessions.updateDraftAssistant(id);
      } else {
        unawaited(
          onRunInputAction(
            () => sessions.updateSessionAssistant(session.id, id),
          ),
        );
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < _fullLabelWidth;
        return Row(
          spacing: QingluanSpacing.xs,
          children: [
            ComposerAttachmentButton(onPick: onPick),
            ComposerPermissionTrigger(
              key: ValueKey((session?.id, draft.workspaceId)),
              selected: approvalPolicy,
              enabled: canChangePolicy,
              roleRestrictionNote: assistant == null
                  ? null
                  : assistant.isReadOnlyTools
                  ? '当前角色「${assistant.name}」仅配置只读工具，开启完全访问也不会授予写入或命令工具。'
                  : assistant.hasRestrictedTools
                  ? '当前角色「${assistant.name}」已配置工具白名单（${assistant.allowedTools!.length} 项），开启完全访问仅跳过白名单内工具的确认。'
                  : null,
              onSelected: selectPolicy,
            ),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: _maxLabelControlWidth,
                ),
                child: ComposerWorkspaceTrigger(
                  session: session,
                  enabled: enabled,
                  draft: draft,
                  workspaces: workspaces,
                  compact: compact,
                ),
              ),
            ),
            ComposerAssistantTrigger(
              assistantId: assistantId,
              enabled: canChangePolicy,
              compact: compact,
              onSelected: selectAssistant,
            ),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: _maxLabelControlWidth,
                ),
                child: ComposerModelTrigger(
                  available: enabled ? bundle.availableModels : const [],
                  active: activeModel,
                  followsAssistantDefault:
                      input.modelProvider == null && input.modelId == null,
                  unavailableLabel: unavailableModelLabel,
                  compact: compact,
                  onSelected: (model) => _selectModel(sessions, model),
                ),
              ),
            ),
            if (activeModel != null &&
                activeModel.reasoning &&
                activeModel.thinkingLevels.length > 1)
              ComposerThinkingTrigger(
                activeModel: activeModel,
                enabled: enabled,
                compact: compact,
                currentLevel: thinkingLevel,
                followsAssistantDefault: input.thinkingLevel == null,
                onSelected: (level) => _selectThinking(sessions, level),
              ),
          ],
        );
      },
    );
  }

  void _selectModel(SessionsNotifier sessions, ModelItem? model) {
    if (session == null) {
      sessions.updateDraftModel(model?.providerId, model?.modelId);
    } else {
      onUpdateSessionInput(
        (input) => input.copyWith(
          modelProvider: model?.providerId,
          modelId: model?.modelId,
          clearModel: model == null,
        ),
      );
    }
  }

  void _selectThinking(SessionsNotifier sessions, String? level) {
    if (session == null) {
      sessions.updateDraftThinking(level);
    } else {
      onUpdateSessionInput(
        (input) =>
            input.copyWith(thinkingLevel: level, clearThinking: level == null),
      );
    }
  }
}

class _ComposerPrimaryAction extends StatelessWidget {
  const _ComposerPrimaryAction({
    required this.isBusy,
    required this.isStopping,
    required this.connected,
    required this.onSubmit,
    required this.onStop,
  });

  final bool isBusy;
  final bool isStopping;
  final bool connected;
  final VoidCallback? onSubmit;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final surfaces = context.surfaces;
    return IconButton.filled(
      key: const Key('composer_primary_action'),
      onPressed: isBusy ? (isStopping || !connected ? null : onStop) : onSubmit,
      tooltip: isBusy
          ? (isStopping ? l10n.stopping : l10n.stopExecution)
          : l10n.send,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(32),
        maximumSize: const Size.square(32),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: isBusy ? surfaces.ink : scheme.primary,
        foregroundColor: isBusy ? surfaces.sheet : scheme.onPrimary,
        disabledBackgroundColor: surfaces.border,
        disabledForegroundColor: surfaces.inkDisabled,
      ),
      icon: isBusy
          ? const Icon(LucideIcons.circleStop, size: 18)
          : QingluanIcon(
              QingluanIcons.send,
              size: 18,
              color: onSubmit == null ? surfaces.inkDisabled : scheme.onPrimary,
            ),
    );
  }
}

DraftState withAssistantDefaults(DraftState input, AssistantItem? assistant) {
  if (assistant == null) return input;
  final followsModel = input.modelProvider == null && input.modelId == null;
  return input.copyWith(
    modelProvider: followsModel ? assistant.modelProvider : null,
    modelId: followsModel ? assistant.modelId : null,
    thinkingLevel: input.thinkingLevel ?? assistant.thinkingLevel,
  );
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
