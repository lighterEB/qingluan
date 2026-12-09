import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_composer_drafts.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../session/sidebar_dialogs.dart';
import '../settings/settings_provider.dart';
import '../settings/assistants_provider.dart';
import '../workspace/workspace_provider.dart';
import 'chat_models.dart';
import 'chat_provider.dart';
import 'composer_queue_panel.dart';
import 'session_queue.dart';
import 'composer_actions.dart';
import 'composer_attachments.dart';
import 'composer_commands.dart';
import 'composer_draft_editor.dart';
import 'composer_submit.dart';
import 'composer_surface.dart';
import 'composer_suggestions.dart';
import 'composer_triggers.dart';

class ChatComposer extends ConsumerStatefulWidget {
  const ChatComposer({super.key, this.selectedSession});

  static const launchMaxWidth = 680.0;

  final SessionSummary? selectedSession;

  @override
  ConsumerState<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends ConsumerState<ChatComposer> {
  final _textController = TextEditingController();
  final _focusNode = FocusNode();
  int _inputActions = 0;
  bool get _submitting => _inputActions > 0;
  bool _restoring = false;

  String? get _sessionId => widget.selectedSession?.id;
  Map<String, DraftState> get _sessionDrafts =>
      ref.read(sessionComposerDraftsProvider);

  DraftState get _input {
    final session = widget.selectedSession;
    if (session == null) return ref.read(sessionsProvider).draft;
    return _sessionDrafts[session.id] ??
        DraftState(
          modelProvider: session.modelOverrideProvider,
          modelId: session.modelOverrideId,
          thinkingLevel: session.thinkingOverride,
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
    final sessionId = _sessionId;
    await submitComposerMessage(
      ref: ref,
      session: widget.selectedSession,
      input: input,
      text: _textController.text,
      canEdit: _canEdit,
      runInputAction: _runInputAction,
      onSubmittedForCurrentSession: () {
        if (mounted && sessionId == _sessionId) {
          _restoreText();
          _focusNode.unfocus();
        }
      },
    );
  }

  Future<void> _queueMessage(QueueDelivery delivery) async {
    final session = widget.selectedSession;
    final input = _input;
    if (session == null ||
        !canQueueComposerInput(
          canEdit: _canEdit,
          connected: ref.read(runtimeControllerProvider).isConnected,
          session: session,
          input: input,
        )) {
      return;
    }
    final sessionId = session.id;
    final drafts = _sessionDrafts;
    final chat = ref.read(chatProvider.notifier);
    await _runInputAction(() async {
      final disposition = await chat.queueMessage(
        sessionId,
        input.text,
        delivery,
      );
      if (identical(drafts[sessionId], input)) {
        drafts[sessionId] = input.copyWith(text: '');
      }
      if (mounted && _sessionId == sessionId) {
        _restoreText();
        _focusNode.requestFocus();
        if (disposition == 'handled') {
          _showNotice(AppLocalizations.of(context)!.composerQueueHandled);
        }
      }
    });
  }

  Future<void> _retrieveQueue() async {
    final session = widget.selectedSession;
    if (session == null || !_canEdit) return;
    final sessionId = session.id;
    final input = _input;
    final drafts = _sessionDrafts;
    final chat = ref.read(chatProvider.notifier);
    await _runInputAction(() async {
      final messages = await chat.retrieveQueue(sessionId);
      if (messages.isEmpty) return;
      final current = drafts[sessionId] ?? input;
      drafts[sessionId] = current.copyWith(
        text: [
          ...messages,
          if (current.text.isNotEmpty) current.text,
        ].join('\n\n'),
      );
      if (mounted && _sessionId == sessionId) {
        _restoreText();
        _focusNode.requestFocus();
      }
    });
  }

  Future<void> _runInputAction(Future<void> Function() action) async {
    setState(() => _inputActions++);
    try {
      await action();
    } catch (error) {
      if (mounted) _showNotice(error.toString());
    } finally {
      if (mounted) setState(() => _inputActions--);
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
    final assistant = ref
        .watch(assistantsProvider)
        .assistantFor(
          session == null ? draft.assistantId : session.assistantId,
        );
    final effectiveInput = withAssistantDefaults(input, assistant);
    final model = resolveComposerModel(
      effectiveInput,
      bundle.availableModels,
      bundle.settings,
    );
    final unavailableModelLabel = unavailableComposerModelLabel(
      effectiveInput,
      bundle.models,
      bundle.availableModels,
      bundle.settings,
    );
    final queue = ref.watch(
      chatProvider.select((state) => state.forSession(session?.id).queue),
    );
    final queueEnabled = canQueueComposerInput(
      canEdit: _canEdit,
      connected: connected,
      session: session,
      input: input,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: session == null
            ? ChatComposer.launchMaxWidth
            : conversationContentMaxWidth,
      ),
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
            isBusy: session?.status.isBusy ?? false,
            queuePanel: queue.isEmpty
                ? null
                : ComposerQueuePanel(
                    key: ValueKey(session?.id),
                    queue: queue,
                    onRetrieve:
                        connected &&
                            _canEdit &&
                            session?.status != SessionRunStatus.stopping
                        ? _retrieveQueue
                        : null,
                  ),
            input: input,
            onRemoveReference: draftEditor.removeReference,
            onRemoveAttachment: draftEditor.removeAttachment,
            activeModel: model,
            showNoModel:
                bundle.availableModels.isEmpty &&
                connected &&
                unavailableModelLabel == null,
            showUnavailableModel: connected && unavailableModelLabel != null,
            actions: ComposerActions(
              session: session,
              input: input,
              enabled: _canEdit,
              connected: connected,
              activeModel: model,
              unavailableModelLabel: unavailableModelLabel,
              onUpdateSessionInput: _changeInput,
              onRunInputAction: _runInputAction,
              onPick: onPick,
              onSteer: queueEnabled
                  ? () => _queueMessage(QueueDelivery.steering)
                  : null,
              onFollowUp: queueEnabled
                  ? () => _queueMessage(QueueDelivery.followUp)
                  : null,
              onSubmit:
                  canSubmitComposerInput(
                    canEdit: _canEdit,
                    connected: connected,
                    session: session,
                    model: model,
                    text: _textController.text,
                    input: input,
                  )
                  ? _submit
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
