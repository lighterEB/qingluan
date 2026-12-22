import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';

String providerStatus(AppLocalizations l, ProviderItem provider) {
  if (!provider.configured) return l.providerNotConfigured;
  if (!provider.enabled) return l.providerStatusDisabled;
  return switch (provider.lastCheck?.ok) {
    null => l.providerConfigured,
    false => l.providerStatusCheckFailed,
    true => l.providerStatusConnected,
  };
}
