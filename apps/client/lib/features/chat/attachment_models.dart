import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

/// 与 docs/protocol.md「消息附件与文件引用边界」保持一致，仅用于提前提示。
const attachmentCountLimit = 6;
const imageAttachmentBytesLimit = 10 * 1024 * 1024;
const textAttachmentBytesLimit = 256 * 1024;
const attachmentTotalBytesLimit = 20 * 1024 * 1024;
const fileReferenceLimit = 8;

enum AttachmentValidationError {
  unsupportedType,
  tooManyAttachments,
  imageTooLarge,
  textTooLarge,
  totalTooLarge,
  invalidText,
  tooManyFileReferences,
}

class ComposerAttachmentException implements Exception {
  const ComposerAttachmentException(this.reason);

  final AttachmentValidationError reason;

  @override
  String toString() => reason.name;
}

class ComposerAttachment {
  ComposerAttachment._({
    required this.id,
    required this.name,
    required this.kind,
    required this.mimeType,
    required Uint8List bytes,
    required this.textContent,
  }) : bytes = bytes.asUnmodifiableView(),
       size = bytes.length,
       _ownedBytes = bytes;

  final String id;
  final String name;
  final String kind;
  final String mimeType;
  final Uint8List bytes;
  late final String? base64Data = kind == 'image'
      ? base64Encode(_ownedBytes)
      : null;
  final String? textContent;
  final int size;
  final Uint8List _ownedBytes;

  factory ComposerAttachment.fromBytes({
    required String id,
    required String name,
    required List<int> bytes,
    String? mimeType,
  }) {
    final format = _formatFor(name, mimeType, bytes);
    final limit = format.kind == 'image'
        ? imageAttachmentBytesLimit
        : textAttachmentBytesLimit;
    if (bytes.length > limit) {
      throw ComposerAttachmentException(
        format.kind == 'image'
            ? AttachmentValidationError.imageTooLarge
            : AttachmentValidationError.textTooLarge,
      );
    }

    return _fromOwnedBytes(
      id: id,
      name: name,
      bytes: Uint8List.fromList(bytes),
      format: format,
    );
  }

  static Future<ComposerAttachment> fromFile({
    required String id,
    required XFile file,
  }) async {
    final format = _formatFor(file.name, file.mimeType);
    final limit = format.kind == 'image'
        ? imageAttachmentBytesLimit
        : textAttachmentBytesLimit;
    if (await file.length() > limit) {
      throw ComposerAttachmentException(
        format.kind == 'image'
            ? AttachmentValidationError.imageTooLarge
            : AttachmentValidationError.textTooLarge,
      );
    }

    final data = await _readBounded(file, limit);
    final detectedFormat = _formatFor(file.name, file.mimeType, data);
    return _fromOwnedBytes(
      id: id,
      name: file.name,
      bytes: data,
      format: detectedFormat,
    );
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'kind': kind,
    'mimeType': mimeType,
    if (kind == 'image') 'data': base64Data,
    if (kind == 'text') 'textContent': textContent,
    'size': size,
  };

