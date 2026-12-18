import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:qingluan/features/settings/update_service.dart';
import 'package:qingluan/features/settings/update_models.dart';

void main() {
  group('UpdateService', () {
    late Directory cache;

    setUp(() async {
      cache = await Directory.systemTemp.createTemp('qingluan-update-test-');
    });

    tearDown(() async {
      if (await cache.exists()) await cache.delete(recursive: true);
    });

    test('returns no releases when GitHub has no published release', () async {
      final service = _service(_FakeClient((_) async => _stream('[]')), cache);
      addTearDown(service.close);

      final result = await service.checkForUpdate();

      expect(result.hasReleases, isFalse);
      expect(result.update, isNull);
    });

    test(
      'selects the newest preview by SemVer, not publication order',
      () async {
        final assets = _assets('0.2.0-alpha.10');
        final client = _FakeClient(
          (_) async => _stream(
            jsonEncode([
              _release('0.2.0-alpha.2', assets: _assets('0.2.0-alpha.2')),
              _release('0.2.0-alpha.10', assets: assets),
            ]),
          ),
        );
        final service = _service(client, cache);
        addTearDown(service.close);

        final result = await service.checkForUpdate();

        expect(result.update?.version, '0.2.0-alpha.10');
        expect(result.update?.package.name, assets.first['name']);
      },
    );

    test('stable builds ignore prereleases', () async {
      final client = _FakeClient(
        (_) async => _stream(
          jsonEncode([
            _release(
              '0.3.0-alpha.1',
              assets: _assets('0.3.0-alpha.1'),
              prerelease: true,
            ),
          ]),
        ),
      );
      final service = UpdateService(
        client: client,
        cacheDirectory: cache,
        abi: Abi.linuxX64,
        currentVersion: '0.2.0',
      );
      addTearDown(service.close);

      final result = await service.checkForUpdate();

      expect(result.hasReleases, isFalse);
      expect(result.update, isNull);
    });

    test('requires a package and its checksum sidecar', () async {
      final client = _FakeClient(
        (_) async => _stream(
          jsonEncode([
            _release('0.2.0-alpha.2', assets: [_assets('0.2.0-alpha.2').first]),
          ]),
        ),
      );
      final service = _service(client, cache);
      addTearDown(service.close);

      await expectLater(
        service.checkForUpdate(),
        throwsA(isA<UpdateException>()),
      );
    });

    test('downloads to cache and verifies the streamed SHA-256', () async {
      final bytes = [1, 2, 3, 4, 5, 6];
      final digest = sha256.convert(bytes).toString();
      final name = 'Qingluan-0.2.0-alpha.2-linux-x64.tar.gz';
      final checksumName = '$name.sha256';
      final assets = [
        _asset(name, bytes.length, digest),
        _asset(checksumName, 72, null),
      ];
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/releases')) {
          return _stream(
            jsonEncode([_release('0.2.0-alpha.2', assets: assets)]),
          );
        }
        if (request.url.path.endsWith('.sha256')) {
          return _stream('$digest  $name\n');
        }
        if (request.url.path.endsWith(name)) {
          return http.StreamedResponse(
            Stream<List<int>>.value(bytes),
            200,
            contentLength: bytes.length,
          );
        }
        return _stream('', statusCode: 404);
      });
      final service = _service(client, cache);
      addTearDown(service.close);
      final release = (await service.checkForUpdate()).update!;
      var latestProgress = 0;

      final downloaded = await service.download(
        release,
        onProgress: (received, _) => latestProgress = received,
      );

      expect(downloaded.size, bytes.length);
      expect(downloaded.sha256, digest);
      expect(latestProgress, bytes.length);
      expect(await File(downloaded.path).readAsBytes(), bytes);
    });

    test('deletes partial files when the checksum does not match', () async {
      final bytes = [9, 8, 7, 6];
      final digest = sha256.convert(bytes).toString();
      final wrongDigest = List.filled(64, '0').join();
      final name = 'Qingluan-0.2.0-alpha.2-linux-x64.tar.gz';
      final assets = [
        _asset(name, bytes.length, null),
        _asset('$name.sha256', 72, null),
      ];
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/releases')) {
          return _stream(
            jsonEncode([_release('0.2.0-alpha.2', assets: assets)]),
          );
        }
        if (request.url.path.endsWith('.sha256')) {
          return _stream('$wrongDigest  $name\n');
        }
        if (request.url.path.endsWith(name)) {
          return http.StreamedResponse(
            Stream<List<int>>.value(bytes),
            200,
            contentLength: bytes.length,
          );
        }
        return _stream('', statusCode: 404);
      });
      final service = _service(client, cache);
      addTearDown(service.close);
      final release = (await service.checkForUpdate()).update!;

      await expectLater(
        service.download(release),
        throwsA(isA<UpdateException>()),
      );
      expect(await File('${cache.path}/$name.part').exists(), isFalse);
      expect(await File('${cache.path}/$name').exists(), isFalse);
      expect(digest, isNot(wrongDigest));
    });

    test('downloads without Content-Length when size matches', () async {
      final parts = [
        [1, 2],
        [3, 4],
      ];
      final digest = sha256
          .convert(parts.expand((part) => part).toList())
          .toString();
      final name = 'Qingluan-0.2.0-alpha.2-linux-x64.tar.gz';
      final assets = [_asset(name, 4, null), _asset('$name.sha256', 72, null)];
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/releases')) {
          return _stream(
            jsonEncode([_release('0.2.0-alpha.2', assets: assets)]),
          );
        }
        if (request.url.path.endsWith('.sha256')) {
          return _stream('$digest  $name\n');
        }
        if (request.url.path.endsWith(name)) {
          return http.StreamedResponse(Stream.fromIterable(parts), 200);
        }
        return _stream('', statusCode: 404);
      });
      final service = _service(client, cache);
      addTearDown(service.close);
      final release = (await service.checkForUpdate()).update!;

      final downloaded = await service.download(release);

      expect(downloaded.size, 4);
      expect(downloaded.sha256, digest);
      expect(await File(downloaded.path).length(), 4);
      expect(await File('${cache.path}/$name.part').exists(), isFalse);
    });

    test('aborts oversized streams without Content-Length early', () async {
      final name = 'Qingluan-0.2.0-alpha.2-linux-x64.tar.gz';
      final digest = List.filled(64, '0').join();
      final assets = [_asset(name, 4, null), _asset('$name.sha256', 72, null)];
      var requestedSecondChunk = false;
      Stream<List<int>> body() async* {
        yield [1, 2, 3, 4, 5];
        requestedSecondChunk = true;
        yield [6];
      }

      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/releases')) {
          return _stream(
            jsonEncode([_release('0.2.0-alpha.2', assets: assets)]),
          );
        }
        if (request.url.path.endsWith('.sha256')) {
          return _stream('$digest  $name\n');
        }
        if (request.url.path.endsWith(name)) {
          return http.StreamedResponse(body(), 200);
        }
        return _stream('', statusCode: 404);
      });
      final service = _service(client, cache);
      addTearDown(service.close);
      final release = (await service.checkForUpdate()).update!;

      await expectLater(
        service.download(release),
        throwsA(isA<UpdateException>()),
      );
      expect(requestedSecondChunk, isFalse);
      expect(await File('${cache.path}/$name.part').exists(), isFalse);
      expect(await File('${cache.path}/$name').exists(), isFalse);
    });

    test('rejects truncated streams without Content-Length', () async {
      final name = 'Qingluan-0.2.0-alpha.2-linux-x64.tar.gz';
      final digest = List.filled(64, '0').join();
      final assets = [_asset(name, 4, null), _asset('$name.sha256', 72, null)];
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/releases')) {
          return _stream(
            jsonEncode([_release('0.2.0-alpha.2', assets: assets)]),
          );
        }
        if (request.url.path.endsWith('.sha256')) {
          return _stream('$digest  $name\n');
        }
        if (request.url.path.endsWith(name)) {
          return http.StreamedResponse(Stream<List<int>>.value([1, 2]), 200);
        }
        return _stream('', statusCode: 404);
      });
      final service = _service(client, cache);
      addTearDown(service.close);
      final release = (await service.checkForUpdate()).update!;

      await expectLater(
        service.download(release),
        throwsA(isA<UpdateException>()),
      );
      expect(await File('${cache.path}/$name.part').exists(), isFalse);
      expect(await File('${cache.path}/$name').exists(), isFalse);
    });
  });
}

UpdateService _service(_FakeClient client, Directory cache) => UpdateService(
  client: client,
  cacheDirectory: cache,
  abi: Abi.linuxX64,
  currentVersion: '0.1.0-alpha.1',
);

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
  final name = 'Qingluan-$version-linux-x64.tar.gz';
  return [_asset(name, 12, null), _asset('$name.sha256', 72, null)];
}

Map<String, dynamic> _asset(String name, int size, String? digest) => {
  'name': name,
  'size': size,
  'browser_download_url':
      'https://github.com/lighterEB/qingluan/releases/download/v0.2.0-alpha.2/$name',
  if (digest != null) 'digest': 'sha256:$digest',
};

http.StreamedResponse _stream(String body, {int statusCode = 200}) {
  final bytes = utf8.encode(body);
  return http.StreamedResponse(
    Stream<List<int>>.value(bytes),
    statusCode,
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
