import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:qingluan/features/settings/update_models.dart';
import 'package:qingluan/features/settings/update_service.dart';

/// Controlled service boundary for UI tests. Real HTTP and file hashing are
/// exercised by update_service_test.dart and update_provider_test.dart.
class UiUpdateService extends UpdateService {
  UiUpdateService()
    : super(
        client: MockClient((_) async => http.Response('[]', 200)),
        cacheDirectory: Directory.systemTemp,
        abi: Abi.linuxX64,
      );

  static const packageName = 'Qingluan-0.2.0-alpha.2-linux-x64.tar.gz';
  static const version = '0.2.0-alpha.2';
  static final release = UpdateRelease(
    version: version,
    tagName: 'v$version',
    name: 'Qingluan $version',
    notes: '改进模型服务配置与对话导航体验。',
    publishedAt: DateTime.utc(2026, 12, 15),
    releaseUrl: Uri.parse(
      'https://github.com/lighterEB/qingluan/releases/tag/v$version',
    ),
    package: UpdateAsset(
      name: packageName,
      url: Uri.parse(
        'https://github.com/lighterEB/qingluan/releases/download/v$version/$packageName',
      ),
      size: 104857600,
    ),
    checksum: UpdateAsset(
      name: '$packageName.sha256',
      url: Uri.parse(
        'https://github.com/lighterEB/qingluan/releases/download/v$version/$packageName.sha256',
      ),
      size: 100,
    ),
  );

  final _download = Completer<DownloadedUpdate>();
  int checks = 0;
  int downloads = 0;

  @override
  Future<UpdateCheckResult> checkForUpdate() async {
    checks++;
    return UpdateCheckResult(hasReleases: true, update: release);
  }

  @override
  Future<DownloadedUpdate> download(
    UpdateRelease release, {
    void Function(int received, int total)? onProgress,
  }) {
    downloads++;
    onProgress?.call(release.package.size ~/ 2, release.package.size);
    return _download.future;
  }

  void completeDownload() {
    _download.complete(
      DownloadedUpdate(
        path: '/tmp/qingluan/updates/$packageName',
        size: release.package.size,
        sha256: List.filled(64, 'a').join(),
      ),
    );
  }
}
