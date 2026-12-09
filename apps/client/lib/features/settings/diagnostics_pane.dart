import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../core/runtime/runtime_interruption_dialog.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_models.dart';
import 'diagnostics_summary.dart';
import 'settings_provider.dart';

/// 运行环境状态与诊断面板。
class DiagnosticsPane extends ConsumerStatefulWidget {
  const DiagnosticsPane({super.key});

  @override
  ConsumerState<DiagnosticsPane> createState() => _DiagnosticsPaneState();
}

class _DiagnosticsPaneState extends ConsumerState<DiagnosticsPane> {
  bool _restarting = false;
  bool _preparingSummary = false;

  Future<void> _copySummary() async {
    final l10n = AppLocalizations.of(context)!;
    final platform = Theme.of(context).platform;
    final api = ref.read(runtimeApiProvider);
    setState(() => _preparingSummary = true);
    RuntimeDiagnosticsData? current;
    try {
      if (api != null) {
        final data = await api.getJson('/api/diagnostics');
        final raw = data['diagnostics'];
        if (raw is Map<String, dynamic> &&
            raw['activeTasks'] is int &&
            raw['availableModels'] is int) {
          current = RuntimeDiagnosticsData.fromJson(raw);
        }
      }
    } on Exception {
      // Unknown is preferable to reporting a stale count.
    } finally {
      if (mounted) setState(() => _preparingSummary = false);
    }
    if (!mounted) return;
    final summary = buildDiagnosticsSummary(
      connection: ref.read(runtimeControllerProvider),
      platform: platform,
      diagnostics: ref.read(runtimeApiProvider) == api ? current : null,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => QingluanAlertDialog(
        title: Text(l10n.diagnosticsCopy),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(child: SelectableText(summary)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.copy),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await Clipboard.setData(ClipboardData(text: summary));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.diagnosticsCopied)));
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.diagnosticsCopyFailed)));
      }
    }
  }

  Future<void> _restartRuntime() async {
    setState(() => _restarting = true);
    try {
      await interruptRuntime(context, ref, RuntimeInterruption.restart);
    } finally {
      if (mounted) setState(() => _restarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final runtimeState = ref.watch(runtimeControllerProvider);
    final diagnostics = ref.watch(
      settingsBundleProvider.select((b) => b.diagnostics),
    );
    final endpoint = runtimeState.endpoint;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          l10n.settingsDiagnostics,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaces.subtle,
            borderRadius: BorderRadius.circular(QingluanRadius.xl),
            border: Border.all(color: surfaces.border),
          ),
          child: Column(
            children: [
              _InfoRow(
                label: l10n.connStatusLabel,
                value: runtimeConnectionLabel(l10n, runtimeState.phase),
              ),
              _InfoRow(label: l10n.runModeLabel, value: l10n.runModeLocal),
              _InfoRow(
                label: l10n.activeTasksLabel,
                value: '${diagnostics?.activeTasks ?? 0}',
              ),
              _InfoRow(
                label: l10n.availableModelsCountLabel,
                value: '${diagnostics?.availableModels ?? 0}',
              ),
              _InfoRow(
                label: l10n.appVersionLabel,
                value: diagnostics?.appVersion ?? endpoint?.version ?? '-',
              ),
              _InfoRow(
                label: l10n.piVersionLabel,
                value: diagnostics?.piVersion ?? endpoint?.piVersion ?? '-',
              ),
              if (endpoint != null)
                _InfoRow(
                  label: l10n.localServicePortLabel,
                  value: '${endpoint.host}:${endpoint.port}',
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: _restarting
                  ? null
                  : () => ref
                        .read(runtimeControllerProvider.notifier)
                        .reconnect(),
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: Text(l10n.reconnect),
            ),
            OutlinedButton.icon(
              onPressed: _restarting ? null : _restartRuntime,
              icon: const Icon(LucideIcons.rotateCcw, size: 16),
              label: Text(l10n.restartRuntime),
            ),
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.copy, size: 16),
              label: Text(l10n.diagnosticsCopy),
              onPressed: _preparingSummary ? null : _copySummary,
            ),
          ],
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            child: Text(label, style: TextStyle(color: surfaces.inkSecondary)),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
