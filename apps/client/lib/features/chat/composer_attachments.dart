import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pasteboard/pasteboard.dart';

import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'attachment_models.dart';

class ComposerAttachments extends StatelessWidget {
  const ComposerAttachments({
    super.key,
    required this.fileRefs,
    required this.attachments,
    required this.onRemoveReference,
    required this.onRemoveAttachment,
    required this.imagesUnsupported,
  });

  final List<String> fileRefs;
  final List<ComposerAttachment> attachments;
  final ValueChanged<String>? onRemoveReference;
  final ValueChanged<String>? onRemoveAttachment;
  final bool imagesUnsupported;

  @override
  Widget build(BuildContext context) {
    if (fileRefs.isEmpty && attachments.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final removeReference = onRemoveReference;
    final removeAttachment = onRemoveAttachment;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 112),
            child: SingleChildScrollView(
              primary: false,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final path in fileRefs)
                    _AttachmentChip(
                      label: '@$path',
                      icon: const Icon(LucideIcons.file, size: 16),
                      onDeleted: removeReference == null
                          ? null
                          : () => removeReference(path),
                    ),
                  for (final attachment in attachments)
                    _AttachmentChip(
                      label: attachment.name,
                      icon: attachment.kind == 'image'
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(
                                QingluanRadius.xs,
                              ),
                              child: Image.memory(
                                attachment.bytes,
                                width: 20,
                                height: 20,
                                cacheWidth: 48,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const Icon(LucideIcons.image, size: 16),
                              ),
                            )
                          : const Icon(LucideIcons.fileText, size: 16),
                      onDeleted: removeAttachment == null
                          ? null
                          : () => removeAttachment(attachment.id),
                    ),
                ],
              ),
            ),
          ),
          if (imagesUnsupported)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.imagesNotSupportedByModel,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({
    required this.label,
    required this.icon,
    this.onDeleted,
  });

  final String label;
  final Widget icon;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return InputChip(
      visualDensity: VisualDensity.compact,
      tooltip: label,
      avatar: icon,
      label: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 196),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      onDeleted: onDeleted,
      deleteButtonTooltipMessage: l10n.removeAttachment(label),
    );
  }
}

class ComposerAttachmentButton extends StatelessWidget {
  const ComposerAttachmentButton({super.key, required this.onPick});

  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPick,
    tooltip: AppLocalizations.of(context)!.attachFile,
    icon: const Icon(LucideIcons.paperclip, size: 18),
    visualDensity: VisualDensity.compact,
  );
}

class ComposerAttachmentInput extends StatefulWidget {
  const ComposerAttachmentInput({
    super.key,
    required this.scopeId,
    required this.enabled,
    required this.focusNode,
    required this.attachments,
    required this.onAdd,
    required this.builder,
  });

  final String? scopeId;
  final bool enabled;
  final FocusNode focusNode;
  final List<ComposerAttachment> Function() attachments;
  final ValueChanged<ComposerAttachment> onAdd;
  final Widget Function(VoidCallback? onPick) builder;

  @override
  State<ComposerAttachmentInput> createState() =>
      _ComposerAttachmentInputState();
}

class _ComposerAttachmentInputState extends State<ComposerAttachmentInput> {
  int _nextAttachmentId = 0;
  int _scopeVersion = 0;

