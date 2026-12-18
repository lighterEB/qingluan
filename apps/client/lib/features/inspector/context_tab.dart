import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/alert_dialog.dart';
import '../../app/tokens.dart';
import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../chat/chat_provider.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../settings/assistant_models.dart';
import '../settings/assistants_provider.dart';
import '../settings/settings_provider.dart';
import 'inspector_models.dart';
import 'inspector_provider.dart';

class ContextTab extends ConsumerWidget {
  const ContextTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final state = ref.watch(inspectorProvider);
    final sessionsState = ref.watch(sessionsProvider);
    final session = sessionsState.selectedSession;

    if (session == null) {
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
              ref.read(inspectorProvider.notifier).loadContext(session.id),
          child: Text(l10n.loadContext),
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
        const SizedBox(height: 10),
        _ManualCompactButton(session: session),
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
          l10n.sessionStatsSummary(
            data.userMessages,
            data.assistantMessages,
            data.totalTokens,
            data.inputTokens,
            data.outputTokens,
            data.cacheReadTokens,
            data.cacheWriteTokens,
            data.cost == null
                ? l10n.usageCostUnknown
                : l10n.usageCostEstimate(data.cost!.toStringAsFixed(6)),
          ),
          style: TextStyle(fontSize: 12, color: surfaces.inkSecondary),
        ),
        const SizedBox(height: 16),
        _SessionToolPolicyOverview(session: session),
        const SizedBox(height: 10),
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
            l10n.noToolsEnabled,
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
                  fontFamily: QingluanFonts.mono,
                  fontFamilyFallback: QingluanFonts.monoFallback,
                  color: surfaces.ink,
                ),
              ),
            ),
        const SizedBox(height: 16),
        _ContextFilesSection(
          sessionId: session.id,
          files: data.contextFiles,
          preview: state.selectedContextFilePreview,
        ),
      ],
    );
  }
}

class _SessionToolPolicyOverview extends ConsumerWidget {
  const _SessionToolPolicyOverview({required this.session});

  final SessionSummary session;

  String _policyLabel(AppLocalizations l10n, String policy) => switch (policy) {
    'always' => l10n.approvalPolicyAlwaysShort,
    'high_risk' => l10n.approvalPolicyHighRiskShort,
    'lead_auto' => l10n.approvalPolicyLeadAutoShort,
    'full_access' => l10n.approvalPolicyFullAccessShort,
    _ => policy,
  };

