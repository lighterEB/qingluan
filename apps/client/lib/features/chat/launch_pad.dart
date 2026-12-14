import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../features/session/session_provider.dart';
import '../../l10n/generated/app_localizations.dart';
import 'composer.dart';

/// 空会话发射台：品牌 + 输入区 + 快捷提示。
///
/// 快捷提示点击后填入草稿文本（复用 sessionsProvider 的 draft 机制），
/// ChatComposer 会监听草稿文本变化并同步到输入框。
class LaunchPad extends ConsumerWidget {
  const LaunchPad({super.key, this.inspectorOverlay});

  final Widget? inspectorOverlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final prompts = [
      l10n.launchPrompt1,
      l10n.launchPrompt2,
      l10n.launchPrompt3,
    ];
    final brandHeader = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Image.asset(
              isDark ? 'assets/brand/logo-white.png' : 'assets/brand/logo.png',
              width: 28,
              height: 28,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                l10n.launchTitle,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.01,
                  color: surfaces.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Padding(
          padding: const EdgeInsets.only(left: 38),
          child: Text(
            l10n.launchSubtitle,
            style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted),
          ),
        ),
      ],
    );
    final promptList = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final prompt in prompts)
          _PromptTile(
            text: prompt,
            onTap: () =>
                ref.read(sessionsProvider.notifier).updateDraftText(prompt),
          ),
      ],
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
            padding: EdgeInsets.fromLTRB(inset, 24, inset, 48),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ChatComposer.launchMaxWidth,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  brandHeader,
                  const SizedBox(height: 18),
                  const ChatComposer(),
                  const SizedBox(height: 14),
                  promptList,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 单条快捷提示，按原型 .launch-prompt-btn 样式。
class _PromptTile extends StatelessWidget {
  const _PromptTile({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(QingluanRadius.sm),
      hoverColor: surfaces.hover,
      splashColor: surfaces.pressed,
      highlightColor: surfaces.pressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(QingluanRadius.sm),
          border: Border.all(color: Colors.transparent),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.chevronRight, size: 14, color: surfaces.inkMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(fontSize: 12.5, color: surfaces.inkSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
