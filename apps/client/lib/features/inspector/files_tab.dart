import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'files_tree.dart';
import 'html_artifact.dart';
import 'inspector_provider.dart';

class FilesTab extends ConsumerStatefulWidget {
  const FilesTab({super.key});

  @override
  ConsumerState<FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends ConsumerState<FilesTab> {
  late final TextEditingController _filterController;

  @override
  void initState() {
    super.initState();
    _filterController = TextEditingController(
      text: ref.read(inspectorProvider).fileFilter,
    );
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(inspectorProvider);
    final sessionsState = ref.watch(sessionsProvider);
    final workspaceId = sessionsState.activeWorkspaceId;

    if (workspaceId == null) {
      return Center(
        child: Text(
          l10n.noWorkspaceForInspector,
          style: TextStyle(color: surfaces.inkMuted),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _filterController,
                  onChanged: (v) {
                    ref.read(inspectorProvider.notifier).setFileFilter(v);
                    ref.read(inspectorProvider.notifier).loadFiles(workspaceId);
                  },
                  decoration: InputDecoration(
                    hintText: l10n.filterFiles,
                    prefixIcon: const Icon(LucideIcons.search, size: 16),
                    isDense: true,
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                iconSize: 16,
                icon: const Icon(LucideIcons.refreshCw),
                onPressed: () =>
                    ref.read(inspectorProvider.notifier).loadFiles(workspaceId),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: FilesTree(
            key: ValueKey((workspaceId, state.fileFilter.trim())),
            files: state.files,
            selectedPath: state.selectedPreview?.path,
            onSelectFile: (path) => ref
                .read(inspectorProvider.notifier)
                .loadFilePreview(workspaceId, path),
          ),
        ),
        if (state.selectedPreview != null) ...[
          const Divider(height: 1),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    state.selectedPreview!.path,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: surfaces.ink,
                    ),
                  ),
                  if (!state.selectedPreview!.isBinary &&
                      isHtmlPath(state.selectedPreview!.path))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(LucideIcons.panelRightOpen, size: 16),
                        label: Text(l10n.artifactOpenPanel),
                        onPressed: () {
                          final file = state.selectedPreview!;
                          ref
                              .read(inspectorProvider.notifier)
                              .openArtifact(
                                HtmlArtifact(
                                  title: file.path,
                                  source: file.content ?? '',
                                  workspaceId: workspaceId,
                                  path: file.path,
                                  truncated: file.truncated,
                                ),
                              );
                        },
                      ),
                    ),
                  const SizedBox(height: 6),
                  if (state.selectedPreview!.isBinary)
                    Text(
                      l10n.binaryFileNotice,
                      style: TextStyle(color: surfaces.inkMuted),
                    )
                  else ...[
                    if (state.selectedPreview!.truncated)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          l10n.fileTruncatedNotice,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Theme.of(context).colorScheme.tertiary,
                          ),
                        ),
                      ),
                    SelectableText(
                      state.selectedPreview!.content ?? '',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontFamily: QingluanFonts.mono,
                        fontFamilyFallback: QingluanFonts.monoFallback,
                        color: surfaces.ink,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
