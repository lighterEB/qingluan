import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_provider.dart';
import 'inspector_provider.dart';

class ContextTab extends ConsumerWidget {
  const ContextTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(inspectorProvider);
    final selectedId = ref.watch(sessionsProvider).selectedSessionId;

    if (selectedId == null) {
      return Center(
        child: Text(
          l10n.launchSubtitle,
          style: TextStyle(color: surfaces.inkMuted),
        ),
      );
    }

    final data = state.contextData;
    if (data == null) {
      return Center(
        child: FilledButton.tonal(
          onPressed: () =>
              ref.read(inspectorProvider.notifier).loadContext(selectedId),
          child: const Text('加载上下文'),
        ),
      );
    }

    final tokens = data.tokens;
    final window = data.contextWindow;
    final ratio = (tokens != null && window != null && window > 0)
        ? (tokens / window).clamp(0.0, 1.0)
        : null;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          l10n.contextUsageTitle,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: surfaces.ink,
          ),
        ),
        const SizedBox(height: 8),
        if (ratio != null) ...[
          LinearProgressIndicator(value: ratio),
          const SizedBox(height: 6),
          Text(
            '$tokens / $window Tokens (${(ratio * 100).toStringAsFixed(1)}%)',
            style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
          ),
        ] else
          Text(
            l10n.contextUsageUnknown,
            style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
          ),
        const SizedBox(height: 16),
        Text(
          l10n.sessionStatsTitle,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: surfaces.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '消息：${data.userMessages} 轮提问 / ${data.assistantMessages} 条回复\n'
          '累计 Token：${data.totalTokens}（输入 ${data.inputTokens}，输出 ${data.outputTokens}）',
          style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.availableToolsTitle,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: surfaces.ink,
          ),
        ),
        const SizedBox(height: 6),
        if (data.availableTools.isEmpty)
          Text(
            l10n.noToolsInFreeChat,
            style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
          )
        else
          for (final tool in data.availableTools)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '• ${tool.name}',
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  color: surfaces.ink,
                ),
              ),
            ),
        const SizedBox(height: 16),
        Text(
          l10n.contextFilesTitle,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: surfaces.ink,
          ),
        ),
        const SizedBox(height: 6),
        if (data.contextFiles.isEmpty)
          Text(
            l10n.noContextFiles,
            style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
          )
        else
          for (final file in data.contextFiles)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                '${file.path} (${file.size} B)',
                style: TextStyle(
                  fontSize: 11.5,
                  fontFamily: 'monospace',
                  color: surfaces.inkSecondary,
                ),
              ),
            ),
      ],
    );
  }
}
