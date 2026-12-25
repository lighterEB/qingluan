import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/storage/appearance_storage.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../settings/settings_models.dart';
import 'composer_attachments.dart';
import 'composer_status_bars.dart';

class ComposerSurface extends StatelessWidget {
  const ComposerSurface({
    super.key,
    required this.controller,
    required this.preferences,
    required this.focusNode,
    required this.editable,
    required this.input,
    required this.onRemoveReference,
    required this.onRemoveAttachment,
    required this.activeModel,
    required this.showNoModel,
    required this.showUnavailableModel,
    required this.actions,
    required this.scope,
    required this.launch,
    this.queuePanel,
    this.isBusy = false,
  });

  final TextEditingController controller;
  final AppearanceSettings preferences;
  final FocusNode focusNode;
  final bool editable;
  final DraftState input;
  final ValueChanged<String> onRemoveReference;
  final ValueChanged<String> onRemoveAttachment;
  final ModelItem? activeModel;
  final bool showNoModel;
  final bool showUnavailableModel;
  final Widget actions;
  final Widget scope;
  final bool launch;
  final Widget? queuePanel;
  final bool isBusy;

  String _hint(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (isBusy) {
      return switch (preferences.followUpBehavior) {
        FollowUpBehavior.choose => l10n.composerBusyPlaceholder,
        FollowUpBehavior.steer => l10n.composerBusySteer,
        FollowUpBehavior.queue => l10n.composerBusyQueue,
      };
    }
    return launch ? l10n.launchInputHint : l10n.composerPlaceholder;
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = Theme.of(context).colorScheme.primaryContainer;
    final glass = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(surfaces.raised, tint, 0.65)!,
        Color.lerp(surfaces.raised, Colors.white, isDark ? 0.055 : 0)!,
        surfaces.raised,
        Color.lerp(surfaces.subtle, tint, 0.55)!,
      ],
      stops: const [0, 0.32, 0.48, 1],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?queuePanel,
        Container(
          key: const Key('composer_surface_frame'),
          decoration: BoxDecoration(
            gradient: glass,
            borderRadius: BorderRadius.circular(QingluanRadius.input),
            border: Border.all(color: surfaces.borderStrong),
            boxShadow: isDark
                ? QingluanElevation.composerDark
                : QingluanElevation.composer,
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(QingluanRadius.input),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: isDark ? 0.15 : 0.85),
                Colors.white.withValues(alpha: 0),
              ],
              stops: const [0, 0.022],
            ),
          ),
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                  hintText: _hint(context),
                  filled: false,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  border: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  isDense: true,
                  constraints: const BoxConstraints(minHeight: 38),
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
        const SizedBox(height: 8),
        scope,
      ],
    );
  }
}
