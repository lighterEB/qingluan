import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_composer_drafts.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../session/sidebar_dialogs.dart';
import '../settings/settings_models.dart';
import '../settings/settings_provider.dart';
import '../workspace/workspace_models.dart';
import '../workspace/workspace_provider.dart';
import 'attachment_models.dart';
import 'chat_provider.dart';
import 'composer_actions.dart';
import 'composer_attachments.dart';
import 'composer_commands.dart';
import 'composer_draft_editor.dart';
import 'composer_suggestions.dart';
import 'composer_triggers.dart';
import 'timeline_scroll_state.dart';

class ChatComposer extends ConsumerStatefulWidget {
  const ChatComposer({super.key, this.selectedSession});

  static const maxWidth = 680.0;

  final SessionSummary? selectedSession;

  @override
  ConsumerState<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends ConsumerState<ChatComposer> {
  final _textController = TextEditingController();
  final _focusNode = FocusNode();
  bool _submitting = false;
  bool _restoring = false;

  String? get _sessionId => widget.selectedSession?.id;
  Map<String, DraftState> get _sessionDrafts =>
      ref.read(sessionComposerDraftsProvider);

  DraftState get _input {
    final session = widget.selectedSession;
    if (session == null) return ref.read(sessionsProvider).draft;
    return _sessionDrafts[session.id] ??
        DraftState(
          modelProvider: session.modelProvider,
          modelId: session.modelId,
          thinkingLevel: session.thinkingLevel,
        );
  }

  bool get _canEdit =>
      !_submitting && !(widget.selectedSession?.workspaceMissing ?? false);

  @override
  void initState() {
    super.initState();
    _restoreText();
    _textController.addListener(_saveText);
    ref.listenManual<String>(sessionsProvider.select((s) => s.draft.text), (
      previous,
      next,
    ) {
      if (_sessionId == null && !_restoring && next != _textController.text) {
        _setText(next);
      }
    });
    ref.listenManual<ComposerQuoteRequest?>(composerQuoteRequestProvider, (
      previous,
      request,
    ) {
      if (request == null) return;
      if (request.sessionId == _sessionId && _canEdit) {
        _setText(appendQuotedText(_textController.text, request.text));
      }
      ref.read(composerQuoteRequestProvider.notifier).clear(request);
    });
  }

  @override
  void didUpdateWidget(covariant ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedSession?.id != _sessionId) _restoreText();
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _restoreText() {
    _restoring = true;
    _setText(_input.text);
    _restoring = false;
  }

  void _saveText() {
    if (_restoring || _input.text == _textController.text) return;
    final sessionId = _sessionId;
    if (sessionId == null) {
      ref.read(sessionsProvider.notifier).updateDraftText(_textController.text);
    } else {
      _sessionDrafts[sessionId] = _input.copyWith(text: _textController.text);
    }
    setState(() {});
  }

  void _setText(String text) {
    _textController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  bool _canSubmit(ModelItem? model) =>
      _canEdit &&
      ref.read(runtimeControllerProvider).isConnected &&
      !(widget.selectedSession?.status.isBusy ?? false) &&
      model != null &&
      (model.supportsImages ||
          !_input.attachments.any(
            (attachment) => attachment.kind == 'image',
          )) &&
      (_textController.text.trim().isNotEmpty ||
          _input.fileRefs.isNotEmpty ||
          _input.attachments.isNotEmpty);

  KeyEventResult _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        (event.logicalKey != LogicalKeyboardKey.enter &&
            event.logicalKey != LogicalKeyboardKey.numpadEnter) ||
        HardwareKeyboard.instance.isShiftPressed ||
        !_textController.value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    unawaited(_submit());
    return KeyEventResult.handled;
  }

  void _selectCommand(CommandMenuItem item) {
    if (item.source == 'skill') {
      _setText('${item.command} ');
      _focusNode.requestFocus();
    } else {
      unawaited(_runCommand(item.command, ''));
    }
  }

  Future<void> _runCommand(String command, String arguments) async {
    if (_submitting) return;
    final id = _sessionId;
    final currentText = _textController.text;
    await _runInputAction(
      () => executeComposerCommand(
        context: context,
        ref: ref,
        session: widget.selectedSession,
        command: command,
        arguments: arguments,
        clearCommand: () {
          if (mounted &&
              id == _sessionId &&
              currentText == _textController.text) {
            _setText('');
          }
        },
      ),
    );
  }

  Future<void> _submit() async {
    final input = _input;
    if (parseComposerCommand(input.text) case (
      final command,
      final arguments,
    )) {
      await _runCommand(command, arguments);
      return;
    }
    final bundle = ref.read(settingsBundleProvider);
    final model = resolveComposerModel(
      input,
      bundle.availableModels,
      bundle.settings,
    );
    if (model == null || !_canSubmit(model)) {
      return;
    }
    final thinkingLevel = effectiveComposerThinkingLevel(
      model,
      input.thinkingLevel ?? bundle.settings.defaultThinkingLevel,
    );
    final sessionId = _sessionId;
    final chat = ref.read(chatProvider.notifier);
    final sessionDrafts = _sessionDrafts;
    final scroll = ref.read(timelineScrollCommandProvider.notifier);
    await _runInputAction(() async {
      if (sessionId == null) {
        await chat.submitDraft(thinkingLevel: thinkingLevel);
      } else {
        await chat.sendMessage(
          sessionId,
          input.text,
          modelProvider: input.modelProvider,
          modelId: input.modelId,
          thinkingLevel: thinkingLevel,
          attachments: input.attachments,
          fileRefs: input.fileRefs,
        );
        if (identical(sessionDrafts[sessionId], input)) {
          sessionDrafts[sessionId] = input.copyWith(
            text: '',
            attachments: const [],
            fileRefs: const [],
          );
        }
      }
      if (sessionId != null) scroll.trigger(sessionId);
      if (mounted && sessionId == _sessionId) {
        _restoreText();
        _focusNode.unfocus();
      }
    });
  }

  Future<void> _runInputAction(Future<void> Function() action) async {
    setState(() => _submitting = true);
    try {
      await action();
    } catch (error) {
      if (mounted) _showNotice(error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showNotice(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  void _changeInput(DraftState Function(DraftState) update) {
    final sessionId = _sessionId;
    if (sessionId != null) {
      setState(() => _sessionDrafts[sessionId] = update(_input));
    }
  }

  @override
  Widget build(BuildContext context) {
    final connected = ref.watch(runtimeControllerProvider).isConnected;
    final draft = ref.watch(sessionsProvider).draft;
    final workspaces = ref.watch(workspacesProvider);
    final bundle = ref.watch(settingsBundleProvider);
    final session = widget.selectedSession;
    final sessions = ref.read(sessionsProvider.notifier);
    final draftEditor = ComposerDraftEditor(
      sessionId: _sessionId,
      readDraft: () => _input,
      updateSessionDraft: _changeInput,
      sessions: sessions,
      onFileReferenceLimit: () =>
          _showNotice(AppLocalizations.of(context)!.fileReferenceLimitReached),
    );
    if (session?.archived ?? false) {
      return ComposerArchivedReadOnlyBar(
        onRestore: connected
            ? () => sessions.setArchived(session!.id, false)
            : null,
      );
    }
    final input = _input;
    final approvalPolicy = session == null
        ? input.approvalPolicy ?? bundle.settings.approvalPolicy
        : session.approvalPolicy ?? bundle.settings.approvalPolicy;
    final model = resolveComposerModel(
      input,
      bundle.availableModels,
      bundle.settings,
    );
    final unavailableModelLabel = unavailableComposerModelLabel(
      input,
      bundle.models,
      bundle.availableModels,
      bundle.settings,
    );
    final thinkingLevel = model == null
        ? input.thinkingLevel ?? bundle.settings.defaultThinkingLevel
        : effectiveComposerThinkingLevel(
            model,
            input.thinkingLevel ?? bundle.settings.defaultThinkingLevel,
          );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: ChatComposer.maxWidth),
      child: ComposerSuggestions(
        controller: _textController,
        focusNode: _focusNode,
        session: session,
        workspaceId: session == null ? draft.workspaceId : session.workspaceId,
        enabled: _canEdit,
        connected: connected,
        onCommand: _selectCommand,
        onFileRef: draftEditor.addReference,
        onWorkspace: sessions.updateDraftWorkspace,
        onContinue: () {
          if (session == null) return;
          unawaited(
            _runInputAction(
              () => showContinueInWorkspaceDialog(
                context,
                ref,
                session,
                workspaces,
              ),
            ),
          );
        },
        onUnhandledKey: _handleKey,
        child: ComposerAttachmentInput(
          scopeId: _sessionId,
          enabled: _canEdit,
          focusNode: _focusNode,
          attachments: () => _input.attachments,
          onAdd: draftEditor.addAttachment,
          builder: (onPick) => ComposerSurface(
            controller: _textController,
            focusNode: _focusNode,
            editable: _canEdit,
            input: input,
            onRemoveReference: draftEditor.removeReference,
            onRemoveAttachment: draftEditor.removeAttachment,
            activeModel: model,
            showNoModel:
                bundle.availableModels.isEmpty &&
                connected &&
                unavailableModelLabel == null,
            showUnavailableModel: connected && unavailableModelLabel != null,
            actions: _buildActions(
              session: session,
              connected: connected,
              model: model,
              draft: draft,
              workspaces: workspaces,
              availableModels: bundle.availableModels,
              unavailableModelLabel: unavailableModelLabel,
              thinkingLevel: thinkingLevel,
              approvalPolicy: approvalPolicy,
              onPick: onPick,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActions({
    required SessionSummary? session,
    required bool connected,
    required ModelItem? model,
    required DraftState draft,
    required List<WorkspaceItem> workspaces,
    required List<ModelItem> availableModels,
    required String? unavailableModelLabel,
    required String thinkingLevel,
    required String approvalPolicy,
    required VoidCallback? onPick,
  }) {
    final sessions = ref.read(sessionsProvider.notifier);
    final chat = ref.read(chatProvider.notifier);
    return ComposerActions(
      session: session,
      enabled: _canEdit,
      permissionEnabled:
          _canEdit &&
          !(session?.status.isBusy ?? false) &&
          (session == null || connected),
      draft: draft,
      workspaces: workspaces,
      availableModels: availableModels,
      activeModel: model,
      unavailableModelLabel: unavailableModelLabel,
      thinkingLevel: thinkingLevel,
      approvalPolicy: approvalPolicy,
      assistantId: draft.assistantId,
      onAssistant: (assistantId) {
        if (session != null) return;
        sessions.updateDraftAssistant(assistantId);
        sessions.updateDraftModel(null, null);
      },
      onModel: (model) {
        if (session == null) {
          sessions.updateDraftModel(model.providerId, model.modelId);
        } else {
          _changeInput(
            (input) => input.copyWith(
              modelProvider: model.providerId,
              modelId: model.modelId,
            ),
          );
        }
      },
      onThinking: (level) {
        if (session == null) {
          sessions.updateDraftThinking(level);
        } else {
          _changeInput((input) => input.copyWith(thinkingLevel: level));
        }
      },
      onApprovalPolicy: (policy) {
        if (policy == approvalPolicy) return;
        if (session == null) {
          sessions.updateDraftApprovalPolicy(policy);
        } else {
          unawaited(
            _runInputAction(
              () => sessions.updateSessionApprovalPolicy(session.id, policy),
            ),
          );
        }
      },
      onPick: onPick,
      onStop: connected && session != null
          ? () => chat.stopSession(session.id)
          : null,
      onSubmit: _canSubmit(model) ? _submit : null,
    );
  }
}
