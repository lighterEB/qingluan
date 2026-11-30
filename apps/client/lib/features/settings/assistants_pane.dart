import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'assistant_models.dart';
import 'assistants_provider.dart';
import 'settings_provider.dart';

/// 助手管理面板：列表、创建、编辑、复制与删除。
class AssistantsPane extends ConsumerWidget {
  const AssistantsPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    final state = ref.watch(assistantsProvider);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.settingsAssistants,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _openEditor(context, ref, null),
              icon: const Icon(LucideIcons.plus, size: 16),
              label: Text(l10n.assistantNew),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (state.assistants.isEmpty)
          Text(l10n.assistantEmpty, style: TextStyle(color: surfaces.inkMuted))
        else
          for (final assistant in state.assistants)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _AssistantCard(
                assistant: assistant,
                onEdit: () => _openEditor(context, ref, assistant),
                onDuplicate: () => ref
                    .read(assistantsProvider.notifier)
                    .duplicate(assistant.id),
                onDelete: assistant.isBuiltin
                    ? null
                    : () => _confirmDelete(context, ref, assistant),
              ),
            ),
      ],
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AssistantItem assistant,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.assistantDeleteTitle),
        content: Text(l10n.assistantDeleteDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.assistantCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.assistantDelete),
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

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref,
    AssistantItem? assistant,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _AssistantEditorDialog(assistant: assistant),
    );
  }
}

class _AssistantCard extends StatelessWidget {
  const _AssistantCard({
    required this.assistant,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final AssistantItem assistant;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    final scheme = Theme.of(context).colorScheme;
    final modelLabel = assistant.modelId == null
        ? l10n.assistantFollowAppDefault
        : '${assistant.modelProvider ?? ''} / ${assistant.modelId}';
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: scheme.primaryContainer,
              child: Icon(
                LucideIcons.bot,
                size: 18,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        assistant.name,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if (assistant.isBuiltin) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: surfaces.selected,
                            borderRadius: BorderRadius.circular(
                              QingluanRadius.sm,
                            ),
                          ),
                          child: Text(
                            l10n.assistantBuiltinBadge,
                            style: TextStyle(
                              fontSize: 11,
                              color: surfaces.inkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (assistant.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      assistant.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: surfaces.inkSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    '$modelLabel · ${assistant.skillIds.length} ${l10n.assistantSkills}',
                    style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.assistantEdit,
              onPressed: onEdit,
              icon: const Icon(LucideIcons.pencil, size: 16),
            ),
            IconButton(
              tooltip: l10n.assistantDuplicate,
              onPressed: onDuplicate,
              icon: const Icon(LucideIcons.copy, size: 16),
            ),
            IconButton(
              tooltip: l10n.assistantDelete,
              onPressed: onDelete,
              icon: const Icon(LucideIcons.trash2, size: 16),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssistantEditorDialog extends ConsumerStatefulWidget {
  const _AssistantEditorDialog({required this.assistant});

  final AssistantItem? assistant;

  @override
  ConsumerState<_AssistantEditorDialog> createState() =>
      _AssistantEditorDialogState();
}

class _AssistantEditorDialogState
    extends ConsumerState<_AssistantEditorDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _prompt;
  String? _modelKey;
  String? _thinkingLevel;
  late Set<String> _skillIds;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final assistant = widget.assistant;
    _name = TextEditingController(text: assistant?.name ?? '');
    _description = TextEditingController(text: assistant?.description ?? '');
    _prompt = TextEditingController(text: assistant?.systemPrompt ?? '');
    _modelKey = assistant?.modelId == null
        ? null
        : '${assistant!.modelProvider}::${assistant.modelId}';
    _thinkingLevel = assistant?.thinkingLevel;
    _skillIds = {...?assistant?.skillIds};
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _prompt.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.assistantNameRequired);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final parts = _modelKey?.split('::') ?? const [];
    try {
      final notifier = ref.read(assistantsProvider.notifier);
      if (widget.assistant == null) {
        await notifier.create(
          name: name,
          description: _description.text.trim(),
          systemPrompt: _prompt.text,
          modelProvider: parts.length == 2 ? parts[0] : null,
          modelId: parts.length == 2 ? parts[1] : null,
          thinkingLevel: _thinkingLevel,
          skillIds: _skillIds.toList(growable: false),
        );
      } else {
        await notifier.update(
          widget.assistant!.id,
          name: widget.assistant!.isBuiltin ? null : name,
          description: _description.text.trim(),
          systemPrompt: _prompt.text,
          modelProvider: parts.length == 2 ? parts[0] : null,
          modelId: parts.length == 2 ? parts[1] : null,
          thinkingLevel: _thinkingLevel,
          clearModel: parts.length != 2,
          skillIds: _skillIds.toList(growable: false),
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = Theme.of(context).extension<QingluanSurfaceColors>()!;
    final models = ref.watch(settingsBundleProvider.select((b) => b.models));
    final availableModels = models.where((model) => model.available);
    final modelKey = _modelKey;
    final catalog = ref.watch(assistantsProvider);
    final skills = catalog.skills;
    final unavailableSkills = catalog.loading
        ? const <String>{}
        : _skillIds.difference(skills.map((skill) => skill.id).toSet());
    return AlertDialog(
      title: Text(
        widget.assistant == null ? l10n.assistantNew : l10n.assistantEdit,
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                readOnly: widget.assistant?.isBuiltin ?? false,
                decoration: InputDecoration(labelText: l10n.assistantName),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                decoration: InputDecoration(
                  labelText: l10n.assistantDescription,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _prompt,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: l10n.assistantPrompt,
                  helperText: l10n.assistantPromptHint,
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: _modelKey,
                decoration: InputDecoration(
                  labelText: l10n.assistantDefaultModel,
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(l10n.assistantFollowAppDefault),
                  ),
                  if (modelKey != null &&
                      !availableModels.any((model) => model.key == modelKey))
                    DropdownMenuItem<String?>(
                      value: modelKey,
                      enabled: false,
                      child: Text(
                        '${modelKey.replaceFirst('::', ' / ')}（${l10n.unavailableModelSuffix}）',
                      ),
                    ),
                  for (final model in availableModels)
                    DropdownMenuItem<String?>(
                      value: model.key,
                      child: Text('${model.providerId} / ${model.name}'),
                    ),
                ],
                onChanged: (value) => setState(() => _modelKey = value),
              ),
              const SizedBox(height: 16),
              Text(l10n.assistantSkills),
              const SizedBox(height: 6),
              if (skills.isEmpty && unavailableSkills.isEmpty)
                Text(
                  l10n.assistantSkillsEmpty,
                  style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final skill in skills)
                      FilterChip(
                        label: Text(skill.name),
                        selected: _skillIds.contains(skill.id),
                        onSelected: (selected) => setState(() {
                          if (selected) {
                            _skillIds.add(skill.id);
                          } else {
                            _skillIds.remove(skill.id);
                          }
                        }),
                      ),
                    for (final id in unavailableSkills)
                      InputChip(
                        label: Text(l10n.assistantSkillUnavailable),
                        onDeleted: () => setState(() => _skillIds.remove(id)),
                      ),
                  ],
                ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.assistantCancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(l10n.assistantSave),
        ),
      ],
    );
  }
}
