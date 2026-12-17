import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import 'mcp_provider.dart';

/// MCP 服务页右侧常驻详情抽屉（v4 三页签：概览 / 工具与暴露 / 配置）。
class McpServerDrawer extends StatefulWidget {
  const McpServerDrawer({
    super.key,
    required this.server,
    required this.probe,
    required this.probing,
    required this.onProbe,
    required this.onEdit,
    required this.onDelete,
    required this.onChangeExposure,
    required this.onChangeToolExposure,
  });

  final McpServerItem server;
  final McpProbeResult? probe;
  final bool probing;
  final VoidCallback onProbe;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<String> onChangeExposure;
  final void Function(String toolName, String exposure) onChangeToolExposure;

  @override
  State<McpServerDrawer> createState() => _McpServerDrawerState();
}

class _McpServerDrawerState extends State<McpServerDrawer> {
  int _tab = 0;

  Widget _buildOverviewTab(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    ColorScheme scheme,
  ) {
    final s = widget.server;
    final probe = widget.probe;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V4FlatList(
          children: [
            V4FlatRow(
              title: Text(l10n.mcpConnectionTestLabel),
              subtitle: Text(
                probe == null
                    ? (s.enabled
                          ? l10n.mcpProbeNotTested
                          : l10n.mcpProbeDisabled)
                    : probe.ok
                    ? l10n.mcpProbeSuccess(probe.latencyMs)
                    : l10n.mcpProbeFailed(probe.error ?? ''),
                style: TextStyle(
                  color: probe == null
                      ? surfaces.inkMuted
                      : probe.ok
                      ? surfaces.success
                      : scheme.error,
                ),
              ),
              trailing: OutlinedButton(
                onPressed: widget.probing ? null : widget.onProbe,
                child: Text(widget.probing ? '...' : l10n.mcpProbe),
              ),
            ),
            V4FlatRow(
              title: Text(l10n.mcpTransportLabel),
              subtitle: Text(
                s.transport == 'http'
                    ? 'Streamable HTTP'
                    : l10n.mcpTransportStdio,
              ),
              trailing: V4Pill(text: s.protocol, mono: true),
            ),
          ],
        ),
        const SizedBox(height: 14),
        V4FieldGroup(
          label: l10n.mcpExposureLabel,
          hint: l10n.mcpExposureHint,
          child: QingluanSelect<String>(
            value: s.exposure,
            options: const [
              QingluanSelectOption(value: 'codemode', label: 'Codemode（默认）'),
              QingluanSelectOption(
                value: 'deferred',
                label: '延迟发现（Tool Search）',
              ),
              QingluanSelectOption(value: 'direct', label: '直接声明给模型'),
              QingluanSelectOption(value: 'hidden', label: '隐藏不可达'),
            ],
            onChanged: widget.onChangeExposure,
          ),
        ),
      ],
    );
  }

  Widget _buildToolsTab(AppLocalizations l10n, QingluanSurfaceColors surfaces) {
    final s = widget.server;
    final probe = widget.probe;
    if (probe == null || probe.tools.isEmpty) {
      return V4SurfaceCard(
        backgroundColor: surfaces.subtle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              probe == null ? '点击「测试连接」获取该服务暴露的工具清单。' : '未返回工具列表。',
              style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: widget.probing ? null : widget.onProbe,
              child: Text(widget.probing ? '...' : l10n.mcpProbe),
            ),
          ],
        ),
      );
    }
    return V4FlatList(
      children: [
        for (final tool in probe.tools)
          V4FlatRow(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            title: Text(
              tool,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: QingluanFonts.mono,
                fontFamilyFallback: QingluanFonts.monoFallback,
              ),
            ),
            trailing: SizedBox(
              width: 112,
              child: QingluanSelect<String>(
                value: s.toolExposure[tool] ?? 'inherit',
                options: const [
                  QingluanSelectOption(value: 'inherit', label: '继承'),
                  QingluanSelectOption(value: 'direct', label: 'direct'),
                  QingluanSelectOption(value: 'codemode', label: 'codemode'),
                  QingluanSelectOption(value: 'deferred', label: 'deferred'),
                  QingluanSelectOption(value: 'hidden', label: 'hidden'),
                ],
                onChanged: (v) => widget.onChangeToolExposure(tool, v),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildConfigTab(AppLocalizations l10n, ColorScheme scheme) {
    final s = widget.server;
    final endpoint = s.url ?? '${s.command ?? ''} ${s.args.join(' ')}'.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V4FlatList(
          children: [
            V4FlatRow(
              title: Text(s.transport == 'http' ? '服务端点' : '启动命令'),
              subtitle: Text(
                endpoint.isEmpty ? '（未配置）' : endpoint,
                style: TextStyle(
                  fontFamily: QingluanFonts.mono,
                  fontFamilyFallback: QingluanFonts.monoFallback,
                  fontSize: 11.5,
                ),
              ),
            ),
            V4FlatRow(
              title: const Text('超时时间'),
              trailing: V4Pill(text: '${s.timeout}s', mono: true),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: widget.onEdit,
              icon: const Icon(LucideIcons.pencil, size: 14),
              label: const Text('编辑配置'),
            ),
            OutlinedButton.icon(
              onPressed: widget.onDelete,
              icon: Icon(LucideIcons.trash2, size: 14, color: scheme.error),
              label: Text(l10n.delete, style: TextStyle(color: scheme.error)),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final s = widget.server;
    final toolCount = widget.probe?.tools.length ?? s.toolExposure.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            V4CardIconBox(
              icon: s.transport == 'http'
                  ? LucideIcons.globe
                  : LucideIcons.plug,
              accent: s.enabled,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: surfaces.ink,
                    ),
                  ),
                  Text(
                    s.scope == 'workspace'
                        ? '项目级 .pi/mcp.json'
                        : '用户级 mcp.json',
                    style: TextStyle(fontSize: 11.5, color: surfaces.inkMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        V4TabsLine(
          tabs: ['概览', '工具 ($toolCount)', '配置'],
          selectedIndex: _tab,
          onSelected: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 14),
        if (_tab == 0)
          _buildOverviewTab(l10n, surfaces, scheme)
        else if (_tab == 1)
          _buildToolsTab(l10n, surfaces)
        else
          _buildConfigTab(l10n, scheme),
      ],
    );
  }
}
