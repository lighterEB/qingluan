import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import 'chat_models.dart';
import 'chat_provider.dart';

/// 助手消息终态提示：区分用户主动停止（中性）与执行失败（错误），不通过英文错误文本判断。
class MessageOutcomeBanner extends StatefulWidget {
  const MessageOutcomeBanner({super.key, required this.message});

  final TimelineMessageItem message;

  @override
  State<MessageOutcomeBanner> createState() => _MessageOutcomeBannerState();
}

class _MessageOutcomeBannerState extends State<MessageOutcomeBanner> {
  bool _showDiagnostics = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final msg = widget.message;
    final diagnostic = msg.errorMessage?.trim();
    final hasDiagnostic = diagnostic != null && diagnostic.isNotEmpty;

    if (msg.isAborted) {
      return Container(
        key: const Key('message_stopped_banner'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: surfaces.subtle,
          borderRadius: BorderRadius.circular(QingluanRadius.md),
          border: Border.all(color: surfaces.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(LucideIcons.square, size: 12, color: surfaces.inkMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.messageStoppedNotice,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: surfaces.inkSecondary,
                    ),
                  ),
                ),
                if (hasDiagnostic)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      foregroundColor: surfaces.inkMuted,
                    ),
                    onPressed: () =>
                        setState(() => _showDiagnostics = !_showDiagnostics),
                    child: Text(
                      _showDiagnostics
                          ? l10n.hideDiagnosticDetails
                          : l10n.diagnosticDetails,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
              ],
            ),
            if (hasDiagnostic && _showDiagnostics) ...[
              const SizedBox(height: 6),
              SelectableText(
                diagnostic,
                style: TextStyle(
                  fontSize: 11.5,
                  fontFamily: QingluanFonts.mono,
                  fontFamilyFallback: QingluanFonts.monoFallback,
                  color: surfaces.inkMuted,
                ),
              ),
            ],
          ],
        ),
      );
    }

    return _failure(context, l10n, diagnostic);
  }

  Widget _failure(
    BuildContext context,
    AppLocalizations l10n,
    String? diagnostic,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final hasDiagnostic = diagnostic != null && diagnostic.isNotEmpty;
    final connectionError = _isConnectionError(diagnostic);

    return Container(
      key: const Key('message_error_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  connectionError
                      ? LucideIcons.wifiOff
                      : LucideIcons.circleAlert,
                  size: 14,
                  color: scheme.onErrorContainer,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      connectionError
                          ? l10n.connectionErrorTitle
                          : l10n.statusFailed,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.onErrorContainer,
                      ),
                    ),
                    if (connectionError) ...[
                      const SizedBox(height: 2),
                      Text(
                        l10n.connectionErrorSummary,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ] else if (hasDiagnostic)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: SelectableText(
                          diagnostic,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onErrorContainer,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (connectionError && hasDiagnostic)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    foregroundColor: scheme.onErrorContainer,
                  ),
                  onPressed: () =>
                      setState(() => _showDiagnostics = !_showDiagnostics),
                  child: Text(
                    _showDiagnostics
                        ? l10n.hideDiagnosticDetails
                        : l10n.diagnosticDetails,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
            ],
          ),
          if (connectionError && hasDiagnostic && _showDiagnostics) ...[
            const SizedBox(height: 6),
            SelectableText(
              diagnostic,
              style: TextStyle(
                fontSize: 11.5,
                fontFamily: QingluanFonts.mono,
                fontFamilyFallback: QingluanFonts.monoFallback,
                color: scheme.onErrorContainer,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class CompactionStatusLine extends StatelessWidget {
  const CompactionStatusLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Row(
      children: [
        const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(fontSize: 12.5, color: surfaces.inkMuted)),
      ],
    );
  }
}

class ContextRecoveryCard extends ConsumerWidget {
  const ContextRecoveryCard({
    super.key,
    required this.session,
    required this.connected,
    required this.compacting,
    this.compactionError,
    required this.contextOverflow,
  });

  final SessionSummary session;
  final bool connected;
  final bool compacting;
  final String? compactionError;
  final bool contextOverflow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final canAct =
        connected &&
        !compacting &&
        !session.archived &&
        !session.workspaceMissing &&
        !session.status.isBusy;
    final message = compactionError != null && compactionError!.isNotEmpty
        ? compactionError!
        : l10n.contextOverflowNotice;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(QingluanRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: TextStyle(fontSize: 12.5, color: scheme.onErrorContainer),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.tonal(
                onPressed: canAct
                    ? () => ref
                          .read(chatProvider.notifier)
                          .compactSession(session.id)
                    : null,
                child: Text(l10n.compactContext),
              ),
              OutlinedButton(
                onPressed: () => ref
                    .read(sessionsProvider.notifier)
                    .startNewDraft(workspaceId: session.workspaceId),
                child: Text(l10n.newChat),
              ),
              if (contextOverflow || compactionError != null)
                TextButton(
                  onPressed: canAct
                      ? () async {
                          try {
                            await ref
                                .read(chatProvider.notifier)
                                .retryLastUserMessage(session.id);
                          } catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(
                                context,
                              ).showSnackBar(SnackBar(content: Text('$error')));
                            }
                          }
                        }
                      : null,
                  child: Text(l10n.contextOverflowRetry),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

bool _isConnectionError(String? message) {
  if (message == null || message.trim().isEmpty) return false;
  final lower = message.toLowerCase();
  return lower.contains('econnreset') ||
      lower.contains('econnrefused') ||
      lower.contains('etimedout') ||
      lower.contains('enotfound') ||
      lower.contains('eai_again') ||
      lower.contains('connection error') ||
      lower.contains('connection reset') ||
      lower.contains('connection closed') ||
      lower.contains('socket connection') ||
      lower.contains('fetch failed') ||
      lower.contains('network error') ||
      lower.contains('und_err');
}
