import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../chat/chat_provider.dart';
import '../workspace/add_workspace_dialog.dart';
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
    await ref.read(sessionsProvider.notifier).deleteSession(session.id);
  }
}

Future<void> showContinueInWorkspaceDialog(
  BuildContext context,
  WidgetRef ref,
  SessionSummary session,
  List<WorkspaceItem> workspaces, {
  bool isMissingRecovery = false,
}) async {
  final result = await showDialog<({String workspaceId, bool archiveSource})>(
    context: context,
    builder: (ctx) => _ContinueWorkspaceDialog(
      ref: ref,
      session: session,
      workspaces: workspaces,
      isMissingRecovery: isMissingRecovery,
    ),
  );
  if (result == null || !context.mounted) return;
  final drafts = ref.read(sessionComposerDraftsProvider);
  try {
    final createdId = await ref
        .read(chatProvider.notifier)
        .continueInWorkspace(
          session.id,
          result.workspaceId,
          archiveSource: result.archiveSource,
        );
    final draft = drafts.remove(session.id);
    if (draft != null) drafts[createdId] = draft.copyWith(fileRefs: const []);
  } on Exception catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }
}

class _ContinueWorkspaceDialog extends StatefulWidget {
  const _ContinueWorkspaceDialog({
    required this.ref,
    required this.session,
    required this.workspaces,
    required this.isMissingRecovery,
  });
  final WidgetRef ref;
  final SessionSummary session;
  final List<WorkspaceItem> workspaces;
  final bool isMissingRecovery;

  @override
  State<_ContinueWorkspaceDialog> createState() =>
      _ContinueWorkspaceDialogState();
}

class _ContinueWorkspaceDialogState extends State<_ContinueWorkspaceDialog> {
  late final _valid = widget.workspaces
      .where((w) => w.exists && w.id != widget.session.workspaceId)
      .toList();
  late String? _selectedId = _valid.firstOrNull?.id;
  late bool _archiveSource = !widget.isMissingRecovery;

  Future<void> _addWorkspace() async {
    final created = await showAddWorkspaceDialog(context, widget.ref);
    if (!mounted || created == null) return;
    setState(() {
      _valid.add(created);
      _selectedId = created.id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      scrollable: true,
      title: Text(
        widget.isMissingRecovery
            ? l10n.continueInNewDir
            : l10n.continueInWorkspace,
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_valid.isNotEmpty)
              DropdownButtonFormField<String>(
                key: ValueKey(_selectedId),
                initialValue: _selectedId,
                decoration: InputDecoration(
                  labelText: l10n.selectWorkspace,
                  border: const OutlineInputBorder(),
                ),
                items: _valid
                    .map(
                      (w) => DropdownMenuItem(
                        value: w.id,
                        child: Text(w.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) => setState(() => _selectedId = value),
              )
            else
              Text(l10n.addWorkspaceFirst),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _addWorkspace,
              child: Text(l10n.addWorkspace),
            ),
            if (widget.session.isFreeChat) ...[
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _archiveSource,
                onChanged: (v) => setState(() => _archiveSource = v ?? false),
                title: Text(l10n.archiveSourceChat),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _selectedId == null
              ? null
              : () => Navigator.of(context).pop((
                  workspaceId: _selectedId!,
                  archiveSource: _archiveSource,
                )),
          child: Text(l10n.confirm),
        ),
      ],
    );
  }
}
