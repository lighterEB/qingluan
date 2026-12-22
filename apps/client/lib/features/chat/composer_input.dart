import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/runtime/runtime_providers.dart';
import '../session/session_models.dart';
import '../settings/assistants_provider.dart';
import '../settings/settings_provider.dart';
import 'composer_actions.dart';
import 'composer_attachments.dart';
import 'composer_delivery.dart';
import 'composer_draft_editor.dart';
import 'composer_submit.dart';
import 'composer_surface.dart';
import 'session_queue.dart';

/// 输入区和底栏共用同一份有效模型、权限与发送条件。
class ComposerInput extends ConsumerWidget {
  const ComposerInput({
    super.key,
    required this.session,
    required this.input,
    required this.editor,
    required this.controller,
    required this.focusNode,
    required this.editable,
    required this.connected,
    required this.onRetrieve,
    required this.onChoose,
    required this.onRestore,
    required this.onStop,
    required this.onSubmit,
    required this.runAction,
  });
  final SessionSummary? session;
  final DraftState input;
  final ComposerDraftEditor editor;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool editable;
  final bool connected;
  final VoidCallback onRetrieve;
  final void Function(QueueDelivery, PendingMessage) onChoose;
  final ValueChanged<PendingMessage> onRestore;
  final VoidCallback onStop;
  final VoidCallback onSubmit;
  final Future<void> Function(Future<void> Function()) runAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = session;
    final bundle = ref.watch(settingsBundleProvider);
    final assistant = ref
        .watch(assistantsProvider)
        .assistantFor(
          current == null ? input.assistantId : current.assistantId,
        );
    final effective = withAssistantDefaults(input, assistant);
    final available = bundle.availableModels;
    final model = resolveComposerModel(effective, available, bundle.settings);
    final missing = unavailableComposerModelLabel(
      effective,
      bundle.models,
      available,
      bundle.settings,
    );
    final policy = current == null
        ? input.approvalPolicy
        : current.approvalPolicy;
    final preferences = ref.watch(appearanceProvider);
    final canSubmit =
        canQueueComposerInput(
          canEdit: editable,
          connected: connected,
          session: current,
          input: input,
        ) ||
        canSubmitComposerInput(
          canEdit: editable,
          connected: connected,
          session: current,
          model: model,
          text: input.text,
          input: input,
        );
    return ComposerAttachmentInput(
      scopeId: current?.id,
      enabled: editable,
      focusNode: focusNode,
      attachments: () => editor.readDraft().attachments,
      onAdd: editor.addAttachment,
      builder: (onPick) => ComposerSurface(
        preferences: preferences,
        launch: current == null,
        scope: ComposerScope(
          session: current,
          input: input,
          enabled:
              editable &&
              !(current?.status.isBusy ?? false) &&
              (current == null || connected),
          runAction: runAction,
        ),
        controller: controller,
        focusNode: focusNode,
        editable: editable,
        isBusy: current?.status.isBusy ?? false,
        isFullAccess:
            (policy ?? bundle.settings.approvalPolicy) == 'full_access',
        queuePanel: current == null
            ? null
            : ComposerDelivery(
                session: current,
                input: input,
                editable: editable,
                connected: connected,
                onRetrieve: onRetrieve,
                onStop: onStop,
                onChoose: onChoose,
                onRestore: onRestore,
              ),
        input: input,
        onRemoveReference: editor.removeReference,
        onRemoveAttachment: editor.removeAttachment,
        activeModel: model,
        showNoModel: available.isEmpty && connected && missing == null,
        showUnavailableModel: connected && missing != null,
        actions: ComposerActions(
          session: current,
          input: input,
          enabled: editable,
          connected: connected,
          activeModel: model,
          unavailableModelLabel: missing,
          onUpdateSessionInput: editor.updateSessionDraft,
          onPick: onPick,
          onStop: editable
              ? () {
                  // 输入事件和下一帧之间不能沿用旧的停止操作。
                  if (controller.text.trim().isEmpty) onStop();
                }
              : null,
          onSubmit: canSubmit ? onSubmit : null,
        ),
      ),
    );
  }
}
