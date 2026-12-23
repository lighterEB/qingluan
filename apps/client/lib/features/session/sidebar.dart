import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/icons.dart';
import '../../core/storage/shortcut_settings.dart';
import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../chat/chat_provider.dart';
import '../workspace/add_workspace_dialog.dart';
import '../workspace/workspace_models.dart';
import '../workspace/workspace_provider.dart';
import 'session_models.dart';
import 'session_provider.dart';
import 'sidebar_sections.dart';
import 'sidebar_session_tile.dart';

class WorkbenchSidebar extends ConsumerStatefulWidget {
  const WorkbenchSidebar({super.key});

  @override
  ConsumerState<WorkbenchSidebar> createState() => _WorkbenchSidebarState();
}

class _WorkbenchSidebarState extends ConsumerState<WorkbenchSidebar> {
  late final TextEditingController _searchController;
  bool _archivedExpanded = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(sessionsProvider).searchQuery,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _selectSession(SessionSummary s) {
    ref.read(sessionsProvider.notifier).selectSession(s.id);
    ref.read(chatProvider.notifier).loadSession(s.id);
  }

  Future<void> _confirmRemoveWorkspace(WorkspaceItem ws) async {
    final l10n = AppLocalizations.of(context)!;
    if (ref
        .read(sessionsProvider)
        .sessions
        .any((session) => session.workspaceId == ws.id)) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => QingluanAlertDialog(
          title: Text(l10n.removeWorkspaceConfirm(ws.name)),
          content: Text(l10n.workspaceHasSessions),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.confirm),
            ),
          ],
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => QingluanAlertDialog(
        title: Text(l10n.removeWorkspaceConfirm(ws.name)),
        content: Text(l10n.removeWorkspaceDesc),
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
    );
    if (ok == true) {
      try {
        await ref.read(workspacesProvider.notifier).removeWorkspace(ws.id);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final connected = ref.watch(
      runtimeControllerProvider.select((state) => state.isConnected),
    );
    final sidebarState = ref.watch(
      sessionsProvider.select(
        (state) => (
          sessions: state.sessions,
          selectedSessionId: state.selectedSessionId,
          searchQuery: state.searchQuery,
        ),
      ),
    );
    final workspaces = ref.watch(workspacesProvider);
    final query = sidebarState.searchQuery.trim().toLowerCase();
    ref.listen(sessionsProvider.select((state) => state.searchQuery), (
      _,
      text,
    ) {
      if (_searchController.text != text) _searchController.text = text;
    });

    final visible = sidebarState.sessions
        .where((s) => query.isEmpty || s.title.toLowerCase().contains(query))
        .toList(growable: false);
    final pending = visible
        .where(
          (s) =>
              !s.archived &&
              (s.status == SessionRunStatus.waitingApproval ||
                  s.status == SessionRunStatus.failed),
        )
        .toList(growable: false);
    final active = visible
        .where(
          (s) =>
              !s.archived &&
              s.status != SessionRunStatus.waitingApproval &&
              s.status != SessionRunStatus.failed,
        )
        .toList(growable: false);
    final archived = visible.where((s) => s.archived).toList(growable: false);
    final freeChats = active.where((s) => s.isFreeChat).toList(growable: false);

    return Container(
      width: 252,
      color: surfaces.chrome,
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            minimumSize: const Size.square(26),
            maximumSize: const Size.square(26),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        child: Column(
          children: [
            _buildHeader(context, l10n, surfaces),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: OutlinedButton(
                onPressed: () =>
                    ref.read(sessionsProvider.notifier).startNewDraft(),
                style: OutlinedButton.styleFrom(
                  backgroundColor: surfaces.sheet,
                  foregroundColor: surfaces.ink,
                  side: BorderSide(color: surfaces.border),
                  minimumSize: const Size.fromHeight(36),
                ),
                child: Row(
                  children: [
                    QingluanIcon(
                      QingluanIcons.newSession,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(l10n.newChat),
                    const Spacer(),
                    Text(
                      ref
                          .watch(appearanceProvider.select((s) => s.shortcuts))
                          .label(
                            DesktopShortcut.newChat,
                            Theme.of(context).platform,
                          ),
                      style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
            _buildTopControls(
              l10n,
              surfaces,
              sidebarState.searchQuery.isNotEmpty,
            ),
            Expanded(
              child: query.isNotEmpty && visible.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text(
                        l10n.noMatchingChats,
                        style: TextStyle(color: surfaces.inkMuted),
                      ),
                    )
                  : _buildSessionList(
                      l10n,
                      sidebarState.selectedSessionId,
                      workspaces,
                      connected,
                      pending,
                      active,
                      freeChats,
                      archived,
                    ),
            ),
            SidebarFooter(showErrorDot: !connected),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionList(
    AppLocalizations l10n,
    String? selectedSessionId,
    List<WorkspaceItem> workspaces,
    bool connected,
    List<SessionSummary> pending,
    List<SessionSummary> active,
    List<SessionSummary> freeChats,
    List<SessionSummary> archived,
  ) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      children: [
        if (pending.isNotEmpty) ...[
          SidebarSectionHeader(
            title: '${l10n.pendingSection} (${pending.length})',
          ),
          for (final s in pending)
            SidebarSessionTile(
              session: s,
              selected: selectedSessionId == s.id,
              connected: connected,
              workspaces: workspaces,
              onSelect: () => _selectSession(s),
            ),
          const SizedBox(height: 8),
        ],
        SidebarSectionHeader(
          title: l10n.workspaces,
          trailing: IconButton(
            iconSize: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            tooltip: l10n.addWorkspace,
            icon: const Icon(LucideIcons.plus),
            onPressed: connected
                ? () => showAddWorkspaceDialog(context, ref)
                : null,
          ),
        ),
        for (final ws in workspaces)
          SidebarWorkspaceGroup(
            workspace: ws,
            items: active.where((s) => s.workspaceId == ws.id).toList(),
            selectedSessionId: selectedSessionId,
            connected: connected,
            allWorkspaces: workspaces,
            onNewDraft: () => ref
                .read(sessionsProvider.notifier)
                .startNewDraft(workspaceId: ws.id),
            onRemoveWorkspace: () => _confirmRemoveWorkspace(ws),
            onSelectSession: _selectSession,
          ),
        if (active.any((s) => s.workspaceId == null && s.workspaceMissing)) ...[
          const SizedBox(height: 8),
          SidebarSectionHeader(title: l10n.detachedWorkspaceChats),
          for (final s in active.where(
            (s) => s.workspaceId == null && s.workspaceMissing,
          ))
            SidebarSessionTile(
              session: s,
              selected: selectedSessionId == s.id,
              connected: connected,
              workspaces: workspaces,
              onSelect: () => _selectSession(s),
            ),
        ],
        const SizedBox(height: 8),
        SidebarSectionHeader(
          title: l10n.freeChat,
          trailing: IconButton(
            iconSize: 15,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            tooltip: l10n.newChat,
            icon: Icon(LucideIcons.plus, color: context.surfaces.inkMuted),
            onPressed: () => ref
                .read(sessionsProvider.notifier)
                .startNewDraft(clearWorkspace: true),
          ),
        ),
        for (final s in freeChats)
          SidebarSessionTile(
            session: s,
            selected: selectedSessionId == s.id,
            connected: connected,
            workspaces: workspaces,
            onSelect: () => _selectSession(s),
          ),
        if (archived.isNotEmpty)
          SidebarArchivedSection(
            archived: archived,
            expanded: _archivedExpanded,
            selectedSessionId: selectedSessionId,
            connected: connected,
            workspaces: workspaces,
            onToggle: () =>
                setState(() => _archivedExpanded = !_archivedExpanded),
            onSelectSession: _selectSession,
          ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
      child: Row(
        children: [
          Image.asset(
            isDark ? 'assets/brand/logo-white.png' : 'assets/brand/logo.png',
            width: 22,
            height: 22,
          ),
          const SizedBox(width: 8),
          Text(
            l10n.appName,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: surfaces.ink,
            ),
          ),
          const Spacer(),
          IconButton(
            iconSize: 18,
            tooltip: l10n.collapseSidebar,
            icon: Icon(
              LucideIcons.panelLeftClose,
              color: surfaces.inkSecondary,
            ),
            onPressed: () =>
                ref.read(sessionsProvider.notifier).toggleSidebar(),
          ),
        ],
      ),
    );
  }

  Widget _buildTopControls(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    bool hasQuery,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: TextField(
        controller: _searchController,
        style: TextStyle(fontSize: 12.5, color: surfaces.ink),
        onChanged: (v) => ref.read(sessionsProvider.notifier).setSearchQuery(v),
        decoration: InputDecoration(
          hintText: l10n.searchChats,
          prefixIcon: Icon(
            LucideIcons.search,
            size: 14,
            color: surfaces.inkMuted,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 30,
            minHeight: 32,
          ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 28,
            minHeight: 32,
          ),
          suffixIcon: hasQuery
              ? IconButton(
                  iconSize: 15,
                  tooltip: l10n.clearChatSearch,
                  icon: const Icon(LucideIcons.x),
                  onPressed: () =>
                      ref.read(sessionsProvider.notifier).setSearchQuery(''),
                )
              : null,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 7,
          ),
          filled: true,
          fillColor: surfaces.sheet,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(QingluanRadius.md),
            borderSide: BorderSide(color: surfaces.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(QingluanRadius.md),
            borderSide: BorderSide(color: surfaces.border),
          ),
        ),
      ),
    );
  }
}
