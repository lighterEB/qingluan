import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';

class ProviderProtocolFields extends StatelessWidget {
  const ProviderProtocolFields({
    super.key,
    required this.api,
    required this.directoryProtocol,
    required this.enabled,
    required this.onApiChanged,
    required this.onDirectoryChanged,
  });
  final String api;
  final String directoryProtocol;
  final bool enabled;
  final ValueChanged<String> onApiChanged;
  final ValueChanged<String> onDirectoryChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: QingluanSelect<String>(
            value: api,
            label: l10n.providerApiTypeLabel,
            enabled: enabled,
            options: [
              for (final item in providerApiOptions)
                QingluanSelectOption(value: item, label: item),
            ],
            onChanged: onApiChanged,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: QingluanSelect<String>(
            value: directoryProtocol,
            label: l10n.modelDirectoryProtocol,
            enabled: enabled,
            options: const [
              QingluanSelectOption(value: 'openai', label: 'OpenAI'),
              QingluanSelectOption(value: 'anthropic', label: 'Anthropic'),
            ],
            onChanged: onDirectoryChanged,
          ),
        ),
      ],
    );
  }
}
