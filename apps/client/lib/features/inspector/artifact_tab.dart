import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../chat/message_code_block.dart';
import 'artifact_browser_preview.dart';
import 'html_artifact.dart';
import 'inspector_provider.dart';

class ArtifactTab extends ConsumerWidget {
  const ArtifactTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artifact = ref.watch(
      inspectorProvider.select((state) => state.selectedArtifact),
    );
    if (artifact == null) return const SizedBox.shrink();
    return HtmlArtifactView(
      key: artifact.path == null
          ? ObjectKey(artifact)
          : ValueKey((artifact.workspaceId, artifact.path)),
      artifact: artifact,
      onRefresh: artifact.path == null
          ? null
          : () => ref.read(inspectorProvider.notifier).refreshArtifact(),
    );
  }
}

class HtmlArtifactView extends StatefulWidget {
  const HtmlArtifactView({super.key, required this.artifact, this.onRefresh});

  final HtmlArtifact artifact;
  final Future<void> Function()? onRefresh;

  @override
  State<HtmlArtifactView> createState() => _HtmlArtifactViewState();
}

class _HtmlArtifactViewState extends State<HtmlArtifactView> {
  bool _preview = false;
  StaticHtmlDocument? _document;
  bool _invalid = false;
  bool _opening = false;

  @override
  void didUpdateWidget(covariant HtmlArtifactView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artifact.source != widget.artifact.source ||
        oldWidget.artifact.truncated != widget.artifact.truncated) {
      _document = null;
      _invalid = false;
      if (_preview) {
        _parse();
        if (_document == null) _preview = false;
      }
    }
  }

  void _parse() {
    if (!widget.artifact.canPreview || _invalid || _document != null) return;
    try {
      _document = StaticHtmlDocument.parse(widget.artifact.source);
    } on FormatException {
      _invalid = true;
    }
  }

  Future<void> _openBrowser() async {
    _parse();
    final document = _document;
    if (document == null) {
      setState(() {});
      return;
    }
    setState(() => _opening = true);
    var opened = false;
    try {
      opened = await openArtifactInBrowser(document);
    } catch (_) {
      // Browser launch and ephemeral loopback binding can fail on a desktop.
    }
    if (!mounted) return;
    setState(() => _opening = false);
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.openLinkFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final artifact = widget.artifact;
    final surfaces = context.surfaces;
    final canPreview = artifact.canPreview && !_invalid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  artifact.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: surfaces.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (widget.onRefresh != null)
                IconButton(
                  iconSize: 16,
                  tooltip: l10n.artifactRefresh,
                  icon: const Icon(LucideIcons.refreshCw),
                  onPressed: widget.onRefresh,
                ),
              IconButton(
                iconSize: 16,
                tooltip: l10n.copyCode,
                icon: const Icon(LucideIcons.copy),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: artifact.source));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(l10n.copied)));
                  }
                },
              ),
              IconButton(
                iconSize: 16,
                tooltip: l10n.artifactOpenBrowser,
                icon: const Icon(LucideIcons.externalLink),
                onPressed: canPreview && !_opening ? _openBrowser : null,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(l10n.artifactSource)),
              ButtonSegment(
                value: true,
                label: Text(l10n.artifactPreview),
                enabled: canPreview,
              ),
            ],
            selected: {_preview},
            showSelectedIcon: false,
            onSelectionChanged: (selection) => setState(() {
              _preview = selection.single;
              if (_preview) {
                _parse();
                if (_document == null) _preview = false;
              }
            }),
          ),
        ),
        const Divider(height: 1),
        if (artifact.truncated || !artifact.canPreview || _invalid)
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              artifact.truncated
                  ? l10n.fileTruncatedNotice
                  : l10n.artifactPreviewUnavailable,
              style: TextStyle(
                color: Theme.of(context).colorScheme.tertiary,
                fontSize: 12,
              ),
            ),
          )
        else if (_preview)
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              l10n.artifactStaticNotice,
              style: TextStyle(color: surfaces.inkMuted, fontSize: 12),
            ),
          ),
        Expanded(
          child: _preview && _document != null && canPreview
              ? SelectionArea(
                  child: SingleChildScrollView(
                    key: const Key('artifact_rendered'),
                    padding: const EdgeInsets.all(12),
                    child: HtmlWidget(
                      _document!.body,
                      textStyle: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: surfaces.ink),
                      onTapUrl: (_) => true,
                    ),
                  ),
                )
              : SingleChildScrollView(
                  key: const Key('artifact_source'),
                  child: NumberedCodeSource(
                    lines: artifact.source.split('\n'),
                    language: 'html',
                  ),
                ),
        ),
      ],
    );
  }
}
