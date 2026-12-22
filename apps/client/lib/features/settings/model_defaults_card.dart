import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_content.dart';
import 'settings_models.dart';
import 'settings_provider.dart';
import 'thinking_slider.dart';

class ModelDefaultsCard extends ConsumerStatefulWidget {
  const ModelDefaultsCard({super.key, required this.enabled});
  final bool enabled;
  @override
  ConsumerState<ModelDefaultsCard> createState() => _ModelDefaultsCardState();
}

class _ModelDefaultsCardState extends ConsumerState<ModelDefaultsCard> {
  bool _saving = false;
  Future<void> _update({
    Map<String, dynamic>? defaultModel,
    String? defaultThinkingLevel,
  }) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(settingsBundleProvider.notifier)
          .updateAppSettings(
            defaultModel: defaultModel,
            defaultThinkingLevel: defaultThinkingLevel,
          );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final bundle = ref.watch(settingsBundleProvider);
    final settings = bundle.settings;
    final fixed =
        settings.defaultModelMode == 'fixed' &&
        settings.defaultModelProvider != null &&
        settings.defaultModelId != null;
    final value = fixed
        ? encodeModelSelection(
            settings.defaultModelProvider!,
            settings.defaultModelId!,
          )
        : '__auto__';
    final available = bundle.availableModels;
    final model = fixed
        ? available.where((m) => m.key == value).firstOrNull
        : available.firstOrNull;
    final unavailable = fixed && model == null;
    final name = unavailable
        ? bundle.models.where((m) => m.key == value).firstOrNull?.name
        : null;
    final canSave = widget.enabled && !_saving;
    final noChoices = !fixed && available.isEmpty;
    return SettingsGroup(
      title: l.settingsModelDefaults,
      children: [
        SettingRow(
          title: l.defaultModelLabel,
          hint: unavailable ? l.modelUnavailableNotice : l.modelDefaultsHint,
          control: SizedBox(
            width: 300,
            child: QingluanSelect<String>(
              key: const Key('default_model_select'),
              inline: true,
              value: value,
              enabled: canSave && !noChoices,
              options: [
                QingluanSelectOption(
                  value: '__auto__',
                  label: noChoices ? l.modelNoneAvailable : l.defaultModelAuto,
                ),
                if (unavailable)
                  QingluanSelectOption(
                    value: value,
                    enabled: false,
                    label:
                        '${name ?? settings.defaultModelId} (${settings.defaultModelProvider}) · ${l.unavailableModelSuffix}',
                  ),
                for (final m in available)
                  QingluanSelectOption(
                    value: m.key,
                    label: '${m.name} (${m.providerId})',
                  ),
              ],
              onChanged: (key) {
                final selection = parseModelSelection(key);
                _update(
                  defaultModel: selection == null
                      ? {'mode': 'auto'}
                      : {
                          'mode': 'fixed',
                          'providerId': selection.providerId,
                          'modelId': selection.modelId,
                        },
                );
              },
            ),
          ),
        ),
        if (model != null && model.reasoning && model.thinkingLevels.length > 1)
          SettingRow(
            title: l.defaultThinkingLabel,
            control: SizedBox(
              width: 248,
              child: ThinkingSlider(
                levels: model.thinkingLevels,
                value: settings.defaultThinkingLevel,
                onSelected: canSave
                    ? (level) => _update(defaultThinkingLevel: level)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}