  static Future<Uint8List> _readBounded(XFile file, int limit) async {
    final builder = BytesBuilder(copy: false);
    var length = 0;
    await for (final chunk in file.openRead()) {
      length += chunk.length;
      if (length > limit) {
        final reason = limit == imageAttachmentBytesLimit
            ? AttachmentValidationError.imageTooLarge
            : AttachmentValidationError.textTooLarge;
        throw ComposerAttachmentException(reason);
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  static ComposerAttachment _fromOwnedBytes({
    required String id,
    required String name,
    required Uint8List bytes,
    required _AttachmentFormat format,
  }) {
    String? textContent;
    if (format.kind == 'text') {
      try {
        textContent = utf8.decode(bytes, allowMalformed: false);
      } on FormatException {
        throw const ComposerAttachmentException(
          AttachmentValidationError.invalidText,
        );
      }
      if (_containsBinaryContent(bytes)) {
        throw const ComposerAttachmentException(
          AttachmentValidationError.invalidText,
        );
      }
    }
    return ComposerAttachment._(
      id: id,
      name: name,
      kind: format.kind,
      mimeType: format.mimeType,
      bytes: bytes,
      textContent: textContent,
    );
  }

  static _AttachmentFormat _formatFor(
    String name,
    String? providedMimeType, [
    List<int>? bytes,
  ]) {
    if (name.trim().isEmpty) {
      throw const ComposerAttachmentException(
        AttachmentValidationError.unsupportedType,
      );
    }
    final lowerName = name.toLowerCase();
    final extension = lowerName.contains('.')
        ? lowerName.substring(lowerName.lastIndexOf('.') + 1)
        : '';
    if (bytes != null) {
      final detectedMimeType = _imageMimeTypeFromBytes(bytes);
      if (detectedMimeType != null) {
        return _AttachmentFormat('image', detectedMimeType);
      }
    }
    final normalizedProvidedMimeType = providedMimeType?.toLowerCase();
    if (normalizedProvidedMimeType == 'image/png' ||
        normalizedProvidedMimeType == 'image/jpeg' ||
        normalizedProvidedMimeType == 'image/webp' ||
        normalizedProvidedMimeType == 'image/gif') {
      return _AttachmentFormat('image', normalizedProvidedMimeType!);
    }
    final imageMimeType = switch (extension) {
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => null,
    };
    if (imageMimeType != null) {
      return _AttachmentFormat('image', imageMimeType);
    }
    if (extension == 'svg' || normalizedProvidedMimeType == 'image/svg+xml') {
      return _AttachmentFormat('text', 'image/svg+xml');
    }
    if (normalizedProvidedMimeType?.startsWith('image/') == true ||
        (normalizedProvidedMimeType?.startsWith('application/') == true &&
            _textMimeType(normalizedProvidedMimeType) == null &&
            normalizedProvidedMimeType != 'application/octet-stream')) {
      throw const ComposerAttachmentException(
        AttachmentValidationError.unsupportedType,
      );
    }

    final mimeType = switch (extension) {
      'md' || 'markdown' => 'text/markdown',
      'csv' => 'text/csv',
      'tsv' => 'text/tab-separated-values',
      'json' || 'jsonl' => 'application/json',
      'xml' => 'application/xml',
      'yaml' || 'yml' => 'application/yaml',
      'html' || 'htm' => 'text/html',
      'css' => 'text/css',
      'js' || 'mjs' || 'cjs' => 'text/javascript',
      'ts' || 'tsx' => 'text/typescript',
      'toml' => 'text/plain',
      'py' => 'text/x-python',
      _ => _textMimeType(normalizedProvidedMimeType) ?? 'text/plain',
    };
    return _AttachmentFormat('text', mimeType);
  }

  static String? _textMimeType(String? mimeType) {
    if (mimeType == null) return null;
    final normalized = mimeType.toLowerCase();
    if (normalized.startsWith('text/') ||
        normalized == 'application/json' ||
        normalized == 'application/xml' ||
        normalized == 'application/yaml' ||
        normalized == 'application/x-yaml') {
      return normalized;
    }
    return null;
  }

  static bool _containsBinaryContent(List<int> bytes) {
    if (bytes.contains(0)) return true;
    var controlBytes = 0;
    for (final byte in bytes) {
      if (byte < 9 || (byte > 13 && byte < 32) || byte == 127) {
        controlBytes++;
      }
    }
    return controlBytes > 0 && controlBytes * 100 > bytes.length;
  }

  static String? _imageMimeTypeFromBytes(List<int> bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0d &&
        bytes[5] == 0x0a &&
        bytes[6] == 0x1a &&
        bytes[7] == 0x0a) {
      return 'image/png';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'image/jpeg';
    }
    if (bytes.length >= 6 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38 &&
        (bytes[4] == 0x37 || bytes[4] == 0x39) &&
        bytes[5] == 0x61) {
      return 'image/gif';
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return 'image/webp';
    }
    return null;
  }
}

class _AttachmentFormat {
  const _AttachmentFormat(this.kind, this.mimeType);

  final String kind;
  final String mimeType;
}

class CommandMenuItem {
  const CommandMenuItem({
    required this.name,
    required this.command,
    required this.description,
    required this.source,
    required this.available,
    this.scope,
    this.argHint,
  });

  final String name;
  final String command;
  final String description;
  final String source;
  final String? scope;
  final String? argHint;
  final bool available;

  factory CommandMenuItem.fromJson(Map<String, dynamic> json) {
    return CommandMenuItem(
      name: json['name'] as String? ?? '',
      command: json['command'] as String? ?? '',
      description: json['description'] as String? ?? '',
      source: json['source'] as String? ?? '',
      scope: json['scope'] as String?,
      argHint: json['argHint'] as String?,
      available: json['available'] as bool? ?? false,
    );
  }
}
