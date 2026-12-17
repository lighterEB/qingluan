import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/assistant_avatar.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'subagents_provider.dart';

/// 检视器「协作」页签：展示子代理运行记录、实时状态与协作流水线快捷触发。
class SubagentsTab extends ConsumerStatefulWidget {
  const SubagentsTab({super.key});

  @override
  ConsumerState<SubagentsTab> createState() => _SubagentsTabState();
}

class _SubagentsTabState extends ConsumerState<SubagentsTab> {
  final _input = TextEditingController();
  String? _selectedPipelineId;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _runPipeline(String sessionId, String pipelineId) async {
    final submittedRaw = _input.text;
    final text = submittedRaw.trim();
    if (text.isEmpty) return;
    try {
      await ref
          .read(subagentsProvider.notifier)
          .runPipeline(
            sessionId: sessionId,
            pipelineId: pipelineId,
            input: text,
          );
      if (mounted && _input.text == submittedRaw) {
        _input.clear();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(subagentsProvider);
    final selectedSession = ref.watch(
      sessionsProvider.select((s) => s.selectedSession),
    );
    final sessionId = selectedSession?.id;
    final canLaunchPipeline =
        selectedSession != null &&
        !selectedSession.archived &&
        !selectedSession.workspaceMissing;
    final pipelineId = _selectedPipelineId ?? state.pipelines.firstOrNull?.id;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (selectedSession != null && !canLaunchPipeline) ...[
          Container(
            key: const Key('subagents_readonly_notice'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: surfaces.subtle,
              borderRadius: BorderRadius.circular(QingluanRadius.md),
              border: Border.all(color: surfaces.borderSubtle),
            ),
            child: Text(
              selectedSession.archived
                  ? l10n.archivedReadOnlyNotice
                  : l10n.workspaceMissingShort,
              style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (canLaunchPipeline && state.pipelines.isNotEmpty) ...[
          _PipelineLauncherCard(
            pipelines: state.pipelines,
            selectedId: pipelineId,
            controller: _input,
            running: state.runningPipeline,
            onSelected: (id) => setState(() => _selectedPipelineId = id),
            onRun: pipelineId == null
                ? null
                : () => _runPipeline(selectedSession.id, pipelineId),
          ),
          const SizedBox(height: 14),
        ],
        if (state.runs.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                l10n.subagentsEmpty,
                style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
              ),
            ),
          )
        else
          for (final run in state.runs.reversed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _SubagentRunCard(
                run: run,
                onCancel: sessionId != null && run.isActive
                    ? () => ref
                          .read(subagentsProvider.notifier)
                          .cancelRun(sessionId, run.id)
                    : null,
              ),
            ),
      ],
    );
  }
}

class _PipelineLauncherCard extends StatelessWidget {
  const _PipelineLauncherCard({
    required this.pipelines,
    required this.selectedId,
    required this.controller,
    required this.running,
    required this.onSelected,
    required this.onRun,
  });

  final List<AgentPipelineItem> pipelines;
  final String? selectedId;
  final TextEditingController controller;
  final bool running;
  final ValueChanged<String> onSelected;
  final VoidCallback? onRun;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.lg),
        side: BorderSide(color: surfaces.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.pipelineRunTitle,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final pipe in pipelines)
                  ChoiceChip(
                    label: Text(
                      '${pipe.name} (${pipe.stepCount})',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: pipe.id == selectedId,
                    onSelected: (_) => onSelected(pipe.id),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                isDense: true,
                hintText: l10n.pipelineInputHint,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: running ? null : onRun,
                icon: const Icon(LucideIcons.play, size: 13),
                label: Text(l10n.pipelineRunAction),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubagentRunCard extends StatelessWidget {
  const _SubagentRunCard({required this.run, this.onCancel});

  final SubagentRunItem run;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final statusColor = switch (run.status) {
      'completed' => surfaces.success,
      'failed' => scheme.error,
      'running' => scheme.primary,
      _ => surfaces.inkMuted,
    };
    final statusLabel = switch (run.status) {
      'queued' => '排队中',
      'running' => '运行中',
      'completed' => '已完成',
      'failed' => '失败',
      'cancelled' => '已取消',
      _ => run.status,
    };
    return Material(
      color: surfaces.sheet,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.lg),
        side: BorderSide(color: surfaces.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AssistantAvatarCircle(iconKey: run.roleIcon, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    run.stepLabel != null
                        ? '${run.roleName} · ${run.stepLabel}'
                        : run.roleName,
                    style: Theme.of(context).textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
                if (onCancel != null)
                  IconButton(
                    tooltip: l10n.subagentsCancel,
                    icon: const Icon(LucideIcons.square, size: 13),
                    onPressed: onCancel,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              run.task,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
            ),
            if (run.activeTool != null && run.isActive) ...[
              const SizedBox(height: 4),
              Text(
                '正在调用：${run.activeTool}',
                style: TextStyle(fontSize: 11.5, color: scheme.primary),
              ),
            ],
            if ((run.output ?? run.previewText ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                run.output ?? run.previewText ?? '',
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: surfaces.ink),
              ),
            ],
            if (run.errorMessage != null) ...[
              const SizedBox(height: 6),
              Text(
                run.errorMessage!,
                style: TextStyle(fontSize: 12, color: scheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
