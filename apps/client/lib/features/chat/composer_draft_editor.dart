import 'package:material_ui/material_ui.dart';

import '../session/session_models.dart';
import '../session/session_provider.dart';
import 'attachment_models.dart';

class ComposerDraftEditor {
  const ComposerDraftEditor({
    required this.sessionId,
    required this.readDraft,
    required this.updateSessionDraft,
    required this.sessions,
    required this.onFileReferenceLimit,
  });

  final String? sessionId;
  final DraftState Function() readDraft;
  final void Function(DraftState Function(DraftState)) updateSessionDraft;
  final SessionsNotifier sessions;
  final VoidCallback onFileReferenceLimit;

  bool addReference(String path) {
    final fileRefs = readDraft().fileRefs;
    if (fileRefs.contains(path)) return true;
    if (fileRefs.length >= fileReferenceLimit) {
      onFileReferenceLimit();
      return false;
    }
    if (sessionId == null) {
      sessions.addDraftFileRef(path);
    } else {
      updateSessionDraft(
        (draft) => draft.copyWith(fileRefs: [...fileRefs, path]),
      );
    }
    return true;
  }

  void removeReference(String path) {
    if (sessionId == null) {
      sessions.removeDraftFileRef(path);
    } else {
      updateSessionDraft(
        (draft) => draft.copyWith(
          fileRefs: draft.fileRefs.where((ref) => ref != path),
        ),
      );
    }
  }

  void addAttachment(ComposerAttachment attachment) {
    if (sessionId == null) {
      sessions.addDraftAttachment(attachment);
    } else {
      updateSessionDraft(
        (draft) =>
            draft.copyWith(attachments: [...draft.attachments, attachment]),
      );
    }
  }

  void removeAttachment(String id) {
    if (sessionId == null) {
      sessions.removeDraftAttachment(id);
    } else {
      updateSessionDraft(
        (draft) => draft.copyWith(
          attachments: draft.attachments.where((file) => file.id != id),
        ),
      );
    }
  }
}
