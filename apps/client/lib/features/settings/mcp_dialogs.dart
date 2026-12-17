import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/select.dart';
import '../../l10n/generated/app_localizations.dart';
import 'mcp_provider.dart';

class McpServerDialog extends ConsumerStatefulWidget {
  const McpServerDialog({super.key, this.server});

  final McpServerItem? server;

  @override
  ConsumerState<McpServerDialog> createState() => _McpServerDialogState();
}

class _McpServerDialogState extends ConsumerState<McpServerDialog> {
  late final TextEditingController _name;
  late final TextEditingController _command;
  late final TextEditingController _args;
  late final TextEditingController _url;
  late final TextEditingController _desc;
  late String _transport;
  late String _exposure;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = widget.server;
    _name = TextEditingController(text: s?.name ?? '');
    _command = TextEditingController(text: s?.command ?? '');
    _args = TextEditingController(text: (s?.args ?? const []).join(' '));
    _url = TextEditingController(text: s?.url ?? '');
    _desc = TextEditingController(text: s?.description ?? '');
    _transport = s?.transport ?? 'stdio';
    _exposure = s?.exposure ?? 'codemode';
  }

  @override
  void dispose() {
    _name.dispose();
    _command.dispose();
    _args.dispose();
    _url.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final isEdit = widget.server != null;
      final args = _args.text
          .trim()
          .split(RegExp(r'\s+'))
          .where((a) => a.isNotEmpty)
          .toList();
      final config = <String, dynamic>{
        'type': _transport == 'http' ? 'streamable-http' : 'stdio',
        'exposure': _exposure,
        'description': _desc.text.trim(),
        if (_transport == 'stdio') ...{
          'command': _command.text.trim(),
          'args': args,
          if (isEdit) ...{'url': null, 'headers': null, 'oauth': null},
        } else ...{
          'url': _url.text.trim(),
          if (isEdit) ...{
            'command': null,
            'args': null,
            'env': null,
            'cwd': null,
          },
        },
      };
      await ref
          .read(mcpProvider.notifier)
          .saveServer(name: _name.text.trim(), config: config);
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
    final isEdit = widget.server != null;
    return QingluanAlertDialog(
      title: Text(l10n.mcpAddServer),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                readOnly: isEdit,
                decoration: InputDecoration(labelText: l10n.mcpServerName),
              ),
              const SizedBox(height: 12),
              QingluanSelect<String>(
                value: _transport,
                label: l10n.mcpTransport,
                options: [
                  QingluanSelectOption(
                    value: 'stdio',
                    label: l10n.mcpTransportStdio,
                  ),
                  QingluanSelectOption(
                    value: 'http',
                    label: l10n.mcpTransportHttp,
                  ),
                ],
                onChanged: (v) => setState(() => _transport = v),
              ),
              const SizedBox(height: 12),
              if (_transport == 'stdio') ...[
                TextField(
                  controller: _command,
                  decoration: InputDecoration(labelText: l10n.mcpCommand),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _args,
                  decoration: InputDecoration(labelText: l10n.mcpArgs),
                ),
              ] else
                TextField(
                  controller: _url,
                  decoration: InputDecoration(labelText: l10n.mcpUrl),
                ),
              const SizedBox(height: 12),
              QingluanSelect<String>(
                value: _exposure,
                label: l10n.mcpExposure,
                options: [
                  QingluanSelectOption(
                    value: 'codemode',
                    label: l10n.mcpExposureCodemode,
                  ),
                  QingluanSelectOption(
                    value: 'deferred',
                    label: l10n.mcpExposureDeferred,
                  ),
                  QingluanSelectOption(
                    value: 'direct',
                    label: l10n.mcpExposureDirect,
                  ),
                  QingluanSelectOption(
                    value: 'hidden',
                    label: l10n.mcpExposureHidden,
                  ),
                ],
                onChanged: (v) => setState(() => _exposure = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _desc,
                decoration: InputDecoration(
                  labelText: l10n.assistantDescription,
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

class McpImportDialog extends ConsumerStatefulWidget {
  const McpImportDialog({super.key});

  @override
  ConsumerState<McpImportDialog> createState() => _McpImportDialogState();
}

class _McpImportDialogState extends ConsumerState<McpImportDialog> {
  final _ctrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(mcpProvider.notifier).importJson(_ctrl.text);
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
    return QingluanAlertDialog(
      title: Text(l10n.mcpImportJson),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _ctrl,
              minLines: 6,
              maxLines: 12,
              decoration: InputDecoration(hintText: l10n.mcpImportHint),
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
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _import,
          child: Text(l10n.mcpImportJson),
        ),
      ],
    );
  }
}
