import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../app_version.dart';
import 'runtime_models.dart';
import 'runtime_process_paths.dart';

const _runtimeReadyTimeout = Duration(seconds: 20);
const _windowsRuntimeReadyTimeout = Duration(minutes: 2);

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
  Future<RuntimeEndpoint>? _starting;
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

  Future<RuntimeEndpoint> start() => _starting ??= _start().whenComplete(() {
    _starting = null;
  });

  Future<RuntimeEndpoint> _start() async {
    _stopping = false;
    _stderrTail.clear();
    final trace = Platform.environment['QINGLUAN_STARTUP_TRACE'] == '1'
        ? (Stopwatch()..start())
        : null;
    final token = generateToken();
    final nodePath = await _resolveNodeExecutable();
    final entryPath = _resolveRuntimeEntry();
    final env = <String, String>{
      ...buildRuntimeEnvironment(
        Platform.environment,
        nodeExecutable: nodePath,
        isMacOS: Platform.isMacOS,
        isWindows: Platform.isWindows,
      ),
      'QINGLUAN_RUNTIME_TOKEN': token,
      'QINGLUAN_PORT': '0',
      'QINGLUAN_LOG_LEVEL': 'warn',
      'QINGLUAN_APP_VERSION': appVersion,
      // Keep stdin open so Runtime can detect the death of its owning process.
      'QINGLUAN_CLIENT_STDIN': '1',
    };
    var workingDirectory = File(entryPath).parent.parent.path;
    if (dataDirOverride case final dataDir?) {
      final directory = Directory(dataDir).absolute;
      await directory.create(recursive: true);
      workingDirectory = directory.path;
      env['QINGLUAN_DATA_DIR'] = directory.path;
    }

    if (_stopping) throw StateError('已取消启动运行时。');
    final process = await Process.start(
      nodePath,
      [entryPath],
      environment: env,
      includeParentEnvironment: false,
      workingDirectory: workingDirectory,
    );
    _process = process;
    _traceStartup(trace, 'spawned');

    _stderrSub = process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          _stderrTail.add(line);
          if (_stderrTail.length > 40) _stderrTail.removeAt(0);
          if (trace != null && line.startsWith('runtime.startup ')) {
            stderr.writeln(line);
          }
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
    final readyTimeout = Platform.isWindows
        ? _windowsRuntimeReadyTimeout
        : _runtimeReadyTimeout;
    try {
      if (_stopping) throw StateError('已取消启动运行时。');
      while (await lines.moveNext().timeout(readyTimeout)) {
        final raw = lines.current.trim();
        if (raw.isEmpty) continue;
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        if (!_stopping && decoded['type'] == 'ready') {
          final endpoint = RuntimeEndpoint(
            host: decoded['host'] as String? ?? '127.0.0.1',
            port: decoded['port'] as int,
            token: token,
            version: decoded['version'] as String? ?? '1.0.0-dev',
            piVersion: decoded['piVersion'] as String? ?? '-',
            pid: decoded['pid'] as int? ?? process.pid,
          );
          _endpoint = endpoint;
          _traceStartup(trace, 'handshake');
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

  void _traceStartup(Stopwatch? trace, String stage) {
    if (trace == null) return;
    stderr.writeln(
      'client.startup $stage elapsedMs=${trace.elapsedMilliseconds}',
    );
  }

  Future<void> shutdown() async {
    _stopping = true;
    final starting = _starting;
    if (starting != null) {
      if (_endpoint == null) await _forceKillProcess();
      try {
        await starting;
      } catch (_) {
        // Startup already reports its failure and cleans up the child.
      }
    }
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
      final executable = envNode.trim();
      return executable.contains('/') || executable.contains('\\')
          ? File(executable).absolute.path
          : executable;
    }
    final bundled = _bundledPaths;
    for (final path in bundled.nodeExecutables) {
      if (await File(path).exists()) return path;
    }

    final home = Platform.environment['HOME'];
    if (!Platform.isWindows && home != null) {
      final miseNode = await findMiseNodeExecutable(home);
      if (miseNode != null) return miseNode;
    }
    return 'node';
  }

  String _resolveRuntimeEntry() {
    final envEntry =
        runtimeEntryOverride ?? Platform.environment['QINGLUAN_RUNTIME_ENTRY'];
    if (envEntry != null && envEntry.trim().isNotEmpty) {
      return File(envEntry.trim()).absolute.path;
    }
    final bundled = _bundledPaths;
    for (final path in bundled.runtimeEntries) {
      if (File(path).existsSync()) return path;
    }
    for (final directory in [
      Directory.current,
      File(Platform.resolvedExecutable).parent,
    ]) {
      final entry = findDevelopmentRuntimeEntry(directory);
      if (entry != null) return entry;
    }
    throw StateError(
      '未找到运行时入口。已检查 ${bundled.runtimeEntries.join('、')}，'
      '以及上级目录中的 apps/runtime/dist/main.js。',
    );
  }

  ({List<String> nodeExecutables, List<String> runtimeEntries})
  get _bundledPaths => resolveBundledPathsForExecutable(
    Platform.resolvedExecutable,
    isMacOS: Platform.isMacOS,
    isWindows: Platform.isWindows,
  );
}
