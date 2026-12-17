import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'mcp_dialogs.dart';
import 'mcp_drawer.dart';
import 'mcp_provider.dart';

/// MCP 服务管理与 Codemode / Tool Search 设置面板（v4：筛选栏 + 2 列卡片网格 + 右侧三页签抽屉）。
class McpPane extends ConsumerStatefulWidget {
  const McpPane({super.key});

  @override
  ConsumerState<McpPane> createState() => _McpPaneState();
}

class _McpPaneState extends ConsumerState<McpPane> {
  String _scopeFilter = 'all';
  String? _selectedName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(mcpProvider);
    final notifier = ref.read(mcpProvider.notifier);
    final hasWorkspace = ref.watch(
      sessionsProvider.select((s) => s.activeWorkspaceId != null),
    );
    final effectiveFilter = !hasWorkspace && _scopeFilter == 'workspace'
        ? 'all'
        : _scopeFilter;
    final defaultScope = effectiveFilter == 'workspace' ? 'workspace' : 'user';

    final filtered = state.servers
        .where((s) => effectiveFilter == 'all' || s.scope == effectiveFilter)
        .toList(growable: false);
    final selected =
        filtered.where((s) => s.name == _selectedName).firstOrNull ??
        filtered.firstOrNull;

    return V4TwoColumnStage(
      drawer: selected == null
          ? null
          : McpServerDrawer(
              server: selected,
              probe: state.probeByServer[selected.name],
              probing: state.probingServers.contains(selected.name),
              onProbe: () => notifier.probeServer(selected.name),
              onEdit: () => showDialog<void>(
                context: context,
                builder: (_) => McpServerDialog(server: selected),
              ),
              onDelete: () =>
                  notifier.deleteServer(selected.name, scope: selected.scope),
              onChangeExposure: (exposure) => notifier.saveServer(
                name: selected.name,
                scope: selected.scope,
                config: selected.toConfigPatch(exposure: exposure),
              ),
              onChangeToolExposure: (toolName, exposure) {
                final next = Map<String, String>.from(selected.toolExposure);
                if (exposure == 'inherit') {
                  next.remove(toolName);
                } else {
                  next[toolName] = exposure;
                }
                notifier.saveServer(
                  name: selected.name,
                  scope: selected.scope,
                  config: selected.toConfigPatch(toolExposure: next),
                );
              },
            ),
      main: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V4PageHeader(
            title: l10n.settingsMcp,
            actions: [
              OutlinedButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => McpImportDialog(defaultScope: defaultScope),
                ),
                icon: const Icon(LucideIcons.fileJson, size: 15),
                label: Text(l10n.mcpImportJson),
              ),
              FilledButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => McpServerDialog(defaultScope: defaultScope),
                ),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: Text(l10n.mcpAddServer),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: Text('全部 (${state.servers.length})'),
                selected: effectiveFilter == 'all',
                onSelected: (_) => setState(() => _scopeFilter = 'all'),
              ),
              ChoiceChip(
                label: Text(l10n.promptsScopeUser),
                selected: effectiveFilter == 'user',
                onSelected: (_) => setState(() => _scopeFilter = 'user'),
              ),
              if (hasWorkspace)
                ChoiceChip(
                  label: Text(l10n.promptsScopeWorkspace),
                  selected: effectiveFilter == 'workspace',
                  onSelected: (_) => setState(() => _scopeFilter = 'workspace'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _CodemodeBar(
            settings: state.settings,
            onAutoEnableChanged: (v) =>
                notifier.updateSettings(autoEnableCodemode: v),
            onModeChanged: (v) => notifier.updateSettings(codemodeMode: v),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            V4SurfaceCard(
              backgroundColor: surfaces.subtle,
              child: Text(
                l10n.mcpEmpty,
                style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 520 ? 2 : 1;
                const gap = 12.0;
                final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final server in filtered)
                      SizedBox(
                        width: width,
                        child: _McpServerGridCard(
                          server: server,
                          selected: selected?.name == server.name,
                          probe: state.probeByServer[server.name],
                          onSelect: () =>
                              setState(() => _selectedName = server.name),
                          onToggleEnabled: (next) => notifier.saveServer(
                            name: server.name,
                            scope: server.scope,
                            config: server.toConfigPatch(enabled: next),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _CodemodeBar extends StatelessWidget {
  const _CodemodeBar({
    required this.settings,
    required this.onAutoEnableChanged,
    required this.onModeChanged,
  });

  final McpSettingsData settings;
  final ValueChanged<bool> onAutoEnableChanged;
  final ValueChanged<String> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return V4FlatList(
      children: [
        V4FlatRow(
          title: Text(l10n.mcpCodemodeTitle),
          subtitle: Text(l10n.mcpAutoEnableCodemode),
          trailing: Switch(
            value: settings.autoEnableCodemode,
            onChanged: onAutoEnableChanged,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: V4FieldGroup(
            label: l10n.mcpCodemodeMode,
            child: QingluanSelect<String>(
              value: settings.codemodeMode,
              options: [
                QingluanSelectOption(
                  value: 'on',
                  label: l10n.mcpCodemodeModeOn,
                ),
                QingluanSelectOption(
                  value: 'only',
                  label: l10n.mcpCodemodeModeOnly,
                ),
              ],
              onChanged: onModeChanged,
            ),
          ),
        ),
      ],
    );
  }
}

class _McpServerGridCard extends StatelessWidget {
  const _McpServerGridCard({
    required this.server,
    required this.selected,
    required this.probe,
    required this.onSelect,
    required this.onToggleEnabled,
  });

  final McpServerItem server;
  final bool selected;
  final McpProbeResult? probe;
  final VoidCallback onSelect;
  final ValueChanged<bool> onToggleEnabled;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final endpoint =
        server.url ?? '${server.command ?? ''} ${server.args.join(' ')}'.trim();
    final dotColor = !server.enabled
        ? surfaces.inkMuted
        : probe == null
        ? scheme.primary
        : probe!.ok
        ? surfaces.success
        : scheme.error;
    final statusText = !server.enabled
        ? '已停用'
        : probe == null
        ? '已配置'
        : probe!.ok
        ? '已连接 · ${probe!.latencyMs}ms'
        : '连接异常';

    return V4SurfaceCard(
      selected: selected,
      onTap: onSelect,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              V4CardIconBox(
                icon: server.transport == 'http'
                    ? LucideIcons.globe
                    : LucideIcons.plug,
                accent: server.enabled,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      server.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: surfaces.ink,
                      ),
                    ),
                    Text(
                      server.scope == 'workspace' ? '项目级' : '用户级',
                      style: TextStyle(
                        fontSize: 11.2,
                        color: surfaces.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(value: server.enabled, onChanged: onToggleEnabled),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            server.description.isNotEmpty
                ? server.description
                : (endpoint.isEmpty ? '未填写启动命令或地址' : endpoint),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.8,
              height: 1.4,
              color: surfaces.inkMuted,
              fontFamily: server.description.isEmpty
                  ? QingluanFonts.mono
                  : null,
              fontFamilyFallback: server.description.isEmpty
                  ? QingluanFonts.monoFallback
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dotColor,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: surfaces.inkSecondary,
                  ),
                ),
              ),
              V4Pill(
                text: '${server.transport} · ${server.exposure}',
                tone: V4PillTone.accent,
                mono: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
