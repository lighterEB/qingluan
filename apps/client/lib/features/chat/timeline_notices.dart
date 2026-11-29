import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import 'chat_provider.dart';

class CompactionStatusLine extends StatelessWidget {
  const CompactionStatusLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Row(
      children: [
        const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted)),
      ],
    );
  }
}

class ContextRecoveryCard extends ConsumerWidget {
  const ContextRecoveryCard({
    super.key,
    required this.session,
    required this.connected,
    required this.compacting,
    this.compactionError,
    required this.contextOverflow,
  });

  final SessionSummary session;
  final bool connected;
  final bool compacting;
  final String? compactionError;
  final bool contextOverflow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final canAct =
        connected &&
        !compacting &&
        !session.archived &&
        !session.workspaceMissing &&
        !session.status.isBusy;
    final message = compactionError != null && compactionError!.isNotEmpty
        ? compactionError!
        : l10n.contextOverflowNotice;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(QingluanRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: TextStyle(fontSize: 12.5, color: scheme.onErrorContainer),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.tonal(
                onPressed: canAct
                    ? () => ref
                          .read(chatProvider.notifier)
                          .compactSession(session.id)
                          .catchError((_) {})
                    : null,
                child: Text(l10n.compactContext),
              ),
              OutlinedButton(
                onPressed: () => ref
                    .read(sessionsProvider.notifier)
                    .startNewDraft(workspaceId: session.workspaceId),
                child: Text(l10n.newChat),
              ),
              if (contextOverflow || compactionError != null)
                TextButton(
                  onPressed: canAct
                      ? () => ref
                            .read(chatProvider.notifier)
                            .retryLastUserMessage(session.id)
                            .catchError((_) {})
                      : null,
                  child: Text(l10n.contextOverflowRetry),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
