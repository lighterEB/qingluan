import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/app_version.dart';
import '../../l10n/generated/app_localizations.dart';
import 'update_provider.dart';

class UpdatesPane extends ConsumerWidget {
  const UpdatesPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final surfaces = context.surfaces;
    final state = ref.watch(updateControllerProvider);
    final controller = ref.read(updateControllerProvider.notifier);
    final busy =
        state.phase == UpdatePhase.checking ||
        state.phase == UpdatePhase.downloading;
    final channel = appVersion.contains('-')
        ? l10n.updateChannelPreview
        : l10n.updateChannelStable;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            children: [
              Text(l10n.settingsUpdates, style: theme.textTheme.titleLarge),
              const SizedBox(height: 18),
              _InfoRow(label: l10n.updateCurrentVersion, value: appVersion),
              const Divider(height: 1),
              _InfoRow(label: l10n.updateChannel, value: channel),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Row(
                  children: [
                    Expanded(child: _statusText(context, l10n, state)),
                    FilledButton.icon(
                      onPressed: busy
                          ? null
                          : () => controller.checkForUpdates(
                              notifyOnAvailable: true,
                            ),
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                      label: Text(
                        state.phase == UpdatePhase.checking
                            ? l10n.updateChecking
                            : l10n.updateCheck,
                      ),
                    ),
                  ],
                ),
              ),
              if (state.phase == UpdatePhase.checking) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 12),
              ],
              if (state.phase == UpdatePhase.downloading) ...[
                LinearProgressIndicator(value: state.progress),
                const SizedBox(height: 8),
                Text(
                  state.progress == null
                      ? l10n.updateDownloading
                      : '${l10n.updateDownloading} ${(state.progress! * 100).round()}%',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: surfaces.inkSecondary,
                  ),
                ),
              ],
              if (state.phase == UpdatePhase.error) ...[
                Text(
                  state.error ?? l10n.updateFailed,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                if (state.release != null) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : controller.downloadUpdate,
                      icon: const Icon(LucideIcons.download, size: 16),
                      label: Text(l10n.updateRetryDownload),
                    ),
                  ),
                ],
              ],
              if (state.release case final release?) ...[
                const Divider(height: 28),
                Text(
                  l10n.updateAvailableTitle(release.version),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.updatePublishedAt(
                    '${release.publishedAt.year.toString().padLeft(4, '0')}-'
                    '${release.publishedAt.month.toString().padLeft(2, '0')}-'
                    '${release.publishedAt.day.toString().padLeft(2, '0')}',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: surfaces.inkSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.updatePackageSize(_formatBytes(release.package.size)),
                  style: theme.textTheme.bodySmall,
                ),
                if (release.notes.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    l10n.updateReleaseNotes,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    release.notes,
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.55),
                  ),
                ],
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => launchUrl(
                      release.releaseUrl,
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(LucideIcons.externalLink, size: 15),
                    label: Text(l10n.updateViewRelease),
                  ),
                ),
              ],
              if (state.downloaded case final downloaded?) ...[
                const Divider(height: 28),
                Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.updateDownloadComplete,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(l10n.updateDownloadPath, style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                SelectableText(
                  downloaded.path,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: QingluanFonts.mono,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _openDownloadFolder(context, downloaded.path),
                    icon: const Icon(LucideIcons.folderOpen, size: 16),
                    label: Text(l10n.updateOpenFolder),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusText(
    BuildContext context,
    AppLocalizations l10n,
    UpdateState state,
  ) {
    final color = state.phase == UpdatePhase.error
        ? Theme.of(context).colorScheme.error
        : context.surfaces.inkSecondary;
    final text = switch (state.phase) {
      UpdatePhase.idle => l10n.updateIdle,
      UpdatePhase.checking => l10n.updateChecking,
      UpdatePhase.noReleases => l10n.updateNoReleases,
      UpdatePhase.upToDate => l10n.updateUpToDate,
      UpdatePhase.available => l10n.updateFound,
      UpdatePhase.downloading => l10n.updateDownloading,
      UpdatePhase.downloaded => l10n.updateDownloadComplete,
      UpdatePhase.error => state.error ?? l10n.updateFailed,
    };
    return Text(text, style: TextStyle(color: color));
  }

  Future<void> _openDownloadFolder(
    BuildContext context,
    String filePath,
  ) async {
    final directory = File(filePath).parent.path;
    final command = Platform.isMacOS
        ? 'open'
        : Platform.isWindows
        ? 'explorer'
        : 'xdg-open';
    try {
      await Process.start(command, [
        directory,
      ], mode: ProcessStartMode.detached);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.updateOpenFolderFailed),
          ),
        );
      }
    }
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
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
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: surfaces.inkSecondary),
          ),
        ],
      ),
    );
  }
}
