import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../chat/chat_provider.dart';
import '../workspace/workspace_models.dart';
import 'session_composer_drafts.dart';
import 'session_models.dart';
import 'session_provider.dart';

Future<void> showRenameSessionDialog(
  BuildContext context,
  WidgetRef ref,
  SessionSummary session,
) async {
  final l10n = AppLocalizations.of(context)!;
  var title = session.title;
  final nextTitle = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.rename),
      content: SizedBox(
        width: 360,
        child: TextFormField(
          initialValue: title,
          onChanged: (value) => title = value,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          onFieldSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(title),
          child: Text(l10n.save),
        ),
      ],
    ),
  );
  if (!context.mounted || nextTitle == null || nextTitle.trim().isEmpty) return;
  await ref
      .read(sessionsProvider.notifier)
      .renameSession(session.id, nextTitle.trim());
}

Future<void> showDeleteSessionDialog(
  BuildContext context,
  WidgetRef ref,
  SessionSummary session,
) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.deleteChatTitle),
      content: Text(l10n.deleteChatDesc),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(ctx).colorScheme.error,
            foregroundColor: Theme.of(ctx).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l10n.delete),
        ),
      ],
    ),
  );
  if (confirmed == true && context.mounted) {
    final drafts = ref.read(sessionComposerDraftsProvider);
    await ref.read(sessionsProvider.notifier).deleteSession(session.id);
    drafts.remove(session.id);
  }
}

Future<void> showContinueInWorkspaceDialog(
  BuildContext context,
  WidgetRef ref,
  SessionSummary session,
  List<WorkspaceItem> workspaces, {
  bool isMissingRecovery = false,
}) async {
  final valid = workspaces
      .where((w) => w.exists && w.id != session.workspaceId)
      .toList(growable: false);
  if (valid.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.addWorkspaceFirst)),
    );
    return;
  }

  String selectedId = valid.first.id;
  bool archiveSource = !isMissingRecovery;
  final l10n = AppLocalizations.of(context)!;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(
          isMissingRecovery ? l10n.continueInNewDir : l10n.continueInWorkspace,
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedId,
                decoration: InputDecoration(
                  labelText: l10n.selectWorkspace,
                  border: const OutlineInputBorder(),
                ),
                items: valid
                    .map(
                      (w) => DropdownMenuItem(
                        value: w.id,
                        child: Text(w.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value != null) setState(() => selectedId = value);
                },
              ),
              if (session.isFreeChat) ...[
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: archiveSource,
                  onChanged: (v) => setState(() => archiveSource = v ?? false),
                  title: Text(l10n.archiveSourceChat),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    ),
  );

  if (confirmed == true && context.mounted) {
    final drafts = ref.read(sessionComposerDraftsProvider);
    final createdId = await ref
        .read(chatProvider.notifier)
        .continueInWorkspace(
          session.id,
          selectedId,
          archiveSource: archiveSource,
        );
    final draft = drafts.remove(session.id);
    if (draft != null) drafts[createdId] = draft.copyWith(fileRefs: const []);
  }
}
