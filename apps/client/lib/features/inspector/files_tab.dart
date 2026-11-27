import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'inspector_provider.dart';

class FilesTab extends ConsumerWidget {
  const FilesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(inspectorProvider);
    final sessionsState = ref.watch(sessionsProvider);
    final workspaceId =
        sessionsState.selectedSession?.workspaceId ??
        sessionsState.draft.workspaceId;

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
                  onChanged: (v) {
                    ref.read(inspectorProvider.notifier).setFileFilter(v);
                    ref.read(inspectorProvider.notifier).loadFiles(workspaceId);
                  },
                  decoration: InputDecoration(
                    hintText: l10n.filterFiles,
                    prefixIcon: const Icon(Icons.search, size: 16),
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
                icon: const Icon(Icons.refresh),
                onPressed: () =>
                    ref.read(inspectorProvider.notifier).loadFiles(workspaceId),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: state.files.isEmpty
              ? Center(
                  child: Text(
                    l10n.noMatchingFiles,
                    style: TextStyle(color: surfaces.inkMuted),
                  ),
                )
              : ListView.builder(
                  itemCount: state.files.length,
                  itemBuilder: (context, index) {
                    final item = state.files[index];
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: Icon(
                        item.isDirectory
                            ? Icons.folder_outlined
                            : Icons.description_outlined,
                        size: 16,
                        color: surfaces.inkSecondary,
                      ),
                      title: Text(
                        item.path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontFamily: 'monospace',
                        ),
                      ),
                      onTap: item.isDirectory
                          ? null
                          : () => ref
                                .read(inspectorProvider.notifier)
                                .loadFilePreview(workspaceId, item.path),
                    );
                  },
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
                        fontFamily: 'monospace',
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
