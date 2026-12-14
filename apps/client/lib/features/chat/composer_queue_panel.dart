import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'session_queue.dart';

class ComposerQueuePanel extends StatefulWidget {
  const ComposerQueuePanel({
    super.key,
    required this.queue,
    required this.onRetrieve,
  });

  final SessionQueueSnapshot queue;
  final VoidCallback? onRetrieve;

  @override
  State<ComposerQueuePanel> createState() => _ComposerQueuePanelState();
}

class _ComposerQueuePanelState extends State<ComposerQueuePanel> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final queue = widget.queue;
    if (queue.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final summary = [
      if (queue.steering.isNotEmpty)
        l10n.composerSteeringCount(queue.steering.length),
      if (queue.followUp.isNotEmpty)
        l10n.composerFollowUpCount(queue.followUp.length),
      if (queue.returned.isNotEmpty)
        l10n.composerReturnedCount(queue.returned.length),
    ].join(' · ');
    final entries = [
      for (final text in queue.steering)
        (l10n.composerSteering, scheme.primary, text),
      for (final text in queue.followUp)
        (l10n.composerFollowUp, surfaces.inkSecondary, text),
      for (final text in queue.returned)
        (l10n.composerReturned, scheme.tertiary, text),
    ];
    return Column(
      key: const Key('composer_queue_panel'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                key: const Key('composer_queue_expand'),
                onTap: () => setState(() => _expanded = !_expanded),
                child: Row(
                  children: [
                    Icon(
                      _expanded
                          ? LucideIcons.chevronDown
                          : LucideIcons.chevronRight,
                      size: 14,
                      color: surfaces.inkMuted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: surfaces.inkSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            TextButton(
              key: const Key('composer_queue_retrieve'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: surfaces.inkSecondary,
              ),
              onPressed: widget.onRetrieve,
              child: Text(
                l10n.composerRetrieveQueue,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        if (_expanded)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 90),
            child: ListView.builder(
              shrinkWrap: true,
              primary: false,
              padding: const EdgeInsets.only(bottom: 6),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final (label, tagColor, text) = entries[index];
                return Tooltip(
                  message: text,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 3,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: tagColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '$label · $text',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: surfaces.ink, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        Divider(height: 1, color: surfaces.borderSubtle),
      ],
    );
  }
}

class ComposerQueueActions extends StatelessWidget {
  const ComposerQueueActions({super.key, this.onSteer, this.onFollowUp});

  final VoidCallback? onSteer;
  final VoidCallback? onFollowUp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _QueueAction(
          label: l10n.composerSteering,
          tooltip: l10n.composerSteeringHint,
          onPressed: onSteer,
        ),
        _QueueAction(
          label: l10n.composerFollowUp,
          tooltip: l10n.composerFollowUpHint,
          onPressed: onFollowUp,
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

class _QueueAction extends StatelessWidget {
  const _QueueAction({
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Tooltip(
      message: tooltip,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          visualDensity: VisualDensity.compact,
          foregroundColor: surfaces.inkSecondary,
          disabledForegroundColor: surfaces.inkDisabled,
        ),
        child: Text(label, style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}
