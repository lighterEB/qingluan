import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../features/session/session_provider.dart';
import '../../features/settings/assistants_provider.dart';
import '../../l10n/generated/app_localizations.dart';
import 'composer.dart';
import 'launch_pad_assistants.dart';

/// 空会话发射台：品牌头 + 助手快切条 + 输入区 + 快捷提示与助手卡片。
class LaunchPad extends ConsumerWidget {
  const LaunchPad({super.key, this.inspectorOverlay});

  final Widget? inspectorOverlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final assistants = ref
        .watch(assistantsProvider)
        .assistants
        .where((a) => a.canBePrimary)
        .toList(growable: false);
    final draftAssistantId = ref.watch(
      sessionsProvider.select((state) => state.draft.assistantId),
    );
    final prompts = [
      l10n.launchPrompt1,
      l10n.launchPrompt2,
      l10n.launchPrompt3,
    ];

    void selectAssistant(String id) {
      ref.read(sessionsProvider.notifier).updateDraftAssistant(id);
    }

    final brandHeader = _LaunchHeader(
      isDark: isDark,
      title: l10n.launchTitle,
      subtitle: l10n.launchSubtitle,
    );
    final promptList = Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        for (final prompt in prompts)
          _PromptChip(
            text: prompt,
            onTap: () =>
                ref.read(sessionsProvider.notifier).updateDraftText(prompt),
          ),
      ],
    );
    final assistantStrip = LaunchPadAssistantStrip(
      assistants: assistants,
      selectedId: draftAssistantId,
      onSelect: selectAssistant,
    );
    final assistantGrid = LaunchPadAssistantGrid(
      assistants: assistants,
      selectedId: draftAssistantId,
      onSelect: selectAssistant,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = conversationContentInset(constraints.maxWidth);
        if (inspectorOverlay case final overlay?) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(12, 24, 12, 16),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: ChatComposer.launchMaxWidth,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                brandHeader,
                                const SizedBox(height: 14),
                                promptList,
                                if (assistants.length > 1) ...[
                                  const SizedBox(height: 18),
                                  assistantGrid,
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
                      child: overlay,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(inset, 4, inset, 16),
                child: const Align(heightFactor: 1, child: ChatComposer()),
              ),
            ],
          );
        }
        return Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(inset, 24, inset, 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  brandHeader,
                  const SizedBox(height: 18),
                  if (assistants.isNotEmpty) ...[
                    assistantStrip,
                    const SizedBox(height: 10),
                  ],
                  const ChatComposer(),
                  const SizedBox(height: 12),
                  promptList,
                  if (assistants.length > 1) ...[
                    const SizedBox(height: 22),
                    Divider(height: 1, color: surfaces.borderSubtle),
                    const SizedBox(height: 14),
                    assistantGrid,
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LaunchHeader extends StatelessWidget {
  const _LaunchHeader({
    required this.isDark,
    required this.title,
    required this.subtitle,
  });

  final bool isDark;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              isDark ? 'assets/brand/logo-white.png' : 'assets/brand/logo.png',
              width: 28,
              height: 28,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.01,
                  color: surfaces.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
        ),
      ],
    );
  }
}

class _PromptChip extends StatelessWidget {
  const _PromptChip({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Material(
      color: surfaces.subtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: surfaces.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: surfaces.hover,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.sparkles, size: 13, color: surfaces.inkMuted),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
