import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/assistant_avatar.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../inspector/subagents_provider.dart';
import 'assistant_models.dart';

/// 协作流水线水平节点轨道（用于助手页预览条与协作流水线标签页）。
class PipelineTrackView extends StatelessWidget {
  const PipelineTrackView({
    super.key,
    required this.pipeline,
    required this.assistants,
  });

  final AgentPipelineItem pipeline;
  final List<AssistantItem> assistants;

  AssistantItem? _findRole(String roleId) {
    for (final a in assistants) {
      if (a.id == roleId) return a;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: surfaces.border),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var i = 0; i < pipeline.steps.length; i++) ...[
            if (i > 0)
              Icon(LucideIcons.arrowRight, size: 13, color: surfaces.inkMuted),
            _PipelineStepNode(
              step: pipeline.steps[i],
              role: _findRole(pipeline.steps[i].roleId),
            ),
          ],
        ],
      ),
    );
  }
}

class _PipelineStepNode extends StatelessWidget {
  const _PipelineStepNode({required this.step, required this.role});

  final AgentPipelineStepItem step;
  final AssistantItem? role;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: surfaces.sheet,
        borderRadius: BorderRadius.circular(QingluanRadius.sm),
        border: Border.all(color: surfaces.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AssistantAvatarCircle(iconKey: role?.icon, size: 18),
          const SizedBox(width: 7),
          Text(
            step.label.isEmpty ? (role?.name ?? step.roleId) : step.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: surfaces.ink,
            ),
          ),
          const SizedBox(width: 6),
          V4Pill(
            text: step.parallelGroup != null ? '并行' : '串行',
            tone: step.parallelGroup != null
                ? V4PillTone.accent
                : V4PillTone.neutral,
          ),
        ],
      ),
    );
  }
}

/// 助手页「协作流水线」完整卡片列表。
class AssistantPipelinesTab extends StatelessWidget {
  const AssistantPipelinesTab({
    super.key,
    required this.pipelines,
    required this.assistants,
  });

  final List<AgentPipelineItem> pipelines;
  final List<AssistantItem> assistants;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    if (pipelines.isEmpty) {
      return V4SurfaceCard(
        child: Text(
          '暂无协作流水线',
          style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < pipelines.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          V4SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  pipelines[i].name,
                                  style: TextStyle(
                                    fontSize: 13.8,
                                    fontWeight: FontWeight.w600,
                                    color: surfaces.ink,
                                  ),
                                ),
                              ),
                              if (pipelines[i].isBuiltin) ...[
                                const SizedBox(width: 6),
                                const V4Pill(text: '内置'),
                              ],
                            ],
                          ),
                          if (pipelines[i].description.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              pipelines[i].description,
                              style: TextStyle(
                                fontSize: 12,
                                color: surfaces.inkMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    V4Pill(
                      text: '${pipelines[i].stepCount} 步骤',
                      tone: V4PillTone.accent,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                PipelineTrackView(
                  pipeline: pipelines[i],
                  assistants: assistants,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
