import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../l10n/generated/app_localizations.dart';
import 'prompts_provider.dart';

/// 新建或编辑提示词模板弹窗。
class PromptTemplateDialog extends ConsumerStatefulWidget {
  const PromptTemplateDialog({super.key, this.template});

  final PromptTemplateItem? template;

  @override
  ConsumerState<PromptTemplateDialog> createState() =>
      _PromptTemplateDialogState();
}

class _PromptTemplateDialogState extends ConsumerState<PromptTemplateDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _argHint;
  late final TextEditingController _content;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final t = widget.template;
    _name = TextEditingController(text: t?.name ?? '');
    _description = TextEditingController(text: t?.description ?? '');
    _argHint = TextEditingController(text: t?.argumentHint ?? '');
    _content = TextEditingController(text: t?.content ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _argHint.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(promptsProvider.notifier)
          .saveTemplate(
            name: _name.text.trim(),
            description: _description.text.trim(),
            argumentHint: _argHint.text.trim(),
            content: _content.text,
            isEdit: widget.template != null,
          );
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
    final isEdit = widget.template != null;
    return QingluanAlertDialog(
      title: Text(isEdit ? l10n.promptsTemplateEdit : l10n.promptsTemplateNew),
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
                decoration: InputDecoration(
                  labelText: l10n.promptsTemplateName,
                  prefixText: '/',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                decoration: InputDecoration(
                  labelText: l10n.promptsTemplateDescription,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _argHint,
                decoration: InputDecoration(
                  labelText: l10n.promptsTemplateArgHint,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _content,
                minLines: 4,
                maxLines: 10,
                decoration: InputDecoration(
                  labelText: l10n.promptsTemplateContent,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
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
