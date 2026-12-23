import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/select.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

class BuiltinModelPicker extends ConsumerStatefulWidget {
  const BuiltinModelPicker({super.key, this.initialOwner});
  final String? initialOwner;

  @override
  ConsumerState<BuiltinModelPicker> createState() => _BuiltinModelPickerState();
}

class _BuiltinModelPickerState extends ConsumerState<BuiltinModelPicker> {
  late String? _owner = widget.initialOwner;
  String _query = '';
  bool _adding = false;
  String? _error;
  bool _changed = false;

  Future<void> _add(ModelItem model) async {
    setState(() {
      _adding = true;
      _error = null;
    });
    try {
      await ref
          .read(settingsBundleProvider.notifier)
          .setModelManaged(model, true);
      _changed = true;
    } catch (error) {
      _error = '$error';
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Widget _filters(
    AppLocalizations l,
    String? owner,
    Map<String, String> providers,
  ) => Row(
    children: [
      Expanded(
        child: TextField(
          autofocus: true,
          decoration: InputDecoration(hintText: l.settingsModelSearch),
          onChanged: (value) =>
              setState(() => _query = value.trim().toLowerCase()),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 160,
        child: QingluanSelect<String?>(
          value: owner,
          options: [
            QingluanSelectOption(value: null, label: l.settingsAllProviders),
            for (final p in providers.entries)
              QingluanSelectOption(value: p.key, label: p.value),
          ],
          onChanged: (id) => setState(() => _owner = id),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final bundle = ref.watch(settingsBundleProvider);
    final connected = ref.watch(
      runtimeControllerProvider.select((s) => s.isConnected),
    );
    final busy = ref
        .watch(sessionsProvider)
        .sessions
        .where((s) => s.status.isBusy)
        .map((s) => s.modelProvider)
        .toSet();
    final providers = {
      for (final p in bundle.providers)
        if (p.configured && !p.isCustom) p.id: p.name,
    };
    final owner = providers.containsKey(_owner) ? _owner : null;
    final models = bundle.models
        .where(
          (m) =>
              !m.isCustom &&
              providers.containsKey(m.providerId) &&
              (owner == null || owner == m.providerId) &&
              (_query.isEmpty ||
                  [
                    m.name,
                    m.modelId,
                    m.providerId,
                    providers[m.providerId]!,
                  ].any((v) => v.toLowerCase().contains(_query))),
        )
        .toList(growable: false);
    return QingluanAlertDialog(
      title: Text(l.addCatalogModel),
      content: SizedBox(
        width: 560,
        height: 360,
        child: Column(
          children: [
            _filters(l, owner, providers),
            if (_error case final message?)
              Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: models.isEmpty
                  ? Center(child: Text(l.noMatchingModels))
                  : ListView.builder(
                      itemCount: models.length,
                      itemBuilder: (context, index) {
                        final model = models[index];
                        final locked =
                            !connected ||
                            _adding ||
                            busy.contains(model.providerId);
                        return ListTile(
                          key: ValueKey(model.key),
                          title: Text(
                            model.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${providers[model.providerId]} · ${model.modelId}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: model.managed
                              ? Text(l.catalogModelAdded)
                              : TextButton(
                                  onPressed: locked ? null : () => _add(model),
                                  child: Text(l.add),
                                ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, _changed),
          child: Text(l.close),
        ),
      ],
    );
  }
}
