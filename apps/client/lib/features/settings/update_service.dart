import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../../core/app_version.dart';
import 'semantic_version.dart';
import 'update_models.dart';

class UpdateService {
  UpdateService({
    http.Client? client,
    Directory? cacheDirectory,
    Abi? abi,
    String currentVersion = appVersion,
    this._repository = 'lighterEB/qingluan',
  }) : _client = client ?? http.Client(),
       _cacheDirectory = cacheDirectory ?? _defaultCacheDirectory(),
       _abi = abi ?? Abi.current(),
       _currentVersion = SemanticVersion.tryParse(currentVersion) {
    if (_currentVersion == null) {
      throw ArgumentError.value(currentVersion, 'currentVersion');
    }
  }

  static const _headers = {
    'Accept': 'application/vnd.github+json',
    'X-GitHub-Api-Version': '2022-11-28',
    'User-Agent': 'Qingluan-Updater',
  };
  static const _requestTimeout = Duration(seconds: 20);
  static const _downloadTimeout = Duration(seconds: 30);
  static const _releasesPerPage = 30;
  static const _maxReleasePages = 10;

  final http.Client _client;
  final Directory _cacheDirectory;
  final Abi _abi;
  final SemanticVersion? _currentVersion;
  final String _repository;

  Future<UpdateCheckResult> checkForUpdate() async {
    final candidates = <ReleaseCandidate>[];
    for (var page = 1; page <= _maxReleasePages; page++) {
      final releases = await _fetchReleases(page);
      for (final item in releases) {
        final candidate = _parseCandidate(item);
        if (candidate != null) candidates.add(candidate);
      }
      if (releases.length < _releasesPerPage) break;
    }

    if (candidates.isEmpty) return const UpdateCheckResult(hasReleases: false);
    candidates.sort((a, b) => b.version.compareTo(a.version));
    final latest = candidates.first;
    if (latest.version.compareTo(_currentVersion!) <= 0) {
      return const UpdateCheckResult(hasReleases: true);
    }

    final version = latest.tagName.startsWith('v')
        ? latest.tagName.substring(1)
        : latest.tagName;
    final assets = latest.item['assets'];
    if (assets is! List<dynamic>) {
      throw const UpdateException('该版本没有可用的安装包。');
    }
    final packageName = _packageName(version);
    final packageAsset = _findAsset(assets, packageName);
    final checksumAsset = _findAsset(assets, '$packageName.sha256');
    if (packageAsset == null || checksumAsset == null) {
      throw UpdateException('版本 $version 缺少当前平台安装包或 SHA-256 校验文件。');
    }

    final releaseUrl = Uri.tryParse(latest.item['html_url'] as String? ?? '');
    if (releaseUrl == null ||
        releaseUrl.scheme != 'https' ||
        releaseUrl.host != 'github.com') {
      throw const UpdateException('更新说明链接无效。');
    }

    return UpdateCheckResult(
      hasReleases: true,
      update: UpdateRelease(
        version: version,
        tagName: latest.tagName,
        name: (latest.item['name'] as String?)?.trim().isNotEmpty == true
            ? latest.item['name'] as String
            : latest.tagName,
        notes: latest.item['body'] as String? ?? '',
        publishedAt: DateTime.parse(latest.item['published_at'] as String),
        releaseUrl: releaseUrl,
        package: packageAsset,
        checksum: checksumAsset,
      ),
    );
  }

  Future<List<dynamic>> _fetchReleases(int page) async {
    final uri = Uri.https('api.github.com', '/repos/$_repository/releases', {
      'per_page': '$_releasesPerPage',
      'page': '$page',
    });
    final response = await _client
        .get(uri, headers: _headers)
        .timeout(_requestTimeout);
    if (response.statusCode != 200) {
      throw UpdateException(_githubError(response.statusCode));
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List<dynamic>) {
      throw const UpdateException('更新服务返回了无效数据。');
    }
    return decoded;
  }

  ReleaseCandidate? _parseCandidate(dynamic item) {
    if (item is! Map<String, dynamic> || item['draft'] == true) return null;
    final tagName = item['tag_name'];
    final publishedAt = DateTime.tryParse(
      item['published_at'] as String? ?? '',
    );
    if (tagName is! String || publishedAt == null) return null;
    final version = SemanticVersion.tryParse(tagName);
    if (version == null) return null;
    final isPrerelease = item['prerelease'] == true || version.isPrerelease;
    if (!_currentVersion!.isPrerelease && isPrerelease) return null;
    return ReleaseCandidate(item: item, version: version, tagName: tagName);
  }

