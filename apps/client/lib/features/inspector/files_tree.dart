import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'inspector_models.dart';

class FilesTree extends StatefulWidget {
  const FilesTree({
    required this.files,
    required this.selectedPath,
    required this.onSelectFile,
    super.key,
  });

  final List<WorkspaceFileItem> files;
  final String? selectedPath;
  final ValueChanged<String> onSelectFile;

  @override
  State<FilesTree> createState() => _FilesTreeState();
}

class _FilesTreeState extends State<FilesTree> {
  final Set<String> _collapsedDirectories = {};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rows = _visibleRows(widget.files);
    if (rows.isEmpty) {
      return Center(
        child: Text(
          l10n.noMatchingFiles,
          style: TextStyle(color: context.surfaces.inkMuted),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        return _FileTreeTile(
          key: ValueKey(row.node.path),
          node: row.node,
          depth: row.depth,
          isExpanded: !_collapsedDirectories.contains(row.node.path),
          isSelected: widget.selectedPath == row.node.path,
          onTap: () {
            if (row.node.isDirectory) {
              _toggleDirectory(row.node);
            } else {
              widget.onSelectFile(row.node.path);
            }
          },
          onCopyPath: () => _copyPath(context, row.node.path, l10n.copied),
        );
      },
    );
  }

  List<_VisibleFileRow> _visibleRows(List<WorkspaceFileItem> files) {
    final rows = <_VisibleFileRow>[];

    void addChildren(List<_FileTreeNode> nodes, int depth) {
      for (final node in nodes) {
        rows.add(_VisibleFileRow(node: node, depth: depth));
        if (node.isDirectory &&
            !_collapsedDirectories.contains(node.path) &&
            node.children.isNotEmpty) {
          addChildren(node.children, depth + 1);
        }
      }
    }

    addChildren(_buildFileTree(files), 0);
    return rows;
  }

  void _toggleDirectory(_FileTreeNode node) {
    if (node.children.isEmpty) return;
    setState(() {
      if (!_collapsedDirectories.add(node.path)) {
        _collapsedDirectories.remove(node.path);
      }
    });
  }

  Future<void> _copyPath(
    BuildContext context,
    String path,
    String copiedMessage,
  ) async {
    await Clipboard.setData(ClipboardData(text: path));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(copiedMessage)));
  }
}

List<_FileTreeNode> _buildFileTree(List<WorkspaceFileItem> files) {
  final nodesByPath = <String, _FileTreeNode>{};
  final rootNodes = <String, _FileTreeNode>{};

  for (final file in files) {
    final segments = file.path.split('/');
    _FileTreeNode? parent;

    for (var index = 0; index < segments.length; index++) {
      final name = segments[index];
      final path = segments.take(index + 1).join('/');
      final isEntry = index == segments.length - 1;
      final node = nodesByPath.putIfAbsent(
        path,
        () => _FileTreeNode(path: path, name: name, isDirectory: !isEntry),
      );

      if (isEntry) {
        node.name = file.name;
        node.isDirectory = file.isDirectory;
      }

      if (parent == null) {
        rootNodes[path] = node;
      } else {
        parent.childrenByPath[path] = node;
      }
      parent = node;
    }
  }

  return _sortFileTree(rootNodes.values.toList());
}

List<_FileTreeNode> _sortFileTree(List<_FileTreeNode> nodes) {
  nodes.sort((left, right) {
    if (left.isDirectory != right.isDirectory) {
      return left.isDirectory ? -1 : 1;
    }
    return left.name.compareTo(right.name);
  });
  for (final node in nodes) {
    node.children = _sortFileTree(node.childrenByPath.values.toList());
  }
  return nodes;
}

class _FileTreeNode {
  _FileTreeNode({
    required this.path,
    required this.name,
    required this.isDirectory,
  });

  final String path;
  String name;
  bool isDirectory;
  final Map<String, _FileTreeNode> childrenByPath = {};
  List<_FileTreeNode> children = const [];
}

class _VisibleFileRow {
  const _VisibleFileRow({required this.node, required this.depth});

  final _FileTreeNode node;
  final int depth;
}

class _FileTreeTile extends StatelessWidget {
  const _FileTreeTile({
    required this.node,
    required this.depth,
    required this.isExpanded,
    required this.isSelected,
    required this.onTap,
    required this.onCopyPath,
    super.key,
  });

  final _FileTreeNode node;
  final int depth;
  final bool isExpanded;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onCopyPath;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final canExpand = node.isDirectory && node.children.isNotEmpty;
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: EdgeInsets.only(left: 8 + depth * 14, right: 4),
      minLeadingWidth: 28,
      tileColor: isSelected ? surfaces.selected : null,
      leading: SizedBox(
        width: 28,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (node.isDirectory)
              Icon(
                canExpand
                    ? (isExpanded
                          ? LucideIcons.chevronDown
                          : LucideIcons.chevronRight)
                    : null,
                size: 12,
                color: surfaces.inkMuted,
              ),
            Icon(
              node.isDirectory ? LucideIcons.folder : LucideIcons.fileText,
              size: 15,
              color: surfaces.inkSecondary,
            ),
          ],
        ),
      ),
      title: Tooltip(
        message: node.path,
        child: Text(
          node.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontFamily: QingluanFonts.mono,
            fontFamilyFallback: QingluanFonts.monoFallback,
            color: surfaces.ink,
          ),
        ),
      ),
      trailing: IconButton(
        iconSize: 14,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
        tooltip: AppLocalizations.of(context)!.copyFilePath,
        icon: Icon(LucideIcons.copy, color: surfaces.inkMuted),
        onPressed: onCopyPath,
      ),
      onTap: canExpand || !node.isDirectory ? onTap : null,
    );
  }
}
