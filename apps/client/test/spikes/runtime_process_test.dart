import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qingluan/core/app_version.dart';
import 'package:qingluan/core/runtime/runtime_process_paths.dart';

void main() {
  test('应用版本与 VERSION、pubspec.yaml 保持一致', () {
    final version = File('../../VERSION').readAsStringSync().trim();
    expect(appVersion, version);
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*(\d+\.\d+\.\d+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match?.group(1), version.split('-').first);
  });

  test('macOS 从 Resources 启动内置可执行文件', () {
    const contents = '/Applications/青鸾.app/Contents';
    expect(
      bundledRuntimePath(
        '$contents/MacOS/qingluan',
        isMacOS: true,
        isWindows: false,
      ),
      '$contents/Resources/runtime/qingluan-runtime',
    );
  });

  test('Windows 和 Linux 从程序旁的 runtime 目录启动', () {
    final dir = Directory.systemTemp.createTempSync('Qingluan Release ');
    addTearDown(() => dir.deleteSync());
    final executable = File.fromUri(dir.uri.resolve('qingluan')).path;
    expect(
      bundledRuntimePath(executable, isMacOS: false, isWindows: true),
      '${dir.path}\\runtime\\qingluan-runtime.exe',
    );
    expect(
      bundledRuntimePath(executable, isMacOS: false, isWindows: false),
      '${dir.path}/runtime/qingluan-runtime',
    );
  });

  test('保留工具路径，隔离会跳过内置入口的环境变量', () {
    final env = buildRuntimeEnvironment({
      'PATH': '/workspace/bin:/usr/bin:/workspace/bin',
      'HOME': '/Users/example',
      'BUN_BE_BUN': '1',
      'PI_PACKAGE_DIR': '/outside',
    }, isMacOS: true);
    expect(env['PATH']?.split(':'), [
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
    expect(env.containsKey('BUN_BE_BUN'), isFalse);
    expect(env.containsKey('PI_PACKAGE_DIR'), isFalse);
    final windows = buildRuntimeEnvironment({
      'Path': r'C:\Tools;C:\Windows',
    }, isMacOS: false);
    expect(windows, {'Path': r'C:\Tools;C:\Windows'});
  });

  test('开发模式向上查找已构建的 Runtime，不加载旧 JS 入口', () async {
    final root = await Directory.systemTemp.createTemp('qingluan-paths-');
    addTearDown(() => root.delete(recursive: true));
    final cwd = await Directory('${root.path}/apps/client/build/Debug')
        .create(recursive: true);
    final dir = '${root.path}/apps/runtime/dist';
    await File('$dir/main.js').create(recursive: true);
    expect(findDevelopmentRuntime(cwd), isNull);
    final entry = File(
      '$dir/${runtimeFileName(isWindows: Platform.isWindows)}',
    );
    await entry.create();
    expect(findDevelopmentRuntime(cwd), entry.path);
  });

  final runtime = Platform.environment['QINGLUAN_RUNTIME_PATH'];
  final skip = runtime == null ? '请设置 QINGLUAN_RUNTIME_PATH' : null;
  test('SP-10: 启动真实子进程、鉴权并在关闭管道后退出', () async {
    final root = await Directory.systemTemp.createTemp('qingluan-stdin-');
    addTearDown(() => root.delete(recursive: true));
    const token = 'local-fixture';
    final child = await Process.start(
      runtime!,
      const [],
      environment: {
        'QINGLUAN_RUNTIME_TOKEN': token,
        'QINGLUAN_CLIENT_STDIN': '1',
        'QINGLUAN_DATA_DIR': root.path,
        'QINGLUAN_LOG_LEVEL': 'warn',
      },
      includeParentEnvironment: false,
    );
    final client = HttpClient();
    try {
      final line = await child.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first
          .timeout(const Duration(seconds: 20));
      final ready = jsonDecode(line) as Map<String, dynamic>;
      expect(ready['pid'], child.pid);
      expect(ready['version'], appVersion);
      final request = await client.getUrl(
        Uri.parse('http://127.0.0.1:${ready['port']}/api/health'),
      );
      request.headers.set('authorization', 'Bearer $token');
      final response = await request.close();
      expect(response.statusCode, 200);
      await response.drain<void>();
      await child.stdin.close();
      expect(await child.exitCode.timeout(const Duration(seconds: 10)), 0);
    } finally {
      client.close(force: true);
      child.kill();
      await child.exitCode;
    }
  }, skip: skip);
  test('SP-10: 缺少启动凭据时退出，不能返回 ready', () async {
    final result = await Process.run(
      runtime!,
      const [],
      includeParentEnvironment: false,
    );
    expect(result.exitCode, isNot(0));
    expect(result.stdout, isEmpty);
    expect(result.stderr, contains('QINGLUAN_RUNTIME_TOKEN'));
  }, skip: skip);
}
