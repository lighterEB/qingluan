import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'workspace_models.dart';
import 'workspace_provider.dart';

class WorkspaceTrustBanner extends ConsumerStatefulWidget {
  const WorkspaceTrustBanner({super.key});

  @override
  ConsumerState<WorkspaceTrustBanner> createState() =>
      _WorkspaceTrustBannerState();
}

class _WorkspaceTrustBannerState extends ConsumerState<WorkspaceTrustBanner> {
  bool _busy = false;

  Future<void> _decide(WorkspaceItem ws, String decision) async {
    setState(() => _busy = true);
    try {
      await ref.read(workspacesProvider.notifier).updateTrust(ws.id, decision);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final sessionsState = ref.watch(sessionsProvider);
    final targetId =
        sessionsState.selectedSession?.workspaceId ??
        sessionsState.draft.workspaceId;
    if (targetId == null) return const SizedBox.shrink();

    final workspaces = ref.watch(workspacesProvider);
    final ws = workspaces
        .where((w) => w.id == targetId)
        .cast<WorkspaceItem?>()
        .firstWhere((w) => w != null, orElse: () => null);
    if (ws == null || !ws.exists || !ws.needsTrustPrompt) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: scheme.secondaryContainer,
      child: Row(
        children: [
          QingluanIcon(
            QingluanIcons.workspace,
            size: 18,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.workspaceTrustBannerText(ws.name),
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSecondaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _busy ? null : () => _decide(ws, 'deny_once'),
            child: Text(l10n.trustDenyOnce),
          ),
          const SizedBox(width: 6),
          OutlinedButton(
            onPressed: _busy ? null : () => _decide(ws, 'deny'),
            child: Text(l10n.trustDenyAlways),
          ),
          const SizedBox(width: 6),
          FilledButton(
            onPressed: _busy ? null : () => _decide(ws, 'trust'),
            child: Text(l10n.trustWorkspace),
          ),
        ],
      ),
    );
  }
}
