import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import '../workspace/workspace_provider.dart';
import 'assistants_provider.dart';
import 'prompts_provider.dart';

/// 提示词页右侧常驻「生效层合成预览」抽屉（按 v4 四色左边条呈现各层生效内容）。
class PromptPreviewDrawer extends ConsumerWidget {
  const PromptPreviewDrawer({
    super.key,
    required this.preview,
    required this.workspaceId,
    required this.assistantId,
    required this.onChanged,
  });

  final PromptPreviewData preview;
  final String? workspaceId;
  final String? assistantId;
  final void Function(String? workspaceId, String? assistantId) onChanged;

  Color _layerColor(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    final surfaces = context.surfaces;
    return switch (index % 4) {
      0 => scheme.primary,
      1 => surfaces.success,
      2 => const Color(0xFF3B5BDB),
      _ => scheme.tertiary,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final workspaces = ref.watch(workspacesProvider);
    final assistants = ref.watch(assistantsProvider).assistants;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.promptsPreviewTitle,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: surfaces.ink,
                ),
              ),
            ),
            V4Pill(
              text: '${preview.layers.length} 层 · ${preview.totalChars} 字',
              tone: V4PillTone.accent,
              mono: true,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: V4FieldGroup(
                label: l10n.workspaces,
                child: QingluanSelect<String?>(
                  value: workspaceId,
                  options: [
                    QingluanSelectOption(value: null, label: l10n.freeChat),
                    for (final ws in workspaces)
                      QingluanSelectOption(value: ws.id, label: ws.name),
                  ],
                  onChanged: (next) => onChanged(next, assistantId),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: V4FieldGroup(
                label: l10n.settingsAssistants,
                child: QingluanSelect<String?>(
                  value: assistantId,
                  options: [
                    for (final a in assistants)
                      QingluanSelectOption(
                        value: a.isBuiltin ? null : a.id,
                        label: a.name,
                      ),
                  ],
                  onChanged: (next) => onChanged(workspaceId, next),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (preview.layers.isEmpty)
          V4SurfaceCard(
            backgroundColor: surfaces.subtle,
            child: Text(
              l10n.promptsPreviewEmpty,
              style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
            ),
          )
        else
          V4FlatList(
            children: [
              for (var i = 0; i < preview.layers.length; i++)
                _PreviewLayerRow(
                  layer: preview.layers[i],
                  accentColor: _layerColor(context, i),
                ),
            ],
          ),
      ],
    );
  }
}

class _PreviewLayerRow extends StatelessWidget {
  const _PreviewLayerRow({required this.layer, required this.accentColor});

  final PromptLayerItem layer;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Container(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: accentColor, width: 3)),
      ),
      padding: const EdgeInsets.fromLTRB(11, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  layer.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: surfaces.ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${layer.charCount} 字',
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: QingluanFonts.mono,
                  fontFamilyFallback: QingluanFonts.monoFallback,
                  color: surfaces.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            layer.content.trim(),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.45,
              color: surfaces.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
