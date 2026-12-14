import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

Future<void> showModelCheckDialog(
  BuildContext context,
  SettingsBundleNotifier notifier,
  ModelItem model,
) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _ModelCheckDialog(notifier: notifier, model: model),
);

class _ModelCheckDialog extends StatefulWidget {
  const _ModelCheckDialog({required this.notifier, required this.model});
  final SettingsBundleNotifier notifier;
  final ModelItem model;

  @override
  State<_ModelCheckDialog> createState() => _ModelCheckDialogState();
}

class _ModelCheckDialogState extends State<_ModelCheckDialog> {
  bool _checking = false;
  ModelCheckInfo? _result;
  String? _error;

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await widget.notifier.checkModel(
        widget.model.providerId,
        widget.model.modelId,
      );
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final result = _result;
    return PopScope(
      canPop: !_checking,
      child: QingluanAlertDialog(
        title: Text(l10n.modelCheck),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${widget.model.name} · ${widget.model.providerId}'),
              const SizedBox(height: 12),
              Text(l10n.modelCheckDescription),
              if (_checking) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                Text(l10n.modelChecking),
              ],
              if (result != null) ...[
                const SizedBox(height: 16),
                Text(
                  result.message,
                  style: TextStyle(
                    color: result.ok
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.error,
                  ),
                ),
                Text(l10n.modelCheckLatency(result.latencyMs)),
              ],
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _checking ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _checking ? null : _check,
            child: Text(l10n.modelCheckStart),
          ),
        ],
      ),
    );
  }
}
