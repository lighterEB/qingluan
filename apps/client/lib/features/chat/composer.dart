import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../settings/settings_models.dart';
import '../settings/settings_provider.dart';
import '../workspace/workspace_provider.dart';
import 'chat_provider.dart';
import 'composer_triggers.dart';

class ChatComposer extends ConsumerStatefulWidget {
  const ChatComposer({super.key, this.selectedSession});

  final SessionSummary? selectedSession;

  @override
  ConsumerState<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends ConsumerState<ChatComposer> {
  final _textController = TextEditingController();
  late final FocusNode _focusNode = FocusNode(onKeyEvent: _handleKeyEvent);
  bool _submitting = false;
  String? _sessionModelProvider;
  String? _sessionModelId;
  String? _sessionThinking;

  @override
  void initState() {
    super.initState();
    _syncFromProps();
  }

  @override
  void didUpdateWidget(covariant ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedSession?.id != widget.selectedSession?.id) {
      _syncFromProps();
    }
  }

  void _syncFromProps() {
    final session = widget.selectedSession;
    if (session == null) {
      final draft = ref.read(sessionsProvider).draft;
      if (_textController.text != draft.text) {
        _textController.text = draft.text;
      }
      _sessionModelProvider = null;
      _sessionModelId = null;
      _sessionThinking = null;
    } else {
      _textController.clear();
      _sessionModelProvider = session.modelProvider;
      _sessionModelId = session.modelId;
      _sessionThinking = session.thinkingLevel;
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  ModelItem? _resolveActiveModel(
    List<ModelItem> available,
    RuntimeSettingsData settings,
  ) {
    final sessionsState = ref.read(sessionsProvider);
    final pId = widget.selectedSession == null
        ? sessionsState.draft.modelProvider
        : _sessionModelProvider;
    final mId = widget.selectedSession == null
        ? sessionsState.draft.modelId
        : _sessionModelId;
    if (pId != null && mId != null) {
      for (final m in available) {
        if (m.providerId == pId && m.modelId == mId) return m;
      }
      return null;
    }
    if (settings.defaultModelMode == 'fixed' &&
        settings.defaultModelProvider != null &&
        settings.defaultModelId != null) {
      for (final m in available) {
        if (m.providerId == settings.defaultModelProvider &&
            m.modelId == settings.defaultModelId) {
          return m;
        }
      }
    }
    return available.isNotEmpty ? available.first : null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final isEnter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (!isEnter) return KeyEventResult.ignored;
    if (HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    if (!_textController.value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    final session = widget.selectedSession;
    if (session != null && session.status.isBusy) {
      return KeyEventResult.handled;
    }
    unawaited(_submit());
    return KeyEventResult.handled;
  }

  Future<void> _submit() async {
    final text = _textController.text;
    if (text.trim().isEmpty || _submitting) return;
    final runtimeState = ref.read(runtimeControllerProvider);
    if (!runtimeState.isConnected) return;

    final bundle = ref.read(settingsBundleProvider);
    final activeModel = _resolveActiveModel(
      bundle.availableModels,
      bundle.settings,
    );
    if (activeModel == null) return;

    setState(() => _submitting = true);
    try {
      final session = widget.selectedSession;
      if (session == null) {
        ref.read(sessionsProvider.notifier).updateDraftText(text);
        await ref.read(chatProvider.notifier).submitDraft();
        _textController.clear();
      } else {
        await ref
            .read(chatProvider.notifier)
            .sendMessage(
              session.id,
              text,
              modelProvider: _sessionModelProvider,
              modelId: _sessionModelId,
              thinkingLevel: _sessionThinking,
            );
        _textController.clear();
      }
      _focusNode.unfocus();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _stop() async {
    final session = widget.selectedSession;
    if (session == null) return;
    await ref.read(chatProvider.notifier).stopSession(session.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final runtimeState = ref.watch(runtimeControllerProvider);
    final sessionsState = ref.watch(sessionsProvider);
    final workspaces = ref.watch(workspacesProvider);
    final bundle = ref.watch(settingsBundleProvider);

    final session = widget.selectedSession;
    if (session != null && session.archived) {
      return ComposerArchivedReadOnlyBar(
        onRestore: runtimeState.isConnected
            ? () => ref
                  .read(sessionsProvider.notifier)
                  .setArchived(session.id, false)
            : null,
      );
    }

    final availableModels = bundle.availableModels;
    final activeModel = _resolveActiveModel(availableModels, bundle.settings);
    final canSubmit =
        runtimeState.isConnected &&
        activeModel != null &&
        _textController.text.trim().isNotEmpty &&
        !_submitting &&
        !(session?.workspaceMissing ?? false);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Container(
        decoration: BoxDecoration(
          color: surfaces.sheet,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: surfaces.borderStrong),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _textController,
              focusNode: _focusNode,
              minLines: 1,
              maxLines: 7,
              enabled: !(session?.workspaceMissing ?? false),
              onChanged: (value) {
                if (session == null) {
                  ref.read(sessionsProvider.notifier).updateDraftText(value);
                }
                setState(() {});
              },
              decoration: InputDecoration(
                hintText: l10n.composerPlaceholder,
                border: InputBorder.none,
                focusedBorder: InputBorder.none,
                enabledBorder: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
              ),
            ),
            if (availableModels.isEmpty && runtimeState.isConnected)
              const ComposerNoModelNotice(),
            const SizedBox(height: 4),
            _buildActionRow(
              context,
              l10n,
              session,
              sessionsState.draft,
              workspaces,
              availableModels,
              activeModel,
              bundle.settings,
              canSubmit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionRow(
    BuildContext context,
    AppLocalizations l10n,
    SessionSummary? session,
    DraftState draft,
    List<dynamic> workspaces,
    List<ModelItem> availableModels,
    ModelItem? activeModel,
    RuntimeSettingsData settings,
    bool canSubmit,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isBusy = session != null && session.status.isBusy;
    final isStopping =
        session != null && session.status == SessionRunStatus.stopping;
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ComposerWorkspaceTrigger(
                session: session,
                draft: draft,
                workspaces: workspaces.cast(),
              ),
              ComposerModelTrigger(
                available: availableModels,
                active: activeModel,
                onSelected: (m) {
                  if (session == null) {
                    ref
                        .read(sessionsProvider.notifier)
                        .updateDraftModel(m.providerId, m.modelId);
                  } else {
                    setState(() {
                      _sessionModelProvider = m.providerId;
                      _sessionModelId = m.modelId;
                    });
                  }
                },
              ),
              if (activeModel != null &&
                  activeModel.reasoning &&
                  activeModel.thinkingLevels.length > 1)
                ComposerThinkingTrigger(
                  activeModel: activeModel,
                  currentLevel:
                      (session == null
                          ? draft.thinkingLevel
                          : _sessionThinking) ??
                      settings.defaultThinkingLevel,
                  onSelected: (level) {
                    if (session == null) {
                      ref
                          .read(sessionsProvider.notifier)
                          .updateDraftThinking(level);
                    } else {
                      setState(() => _sessionThinking = level);
                    }
                  },
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          onPressed: isBusy
              ? (isStopping ? null : _stop)
              : (canSubmit ? _submit : null),
          tooltip: isBusy
              ? (isStopping ? l10n.stopping : l10n.stopExecution)
              : l10n.send,
          style: IconButton.styleFrom(
            backgroundColor: isBusy ? scheme.error : scheme.primary,
            foregroundColor: isBusy ? scheme.onError : scheme.onPrimary,
          ),
          icon: Icon(
            isBusy ? Icons.stop_rounded : Icons.arrow_upward_rounded,
            size: 18,
          ),
        ),
      ],
    );
  }
}
