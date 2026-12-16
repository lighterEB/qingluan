import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'mcp_dialogs.dart';
import 'mcp_provider.dart';

/// MCP 服务管理与 Codemode / Tool Search 设置面板。
class McpPane extends ConsumerWidget {
  const McpPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(mcpProvider);
    final notifier = ref.read(mcpProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.settingsMcp,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const McpImportDialog(),
                    ),
                    icon: const Icon(LucideIcons.fileJson, size: 15),
                    label: Text(l10n.mcpImportJson),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const McpServerDialog(),
                    ),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: Text(l10n.mcpAddServer),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _CodemodeSettingsCard(
                settings: state.settings,
                onAutoEnableChanged: (v) =>
                    notifier.updateSettings(autoEnableCodemode: v),
                onModeChanged: (v) => notifier.updateSettings(codemodeMode: v),
              ),
              const SizedBox(height: 16),
              if (state.servers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    l10n.mcpEmpty,
                    style: TextStyle(color: surfaces.inkMuted),
                  ),
                )
              else
                for (final server in state.servers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _McpServerCard(
                      server: server,
                      probe: state.probeByServer[server.name],
                      probing: state.probingServers.contains(server.name),
                      onProbe: () => notifier.probeServer(server.name),
                      onEdit: () => showDialog<void>(
                        context: context,
                        builder: (_) => McpServerDialog(server: server),
                      ),
                      onDelete: () => notifier.deleteServer(
                        server.name,
                        scope: server.scope,
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CodemodeSettingsCard extends StatelessWidget {
  const _CodemodeSettingsCard({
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
    final surfaces = context.surfaces;
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.mcpCodemodeTitle,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.mcpAutoEnableCodemode),
              value: settings.autoEnableCodemode,
              onChanged: onAutoEnableChanged,
            ),
            const SizedBox(height: 8),
            QingluanSelect<String>(
              value: settings.codemodeMode,
              label: l10n.mcpCodemodeMode,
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
          ],
        ),
      ),
    );
  }
}

class _McpServerCard extends StatelessWidget {
  const _McpServerCard({
    required this.server,
    required this.probe,
    required this.probing,
    required this.onProbe,
    required this.onEdit,
    required this.onDelete,
  });

  final McpServerItem server;
  final McpProbeResult? probe;
  final bool probing;
  final VoidCallback onProbe;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final endpoint =
        server.url ?? '${server.command ?? ''} ${server.args.join(' ')}'.trim();
    return Material(
      color: surfaces.sheet,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    server.name,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Chip(
                  label: Text(
                    '${server.transport} · ${server.exposure}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 6),
                OutlinedButton(
                  onPressed: probing ? null : onProbe,
                  child: Text(probing ? '...' : l10n.mcpProbe),
                ),
                IconButton(
                  tooltip: l10n.assistantEdit,
                  icon: const Icon(LucideIcons.pencil, size: 15),
                  onPressed: onEdit,
                ),
                IconButton(
                  tooltip: l10n.delete,
                  icon: const Icon(LucideIcons.trash2, size: 15),
                  onPressed: onDelete,
                ),
              ],
            ),
            if (server.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                server.description,
                style: TextStyle(fontSize: 12.5, color: surfaces.inkSecondary),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              endpoint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontFamily: QingluanFonts.mono,
                fontFamilyFallback: QingluanFonts.monoFallback,
                color: surfaces.inkMuted,
              ),
            ),
            if (probe != null) ...[
              const SizedBox(height: 8),
              Text(
                probe!.ok
                    ? '已连接（${probe!.latencyMs}ms）· 发现 ${probe!.tools.length} 个工具：${probe!.tools.take(6).join('、')}'
                    : '连接失败：${probe!.error ?? ''}',
                style: TextStyle(
                  fontSize: 12,
                  color: probe!.ok ? surfaces.success : scheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