  @override
  void didUpdateWidget(covariant ComposerAttachmentInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scopeId != widget.scopeId) _scopeVersion++;
  }

  String _attachmentId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_nextAttachmentId++}';

  bool _canAdd(int version) =>
      mounted && widget.enabled && _scopeVersion == version;

  Future<void> _readFiles(Future<List<XFile>> filesFuture) async {
    final version = _scopeVersion;
    try {
      for (final file in await filesFuture) {
        if (!_canAdd(version)) return;
        if (widget.attachments().length >= attachmentCountLimit) {
          _showError(
            const ComposerAttachmentException(
              AttachmentValidationError.tooManyAttachments,
            ),
          );
          return;
        }
        try {
          final attachment = await ComposerAttachment.fromFile(
            file: file,
            id: _attachmentId(),
          );
          if (_canAdd(version)) _add(attachment);
        } catch (error) {
          if (_canAdd(version)) _showError(error);
        }
      }
    } catch (error) {
      if (_canAdd(version)) _showError(error);
    }
  }

  void _pasteImage(Uint8List bytes, int version) {
    if (!_canAdd(version)) return;
    try {
      _add(
        ComposerAttachment.fromBytes(
          id: _attachmentId(),
          name: AppLocalizations.of(context)!.clipboardImageName,
          bytes: bytes,
        ),
      );
    } catch (error) {
      _showError(error);
    }
  }

  void _add(ComposerAttachment attachment) {
    final files = widget.attachments();
    if (files.length >= attachmentCountLimit) {
      throw const ComposerAttachmentException(
        AttachmentValidationError.tooManyAttachments,
      );
    }
    final total = files.fold(attachment.size, (size, file) => size + file.size);
    if (total > attachmentTotalBytesLimit) {
      throw const ComposerAttachmentException(
        AttachmentValidationError.totalTooLarge,
      );
    }
    widget.onAdd(attachment);
  }

  void _showError(Object error) {
    final l10n = AppLocalizations.of(context)!;
    final message = switch (error) {
      ComposerAttachmentException(
        reason: AttachmentValidationError.tooManyAttachments,
      ) =>
        l10n.attachmentLimitReached,
      ComposerAttachmentException(
        reason: AttachmentValidationError.imageTooLarge,
      ) =>
        l10n.imageAttachmentTooLarge,
      ComposerAttachmentException(
        reason: AttachmentValidationError.textTooLarge,
      ) =>
        l10n.attachmentTooLarge,
      ComposerAttachmentException(
        reason: AttachmentValidationError.invalidText,
      ) =>
        l10n.textFileNotSupported,
      ComposerAttachmentException(
        reason: AttachmentValidationError.totalTooLarge,
      ) =>
        l10n.attachmentTotalLimitReached,
      ComposerAttachmentException() => l10n.unsupportedAttachment,
      _ => l10n.attachmentReadFailed,
    };
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final version = _scopeVersion;
    return DropTarget(
      enable: widget.enabled,
      onDragDone: (details) {
        if (ModalRoute.of(context)?.isCurrent ?? true) {
          _readFiles(Future.value(details.files));
        }
      },
      child: Actions(
        actions: {
          if (widget.enabled)
            PasteTextIntent: _ComposerPasteAction(
              focusNode: widget.focusNode,
              isCurrent: () => _canAdd(version),
              onImage: (bytes) => _pasteImage(bytes, version),
            ),
        },
        child: widget.builder(
          widget.enabled ? () => _readFiles(openFiles()) : null,
        ),
      ),
    );
  }
}

/// Use EditableText's paste action so probing for an image can finish before
/// the normal paste is invoked. Key handlers must return synchronously.
class _ComposerPasteAction extends Action<PasteTextIntent> {
  _ComposerPasteAction({
    required this.focusNode,
    required this.onImage,
    required this.isCurrent,
  });

  final FocusNode focusNode;
  final ValueChanged<Uint8List> onImage;
  final bool Function() isCurrent;

  @override
  Object? invoke(PasteTextIntent intent) {
    final pasteText = callingAction;
    if (intent.cause != SelectionChangedCause.keyboard) {
      return pasteText?.invoke(intent);
    }
    return _paste(intent, pasteText);
  }

  Future<void> _paste(
    PasteTextIntent intent,
    Action<PasteTextIntent>? pasteText,
  ) async {
    Uint8List? image;
    try {
      image = await Pasteboard.image;
    } catch (_) {
      // Keep text paste available when the native image clipboard cannot be read.
    }
    if (!isCurrent() || !focusNode.hasFocus) return;
    if (image != null && image.isNotEmpty) {
      onImage(image);
    } else {
      pasteText?.invoke(intent);
    }
  }
}
