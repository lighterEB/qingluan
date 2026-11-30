import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';

class MessageImage extends StatelessWidget {
  const MessageImage({super.key, required this.image, required this.label});

  final ImageProvider<Object> image;
  final String label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      child: Material(
        color: context.surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        clipBehavior: Clip.antiAlias,
        child: Tooltip(
          message: l10n.imagePreview,
          child: InkWell(
            onTap: () => _preview(context, l10n),
            mouseCursor: SystemMouseCursors.zoomIn,
            child: SizedBox(
              width: 240,
              height: 150,
              child: Image(
                image: image,
                semanticLabel: label,
                fit: BoxFit.contain,
                errorBuilder: _error,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _preview(BuildContext context, AppLocalizations l10n) =>
      showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 960,
              maxHeight: MediaQuery.sizeOf(context).height * .82,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 16, right: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label.isEmpty ? l10n.imagePreview : label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.close,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(LucideIcons.x),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ClipRect(
                    child: InteractiveViewer(
                      maxScale: 5,
                      child: Center(
                        child: Image(
                          image: image,
                          fit: BoxFit.contain,
                          errorBuilder: _error,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _error(BuildContext context, Object error, StackTrace? trace) =>
      Padding(
        padding: const EdgeInsets.all(12),
        child: Text(AppLocalizations.of(context)!.imageUnavailable),
      );
}

class ExternalMessageImage extends StatefulWidget {
  const ExternalMessageImage({super.key, required this.uri, required this.alt});

  final Uri uri;
  final String alt;

  @override
  State<ExternalMessageImage> createState() => _ExternalMessageImageState();
}

class _ExternalMessageImageState extends State<ExternalMessageImage> {
  bool _load = false;

  @override
  Widget build(BuildContext context) {
    if (_load) {
      return MessageImage(
        image: NetworkImage(widget.uri.toString()),
        label: widget.alt,
      );
    }
    final l10n = AppLocalizations.of(context)!;
    return Tooltip(
      message: '${l10n.loadExternalImage} · ${widget.uri.host}',
      child: TextButton.icon(
        onPressed: () => setState(() => _load = true),
        icon: const Icon(LucideIcons.image, size: 16),
        label: Text(widget.alt.isEmpty ? l10n.loadExternalImage : widget.alt),
      ),
    );
  }
}
