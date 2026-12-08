import 'dart:io';

({List<String> nodeExecutables, List<String> runtimeEntries})
resolveBundledPathsForExecutable(
  String executable, {
  required bool isMacOS,
  bool isWindows = false,
}) {
  final executableDir = File(executable).parent.path;
  final separator = isWindows ? '\\' : '/';
  final resources = '${File(executable).parent.parent.path}/Resources';
  final runtimeEntry = ['runtime', 'dist', 'main.js'].join(separator);
  final nodeName = isWindows ? 'node.exe' : 'node';
  return (
    nodeExecutables: [
      if (isMacOS) '$resources/node/node',
      '$executableDir$separator$nodeName',
    ],
    runtimeEntries: [
      if (isMacOS) '$resources/$runtimeEntry',
      '$executableDir$separator$runtimeEntry',
    ],
  );
}

Map<String, String> buildRuntimeEnvironment(
  Map<String, String> parentEnvironment, {
  required String nodeExecutable,
  required bool isMacOS,
  bool isWindows = false,
}) {
  if (!isMacOS && !isWindows) return parentEnvironment;

  final pathKey =
      parentEnvironment.keys
          .where((key) => key.toUpperCase() == 'PATH')
          .firstOrNull ??
      'PATH';
  final separator = isWindows ? ';' : ':';
  final nodeDirectoryEnd = nodeExecutable.lastIndexOf(RegExp(r'[/\\]'));
  final home = parentEnvironment['HOME'];
  final paths = <String>{
    if (nodeDirectoryEnd > 0) nodeExecutable.substring(0, nodeDirectoryEnd),
    ...?parentEnvironment[pathKey]?.split(separator),
    if (isMacOS) ...[
      '/opt/homebrew/bin',
      '/opt/homebrew/sbin',
      '/usr/local/bin',
      if (home != null && home.isNotEmpty) '$home/.local/bin',
      '/usr/bin',
      '/bin',
      '/usr/sbin',
      '/sbin',
    ],
  }..remove('');
  return {...parentEnvironment, pathKey: paths.join(separator)};
}

Future<String?> findMiseNodeExecutable(String home) async {
  final installs = Directory.fromUri(
    Directory(home).uri.resolve('.local/share/mise/installs/node/'),
  );
  if (!await installs.exists()) return null;

  final versionPattern = RegExp(r'^26\.(\d+)(?:\.(\d+))?$');
  final candidates = <({String path, int minor, int patch})>[];
  await for (final install in installs.list()) {
    final installUri = install.uri;
    final name = installUri.pathSegments.where((part) => part.isNotEmpty).last;
    final version = versionPattern.firstMatch(name);
    if (version == null) continue;

    final node = File.fromUri(installUri.resolve('bin/node'));
    if (await node.exists()) {
      candidates.add((
        path: node.path,
        minor: int.parse(version[1]!),
        patch: int.parse(version[2] ?? '0'),
      ));
    }
  }
  candidates.sort((first, second) {
    final minor = second.minor.compareTo(first.minor);
    return minor != 0 ? minor : second.patch.compareTo(first.patch);
  });
  return candidates.firstOrNull?.path;
}

String? findDevelopmentRuntimeEntry(Directory directory) {
  var current = directory.absolute;
  while (true) {
    final entry = File('${current.path}/apps/runtime/dist/main.js');
    if (entry.existsSync()) return entry.path;

    final parent = current.parent;
    if (parent.path == current.path) return null;
    current = parent;
  }
}
