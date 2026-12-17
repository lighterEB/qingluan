import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/assistant_avatar.dart';
import '../../app/select.dart';
import '../../app/alert_dialog.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'assistant_models.dart';
import 'assistants_provider.dart';
import 'settings_provider.dart';
import 'settings_models.dart';
import 'add_model_dialog.dart' show allModelThinkingLevels;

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
  late String _avatarKey;
  String? _modelKey;
  String? _thinkingLevel;
  late Set<String> _skillIds;
  late bool _useAllSkills;
  late bool _canBePrimary;
  late bool _canBeDelegated;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final assistant = widget.assistant;
    _name = TextEditingController(text: assistant?.name ?? '');
    _description = TextEditingController(text: assistant?.description ?? '');
    _prompt = TextEditingController(text: assistant?.systemPrompt ?? '');
    _avatarKey = resolveAssistantAvatar(assistant?.icon).key;
    _modelKey = assistant?.modelProvider == null || assistant?.modelId == null
        ? null
        : encodeModelSelection(assistant!.modelProvider!, assistant.modelId!);
    _thinkingLevel = assistant?.thinkingLevel;
    _skillIds = {...?assistant?.skillIds};
    _useAllSkills = assistant?.skillIds == null;
    _canBePrimary = assistant?.canBePrimary ?? true;
    _canBeDelegated = assistant?.canBeDelegated ?? true;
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
    final selection = parseModelSelection(_modelKey);
    try {
      final notifier = ref.read(assistantsProvider.notifier);
      if (widget.assistant == null) {
        await notifier.create(
          name: name,
          description: _description.text.trim(),
          icon: _avatarKey,
          systemPrompt: _prompt.text,
          modelProvider: selection?.providerId,
          modelId: selection?.modelId,
          thinkingLevel: _thinkingLevel,
          skillIds: _useAllSkills ? null : _skillIds.toList(growable: false),
          canBePrimary: _canBePrimary,
          canBeDelegated: _canBeDelegated,
        );
      } else {
        await notifier.update(
          widget.assistant!.id,
          name: widget.assistant!.isBuiltin ? null : name,
          description: _description.text.trim(),
          icon: _avatarKey,
          systemPrompt: _prompt.text,
          modelProvider: selection?.providerId,
          modelId: selection?.modelId,
          thinkingLevel: _thinkingLevel,
          clearModel: selection == null,
          clearThinking: _thinkingLevel == null,
          useAllSkills: _useAllSkills,
          skillIds: _skillIds.toList(growable: false),
          canBePrimary: _canBePrimary,
          canBeDelegated: _canBeDelegated,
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
    final modelSelection = parseModelSelection(_modelKey);
    final selectedModel = modelSelection == null
        ? null
        : models
              .where((model) => _matchesSelection(model, modelSelection))
              .firstOrNull;
    final levels = selectedModel?.thinkingLevels ?? allModelThinkingLevels;
    final savedLevel = _thinkingLevel;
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
              _buildAvatarPicker(context, l10n),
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
              _buildModelPicker(
                l10n: l10n,
                models: models,
                availableModels: availableModels,
                modelSelection: modelSelection,
              ),
              const SizedBox(height: 16),
              _buildThinkingPicker(l10n, savedLevel, levels),
              const SizedBox(height: 16),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.assistantCanBePrimary),
                value: _canBePrimary,
                onChanged: _saving
                    ? null
                    : (v) => setState(() => _canBePrimary = v),
              ),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.assistantCanBeDelegated),
                value: _canBeDelegated,
                onChanged: _saving
                    ? null
                    : (v) => setState(() => _canBeDelegated = v),
              ),
              const SizedBox(height: 12),
              _buildSkillsSection(l10n, surfaces, skills, unavailableSkills),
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

  bool _matchesSelection(ModelItem model, ModelSelection selection) {
    return model.providerId == selection.providerId &&
        model.modelId == selection.modelId;
  }

  Widget _buildModelPicker({
    required AppLocalizations l10n,
    required List<ModelItem> models,
    required Iterable<ModelItem> availableModels,
    required ModelSelection? modelSelection,
  }) {
    final modelKey = _modelKey;
    final unavailableSelection =
        modelKey != null &&
            modelSelection != null &&
            !availableModels.any(
              (model) => _matchesSelection(model, modelSelection),
            )
        ? (key: modelKey, selection: modelSelection)
        : null;
    return QingluanSelect<String?>(
      value: modelKey,
      label: l10n.assistantDefaultModel,
      options: [
        QingluanSelectOption<String?>(
          value: null,
          label: l10n.assistantFollowAppDefault,
        ),
        if (unavailableSelection != null)
          QingluanSelectOption<String?>(
            value: unavailableSelection.key,
            enabled: false,
            label:
                '${unavailableSelection.selection.providerId} / ${unavailableSelection.selection.modelId} · ${l10n.unavailableModelSuffix}',
          ),
        for (final model in availableModels)
          QingluanSelectOption<String?>(
            value: model.key,
            label: '${model.providerId} / ${model.name}',
          ),
      ],
      enabled: !_saving,
      onChanged: (value) => setState(() {
        _modelKey = value;
        final selected = models
            .where((model) => model.key == value)
            .firstOrNull;
        if (selected != null &&
            !selected.thinkingLevels.contains(_thinkingLevel)) {
          _thinkingLevel = null;
        }
      }),
    );
  }

  Widget _buildThinkingPicker(
    AppLocalizations l10n,
    String? savedLevel,
    List<String> levels,
  ) {
    return QingluanSelect<String?>(
      value: savedLevel,
      label: l10n.defaultThinkingLabel,
      options: [
        QingluanSelectOption<String?>(
          value: null,
          label: l10n.assistantFollowAppDefault,
        ),
        if (savedLevel != null && !levels.contains(savedLevel))
          QingluanSelectOption<String?>(
            value: savedLevel,
            enabled: false,
            label:
                '${thinkingLevelLabel(l10n, savedLevel)} · ${l10n.unavailableModelSuffix}',
          ),
        for (final level in levels)
          QingluanSelectOption<String?>(
            value: level,
            label: thinkingLevelLabel(l10n, level),
          ),
      ],
      enabled: !_saving,
      onChanged: (value) => setState(() => _thinkingLevel = value),
    );
  }

  Widget _buildAvatarPicker(BuildContext context, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.assistantAvatar,
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final spec in assistantAvatarSpecs)
              Tooltip(
                message: spec.label,
                child: InkWell(
                  onTap: _saving
                      ? null
                      : () => setState(() => _avatarKey = spec.key),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _avatarKey == spec.key
                            ? Theme.of(context).colorScheme.primary
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: AssistantAvatarCircle(iconKey: spec.key, size: 32),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSkillsSection(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
    List<SkillCandidate> skills,
    Set<String> unavailableSkills,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
      ],
    );
  }
}
