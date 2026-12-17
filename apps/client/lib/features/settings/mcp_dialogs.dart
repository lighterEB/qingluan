import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/select.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'mcp_provider.dart';

class McpServerDialog extends ConsumerStatefulWidget {
  const McpServerDialog({super.key, this.server, this.defaultScope = 'user'});

  final McpServerItem? server;
  final String defaultScope;

  @override
  ConsumerState<McpServerDialog> createState() => _McpServerDialogState();
}

class _McpServerDialogState extends ConsumerState<McpServerDialog> {
  late final TextEditingController _name;
  late final TextEditingController _command;
  late final List<TextEditingController> _argCtrls;
  late final TextEditingController _url;
  late final TextEditingController _desc;
  late String _transport;
  late String _exposure;
  late String _scope;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = widget.server;
    _name = TextEditingController(text: s?.name ?? '');
    _command = TextEditingController(text: s?.command ?? '');
    _argCtrls = [
      for (final arg in (s?.args ?? const <String>[]))
        TextEditingController(text: arg),
    ];
    _url = TextEditingController(text: s?.url ?? '');
    _desc = TextEditingController(text: s?.description ?? '');
    _transport = s?.transport ?? 'stdio';
    _exposure = s?.exposure ?? 'codemode';
    _scope = s?.scope ?? widget.defaultScope;
  }

  @override
  void dispose() {
    _name.dispose();
    _command.dispose();
    for (final ctrl in _argCtrls) {
      ctrl.dispose();
    }
    _url.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _addArgField() {
    setState(() => _argCtrls.add(TextEditingController()));
  }

  void _removeArgField(int index) {
    setState(() {
      final removed = _argCtrls.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final isEdit = widget.server != null;
      final args = [
        for (final ctrl in _argCtrls)
          if (ctrl.text.isNotEmpty) ctrl.text,
      ];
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
          .saveServer(name: _name.text.trim(), scope: _scope, config: config);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildArgsEditor(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.mcpArgs,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('mcp_add_arg_button'),
              onPressed: _addArgField,
              icon: const Icon(LucideIcons.plus, size: 14),
              label: const Text('添加参数'),
            ),
          ],
        ),
        if (_argCtrls.isEmpty)
          const Text(
            '无启动参数；逐项添加可保留含空格与引号的参数边界。',
            style: TextStyle(fontSize: 11.5),
          ),
        for (var i = 0; i < _argCtrls.length; i += 1) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: Key('mcp_arg_field_$i'),
                  controller: _argCtrls[i],
                  decoration: InputDecoration(
                    hintText: '参数 ${i + 1}',
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                key: Key('mcp_remove_arg_$i'),
                icon: const Icon(LucideIcons.x, size: 15),
                tooltip: l10n.delete,
                onPressed: () => _removeArgField(i),
              ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isEdit = widget.server != null;
    final hasWorkspace = ref.watch(
      sessionsProvider.select((s) => s.activeWorkspaceId != null),
    );
    final effectiveScope = !hasWorkspace && !isEdit ? 'user' : _scope;
    if (effectiveScope != _scope) _scope = effectiveScope;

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
              if (!isEdit && hasWorkspace) ...[
                const SizedBox(height: 12),
                QingluanSelect<String>(
                  value: _scope,
                  label: '作用域',
                  options: [
                    QingluanSelectOption(
                      value: 'user',
                      label: l10n.promptsScopeUser,
                    ),
                    QingluanSelectOption(
                      value: 'workspace',
                      label: l10n.promptsScopeWorkspace,
                    ),
                  ],
                  onChanged: (v) => setState(() => _scope = v),
                ),
              ],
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
                _buildArgsEditor(l10n),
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
  const McpImportDialog({super.key, this.defaultScope = 'user'});

  final String defaultScope;

  @override
  ConsumerState<McpImportDialog> createState() => _McpImportDialogState();
}

class _McpImportDialogState extends ConsumerState<McpImportDialog> {
  final _ctrl = TextEditingController();
  late String _scope = widget.defaultScope;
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
      await ref
          .read(mcpProvider.notifier)
          .importJson(_ctrl.text, scope: _scope);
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
    final hasWorkspace = ref.watch(
      sessionsProvider.select((s) => s.activeWorkspaceId != null),
    );
    if (!hasWorkspace && _scope == 'workspace') _scope = 'user';

    return QingluanAlertDialog(
      title: Text(l10n.mcpImportJson),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasWorkspace) ...[
              QingluanSelect<String>(
                value: _scope,
                label: '作用域',
                options: [
                  QingluanSelectOption(
                    value: 'user',
                    label: l10n.promptsScopeUser,
                  ),
                  QingluanSelectOption(
                    value: 'workspace',
                    label: l10n.promptsScopeWorkspace,
                  ),
                ],
                onChanged: (v) => setState(() => _scope = v),
              ),
              const SizedBox(height: 12),
            ],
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
