import 'package:crypto/crypto.dart';

import 'semantic_version.dart';

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

class UpdateAsset {
  const UpdateAsset({
    required this.name,
    required this.url,
    required this.size,
    this.digest,
  });

  final String name;
  final Uri url;
  final int size;
  final String? digest;
}

class UpdateRelease {
  const UpdateRelease({
    required this.version,
    required this.tagName,
    required this.name,
    required this.notes,
    required this.publishedAt,
    required this.releaseUrl,
    required this.package,
    required this.checksum,
  });

  final String version;
  final String tagName;
  final String name;
  final String notes;
  final DateTime publishedAt;
  final Uri releaseUrl;
  final UpdateAsset package;
  final UpdateAsset checksum;
}

class UpdateCheckResult {
  const UpdateCheckResult({required this.hasReleases, this.update});

  final bool hasReleases;
  final UpdateRelease? update;
}

class DownloadedUpdate {
  const DownloadedUpdate({
    required this.path,
    required this.size,
    required this.sha256,
  });

  final String path;
  final int size;
  final String sha256;
}

class ReleaseCandidate {
  const ReleaseCandidate({
    required this.item,
    required this.version,
    required this.tagName,
  });

  final Map<String, dynamic> item;
  final SemanticVersion version;
  final String tagName;
}

class UpdateDigestSink implements Sink<Digest> {
  Digest? _digest;

  Digest get value => _digest!;

  @override
  void add(Digest digest) => _digest = digest;

  @override
  void close() {}
}
