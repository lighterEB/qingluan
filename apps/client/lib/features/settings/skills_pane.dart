import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import 'resource_models.dart';
import 'resources_provider.dart';

/// 独立技能管理面板：浏览、启停与编辑用户 SKILL.md。
class SkillsPane extends ConsumerWidget {
  const SkillsPane({super.key});

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref,
    ResourceItem? skill,
  ) async {
    String initialBody = '';
    if (skill != null) {
      final api = ref.read(runtimeApiProvider);
      if (api != null) {
        try {
          final resp = await api.getJson(
            '/api/skills/content?path=${Uri.encodeQueryComponent(skill.path)}',
          );
          final data = resp['skill'] as Map<String, dynamic>?;
          initialBody = data?['body'] as String? ?? '';
        } catch (_) {}
      }
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) =>
          _SkillEditorDialog(skill: skill, initialBody: initialBody),
    );
  }

  Future<void> _deleteSkill(WidgetRef ref, String name) async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    await api.delete('/api/skills/custom/${Uri.encodeComponent(name)}');
    await ref.read(resourcesProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(resourcesProvider);
    final skills = state.catalog.skills;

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
                      l10n.settingsSkills,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _openEditor(context, ref, null),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: Text(l10n.skillNew),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (skills.isEmpty)
                Text(
                  l10n.skillEmpty,
                  style: TextStyle(color: surfaces.inkMuted),
                )
              else
                for (final skill in skills)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: surfaces.sheet,
                      borderRadius: BorderRadius.circular(QingluanRadius.xl),
                      border: Border.all(color: surfaces.border),
                    ),
                    child: ListTile(
                      title: Text('/skill:${skill.name}'),
                      subtitle: Text(
                        '${skill.scope == 'workspace' ? l10n.promptsScopeWorkspace : l10n.promptsScopeUser} · ${skill.description}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: skill.enabled,
                            onChanged: (next) => ref
                                .read(resourcesProvider.notifier)
                                .toggle(item: skill, enabled: next),
                          ),
                          if (skill.scope == 'user' &&
                              skill.origin != 'package') ...[
                            IconButton(
                              tooltip: l10n.skillEdit,
                              icon: const Icon(LucideIcons.pencil, size: 15),
                              onPressed: () => _openEditor(context, ref, skill),
                            ),
                            IconButton(
                              tooltip: l10n.delete,
                              icon: const Icon(LucideIcons.trash2, size: 15),
                              onPressed: () => _deleteSkill(ref, skill.name),
                            ),
                          ],
                        ],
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

class _SkillEditorDialog extends ConsumerStatefulWidget {
  const _SkillEditorDialog({this.skill, this.initialBody = ''});

  final ResourceItem? skill;
  final String initialBody;

  @override
  ConsumerState<_SkillEditorDialog> createState() => _SkillEditorDialogState();
}

class _SkillEditorDialogState extends ConsumerState<_SkillEditorDialog> {
  late final TextEditingController _name;
  late final TextEditingController _desc;
  late final TextEditingController _body;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.skill?.name ?? '');
    _desc = TextEditingController(text: widget.skill?.description ?? '');
    _body = TextEditingController(text: widget.initialBody);
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final api = ref.read(runtimeApiProvider);
    if (api == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final isEdit = widget.skill != null;
      if (isEdit) {
        await api.putJson(
          '/api/skills/custom/${Uri.encodeComponent(_name.text.trim())}',
          {'description': _desc.text.trim(), 'content': _body.text},
        );
      } else {
        await api.postJson('/api/skills/custom', {
          'name': _name.text.trim(),
          'description': _desc.text.trim(),
          'content': _body.text,
        });
      }
      await ref.read(resourcesProvider.notifier).refresh();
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
    final isEdit = widget.skill != null;
    return QingluanAlertDialog(
      title: Text(isEdit ? l10n.skillEdit : l10n.skillNew),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                readOnly: isEdit,
                decoration: InputDecoration(labelText: l10n.skillNameLabel),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _desc,
                decoration: InputDecoration(
                  labelText: l10n.promptsTemplateDescription,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _body,
                minLines: 6,
                maxLines: 12,
                decoration: InputDecoration(labelText: l10n.skillContentLabel),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).colorScheme.error,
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
