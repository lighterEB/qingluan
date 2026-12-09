import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'assistant_models.dart';
import 'assistants_provider.dart';
import 'settings_provider.dart';

/// 新建或编辑助手的配置弹窗。
class AssistantEditorDialog extends ConsumerStatefulWidget {
  const AssistantEditorDialog({super.key, required this.assistant});

  final AssistantItem? assistant;

  @override
  ConsumerState<AssistantEditorDialog> createState() =>
      _AssistantEditorDialogState();
}

class _AssistantEditorDialogState extends ConsumerState<AssistantEditorDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _prompt;
  String? _modelKey;
  String? _thinkingLevel;
  late Set<String> _skillIds;
  late bool _useAllSkills;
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
    _useAllSkills = assistant?.skillIds == null;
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
          skillIds: _useAllSkills ? null : _skillIds.toList(growable: false),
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
          useAllSkills: _useAllSkills,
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
    final surfaces = context.surfaces;
    final models = ref.watch(settingsBundleProvider.select((b) => b.models));
    final availableModels = models.where((model) => model.available);
    final modelKey = _modelKey;
    final catalog = ref.watch(assistantsProvider);
    final skills = catalog.skills;
    final unavailableSkills = catalog.loading
        ? const <String>{}
        : _skillIds.difference(skills.map((skill) => skill.id).toSet());
    return QingluanAlertDialog(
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
              DropdownMenu<String>(
                selectOnly: true,
                expandedInsets: EdgeInsets.zero,
                menuHeight: 300,
                initialSelection: _modelKey ?? '',
                label: Text(l10n.assistantDefaultModel),
                dropdownMenuEntries: [
                  DropdownMenuEntry<String>(
                    value: '',
                    label: l10n.assistantFollowAppDefault,
                  ),
                  if (modelKey != null &&
                      !availableModels.any((model) => model.key == modelKey))
                    DropdownMenuEntry<String>(
                      value: modelKey,
                      enabled: false,
                      label:
                          '${modelKey.replaceFirst('::', ' / ')} · ${l10n.unavailableModelSuffix}',
                    ),
                  for (final model in availableModels)
                    DropdownMenuEntry<String>(
                      value: model.key,
                      label: '${model.providerId} / ${model.name}',
                    ),
                ],
                onSelected: (value) {
                  if (value != null) {
                    setState(() => _modelKey = value.isEmpty ? null : value);
                  }
                },
              ),
              const SizedBox(height: 16),
              Text(l10n.assistantSkills),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.assistantAllSkills),
                value: _useAllSkills,
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _useAllSkills = value),
              ),
              if (!_useAllSkills && skills.isEmpty && unavailableSkills.isEmpty)
                Text(
                  l10n.assistantSkillsEmpty,
                  style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
                )
              else if (!_useAllSkills)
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
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
      ],
    );
  }
}
