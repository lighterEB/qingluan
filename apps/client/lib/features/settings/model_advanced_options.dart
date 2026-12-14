import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../l10n/generated/app_localizations.dart';

/// Only fields supported by the selected Pi API are editable.
class ModelAdvancedOptions extends StatelessWidget {
  const ModelAdvancedOptions({
    super.key,
    required this.api,
    required this.reasoning,
    required this.levels,
    required this.mappings,
    required this.compat,
    required this.enabled,
    required this.onMappingChanged,
    required this.onCompatChanged,
  });

  final String api;
  final bool reasoning;
  final List<String> levels;
  final Map<String, String> mappings;
  final Map<String, dynamic> compat;
  final bool enabled;
  final void Function(String, String) onMappingChanged;
  final void Function(String, dynamic) onCompatChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final completions = api == 'openai-completions';
    final responses = api == 'openai-responses';
    if (!reasoning && !completions && !responses) {
      return const SizedBox.shrink();
    }
    return ExpansionTile(
      title: Text(l10n.modelAdvancedOptions),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      children: [
        if (reasoning) ...[
          Text(
            l10n.thinkingMappingHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          for (final level in levels)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextFormField(
                key: ValueKey(level),
                initialValue: mappings[level] ?? '',
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: l10n.thinkingMappingLabel(level),
                  hintText: level == 'off' ? l10n.compatAuto : level,
                ),
                onChanged: (value) => onMappingChanged(level, value),
              ),
            ),
        ],
        if (completions || responses) ...[
          const SizedBox(height: 12),
          for (final field in <(String, String)>[
            ('supportsDeveloperRole', l10n.compatDeveloperRole),
            if (completions) ...[
              ('supportsStore', l10n.compatStore),
              ('supportsReasoningEffort', l10n.compatReasoningEffort),
              ('supportsUsageInStreaming', l10n.compatStreamingUsage),
            ],
            if (responses)
              ('supportsMaxOutputTokens', l10n.compatMaxOutputTokens),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: QingluanSelect<String>(
                value: compat[field.$1]?.toString() ?? 'auto',
                label: field.$2,
                enabled: enabled,
                options: [
                  QingluanSelectOption(value: 'auto', label: l10n.compatAuto),
                  QingluanSelectOption(value: 'true', label: l10n.compatYes),
                  QingluanSelectOption(value: 'false', label: l10n.compatNo),
                ],
                onChanged: (value) => onCompatChanged(
                  field.$1,
                  value == 'auto' ? null : value == 'true',
                ),
              ),
            ),
          if (completions)
            QingluanSelect<String>(
              value: compat['maxTokensField'] as String? ?? 'auto',
              label: l10n.compatOutputTokenField,
              enabled: enabled,
              options: [
                QingluanSelectOption(value: 'auto', label: l10n.compatAuto),
                const QingluanSelectOption(
                  value: 'max_tokens',
                  label: 'max_tokens',
                ),
                const QingluanSelectOption(
                  value: 'max_completion_tokens',
                  label: 'max_completion_tokens',
                ),
              ],
              onChanged: (value) => onCompatChanged(
                'maxTokensField',
                value == 'auto' ? null : value,
              ),
            ),
        ],
      ],
    );
  }
}
