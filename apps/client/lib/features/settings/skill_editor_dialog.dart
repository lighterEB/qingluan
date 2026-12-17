import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/v4_surface.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import 'resource_models.dart';
import 'resources_provider.dart';

/// 个人技能 SKILL.md 新建/编辑弹窗。
class SkillEditorDialog extends ConsumerStatefulWidget {
  const SkillEditorDialog({super.key, this.skill, this.initialBody = ''});

  final ResourceItem? skill;
  final String initialBody;

  @override
  ConsumerState<SkillEditorDialog> createState() => _SkillEditorDialogState();
}

class _SkillEditorDialogState extends ConsumerState<SkillEditorDialog> {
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
              V4FieldGroup(
                label: l10n.skillNameLabel,
                child: TextField(controller: _name, readOnly: isEdit),
              ),
              const SizedBox(height: 12),
              V4FieldGroup(
                label: l10n.promptsTemplateDescription,
                child: TextField(controller: _desc),
              ),
              const SizedBox(height: 12),
              V4FieldGroup(
                label: l10n.skillContentLabel,
                child: TextField(controller: _body, minLines: 6, maxLines: 12),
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
