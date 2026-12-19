import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';

/// 模型服务商右侧详情面板。
class ProviderDetailPanel extends StatelessWidget {
  const ProviderDetailPanel({
    super.key,
    required this.provider,
    required this.nameController,
    required this.baseUrlController,
    required this.apiKeyController,
    required this.selectedApi,
    required this.directoryProtocol,
    required this.onDirectoryProtocolChanged,
    required this.dirty,
    required this.busy,
    required this.providerInUse,
    required this.feedback,
    required this.feedbackIsError,
    required this.onNameChanged,
    required this.onBaseUrlChanged,
    required this.onApiKeyChanged,
    required this.onApiChanged,
    required this.onSaveCustom,
    required this.onSaveApiKey,
    required this.onRemoveApiKey,
    required this.onCheckConnection,
    required this.onDeleteProvider,
  });

  final ProviderItem provider;
  final TextEditingController nameController;
  final TextEditingController baseUrlController;
  final TextEditingController apiKeyController;
  final String selectedApi;
  final String directoryProtocol;
  final ValueChanged<String> onDirectoryProtocolChanged;
  final bool dirty;
  final bool busy;
  final bool providerInUse;
  final String? feedback;
  final bool feedbackIsError;
  final VoidCallback onNameChanged;
  final VoidCallback onBaseUrlChanged;
  final VoidCallback onApiKeyChanged;
  final ValueChanged<String> onApiChanged;
  final VoidCallback onSaveCustom;
  final VoidCallback onSaveApiKey;
  final VoidCallback onRemoveApiKey;
  final VoidCallback onCheckConnection;
  final VoidCallback onDeleteProvider;

  bool get settingsLocked => busy || providerInUse;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (providerInUse) ...[
          Text(
            l10n.providerBusyNotice,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
        ],
        if (provider.isCustom) ...[
          _buildCustomEditCard(l10n, surfaces),
          const SizedBox(height: 16),
        ],
        _buildCredentialCard(l10n, surfaces),
        const SizedBox(height: 16),
        _buildActionRow(l10n),
        if (feedback != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: feedbackIsError
                  ? scheme.errorContainer
                  : surfaces.successContainer,
              borderRadius: BorderRadius.circular(QingluanRadius.lg),
            ),
            child: Text(
              feedback!,
              style: TextStyle(
                color: feedbackIsError
                    ? scheme.onErrorContainer
                    : surfaces.success,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCustomEditCard(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        border: Border.all(color: surfaces.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: nameController,
            readOnly: settingsLocked,
            decoration: InputDecoration(labelText: l10n.providerNameLabel),
            onChanged: (_) => onNameChanged(),
          ),
          const SizedBox(height: 12),
          QingluanSelect<String>(
            value: selectedApi,
            label: l10n.providerApiTypeLabel,
            options: providerApiOptions
                .map(
                  (api) => QingluanSelectOption<String>(value: api, label: api),
                )
                .toList(growable: false),
            enabled: !settingsLocked,
            onChanged: (value) {
              onApiChanged(value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: baseUrlController,
            readOnly: settingsLocked,
            decoration: InputDecoration(labelText: l10n.providerBaseUrlLabel),
            onChanged: (_) => onBaseUrlChanged(),
          ),
          const SizedBox(height: 12),
          QingluanSelect<String>(
            value: directoryProtocol,
            label: l10n.modelDirectoryProtocol,
            options: const [
              QingluanSelectOption(value: 'openai', label: 'OpenAI'),
              QingluanSelectOption(value: 'anthropic', label: 'Anthropic'),
            ],
            enabled: !settingsLocked,
            onChanged: onDirectoryProtocolChanged,
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: settingsLocked || !dirty ? null : onSaveCustom,
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  Widget _buildCredentialCard(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
  ) {
    final statusText = switch (provider.authSource) {
      _ when !provider.configured => l10n.apiKeyNotConfigured,
      'api_key' => l10n.apiKeyConfigured(l10n.apiKeyLabel),
      null || '' => l10n.providerConfigured,
      final source => l10n.apiKeyConfigured(source),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.xl),
        border: Border.all(color: surfaces.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            statusText,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: provider.configured ? surfaces.success : surfaces.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.apiKeyHint,
            style: TextStyle(fontSize: 12.5, color: surfaces.inkSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: apiKeyController,
            onChanged: (_) => onApiKeyChanged(),
            obscureText: true,
            readOnly: settingsLocked,
            decoration: InputDecoration(
              labelText: l10n.apiKeyLabel,
              hintText: 'sk-...',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed:
                    settingsLocked || apiKeyController.text.trim().isEmpty
                    ? null
                    : onSaveApiKey,
                child: Text(l10n.saveApiKey),
              ),
              if (provider.authSource == 'api_key')
                OutlinedButton(
                  onPressed: settingsLocked ? null : onRemoveApiKey,
                  child: Text(l10n.removeApiKey),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionRow(AppLocalizations l10n) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: busy || dirty || apiKeyController.text.isNotEmpty
              ? null
              : onCheckConnection,
          icon: const Icon(LucideIcons.network, size: 16),
          label: Text(l10n.checkConnection),
        ),
        if (provider.isCustom)
          TextButton.icon(
            onPressed: settingsLocked ? null : onDeleteProvider,
            icon: const Icon(LucideIcons.trash2, size: 16),
            label: Text(l10n.deleteProvider),
          ),
        if (provider.lastCheck != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.providerLastCheck(
                provider.lastCheck!.message,
                provider.lastCheck!.latencyMs,
              ),
              style: const TextStyle(fontSize: 12),
            ),
          ),
      ],
    );
  }
}
