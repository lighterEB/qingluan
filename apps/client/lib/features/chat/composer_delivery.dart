import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import 'chat_provider.dart';
import 'composer_queue_panel.dart';
import 'session_queue.dart';

/// 未选择的消息仍是本地草稿。只有明确选择后才交给 Runtime。
class ComposerDelivery extends ConsumerWidget {
  const ComposerDelivery({
    super.key,
    required this.session,
    required this.input,
    required this.editable,
    required this.connected,
    required this.onRetrieve,
    required this.onRestore,
    required this.onChoose,
    required this.onStop,
  });
  final SessionSummary session;
  final DraftState input;
  final bool editable;
  final bool connected;
  final VoidCallback onRetrieve;
  final ValueChanged<PendingMessage> onRestore;
  final void Function(QueueDelivery, PendingMessage) onChoose;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final queue = ref.watch(
      chatProvider.select((state) => state.forSession(session.id).queue),
    );
    final active =
        session.status == SessionRunStatus.running ||
        session.status == SessionRunStatus.waitingApproval;
    final canRequest =
        editable && connected && session.status != SessionRunStatus.stopping;
    final writing = active && input.text.trim().isNotEmpty;
    if (!writing && queue.isEmpty && input.pending.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: context.surfaces.subtle,
        border: Border.all(color: context.surfaces.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (writing)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('composer_stop_with_draft'),
                onPressed: canRequest ? onStop : null,
                icon: const Icon(LucideIcons.circleStop, size: 15),
                label: Text(l10n.stopExecution),
              ),
            ),
          if (!queue.isEmpty)
            ComposerQueuePanel(
              key: ValueKey(session.id),
              queue: queue,
              onRetrieve: canRequest ? onRetrieve : null,
            ),
          if (input.pending.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 100),
              child: ListView.builder(
                primary: false,
                shrinkWrap: true,
                itemCount: input.pending.length,
                itemBuilder: (context, index) {
                  final pending = input.pending[index];
                  return Row(
                    key: ObjectKey(pending),
                    children: [
                      Text(
                        active ? l10n.composerPending : l10n.composerReturned,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: context.surfaces.inkSecondary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Tooltip(
                          message: pending.text,
                          child: Text(
                            pending.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (active)
                        ComposerQueueActions(
                          onSteer: canRequest
                              ? () => onChoose(QueueDelivery.steering, pending)
                              : null,
                          onFollowUp: canRequest
                              ? () => onChoose(QueueDelivery.followUp, pending)
                              : null,
                        ),
                      IconButton(
                        tooltip: l10n.composerRestore,
                        icon: const Icon(LucideIcons.undo2, size: 16),
                        onPressed: editable ? () => onRestore(pending) : null,
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
