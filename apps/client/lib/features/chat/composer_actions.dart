import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../settings/assistant_models.dart';
import '../settings/assistants_provider.dart';
import '../settings/settings_models.dart';
import '../settings/settings_provider.dart';
import '../workspace/workspace_provider.dart';
import 'composer_attachments.dart';
import 'composer_permission_menu.dart';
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
    required this.onPick,
    required this.onSubmit,
    required this.onStop,
  });
  final SessionSummary? session;
  final DraftState input;
  final bool enabled;
  final bool connected;
  final ModelItem? activeModel;
  final String? unavailableModelLabel;
  final void Function(DraftState Function(DraftState)) onUpdateSessionInput;
  final VoidCallback? onPick;
  final VoidCallback? onSubmit;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = session;
    final model = activeModel;
    final busy = current?.status.isBusy ?? false;
    final stopping = current?.status == SessionRunStatus.stopping;
    final bundle = ref.watch(settingsBundleProvider);
    final assistant = ref
        .watch(assistantsProvider)
        .assistantFor(
          current == null ? input.assistantId : current.assistantId,
        );
    final requested =
        input.thinkingLevel ??
        assistant?.thinkingLevel ??
        bundle.settings.defaultThinkingLevel;
    final sessions = ref.read(sessionsProvider.notifier);
    return Row(
      spacing: 4,
      children: [
        ComposerAttachmentButton(onPick: onPick),
        SizedBox(
          height: 14,
          child: VerticalDivider(width: 8, color: context.surfaces.border),
        ),
        Expanded(
          child: Row(
            spacing: 4,
            children: [
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: ComposerModelTrigger(
                    available: enabled ? bundle.availableModels : const [],
                    active: model,
                    followsAssistantDefault:
                        input.modelProvider == null && input.modelId == null,
                    unavailableLabel: unavailableModelLabel,
                    compact: true,
                    onSelected: (next) => _selectModel(sessions, next),
                  ),
                ),
              ),
              if (model != null &&
                  model.reasoning &&
                  model.thinkingLevels.length > 1)
                ComposerThinkingTrigger(
                  activeModel: model,
                  enabled: enabled,
                  currentLevel: effectiveComposerThinkingLevel(
                    model,
                    requested,
                  ),
                  followsAssistantDefault: input.thinkingLevel == null,
                  onSelected: (level) => _selectThinking(sessions, level),
                ),
            ],
          ),
        ),
        _ComposerPrimaryAction(
          isBusy: stopping || (busy && input.text.trim().isEmpty),
          isStopping: stopping,
          connected: connected,
          onSubmit: onSubmit,
          onStop: onStop,
        ),
      ],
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

class ComposerScope extends ConsumerWidget {
  const ComposerScope({
    super.key,
    required this.session,
    required this.input,
    required this.enabled,
    required this.runAction,
  });
  final SessionSummary? session;
  final DraftState input;
  final bool enabled;
  final Future<void> Function(Future<void> Function()) runAction;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = session;
    final sessions = ref.read(sessionsProvider.notifier);
    final fallback = ref.watch(
      settingsBundleProvider.select((s) => s.settings.approvalPolicy),
    );
    final policy =
        (current == null ? input.approvalPolicy : current.approvalPolicy) ??
        fallback;
    final assistantId = current == null
        ? input.assistantId
        : current.assistantId;
    final assistant = ref.watch(assistantsProvider).assistantFor(assistantId);
    final l = AppLocalizations.of(context)!;
    final workspaces = ref.watch(workspacesProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 460;
        return Row(
          spacing: 4,
          children: [
            if (current == null)
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: ComposerWorkspaceTrigger(
                    session: null,
                    enabled: enabled,
                    draft: input,
                    workspaces: workspaces,
                    compact: false,
                  ),
                ),
              ),
            ComposerAssistantTrigger(
              assistantId: assistantId,
              enabled: enabled,
              compact: compact,
              onSelected: (id) {
                if (id == (assistant?.id ?? assistantId)) return;
                if (current == null) {
                  sessions.updateDraftAssistant(id);
                } else {
                  unawaited(
                    runAction(
                      () => sessions.updateSessionAssistant(current.id, id),
                    ),
                  );
                }
              },
            ),
            ComposerPermissionTrigger(
              key: ValueKey((current?.id, input.workspaceId)),
              selected: policy,
              enabled: enabled,
              roleRestrictionNote: assistant == null
                  ? null
                  : assistant.isReadOnlyTools
                  ? l.composerReadOnlyNote(assistant.name)
                  : assistant.hasRestrictedTools
                  ? l.composerRestrictedNote(
                      assistant.name,
                      assistant.allowedTools!.length,
                    )
                  : null,
              onSelected: (next) {
                if (next == policy) return;
                if (current == null) {
                  sessions.updateDraftApprovalPolicy(next);
                } else {
                  unawaited(
                    runAction(
                      () => sessions.updateSessionApprovalPolicy(
                        current.id,
                        next,
                      ),
                    ),
                  );
                }
              },
            ),
          ],
        );
      },
    );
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
  final bool isBusy, isStopping, connected;
  final VoidCallback? onSubmit, onStop;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final surfaces = context.surfaces;
    return IconButton.filled(
      key: const Key('composer_primary_action'),
      onPressed: isBusy ? (isStopping || !connected ? null : onStop) : onSubmit,
      tooltip: isBusy ? (isStopping ? l.stopping : l.stopExecution) : l.send,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(32),
        maximumSize: const Size.square(32),
        shape: const CircleBorder(),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: isBusy ? surfaces.ink : scheme.primary,
        foregroundColor: isBusy ? surfaces.sheet : scheme.onPrimary,
        disabledBackgroundColor: surfaces.subtle,
        disabledForegroundColor: surfaces.inkDisabled,
      ),
      icon: isBusy
          ? const Icon(LucideIcons.square, size: 14)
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
  final explicit = input.modelProvider != null && input.modelId != null;
  final providerId = explicit
      ? input.modelProvider
      : settings.defaultModelMode == 'fixed'
      ? settings.defaultModelProvider
      : null;
  final modelId = explicit
      ? input.modelId
      : settings.defaultModelMode == 'fixed'
      ? settings.defaultModelId
      : null;
  if (providerId == null || modelId == null) return null;
  if (available.any(
    (m) => m.providerId == providerId && m.modelId == modelId,
  )) {
    return null;
  }
  final model = models
      .where((m) => m.providerId == providerId && m.modelId == modelId)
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
          (m) =>
              m.providerId == input.modelProvider && m.modelId == input.modelId,
        )
        .firstOrNull;
  }
  if (settings.defaultModelMode == 'fixed') {
    return available
        .where(
          (m) =>
              m.providerId == settings.defaultModelProvider &&
              m.modelId == settings.defaultModelId,
        )
        .firstOrNull;
  }
  return available.firstOrNull;
}
