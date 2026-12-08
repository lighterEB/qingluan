import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import 'chat_event_reducer.dart';
import 'composer.dart';
import 'message_timeline.dart';
import 'timeline_scroll_state.dart';

class ConversationStage extends ConsumerWidget {
  const ConversationStage({
    super.key,
    required this.session,
    required this.chatState,
    required this.connected,
    this.inspectorOverlay,
  });

  final SessionSummary session;
  final SessionChatState chatState;
  final bool connected;
  final Widget? inspectorOverlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = context.surfaces;
    final sheet = surfaces.sheet;
    final l10n = AppLocalizations.of(context)!;
    final away = ref.watch(timelineAwayFromBottomProvider);
    final inset = conversationContentInset(MediaQuery.sizeOf(context).width);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: MessageTimeline(
                  sessionId: session.id,
                  chatState: chatState,
                  connected: connected,
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    key: const Key('timeline_fade_gradient'),
                    opacity: away ? 1 : 0,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : QingluanMotion.standard,
                    child: Container(
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [sheet.withValues(alpha: 0), sheet],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (away)
                Positioned(
                  bottom: 6,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: IconButton.outlined(
                      key: const Key('timeline_back_to_bottom'),
                      tooltip: l10n.scrollToBottom,
                      style: IconButton.styleFrom(
                        minimumSize: const Size.square(34),
                        maximumSize: const Size.square(34),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.standard,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor: surfaces.subtle,
                        foregroundColor: surfaces.inkSecondary,
                        side: BorderSide(color: surfaces.borderStrong),
                      ),
                      onPressed: () => ref
                          .read(timelineScrollCommandProvider.notifier)
                          .trigger(session.id),
                      icon: const Icon(LucideIcons.arrowDown, size: 16),
                    ),
                  ),
                ),
              ?inspectorOverlay,
            ],
          ),
        ),
        ColoredBox(
          color: sheet,
          child: Padding(
            key: const Key('conversation_composer_dock'),
            padding: EdgeInsets.fromLTRB(inset, 4, inset, 16),
            child: Align(
              heightFactor: 1,
              child: ChatComposer(selectedSession: session),
            ),
          ),
        ),
      ],
    );
  }
}
