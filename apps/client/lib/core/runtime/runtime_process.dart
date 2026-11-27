import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'runtime_models.dart';

class RuntimeProcessManager {
  RuntimeProcessManager({
    this.nodeExecutableOverride,
    this.runtimeEntryOverride,
    this.dataDirOverride,
  });

  final String? nodeExecutableOverride;
  final String? runtimeEntryOverride;
  final String? dataDirOverride;

  Process? _process;
  RuntimeEndpoint? _endpoint;
  final List<String> _stderrTail = <String>[];
  StreamSubscription<String>? _stderrSub;
  final StreamController<int?> _unexpectedExitController =
      StreamController<int?>.broadcast();
  bool _stopping = false;

  RuntimeEndpoint? get endpoint => _endpoint;
  Stream<int?> get unexpectedExits => _unexpectedExitController.stream;
  List<String> get stderrTail => List.unmodifiable(_stderrTail);

  static String generateToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<RuntimeEndpoint> start() async {
    _stopping = false;
    _stderrTail.clear();
    final token = generateToken();
    final nodePath = await _resolveNodeExecutable();
    final entryPath = _resolveRuntimeEntry();
    final env = <String, String>{
      'QINGLUAN_RUNTIME_TOKEN': token,
      'QINGLUAN_PORT': '0',
      'QINGLUAN_LOG_LEVEL': 'warn',
    };
    if (dataDirOverride != null) {
      env['QINGLUAN_DATA_DIR'] = dataDirOverride!;
    }

    final process = await Process.start(
      nodePath,
      [entryPath],
      environment: env,
      workingDirectory: File(entryPath).parent.parent.path,
    );
    _process = process;

    _stderrSub = process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          _stderrTail.add(line);
          if (_stderrTail.length > 40) _stderrTail.removeAt(0);
        });

    unawaited(
      process.exitCode.then((code) {
        if (!_stopping && _process == process) {
          _endpoint = null;
          _unexpectedExitController.add(code);
        }
      }),
    );

    final lines = StreamIterator(
      process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
    );
    try {
      while (await lines.moveNext().timeout(const Duration(seconds: 20))) {
        final raw = lines.current.trim();
        if (raw.isEmpty) continue;
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        if (decoded['type'] == 'ready') {
          final endpoint = RuntimeEndpoint(
            host: decoded['host'] as String? ?? '127.0.0.1',
            port: decoded['port'] as int,
            token: token,
            version: decoded['version'] as String? ?? '1.0.0-dev',
            piVersion: decoded['piVersion'] as String? ?? '1.6.1',
            pid: decoded['pid'] as int? ?? process.pid,
          );
          _endpoint = endpoint;
          return endpoint;
        }
      }
      throw StateError(
        '运行环境未输出就绪信号。${_stderrTail.isNotEmpty ? _stderrTail.last : ''}',
      );
    } catch (error) {
      await _forceKillProcess();
      rethrow;
    } finally {
      await lines.cancel();
    }
  }

  Future<void> shutdown() async {
    _stopping = true;
    final process = _process;
    final endpoint = _endpoint;
    _endpoint = null;
    if (process == null) return;

    if (endpoint != null) {
      final client = http.Client();
      try {
        await client
            .post(
              endpoint.baseUri.resolve('/api/runtime/shutdown'),
              headers: {'Authorization': 'Bearer ${endpoint.token}'},
            )
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        // Fallback to signal below.
      } finally {
        client.close();
      }
    }

    try {
      await process.exitCode.timeout(const Duration(seconds: 5));
    } catch (_) {
      process.kill(ProcessSignal.sigterm);
      try {
        await process.exitCode.timeout(const Duration(seconds: 3));
      } catch (_) {
        process.kill(ProcessSignal.sigkill);
      }
    } finally {
      await _stderrSub?.cancel();
      _stderrSub = null;
      _process = null;
    }
  }

  Future<void> dispose() async {
    await shutdown();
    await _unexpectedExitController.close();
  }

  Future<void> _forceKillProcess() async {
    _stopping = true;
    final process = _process;
    _process = null;
    _endpoint = null;
    await _stderrSub?.cancel();
    _stderrSub = null;
    if (process != null) {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode.timeout(
        const Duration(seconds: 2),
        onTimeout: () => -1,
      );
    }
  }

  Future<String> _resolveNodeExecutable() async {
    final envNode =
        nodeExecutableOverride ?? Platform.environment['QINGLUAN_NODE_PATH'];
    if (envNode != null && envNode.trim().isNotEmpty) {
      return envNode.trim();
    }
    final home = Platform.environment['HOME'];
    if (home != null) {
      final miseNode = File(
        '$home/.local/share/mise/installs/node/26.13.1/bin/node',
      );
      if (await miseNode.exists()) return miseNode.path;
    }
    final exeDir = File(Platform.resolvedExecutable).parent;
    final bundledName = Platform.isWindows ? 'node.exe' : 'node';
    final bundled = File('${exeDir.path}${Platform.pathSeparator}$bundledName');
    if (await bundled.exists()) return bundled.path;
    return 'node';
  }

  String _resolveRuntimeEntry() {
    final envEntry =
        runtimeEntryOverride ?? Platform.environment['QINGLUAN_RUNTIME_ENTRY'];
    if (envEntry != null && envEntry.trim().isNotEmpty) {
      return File(envEntry.trim()).absolute.path;
    }
    final candidates = [
      '${Directory.current.path}/apps/runtime/dist/main.js',
      '${Directory.current.path}/../runtime/dist/main.js',
      '${File(Platform.resolvedExecutable).parent.path}/runtime/dist/main.js',
    ];
    for (final path in candidates) {
      final file = File(path);
      if (file.existsSync()) return file.absolute.path;
    }
    throw StateError('未找到内置 Runtime 入口 (apps/runtime/dist/main.js)');
  }
}
