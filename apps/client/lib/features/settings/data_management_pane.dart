import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../chat/chat_provider.dart';
import '../session/session_composer_drafts.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import 'advanced_settings_card.dart';

class DataManagementPane extends ConsumerStatefulWidget {
  const DataManagementPane({super.key});

  @override
  ConsumerState<DataManagementPane> createState() => _DataManagementPaneState();
}

class _DataManagementPaneState extends ConsumerState<DataManagementPane> {
  bool _clearing = false;

  Future<void> _viewArchives(List<SessionSummary> archives) async {
    final l10n = AppLocalizations.of(context)!;
    final id = await showDialog<String>(
      context: context,
      builder: (dialogContext) => QingluanAlertDialog(
        title: Text(l10n.archivedSection),
        content: SizedBox(
          width: 440,
          height: 280,
          child: ListView.builder(
            itemCount: archives.length,
            itemBuilder: (context, index) {
              final session = archives[index];
              return ListTile(
                leading: const Icon(LucideIcons.archive, size: 18),
                title: Text(
                  session.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.of(dialogContext).pop(session.id),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
    if (id == null || !mounted) return;
    if (!ref
        .read(sessionsProvider)
        .sessions
        .any((session) => session.id == id)) {
      return;
    }
    ref.read(sessionsProvider.notifier).selectSession(id);
    ref.read(chatProvider.notifier).loadSession(id);
    context.go('/');
  }

  Future<void> _clearArchives(List<SessionSummary> archives) async {
    final l10n = AppLocalizations.of(context)!;
    final ids = archives.map((session) => session.id).toList(growable: false);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => QingluanAlertDialog(
        title: Text(l10n.dataClearTitle),
        content: Text(l10n.dataClearDescription(ids.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.dataClearArchives),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final notifier = ref.read(sessionsProvider.notifier);
    final api = ref.read(runtimeApiProvider);
    setState(() => _clearing = true);
    var deleted = 0;
    try {
      for (final id in ids) {
        if (!mounted || api == null || ref.read(runtimeApiProvider) != api) {
          break;
        }
        try {
          await notifier.deleteSession(id, archivedOnly: true);
          deleted++;
        } on Exception {
          // The Runtime can reject a restored or busy session. Keep it intact.
        }
      }
      if (mounted && ref.read(runtimeApiProvider) == api) {
        try {
          await notifier.refresh();
        } on Exception {
          // Successful deletes have already been applied locally.
        }
      }
    } finally {
      if (mounted) {
        setState(() => _clearing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.dataClearResult(deleted, ids.length - deleted)),
          ),
        );
      }
    }
  }

  bool _hasInput(DraftState draft) =>
      draft.text.isNotEmpty ||
      draft.attachments.isNotEmpty ||
      draft.fileRefs.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sessions = ref.watch(sessionsProvider);
    final connected = ref.watch(runtimeControllerProvider).isConnected;
    final drafts = ref.watch(sessionComposerDraftsProvider);
    final archived = sessions.sessions
        .where((item) => item.archived)
        .toList(growable: false);
    final draftCount =
        (_hasInput(sessions.draft) ? 1 : 0) +
        sessions.sessions.where((item) {
          final draft = drafts[item.id];
          return draft != null && _hasInput(draft);
        }).length;
    final surfaces = context.surfaces;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(l10n.settingsData, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        for (final (label, value) in [
          (l10n.dataTotalChats, sessions.sessions.length),
          (l10n.archivedSection, archived.length),
          (l10n.dataDrafts, draftCount),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(label),
            trailing: Text(
              '$value',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        Divider(color: surfaces.border),
        const SizedBox(height: 8),
        Text(l10n.dataClearNote, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.archive, size: 16),
              label: Text(l10n.dataViewArchives),
              onPressed: connected && archived.isNotEmpty && !_clearing
                  ? () => _viewArchives(archived)
                  : null,
            ),
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.trash2, size: 16),
              label: Text(
                _clearing ? l10n.dataClearing : l10n.dataClearArchives,
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: connected && archived.isNotEmpty && !_clearing
                  ? () => _clearArchives(archived)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 20),
        const AdvancedRuntimeSettingsCard(),
      ],
    );
  }
}
