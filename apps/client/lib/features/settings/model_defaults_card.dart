import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/theme.dart';
import '../../app/v4_surface.dart';
import '../../l10n/generated/app_localizations.dart';
import 'add_model_dialog.dart';
import 'settings_models.dart';
import 'settings_provider.dart';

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
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final bundle = ref.watch(settingsBundleProvider);
    final fixedSelection =
        bundle.settings.defaultModelMode == 'fixed' &&
            bundle.settings.defaultModelProvider != null &&
            bundle.settings.defaultModelId != null
        ? (
            providerId: bundle.settings.defaultModelProvider!,
            modelId: bundle.settings.defaultModelId!,
          )
        : null;
    final defaultModelValue = fixedSelection == null
        ? '__auto__'
        : encodeModelSelection(
            fixedSelection.providerId,
            fixedSelection.modelId,
          );
    final defaultModelUnavailable =
        fixedSelection != null &&
        !bundle.availableModels.any(
          (model) =>
              model.providerId == fixedSelection.providerId &&
              model.modelId == fixedSelection.modelId,
        );
    final canSave = widget.enabled && !_saving;
    final unavailableModel = defaultModelUnavailable
        ? bundle.models
              .where(
                (model) =>
                    model.providerId == fixedSelection.providerId &&
                    model.modelId == fixedSelection.modelId,
              )
              .firstOrNull
        : null;
    final unavailableLabel = unavailableModel == null
        ? '${bundle.settings.defaultModelProvider} · ${bundle.settings.defaultModelId}'
        : '${unavailableModel.name} (${unavailableModel.providerId})';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        border: Border(top: BorderSide(color: surfaces.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final modelPicker = V4FieldGroup(
            label: l10n.defaultModelLabel,
            child: QingluanSelect<String>(
              value: defaultModelValue,
              enabled: canSave,
              options: [
                QingluanSelectOption<String>(
                  value: '__auto__',
                  label: l10n.defaultModelAuto,
                ),
                if (defaultModelUnavailable)
                  QingluanSelectOption<String>(
                    value: defaultModelValue,
                    enabled: false,
                    label: '$unavailableLabel · ${l10n.unavailableModelSuffix}',
                  ),
                ...bundle.availableModels.map(
                  (m) => QingluanSelectOption<String>(
                    value: m.key,
                    label: '${m.name} (${m.providerId})',
                  ),
                ),
              ],
              onChanged: (value) async {
                if (value == '__auto__') {
                  await _update(defaultModel: {'mode': 'auto'});
                } else {
                  final selection = parseModelSelection(value);
                  if (selection != null) {
                    await _update(
                      defaultModel: {
                        'mode': 'fixed',
                        'providerId': selection.providerId,
                        'modelId': selection.modelId,
                      },
                    );
                  }
                }
              },
            ),
          );
          final thinkingPicker = V4FieldGroup(
            label: l10n.defaultThinkingLabel,
            child: QingluanSelect<String>(
              value:
                  allModelThinkingLevels.contains(
                    bundle.settings.defaultThinkingLevel,
                  )
                  ? bundle.settings.defaultThinkingLevel
                  : 'medium',
              enabled: canSave,
              options: allModelThinkingLevels
                  .map(
                    (level) => QingluanSelectOption<String>(
                      value: level,
                      label: thinkingLevelLabel(l10n, level),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) async {
                await _update(defaultThinkingLevel: value);
              },
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (constraints.maxWidth >= 420)
                Row(
                  children: [
                    Expanded(flex: 3, child: modelPicker),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: thinkingPicker),
                  ],
                )
              else ...[
                modelPicker,
                const SizedBox(height: 12),
                thinkingPicker,
              ],
              if (defaultModelUnavailable) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.modelUnavailableNotice,
                  style: TextStyle(color: surfaces.inkSecondary),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
