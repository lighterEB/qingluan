import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/assistant_avatar.dart';
import '../../app/theme.dart';
import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import '../inspector/subagents_provider.dart';
import '../session/session_provider.dart';
import 'assistant_drawer.dart';
import 'assistant_editor_dialog.dart';
import 'assistant_models.dart';
import 'assistant_pipelines_section.dart';
import 'assistants_provider.dart';

/// 助手与多代理调度设置面板（v4：双 Tab + 3 列卡片网格 + 流水线预览 + 右侧详情抽屉）。
class AssistantsPane extends ConsumerStatefulWidget {
  const AssistantsPane({super.key});

  @override
  ConsumerState<AssistantsPane> createState() => _AssistantsPaneState();
}

class _AssistantsPaneState extends ConsumerState<AssistantsPane> {
  int _tab = 0;
  String? _selectedId;

  Future<void> _confirmDelete(
    BuildContext context,
    AssistantItem assistant,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => QingluanAlertDialog(
        title: Text(l10n.assistantDeleteTitle),
        content: Text(l10n.assistantDeleteDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(assistantsProvider.notifier).delete(assistant.id);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _openEditor(BuildContext context, AssistantItem? assistant) {
    return showDialog<void>(
      context: context,
      builder: (context) => AssistantEditorDialog(assistant: assistant),
    );
  }

  bool _canDelete(AssistantItem a, List<dynamic> sessions) {
    if (a.isBuiltin) return false;
    return !sessions.any((s) => s.assistantId == a.id && s.status.isBusy);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(assistantsProvider);
    final pipelines = ref.watch(subagentsProvider.select((s) => s.pipelines));
    final sessions = ref.watch(sessionsProvider).sessions;
    final selected =
        state.assistants.where((a) => a.id == _selectedId).firstOrNull ??
        state.assistants.firstOrNull;

    return V4TwoColumnStage(
      drawer: selected == null
          ? null
          : AssistantDetailDrawer(
              assistant: selected,
              canDelete: _canDelete(selected, sessions),
              onEdit: () => _openEditor(context, selected),
              onDuplicate: () =>
                  ref.read(assistantsProvider.notifier).duplicate(selected.id),
              onDelete: _canDelete(selected, sessions)
                  ? () => _confirmDelete(context, selected)
                  : null,
            ),
      main: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V4PageHeader(
            title: l10n.settingsAssistants,
            actions: [
              if (pipelines.isNotEmpty)
                OutlinedButton(
                  onPressed: () => setState(() => _tab = _tab == 0 ? 1 : 0),
                  child: Text(_tab == 0 ? l10n.pipelineRunTitle : '角色列表'),
                ),
              FilledButton.icon(
                onPressed: () => _openEditor(context, null),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: Text(l10n.assistantNew),
              ),
            ],
          ),
          const SizedBox(height: 12),
          V4TabsLine(
            tabs: [
              '角色与子代理 (${state.assistants.length})',
              '${l10n.pipelineRunTitle} (${pipelines.length})',
            ],
            selectedIndex: _tab,
            onSelected: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          if (state.loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_tab == 1)
            AssistantPipelinesTab(
              pipelines: pipelines,
              assistants: state.assistants,
            )
          else if (state.assistants.isEmpty)
            Text(
              l10n.assistantEmpty,
              style: TextStyle(color: surfaces.inkMuted),
            )
          else ...[
            _AssistantCardGrid(
              assistants: state.assistants,
              selectedId: selected?.id,
              canDelete: (a) => _canDelete(a, sessions),
              onSelect: (a) => setState(() => _selectedId = a.id),
              onEdit: (a) => _openEditor(context, a),
              onDuplicate: (a) =>
                  ref.read(assistantsProvider.notifier).duplicate(a.id),
              onDelete: (a) => _confirmDelete(context, a),
            ),
            if (pipelines.isNotEmpty) ...[
              const SizedBox(height: 20),
              V4SectionTitle(
                text: '${l10n.pipelineRunTitle} · ${pipelines.first.name}',
                trailing: TextButton(
                  onPressed: () => setState(() => _tab = 1),
                  child: Text('查看全部 (${pipelines.length})'),
                ),
              ),
              const SizedBox(height: 8),
              PipelineTrackView(
                pipeline: pipelines.first,
                assistants: state.assistants,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _AssistantCardGrid extends StatelessWidget {
  const _AssistantCardGrid({
    required this.assistants,
    required this.selectedId,
    required this.canDelete,
    required this.onSelect,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final List<AssistantItem> assistants;
  final String? selectedId;
  final bool Function(AssistantItem) canDelete;
  final ValueChanged<AssistantItem> onSelect;
  final ValueChanged<AssistantItem> onEdit;
  final ValueChanged<AssistantItem> onDuplicate;
  final ValueChanged<AssistantItem> onDelete;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 640
            ? 3
            : constraints.maxWidth >= 400
            ? 2
            : 1;
        const spacing = 12.0;
        final width = (constraints.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final a in assistants)
              SizedBox(
                width: width,
                child: _AssistantRoleCard(
                  assistant: a,
                  selected: a.id == selectedId,
                  onSelect: () => onSelect(a),
                  onEdit: () => onEdit(a),
                  onDuplicate: () => onDuplicate(a),
                  onDelete: canDelete(a) ? () => onDelete(a) : null,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AssistantRoleCard extends StatelessWidget {
  const _AssistantRoleCard({
    required this.assistant,
    required this.selected,
    required this.onSelect,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final AssistantItem assistant;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback? onDelete;

  Widget _buildBanner(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    String roleTag,
  ) {
    Widget tag(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: surfaces.sheet.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: surfaces.borderSubtle),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, color: surfaces.inkSecondary),
      ),
    );
    return Stack(
      children: [
        AssistantAvatarBanner(
          iconKey: assistant.icon,
          height: 56,
          alignLeft: true,
        ),
        Positioned(
          top: 6,
          right: 6,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (assistant.isBuiltin) ...[
                tag(l10n.assistantBuiltinBadge),
                const SizedBox(width: 4),
              ],
              tag(roleTag),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFooterRow(AppLocalizations l10n, String toolTag) {
    Widget iconBtn(String tooltip, IconData icon, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tooltip,
          icon: Icon(icon, size: 14),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
          padding: EdgeInsets.zero,
          onPressed: onPressed,
        );
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              V4Pill(text: toolTag),
              if (assistant.modelId != null)
                V4Pill(text: assistant.modelId!, tone: V4PillTone.accent),
            ],
          ),
        ),
        iconBtn(l10n.assistantEdit, LucideIcons.pencil, onEdit),
        iconBtn(l10n.assistantDuplicate, LucideIcons.copy, onDuplicate),
        iconBtn(l10n.delete, LucideIcons.trash2, onDelete),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final roleTag = assistant.canBePrimary && assistant.canBeDelegated
        ? '主 / 子共用'
        : assistant.canBePrimary
        ? '仅主助手'
        : '仅子代理';
    final toolTag =
        assistant.allowedTools == null || assistant.allowedTools!.isEmpty
        ? '完整工具'
        : assistant.allowedTools!.every(
            (t) => const {'read', 'grep', 'find', 'ls'}.contains(t),
          )
        ? '只读工具'
        : '${assistant.allowedTools!.length} 项工具';
    final desc = assistant.description.trim();

    return V4SurfaceCard(
      selected: selected,
      onTap: onSelect,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildBanner(l10n, surfaces, roleTag),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  assistant.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: surfaces.ink,
                  ),
                ),
                const SizedBox(height: 3),
                SizedBox(
                  height: 30,
                  child: Text(
                    desc.isEmpty ? '通用对话与任务协作' : desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.32,
                      color: surfaces.inkMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _buildFooterRow(l10n, toolTag),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
