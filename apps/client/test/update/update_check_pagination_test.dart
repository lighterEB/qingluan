import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:qingluan/features/settings/update_service.dart';

void main() {
  group('UpdateService release pagination', () {
    late Directory cache;

    setUp(() async {
      cache = await Directory.systemTemp.createTemp('qingluan-update-page-');
    });

    tearDown(() async {
      if (await cache.exists()) await cache.delete(recursive: true);
    });

    test('stable builds find a release beyond the first page', () async {
      final firstPage = [
        for (var index = 30; index >= 1; index--)
          _release(
            '0.3.0-alpha.$index',
            assets: _assets('0.3.0-alpha.$index'),
            prerelease: true,
          ),
      ];
      final secondPage = [
        _release('0.3.0', assets: _assets('0.3.0'), prerelease: false),
      ];
      final client = _FakeClient((request) async {
        final page = request.url.queryParameters['page'];
        return _stream(jsonEncode(page == '2' ? secondPage : firstPage));
      });
      final service = UpdateService(
        client: client,
        cacheDirectory: cache,
        abi: Abi.linuxX64,
        currentVersion: '0.2.0',
      );
      addTearDown(service.close);

      final result = await service.checkForUpdate();

      expect(result.hasReleases, isTrue);
      expect(result.update?.version, '0.3.0');
    });

    test('preview builds compare SemVer across pages', () async {
      final firstPage = [
        _release('0.2.0-alpha.2', assets: _assets('0.2.0-alpha.2')),
        for (var index = 1; index <= 29; index++)
          _release('0.1.9-alpha.$index', assets: _assets('0.1.9-alpha.$index')),
      ];
      final secondPage = [
        _release('0.2.0-alpha.10', assets: _assets('0.2.0-alpha.10')),
      ];
      final client = _FakeClient((request) async {
        final page = request.url.queryParameters['page'];
        return _stream(jsonEncode(page == '2' ? secondPage : firstPage));
      });
      final service = UpdateService(
        client: client,
        cacheDirectory: cache,
        abi: Abi.linuxX64,
        currentVersion: '0.1.0-alpha.1',
      );
      addTearDown(service.close);

      final result = await service.checkForUpdate();

      expect(result.update?.version, '0.2.0-alpha.10');
    });

    test('stops requesting pages after a short page', () async {
      var requestCount = 0;
      final client = _FakeClient((request) async {
        requestCount++;
        return _stream(
          jsonEncode([
            _release('0.2.0-alpha.2', assets: _assets('0.2.0-alpha.2')),
          ]),
        );
      });
      final service = UpdateService(
        client: client,
        cacheDirectory: cache,
        abi: Abi.linuxX64,
        currentVersion: '0.1.0-alpha.1',
      );
      addTearDown(service.close);

      final result = await service.checkForUpdate();

      expect(result.update?.version, '0.2.0-alpha.2');
      expect(requestCount, 1);
    });
  });
}

Map<String, dynamic> _release(
  String version, {
  required List<Map<String, dynamic>> assets,
  bool prerelease = true,
}) => {
  'tag_name': 'v$version',
  'name': 'Qingluan $version',
  'body': 'Release notes',
  'draft': false,
  'prerelease': prerelease,
  'published_at': '2026-12-15T00:00:00Z',
  'html_url': 'https://github.com/lighterEB/qingluan/releases/tag/v$version',
  'assets': assets,
};

List<Map<String, dynamic>> _assets(String version) {
  final package = 'Qingluan-$version-linux-x64.tar.gz';
  return [_asset(package, 12), _asset('$package.sha256', 72)];
}

Map<String, dynamic> _asset(String name, int size) => {
  'name': name,
  'size': size,
  'browser_download_url':
      'https://github.com/lighterEB/qingluan/releases/download/v0.2.0-alpha.2/$name',
};

http.StreamedResponse _stream(String body) {
  final bytes = utf8.encode(body);
  return http.StreamedResponse(
    Stream<List<int>>.value(bytes),
    200,
    contentLength: bytes.length,
  );
}

class _FakeClient extends http.BaseClient {
  _FakeClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest) handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);
}