  String _roleScopeText(AssistantItem? assistant) {
    if (assistant == null || assistant.allowedTools == null) return '全部默认工具';
    if (assistant.allowedTools!.isEmpty) return '已禁用全部工具';
    final prefix = assistant.isReadOnlyTools ? '仅只读工具：' : '限定工具：';
    return '$prefix${assistant.allowedTools!.join(', ')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final assistant = ref
        .watch(assistantsProvider)
        .assistantFor(session.assistantId);
    final globalPolicy = ref.watch(
      settingsBundleProvider.select((b) => b.settings.approvalPolicy),
    );
    final effectivePolicy = session.approvalPolicy ?? globalPolicy;
    return Container(
      key: const Key('context_role_policy_overview'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: surfaces.subtle,
        borderRadius: BorderRadius.circular(QingluanRadius.md),
        border: Border.all(color: surfaces.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '角色范围：${assistant?.name ?? l10n.assistantDefaultLabel}（${_roleScopeText(assistant)}）',
            style: TextStyle(fontSize: 11.5, color: surfaces.inkSecondary),
          ),
          const SizedBox(height: 3),
          Text(
            '审批策略：${_policyLabel(l10n, effectivePolicy)}',
            style: TextStyle(fontSize: 11.5, color: surfaces.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _ManualCompactButton extends ConsumerWidget {
  const _ManualCompactButton({required this.session});

  final SessionSummary session;

  Future<void> _openCompactDialog(BuildContext context, WidgetRef ref) async {
    final instructions = await showDialog<String>(
      context: context,
      builder: (_) => const _CompactInstructionsDialog(),
    );
    if (!context.mounted || instructions == null) return;
    await ref
        .read(chatProvider.notifier)
        .compactSession(session.id, instructions: instructions);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final connected = ref.watch(runtimeControllerProvider).isConnected;
    final compacting = ref.watch(
      chatProvider.select((c) => c.forSession(session.id).compacting),
    );
    final enabled =
        connected &&
        !compacting &&
        !session.archived &&
        !session.workspaceMissing &&
        !session.status.isBusy;

    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: enabled ? () => _openCompactDialog(context, ref) : null,
        icon: const Icon(LucideIcons.minimize2, size: 16),
        label: Text(
          compacting ? l10n.compactingContextNotice : l10n.compactContext,
        ),
      ),
    );
  }
}

class _ContextFilesSection extends ConsumerWidget {
  const _ContextFilesSection({
    required this.sessionId,
    required this.files,
    required this.preview,
  });

  final String sessionId;
  final List<SessionContextFileItem> files;
  final ContextFilePreviewData? preview;

  String _scopeLabel(AppLocalizations l10n, String scope) =>
      scope == 'user' ? l10n.contextScopeUser : l10n.contextScopeWorkspace;

  String _kindLabel(AppLocalizations l10n, String kind) => switch (kind) {
    'system_replace' => l10n.contextKindSystemReplace,
    'system_append' => l10n.contextKindSystemAppend,
    _ => l10n.contextKindContext,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.contextFilesTitle,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: surfaces.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.contextFilesNotice,
          style: TextStyle(fontSize: 11.5, color: surfaces.inkMuted),
        ),
        const SizedBox(height: 6),
        if (files.isEmpty)
          Text(
            l10n.noContextFiles,
            style: TextStyle(fontSize: 12, color: surfaces.inkMuted),
          )
        else
          for (final file in files)
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              contentPadding: EdgeInsets.zero,
              title: Text(
                file.name,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontFamily: QingluanFonts.mono,
                  fontFamilyFallback: QingluanFonts.monoFallback,
                ),
              ),
              subtitle: Text(
                '${_scopeLabel(l10n, file.scope)} · ${_kindLabel(l10n, file.kind)} · ${file.size} B',
                style: TextStyle(fontSize: 11.5, color: surfaces.inkSecondary),
              ),
              onTap: () => ref
                  .read(inspectorProvider.notifier)
                  .loadContextFilePreview(sessionId, file.path),
            ),
        if (preview != null) ...[
          const Divider(height: 20),
          _ContextFilePreviewBox(
            preview: preview!,
            onClose: () =>
                ref.read(inspectorProvider.notifier).clearContextFilePreview(),
          ),
        ],
      ],
    );
  }
}

class _ContextFilePreviewBox extends StatelessWidget {
  const _ContextFilePreviewBox({required this.preview, required this.onClose});

  final ContextFilePreviewData preview;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    return Container(
      padding: const EdgeInsets.all(10),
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
              Expanded(
                child: Text(
                  preview.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontFamily: QingluanFonts.mono,
                    fontFamilyFallback: QingluanFonts.monoFallback,
                    color: surfaces.ink,
                  ),
                ),
              ),
              IconButton(
                iconSize: 16,
                tooltip: l10n.close,
                onPressed: onClose,
                icon: const Icon(LucideIcons.x),
              ),
            ],
          ),
          if (preview.truncated)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                l10n.fileTruncatedNotice,
                style: TextStyle(fontSize: 11, color: surfaces.inkMuted),
              ),
            ),
          SelectableText(
            preview.content,
            style: TextStyle(
              fontSize: 12,
              fontFamily: QingluanFonts.mono,
              fontFamilyFallback: QingluanFonts.monoFallback,
              color: surfaces.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactInstructionsDialog extends StatefulWidget {
  const _CompactInstructionsDialog();

  @override
  State<_CompactInstructionsDialog> createState() =>
      _CompactInstructionsDialogState();
}

class _CompactInstructionsDialogState
    extends State<_CompactInstructionsDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return QingluanAlertDialog(
      title: Text(l10n.compactDialogTitle),
      content: SizedBox(
        width: 400,
        child: TextField(
          controller: _controller,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: l10n.compactInstructionsLabel,
            hintText: l10n.compactInstructionsHint,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l10n.compactStart),
        ),
      ],
    );
  }
}
