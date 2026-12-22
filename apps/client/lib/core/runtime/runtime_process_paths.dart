import 'dart:io';

String runtimeFileName({required bool isWindows}) =>
    isWindows ? 'qingluan-runtime.exe' : 'qingluan-runtime';

String bundledRuntimePath(
  String executable, {
  required bool isMacOS,
  required bool isWindows,
}) {
  final dir = File(executable).parent;
  final root = isMacOS ? '${dir.parent.path}/Resources' : dir.path;
  final separator = isWindows ? '\\' : '/';
  return [
    root,
    'runtime',
    runtimeFileName(isWindows: isWindows),
  ].join(separator);
}

String? findDevelopmentRuntime(Directory directory) {
  var current = directory.absolute;
  final binary = runtimeFileName(isWindows: Platform.isWindows);
  while (true) {
    final file = File('${current.path}/apps/runtime/dist/$binary');
    if (file.existsSync()) return file.path;
    final parent = current.parent;
    if (parent.path == current.path) return null;
    current = parent;
  }
}

Map<String, String> buildRuntimeEnvironment(
  Map<String, String> parentEnvironment, {
  required bool isMacOS,
}) {
  // BUN_BE_BUN 会跳过内嵌入口，只有包管理器子进程可以设置它。
  final env = {...parentEnvironment}
    ..removeWhere(
      (key, _) =>
          const {'BUN_BE_BUN', 'PI_PACKAGE_DIR'}.contains(key.toUpperCase()),
    );
  if (isMacOS) {
    final home = env['HOME'];
    final paths = <String>{
      ...?env['PATH']?.split(':'),
      '/opt/homebrew/bin',
      '/opt/homebrew/sbin',
      '/usr/local/bin',
      if (home != null && home.isNotEmpty) '$home/.local/bin',
      '/usr/bin',
      '/bin',
      '/usr/sbin',
      '/sbin',
    }..remove('');
    env['PATH'] = paths.join(':');
  }
  return env;
}