  Future<DownloadedUpdate> download(
    UpdateRelease release, {
    void Function(int received, int total)? onProgress,
  }) async {
    final expectedDigest = await _readChecksum(release);
    final apiDigest = _parseApiDigest(release.package.digest);
    if (apiDigest != null && apiDigest != expectedDigest) {
      throw const UpdateException('发布包的校验信息不一致。');
    }

    await _cacheDirectory.create(recursive: true);
    final file = File(
      '${_cacheDirectory.path}${Platform.pathSeparator}${release.package.name}',
    );
    if (await file.exists()) {
      if (await file.length() == release.package.size) {
        final cachedDigest = await sha256.bind(file.openRead()).first;
        if (cachedDigest.toString() == expectedDigest &&
            (apiDigest == null || cachedDigest.toString() == apiDigest)) {
          onProgress?.call(release.package.size, release.package.size);
          return DownloadedUpdate(
            path: file.path,
            size: release.package.size,
            sha256: cachedDigest.toString(),
          );
        }
      }
      await file.delete();
    }
    final partial = File('${file.path}.part');
    if (await partial.exists()) await partial.delete();

    final request = http.Request('GET', _validateAssetUrl(release.package.url))
      ..headers.addAll({
        'Accept': 'application/octet-stream',
        'User-Agent': 'Qingluan-Updater',
      });
    final response = await _client.send(request).timeout(_requestTimeout);
    if (response.statusCode != 200) {
      await response.stream.drain<void>();
      throw UpdateException(_githubError(response.statusCode));
    }
    if (response.contentLength != null &&
        response.contentLength != release.package.size) {
      await response.stream.drain<void>();
      throw const UpdateException('下载文件大小与发布信息不一致。');
    }

    final output = partial.openWrite();
    final digestSink = UpdateDigestSink();
    final digestInput = sha256.startChunkedConversion(digestSink);
    var received = 0;
    var outputClosed = false;
    try {
      await for (final chunk in response.stream.timeout(_downloadTimeout)) {
        if (received + chunk.length > release.package.size) {
          throw const UpdateException('下载文件大小与发布信息不一致。');
        }
        output.add(chunk);
        digestInput.add(chunk);
        received += chunk.length;
        onProgress?.call(received, release.package.size);
      }
      digestInput.close();
      await output.flush();
      await output.close();
      outputClosed = true;

      if (received != release.package.size) {
        throw const UpdateException('下载文件大小不完整。');
      }
      final actualDigest = digestSink.value.toString();
      if (actualDigest != expectedDigest ||
          (apiDigest != null && actualDigest != apiDigest)) {
        throw const UpdateException('SHA-256 校验失败，已丢弃下载文件。');
      }

      if (await file.exists()) await file.delete();
      await partial.rename(file.path);
      return DownloadedUpdate(
        path: file.path,
        size: received,
        sha256: actualDigest,
      );
    } catch (_) {
      if (!outputClosed) await output.close();
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
  }

  void close() => _client.close();

  String _packageName(String version) {
    final suffix = switch (_abi) {
      Abi.windowsX64 => 'x64-setup.exe',
      Abi.macosArm64 => 'macos-arm64.dmg',
      Abi.macosX64 => 'macos-x64.dmg',
      Abi.linuxX64 => 'linux-x64.tar.gz',
      _ => throw const UpdateException('当前系统或处理器架构暂不支持更新。'),
    };
    return 'Qingluan-$version-$suffix';
  }

  UpdateAsset? _findAsset(List<dynamic> assets, String name) {
    for (final item in assets) {
      if (item is! Map<String, dynamic> || item['name'] != name) continue;
      final url = Uri.tryParse(item['browser_download_url'] as String? ?? '');
      final size = item['size'];
      if (url == null || size is! int || size < 0) return null;
      return UpdateAsset(
        name: name,
        url: url,
        size: size,
        digest: item['digest'] as String?,
      );
    }
    return null;
  }

  Uri _validateAssetUrl(Uri uri) {
    if (uri.scheme != 'https' ||
        uri.host != 'github.com' ||
        !uri.path.startsWith('/$_repository/releases/download/')) {
      throw const UpdateException('下载地址不是青鸾官方发布资源。');
    }
    return uri;
  }

  Future<String> _readChecksum(UpdateRelease release) async {
    if (release.checksum.size > 4096) {
      throw const UpdateException('SHA-256 校验文件无效。');
    }
    final response = await _client
        .get(
          _validateAssetUrl(release.checksum.url),
          headers: {
            'Accept': 'application/octet-stream',
            'User-Agent': 'Qingluan-Updater',
          },
        )
        .timeout(_requestTimeout);
    if (response.statusCode != 200) {
      throw UpdateException(_githubError(response.statusCode));
    }
    final match = RegExp(
      r'^([a-fA-F0-9]{64})\s+\*?(.+)$',
      multiLine: true,
    ).firstMatch(response.body.trim());
    if (match == null || match.group(2)!.trim() != release.package.name) {
      throw const UpdateException('SHA-256 校验文件格式无效。');
    }
    return match.group(1)!.toLowerCase();
  }

  String? _parseApiDigest(String? value) {
    if (value == null) return null;
    final match = RegExp(r'^sha256:([a-fA-F0-9]{64})$').firstMatch(value);
    if (match == null) {
      throw const UpdateException('发布包摘要格式无效。');
    }
    return match.group(1)!.toLowerCase();
  }

  String _githubError(int statusCode) => switch (statusCode) {
    403 || 429 => 'GitHub 请求过于频繁，请稍后再试。',
    404 => '暂时无法获取青鸾发布信息。',
    _ => 'GitHub 更新服务返回 HTTP $statusCode。',
  };

  static Directory _defaultCacheDirectory() {
    final environment = Platform.environment;
    final home =
        environment['HOME'] ??
        environment['USERPROFILE'] ??
        Directory.systemTemp.path;
    final separator = Platform.pathSeparator;
    if (Platform.isMacOS) {
      return Directory(
        [home, 'Library', 'Caches', 'Qingluan', 'updates'].join(separator),
      );
    }
    if (Platform.isWindows) {
      final local =
          environment['LOCALAPPDATA'] ??
          [home, 'AppData', 'Local'].join(separator);
      return Directory([local, 'Qingluan', 'updates'].join(separator));
    }
    final cache =
        environment['XDG_CACHE_HOME'] ?? [home, '.cache'].join(separator);
    return Directory([cache, 'qingluan', 'updates'].join(separator));
  }
}
