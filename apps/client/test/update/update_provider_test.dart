import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:qingluan/features/settings/update_provider.dart';
import 'package:qingluan/features/settings/update_service.dart';

void main() {
  test(
    'checking an available release automatically downloads and verifies it',
    () async {
      final cache = await Directory.systemTemp.createTemp(
        'qingluan-update-provider-',
      );
      addTearDown(() => cache.delete(recursive: true));
      final bytes = [2, 4, 6, 8];
      final digest = sha256.convert(bytes).toString();
      final name = 'Qingluan-0.2.0-alpha.2-linux-x64.tar.gz';
      final assets = [
        _asset(name, bytes.length, digest),
        _asset('$name.sha256', 100, null),
      ];
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/releases')) {
          return _stream(jsonEncode([_release(assets)]));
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
      final service = UpdateService(
        client: client,
        cacheDirectory: cache,
        abi: Abi.linuxX64,
        currentVersion: '0.1.0-alpha.1',
      );
      final container = ProviderContainer(
        overrides: [updateServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      addTearDown(service.close);

      await container
          .read(updateControllerProvider.notifier)
          .checkForUpdates(notifyOnAvailable: true);

      final state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.downloaded);
      expect(state.noticeVisible, isTrue);
      expect(state.release?.version, '0.2.0-alpha.2');
      expect(state.downloaded?.sha256, digest);
      expect(await File(state.downloaded!.path).readAsBytes(), bytes);
    },
  );
}

Map<String, dynamic> _release(List<Map<String, dynamic>> assets) => {
  'tag_name': 'v0.2.0-alpha.2',
  'name': 'Qingluan 0.2.0-alpha.2',
  'body': 'Update notes',
  'draft': false,
  'prerelease': true,
  'published_at': '2026-12-15T00:00:00Z',
  'html_url':
      'https://github.com/lighterEB/qingluan/releases/tag/v0.2.0-alpha.2',
  'assets': assets,
};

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
