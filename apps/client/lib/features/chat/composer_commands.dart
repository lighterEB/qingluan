import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../session/sidebar_dialogs.dart';
import 'chat_provider.dart';

const _builtinCommands = {'/new', '/name', '/compact'};

(String, String)? parseComposerCommand(String text) {
  if (!text.startsWith('/') || text.contains('\n')) return null;
  final match = RegExp(r'^(\S+)(?:\s+(.*))?$').firstMatch(text.trimRight());
  if (match == null || !_builtinCommands.contains(match.group(1))) return null;
  return (match.group(1)!, match.group(2) ?? '');
}

Future<void> executeComposerCommand({
  required BuildContext context,
  required WidgetRef ref,
  required SessionSummary? session,
  required String command,
  required String arguments,
  required VoidCallback clearCommand,
}) async {
  final sessions = ref.read(sessionsProvider.notifier);
  if (command == '/new') {
    clearCommand();
    if (session == null) {
      sessions.startNewDraft();
    } else {
      sessions.startNewDraft(
        workspaceId: session.workspaceId,
        clearWorkspace: session.isFreeChat,
      );
    }
    return;
  }

  final connected = ref.read(runtimeControllerProvider).isConnected;
  if (!connected ||
      session == null ||
      session.status.isBusy ||
      session.archived ||
      (command == '/compact' && session.workspaceMissing)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.commandUnavailable)),
    );
    return;
  }

  switch (command) {
    case '/name':
      if (arguments.isEmpty) {
        await showRenameSessionDialog(context, ref, session);
      } else {
        await sessions.renameSession(session.id, arguments);
      }
    case '/compact':
      final compacted = await ref
          .read(chatProvider.notifier)
          .compactSession(session.id, instructions: arguments);
      if (!compacted) return;
  }
  clearCommand();
}
