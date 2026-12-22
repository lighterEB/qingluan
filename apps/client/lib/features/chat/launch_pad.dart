import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import '../settings/assistants_provider.dart';
import 'composer.dart';
import 'launch_pad_assistants.dart';

class LaunchPad extends ConsumerWidget {
  const LaunchPad({super.key, this.inspectorOverlay});
  final Widget? inspectorOverlay;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final assistants = ref
        .watch(assistantsProvider)
        .assistants
        .where((a) => a.canBePrimary)
        .toList(growable: false);
    final active = ref.watch(
      sessionsProvider.select((s) => s.draft.assistantId),
    );
    final short = MediaQuery.sizeOf(context).height <= 680;
    final overlay = inspectorOverlay;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset('assets/brand/logo.png', width: 44, height: 44),
            const SizedBox(width: 14),
            Flexible(
              child: Text(
                l.launchWelcome,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontSize: 24, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        SizedBox(height: short ? 18 : 26),
        if (overlay == null) ...[
          const ChatComposer(),
          SizedBox(height: short ? 12 : 24),
        ],
        Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final (icon, label, text) in [
              (LucideIcons.code, l.launchReview, l.launchReviewPrompt),
              (LucideIcons.gitBranch, l.launchProject, l.launchPrompt3),
              (LucideIcons.fileText, l.launchDocs, l.launchDocsPrompt),
            ])
              OutlinedButton.icon(
                icon: Icon(
                  icon,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
                label: Text(label),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.surfaces.inkSecondary,
                  side: BorderSide(color: context.surfaces.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(QingluanRadius.md),
                  ),
                ),
                onPressed: () {
                  final draft = ref.read(sessionsProvider).draft.text;
                  ref
                      .read(sessionsProvider.notifier)
                      .updateDraftText(
                        draft.isEmpty ? text : '$draft\n\n$text',
                      );
                },
              ),
          ],
        ),
        if (assistants.length > 1) ...[
          SizedBox(height: short ? 22 : 40),
          LaunchPadAssistantGrid(
            assistants: assistants,
            selectedId: active,
            onSelect: ref.read(sessionsProvider.notifier).updateDraftAssistant,
          ),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = conversationContentInset(constraints.maxWidth);
        final stage = Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              overlay == null ? inset : 12,
              20,
              overlay == null ? inset : 12,
              short ? 20 : 44,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ChatComposer.launchMaxWidth,
              ),
              child: content,
            ),
          ),
        );
        if (overlay == null) return stage;
        return Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: stage),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
                    child: overlay,
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(inset, 4, inset, 12),
              child: const Align(heightFactor: 1, child: ChatComposer()),
            ),
          ],
        );
      },
    );
  }
}
