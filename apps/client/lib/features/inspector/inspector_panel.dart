import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'changes_tab.dart';
import 'artifact_tab.dart';
import 'context_tab.dart';
import 'files_tab.dart';
import 'inspector_provider.dart';
import 'subagents_tab.dart';

class InspectorPanel extends ConsumerWidget {
  const InspectorPanel({
    super.key,
    this.width,
    this.focusCloseButton = false,
    this.onClose,
  });

  /// 由工作台传入实际可用宽度；独立渲染时使用用户保存的宽度。
  final double? width;
  final bool focusCloseButton;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(inspectorProvider);

    return SizedBox(
      width: width ?? state.width,
      child: Material(
        color: surfaces.sheet,
        child: Column(
          children: [
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: surfaces.border)),
              ),
              child: Row(
                children: [
                  _TabButton(
                    label: l10n.inspectorChanges,
                    selected: state.tab == InspectorTab.changes,
                    onTap: () {
                      ref
                          .read(inspectorProvider.notifier)
                          .setTab(InspectorTab.changes);
                      ref.read(inspectorProvider.notifier).refreshActiveTab();
                    },
                  ),
                  _TabButton(
                    label: l10n.inspectorFiles,
                    selected: state.tab == InspectorTab.files,
                    onTap: () {
                      ref
                          .read(inspectorProvider.notifier)
                          .setTab(InspectorTab.files);
                      ref.read(inspectorProvider.notifier).refreshActiveTab();
                    },
                  ),
                  _TabButton(
                    label: l10n.inspectorContext,
                    selected: state.tab == InspectorTab.context,
                    onTap: () {
                      ref
                          .read(inspectorProvider.notifier)
                          .setTab(InspectorTab.context);
                      ref.read(inspectorProvider.notifier).refreshActiveTab();
                    },
                  ),
                  _TabButton(
                    label: l10n.inspectorSubagents,
                    selected: state.tab == InspectorTab.subagents,
                    onTap: () {
                      ref
                          .read(inspectorProvider.notifier)
                          .setTab(InspectorTab.subagents);
                      ref.read(inspectorProvider.notifier).refreshActiveTab();
                    },
                  ),
                  if (state.selectedArtifact != null)
                    Flexible(
                      child: _TabButton(
                        label: l10n.inspectorArtifact,
                        selected: state.tab == InspectorTab.artifact,
                        onTap: () => ref
                            .read(inspectorProvider.notifier)
                            .setTab(InspectorTab.artifact),
                      ),
                    ),
                  const Spacer(),
                  IconButton(
                    iconSize: 18,
                    tooltip: l10n.close,
                    autofocus: focusCloseButton,
                    icon: const Icon(LucideIcons.x),
                    onPressed:
                        onClose ??
                        () => ref
                            .read(sessionsProvider.notifier)
                            .setInspectorOpen(false),
                  ),
                ],
              ),
            ),
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  state.error!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            Expanded(
              child: switch (state.tab) {
                InspectorTab.changes => const ChangesTab(),
                InspectorTab.files => const FilesTab(),
                InspectorTab.context => const ContextTab(),
                InspectorTab.subagents => const SubagentsTab(),
                InspectorTab.artifact => const ArtifactTab(),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: selected ? surfaces.selected : Colors.transparent,
        foregroundColor: selected ? surfaces.ink : surfaces.inkSecondary,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: const Size(0, 30),
      ),
      child: Text(label, style: const TextStyle(fontSize: 12.5)),
    );
  }
}
