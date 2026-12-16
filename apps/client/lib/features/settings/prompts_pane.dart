import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../workspace/workspace_provider.dart';
import 'assistants_provider.dart';
import 'prompt_template_dialog.dart';
import 'prompts_provider.dart';

/// 提示词与规则设置面板：常驻规则 + 生效合成预览 + 提示词模板。
class PromptsPane extends ConsumerStatefulWidget {
  const PromptsPane({super.key});

  @override
  ConsumerState<PromptsPane> createState() => _PromptsPaneState();
}

class _PromptsPaneState extends ConsumerState<PromptsPane> {
  final _appendCtrl = TextEditingController();
  final _personalCtrl = TextEditingController();
  final _overrideCtrl = TextEditingController();
  int _tab = 0;
  bool _hydrated = false;
  bool _saving = false;
  String? _previewWorkspaceId;
  String? _previewAssistantId;

  @override
  void dispose() {
    _appendCtrl.dispose();
    _personalCtrl.dispose();
    _overrideCtrl.dispose();
    super.dispose();
  }

  void _syncIfNeeded(GlobalPromptsData global) {
    if (_hydrated) return;
    if (global.appendSystemPath.isEmpty &&
        global.personalRulesPath.isEmpty &&
        global.appendSystem.isEmpty &&
        global.personalRules.isEmpty) {
      return;
    }
    _hydrated = true;
    _appendCtrl.text = global.appendSystem;
    _personalCtrl.text = global.personalRules;
    _overrideCtrl.text = global.systemOverride;
  }

  Future<void> _saveGlobal() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(promptsProvider.notifier)
          .saveGlobal(
            appendSystem: _appendCtrl.text,
            personalRules: _personalCtrl.text,
            systemOverride: _overrideCtrl.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.promptsSavedNotice),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(promptsProvider);
    _syncIfNeeded(state.global);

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
                      l10n.settingsPrompts,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  SegmentedButton<int>(
                    segments: [
                      ButtonSegment(
                        value: 0,
                        label: Text(l10n.promptsTabRules),
                      ),
                      ButtonSegment(
                        value: 1,
                        label: Text(l10n.promptsTabTemplates),
                      ),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (v) => setState(() => _tab = v.first),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_tab == 0) ...[
                _GlobalRulesCard(
                  appendCtrl: _appendCtrl,
                  personalCtrl: _personalCtrl,
                  overrideCtrl: _overrideCtrl,
                  saving: _saving,
                  onSave: _saveGlobal,
                ),
                const SizedBox(height: 16),
                _PromptPreviewCard(
                  preview: state.preview,
                  workspaceId: _previewWorkspaceId,
                  assistantId: _previewAssistantId,
                  onChanged: (wsId, aId) {
                    setState(() {
                      _previewWorkspaceId = wsId;
                      _previewAssistantId = aId;
                    });
                    ref
                        .read(promptsProvider.notifier)
                        .setPreviewContext(workspaceId: wsId, assistantId: aId);
                  },
                ),
              ] else
                _PromptTemplatesCard(templates: state.templates),
            ],
          ),
        ),
      ],
    );
  }
}

class _GlobalRulesCard extends StatelessWidget {
  const _GlobalRulesCard({
    required this.appendCtrl,
    required this.personalCtrl,
    required this.overrideCtrl,
    required this.saving,
    required this.onSave,
  });

  final TextEditingController appendCtrl;
  final TextEditingController personalCtrl;
  final TextEditingController overrideCtrl;
  final bool saving;
  final VoidCallback onSave;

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
            TextField(
              controller: appendCtrl,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: l10n.promptsAppendSystemLabel,
                hintText: l10n.promptsAppendSystemHint,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: personalCtrl,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: l10n.promptsPersonalRulesLabel,
                hintText: l10n.promptsPersonalRulesHint,
              ),
            ),
            const SizedBox(height: 12),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(top: 8),
              title: Text(
                l10n.promptsSystemOverrideLabel,
                style: TextStyle(fontSize: 13, color: surfaces.inkSecondary),
              ),
              children: [
                TextField(
                  controller: overrideCtrl,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(
                    hintText: l10n.promptsSystemOverrideHint,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: saving ? null : onSave,
                child: Text(l10n.promptsSaveRules),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromptPreviewCard extends ConsumerWidget {
  const _PromptPreviewCard({
    required this.preview,
    required this.workspaceId,
    required this.assistantId,
    required this.onChanged,
  });

  final PromptPreviewData preview;
  final String? workspaceId;
  final String? assistantId;
  final void Function(String? workspaceId, String? assistantId) onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final workspaces = ref.watch(workspacesProvider);
    final assistants = ref.watch(assistantsProvider).assistants;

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
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.promptsPreviewTitle,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Text(
                  '${preview.layers.length} 层 · ${preview.totalChars} 字符',
                  style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: QingluanSelect<String?>(
                    value: workspaceId,
                    label: l10n.workspaces,
                    options: [
                      QingluanSelectOption(value: null, label: l10n.freeChat),
                      for (final ws in workspaces)
                        QingluanSelectOption(value: ws.id, label: ws.name),
                    ],
                    onChanged: (next) => onChanged(next, assistantId),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: QingluanSelect<String?>(
                    value: assistantId,
                    label: l10n.settingsAssistants,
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
              ],
            ),
            const SizedBox(height: 12),
            if (preview.layers.isEmpty)
              Text(
                l10n.promptsPreviewEmpty,
                style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
              )
            else
              for (final layer in preview.layers)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: surfaces.sheet,
                    borderRadius: BorderRadius.circular(QingluanRadius.md),
                    border: Border.all(color: surfaces.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              layer.label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: surfaces.ink,
                              ),
                            ),
                          ),
                          Text(
                            '${layer.charCount} 字符',
                            style: TextStyle(
                              fontSize: 11.5,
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
                          fontSize: 12,
                          color: surfaces.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _PromptTemplatesCard extends ConsumerWidget {
  const _PromptTemplatesCard({required this.templates});

  final List<PromptTemplateItem> templates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const PromptTemplateDialog(),
                ),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: Text(l10n.promptsTemplateNew),
              ),
            ),
            const SizedBox(height: 12),
            if (templates.isEmpty)
              Text(
                l10n.promptsTemplateEmpty,
                style: TextStyle(color: surfaces.inkMuted),
              )
            else
              for (final item in templates)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    item.argumentHint != null
                        ? '${item.command} ${item.argumentHint}'
                        : item.command,
                    style: TextStyle(
                      fontFamily: QingluanFonts.mono,
                      fontFamilyFallback: QingluanFonts.monoFallback,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${item.scope == 'workspace' ? l10n.promptsScopeWorkspace : l10n.promptsScopeUser} · ${item.description}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: item.editable
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: l10n.promptsTemplateEdit,
                              icon: const Icon(LucideIcons.pencil, size: 15),
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (_) =>
                                    PromptTemplateDialog(template: item),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.delete,
                              icon: const Icon(LucideIcons.trash2, size: 15),
                              onPressed: () => ref
                                  .read(promptsProvider.notifier)
                                  .deleteTemplate(item.name),
                            ),
                          ],
                        )
                      : null,
                ),
          ],
        ),
      ),
    );
  }
}
