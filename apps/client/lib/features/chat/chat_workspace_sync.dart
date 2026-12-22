import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/runtime/runtime_providers.dart';
import '../inspector/inspector_provider.dart';
import '../session/session_provider.dart';
import '../settings/settings_provider.dart';
import '../workspace/workspace_provider.dart';

Future<void> resyncChatAfterConnect(
  Ref ref,
  Future<void> Function(String) loadSession,
) async {
  await Future.wait([
    ref.read(workspacesProvider.notifier).refresh(),
    ref.read(sessionsProvider.notifier).refresh(),
    ref.read(settingsBundleProvider.notifier).refreshAll(),
  ]);
  final selectedId = ref.read(sessionsProvider).selectedSessionId;
  if (selectedId != null) {
    await loadSession(selectedId);
    _refreshGitStatusForSession(ref, selectedId);
  }
}

void refreshChatInspectorIfActive(
  Ref ref,
  String sessionId, {
  bool includeTopBarGit = false,
}) {
  final sessions = ref.read(sessionsProvider);
  if (sessions.selectedSessionId != sessionId) return;
  final inspector = ref.read(inspectorProvider.notifier);
  if (ref.read(appearanceProvider).showUsage &&
      (!sessions.inspectorOpen ||
          ref.read(inspectorProvider).tab != InspectorTab.context)) {
    unawaited(inspector.loadContext(sessionId, silent: true));
  }
  if (sessions.inspectorOpen) {
    unawaited(inspector.refreshActiveTab());
    if (includeTopBarGit &&
        ref.read(inspectorProvider).tab != InspectorTab.changes) {
      _refreshGitStatusForSession(ref, sessionId);
    }
  } else if (includeTopBarGit) {
    _refreshGitStatusForSession(ref, sessionId);
  }
}

void _refreshGitStatusForSession(Ref ref, String sessionId) {
  final session = ref.read(sessionsProvider).selectedSession;
  if (session == null ||
      session.id != sessionId ||
      session.workspaceId == null ||
      session.workspaceMissing) {
    return;
  }
  unawaited(
    ref
        .read(inspectorProvider.notifier)
        .loadGitStatus(
          session.workspaceId,
          sessionId: session.id,
          silentError: true,
        ),
  );
}
