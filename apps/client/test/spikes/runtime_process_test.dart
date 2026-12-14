import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qingluan/core/app_version.dart';
import 'package:qingluan/core/runtime/runtime_process_paths.dart';

const _serverSource = r'''
const http = require('node:http');
const readline = require('node:readline');
const server = http.createServer((request, response) => {
  response.end('ready');
});
const input = readline.createInterface({input: process.stdin});
input.on('line', line => {
  if (line === 'quit') {
    input.close();
    process.stdin.pause();
    server.close();
  }
});
server.listen(0, '127.0.0.1', () => {
  console.log(JSON.stringify({port: server.address().port}));
});
''';

void main() {
  final node = Platform.environment['QINGLUAN_SPIKE_NODE'];

  test('应用版本与 VERSION、pubspec.yaml 保持一致', () {
    final version = File('../../VERSION').readAsStringSync().trim();
    expect(appVersion, version);
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*(\d+\.\d+\.\d+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml 缺少 version 字段');
    expect(match!.group(1), version.split('-').first);
  });

  test('macOS Resources paths take precedence over adjacent files', () {
    const contents = '/Applications/青鸾.app/Contents';
    final paths = resolveBundledPathsForExecutable(
      '$contents/MacOS/qingluan',
      isMacOS: true,
    );

    expect(paths.nodeExecutables, [
      '$contents/Resources/node/node',
      '$contents/MacOS/node',
    ]);
    expect(paths.runtimeEntries, [
      '$contents/Resources/runtime/dist/main.js',
      '$contents/MacOS/runtime/dist/main.js',
    ]);
  });

  test('Linux bundle resolves Node and Runtime beside the executable', () {
    final bundle = Directory.systemTemp.uri
        .resolve('Qingluan Release/')
        .toFilePath();
    final paths = resolveBundledPathsForExecutable(
      '${bundle}qingluan',
      isMacOS: false,
    );
    expect(paths.nodeExecutables, [
      '${File('${bundle}qingluan').parent.path}/node',
    ]);
    expect(paths.runtimeEntries, [
      '${File('${bundle}qingluan').parent.path}/runtime/dist/main.js',
    ]);
  });

  test('Linux PATH selects bundled Node and npm before system executables', () {
    final environment = buildRuntimeEnvironment(
      {'PATH': '/usr/bin:/bin', 'LANG': 'zh_CN.UTF-8'},
      nodeExecutable: '/opt/Qingluan Release/node',
      isMacOS: false,
    );
    expect(environment['PATH'], '/opt/Qingluan Release:/usr/bin:/bin');
    expect(environment['LANG'], 'zh_CN.UTF-8');
  });

  test('Windows Release resolves Runtime next to the app executable', () {
    final bundle = Platform.isWindows
        ? r'C:\Program Files\Qingluan'
        : 'C:/Program Files/Qingluan';
    final paths = resolveBundledPathsForExecutable(
      '$bundle${Platform.pathSeparator}qingluan.exe',
      isMacOS: false,
      isWindows: true,
    );

    expect(paths.nodeExecutables, ['$bundle\\node.exe']);
    expect(paths.runtimeEntries, ['$bundle\\runtime\\dist\\main.js']);
  });

  test(
    'macOS runtime PATH prioritizes selected Node and retains other locations',
    () {
      const nodeDir = '/Applications/青鸾.app/Contents/Resources/node';
      final environment = buildRuntimeEnvironment(
        {
          'PATH': '/workspace/bin:/usr/bin:/workspace/bin::/opt/homebrew/bin',
          'HOME': '/Users/example',
          'LANG': 'zh_CN.UTF-8',
        },
        nodeExecutable: '$nodeDir/node',
        isMacOS: true,
      );

      expect(environment['PATH']?.split(':'), [
        nodeDir,
        '/workspace/bin',
        '/usr/bin',
        '/opt/homebrew/bin',
        '/opt/homebrew/sbin',
        '/usr/local/bin',
        '/Users/example/.local/bin',
        '/bin',
        '/usr/sbin',
        '/sbin',
      ]);
      expect(environment['LANG'], 'zh_CN.UTF-8');
    },
  );

  test('Windows runtime PATH prioritizes bundled node and npm.cmd', () {
    const nodeDir = r'C:\Program Files\Qingluan';
    final environment = buildRuntimeEnvironment(
      {'Path': r'C:\Windows\System32;C:\Tools\Git\cmd'},
      nodeExecutable: r'C:\Program Files\Qingluan\node.exe',
      isMacOS: false,
      isWindows: true,
    );
    expect(environment['Path']?.split(';'), [
      nodeDir,
      r'C:\Windows\System32',
      r'C:\Tools\Git\cmd',
    ]);
    expect(environment.containsKey('PATH'), isFalse);
  });

  test(
    'development paths support version ordering and nested directories',
    () async {
      final root = await Directory.systemTemp.createTemp('qingluan-paths-');
      addTearDown(() => root.delete(recursive: true));
      final entry = File('${root.path}/apps/runtime/dist/main.js');
      await entry.create(recursive: true);
      final cwd = await Directory('${root.path}/apps/client/build/Debug')
          .create(recursive: true);
      expect(findDevelopmentRuntimeEntry(cwd), entry.path);

      final installs = root.uri.resolve('.local/share/mise/installs/node/');
      await File.fromUri(installs.resolve('26.7.0/bin/node'))
          .create(recursive: true);
      final newest = File.fromUri(installs.resolve('26.13.1/bin/node'));
      await newest.create(recursive: true);
      await File.fromUri(installs.resolve('26.14.0/bin/npm'))
          .create(recursive: true);
      await File.fromUri(installs.resolve('27.0.0/bin/node'))
          .create(recursive: true);
      expect(await findMiseNodeExecutable(root.path), newest.path);
    },
  );

  test(
    'SP-10: Dart starts a Node child, reads readiness, connects and stops',
    () async {
      final process = await Process.start(node!, ['-e', _serverSource]);
      final stderr = process.stderr.transform(utf8.decoder).join();
      final stdout = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter());
      final lines = StreamIterator(stdout);
      final client = HttpClient();
      try {
        expect(
          await lines.moveNext().timeout(const Duration(seconds: 10)),
          isTrue,
        );
        final ready = jsonDecode(lines.current) as Map<String, dynamic>;
        final port = ready['port'] as int;
        expect(port, greaterThan(0));
        final request = await client
            .getUrl(Uri.parse('http://127.0.0.1:$port/'))
            .timeout(const Duration(seconds: 5));
        final response = await request.close().timeout(
          const Duration(seconds: 5),
        );
        expect(response.statusCode, 200);
        expect(await response.transform(utf8.decoder).join(), 'ready');
        client.close(force: true);
        process.stdin.writeln('quit');
        await process.stdin.close();
        expect(await process.exitCode.timeout(const Duration(seconds: 10)), 0);
        expect(await stderr, isEmpty);
      } finally {
        client.close(force: true);
        await lines.cancel();
        process.kill();
        await process.exitCode;
      }
    },
    skip: node == null
        ? 'Set QINGLUAN_SPIKE_NODE to the verified Node binary'
        : false,
    timeout: const Timeout(Duration(seconds: 30)),
  );

  test(
    'SP-10: child startup failure is distinguishable from readiness',
    () async {
      final result = await Process.run(node!, ['-e', 'process.exit(23)']);
      expect(result.exitCode, 23);
      expect(result.stdout, isEmpty);
    },
    skip: node == null
        ? 'Set QINGLUAN_SPIKE_NODE to the verified Node binary'
        : false,
  );
}
