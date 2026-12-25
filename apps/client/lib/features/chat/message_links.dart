import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../../app/alert_dialog.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';

bool isMessageWebUri(Uri uri) =>
    (uri.scheme == 'https' || uri.scheme == 'http') &&
    uri.host.isNotEmpty &&
    uri.userInfo.isEmpty;

Future<void> openMessageLink(BuildContext context, String? href) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  void notify(String message) {
    if (context.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  final uri = href == null ? null : Uri.tryParse(href);
  if (uri != null && isMessageWebUri(uri)) {
    if (!await _openExternally(uri)) notify(l10n.openLinkFailed);
    return;
  }
  final path = uri == null ? null : _localPath(uri);
  if (path == null) {
    notify(l10n.unsupportedMessageLink);
    return;
  }
  try {
    final target = await _resolveLocalTarget(path);
    if (!context.mounted) return;
    if (target == null) {
      notify(l10n.localLinkUnavailable);
      return;
    }
    final action = await _confirmLocalLink(context, target);
    if (action == null) return;
    // Confirm the same resolved path and type, not a retargeted link.
    if (await _resolveLocalTarget(path) != target) {
      notify(l10n.localLinkUnavailable);
      return;
    }
    if (context.mounted && !await _openLocalTarget(target, action)) {
      notify(l10n.openLinkFailed);
    }
  } on FileSystemException {
    notify(l10n.localLinkUnavailable);
  } on ProcessException {
    notify(l10n.openLinkFailed);
  }
}

String? _localPath(Uri uri) {
  if (uri.scheme != 'file' ||
      (uri.host.isNotEmpty && uri.host != 'localhost') ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort ||
      uri.hasQuery ||
      uri.hasFragment ||
      !uri.hasAbsolutePath ||
      uri.path.startsWith('//')) {
    return null;
  }
  try {
    final path = uri.replace(host: '').toFilePath();
    if (path.codeUnits.any((unit) => unit < 32 || unit == 127) ||
        (Platform.isWindows && !_absoluteDrivePath.hasMatch(path))) {
      return null;
    }
    return path;
  } on UnsupportedError {
    return null;
  } on FormatException {
    return null;
  }
}

final _absoluteDrivePath = RegExp(r'^[A-Za-z]:\\');
typedef _LocalTarget = ({String path, bool isDirectory, _Document? document});

enum _Document { image, html }

enum _LocalLinkAction { reveal, openDocument }

_Document? _documentType(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.html') || lower.endsWith('.htm')) return _Document.html;
  if (const [
    '.png',
    '.jpg',
    '.jpeg',
    '.gif',
    '.webp',
    '.bmp',
  ].any(lower.endsWith)) {
    return _Document.image;
  }
  return null;
}

Future<_LocalTarget?> _resolveLocalTarget(String path) async {
  final stat = await FileStat.stat(path);
  final isDirectory = stat.type == FileSystemEntityType.directory;
  if (!isDirectory && stat.type != FileSystemEntityType.file) return null;
  final resolved = await (isDirectory ? Directory(path) : File(path))
      .resolveSymbolicLinks();
  final uri = Uri.file(resolved);
  if (_localPath(uri) == null) return null;
  // Do not dispatch an executable to a file handler, even with a document suffix.
  const executableBits = 0x49; // POSIX 0111.
  final isExecutable = !Platform.isWindows && (stat.mode & executableBits) != 0;
  final document = isDirectory || isExecutable ? null : _documentType(resolved);
  return (
    path: resolved,
    isDirectory: isDirectory,
    document: _documentType(path) == document ? document : null,
  );
}

Future<_LocalLinkAction?> _confirmLocalLink(
  BuildContext context,
  _LocalTarget target,
) {
  final l10n = AppLocalizations.of(context)!;
  return showDialog<_LocalLinkAction>(
    context: context,
    builder: (dialogContext) => QingluanAlertDialog(
      title: Text(
        target.isDirectory
            ? l10n.localDirectoryLinkTitle
            : l10n.localMessageLinkTitle,
      ),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(target.path, textDirection: TextDirection.ltr),
            if (target.document == _Document.html) ...[
              const SizedBox(height: QingluanSpacing.sm),
              Text(l10n.localHtmlLinkWarning),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(l10n.cancel),
        ),
        if (target.document != null)
          OutlinedButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _LocalLinkAction.openDocument),
            child: Text(l10n.openLocalDocument),
          ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(dialogContext, _LocalLinkAction.reveal),
          child: Text(l10n.revealLocalLink),
        ),
      ],
    ),
  );
}

Future<bool> _openLocalTarget(
  _LocalTarget target,
  _LocalLinkAction action,
) async {
  if (action == _LocalLinkAction.openDocument) {
    return target.document != null &&
        await _openExternally(Uri.file(target.path));
  }
  if (Platform.isMacOS) {
    // A normal open may launch an application bundle instead of locating it.
    return (await Process.run('/usr/bin/open', ['-R', target.path])).exitCode ==
        0;
  }
  final directory = target.isDirectory
      ? target.path
      : File(target.path).parent.path;
  return _openExternally(Uri.directory(directory));
}

Future<bool> _openExternally(Uri uri) async {
  try {
    if (Platform.isWindows && uri.scheme == 'file') {
      // Pass a literal path to ShellExecuteW, not an unescaped file URL whose
      // path characters could be reinterpreted as URI delimiters.
      return await launchUrlString(
        uri.toFilePath(),
        mode: LaunchMode.externalApplication,
      );
    }
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on PlatformException {
    return false;
  }
}
