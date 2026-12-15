import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'provider_protocol_fields.dart';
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

    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: ListView(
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
              _buildCustomFields(l10n),
              const SizedBox(height: 16),
              Divider(height: 1, color: surfaces.border),
              const SizedBox(height: 16),
            ],
            _buildCredentials(l10n, surfaces),
            const SizedBox(height: 16),
            _buildActionRow(l10n),
            if (dirty || apiKeyController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.saveBeforeConnectionCheck,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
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
        ),
      ),
    );
  }

  Widget _buildCustomFields(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: nameController,
          readOnly: settingsLocked,
          decoration: InputDecoration(labelText: l10n.providerNameLabel),
          onChanged: (_) => onNameChanged(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: baseUrlController,
          readOnly: settingsLocked,
          decoration: InputDecoration(labelText: l10n.providerBaseUrlLabel),
          onChanged: (_) => onBaseUrlChanged(),
        ),
        const SizedBox(height: 12),
        ProviderProtocolFields(
          api: selectedApi,
          directoryProtocol: directoryProtocol,
          enabled: !settingsLocked,
          onApiChanged: onApiChanged,
          onDirectoryChanged: onDirectoryProtocolChanged,
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: settingsLocked || !dirty ? null : onSaveCustom,
          child: Text(l10n.save),
        ),
      ],
    );
  }

  Widget _buildCredentials(
    AppLocalizations l10n,
    QingluanSurfaceColors surfaces,
  ) {
    final statusText = provider.configured
        ? l10n.apiKeyConfigured(provider.authSource ?? 'local')
        : l10n.apiKeyNotConfigured;
    return Column(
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
              onPressed: settingsLocked || apiKeyController.text.trim().isEmpty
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
