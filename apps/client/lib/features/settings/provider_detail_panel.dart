import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_content.dart';
import 'settings_models.dart';

class ProviderDetailPanel extends StatefulWidget {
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
    required this.onModels,
    required this.onGlobalModels,
  });
  final ProviderItem provider;
  final TextEditingController nameController,
      baseUrlController,
      apiKeyController;
  final String selectedApi, directoryProtocol;
  final ValueChanged<String> onDirectoryProtocolChanged, onApiChanged;
  final bool dirty, busy, providerInUse, feedbackIsError;
  final String? feedback;
  final VoidCallback onNameChanged,
      onBaseUrlChanged,
      onApiKeyChanged,
      onSaveCustom,
      onSaveApiKey,
      onRemoveApiKey,
      onCheckConnection;
  final VoidCallback? onModels, onGlobalModels;
  @override
  State<ProviderDetailPanel> createState() => _ProviderDetailPanelState();
}

class _ProviderDetailPanelState extends State<ProviderDetailPanel> {
  bool _showKey = false;
  @override
  void didUpdateWidget(covariant ProviderDetailPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.busy &&
        !widget.busy &&
        widget.apiKeyController.text.isEmpty &&
        !widget.feedbackIsError) {
      _showKey = false;
    }
  }

  bool get locked => widget.busy || widget.providerInUse;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final p = widget.provider;
    final changed = widget.dirty || widget.apiKeyController.text.isNotEmpty;
    final check = p.lastCheck;
    return ListView(
      padding: const EdgeInsets.fromLTRB(1, 8, 1, 24),
      children: [
        if (widget.providerInUse)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(l.providerBusyNotice),
          ),
        if (widget.feedback case final feedback?)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              feedback,
              style: TextStyle(
                color: widget.feedbackIsError
                    ? Theme.of(context).colorScheme.error
                    : context.surfaces.success,
              ),
            ),
          ),
        SettingsGroup(
          title: l.providerConnectionSettings,
          children: [
            if (p.isCustom)
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: widget.baseUrlController,
                  readOnly: locked,
                  decoration: InputDecoration(
                    labelText: l.providerBaseUrlLabel,
                  ),
                  onChanged: (_) => widget.onBaseUrlChanged(),
                ),
              ),
            ..._credentials(l),
            SettingRow(
              title: l.providerCheckTitle,
              hint: changed || check == null
                  ? l.providerNotChecked
                  : l.providerLastCheck(check.message, check.latencyMs),
              control: OutlinedButton(
                onPressed: locked || changed || !p.configured
                    ? null
                    : widget.onCheckConnection,
                child: Text(l.checkConnection),
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: l.providerDirectoryTitle,
          children: [
            SettingRow(
              title: l.settingsManageModels,
              hint: l.providerModelsCountLabel(p.modelCount),
              control: TextButton.icon(
                onPressed: widget.onGlobalModels ?? widget.onModels,
                label: Text(l.providerViewModels),
                iconAlignment: IconAlignment.end,
                icon: const Icon(LucideIcons.chevronRight, size: 14),
              ),
            ),
            if (p.isCustom || p.configured)
              SettingRow(
                title: p.isCustom ? l.discoverModels : l.catalogModelSource,
                control: OutlinedButton(
                  onPressed: widget.onModels,
                  child: Text(
                    p.isCustom ? l.providerModelList : l.addCatalogModel,
                  ),
                ),
              ),
          ],
        ),
        if (p.isCustom) _advanced(l),
      ],
    );
  }

  List<Widget> _credentials(AppLocalizations l) {
    final p = widget.provider;
    final status = p.configured
        ? (p.authSource != null && p.authSource != 'api_key'
              ? l.apiKeyConfigured(p.authSource!)
              : l.providerStoredKey)
        : l.apiKeyNotConfigured;
    return [
      SettingRow(
        title: l.apiKeyLabel,
        hint: status,
        control: OutlinedButton(
          onPressed: locked ? null : () => setState(() => _showKey = true),
          child: Text(p.configured ? l.providerUpdateKey : l.providerSetupKey),
        ),
      ),
      if (_showKey || widget.apiKeyController.text.isNotEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: widget.apiKeyController,
                readOnly: locked,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l.apiKeyLabel,
                  helperText: l.apiKeyHint,
                  helperMaxLines: 3,
                ),
                onChanged: (_) => widget.onApiKeyChanged(),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  if (p.authSource == 'api_key')
                    OutlinedButton(
                      onPressed: locked ? null : widget.onRemoveApiKey,
                      child: Text(l.removeApiKey),
                    ),
                  FilledButton(
                    onPressed:
                        locked || widget.apiKeyController.text.trim().isEmpty
                        ? null
                        : widget.onSaveApiKey,
                    child: Text(l.saveApiKey),
                  ),
                ],
              ),
            ],
          ),
        ),
    ];
  }

  Widget _advanced(AppLocalizations l) => SettingsGroup(
    title: l.providerAdvancedTitle,
    children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          controller: widget.nameController,
          readOnly: locked,
          decoration: InputDecoration(labelText: l.providerNameLabel),
          onChanged: (_) => widget.onNameChanged(),
        ),
      ),
      SettingRow(
        title: l.providerApiTypeLabel,
        control: SizedBox(
          width: 230,
          child: QingluanSelect<String>(
            inline: true,
            value: widget.selectedApi,
            enabled: !locked,
            options: [
              for (final api in providerApiOptions)
                QingluanSelectOption(value: api, label: api),
            ],
            onChanged: widget.onApiChanged,
          ),
        ),
      ),
      SettingRow(
        title: l.modelDirectoryProtocol,
        control: SizedBox(
          width: 180,
          child: QingluanSelect<String>(
            inline: true,
            value: widget.directoryProtocol,
            enabled: !locked,
            options: const [
              QingluanSelectOption(value: 'openai', label: 'OpenAI'),
              QingluanSelectOption(value: 'anthropic', label: 'Anthropic'),
            ],
            onChanged: widget.onDirectoryProtocolChanged,
          ),
        ),
      ),
      if (widget.dirty)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: locked ? null : widget.onSaveCustom,
              child: Text(l.save),
            ),
          ),
        ),
    ],
  );
}
