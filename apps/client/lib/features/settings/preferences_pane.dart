import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/select.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../core/storage/appearance_storage.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import '../workspace/workspace_provider.dart';
import 'advanced_settings_card.dart';
import 'assistants_provider.dart';
import 'settings_content.dart';
import 'settings_provider.dart';

class PreferencesPane extends ConsumerWidget {
  const PreferencesPane({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final prefs = ref.watch(appearanceProvider);
    final save = ref.read(appearanceProvider.notifier).update;
    final connected = ref.watch(runtimeApiProvider) != null;
    final data = ref.watch(advancedSettingsProvider);
    final modified = Theme.of(context).platform == TargetPlatform.macOS
        ? l.settingsCmdEnter
        : l.settingsCtrlEnter;
    return SettingsContent(
      title: l.settingsPreferences,
      description: l.preferencesDescription,
      children: [
        const _GeneralSettings(),
        SettingsGroup(
          title: l.settingsConversation,
          children: [
            SettingRow(
              title: l.shortcutSend,
              hint: l.settingsSendKeyHint,
              control: SizedBox(
                width: 170,
                child: QingluanSelect<bool>(
                  inline: true,
                  value: prefs.modifiedEnter,
                  options: [
                    const QingluanSelectOption(value: false, label: 'Enter'),
                    QingluanSelectOption(value: true, label: modified),
                  ],
                  onChanged: (v) => save(prefs.copyWith(modifiedEnter: v)),
                ),
              ),
            ),
            SettingRow(
              title: l.settingsFollowUp,
              hint: switch (prefs.followUpBehavior) {
                FollowUpBehavior.choose => l.settingsFollowUpHint,
                FollowUpBehavior.steer => l.composerSteeringHint,
                FollowUpBehavior.queue => l.composerFollowUpHint,
              },
              control: SizedBox(
                width: 180,
                child: QingluanSelect<FollowUpBehavior>(
                  inline: true,
                  value: prefs.followUpBehavior,
                  options: [
                    QingluanSelectOption(
                      value: FollowUpBehavior.choose,
                      label: l.settingsChooseLater,
                    ),
                    QingluanSelectOption(
                      value: FollowUpBehavior.steer,
                      label: l.settingsSteer,
                    ),
                    QingluanSelectOption(
                      value: FollowUpBehavior.queue,
                      label: l.settingsEnqueue,
                    ),
                  ],
                  onChanged: (v) => save(prefs.copyWith(followUpBehavior: v)),
                ),
              ),
            ),
            SettingSwitch(
              title: l.showThinkingLabel,
              hint: l.showThinkingDesc,
              value: prefs.showThinking,
              onChanged: (v) => save(prefs.copyWith(showThinking: v)),
            ),
            SettingSwitch(
              title: l.settingsFoldTools,
              hint: l.settingsFoldHint,
              value: prefs.foldTools,
              onChanged: (v) => save(prefs.copyWith(foldTools: v)),
            ),
            SettingSwitch(
              title: l.settingsFollowLatest,
              hint: l.settingsFollowHint,
              value: prefs.followLatest,
              onChanged: (v) => save(prefs.copyWith(followLatest: v)),
            ),
          ],
        ),
        SettingsGroup(
          title: l.settingsContext,
          children: [
            SettingSwitch(
              title: l.advancedCompaction,
              hint: l.settingsCompactionHint,
              value: data.compactionEnabled,
              onChanged: connected
                  ? (v) => patchAdvanced(context, ref, {'compactionEnabled': v})
                  : null,
            ),
            SettingSwitch(
              title: l.settingsUsage,
              value: prefs.showUsage,
              onChanged: (v) => save(prefs.copyWith(showUsage: v)),
            ),
          ],
        ),
      ],
    );
  }
}

class _GeneralSettings extends ConsumerWidget {
  const _GeneralSettings();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final prefs = ref.watch(appearanceProvider);
    final connected = ref.watch(runtimeApiProvider) != null;
    final policy = ref.watch(
      settingsBundleProvider.select((s) => s.settings.approvalPolicy),
    );
    final workspaces = ref.watch(workspacesProvider).where((w) => w.exists);
    final catalog = ref.watch(assistantsProvider);
    final roles = catalog.assistants.where((a) => a.canBePrimary);
    final builtIn = catalog.assistantFor(null);
    final save = ref.read(appearanceProvider.notifier).update;
    return SettingsGroup(
      title: l.settingsGeneral,
      children: [
        SettingRow(
          title: l.settingsStartLocation,
          hint: l.settingsStartHint,
          control: SizedBox(
            width: 220,
            child: QingluanSelect<String>(
              key: const Key('default_workspace'),
              inline: true,
              value: prefs.defaultWorkspaceId,
              enabled: connected,
              options: [
                QingluanSelectOption(value: '', label: l.freeChat),
                if (prefs.defaultWorkspaceId.isNotEmpty &&
                    !workspaces.any((w) => w.id == prefs.defaultWorkspaceId))
                  QingluanSelectOption(
                    value: prefs.defaultWorkspaceId,
                    label: l.workspaceMissingShort,
                    enabled: false,
                  ),
                for (final w in workspaces)
                  QingluanSelectOption(value: w.id, label: w.name),
              ],
              onChanged: (id) {
                ref
                    .read(sessionsProvider.notifier)
                    .setEmptyDraftDefaults(workspaceId: id);
                save(prefs.copyWith(defaultWorkspaceId: id));
              },
            ),
          ),
        ),
        SettingRow(
          title: l.assistantDefaultLabel,
          control: SizedBox(
            width: 220,
            child: QingluanSelect<String>(
              inline: true,
              key: const Key('default_assistant'),
              enabled: connected,
              value: prefs.defaultAssistantId,
              options: [
                QingluanSelectOption(value: '', label: l.assistantDefaultLabel),
                if (prefs.defaultAssistantId.isNotEmpty &&
                    !roles.any((a) => a.id == prefs.defaultAssistantId))
                  QingluanSelectOption(
                    value: prefs.defaultAssistantId,
                    label: l.assistantSkillUnavailable,
                    enabled: false,
                  ),
                for (final a in roles)
                  if (a.id != builtIn?.id || a.id == prefs.defaultAssistantId)
                    QingluanSelectOption(value: a.id, label: a.name),
              ],
              onChanged: (id) {
                ref
                    .read(sessionsProvider.notifier)
                    .setEmptyDraftDefaults(assistantId: id);
                save(prefs.copyWith(defaultAssistantId: id));
              },
            ),
          ),
        ),
        SettingRow(
          title: l.approvalPolicyLabel,
          hint: l.settingsPolicyHint,
          control: SizedBox(
            width: 190,
            child: QingluanSelect<String>(
              inline: true,
              value: policy,
              enabled: connected,
              options: [
                QingluanSelectOption(
                  value: 'always',
                  label: l.approvalPolicyAlwaysShort,
                ),
                QingluanSelectOption(
                  value: 'high_risk',
                  label: l.approvalPolicyHighRiskShort,
                ),
                QingluanSelectOption(
                  value: 'lead_auto',
                  label: l.approvalPolicyLeadAutoShort,
                ),
              ],
              onChanged: (value) async {
                try {
                  await ref
                      .read(settingsBundleProvider.notifier)
                      .updateAppSettings(approvalPolicy: value);
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('$error')));
                  }
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}
