import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tokens.dart';
import '../../core/runtime/runtime_providers.dart';
import '../../core/storage/appearance_storage.dart';
import '../../l10n/generated/app_localizations.dart';
import '../session/session_composer_drafts.dart';
import '../session/session_models.dart';
import '../session/session_provider.dart';
import '../session/sidebar_dialogs.dart';
import '../workspace/workspace_provider.dart';
import 'chat_models.dart';
import 'chat_provider.dart';
import 'composer_commands.dart';
import 'composer_draft_editor.dart';
import 'composer_input.dart';
import 'composer_status_bars.dart';
import 'composer_submit.dart';
import 'composer_suggestions.dart';
import 'composer_triggers.dart';
import 'session_queue.dart';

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
    if (ref.read(appearanceProvider).modifiedEnter &&
        !(Theme.of(context).platform == TargetPlatform.macOS
            ? HardwareKeyboard.instance.isMetaPressed
            : HardwareKeyboard.instance.isControlPressed)) {
      return KeyEventResult.ignored;
    }
    unawaited(_submit());
    return KeyEventResult.handled;
  }

  void _selectCommand(CommandMenuItem item) {
    if (item.source == 'skill' || item.source == 'prompt') {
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
    if (widget.selectedSession?.status.isBusy ?? false) {
      if (!canQueueComposerInput(
        canEdit: _canEdit,
        connected: ref.read(runtimeControllerProvider).isConnected,
        session: widget.selectedSession,
        input: input,
      )) {
        return;
      }
      switch (ref.read(appearanceProvider).followUpBehavior) {
        case FollowUpBehavior.choose:
          _changeInput(
            (draft) => draft.copyWith(
              text: '',
              pending: [...draft.pending, PendingMessage(input.text)],
            ),
          );
          _restoreText();
          _focusNode.requestFocus();
          return;
        case FollowUpBehavior.steer:
          return _queueMessage(QueueDelivery.steering);
        case FollowUpBehavior.queue:
          return _queueMessage(QueueDelivery.followUp);
      }
    }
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

  Future<void> _queueMessage(
    QueueDelivery delivery, [
    PendingMessage? pending,
  ]) => enqueueComposerMessage(
    pending: pending,
    ref: ref,
    session: widget.selectedSession,
    input: _input,
    canEdit: _canEdit,
    delivery: delivery,
    runInputAction: _runInputAction,
    onQueued: (sessionId, disposition) {
      if (mounted && _sessionId == sessionId) {
        _restoreText();
        _focusNode.requestFocus();
        if (disposition == 'handled') {
          _showNotice(AppLocalizations.of(context)!.composerQueueHandled);
        }
      }
    },
  );

  Future<void> _retrieveQueue() => retrieveComposerMessages(
    ref: ref,
    session: widget.selectedSession,
    input: _input,
    canEdit: _canEdit,
    runInputAction: _runInputAction,
    onRetrieved: (sessionId) {
      if (mounted && _sessionId == sessionId) {
        _restoreText();
        _focusNode.requestFocus();
      }
    },
  );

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

  void _stop() {
    final id = _sessionId;
    if (id == null || _submitting) return;
    unawaited(
      _runInputAction(() => ref.read(chatProvider.notifier).stopSession(id)),
    );
  }

  void _restorePending(PendingMessage item) {
    _changeInput(
      (draft) => draft.copyWith(
        text: [item.text, if (draft.text.isNotEmpty) draft.text].join('\n\n'),
        pending: draft.pending.where((p) => p != item),
      ),
    );
    _restoreText();
    _focusNode.requestFocus();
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
    final session = widget.selectedSession;
    final connected = ref.watch(
      runtimeControllerProvider.select((state) => state.isConnected),
    );
    final draft = ref.watch(
      sessionsProvider.select(
        (s) => session == null ? s.draft : DraftState.empty,
      ),
    );
    final workspaces = ref.watch(workspacesProvider);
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
        child: ComposerInput(
          session: session,
          input: _input,
          editor: draftEditor,
          controller: _textController,
          focusNode: _focusNode,
          editable: _canEdit,
          connected: connected,
          onRetrieve: _retrieveQueue,
          onStop: _stop,
          onChoose: _queueMessage,
          onRestore: _restorePending,
          onSubmit: _submit,
          runAction: _runInputAction,
        ),
      ),
    );
  }
}
