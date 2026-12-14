import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../settings/settings_models.dart';
import 'composer_attachments.dart';
import 'composer_status_bars.dart';

class ComposerSurface extends StatelessWidget {
  const ComposerSurface({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.editable,
    required this.input,
    required this.onRemoveReference,
    required this.onRemoveAttachment,
    required this.activeModel,
    required this.showNoModel,
    required this.showUnavailableModel,
    required this.actions,
    this.queuePanel,
    this.isBusy = false,
    this.isFullAccess = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool editable;
  final DraftState input;
  final ValueChanged<String> onRemoveReference;
  final ValueChanged<String> onRemoveAttachment;
  final ModelItem? activeModel;
  final bool showNoModel;
  final bool showUnavailableModel;
  final Widget actions;
  final Widget? queuePanel;
  final bool isBusy;
  final bool isFullAccess;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shadows = isDark
        ? QingluanElevation.composerDark
        : QingluanElevation.composer;
    final outerBorder = isFullAccess ? scheme.error : surfaces.borderStrong;
    final innerBorder = isFullAccess
        ? scheme.error.withValues(alpha: 0.35)
        : surfaces.borderSubtle;
    return Container(
      key: const Key('composer_surface_frame'),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.input),
        border: Border.all(color: outerBorder),
        boxShadow: shadows,
      ),
      padding: const EdgeInsets.all(1),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(QingluanRadius.input - 1),
          border: Border.all(color: innerBorder),
        ),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (queuePanel != null) ...[queuePanel!, const SizedBox(height: 6)],
            ComposerAttachments(
              fileRefs: input.fileRefs,
              attachments: input.attachments,
              onRemoveReference: editable ? onRemoveReference : null,
              onRemoveAttachment: editable ? onRemoveAttachment : null,
              imagesUnsupported:
                  activeModel?.supportsImages == false &&
                  input.attachments.any(
                    (attachment) => attachment.kind == 'image',
                  ),
            ),
            TextField(
              controller: controller,
              focusNode: focusNode,
              minLines: 1,
              maxLines: 7,
              readOnly: !editable,
              decoration: InputDecoration(
                hintText: isBusy
                    ? AppLocalizations.of(context)!.composerBusyPlaceholder
                    : AppLocalizations.of(context)!.composerPlaceholder,
                filled: false,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                border: InputBorder.none,
                focusedBorder: InputBorder.none,
                enabledBorder: InputBorder.none,
                isDense: true,
                constraints: const BoxConstraints(minHeight: 42),
                contentPadding: const EdgeInsets.symmetric(vertical: 2),
              ),
            ),
            if (showNoModel) const ComposerNoModelNotice(),
            if (showUnavailableModel)
              const ComposerNoModelNotice(unavailableSelection: true),
            const SizedBox(height: 6),
            actions,
          ],
        ),
      ),
    );
  }
}
